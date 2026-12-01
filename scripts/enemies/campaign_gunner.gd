extends "res://scripts/enemies/campaign_enemy.gd"

const TRACER := preload("res://scripts/weapons/shot_tracer.gd")
const GUN_THREAT := preload("res://scripts/combat/gun_threat_source.gd")

@export_group("Ranged Movement")
@export var preferred_min_distance: float = 8.0
@export var preferred_max_distance: float = 14.0
@export var gunner_speed: float = 6.0

@export_group("Ranged Attack")
@export var shot_interval: float = 1.5
@export var shot_damage: float = 50.0
@export var shot_range: float = 200.0

@onready var gun: Node3D = $Gun

## Seconds before each shot that the body's glow tell heats up.
@export var tell_seconds: float = 0.45

var shot_elapsed: float = 0.0
var shots_fired: int = 0
var has_clear_shot: bool = false
var since_shot: float = 99.0

# Shared revolver clip timing (scripts/player/animation/world_gun_pose.gd):
# 0.5-1.0 is the aim hold, the shot lands at 1.0, then authored recoil.
const GUN_CLIP_LENGTH := 1.5166667
const GUN_CLIP_SHOT := 1.0
const GUN_RECOIL_SECONDS := 0.3

func _ready() -> void:
	super._ready()

	var threat := GUN_THREAT.new(self, Callable(self, "is_gun_threat_active"), Callable(self, "get_gun_threat_timing"))
	threat.name = "GunThreatSource"
	add_child(threat)

	# The body holds its own rifle; the original gun node stays as the
	# invisible aim and muzzle reference for shots.
	if avatar != null:
		gun.hide()

func _avatar_variant() -> String:
	return "gunner"

func _avatar_aim_pitch() -> float:
	if not is_instance_valid(current_target):
		return 0.0
	var camera := current_target.get_node_or_null("Camera3D") as Camera3D
	var target_point: Vector3 = camera.global_position if camera != null else current_target.global_position + Vector3.UP * 1.6
	var toward := target_point - (global_position + Vector3.UP * 1.65)
	return atan2(toward.y, Vector2(toward.x, toward.z).length())

func _update_avatar_actions(delta: float) -> void:
	since_shot += delta
	var interval: float = maxf(shot_interval, 0.1)
	var clip_time: float

	if since_shot < GUN_RECOIL_SECONDS:
		clip_time = GUN_CLIP_SHOT + since_shot
	else:
		clip_time = lerpf(0.5, 0.95, clampf(shot_elapsed / interval, 0.0, 1.0))

	avatar.update_gun_sequence(true, clip_time, GUN_CLIP_LENGTH, delta)
	if avatar.has_method("set_aiming"):
		avatar.set_aiming(is_instance_valid(current_target))

	var heat := 0.0
	if has_clear_shot:
		heat = smoothstep(interval - maxf(tell_seconds, 0.01), interval, shot_elapsed)
	heat = maxf(heat, 1.0 - since_shot / 0.25)
	avatar.set_tell(heat)

## Moves the invisible gun so shots leave the body's visible muzzle.
func _sync_gun_to_avatar() -> void:
	if avatar == null:
		return
	var muzzle := gun.get_node_or_null("Muzzle") as Node3D
	if muzzle == null:
		return
	gun.global_position += avatar.get_muzzle_global_position() - muzzle.global_position

func is_gun_threat_active() -> bool:
	return(not is_dead and is_instance_valid(current_target) and has_clear_shot)

func get_gun_threat_timing() -> Dictionary:
	var interval: float = maxf(shot_interval, 0.1)
	return{
		"elapsed": shot_elapsed,
		"duration": interval,
		"shot_time": interval,
		"cycle": shots_fired
	}

func _physics_process(delta: float) -> void:
	super._physics_process(delta)

	if is_dead:
		return

	if not is_instance_valid(current_target):
		shot_elapsed = 0.0
		has_clear_shot = false
		return

	_aim_gun_at_player()
	_update_shooting(delta)


func _aim_gun_at_player() -> void:
	var camera := current_target.get_node_or_null("Camera3D") as Camera3D

	if camera == null:
		return

	gun.look_at(camera.global_position, Vector3.UP)
	_sync_gun_to_avatar()


func _update_shooting(delta: float) -> void:
	has_clear_shot = _has_line_of_sight(current_target)
	if not has_clear_shot:
		shot_elapsed = 0.0
		return
	
	shot_elapsed += delta
	if shot_elapsed >= maxf(shot_interval, 0.1):
		shot_elapsed = 0.0
		fire_at(current_target)


func fire_at(player: Node3D) -> void:
	if is_dead or not is_instance_valid(player):
		return

	var muzzle := gun.get_node_or_null("Muzzle") as Marker3D

	if muzzle == null:
		return

	var origin: Vector3 = muzzle.global_position
	# Aim at the collider, not the camera, so a sliding player still gets hit.
	var destination: Vector3 = target_point(player)

	var direction: Vector3 = (destination - origin).normalized()

	var ray := PhysicsRayQueryParameters3D.create(
		origin,
		origin + direction * shot_range,
		1,
		[get_rid()]
	)

	var hit := get_world_3d().direct_space_state.intersect_ray(ray)

	var endpoint: Vector3 = (
		hit["position"]
		if not hit.is_empty()
		else origin + direction * shot_range
		)

	var blocked: bool = false

	if not hit.is_empty() and hit["collider"] == player:
		var receiver := player.get_node_or_null("CombatReceiver")

		if receiver != null:
			blocked = receiver.receive_shot(origin, shot_damage, self)

			if blocked:
				endpoint = receiver.last_parry_point

	var tracer := TRACER.new()
	tracer.name = "EnemyShotTracer"
	get_tree().root.add_child(tracer)

	tracer.setup(origin, endpoint, 0.05, 0.06)

	if blocked:
		tracer.layers = 1 << 19

		for geometry in tracer.find_children("*", "GeometryInstance3D", true, false):
			geometry.layers = 1 << 19

	var flash := gun.get_node_or_null("Muzzle/MuzzleFlash") as CPUParticles3D

	if flash != null:
		flash.restart()
		flash.emitting = true

	shots_fired += 1
	since_shot = 0.0
	print("Gunner: fired shot ", shots_fired)


func _update_movement(delta: float) -> void:
	var move_direction := Vector3.ZERO

	if ai_state == AIState.PURSUING and is_instance_valid(current_target):

		var toward_player: Vector3 = (current_target.global_position - global_position)

		toward_player.y = 0.0
		var distance: float = toward_player.length()

		if distance > 0.001:
			var direction: Vector3 = toward_player.normalized()

			look_at(global_position + toward_player, Vector3.UP)

			if distance > preferred_max_distance:
				move_direction = direction

			elif distance < preferred_min_distance:
				move_direction = -direction

	velocity.x = move_direction.x * gunner_speed
	velocity.z = move_direction.z * gunner_speed

	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta

	move_and_slide()


func die() -> void:
	if is_dead:
		return

	shot_elapsed = 0.0
	has_clear_shot = false
	gun.hide()

	super.die()
