extends "res://scripts/enemies/campaign_enemy.gd"

const ORB := preload("res://scripts/combat/enemy_orb.gd")
const GUN_THREAT := preload("res://scripts/combat/gun_threat_source.gd")
const ORB_WEAKPOINT = preload("res://scripts/combat/orb_weakpoint.gd")

@export_group("Ranged Movement")
@export var preferred_min_distance: float = 8.0
@export var preferred_max_distance: float = 14.0
@export var gunner_speed: float = 6.0

@export_group("Ranged Attack")
@export var shot_interval: float = 0.85
@export var shot_damage: float = 35.0

@export var orb_speed: float = 48.0
@export var orb_blast_radius: float = 1.5
@export var max_prediction_time: float = 1.0
@export var aim_lock_before_release: float = 0.22
@export var movement_memory: float = 0.65

@onready var gun: Node3D = $OrbEmitter

var shot_elapsed: float = 0.0
var shots_fired: int = 0
var has_clear_shot: bool = false
var active_orb: Node3D
var prepared_orb: Node3D
var aim_locked := false
var _locked_direction := Vector3.FORWARD
var _motion_history: Array[Dictionary] = []
var _motion_time := 0.0
var _motion_target := 0

func _ready() -> void:
	super._ready()
	
	var threat := GUN_THREAT.new(self, Callable(self, "is_gun_threat_active"), Callable(self, "get_gun_threat_timing"))
	threat.name = "GunThreatSource"
	add_child(threat)

func is_gun_threat_active() -> bool:
	return not is_dead and is_instance_valid(current_target) and has_clear_shot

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
		_motion_history.clear()
		_motion_target = 0
		_cancel_preparation()
		shot_elapsed = 0.0
		has_clear_shot = false
		return

	if _has_line_of_sight(current_target):
		_record_target_motion(current_target, delta)
	else:
		_motion_history.clear()
	_aim_gun_at_player()
	_update_shooting(delta)


func _aim_gun_at_player() -> void:
	if aim_locked:
		return
	var camera := current_target.get_node_or_null("Camera3D") as Camera3D

	if camera == null:
		return

	gun.look_at(camera.global_position, Vector3.UP)


func _update_shooting(delta: float) -> void:
	if is_instance_valid(active_orb):
		has_clear_shot = false
		return
	has_clear_shot = _has_line_of_sight(current_target)
	if not has_clear_shot:
		_cancel_preparation()
		shot_elapsed = 0.0
		return
	if not is_instance_valid(prepared_orb):
		_prepare_orb()
	
	shot_elapsed += delta
	var interval := maxf(shot_interval, 0.1)
	if not aim_locked and shot_elapsed >= interval - clampf(aim_lock_before_release, 0.0, interval):
		_lock_aim(current_target, maxf(interval - shot_elapsed, 0.0))
	if shot_elapsed >= interval:
		shot_elapsed = 0.0
		fire_at(current_target)


func fire_at(player: Node3D) -> void:
	if is_dead or not is_instance_valid(player) or is_instance_valid(active_orb):
		return
	if not is_instance_valid(prepared_orb):
		_prepare_orb()
	if not aim_locked:
		_lock_aim(player, 0.0)
	var orb = prepared_orb
	prepared_orb = null
	var weakpoint := orb.get_node("Weakpoint") as StaticBody3D
	weakpoint.collision_layer = 0
	weakpoint.queue_free()
	orb.reparent(get_parent())
	orb.held = false
	orb.age = 0.0
	orb.direction = _locked_direction
	aim_locked = false
	active_orb = orb
	orb.hostile_finished.connect(_on_orb_resolved)
	shots_fired += 1
	has_clear_shot = false

func _lock_aim(player: Node3D, release_delay: float) -> void:
	var origin: Vector3 = prepared_orb.global_position
	_locked_direction = (predict_orb_target(origin, player, release_delay) - origin).normalized()
	aim_locked = true
	prepared_orb.charge_locked = true

func predict_orb_target(origin: Vector3, player: Node3D, release_delay: float = 0.0) -> Vector3:
	var center := target_point(player)
	if not player is CharacterBody3D:
		return center
	var target_velocity: Vector3 = player.velocity
	center += target_velocity * maxf(release_delay, 0.0)
	var offset := center - origin
	var speed := maxf(orb_speed, 0.01)
	# Predict through the remaining windup and the projectile flight, then commit.
	var a := target_velocity.length_squared() - speed * speed
	var b := 2.0 * offset.dot(target_velocity)
	var c := offset.length_squared()
	var intercept_time := offset.length() / speed
	if absf(a) < 0.0001:
		if b < -0.0001:
			intercept_time = -c / b
	else:
		var discriminant := b * b - 4.0 * a * c
		if discriminant >= 0.0:
			var root := sqrt(discriminant)
			var first := (-b - root) / (2.0 * a)
			var second := (-b + root) / (2.0 * a)
			if first > 0.0 and second > 0.0:
				intercept_time = minf(first, second)
			elif first > 0.0:
				intercept_time = first
			elif second > 0.0:
				intercept_time = second
	var flight_time := clampf(intercept_time, 0.0, max_prediction_time)
	var predicted := center + target_velocity * flight_time
	return _adjust_for_reversals(player, predicted, release_delay + flight_time)

func _record_target_motion(player: Node3D, delta: float) -> void:
	if not player is CharacterBody3D or delta <= 0.0:
		return
	if _motion_target != player.get_instance_id():
		_motion_history.clear()
		_motion_target = player.get_instance_id()
	_motion_time += delta
	_motion_history.append({"time": _motion_time, "position": target_point(player), "velocity": player.velocity})
	while not _motion_history.is_empty() and _motion_time - float(_motion_history[0].time) > maxf(movement_memory, 0.25):
		_motion_history.pop_front()

func _adjust_for_reversals(player: Node3D, linear: Vector3, lead_time: float) -> Vector3:
	if _motion_target != player.get_instance_id() or _motion_history.size() < 4:
		return linear
	var velocity: Vector3 = player.velocity
	velocity.y = 0.0
	if velocity.length() < 2.0:
		return linear
	var duration := float(_motion_history.back().time) - float(_motion_history[0].time)
	if duration < 0.25:
		return linear
	var reversals := 0
	var last_direction := Vector3.ZERO
	var path_length := 0.0
	var first: Vector3 = _motion_history[0].position
	var previous := first
	var average := Vector3.ZERO
	var minimum := first
	var maximum := first
	for sample in _motion_history:
		var point: Vector3 = sample.position
		var step := point - previous
		step.y = 0.0
		path_length += step.length()
		previous = point
		average += point
		minimum = minimum.min(point)
		maximum = maximum.max(point)
		var motion: Vector3 = sample.velocity
		motion.y = 0.0
		if motion.length() >= 2.0:
			var direction := motion.normalized()
			if not last_direction.is_zero_approx() and last_direction.dot(direction) < -0.35:
				reversals += 1
			last_direction = direction
	if reversals < 2 or path_length < 1.0:
		return linear
	var displacement := previous - first
	displacement.y = 0.0
	var consistency := displacement.length() / path_length
	var confidence := clampf((0.8 - consistency) / 0.3, 0.0, 1.0)
	# Repeated reversals mean short strafing bursts should not be extrapolated
	# several metres past the area the player is actually moving through.
	average /= float(_motion_history.size())
	var predicted := average + displacement / duration * lead_time
	var margin := orb_blast_radius * 0.25
	predicted.x = clampf(predicted.x, minimum.x - margin, maximum.x + margin)
	predicted.z = clampf(predicted.z, minimum.z - margin, maximum.z + margin)
	predicted.y = linear.y
	return linear.lerp(predicted, confidence)

func _prepare_orb() -> void:
	aim_locked = false
	var orb := ORB.new()
	orb.shooter = self
	orb.speed = orb_speed
	orb.damage = shot_damage
	orb.blast_radius = orb_blast_radius
	orb.held = true
	add_child(orb)
	orb.position = Vector3(0, 3.0, 0)
	var weakpoint := StaticBody3D.new()
	weakpoint.set_script(ORB_WEAKPOINT)
	weakpoint.caster = self
	weakpoint.name = "Weakpoint"
	weakpoint.collision_layer = 1
	weakpoint.collision_mask = 0
	var collision_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	collision_shape.shape = sphere
	weakpoint.add_child(collision_shape)
	orb.add_child(weakpoint)
	prepared_orb = orb

func _cancel_preparation() -> void:
	aim_locked = false
	if is_instance_valid(prepared_orb):
		prepared_orb.cancel()
	prepared_orb = null

func receive_gunshot(_source: Vector3, amount: float, attacker: Node3D = null) -> bool:
	if amount <= 0.0 or is_dead:
		return false
	if is_instance_valid(prepared_orb):
		detonate_prepared_orb(attacker)
	else:
		apply_damage(amount, global_position, Vector3.UP)
	return false

func detonate_prepared_orb(attacker: Node3D = null) -> void:
	if is_dead or not is_instance_valid(prepared_orb):
		return
	var orb = prepared_orb
	prepared_orb = null
	orb.reparent(get_parent())
	orb.get_node("Weakpoint").collision_layer = 0
	orb.get_node("Weakpoint").queue_free()
	orb.unstable = true
	orb.reflector = attacker
	# Separate the guaranteed caster kill from ordinary splash damage.
	super.apply_damage(health, global_position, Vector3.UP)
	orb.explode()

func _on_orb_resolved() -> void:
	active_orb = null

func _update_movement(delta: float) -> void:
	var move_direction := Vector3.ZERO

	if ai_state == AIState.PURSUING and is_instance_valid(current_target) and not is_instance_valid(prepared_orb):

		var toward_player: Vector3 = (current_target.global_position - global_position)

		toward_player.y = 0.0
		var distance: float = toward_player.length()

		if distance > 0.001:
			var direction: Vector3 = toward_player.normalized()

			look_at(global_position + toward_player, Vector3.UP)

			if not _has_line_of_sight(current_target) or distance > preferred_max_distance:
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
	_cancel_preparation()

	shot_elapsed = 0.0
	has_clear_shot = false
	gun.hide()

	super.die()
