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

## Seconds after a shot that the body's revolver shows recoil before re-aiming.
const RECOIL_SECONDS := 0.2

var shot_elapsed: float = 0.0
var shots_fired: int = 0
var has_clear_shot: bool = false
## Shots since line of sight was last regained; the first one draws the revolver.
var engaged_shots: int = 0

func _ready() -> void:
	super._ready()
	# The body draws its own revolver. The old model stays hidden but still aims
	# its muzzle, which remains the shot origin.
	gun.hide()

	var threat := GUN_THREAT.new(self, Callable(self, "is_gun_threat_active"), Callable(self, "get_gun_threat_timing"))
	threat.name = "GunThreatSource"
	add_child(threat)

func body_tint() -> Color:
	return ENEMY_BODY.GUNNER_TINT

func _process(delta: float) -> void:
	if is_instance_valid(body):
		body.gun_active = not is_dead and is_instance_valid(current_target) and has_clear_shot
		body.gun_elapsed = _gun_pose_time()
	super._process(delta)

## Drives the body's revolver from the shot timer. The first shot of a sighting
## draws and aims over one interval; later shots recoil, settle back to aim and
## fire on the timer. The pose fires at 1.0 s, so its flash matches the shot.
func _gun_pose_time() -> float:
	var interval: float = maxf(shot_interval, 0.1)
	if engaged_shots == 0:
		return clampf(shot_elapsed / interval, 0.0, 1.0)
	if shot_elapsed < RECOIL_SECONDS:
		return 1.0 + shot_elapsed
	return 0.5 + 0.5 * clampf((shot_elapsed - RECOIL_SECONDS) / maxf(interval - RECOIL_SECONDS, 0.01), 0.0, 1.0)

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
		engaged_shots = 0
		return

	_aim_gun_at_player()
	_update_shooting(delta)


func _aim_gun_at_player() -> void:
	var camera := current_target.get_node_or_null("Camera3D") as Camera3D

	if camera == null:
		return

	gun.look_at(camera.global_position, Vector3.UP)


func _update_shooting(delta: float) -> void:
	has_clear_shot = _has_line_of_sight(current_target)
	if not has_clear_shot:
		shot_elapsed = 0.0
		engaged_shots = 0
		return
	
	shot_elapsed += delta
	if shot_elapsed >= maxf(shot_interval, 0.1):
		shot_elapsed = 0.0
		fire_at(current_target)


func fire_at(player: Node3D) -> void:
	if is_dead or not is_instance_valid(player):
		return

	var camera := player.get_node_or_null("Camera3D") as Camera3D

	var muzzle := gun.get_node_or_null("Muzzle") as Marker3D

	if camera == null or muzzle == null:
		return

	var origin: Vector3 = muzzle.global_position
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_at(&"revolver_shot", origin)
	var destination: Vector3 = (camera.global_position - Vector3.UP * 0.35)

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
	engaged_shots += 1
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

	if not _has_ground_ahead(move_direction):
		move_direction = Vector3.ZERO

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
