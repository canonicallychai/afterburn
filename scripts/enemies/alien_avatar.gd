extends Node3D
## Alien Gunner body: the Mixamo-rigged alien (Ch44) with Mixamo animations
## (idle, run, fire, hit, death), holding the rifle from "Aliens with Guns" by
## hawksnipe6 (CC-BY-4.0).
##
## It answers the same calls as the other enemy bodies (update_locomotion,
## update_gun_sequence, update_aim, set_tell...), so the Gunner script drives
## it. update_aim comes last each frame: it advances the animation and tilts
## the upper body toward the target.

const MODEL := preload("res://assets/characters/enemies/alien_soldier.glb")
const RIFLE := preload("res://assets/characters/enemies/alien_rifle.glb")
const FLASH := preload("res://scenes/weapons/muzzle_flash.tscn")
const GLOW_COLOR := Color(1.0, 0.32, 0.18)
const BONE_PREFIX := "mixamorig_"
## Shot moment on the shared revolver clip clock (see campaign_gunner.gd).
const CLIP_SHOT := 1.0
const SPINE_WEIGHTS := {"Spine": 0.3, "Spine1": 0.35, "Spine2": 0.35}

@export var variant: String = "gunner"
## Ground speed (m/s) the run clip matches at normal playback speed.
@export var run_clip_speed: float = 4.5
@export var blend_seconds: float = 0.2
@export var hit_seconds: float = 0.45
## Seconds after the death clip ends before the body sinks away.
@export var corpse_seconds: float = 1.5
## Rifle size relative to the source model (0.9 m long at 1.0).
@export var rifle_scale: float = 0.75
## Where the rifle sits on the hands, in metres at full size: its centre is
## this far along the barrel from the right wrist, and this far above the
## wrist line. Both shrink with rifle_scale.
@export var grip_forward: float = 0.16
@export var grip_up: float = 0.04

## Wrist spacing (metres) that means both hands are on the rifle.
const TWO_HAND_SPAN := Vector2(0.15, 0.75)

var right_hand_bone: int = -1
var left_hand_bone: int = -1
var per_metre: float = 1.0
var rifle_in_hand := Transform3D.IDENTITY

var facing_pivot: Node3D
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var body_mesh: MeshInstance3D
var rifle: MeshInstance3D
var muzzle: Marker3D
var flash: CPUParticles3D
var muzzle_light: OmniLight3D
var glow_material: StandardMaterial3D

var spine_bones: Dictionary = {}
var spine_base: Dictionary = {}

var tell: float = 0.0
var aiming: bool = false
var move_speed: float = 0.0
var aim_pitch: float = 0.0
var last_clip_time: float = 0.0
var shots: int = 0
var recoil: float = 0.0
var hit_flash: float = 0.0
var hit_remaining: float = 0.0
var flinch_amount: float = 0.0
var state: String = ""
var dead: bool = false
var death_elapsed: float = 0.0


func _ready() -> void:
	# The rig faces +Z; turn it to face the enemy's forward (-Z).
	facing_pivot = Node3D.new()
	facing_pivot.name = "Facing"
	facing_pivot.rotation.y = PI
	add_child(facing_pivot)

	model = MODEL.instantiate()
	model.name = "AlienSoldier"
	facing_pivot.add_child(model)

	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	body_mesh = skeleton.find_children("*", "MeshInstance3D", true, false)[0]

	for clip in ["idle", "run"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_add_aim_clip()

	for bone_name in SPINE_WEIGHTS:
		var bone := skeleton.find_bone(BONE_PREFIX + bone_name)
		if bone >= 0:
			spine_bones[bone] = SPINE_WEIGHTS[bone_name]

	_attach_rifle()
	_play("idle", 0.0)
	set_tell(0.0)


## A looping "aim" clip: the first frame of "fire", so the alien can hold its
## rifle up and still blend in and out like any other clip. The imported
## library is shared by every alien, so it is only added once.
func _add_aim_clip() -> void:
	if player.has_animation("aim"):
		return
	var aim := player.get_animation("fire").duplicate(true) as Animation
	for track in range(aim.get_track_count()):
		while aim.track_get_key_count(track) > 1:
			aim.track_remove_key(track, aim.track_get_key_count(track) - 1)
	aim.length = 0.5
	aim.loop_mode = Animation.LOOP_LINEAR
	player.get_animation_library("").add_animation("aim", aim)


## Loads the rifle into the skeleton. Where it sits is worked out every frame
## by _place_rifle, so it stays in both hands whatever the clip does.
func _attach_rifle() -> void:
	right_hand_bone = skeleton.find_bone(BONE_PREFIX + "RightHand")
	left_hand_bone = skeleton.find_bone(BONE_PREFIX + "LeftHand")
	# Mixamo's skeleton space is rotated and in centimetres.
	per_metre = 1.0 / skeleton.global_basis.get_scale().x

	var rifle_scene := RIFLE.instantiate()
	if rifle_scene is MeshInstance3D:
		rifle = rifle_scene
	else:
		rifle = rifle_scene.find_children("*", "MeshInstance3D", true, false)[0]
		rifle.get_parent().remove_child(rifle)
		rifle.owner = null
		rifle_scene.free()
	rifle.name = "Rifle"
	skeleton.add_child(rifle)

	# The rifle's red parts become this alien's own glowing material.
	glow_material = StandardMaterial3D.new()
	glow_material.albedo_color = GLOW_COLOR.darkened(0.3)
	glow_material.emission_enabled = true
	glow_material.emission = GLOW_COLOR
	for surface in range(rifle.mesh.get_surface_count()):
		var original := rifle.get_active_material(surface)
		if original != null and "red" in original.resource_name.to_lower():
			rifle.set_surface_override_material(surface, glow_material)

	var box := rifle.get_aabb()
	muzzle = Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(box.get_center().x, box.get_center().y, box.position.z)
	rifle.add_child(muzzle)

	flash = FLASH.instantiate()
	muzzle.add_child(flash)

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = GLOW_COLOR
	muzzle_light.omni_range = 3.0
	muzzle_light.shadow_enabled = false
	muzzle.add_child(muzzle_light)

	# First placement from the firing pose, where both hands hold the rifle.
	# The player updates manually, so apply the pose explicitly first.
	player.play("fire")
	player.seek(0.0, true)
	player.advance(0.0)
	_place_rifle()

	# Mixamo's shooter stands turned to one side of its barrel. Turn the whole
	# body by that angle so the aimed rifle points where the enemy faces.
	var barrel := global_basis.inverse() * ((skeleton.global_transform * rifle.transform).basis * Vector3.FORWARD)
	barrel.y = 0.0
	if barrel.length_squared() > 0.0001:
		facing_pivot.rotation.y -= atan2(-barrel.x, -barrel.z)


## Puts the rifle in the hands for this frame: the barrel runs from the right
## wrist toward the left wrist. When the hands come apart (a flinch, a fall),
## the rifle keeps its last grip on the right hand instead.
func _place_rifle() -> void:
	var right_pose := skeleton.get_bone_global_pose(right_hand_bone)
	var right := right_pose.origin
	var left := skeleton.get_bone_global_pose(left_hand_bone).origin
	var span := right.distance_to(left) / per_metre

	if span >= TWO_HAND_SPAN.x and span <= TWO_HAND_SPAN.y:
		var forward := (left - right).normalized()
		var up := (skeleton.global_basis.inverse() * global_basis.y).normalized()
		if absf(forward.dot(up)) > 0.98:
			up = (right_pose.basis * Vector3.UP).normalized()
		var size := per_metre * rifle_scale
		var placed := Transform3D(
			Basis.looking_at(forward, up).scaled(Vector3.ONE * size),
			right + (forward * grip_forward + up * grip_up) * size
		)
		rifle_in_hand = right_pose.affine_inverse() * placed

	rifle.transform = right_pose * rifle_in_hand


# --- Calls shared with the other enemy bodies -----------------------------

func update_turn_in_place(_facing_yaw: float, _speed: float, _grounded: bool, _sliding: bool, _enabled: bool, _delta: float) -> void:
	pass


func update_locomotion(local_velocity: Vector3, _grounded: bool, _sliding: bool, _delta: float, _enabled: bool = true, _dashing: bool = false, _dash_motion: Vector3 = Vector3.ZERO) -> void:
	move_speed = Vector2(local_velocity.x, local_velocity.z).length()


func update_sword_swing(_active: bool, _elapsed: float, _index: int, _delta: float) -> void:
	pass


## The Gunner's clip clock crosses CLIP_SHOT at each shot.
func update_gun_sequence(active: bool, elapsed: float, _duration: float, _delta: float) -> void:
	if active and last_clip_time < CLIP_SHOT and elapsed >= CLIP_SHOT:
		_fire()
	last_clip_time = elapsed if active else 0.0


## True while the Gunner has a target: hold the rifle up instead of idling.
func set_aiming(value: bool) -> void:
	aiming = value


func update_aim(pitch: float, _world_right: Vector3, delta: float) -> void:
	if dead:
		return
	aim_pitch = lerpf(aim_pitch, clampf(pitch, deg_to_rad(-40.0), deg_to_rad(40.0)), 1.0 - exp(-10.0 * delta))
	recoil = maxf(recoil - recoil * (1.0 - exp(-14.0 * delta)), 0.0)
	hit_flash = maxf(hit_flash - delta * 5.0, 0.0)
	flinch_amount = maxf(flinch_amount - delta * 2.5, 0.0)
	hit_remaining = maxf(hit_remaining - delta, 0.0)

	# A firing recoil and a hit flinch finish before the stance changes.
	var busy := hit_remaining > 0.0 or (state == "fire" and player.is_playing())
	if not busy:
		_play(_wanted_state(), blend_seconds)
	if state == "run":
		player.speed_scale = clampf(move_speed / maxf(run_clip_speed, 0.1), 0.6, 1.8)
	else:
		player.speed_scale = 1.0

	_advance(delta, aim_pitch if state != "hit" else 0.0)
	_update_glow()


## 0 = calm, 1 = about to fire.
func set_tell(amount: float) -> void:
	tell = clampf(amount, 0.0, 1.0)
	_update_glow()


func get_body_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for part in [body_mesh, rifle]:
		if is_instance_valid(part) and part.visible:
			meshes.append(part)
	return meshes


func get_muzzle_global_position() -> Vector3:
	return muzzle.global_position


# --- Reactions ------------------------------------------------------------

func flinch(_hit_position: Vector3) -> void:
	if dead:
		return
	hit_flash = 1.0
	flinch_amount = 1.0
	hit_remaining = hit_seconds
	_play("hit", 0.08, true)
	_update_glow()


## Plays the death clip; the body then sinks into the floor and hides.
func play_death() -> void:
	if dead:
		return
	dead = true
	muzzle_light.hide()
	player.speed_scale = 1.0
	_play("death", 0.15, true)
	set_process(true)


func _process(delta: float) -> void:
	if not dead:
		return
	death_elapsed += delta
	_advance(delta, 0.0)
	var length := player.get_animation("death").length
	var sink := clampf((death_elapsed - length - corpse_seconds) / 1.0, 0.0, 1.0)
	model.position.y = -0.6 * sink
	if sink >= 1.0:
		hide()
		set_process(false)


# --- Animation ------------------------------------------------------------

func _wanted_state() -> String:
	if move_speed > 0.6:
		return "run"
	if aiming or tell > 0.0:
		return "aim"
	return "idle"


func _play(next: String, blend: float, restart: bool = false) -> void:
	if next == state and not restart:
		return
	state = next
	player.play(next, blend)
	if restart:
		player.seek(0.0)


func _fire() -> void:
	shots += 1
	recoil = 1.0
	flash.restart()
	flash.emitting = true
	if state == "aim":
		# Play the firing clip once, then settle back into the stance.
		state = "fire"
		player.play("fire", 0.03)
		player.seek(0.0)
		player.speed_scale = 1.0


## Advances the animation, then tilts the spine toward the target. The tilt is
## undone before each advance so it never piles up on a held pose.
func _advance(delta: float, pitch: float) -> void:
	for bone in spine_base:
		skeleton.set_bone_pose_rotation(bone, spine_base[bone])

	if state == "fire" and not player.is_playing():
		_play("aim", 0.1)
	player.advance(delta)

	# This body's side axis in skeleton space (the skeleton is rotated).
	var side := (skeleton.global_basis.inverse() * global_basis.x).normalized()
	for bone in spine_bones:
		var base: Quaternion = skeleton.get_bone_pose_rotation(bone)
		spine_base[bone] = base
		if is_zero_approx(pitch):
			continue
		# Positive pitch (target above) tips the chest and rifle up.
		var axis := (skeleton.get_bone_global_pose(bone).basis.inverse() * side).normalized()
		skeleton.set_bone_pose_rotation(bone, base * Quaternion(axis, pitch * spine_bones[bone]))

	_place_rifle()


func _update_glow() -> void:
	if glow_material == null:
		return
	var glow := maxf(tell, hit_flash * 0.5)
	glow_material.emission_energy_multiplier = lerpf(0.6, 7.0, glow)
	if muzzle_light != null and not dead:
		# A big burst on each shot so the moment of firing is unmistakable.
		muzzle_light.light_energy = 1.6 * glow + 7.0 * recoil
