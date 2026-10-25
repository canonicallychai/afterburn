extends CharacterBody3D

@export_group("Ground movement")
@export var move_speed: float = 15.0

@export_group("Air movement")
@export var air_acceleration: float = 90.0
@export var gravity: float = 32.0
@export var terminal_fall_speed: float = 68.75

@export_group("Jump")
@export var jump_velocity: float = 22.5
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12

@export_group("Wall friction")
@export var wall_slide_fall_speed: float = 6.0
@export var wall_friction_deceleration: float = 90.0

@export_group("Wall jump")
@export var wall_jump_push_speed: float = 20.0
@export var wall_jump_push_duration: float = 0.18

@export_group("Look")
@export var mouse_sensitivity: float = 0.002

@export_group("Slide")
@export var slide_speed: float = 19.8
@export_range(0.0, 90.0) var slide_steer_angle_degrees: float = 15.0
@export var slide_steer_speed_degrees: float = 120.0
@export var dash_slide_speed_multiplier: float = 1.4
@export var slide_wall_cancel_seconds: float = 0.3
@export var ramp_slide_speed: float = 21.78
@export var uphill_slide_speed: float = 15.4
@export var slide_height: float = 0.9
@export var slide_camera_height: float = 0.7
@export var slide_camera_transition_speed: float = 20.0

@export_group("Ground pound")
@export var ground_pound_speed: float = 81.25

@export_group("Dash")
@export var dash_speed: float = 90.0
@export var dash_duration: float = 0.15
@export var ground_dash_jump_window: float = 0.2
@export var ground_dash_jump_speed: float = 50.0
@export var dash_recharge_seconds: float = 1.5
@export var air_dash_push_speed: float = 6.0

const MAX_DASH_CHARGES: int = 3
const MAX_WALL_JUMPS: int = 3
var dash_charges: int = MAX_DASH_CHARGES
var dash_recharge_elapsed: float = 0.0
var dash_remaining: float = 0.0
var ground_dash_jump_remaining: float = 0.0
var dash_started_grounded: bool = false
var dash_direction: Vector3 = Vector3.FORWARD

@onready var dash_display = $HUD/Reticle
@onready var camera: Camera3D = $Camera3D
@onready var collision: CollisionShape3D = $CollisionShape3D

var spawn_transform: Transform3D
var coyote_remaining: float = 0.0
var jump_buffer_remaining: float = 0.0
var wall_jump_push_remaining: float = 0.0
var wall_jumps_used: int = 0
var wall_jump_direction: Vector3 = Vector3.ZERO
var is_sliding: bool = false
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
var ramp_slide_boost_active: bool = false


func _ready() -> void:
	spawn_transform = global_transform
	# Each player needs its own mutable collider.
	collision.shape = collision.shape.duplicate()
	standing_height = collision.shape.height
	standing_camera_height = camera.position.y
	standing_shape = collision.shape.duplicate()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * mouse_sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))


func _physics_process(delta: float) -> void:
	ground_dash_jump_remaining = maxf(ground_dash_jump_remaining - delta, 0.0)
	wall_jump_push_remaining = maxf(wall_jump_push_remaining - delta, 0.0)
	var was_dashing := dash_remaining > 0.0
	dash_remaining = maxf(dash_remaining - delta, 0.0)
	if was_dashing and dash_remaining <= 0.0:
		if dash_started_grounded and is_on_floor():
			ground_dash_jump_remaining = ground_dash_jump_window
		if not is_on_floor():
			velocity.x = dash_direction.x * air_dash_push_speed
			velocity.z = dash_direction.z * air_dash_push_speed
	var grounded := is_on_floor()
	if not grounded:
		ground_dash_jump_remaining = 0.0
	if grounded:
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

	var direction := global_transform.basis * Vector3(input_direction.x, 0.0, input_direction.y)
	if _has_movement_control() and Input.is_action_just_pressed("dash") and dash_charges > 0:
		dash_direction = direction.normalized() if not direction.is_zero_approx() else -global_transform.basis.z.normalized()
		wall_jump_push_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		dash_started_grounded = grounded
		dash_remaining = dash_duration
		dash_charges -= 1
		# Keep an existing slide posture while dash motion takes priority.
		if is_sliding:
			slide_direction = dash_direction
		slide_steer_angle = 0.0
		is_dash_sliding = false
		slide_wall_elapsed = 0.0
		slide_wall_head_on = false
		is_ground_pounding = false
	
	# A fresh slide press cancels a grounded dash immediately.
	if _has_movement_control() and grounded and Input.is_action_just_pressed("slide") and dash_remaining > 0.0 and not slide_requires_release:
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		is_sliding = true
		slide_direction = dash_direction
		slide_steer_angle = 0.0
		is_dash_sliding = true

	# start ground pound on fresh midair ctrl press
	if _has_movement_control() and not grounded and Input.is_action_just_pressed("slide"):
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		wall_jump_push_remaining = 0.0
		is_ground_pounding = true
		is_sliding = false
		ramp_slide_boost_active = false
		coyote_remaining = 0.0
	
	# prevent buffered jumps during gp
	if is_ground_pounding:
		jump_buffer_remaining = 0.0
	
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var slide_requested := _has_movement_control() and Input.is_action_pressed("slide") and not slide_requires_release
	if not slide_requested:
		is_sliding = false
	elif grounded and not is_sliding and dash_remaining <= 0.0:
		is_sliding = true
		slide_direction = horizontal_velocity.normalized() if horizontal_velocity.length() > 0.1 else -global_transform.basis.z.normalized()
		slide_steer_angle = 0.0

	_update_slide_posture(delta)
	var wall_contact_normal := get_wall_normal() if is_on_wall() else Vector3.ZERO
	var wall_jumping: bool = _has_movement_control() and wall_jumps_used < MAX_WALL_JUMPS and not grounded and not wall_contact_normal.is_zero_approx() and Input.is_action_just_pressed("jump") and wall_jump_push_remaining <= 0.0 and (collision.shape.height >= standing_height or _can_stand())
	var ground_dash_jumping: bool = _has_movement_control() and dash_charges > 0 and grounded and dash_started_grounded and (dash_remaining > 0.0 or ground_dash_jump_remaining > 0.0) and Input.is_action_just_pressed("jump") and (collision.shape.height >= standing_height or _can_stand())
	var jumping: bool = wall_jumping or ground_dash_jumping or dash_remaining <= 0.0 and jump_buffer_remaining > 0.0 and coyote_remaining > 0.0 and (collision.shape.height >= standing_height or _can_stand())
	if ground_dash_jumping:
		dash_charges -= 1
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
	if wall_jumping:
		wall_jumps_used += 1
		wall_jump_direction = wall_contact_normal.slide(up_direction).normalized()
		wall_jump_push_remaining = wall_jump_push_duration
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		is_ground_pounding = false
	if jumping:
		# Jumping exits the slide; the timed ground dash combo overrides takeoff speed.
		is_sliding = false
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
	elif is_sliding:
		var steer_input := Input.get_axis("move_left", "move_right") if _has_movement_control() else 0.0
		var target_angle := -steer_input * deg_to_rad(slide_steer_angle_degrees)
		var next_angle := move_toward(slide_steer_angle, target_angle, deg_to_rad(slide_steer_speed_degrees) * delta)
		# Apply only the steering change, preserving collision deflection and stopped slides.
		slide_direction = slide_direction.rotated(up_direction, next_angle - slide_steer_angle)
		slide_steer_angle = next_angle
		var sliding_uphill := false
		# Descending earns a boost that persists after leaving the ramp.
		if grounded and get_floor_angle() > deg_to_rad(1.0):
			var downhill_direction := get_floor_normal().slide(up_direction).normalized()
			var downhill_alignment := slide_direction.dot(downhill_direction)
			sliding_uphill = downhill_alignment < -0.001
			if downhill_alignment > 0.001:
				ramp_slide_boost_active = true
		var current_slide_speed := ramp_slide_speed if ramp_slide_boost_active else slide_speed
		if sliding_uphill:
			current_slide_speed = uphill_slide_speed
		if is_dash_sliding:
			current_slide_speed *= dash_slide_speed_multiplier
		# Steering is independent of camera rotation.
		horizontal_velocity = slide_direction * current_slide_speed
		if grounded:
			velocity.y = 0.0
	elif grounded:
		# Ground input still changes speed immediately, without momentum.
		horizontal_velocity = direction * move_speed
		velocity.y = 0.0
	elif not input_direction.is_zero_approx():
		# Steering approaches a capped target; releasing input preserves momentum.
		horizontal_velocity = horizontal_velocity.move_toward(direction * move_speed, air_acceleration * delta)

	if jumping and grounded and dash_remaining <= 0.0:
		horizontal_velocity = dash_direction * ground_dash_jump_speed if ground_dash_jumping else direction * move_speed

	if wall_jump_push_remaining > 0.0 and not grounded:
		# Briefly preserve the launch so steering cannot erase the wall boost.
		horizontal_velocity = wall_jump_direction * wall_jump_push_speed

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if dash_remaining > 0.0:
		# Hold altitude throughout the dash, even when entered while falling.
		velocity.y = 0.0
	elif jumping:
		ground_dash_jump_remaining = 0.0
		is_sliding = false
		ramp_slide_boost_active = false
		_update_slide_posture(delta)
		velocity.y = jump_velocity
		jump_buffer_remaining = 0.0
		coyote_remaining = 0.0
	elif is_ground_pounding:
		velocity.y = -ground_pound_speed
	elif not grounded:
		velocity.y = maxf(velocity.y - gravity * delta, -terminal_fall_speed)
		var wall_friction_active := is_on_wall() and (is_sliding or direction.dot(get_wall_normal()) < -0.1)
		if wall_friction_active and velocity.y < -wall_slide_fall_speed and wall_jump_push_remaining <= 0.0:
			# Sliding contact also brakes falling without requiring directional input.
			velocity.y = move_toward(velocity.y, -wall_slide_fall_speed, wall_friction_deceleration * delta)

	move_and_slide()
	if grounded and not is_on_floor() and is_sliding and dash_remaining <= 0.0:
		# Leaving a ledge earns the same persistent boost as descending a ramp.
		ramp_slide_boost_active = true
		var ledge_motion := Vector3(velocity.x, 0.0, velocity.z)
		if ledge_motion.length() > 0.1:
			var ledge_speed := ramp_slide_speed * (dash_slide_speed_multiplier if is_dash_sliding else 1.0)
			ledge_motion = ledge_motion.normalized() * ledge_speed
			velocity.x = ledge_motion.x
			velocity.z = ledge_motion.z
	if not grounded and is_on_floor():
		wall_jump_push_remaining = 0.0
		if dash_remaining <= 0.0 and not is_sliding:
			# Landing clears airborne momentum before the next ground movement tick.
			velocity.x = 0.0
			velocity.z = 0.0
	# end gp upon colliding with floor
	if is_ground_pounding and is_on_floor():
		is_ground_pounding = false
		# Require a new Ctrl press instead of sliding from the pound input.
		slide_requires_release = Input.is_action_pressed("slide")
		velocity.y = 0.0
	if is_sliding and dash_remaining <= 0.0:
		# Count only continuous wall contact while horizontal movement is blocked.
		var remaining_motion := Vector3(velocity.x, 0.0, velocity.z)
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
			is_sliding = false
			is_dash_sliding = false
			slide_requires_release = true
			slide_wall_head_on = false
			slide_wall_elapsed = 0.0
			ramp_slide_boost_active = false
			_update_slide_posture(delta)

	if global_position.y < -20.0:
		global_transform = spawn_transform
		velocity = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		coyote_remaining = 0.0
		jump_buffer_remaining = 0.0
		wall_jumps_used = 0
		wall_jump_push_remaining = 0.0
		slide_wall_elapsed = 0.0
		slide_requires_release = false
		slide_wall_head_on = false
		is_dash_sliding = false
		is_sliding = false
		is_ground_pounding = false
		ramp_slide_boost_active = false
		dash_remaining = 0.0
		ground_dash_jump_remaining = 0.0
		dash_charges = MAX_DASH_CHARGES
		dash_recharge_elapsed = 0.0
		_update_slide_posture(1.0)

	_update_dash_recharge(delta)
	dash_display.set_dash_state(dash_charges, MAX_DASH_CHARGES, dash_recharge_elapsed / dash_recharge_seconds)


func _update_dash_recharge(delta: float) -> void:
	if is_sliding:
		return
	if dash_charges >= MAX_DASH_CHARGES:
		dash_recharge_elapsed = 0.0
		return
	dash_recharge_elapsed += delta
	while dash_recharge_elapsed >= dash_recharge_seconds and dash_charges < MAX_DASH_CHARGES:
		dash_recharge_elapsed -= dash_recharge_seconds
		dash_charges += 1
	if dash_charges == MAX_DASH_CHARGES:
		dash_recharge_elapsed = 0.0


func _update_slide_posture(delta: float) -> void:
	var stay_low: bool = is_sliding or (collision.shape.height < standing_height and not _can_stand())
	var height := slide_height if stay_low else standing_height
	collision.shape.height = height
	collision.position.y = height * 0.5
	var eye_height := slide_camera_height if stay_low else standing_camera_height
	camera.position.y = move_toward(camera.position.y, eye_height, slide_camera_transition_speed * delta)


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
