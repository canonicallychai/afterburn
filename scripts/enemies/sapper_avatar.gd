extends Node3D
## SAP-1 Sapper Bot body for the Pursuer. The model is six rigid parts
## (head, base can, four blade legs) whose origins sit on their joints, and
## every animation here is procedural, driven by the enemy each frame.
##
## It answers the same calls as the other enemy bodies (update_turn_in_place,
## update_locomotion, update_sword_swing, update_aim and set_tell), so the
## enemy scripts drive it without knowing which body they have. update_aim
## comes last each frame and applies the pose.

const MODEL := preload("res://assets/characters/enemies/sapper_bot.glb")
const RIGID_DEBRIS := preload("res://scripts/enemies/rigid_debris.gd")
const LEG_NAMES: Array[String] = ["LegFrontL", "LegFrontR", "LegRearL", "LegRearR"]
const EYE_COLOR := Color(0.35, 0.85, 1.0)
## Body joint height the motion distances below were tuned at (a 1.8 m bot).
## Distances scale with the real model, so resizing it keeps the same feel.
const REFERENCE_BODY_HEIGHT := 1.231

@export var variant: String = "pursuer"

@export_group("Crawl")
@export var stride_length: float = 1.1
@export var max_steps_per_second: float = 4.5
@export var step_swing_degrees: float = 24.0
@export var step_lift_degrees: float = 18.0
@export var run_lean_degrees: float = 12.0
## How far the body sinks toward the floor at a full chase, so it scuttles low.
@export var crawl_crouch: float = 0.18

@export_group("Spawn and death")
@export var spawn_seconds: float = 0.7
@export var debris_seconds: float = 2.4

var model: Node3D
var body: Node3D
var head: MeshInstance3D
var base: MeshInstance3D
var legs: Array[MeshInstance3D] = []
var parts: Array[MeshInstance3D] = []
var material: StandardMaterial3D
var eye_light: OmniLight3D

var body_rest := Transform3D.IDENTITY
var head_rest := Transform3D.IDENTITY
var base_rest := Transform3D.IDENTITY
var leg_rests: Array[Transform3D] = []
var leg_hip_directions: Array[Vector3] = []

var size_ratio: float = 1.0
var model_height: float = 0.0

var tell: float = 0.0
var gait_phase: float = 0.0
var gait_weight: float = 0.0
var move_speed: float = 0.0
var move_direction := Vector3.FORWARD
var idle_time: float = 0.0
var turn_rate: float = 0.0
var last_yaw: float = 0.0
var has_yaw: bool = false
var swing_active: bool = false
var swing_time: float = 0.0
var attack_weight: float = 0.0
var flinch_amount: float = 0.0
var flinch_direction := Vector3.BACK
var hit_flash: float = 0.0
var spawn_elapsed: float = 0.0
var broken: bool = false


func _ready() -> void:
	model = MODEL.instantiate()
	model.name = "SapperBot"
	add_child(model)

	body = model.find_child("Body", true, false) as Node3D
	head = body.get_node("Head") as MeshInstance3D
	base = body.get_node("Base") as MeshInstance3D
	body_rest = body.transform
	head_rest = head.transform
	base_rest = base.transform

	for leg_name in LEG_NAMES:
		var leg := body.get_node(leg_name) as MeshInstance3D
		legs.append(leg)
		leg_rests.append(leg.transform)
		var hip := leg.transform.origin
		leg_hip_directions.append(Vector3(hip.x, 0.0, hip.z).normalized())

	parts.assign([head, base] + legs)
	size_ratio = body_rest.origin.y / REFERENCE_BODY_HEIGHT

	# Standing height, measured from the parts before any pose is applied.
	for part in parts:
		var box: AABB = global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		model_height = maxf(model_height, box.end.y)

	# One material per robot so each can flare its own lights.
	material = (head.get_active_material(0) as StandardMaterial3D).duplicate()
	material.emission_enabled = true
	# glTF emission imports as "add white"; multiply keeps the glow to the
	# eye and leg lights painted in the emission map.
	material.emission = Color.WHITE
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	for part in parts:
		for surface in range(part.mesh.get_surface_count()):
			part.set_surface_override_material(surface, material)

	# A small light at the eye makes the windup read on nearby surfaces too.
	var head_box := head.get_aabb()
	eye_light = OmniLight3D.new()
	eye_light.name = "EyeLight"
	eye_light.light_color = EYE_COLOR
	eye_light.omni_range = 2.4 * size_ratio
	eye_light.shadow_enabled = false
	eye_light.position = Vector3(
		head_box.get_center().x,
		head_box.get_center().y + head_box.size.y * 0.1,
		head_box.position.z - 0.08 * size_ratio
	)
	head.add_child(eye_light)

	set_tell(0.0)
	_apply_pose(0.0)


# --- Calls shared with the other enemy bodies -----------------------------

func update_turn_in_place(facing_yaw: float, _speed: float, _grounded: bool, _sliding: bool, _enabled: bool, delta: float) -> void:
	if not has_yaw:
		last_yaw = facing_yaw
		has_yaw = true
	var change := absf(wrapf(facing_yaw - last_yaw, -PI, PI))
	last_yaw = facing_yaw
	turn_rate = lerpf(turn_rate, change / maxf(delta, 0.0001), 1.0 - exp(-10.0 * delta))


func update_locomotion(local_velocity: Vector3, _grounded: bool, _sliding: bool, delta: float, _enabled: bool = true, _dashing: bool = false, _dash_motion: Vector3 = Vector3.ZERO) -> void:
	var flat := Vector3(local_velocity.x, 0.0, local_velocity.z)
	move_speed = flat.length()
	if move_speed > 0.2:
		move_direction = flat / move_speed

	# Turning on the spot shuffles the legs like a slow walk.
	var effective_speed := maxf(move_speed, turn_rate * 0.6)
	var target_weight := clampf(effective_speed / 3.0, 0.0, 1.0)
	gait_weight = lerpf(gait_weight, target_weight, 1.0 - exp(-8.0 * delta))

	var steps_per_second := minf(effective_speed / maxf(stride_length * size_ratio, 0.01), max_steps_per_second)
	gait_phase = fposmod(gait_phase + TAU * steps_per_second * delta, TAU)
	idle_time += delta


func update_sword_swing(active: bool, elapsed: float, _index: int, delta: float) -> void:
	swing_active = active
	swing_time = elapsed
	attack_weight = lerpf(attack_weight, 1.0 if active else 0.0, 1.0 - exp(-(30.0 if active else 10.0) * delta))


func update_gun_sequence(_active: bool, _elapsed: float, _duration: float, _delta: float) -> void:
	pass


func update_aim(_pitch: float, _world_right: Vector3, delta: float) -> void:
	_apply_pose(delta)


## 0 = normal lights, 1 = white-hot attack tell.
func set_tell(amount: float) -> void:
	tell = clampf(amount, 0.0, 1.0)
	_update_lights()


## Standing height in metres, so the enemy can size its hitbox to the robot.
func get_model_height() -> float:
	return model_height


func get_body_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for part in parts:
		if is_instance_valid(part) and part.visible:
			meshes.append(part)
	return meshes


# --- Extra reactions ------------------------------------------------------

## Jolts away from the hit and flashes the lights.
func flinch(hit_position: Vector3) -> void:
	var local := to_local(hit_position)
	var away := -Vector3(local.x, 0.0, local.z)
	flinch_direction = away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK
	flinch_amount = 1.0
	hit_flash = 1.0
	_update_lights()


## Death: every part becomes loose debris that tumbles, then shrinks away.
func break_apart() -> void:
	if broken:
		return
	broken = true
	eye_light.hide()

	# Debris outlives the enemy's body, so it lives in the level.
	var holder: Node = get_tree().current_scene
	if holder == null:
		holder = get_tree().root

	var fade := create_tween()
	fade.tween_property(material, "emission_energy_multiplier", 0.0, 1.2)

	RIGID_DEBRIS.scatter(parts, holder, body.global_position, debris_seconds, &"sapper_debris")


# --- Pose -----------------------------------------------------------------

func _apply_pose(delta: float) -> void:
	if broken:
		return

	spawn_elapsed += delta
	var rise := smoothstep(0.0, maxf(spawn_seconds, 0.01), spawn_elapsed)
	flinch_amount = maxf(flinch_amount - flinch_amount * (1.0 - exp(-8.0 * delta)), 0.0)
	hit_flash = maxf(hit_flash - delta * 5.0, 0.0)

	var idle := 1.0 - gait_weight
	var calm := idle * (1.0 - attack_weight)

	# Attack phases on the shared swing clock: windup rears back, the cut
	# slams down at the hit moment (0.26), recovery settles.
	var rear := smoothstep(0.0, 0.18, swing_time)
	var slam := smoothstep(0.18, 0.26, swing_time)
	var recover := smoothstep(0.34, 0.5, swing_time)
	var rear_amount := rear * (1.0 - slam) * attack_weight
	var slam_amount := slam * (1.0 - recover) * attack_weight

	# --- Body: bob, lean into the run, sway, rear and slam, flinch. ---
	var swing_axis := move_direction.cross(Vector3.UP).normalized()
	var lean := clampf(move_speed / 8.0, 0.0, 1.0) * deg_to_rad(run_lean_degrees)
	var sway := sin(gait_phase) * deg_to_rad(3.0) * gait_weight
	var attack_pitch := deg_to_rad(22.0) * rear_amount - deg_to_rad(16.0) * slam_amount
	var push_axis := flinch_direction.cross(Vector3.UP).normalized()

	var body_basis := Basis(Vector3.RIGHT, attack_pitch)
	body_basis = Basis(swing_axis, -lean) * Basis(move_direction, sway) * body_basis
	body_basis = Basis(push_axis, -deg_to_rad(14.0) * flinch_amount) * body_basis

	var height := -absf(sin(gait_phase)) * 0.06 * gait_weight
	height -= crawl_crouch * gait_weight
	height += sin(idle_time * 1.8) * 0.025 * calm
	height += 0.12 * rear_amount - 0.08 * slam_amount - 0.04 * flinch_amount
	height -= (1.0 - rise) * 0.55

	body.transform = Transform3D(body_basis, body_rest.origin + Vector3(0.0, height * size_ratio, 0.0))

	# --- Head: scans while idle, dips while rearing. ---
	var scan := sin(idle_time * 0.6) * 0.3 * calm
	head.transform = Transform3D(
		Basis(Vector3.UP, scan) * Basis(Vector3.RIGHT, -deg_to_rad(10.0) * rear_amount) * head_rest.basis,
		head_rest.origin
	)

	# --- Base can: swings a little behind the body. ---
	base.transform = Transform3D(
		Basis(swing_axis, lean * 0.6 + sin(gait_phase * 2.0) * deg_to_rad(4.0) * gait_weight) * base_rest.basis,
		base_rest.origin
	)

	# --- Legs: diagonal trot, front legs strike, all splay while spawning. ---
	for i in range(legs.size()):
		var offset := 0.0 if i == 0 or i == 3 else PI
		var phase := gait_phase + offset
		var step_swing := sin(phase) * deg_to_rad(step_swing_degrees) * gait_weight
		var step_lift := maxf(0.0, cos(phase)) * deg_to_rad(step_lift_degrees) * gait_weight
		var lift_axis := leg_hip_directions[i].cross(Vector3.UP).normalized()
		var is_front := i < 2

		var strike := 0.0
		if is_front:
			strike = deg_to_rad(50.0) * rear_amount + deg_to_rad(20.0) * slam_amount
			step_lift += deg_to_rad(10.0) * rear_amount
		else:
			strike = -deg_to_rad(12.0) * rear_amount - deg_to_rad(6.0) * slam_amount

		step_lift += deg_to_rad(35.0) * (1.0 - rise)

		var leg_basis := Basis(swing_axis, step_swing) * Basis(Vector3.RIGHT, strike) * Basis(lift_axis, step_lift)
		legs[i].transform = Transform3D(leg_basis * leg_rests[i].basis, leg_rests[i].origin)

	_update_lights(rise)


func _update_lights(rise: float = -1.0) -> void:
	if material == null:
		return
	if rise < 0.0:
		rise = smoothstep(0.0, maxf(spawn_seconds, 0.01), spawn_elapsed)
	var glow := maxf(tell, hit_flash * 0.6)
	material.emission_energy_multiplier = lerpf(1.2, 8.0, glow) * rise
	if eye_light != null:
		eye_light.light_energy = lerpf(0.3, 1.2, glow) * rise
		eye_light.light_color = EYE_COLOR.lerp(Color.WHITE, glow)
