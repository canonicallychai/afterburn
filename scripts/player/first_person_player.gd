extends CharacterBody3D

const HIT_STOP := preload("res://scripts/combat/hit_stop.gd")

@export_group("Death")
@export var death_state_seconds: float = 5.0
@export var automatic_respawn: bool = true
var death_state: Node
var avatar: Node3D
var player_audio: Node3D
var combat_enabled: bool = true
var ragdoll: Node:
	get: return death_state.ragdoll if is_instance_valid(death_state) else null
var death_overlay: CanvasLayer:
	get: return death_state.overlay if is_instance_valid(death_state) else null
var death_tint: ColorRect:
	get: return death_state.tint if is_instance_valid(death_state) else null
var respawn_remaining: float:
	get: return death_state.remaining if is_instance_valid(death_state) else 0.0
	set(value):
		if is_instance_valid(death_state): death_state.remaining = value

@export_group("Dash")
@export var dash_speed: float = 45.0
@export var dash_duration: float = 0.25
@export var dash_recharge_seconds: float = 1.25
@export var air_dash_exit_speed_multiplier: float = 1.2
@export var side_dash_tilt_degrees: float = 6.0
@export var side_dash_spring_stiffness: float = 700.0
@export var side_dash_spring_damping: float = 28.0
var dash_side: float = 0.0
var dash_pendulum_angle: float = 0.0
var dash_pendulum_velocity: float = 0.0
var dash_charges: int = 3
var dash_remaining: float = 0.0
var dash_recharge_elapsed: float = 0.0
var dash_direction: Vector3 = Vector3.ZERO
var dash_forward_fov: bool = false
var dash_backward_fov: bool = false
var dash_display: Control

@export_group("Movement")
@export var move_speed: float = 15.625
@export var acceleration_seconds: float = 0.15
@export var stopping_seconds: float = 0.3
@export var ground_turn_seconds: float = 0.06
@export var standing_friction: float = 0.25
@export var jump_velocity: float = 18.0
@export var air_acceleration: float = 15.625
@export var matched_air_strafe_multiplier: float = 3.0
var air_mouse_yaw: float = 0.0
@export var gravity: float = 56.0
@export var terminal_fall_speed: float = 71.614583
@export var mouse_sensitivity: float = 0.002
@export_group("Speed FOV")
@export var speed_fov_degrees_per_unit: float = 0.65
@export var speed_fov_max_boost: float = 30.0
@export var speed_fov_response: float = 10.0
@export var slide_fov_reduction: float = 8.0
@export_group("Mouse momentum")
@export var turn_momentum_gain: float = 18.75
@export var turn_peak_degrees_per_second: float = 720.0
@export var turn_gain_curve: float = 0.7
@export var turn_momentum_max_speed: float = 31.25
@export var turn_speed_smoothing_seconds: float = 0.035
var pending_mouse_turns: Array[float] = []
var mouse_turn_speed_degrees: float = 0.0
var last_mouse_turn_sign: float = 0.0
var turn_reversal_braking: bool = false
var last_move_input: Vector2 = Vector2.ZERO

@export_group("Slide")
@export var slide_speed_multiplier: float = 1.617
@export var slide_height: float = 0.9
@export var slide_camera_height: float = 0.85
@export var slide_camera_response: float = 14.0
@export var slide_pendulum_degrees: float = 8.0
@export var slide_pendulum_stiffness: float = 100.0
@export var slide_pendulum_damping: float = 12.0
@export var slide_head_on_dot: float = 0.9
@export var slide_side_acceleration_multiplier: float = 4.0
@export var slide_exit_friction_multiplier: float = 5.0
@export var slide_sharp_turn_degrees_per_second: float = 1080.0
var is_sliding: bool = false
var slide_direction: Vector3 = Vector3.FORWARD
var slide_pending_yaw: float = 0.0
var slide_resume_steering: bool = false
var slide_reversal_braking: bool = false
var slide_exit_braking: bool = false
var standing_shape: CapsuleShape3D
var standing_height: float = 1.8
var slide_mouse_turn_rate: float = 0.0
var slide_pendulum_angle: float = 0.0
var slide_pendulum_velocity: float = 0.0

@export_group("Slide friction shake")
@export var slide_shake_frequency: float = 3.5
@export var slide_shake_max_strength: float = 0.6
@export var slide_shake_full_speed: float = 50.0
@export var slide_shake_ramp_response: float = 2.0
@export var slide_camera_shake_distance := Vector3(0.003, 0.005, 0.002)
@export var slide_camera_shake_degrees := Vector3(0.12, 0.07, 0.14)
var slide_shake_phase: float = 0.0
var slide_shake_strength: float = 0.0
var slide_shake_speed_ratio: float = 0.0
var slide_shake_motion := Vector3.ZERO

@export_group("Walk bob")
@export var walk_bob_frequency: float = 3.1
@export var walk_bob_horizontal: float = 0.024
@export var walk_bob_vertical: float = 0.036
@export var walk_bob_smoothing: float = 18.0
var walk_bob_phase: float = 0.0
var walk_bob_offset: Vector3 = Vector3.ZERO
var walk_bob_angles: Vector3 = Vector3.ZERO

@export_group("Weapon camera recoil")
@export var revolver_recoil_pitch_degrees: float = 10.0
@export var revolver_recoil_roll_degrees: float = 1.8
@export var revolver_recoil_distance: float = 0.085
@export var revolver_recoil_duration: float = 0.32

@export_group("Impact shake")
## Hits dealing at least this much damage shake the camera; smaller hits only flash.
@export var big_hit_damage: float = 40.0
@export var impact_shake_distance := Vector3(0.06, 0.045, 0.0)
@export var impact_shake_degrees := Vector3(2.4, 1.6, 3.0)
@export var impact_shake_frequency: float = 12.0
## Trauma lost per second; strength is trauma squared, so shakes end softly.
@export var impact_shake_decay: float = 2.6
var impact_trauma: float = 0.0
var impact_shake_phase: float = 0.0
var impact_shake_motion := Vector3.ZERO
var graphics_settings: Node

@onready var camera: Camera3D = $Camera3D
@onready var collision: CollisionShape3D = $CollisionShape3D
var spawn_transform: Transform3D
var standing_camera_height: float = 1.65
var camera_eye_height: float = 1.65
var camera_pitch: float = 0.0
var camera_roll: float = 0.0
var base_camera_fov: float = 90.0
var revolver_recoil_elapsed: float = 0.0
var revolver_recoil_active: bool = false
var revolver_recoil_pitch: float = 0.0
var revolver_recoil_roll: float = 0.0
var revolver_recoil_back: float = 0.0

func _ready() -> void:
	graphics_settings = get_node_or_null("/root/GraphicsSettings")
	spawn_transform = global_transform
	standing_camera_height = camera.position.y
	camera_eye_height = standing_camera_height
	collision.shape = collision.shape.duplicate()
	standing_shape = collision.shape.duplicate()
	standing_height = standing_shape.height
	camera_pitch = camera.rotation.x
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	base_camera_fov = camera.fov
	dash_display = Control.new()
	dash_display.name = "DashBars"
	dash_display.set_script(preload("res://scripts/ui/dash_charge_bars.gd"))
	$HUD.add_child(dash_display)
	dash_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dash_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera.get_node("WeaponHolder").shot_fired.connect(_start_revolver_camera_recoil)
	camera.get_node("WeaponHolder").kill_confirmed.connect(_on_kill_confirmed)
	get_node("CombatReceiver").damaged.connect(_on_impact_damage)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_reset_camera_follow()
	death_state = preload("res://scripts/player/player_death_state.gd").new()
	death_state.name = "PlayerDeathState"
	add_child(death_state)
	death_state.setup(self)
	player_audio = preload("res://scripts/audio/player_audio.gd").new()
	player_audio.name = "PlayerAudio"
	add_child(player_audio)
	player_audio.setup(self)

# Input providers can override these without duplicating movement simulation.
func _action_pressed(action: StringName) -> bool:
	return Input.is_action_pressed(action)

func _action_just_pressed(action: StringName) -> bool:
	return Input.is_action_just_pressed(action)

func _action_strength(action: StringName) -> float:
	return Input.get_action_strength(action)

func _input_axis(negative: StringName, positive: StringName) -> float:
	return Input.get_axis(negative, positive)

func _movement_input() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_backward")

func _has_movement_control() -> bool:
	return combat_enabled and (not is_instance_valid(death_state) or not death_state.active) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(death_state) and death_state.active: return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and _has_movement_control():
		var receiver := get_node("CombatReceiver")
		if is_instance_valid(receiver.hud_motion):
			receiver.hud_motion.add_look(-event.relative * mouse_sensitivity * 60.0)
		var yaw: float = -event.relative.x * mouse_sensitivity
		pending_mouse_turns.append(yaw)
		rotate_y(yaw)
		camera_pitch = clampf(camera_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))
		_sync_camera_orientation()

func _physics_process(delta: float) -> void:
	if is_instance_valid(death_state) and death_state.active: return
	_update_dash_recharge(delta)
	if _has_movement_control() and _action_just_pressed("dash"):
		_start_dash()
	var input_direction := Vector2.ZERO
	if _has_movement_control():
		input_direction = _movement_input()
	var direction := global_basis * Vector3(input_direction.x, 0, input_direction.y)
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var yaw_distance := 0.0
	var signed_yaw := 0.0
	var mouse_turn_reversed := false
	var turn_reversed := _track_move_direction(input_direction)
	for yaw in pending_mouse_turns:
		yaw_distance += absf(yaw)
		signed_yaw += yaw
		var reversed := _track_mouse_turn_direction(yaw)
		mouse_turn_reversed = mouse_turn_reversed or reversed
		turn_reversed = turn_reversed or reversed
	pending_mouse_turns.clear()
	if _has_movement_control():
		_update_mouse_turn_speed(yaw_distance, delta)
	else:
		mouse_turn_speed_degrees = 0.0
	air_mouse_yaw = signed_yaw
	var grounded := _movement_grounded()
	var slide_requested := _has_movement_control() and _action_pressed("slide") and dash_remaining <= 0.0
	if not slide_requested:
		if is_sliding:
			slide_exit_braking = true
		is_sliding = false
		slide_reversal_braking = false
	elif grounded and not is_sliding:
		horizontal = _begin_slide(horizontal)
	_update_slide_posture()
	if is_sliding:
		# Ignore S completely, including in combined keys and pendulum activation.
		input_direction = Vector2(_input_axis("move_left", "move_right"), -_action_strength("move_forward")).limit_length()
	slide_mouse_turn_rate = signed_yaw / maxf(delta, 0.001) if is_sliding and not input_direction.is_zero_approx() else 0.0
	var jumping := grounded and _has_movement_control() and _action_pressed("jump")
	if jumping:
		turn_reversal_braking = false
	if is_sliding:
		horizontal = _advance_slide(horizontal, input_direction, mouse_turn_speed_degrees, yaw_distance > 0.00001, mouse_turn_reversed, delta, signed_yaw)
	elif collision.shape.height < standing_height:
		horizontal = Vector3.ZERO
	elif slide_exit_braking and grounded and not jumping:
		horizontal = _settle_slide_exit(horizontal, direction, delta)
	elif not jumping:
		horizontal = _advance_turn_reversal(horizontal, direction, mouse_turn_speed_degrees, yaw_distance > 0.00001, turn_reversed, delta, not grounded)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if grounded:
		velocity.y = jump_velocity if jumping else 0.0
	else:
		velocity.y = maxf(velocity.y - gravity * delta, -terminal_fall_speed)
	var dash_finishing := dash_remaining > 0.0 and dash_remaining <= delta
	if dash_remaining > 0.0:
		velocity = dash_direction * dash_speed
		dash_remaining = maxf(0.0, dash_remaining - delta)
	var incoming := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	if dash_finishing and is_on_floor():
		var walk_input := _movement_input() if _has_movement_control() else Vector2.ZERO
		var walk_velocity := global_basis * Vector3(walk_input.x, 0.0, walk_input.y) * move_speed
		velocity.x = walk_velocity.x
		velocity.z = walk_velocity.z
		slide_exit_braking = false
	elif dash_finishing:
		velocity = velocity.limit_length(move_speed * air_dash_exit_speed_multiplier)
	if not grounded and is_on_floor() and not is_sliding and dash_remaining <= 0.0:
		slide_exit_braking = true
	if is_sliding:
		for i in get_slide_collision_count():
			var normal := get_slide_collision(i).get_normal()
			if absf(normal.y) < 0.2:
				var bounced := _resolve_slide_wall(incoming, normal)
				velocity.x = bounced.x
				velocity.z = bounced.z
				if not bounced.is_zero_approx():
					slide_direction = bounced.normalized()
				break
	if global_position.y < -20.0:
		_respawn()
	dash_display.set_dash_state(dash_charges, 3, dash_recharge_elapsed / maxf(dash_recharge_seconds, 0.001))

func _movement_grounded() -> bool:
	return is_on_floor()

func _get_dash_direction() -> Vector3:
	if _action_pressed("move_forward"):
		return (global_basis * Basis(Vector3.RIGHT, camera_pitch) * Vector3.FORWARD).normalized()
	var lateral := _input_axis("move_left", "move_right")
	var backward := _action_strength("move_backward")
	var local := Vector3(lateral, 0.0, backward)
	if local.is_zero_approx():
		local = Vector3.FORWARD
	return (global_basis * local).normalized()

func _start_dash() -> bool:
	if dash_charges <= 0 or is_sliding:
		return false
	dash_charges -= 1
	dash_direction = _get_dash_direction()
	dash_forward_fov = _action_pressed("move_forward") or (is_zero_approx(_input_axis("move_left", "move_right")) and not _action_pressed("move_backward"))
	dash_backward_fov = not dash_forward_fov and _action_pressed("move_backward")
	dash_side = 0.0 if dash_forward_fov else _input_axis("move_left", "move_right")
	dash_pendulum_velocity -= dash_side * deg_to_rad(45.0)
	dash_remaining = dash_duration
	velocity = dash_direction * dash_speed
	turn_reversal_braking = false
	slide_exit_braking = false
	slide_pending_yaw = 0.0
	return true

func _update_dash_recharge(delta: float) -> void:
	if dash_charges >= 3:
		dash_recharge_elapsed = 0.0
		return
	dash_recharge_elapsed += delta
	while dash_recharge_elapsed >= maxf(dash_recharge_seconds, 0.001) and dash_charges < 3:
		dash_recharge_elapsed -= maxf(dash_recharge_seconds, 0.001)
		dash_charges += 1
	if dash_charges == 3:
		dash_recharge_elapsed = 0.0

func _slide_speed() -> float:
	return move_speed * slide_speed_multiplier

func _begin_slide(horizontal: Vector3) -> Vector3:
	is_sliding = true
	slide_pending_yaw = 0.0
	slide_resume_steering = false
	slide_exit_braking = false
	slide_reversal_braking = false
	if horizontal.length() <= 0.1:
		slide_direction = -global_basis.z
		return Vector3.ZERO
	slide_direction = horizontal.normalized()
	return slide_direction * maxf(horizontal.length(), _slide_speed())

func _settle_slide_exit(horizontal: Vector3, direction: Vector3, delta: float) -> Vector3:
	var speed := horizontal.length()
	var target_speed := move_speed if not direction.is_zero_approx() else 0.0
	if speed <= target_speed + 0.001:
		slide_exit_braking = false
		return _advance_horizontal_movement(horizontal, direction, 0.0, false, delta)
	var reduced := maxf(target_speed, speed - _braking_rate() * slide_exit_friction_multiplier * delta)
	var result := horizontal.normalized() * reduced
	if not direction.is_zero_approx():
		result = _steer_ground_heading(result, direction, delta)
	if reduced <= target_speed + 0.001:
		slide_exit_braking = false
	return result

func _advance_slide(horizontal: Vector3, input_direction: Vector2, rate: float, mouse_active: bool, reversed: bool, delta: float, mouse_yaw: float = 0.0) -> Vector3:
	var base := _slide_speed()
	if reversed and horizontal.length() > base:
		slide_reversal_braking = true
	var side_input := absf(input_direction.x) > 0.001
	var steering_key := side_input or input_direction.y < 0.0
	var measured_turn_rate := maxf(rate, absf(rad_to_deg(mouse_yaw)) / maxf(delta, 0.000001))
	var sharp_turn := steering_key and mouse_active and measured_turn_rate > slide_sharp_turn_degrees_per_second
	if steering_key:
		slide_pending_yaw += mouse_yaw
	else:
		slide_pending_yaw = 0.0
		# After coasting, pressing a steering key re-engages directional control.
		slide_resume_steering = true
	var can_steer := steering_key and (mouse_active or absf(slide_pending_yaw) > 0.00001 or (slide_resume_steering and input_direction.y < 0.0))
	if can_steer and horizontal.length() > 0.1:
		# Spread camera yaw over a few frames for a small, responsive steering ease.
		var eased_yaw := slide_pending_yaw * (1.0 - exp(-delta / 0.025))
		slide_pending_yaw -= eased_yaw
		horizontal = horizontal.rotated(up_direction, eased_yaw)
		var speed := horizontal.length()
		# Movement keys choose a camera-relative push. Mouse yaw rotates that force,
		# bending existing slide momentum rather than rotating it directly toward the view.
		var steering_input := Vector3(input_direction.x, 0.0, minf(input_direction.y, 0.0))
		if not mouse_active and absf(eased_yaw) <= 0.00001:
			steering_input.x = 0.0
		var push := global_basis * steering_input * move_speed * slide_side_acceleration_multiplier * delta
		var steered := horizontal + push
		if not steered.is_zero_approx():
			horizontal = steered.normalized() * speed
		slide_direction = horizontal.normalized()
		if not slide_reversal_braking and not sharp_turn:
			horizontal = _apply_turn_momentum(horizontal, horizontal.normalized(), rate, delta, turn_momentum_max_speed * slide_speed_multiplier, slide_speed_multiplier)
	if sharp_turn:
		# Excessive flicks scrub speed instead of feeding the normal turn boost.
		var penalty := clampf(measured_turn_rate / maxf(slide_sharp_turn_degrees_per_second, 1.0), 1.0, 4.0)
		return _drain_momentum(horizontal, 0.0, delta * penalty)
	if slide_reversal_braking or not can_steer:
		horizontal = _drain_momentum(horizontal, base, delta)
	if horizontal.length() <= base + 0.001:
		slide_reversal_braking = false
	return horizontal

func _resolve_slide_wall(incoming: Vector3, normal: Vector3) -> Vector3:
	var speed := incoming.length()
	if speed <= 0.001:
		return Vector3.ZERO
	var wall_normal := normal.slide(up_direction).normalized()
	if -incoming.normalized().dot(wall_normal) >= slide_head_on_dot:
		return Vector3.ZERO
	var along := incoming.slide(wall_normal)
	return along.normalized() * speed if not along.is_zero_approx() else Vector3.ZERO

func _update_slide_posture() -> void:
	var low := is_sliding
	if not low and collision.shape.height < standing_height:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = standing_shape
		query.transform = global_transform
		query.transform.origin += up_direction * (standing_height * 0.5 + 0.02)
		query.collision_mask = collision_mask
		query.exclude = [get_rid()]
		low = not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	collision.shape.height = slide_height if low else standing_height
	collision.position.y = collision.shape.height * 0.5

func _braking_rate() -> float:
	return move_speed / maxf(stopping_seconds, 0.001)

func _drain_momentum(horizontal: Vector3, minimum_speed: float, delta: float) -> Vector3:
	var speed := horizontal.length()
	var floor_speed := minf(speed, minimum_speed)
	return horizontal.normalized() * maxf(floor_speed, speed - _braking_rate() * delta)

func _track_move_direction(input_direction: Vector2) -> bool:
	if input_direction.is_zero_approx():
		return false
	var next := input_direction.normalized()
	var changed := not last_move_input.is_zero_approx() and next.dot(last_move_input) < 0.999
	last_move_input = next
	return changed

func _track_mouse_turn_direction(yaw: float) -> bool:
	if absf(yaw) < 0.00001:
		return false
	var next_sign := signf(yaw)
	var reversed := last_mouse_turn_sign != 0.0 and next_sign != last_mouse_turn_sign
	last_mouse_turn_sign = next_sign
	return reversed

func _advance_turn_reversal(horizontal: Vector3, direction: Vector3, rate: float, mouse_active: bool, reversed: bool, delta: float, airborne: bool = false) -> Vector3:
	if airborne:
		# Alternating strafes and mouse turns must not trigger the standing reversal brake.
		turn_reversal_braking = false
		return _advance_air_movement(horizontal, direction, rate, mouse_active, delta)
	if reversed and horizontal.length() > move_speed:
		turn_reversal_braking = true
	var result: Vector3
	if turn_reversal_braking:
		result = _drain_momentum(horizontal, 0.0 if direction.is_zero_approx() else move_speed, delta)
		if not airborne and not direction.is_zero_approx():
			result = _steer_ground_heading(result, direction, delta)
	else:
		result = _advance_air_movement(horizontal, direction, rate, mouse_active, delta) if airborne else _advance_horizontal_movement(horizontal, direction, rate, mouse_active, delta)
	if result.length() <= move_speed + 0.001:
		turn_reversal_braking = false
	return result

func _advance_air_movement(horizontal: Vector3, direction: Vector3, rate: float, mouse_active: bool, delta: float) -> Vector3:
	var local_input := global_basis.inverse() * direction
	if local_input.z > 0.001 or (_has_movement_control() and _action_pressed("move_backward")):
		return _drain_momentum(horizontal, 0.0, delta)
	if not direction.is_zero_approx():
		if mouse_active:
			horizontal = horizontal.rotated(up_direction, air_mouse_yaw)
		var wish := direction.normalized()
		var add_speed := move_speed * minf(direction.length(), 1.0) - horizontal.dot(wish)
		if add_speed > 0.0:
			var matched := mouse_active and absf(local_input.x) > 0.001 and local_input.x * air_mouse_yaw < 0.0
			var acceleration := air_acceleration * (matched_air_strafe_multiplier if matched else 1.0)
			horizontal += wish * minf(add_speed, acceleration * delta)
	# Air momentum coasts freely; strong settling friction begins on landing.
	return horizontal

func _advance_horizontal_movement(horizontal: Vector3, direction: Vector3, rate: float, mouse_active: bool, delta: float) -> Vector3:
	var speed := horizontal.length()
	if direction.is_zero_approx():
		return _drain_momentum(horizontal, 0.0, delta)
	if speed > 0.05 and horizontal.dot(direction) < -0.001:
		return _steer_ground_heading(_drain_momentum(horizontal, move_speed, delta), direction, delta)
	horizontal = _steer_mouse_curve(horizontal, direction, rate if mouse_active else 0.0, delta)
	var accelerated := move_toward(speed, move_speed, move_speed / maxf(acceleration_seconds, 0.001) * delta) if speed < move_speed else speed
	var heading := _steer_ground_heading(horizontal, direction, delta)
	horizontal = heading.normalized() * accelerated
	if not mouse_active:
		return _drain_momentum(horizontal, move_speed, delta)
	horizontal = _apply_turn_momentum(horizontal, direction, rate, delta)
	return _apply_standing_friction(horizontal, true, delta)

func _apply_standing_friction(horizontal: Vector3, moving: bool, delta: float) -> Vector3:
	if not moving:
		return _drain_momentum(horizontal, 0.0, delta)
	var speed := horizontal.length()
	# Normal walking has enough traction to maintain its baseline; excess speed meets ground drag.
	var floor_speed := minf(speed, move_speed)
	var remaining := maxf(floor_speed, speed - move_speed * standing_friction * delta)
	return horizontal.normalized() * remaining

func _steer_ground_heading(horizontal: Vector3, direction: Vector3, delta: float) -> Vector3:
	if horizontal.is_zero_approx():
		return direction.normalized()
	var turn := horizontal.signed_angle_to(direction.normalized(), up_direction)
	var allowance := PI / maxf(ground_turn_seconds, 0.001) * delta
	return horizontal.rotated(up_direction, clampf(turn, -allowance, allowance))

func _update_mouse_turn_speed(yaw_distance: float, delta: float) -> void:
	var measured := absf(rad_to_deg(yaw_distance)) / maxf(delta, 0.000001)
	var blend := 1.0 - exp(-delta / maxf(turn_speed_smoothing_seconds, 0.000001))
	mouse_turn_speed_degrees = lerpf(mouse_turn_speed_degrees, measured, blend)

func _steer_mouse_curve(horizontal: Vector3, direction: Vector3, rate: float, delta: float) -> Vector3:
	if horizontal.length() < 1.0 or direction.is_zero_approx() or rate < 1.0:
		return horizontal
	# Follow a continuous curve without fighting its lateral acceleration each frame.
	# A genuine reversal still goes through the normal momentum braking path.
	if horizontal.normalized().dot(direction.normalized()) < -0.001:
		return horizontal
	var angle := horizontal.signed_angle_to(direction.normalized(), up_direction)
	var allowance := deg_to_rad(maxf(360.0, rate * 1.5)) * delta
	return horizontal.rotated(up_direction, clampf(angle, -allowance, allowance))

func _apply_turn_momentum(horizontal: Vector3, direction: Vector3, rate: float, delta: float, speed_cap: float = -1.0, gain_scale: float = 1.0) -> Vector3:
	var speed := horizontal.length()
	if speed < 1.0 or rate < 1.0 or direction.is_zero_approx():
		return horizontal
	var peak := maxf(turn_peak_degrees_per_second, 1.0)
	var alignment := horizontal.normalized().dot(direction.normalized())
	if alignment < -0.001:
		return _drain_momentum(horizontal, 0.0, delta)
	var cap := maxf(turn_momentum_max_speed if speed_cap < 0.0 else speed_cap, 1.0)
	if speed >= cap:
		return horizontal
	# Tighter continuous curves keep strengthening the gain, including above the reference rate.
	var control := pow(maxf(rate / peak, 0.0), turn_gain_curve)
	var next_speed := cap - (cap - speed) * exp(-turn_momentum_gain * gain_scale * control * delta / cap)
	return horizontal.normalized() * next_speed

func _ensure_death_avatar() -> void:
	if is_instance_valid(avatar): return
	avatar = preload("res://scripts/player/animation/world_character.gd").new()
	avatar.eye_height = standing_camera_height
	add_child(avatar)
	avatar.set_body_layer(1 << 12)
	camera.cull_mask &= ~(1 << 12)

func _revive() -> void:
	death_state.reset()
	var combat := get_node("CombatReceiver")
	combat.health = combat.MAX_HEALTH
	combat.health_meter.reset_health(combat.health)
	combat.hit_remaining = 0.0
	combat.hit_tint.color.a = 0.0
	combat.damage_indicator.hits.clear()
	combat.damage_indicator.queue_redraw()
	get_node("Camera3D/WeaponHolder").reset_combat_state()
	get_node("Camera3D/BladeHolder").reset_combat_state()
	_respawn()
	if is_instance_valid(avatar):
		avatar.reset_turn_in_place(global_rotation.y)
		avatar.update_gun_sequence(false,0.0,1.52,0.0)
		avatar.show()
	reset_physics_interpolation()

func _respawn() -> void:
	dash_charges = 3
	dash_remaining = 0.0
	dash_forward_fov = false
	dash_backward_fov = false
	dash_recharge_elapsed = 0.0
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	pending_mouse_turns.clear()
	mouse_turn_speed_degrees = 0.0
	air_mouse_yaw = 0.0
	last_mouse_turn_sign = 0.0
	turn_reversal_braking = false
	last_move_input = Vector2.ZERO
	is_sliding = false
	slide_exit_braking = false
	slide_reversal_braking = false
	collision.shape.height = standing_height
	collision.position.y = standing_height * 0.5
	camera_pitch = 0.0
	camera_roll = 0.0
	camera.fov = base_camera_fov
	revolver_recoil_active = false
	revolver_recoil_elapsed = 0.0
	revolver_recoil_pitch = 0.0
	revolver_recoil_roll = 0.0
	revolver_recoil_back = 0.0
	_reset_camera_follow()

func _process(delta: float) -> void:
	if is_instance_valid(death_state) and death_state.active:
		death_state.update_view()
		return
	_update_slide_friction_shake(delta, _presentation_velocity(), is_sliding and _presentation_grounded())
	_update_speed_fov(delta, _presentation_velocity())
	_update_revolver_camera_recoil(delta)
	_update_slide_camera(delta)
	_update_dash_camera(delta)
	_update_walk_bob(delta, _presentation_velocity(), _presentation_grounded() and not is_sliding)
	_update_impact_shake(delta)
	_update_camera_follow(delta)
	_update_world_character(delta)

func _presentation_velocity() -> Vector3:
	return get_real_velocity()

func _presentation_grounded() -> bool:
	return is_on_floor()

func _update_world_character(delta: float) -> void:
	if not is_instance_valid(avatar): return
	var health: float = get_node("CombatReceiver").health
	var local_motion := global_basis.inverse() * _presentation_velocity()
	avatar.update_turn_in_place(global_rotation.y, Vector2(local_motion.x, local_motion.z).length(), _presentation_grounded(), is_sliding or dash_remaining > 0.0, health > 0.0 and combat_enabled, delta)
	local_motion = avatar.global_basis.inverse() * _presentation_velocity()
	avatar.update_locomotion(local_motion, _presentation_grounded(), is_sliding, delta, health > 0.0 and combat_enabled, dash_remaining > 0.0, avatar.global_basis.inverse() * dash_direction)
	var blade := $Camera3D/BladeHolder
	avatar.update_sword_swing(blade.swing_active and health > 0.0 and combat_enabled, blade.swing_elapsed, blade.swing_index, delta)
	var animation_enabled := health > 0.0 and combat_enabled
	avatar.update_sword_parry(blade.parry_active and animation_enabled, blade.parry_success_active and animation_enabled, blade.parry_success_elapsed if blade.parry_success_active else blade.parry_elapsed, delta)
	var gun := $Camera3D/WeaponHolder
	avatar.update_gun_sequence(gun.sequence_active and animation_enabled, gun.sequence_elapsed, gun.total_seconds, delta)
	avatar.update_aim(camera_pitch, global_basis.x, delta)


func _update_speed_fov(delta: float, motion: Vector3) -> void:
	var excess_speed := maxf(motion.length() - move_speed, 0.0)
	var boost := clampf(excess_speed * maxf(speed_fov_degrees_per_unit, 0.0), 0.0, maxf(speed_fov_max_boost, 0.0))
	var slide_offset := maxf(slide_fov_reduction, 0.0) if is_sliding else 0.0
	var target := clampf(base_camera_fov - slide_offset + boost, 1.0, 179.0)
	camera.fov = lerpf(camera.fov, target, 1.0 - exp(-maxf(speed_fov_response, 0.0) * delta))

func _update_dash_camera(delta: float) -> void:
	var target := -dash_side * deg_to_rad(side_dash_tilt_degrees) if dash_remaining > 0.0 else 0.0
	var remaining := minf(delta, 0.1)
	while remaining > 0.0:
		var step := minf(remaining, 1.0 / 240.0)
		dash_pendulum_velocity += ((target - dash_pendulum_angle) * side_dash_spring_stiffness - dash_pendulum_velocity * side_dash_spring_damping) * step
		dash_pendulum_angle += dash_pendulum_velocity * step
		remaining -= step

func _update_slide_camera(delta: float) -> void:
	var low: bool = collision.shape.height < standing_height
	camera_eye_height = lerpf(camera_eye_height, slide_camera_height if low else standing_camera_height, 1.0 - exp(-slide_camera_response * delta))
	var target := -clampf(slide_mouse_turn_rate / deg_to_rad(720.0), -1.0, 1.0) * deg_to_rad(slide_pendulum_degrees) if is_sliding else 0.0
	var remaining := minf(delta, 0.1)
	while remaining > 0.0:
		var step := minf(remaining, 1.0 / 120.0)
		slide_pendulum_velocity += ((target - slide_pendulum_angle) * slide_pendulum_stiffness - slide_pendulum_velocity * slide_pendulum_damping) * step
		slide_pendulum_angle += slide_pendulum_velocity * step
		remaining -= step

func _update_walk_bob(delta: float, motion: Vector3, grounded: bool) -> void:
	var horizontal := Vector3(motion.x, 0.0, motion.z)
	var speed := horizontal.length()
	var target_offset := Vector3.ZERO
	var target_angles := Vector3.ZERO
	if grounded and speed > 0.1:
		var ratio := speed / maxf(move_speed, 0.001)
		var strength := clampf(ratio, 0.0, 1.3)
		walk_bob_phase = fposmod(walk_bob_phase + TAU * walk_bob_frequency * clampf(ratio, 0.0, 1.5) * delta, TAU)
		var local_direction := global_basis.inverse() * horizontal.normalized()
		var sway := sin(walk_bob_phase)
		var step := sin(walk_bob_phase * 2.0)
		target_offset = Vector3(sway * walk_bob_horizontal * (0.6 + 0.4 * absf(local_direction.x)) + step * 0.004 * local_direction.x, step * walk_bob_vertical, sway * 0.008 * local_direction.z) * strength
		target_angles = Vector3(deg_to_rad(0.06) * step * local_direction.z, 0.0, deg_to_rad(0.12) * sway + deg_to_rad(0.2) * local_direction.x) * strength
	var blend := 1.0 - exp(-walk_bob_smoothing * delta)
	walk_bob_offset = walk_bob_offset.lerp(target_offset, blend)
	walk_bob_angles = walk_bob_angles.lerp(target_angles, blend)

func _update_slide_friction_shake(delta: float, motion: Vector3, floor_contact: bool) -> void:
	var speed := Vector2(motion.x, motion.z).length()
	var target := clampf(speed / maxf(slide_shake_full_speed, 0.001), 0.0, 1.0) if floor_contact else 0.0
	var response := maxf(slide_shake_ramp_response, 0.0) if target > slide_shake_speed_ratio else 8.0
	slide_shake_speed_ratio = lerpf(slide_shake_speed_ratio, target, 1.0 - exp(-response * delta))
	if target == 0.0 and slide_shake_speed_ratio < 0.002:
		slide_shake_speed_ratio = 0.0
	var ramp := pow(clampf(slide_shake_speed_ratio, 0.0, 1.0), 2.0)
	slide_shake_strength = ramp * maxf(slide_shake_max_strength, 0.0)
	var frequency_scale := lerpf(0.04, 1.0, ramp)
	slide_shake_phase = fposmod(slide_shake_phase + delta * maxf(slide_shake_frequency, 0.0) * frequency_scale, 4096.0)
	var t := slide_shake_phase * TAU
	# A slower main motion with soft secondary ripples keeps friction movement organic.
	slide_shake_motion = Vector3(
		sin(t) * 0.85 + sin(t * 1.71) * 0.15,
		sin(t * 1.23 + 1.4) * 0.85 + sin(t * 2.13) * 0.15,
		sin(t * 0.93 + 2.1) * 0.85 + sin(t * 1.87) * 0.15
	) * slide_shake_strength

func _update_camera_follow(_delta: float) -> void:
	var shake_offset := (slide_shake_motion * slide_camera_shake_distance + impact_shake_motion * impact_shake_distance) * _camera_shake_scale()
	camera.global_position = get_global_transform_interpolated().origin + up_direction * camera_eye_height + global_basis.z * revolver_recoil_back + global_basis * (walk_bob_offset + shake_offset + Vector3(slide_pendulum_angle * 0.12 - dash_pendulum_angle * 0.35, 0, 0))
	_sync_camera_orientation()

func _sync_camera_orientation() -> void:
	var shake_angles := (slide_shake_motion * slide_camera_shake_degrees + impact_shake_motion * impact_shake_degrees) * (PI / 180.0) * _camera_shake_scale()
	camera.global_basis = global_basis * Basis.from_euler(Vector3(camera_pitch + revolver_recoil_pitch + walk_bob_angles.x, 0, camera_roll + revolver_recoil_roll + walk_bob_angles.z + slide_pendulum_angle + dash_pendulum_angle) + shake_angles)

## The Screen shake setting covers impact shake and slide camera vibration;
## the hands' own slide vibration is not camera shake and stays on.
func screen_shake_enabled() -> bool:
	return not is_instance_valid(graphics_settings) or bool(graphics_settings.values.get("screen_shake", true))

func _camera_shake_scale() -> float:
	return 1.0 if screen_shake_enabled() else 0.0

func add_impact_shake(trauma: float) -> void:
	if trauma <= 0.0 or not screen_shake_enabled():
		return
	if impact_trauma <= 0.0:
		impact_shake_phase = 0.9 # Start away from the sines' shared zero crossing.
	impact_trauma = clampf(impact_trauma + trauma, 0.0, 1.0)

func _update_impact_shake(delta: float) -> void:
	if impact_trauma <= 0.0:
		impact_shake_motion = Vector3.ZERO
		return
	impact_trauma = maxf(impact_trauma - impact_shake_decay * delta, 0.0)
	impact_shake_phase = fposmod(impact_shake_phase + delta * impact_shake_frequency * TAU, 4096.0)
	var t := impact_shake_phase
	# Incommensurate sines: jittery, but smooth and repeatable between runs.
	impact_shake_motion = Vector3(
		sin(t) * 0.6 + sin(t * 2.37 + 1.3) * 0.4,
		sin(t * 1.21 + 2.1) * 0.6 + sin(t * 2.91) * 0.4,
		sin(t * 0.87 + 0.7) * 0.6 + sin(t * 2.53 + 2.6) * 0.4
	) * impact_trauma * impact_trauma

func _on_impact_damage(amount: float) -> void:
	if amount >= big_hit_damage:
		add_impact_shake(clampf(amount / 100.0, 0.35, 0.7))

func _on_kill_confirmed() -> void:
	HIT_STOP.trigger(get_tree())

func _reset_camera_follow() -> void:
	slide_shake_phase = 0.0
	slide_shake_strength = 0.0
	slide_shake_motion = Vector3.ZERO
	slide_shake_speed_ratio = 0.0
	dash_side = 0.0
	dash_pendulum_angle = 0.0
	dash_pendulum_velocity = 0.0
	walk_bob_phase = 0.0
	walk_bob_offset = Vector3.ZERO
	walk_bob_angles = Vector3.ZERO
	slide_mouse_turn_rate = 0.0
	slide_pendulum_angle = 0.0
	slide_pendulum_velocity = 0.0
	impact_trauma = 0.0
	impact_shake_motion = Vector3.ZERO
	get_global_transform_interpolated()
	reset_physics_interpolation()
	camera_eye_height = standing_camera_height
	camera.global_position = global_position + up_direction * camera_eye_height
	_sync_camera_orientation()


func _start_revolver_camera_recoil() -> void:
	revolver_recoil_elapsed = 0.0
	revolver_recoil_active = true


func _update_revolver_camera_recoil(delta: float) -> void:
	if not revolver_recoil_active:
		return
	revolver_recoil_elapsed += delta
	var duration := maxf(revolver_recoil_duration, 0.001)
	var kick_seconds := minf(0.025, duration * 0.25)
	var weight := 0.0
	if revolver_recoil_elapsed >= duration:
		revolver_recoil_active = false
	elif revolver_recoil_elapsed < kick_seconds:
		var progress := revolver_recoil_elapsed / kick_seconds
		weight = 1.0 - pow(1.0 - progress, 3.0)
	else:
		var recover := (revolver_recoil_elapsed - kick_seconds) / (duration - kick_seconds)
		weight = (1.0 - smoothstep(0.0, 1.0, recover)) * cos(recover * PI * 0.75)
	# Add visual offsets, never modify the player's underlying mouse-look angles.
	revolver_recoil_pitch = deg_to_rad(revolver_recoil_pitch_degrees) * weight
	revolver_recoil_roll = -deg_to_rad(revolver_recoil_roll_degrees) * weight
	revolver_recoil_back = revolver_recoil_distance * weight
