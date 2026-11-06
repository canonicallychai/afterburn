extends CharacterBody3D

@export_group("Ground movement")
@export var move_speed: float = 15.0

@export_group("Air movement")
@export var air_acceleration: float = 90.0
@export var air_braking: float = 90.0
@export var gravity: float = 48.0
@export var terminal_fall_speed: float = 68.75

@export_group("Jump")
@export var jump_velocity: float = 10.0
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12

@export_group("Wall friction")
@export var wall_slide_fall_speed: float = 6.0
@export var wall_friction_deceleration: float = 90.0

@export_group("Wall run")
@export var wall_run_speed: float = 16.0
@export var wall_run_min_entry_speed: float = 8.0
@export var wall_run_duration: float = 1.5
@export var wall_run_gravity: float = 5.0
@export var wall_run_max_fall_speed: float = 3.0
@export var wall_run_camera_tilt: float = 12.0
@export var wall_run_camera_tilt_speed: float = 90.0

@export_group("Wall jump")
@export var wall_jump_push_speed: float = 20.0
@export var wall_jump_push_duration: float = 0.18

@export_group("Look")
@export var mouse_sensitivity: float = 0.002

@export_group("Dynamic FOV")
@export var dash_fov_boost: float = 18.0
@export var dash_jump_fov_boost: float = 18.0
@export var air_dash_exit_fov_boost: float = 6.0
@export var slide_fov_boost: float = 9.0
@export var ramp_slide_fov_boost: float = 14.0
@export var dash_slide_fov_boost: float = 18.0
@export var boosted_dash_slide_fov_boost: float = 22.0
@export var wall_run_fov_boost: float = 14.0
@export var wall_jump_fov_boost: float = 12.0
@export var ground_pound_fov_boost: float = 26.0
@export var fov_transition_speed: float = 12.0

@export_group("Weapon camera recoil")
@export var revolver_recoil_pitch_degrees: float = 6.0
@export var revolver_recoil_roll_degrees: float = 1.0
@export var revolver_recoil_distance: float = 0.045
@export var revolver_recoil_duration: float = 0.24

@export_group("Slide")
@export var slide_min_entry_speed: float = 6.0
@export var slide_speed: float = 23.76
@export var slide_friction_seconds: float = 8.0
@export var slide_turn_friction: float = 0.05
@export_range(0.0, 90.0) var slide_steer_angle_degrees: float = 15.0
@export var slide_steer_speed_degrees: float = 120.0
@export var slide_camera_follow_speed: float = 5.0
@export var slide_camera_tilt: float = 3.0
@export var slide_camera_tilt_speed: float = 60.0
@export var slide_mouse_tilt_degrees: float = 4.0
@export var slide_mouse_tilt_spring: float = 240.0
@export var slide_mouse_tilt_damping: float = 22.0
@export var dash_slide_speed_multiplier: float = 1.4
@export var slide_wall_cancel_seconds: float = 0.3
@export var ramp_slide_speed_multiplier: float = 1.1
@export var uphill_slide_deceleration: float = 18.0
@export var slide_height: float = 0.9
@export var slide_camera_height: float = 0.7
@export var slide_camera_transition_speed: float = 20.0

@export_group("Ground pound")
@export var ground_pound_speed: float = 81.25
@export var ground_pound_shake_strength: float = 0.3
@export var ground_pound_shake_duration: float = 0.22

@export_group("Dash")
@export var dash_speed: float = 90.0
@export var dash_duration: float = 0.15
@export var ground_dash_jump_window: float = 0.2
@export var ground_dash_jump_speed: float = 25.0
@export var dash_recharge_seconds: float = 1.0
@export var air_dash_push_speed: float = 6.0

const MAX_DASH_CHARGES: int = 3
const MAX_WALL_JUMPS: int = 3
var dash_charges: int = MAX_DASH_CHARGES
var dash_recharge_elapsed: float = 0.0
var dash_remaining: float = 0.0
var ground_dash_jump_remaining: float = 0.0
var dash_started_grounded: bool = false
var dash_direction: Vector3 = Vector3.FORWARD

@onready var dash_display = $HUD/DashBars
@onready var camera: Camera3D = $Camera3D
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var wall_probe_left: RayCast3D = $WallProbeLeft
@onready var wall_probe_right: RayCast3D = $WallProbeRight
@onready var combat_receiver: Node = get_node_or_null("CombatReceiver")

var is_wall_running: bool = false
var wall_run_remaining: float = 0.0
var wall_run_normal: Vector3 = Vector3.ZERO
var wall_run_direction: Vector3 = Vector3.ZERO
var wall_run_surface: Object = null
var wall_run_blocked_surface: Object = null
var wall_run_used: bool = false
var wall_run_transfer_surface: Object = null
var wall_run_transfer_normal: Vector3 = Vector3.ZERO
var wall_jump_along_velocity: Vector3 = Vector3.ZERO

var spawn_transform: Transform3D
var coyote_remaining: float = 0.0
var jump_buffer_remaining: float = 0.0
var wall_jump_push_remaining: float = 0.0
var wall_jumps_used: int = 0
var wall_jump_direction: Vector3 = Vector3.ZERO
var is_sliding: bool = false
var is_crouching: bool = false
var current_slide_speed: float = 0.0
var slide_friction_elapsed: float = 0.0
var is_dash_sliding: bool = false
var slide_wall_elapsed: float = 0.0
var slide_wall_normal: Vector3 = Vector3.ZERO
var slide_wall_head_on: bool = false
var slide_requires_release: bool = false
var is_ground_pounding: bool = false
var standing_height: float = 1.8
var standing_camera_height: float = 1.65
var standing_shape: CapsuleShape3D
var slide_direction: Vector3 = Vector3.FORWARD
var slide_steer_angle: float = 0.0
var slide_mouse_turn_rate: float = 0.0
var slide_mouse_tilt: float = 0.0
var slide_mouse_tilt_velocity: float = 0.0
var ramp_slide_boost_active: bool = false
var ground_pound_shake_remaining: float = 0.0
var base_camera_fov: float = 90.0
var camera_eye_height: float = 1.65
var camera_eye_target: float = 1.65
var camera_pitch: float = 0.0
var camera_roll: float = 0.0
var revolver_recoil_elapsed: float = 0.0
var revolver_recoil_active: bool = false
var revolver_recoil_pitch: float = 0.0
var revolver_recoil_roll: float = 0.0
var revolver_recoil_back: float = 0.0
var airborne_fov_boost: float = 0.0


func _ready() -> void:
	spawn_transform = global_transform
	# Each player needs its own mutable collider.
	collision.shape = collision.shape.duplicate()
	standing_height = collision.shape.height
	standing_camera_height = camera.position.y
	camera_eye_height = standing_camera_height
	camera_eye_target = standing_camera_height
	camera_pitch = camera.rotation.x
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	base_camera_fov = camera.fov
	standing_shape = collision.shape.duplicate()
	var revolver := camera.get_node_or_null("WeaponHolder")
	if revolver != null and revolver.has_signal("shot_fired"):
		revolver.connect("shot_fired", _start_revolver_camera_recoil)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_reset_camera_follow()


func _process(delta: float) -> void:
	_update_revolver_camera_recoil(delta)
	_update_camera_follow(delta)
	_update_movement_camera_tilt(delta)
	_update_impact_camera_shake(delta)
	_update_dynamic_fov(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead():
		if event.is_action_pressed("jump"):
			_respawn_from_death()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera_pitch = clampf(camera_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))
		_sync_camera_orientation()


func _physics_process(delta: float) -> void:
	if _is_dead():
		velocity = Vector3.ZERO
		return
	slide_mouse_turn_rate = 0.0
	ground_dash_jump_remaining = maxf(ground_dash_jump_remaining - delta, 0.0)
	wall_jump_push_remaining = maxf(wall_jump_push_remaining - delta, 0.0)
	var was_dashing := dash_remaining > 0.0
	dash_remaining = maxf(dash_remaining - delta, 0.0)
	if was_dashing and dash_remaining <= 0.0:
		if dash_started_grounded and is_on_floor():
			ground_dash_jump_remaining = ground_dash_jump_window
		if not is_on_floor():
			airborne_fov_boost = air_dash_exit_fov_boost
			velocity.x = dash_direction.x * air_dash_push_speed
			velocity.z = dash_direction.z * air_dash_push_speed
	var grounded := is_on_floor()
	if not grounded:
		ground_dash_jump_remaining = 0.0
	if grounded:
		airborne_fov_boost = 0.0
		wall_run_used = false
		wall_run_transfer_surface = null
		wall_run_transfer_normal = Vector3.ZERO
		wall_jumps_used = 0
		wall_jump_push_remaining = 0.0
	coyote_remaining = coyote_time if grounded else maxf(coyote_remaining - delta, 0.0)
	jump_buffer_remaining = maxf(jump_buffer_remaining - delta, 0.0)

	var input_direction := Vector2.ZERO
	if _has_movement_control():
		input_direction = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		if Input.is_action_just_pressed("jump"):
			jump_buffer_remaining = jump_buffer_time
	else:
		jump_buffer_remaining = 0.0

	if not Input.is_action_pressed("slide"):
		slide_requires_release = false

	# Wall jumps use a fresh press; wall running activates automatically.
	var wall_jump_requested := _has_movement_control() and Input.is_action_just_pressed("jump")

	var direction := global_transform.basis * Vector3(input_direction.x, 0.0, input_direction.y)
	if _has_movement_control() and Input.is_action_just_pressed("dash") and dash_charges > 0 and not is_sliding:
		_end_wall_run(true)
		wall_run_transfer_surface = null
		dash_direction = direction.normalized() if not direction.is_zero_approx() else -global_transform.basis.z.normalized()
		wall_jump_push_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		dash_started_grounded = grounded
		airborne_fov_boost = 0.0
		dash_remaining = dash_duration
		dash_charges -= 1
		# Dashing ends the slide; holding Ctrl cannot resume it afterward.
		_end_slide()
		is_crouching = false
		slide_steer_angle = 0.0
		is_dash_sliding = false
		slide_wall_elapsed = 0.0
		slide_wall_head_on = false
		is_ground_pounding = false

	# A fresh slide press cancels a grounded dash immediately.
	if _has_movement_control() and grounded and Input.is_action_just_pressed("slide") and dash_remaining > 0.0 and not slide_requires_release:
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		var dash_entry_speed := Vector2(velocity.x, velocity.z).length()
		if dash_entry_speed < slide_min_entry_speed:
			dash_entry_speed = dash_speed
		_begin_slide(dash_direction * dash_entry_speed, true)

	# start ground pound on fresh midair ctrl press
	if _has_movement_control() and not grounded and Input.is_action_just_pressed("slide"):
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		wall_jump_push_remaining = 0.0
		_end_wall_run(true)
		wall_run_transfer_surface = null
		airborne_fov_boost = 0.0
		is_ground_pounding = true
		is_sliding = false
		ramp_slide_boost_active = false
		coyote_remaining = 0.0

	# prevent buffered jumps during gp
	if is_ground_pounding:
		jump_buffer_remaining = 0.0

	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var slide_requested := _has_movement_control() and Input.is_action_pressed("slide") and not slide_requires_release
	is_crouching = slide_requested and grounded and dash_remaining <= 0.0 and not is_ground_pounding
	if not slide_requested:
		_end_slide()
	elif grounded and not is_sliding and dash_remaining <= 0.0 and Input.is_action_just_pressed("slide") and horizontal_velocity.length() >= slide_min_entry_speed:
		_begin_slide(horizontal_velocity, false)

	_update_slide_posture(delta)
	var wall_contact_normal := get_wall_normal() if is_on_wall() else Vector3.ZERO
	if is_wall_running:
		var running_wall := _get_current_wall_hit()
		if not running_wall.is_empty():
			wall_contact_normal = running_wall["normal"]
	var wall_jumping: bool = _has_movement_control() and wall_jumps_used < MAX_WALL_JUMPS and not grounded and not wall_contact_normal.is_zero_approx() and wall_jump_requested and wall_jump_push_remaining <= 0.0 and (collision.shape.height >= standing_height or _can_stand())
	var ground_dash_jumping: bool = _has_movement_control() and dash_charges > 0 and grounded and dash_started_grounded and (dash_remaining > 0.0 or ground_dash_jump_remaining > 0.0) and Input.is_action_just_pressed("jump") and (collision.shape.height >= standing_height or _can_stand())
	var jumping: bool = wall_jumping or ground_dash_jumping or dash_remaining <= 0.0 and jump_buffer_remaining > 0.0 and coyote_remaining > 0.0 and (collision.shape.height >= standing_height or _can_stand())
	if ground_dash_jumping:
		airborne_fov_boost = dash_jump_fov_boost
		dash_charges -= 1
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
	if wall_jumping:
		airborne_fov_boost = 0.0
		wall_jump_along_velocity = Vector3.ZERO
		if is_wall_running:
			# A jump from a run permits one transfer to a genuinely opposite wall.
			wall_run_transfer_surface = wall_run_surface
			wall_run_transfer_normal = wall_run_normal
			wall_jump_along_velocity = wall_run_direction * maxf(wall_run_speed, horizontal_velocity.dot(wall_run_direction))
		else:
			wall_run_transfer_surface = null
		_end_wall_run(true)
		wall_jumps_used += 1
		wall_jump_direction = wall_contact_normal.slide(up_direction).normalized()
		wall_jump_push_remaining = wall_jump_push_duration
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		is_ground_pounding = false
	var slide_hopping: bool = jumping and is_sliding and slide_requested and not wall_jumping and not ground_dash_jumping
	if jumping and not slide_hopping:
		_end_slide()
	if jumping:
		is_crouching = false
	_update_wall_run_state(grounded, direction, horizontal_velocity, delta, jumping)
	if not is_sliding:
		slide_wall_elapsed = 0.0
		slide_wall_head_on = false
		is_dash_sliding = false
		ramp_slide_boost_active = false
	if dash_remaining > 0.0:
		# Cubic easing front-loads speed and flattens to a gentle finish.
		# The normalized curve keeps dash_speed as the average speed.
		var remaining_fraction := clampf(dash_remaining / dash_duration, 0.0, 1.0)
		var speed_multiplier := (1.0 + 0.8 * pow(remaining_fraction, 3.0)) / 1.2
		horizontal_velocity = dash_direction * dash_speed * speed_multiplier
	elif is_ground_pounding:
		horizontal_velocity = Vector3.ZERO
	elif is_wall_running:
		var along_speed := maxf(wall_run_speed, horizontal_velocity.dot(wall_run_direction))
		horizontal_velocity = wall_run_direction * along_speed
	elif is_sliding:
		var previous_slide_direction := slide_direction
		var steer_input := Input.get_axis("move_left", "move_right") if _has_movement_control() else 0.0
		var target_angle := -steer_input * deg_to_rad(slide_steer_angle_degrees)
		var next_angle := move_toward(slide_steer_angle, target_angle, deg_to_rad(slide_steer_speed_degrees) * delta)
		# Apply only the steering change, preserving collision deflection and stopped slides.
		slide_direction = slide_direction.rotated(up_direction, next_angle - slide_steer_angle)
		slide_steer_angle = next_angle
		if _has_movement_control() and Input.is_action_pressed("move_forward") and not slide_direction.is_zero_approx():
			# Follow camera yaw only; retain A/D offset and never restart a stopped slide.
			var camera_forward := -camera.global_transform.basis.z.slide(up_direction)
			if not camera_forward.is_zero_approx():
				var follow_direction := camera_forward.normalized().rotated(up_direction, slide_steer_angle)
				var turn_angle := slide_direction.signed_angle_to(follow_direction, up_direction)
				var follow_weight := 1.0 - exp(-slide_camera_follow_speed * delta)
				var camera_turn := turn_angle * follow_weight
				slide_mouse_turn_rate = camera_turn / maxf(delta, 0.001)
				slide_direction = slide_direction.rotated(up_direction, camera_turn).normalized()
		var turned_angle := 0.0
		if not previous_slide_direction.is_zero_approx() and not slide_direction.is_zero_approx():
			turned_angle = absf(previous_slide_direction.signed_angle_to(slide_direction, up_direction))
		current_slide_speed *= exp(-slide_turn_friction * turned_angle)
		if grounded and not slide_hopping:
			current_slide_speed = _apply_slide_friction(current_slide_speed, delta)
			if get_floor_angle() > deg_to_rad(1.0):
				var downhill_direction := get_floor_normal().slide(up_direction).normalized()
				var downhill_alignment := slide_direction.dot(downhill_direction)
				if downhill_alignment > 0.001 and not ramp_slide_boost_active:
					current_slide_speed *= ramp_slide_speed_multiplier
					ramp_slide_boost_active = true
				elif downhill_alignment < -0.001:
					current_slide_speed = maxf(current_slide_speed - uphill_slide_deceleration * -downhill_alignment * delta, 0.0)
		horizontal_velocity = slide_direction * current_slide_speed
		if grounded:
			velocity.y = 0.0
		if current_slide_speed <= 0.1 and not is_on_wall() and slide_wall_elapsed <= 0.0:
			horizontal_velocity = Vector3.ZERO
			_end_slide()
	elif grounded:
		# Ground input still changes speed immediately, without momentum.
		horizontal_velocity = Vector3.ZERO if is_crouching or collision.shape.height < standing_height else direction * move_speed
		velocity.y = 0.0
	elif not input_direction.is_zero_approx():
		horizontal_velocity = _steer_in_air(horizontal_velocity, direction, delta)

	if jumping and grounded and dash_remaining <= 0.0 and not slide_hopping:
		horizontal_velocity = dash_direction * ground_dash_jump_speed if ground_dash_jumping else direction * move_speed

	if wall_jump_push_remaining > 0.0 and not grounded:
		# Briefly preserve the launch so steering cannot erase the wall boost.
		horizontal_velocity = wall_jump_direction * wall_jump_push_speed + wall_jump_along_velocity

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if dash_remaining > 0.0:
		# Hold altitude throughout the dash, even when entered while falling.
		velocity.y = 0.0
	elif jumping:
		ground_dash_jump_remaining = 0.0
		if not slide_hopping:
			_end_slide()
		_update_slide_posture(delta)
		velocity.y = jump_velocity
		jump_buffer_remaining = 0.0
		coyote_remaining = 0.0
	elif is_ground_pounding:
		velocity.y = -ground_pound_speed
	elif is_wall_running:
		velocity.y = maxf(velocity.y - wall_run_gravity * delta, -wall_run_max_fall_speed)
	elif not grounded:
		velocity.y = maxf(velocity.y - gravity * delta, -terminal_fall_speed)
		var wall_friction_active := is_on_wall() and (is_sliding or direction.dot(get_wall_normal()) < -0.1)
		if wall_friction_active and velocity.y < -wall_slide_fall_speed and wall_jump_push_remaining <= 0.0:
			# Sliding contact also brakes falling without requiring directional input.
			velocity.y = move_toward(velocity.y, -wall_slide_fall_speed, wall_friction_deceleration * delta)

	move_and_slide()
	if is_wall_running and (is_on_floor() or _get_current_wall_hit().is_empty()):
		_end_wall_run(not is_on_floor())
	if grounded and not is_on_floor() and is_sliding and not jumping and not ramp_slide_boost_active and dash_remaining <= 0.0:
		# Earn a ledge boost once; hopping never repeatedly multiplies velocity.
		ramp_slide_boost_active = true
		velocity.x *= ramp_slide_speed_multiplier
		velocity.z *= ramp_slide_speed_multiplier
		current_slide_speed = Vector2(velocity.x, velocity.z).length()
	if not grounded and is_on_floor():
		airborne_fov_boost = 0.0
		wall_jump_push_remaining = 0.0
		if dash_remaining <= 0.0 and not is_sliding:
			# Landing clears airborne momentum before the next ground movement tick.
			velocity.x = 0.0
			velocity.z = 0.0
	# end gp upon colliding with floor
	if is_ground_pounding and is_on_floor():
		ground_pound_shake_remaining = ground_pound_shake_duration
		is_ground_pounding = false
		# Require a new Ctrl press instead of sliding from the pound input.
		slide_requires_release = Input.is_action_pressed("slide")
		velocity.y = 0.0
	if is_sliding and dash_remaining <= 0.0:
		# Count only continuous wall contact while horizontal movement is blocked.
		var remaining_motion := Vector3(velocity.x, 0.0, velocity.z)
		# Collisions may remove momentum; never restore it to an old target speed.
		current_slide_speed = minf(current_slide_speed, remaining_motion.length())
		var actual_motion := get_position_delta().slide(up_direction)
		if is_on_wall():
			slide_wall_normal = get_wall_normal()
			if not slide_direction.is_zero_approx():
				# Only impacts within roughly 26 degrees of straight into the wall count.
				slide_wall_head_on = slide_direction.dot(-slide_wall_normal) >= 0.9
		# Probe retained contact because a stopped slide has no velocity into the wall.
		var touching_wall := is_on_wall() or (slide_wall_elapsed > 0.0 and test_move(global_transform, -slide_wall_normal * 0.03))
		var blocked_by_wall := touching_wall and slide_wall_head_on and actual_motion.length() <= 0.1 * delta
		slide_wall_elapsed = slide_wall_elapsed + delta if blocked_by_wall else 0.0
		if remaining_motion.length() <= 0.1:
			# A stopped slide loses its boosts; glancing wall motion retains them.
			ramp_slide_boost_active = false
			is_dash_sliding = false
		slide_direction = remaining_motion.normalized() if remaining_motion.length() > 0.1 else Vector3.ZERO
		if slide_wall_elapsed >= slide_wall_cancel_seconds:
			_end_slide()
			is_crouching = false
			slide_requires_release = true
			slide_wall_head_on = false
			slide_wall_elapsed = 0.0
			ramp_slide_boost_active = false
			_update_slide_posture(delta)

	if global_position.y < -20.0:
		_end_wall_run(false)
		wall_run_blocked_surface = null
		wall_run_used = false
		wall_run_transfer_surface = null
		wall_run_transfer_normal = Vector3.ZERO
		global_transform = spawn_transform
		velocity = Vector3.ZERO
		camera_pitch = 0.0
		camera_roll = 0.0
		revolver_recoil_active = false
		revolver_recoil_pitch = 0.0
		revolver_recoil_roll = 0.0
		revolver_recoil_back = 0.0
		slide_mouse_turn_rate = 0.0
		slide_mouse_tilt = 0.0
		slide_mouse_tilt_velocity = 0.0
		camera.fov = base_camera_fov
		airborne_fov_boost = 0.0
		ground_pound_shake_remaining = 0.0
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		coyote_remaining = 0.0
		jump_buffer_remaining = 0.0
		wall_jumps_used = 0
		wall_jump_push_remaining = 0.0
		slide_wall_elapsed = 0.0
		slide_requires_release = false
		slide_wall_head_on = false
		_end_slide()
		is_crouching = false
		is_ground_pounding = false
		ramp_slide_boost_active = false
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		dash_charges = MAX_DASH_CHARGES
		dash_recharge_elapsed = 0.0
		_update_slide_posture(1.0)
		_reset_camera_follow()

	_update_dash_recharge(delta)
	dash_display.set_dash_state(dash_charges, MAX_DASH_CHARGES, dash_recharge_elapsed / dash_recharge_seconds)


func _update_dash_recharge(delta: float) -> void:
	if dash_charges >= MAX_DASH_CHARGES:
		dash_recharge_elapsed = 0.0
		return
	dash_recharge_elapsed += delta
	while dash_recharge_elapsed >= dash_recharge_seconds and dash_charges < MAX_DASH_CHARGES:
		dash_recharge_elapsed -= dash_recharge_seconds
		dash_charges += 1
	if dash_charges == MAX_DASH_CHARGES:
		dash_recharge_elapsed = 0.0


func _update_slide_posture(_delta: float) -> void:
	var stay_low: bool = is_sliding or is_crouching or (collision.shape.height < standing_height and not _can_stand())
	var height := slide_height if stay_low else standing_height
	collision.shape.height = height
	collision.position.y = height * 0.5
	camera_eye_target = slide_camera_height if stay_low else standing_camera_height


func _can_stand() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing_shape
	query.transform = global_transform
	# Lift the query slightly to avoid counting the floor as an obstruction.
	query.transform.origin += up_direction * (standing_height * 0.5 + 0.02)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _has_movement_control() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _is_dead() -> bool:
	return combat_receiver != null and bool(combat_receiver.get("is_dead"))


func _respawn_from_death() -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	camera_pitch = 0.0
	camera_roll = 0.0
	revolver_recoil_active = false
	revolver_recoil_pitch = 0.0
	revolver_recoil_roll = 0.0
	revolver_recoil_back = 0.0
	camera.fov = base_camera_fov
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	airborne_fov_boost = 0.0
	ground_pound_shake_remaining = 0.0
	coyote_remaining = 0.0
	jump_buffer_remaining = 0.0
	wall_jumps_used = 0
	wall_jump_push_remaining = 0.0
	_end_wall_run(false)
	wall_run_blocked_surface = null
	wall_run_used = false
	wall_run_transfer_surface = null
	wall_run_transfer_normal = Vector3.ZERO
	slide_wall_elapsed = 0.0
	slide_requires_release = false
	slide_wall_head_on = false
	_end_slide()
	is_crouching = false
	is_ground_pounding = false
	dash_remaining = 0.0
	ground_dash_jump_remaining = 0.0
	dash_charges = MAX_DASH_CHARGES
	dash_recharge_elapsed = 0.0
	_update_slide_posture(1.0)
	_reset_camera_follow()
	combat_receiver.call("respawn")


func _find_wall(wish_direction: Vector3, required_surface: Object = null) -> Dictionary:
	for probe in [wall_probe_left, wall_probe_right]:
		if not probe.is_colliding():
			continue
		var surface: Object = probe.get_collider()
		if surface == wall_run_blocked_surface:
			continue
		if required_surface != null and surface != required_surface:
			continue
		var normal: Vector3 = probe.get_collision_normal()

		#reject floors/ceilings/ramps
		if absf(normal.y) > 0.2:
			continue
		var flat_normal := Vector3(normal.x, 0.0, normal.z).normalized()
		if flat_normal.is_zero_approx():
			continue

		#project movement onto wall
		var along_wall := wish_direction.slide(flat_normal)
		along_wall.y = 0.0

		#reject near head on approaches
		if along_wall.length() < 0.4:
			continue

		return {
			"surface": surface,
			"normal": flat_normal,
			"direction": along_wall.normalized()
		}
	return {}


func _get_current_wall_hit() -> Dictionary:
	if not is_instance_valid(wall_run_surface):
		return {}
	if wall_run_normal.is_zero_approx():
		return {}

	var origin := global_position + Vector3.UP * 1.0
	var endpoint := origin - wall_run_normal * 1.1
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		return {}
	if hit["collider"] != wall_run_surface:
		return {}

	var normal: Vector3 = hit["normal"]

	if absf(normal.y) > 0.2:
		return {}
	if normal.dot(wall_run_normal) < 0.7:
		return {}
	return hit


func _refresh_wall_lockout() -> void:
	if wall_run_blocked_surface == null:
		return
	var still_touching := false
	for probe in [wall_probe_left, wall_probe_right]:
		if probe.is_colliding():
			if probe.get_collider() == wall_run_blocked_surface:
				still_touching = true
	if not still_touching:
		wall_run_blocked_surface = null

func _end_wall_run(block_same_wall: bool) -> void:
	if not is_wall_running:
		return
	if block_same_wall:
		wall_run_blocked_surface = wall_run_surface

	is_wall_running = false
	wall_run_remaining = 0.0
	wall_run_surface = null
	wall_run_normal = Vector3.ZERO
	wall_run_direction = Vector3.ZERO

func _update_wall_run_state(grounded: bool, wish_direction: Vector3, horizontal_velocity: Vector3, delta: float, skip_start: bool) -> void:
	wall_probe_left.force_raycast_update()
	wall_probe_right.force_raycast_update()
	_refresh_wall_lockout()

	if grounded:
		_end_wall_run(false)
		wall_run_blocked_surface = null
		return
	if skip_start or dash_remaining > 0.0 or is_ground_pounding or is_sliding or wall_jump_push_remaining > 0.0 or not _has_movement_control():
		_end_wall_run(true)
		return
	var forward := -global_transform.basis.z.slide(up_direction).normalized()
	var input_is_forward := wish_direction.is_zero_approx() or wish_direction.normalized().dot(forward) > 0.0
	if not input_is_forward or (is_wall_running and wall_run_direction.dot(forward) < 0.7):
		_end_wall_run(true)
		return
	if is_wall_running:
		wall_run_remaining -= delta
		if wall_run_remaining <= 0.0:
			_end_wall_run(true)
			return
		var current_wall := _get_current_wall_hit()
		if current_wall.is_empty():
			_end_wall_run(true)
			return
		var normal: Vector3 = current_wall["normal"]
		wall_run_normal = Vector3(normal.x, 0.0, normal.z).normalized()
		var new_direction := wall_run_direction.slide(wall_run_normal)
		new_direction.y = 0.0
		if new_direction.is_zero_approx():
			_end_wall_run(true)
			return
		wall_run_direction = new_direction.normalized()
		return

	if wall_run_used and not is_instance_valid(wall_run_transfer_surface):
		return
	if horizontal_velocity.length() < wall_run_min_entry_speed:
		return

	if horizontal_velocity.normalized().dot(forward) < 0.7:
		return
	var new_wall := _find_wall(forward)

	if new_wall.is_empty() or Vector3(new_wall["direction"]).dot(forward) < 0.7:
		return

	if wall_run_used:
		var opposite_surface: Object = new_wall["surface"]
		var opposite_normal: Vector3 = new_wall["normal"]
		if opposite_surface == wall_run_transfer_surface or opposite_normal.dot(wall_run_transfer_normal) > -0.7:
			return
	wall_run_transfer_surface = null
	wall_run_transfer_normal = Vector3.ZERO
	is_wall_running = true
	# Entering a run cancels jump rise or fall before wall-run gravity takes over.
	velocity.y = 0.0
	wall_run_used = true
	wall_run_remaining = wall_run_duration
	wall_run_surface = new_wall["surface"]
	wall_run_normal = new_wall["normal"]
	wall_run_direction = new_wall["direction"]

	coyote_remaining = 0.0

func _update_movement_camera_tilt(delta: float) -> void:
	var target_tilt: float = 0.0
	var tilt_speed := slide_camera_tilt_speed
	if is_wall_running:
		var wall_side: float = wall_run_normal.dot(global_transform.basis.x)
		target_tilt = -wall_side * deg_to_rad(wall_run_camera_tilt)
		tilt_speed = wall_run_camera_tilt_speed
	elif is_sliding:
		var steer_fraction := slide_steer_angle / maxf(deg_to_rad(slide_steer_angle_degrees), 0.001)
		target_tilt = clampf(steer_fraction, -1.0, 1.0) * deg_to_rad(slide_camera_tilt)

	var base_roll := camera_roll - slide_mouse_tilt
	var mouse_target := 0.0
	if is_sliding and not is_wall_running:
		mouse_target = clampf(slide_mouse_turn_rate / deg_to_rad(120.0), -1.0, 1.0) * deg_to_rad(slide_mouse_tilt_degrees)
	if is_wall_running:
		slide_mouse_tilt = 0.0
		slide_mouse_tilt_velocity = 0.0
	else:
		# A damped spring supplies inertia and a small settling sway instead of rigid roll.
		var time_remaining := minf(delta, 0.1)
		while time_remaining > 0.0:
			var step := minf(time_remaining, 1.0 / 120.0)
			var acceleration := (mouse_target - slide_mouse_tilt) * slide_mouse_tilt_spring - slide_mouse_tilt_velocity * slide_mouse_tilt_damping
			slide_mouse_tilt_velocity += acceleration * step
			slide_mouse_tilt += slide_mouse_tilt_velocity * step
			time_remaining -= step
		if absf(slide_mouse_tilt) < 0.00001 and absf(slide_mouse_tilt_velocity) < 0.00001 and is_zero_approx(mouse_target):
			slide_mouse_tilt = 0.0
			slide_mouse_tilt_velocity = 0.0
	camera_roll = move_toward(base_roll, target_tilt, deg_to_rad(tilt_speed) * delta) + slide_mouse_tilt
	_sync_camera_orientation()


func _steer_in_air(horizontal_velocity: Vector3, direction: Vector3, delta: float) -> Vector3:
	if direction.is_zero_approx():
		return horizontal_velocity
	var speed := horizontal_velocity.length()
	var wish_direction := direction.normalized()
	if speed > 0.001 and horizontal_velocity.normalized().dot(wish_direction) < -0.1:
		# Opposing input gradually brakes through zero before accelerating backward.
		return horizontal_velocity.move_toward(direction * move_speed, air_braking * delta)
	if speed > 0.001:
		# Steering preserves speed; only accelerate when below normal movement speed.
		# Rotate forward and sideways steering without reducing momentum.
		var turn_angle := horizontal_velocity.signed_angle_to(wish_direction, up_direction)
		var max_turn := air_acceleration * delta / speed
		var target_speed := maxf(speed, move_speed * direction.length())
		var steered_speed := move_toward(speed, target_speed, air_acceleration * delta)
		return horizontal_velocity.rotated(up_direction, clampf(turn_angle, -max_turn, max_turn)).normalized() * steered_speed
	# Normal air movement accelerates toward run speed.
	return horizontal_velocity.move_toward(direction * move_speed, air_acceleration * delta)


func _update_impact_camera_shake(delta: float) -> void:
	ground_pound_shake_remaining = maxf(ground_pound_shake_remaining - delta, 0.0)
	if ground_pound_shake_remaining <= 0.0 or ground_pound_shake_duration <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	var elapsed := ground_pound_shake_duration - ground_pound_shake_remaining
	var fade := ground_pound_shake_remaining / ground_pound_shake_duration
	var strength := ground_pound_shake_strength * fade * fade
	# Projection offsets keep impact shake independent of look, posture, and lean.
	camera.h_offset = sin(elapsed * 95.0) * strength * 0.6
	camera.v_offset = sin(elapsed * 125.0) * strength


func _update_dynamic_fov(delta: float) -> void:
	var widening := airborne_fov_boost
	if is_sliding:
		widening = slide_fov_boost
		if ramp_slide_boost_active and is_dash_sliding:
			widening = boosted_dash_slide_fov_boost
		elif is_dash_sliding:
			widening = dash_slide_fov_boost
		elif ramp_slide_boost_active:
			widening = ramp_slide_fov_boost
	if dash_remaining > 0.0:
		widening = maxf(widening, dash_fov_boost)
	if is_ground_pounding:
		widening = maxf(widening, ground_pound_fov_boost)
	if is_wall_running:
		widening = maxf(widening, wall_run_fov_boost)
	if wall_jump_push_remaining > 0.0:
		widening = maxf(widening, wall_jump_fov_boost)
	var target_fov := clampf(base_camera_fov + widening, 1.0, 179.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-fov_transition_speed * delta))


func _begin_slide(entry_velocity: Vector3, from_dash: bool) -> void:
	is_sliding = true
	is_crouching = true
	is_dash_sliding = from_dash
	ramp_slide_boost_active = false
	slide_friction_elapsed = 0.0
	slide_wall_elapsed = 0.0
	slide_wall_head_on = false
	slide_direction = entry_velocity.normalized()
	slide_steer_angle = 0.0
	current_slide_speed = slide_speed * (dash_slide_speed_multiplier if from_dash else 1.0)


func _end_slide() -> void:
	is_sliding = false
	is_dash_sliding = false
	ramp_slide_boost_active = false
	current_slide_speed = 0.0
	slide_friction_elapsed = 0.0
	slide_steer_angle = 0.0


func _apply_slide_friction(speed: float, delta: float) -> float:
	# Ease into friction gently, then reach rest at eight grounded seconds.
	var duration := maxf(slide_friction_seconds, 0.001)
	var previous_progress := clampf(slide_friction_elapsed / duration, 0.0, 1.0)
	slide_friction_elapsed = minf(slide_friction_elapsed + delta, duration)
	var progress := slide_friction_elapsed / duration
	if progress >= 1.0:
		return 0.0
	var previous_weight := maxf(1.0 - previous_progress * previous_progress, 0.001)
	return speed * (1.0 - progress * progress) / previous_weight


func _update_camera_follow(delta: float) -> void:
	# Use the rendered body position rather than the last discrete physics step.
	camera_eye_height = move_toward(camera_eye_height, camera_eye_target, slide_camera_transition_speed * delta)
	camera.global_position = get_global_transform_interpolated().origin + up_direction * camera_eye_height + global_basis.z * revolver_recoil_back
	_sync_camera_orientation()


func _sync_camera_orientation() -> void:
	# Position is interpolated; mouse-driven yaw and pitch remain immediate.
	camera.global_basis = global_basis * Basis.from_euler(Vector3(camera_pitch + revolver_recoil_pitch, 0.0, camera_roll + revolver_recoil_roll))


func _reset_camera_follow() -> void:
	# Initialize the interpolation pump before resetting spawn/teleport history.
	get_global_transform_interpolated()
	reset_physics_interpolation()
	camera_eye_height = camera_eye_target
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
	var kick_seconds := minf(0.04, duration * 0.25)
	var weight := 0.0
	if revolver_recoil_elapsed >= duration:
		revolver_recoil_active = false
	elif revolver_recoil_elapsed < kick_seconds:
		var progress := revolver_recoil_elapsed / kick_seconds
		weight = 1.0 - pow(1.0 - progress, 3.0)
	else:
		var recover := (revolver_recoil_elapsed - kick_seconds) / (duration - kick_seconds)
		weight = 1.0 - smoothstep(0.0, 1.0, recover)
	# Add visual offsets, never modify the player's underlying mouse-look angles.
	revolver_recoil_pitch = deg_to_rad(revolver_recoil_pitch_degrees) * weight
	revolver_recoil_roll = -deg_to_rad(revolver_recoil_roll_degrees) * weight
	revolver_recoil_back = revolver_recoil_distance * weight
