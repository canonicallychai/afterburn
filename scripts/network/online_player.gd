extends "res://scripts/player/duel_player.gd"
var replica := false
var network_grounded := false
var manual_movement := false
var predicted_local := false
var simulation_yaw := 0.0
var simulation_pitch := 0.0
var simulation_initialized := false
var floor_override := false
var prediction_offset := Vector3.ZERO
var pending_predictions: Array[Dictionary] = []

func restore_simulation_aim(yaw: float, pitch: float, grounded: bool) -> void:
	simulation_yaw = yaw
	simulation_pitch = pitch
	simulation_initialized = true
	network_grounded = grounded
	floor_override = true

func simulate_command(command: Dictionary, delta: float) -> void:
	if not simulation_initialized:
		simulation_yaw = rotation.y
		simulation_pitch = camera_pitch
		simulation_initialized = true
	rotation.y = simulation_yaw
	camera_pitch = simulation_pitch
	submit_input({"move":command.move, "jump":command.jump, "slide":command.slide, "dash":command.dash,
		"look":Vector2(wrapf(command.yaw-simulation_yaw,-PI,PI),command.pitch-simulation_pitch)})
	super._physics_process(delta)
	simulation_yaw = rotation.y
	simulation_pitch = camera_pitch
	network_grounded = is_on_floor()
	floor_override = false

func simulate_idle(delta: float) -> void:
	submit_input({"move":Vector2.ZERO})
	super._physics_process(delta)
	simulation_yaw = rotation.y
	simulation_pitch = camera_pitch
	network_grounded = is_on_floor()
	floor_override = false

func _movement_grounded() -> bool:
	return network_grounded if floor_override else is_on_floor()

func smooth_prediction_correction(offset: Vector3) -> void:
	prediction_offset = (prediction_offset+offset).limit_length(1.5) if offset.length() < 3.0 else Vector3.ZERO

func _update_camera_follow(delta: float) -> void:
	super._update_camera_follow(delta)
	if predicted_local: camera.global_position += prediction_offset

func _process(delta: float) -> void:
	prediction_offset *= exp(-18.0*delta)
	for item in pending_predictions: item.age += delta
	pending_predictions = pending_predictions.filter(func(item): return item.age < 1.5)
	super._process(delta)

func predict_action(action: String, id: int) -> void:
	if not predicted_local or not combat_enabled or health <= 0: return
	var blade := get_node("Camera3D/BladeHolder")
	var gun := get_node("Camera3D/WeaponHolder")
	# Request methods change presentation immediately; replica processing still
	# prevents every hit query, damage calculation, and ammo reward.
	if action in ["swing","parry"]:
		blade.network_replica = false
		if action == "swing": blade.request_swing()
		else: blade.request_parry()
		blade.network_replica = true
	elif action == "fire":
		gun.network_replica = false
		var was_active: bool = gun.sequence_active
		gun.start_sequence()
		gun.network_replica = true
		if gun.sequence_active and not was_active:
			gun.predicting_local = true
			gun.predicted_flash = false
			gun.confirmed_flash = false
	pending_predictions.append({"id":id,"action":action,"age":0.0})
	if pending_predictions.size() > 32: pending_predictions.pop_front()

func clear_prediction() -> void:
	pending_predictions.clear()
	prediction_offset = Vector3.ZERO
	simulation_initialized = false
	floor_override = false
	var gun := get_node("Camera3D/WeaponHolder")
	gun.predicting_local = false
	gun.predicted_flash = false
	gun.confirmed_flash = false

func receive_attack(source: Vector3, amount: float, attacker: Node3D = null) -> bool:
	return true if replica else super.receive_attack(source, amount, attacker)

func apply_damage(amount: float, hit_position: Vector3, hit_normal: Vector3) -> void:
	if not replica:
		super.apply_damage(amount, hit_position, hit_normal)

func _physics_process(delta: float) -> void:
	if not replica and not manual_movement:
		super._physics_process(delta)

func _presentation_velocity() -> Vector3:
	return velocity if replica else get_real_velocity()

func _presentation_grounded() -> bool:
	return network_grounded if replica else is_on_floor()
