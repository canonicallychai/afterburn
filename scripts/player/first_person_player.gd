extends CharacterBody3D

@export_group("Ground movement")
@export var move_speed: float = 15.0

@export_group("Air movement")
@export var gravity: float = 40.0
@export var terminal_fall_speed: float = 68.75

@export_group("Jump")
@export var jump_velocity: float = 22.5
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12

@export_group("Look")
@export var mouse_sensitivity: float = 0.002

@export_group("Slide")
@export var slide_speed: float = 18.0
@export var dash_slide_speed_multiplier: float = 1.4
@export var slide_wall_cancel_seconds: float = 0.3
@export var ramp_slide_speed: float = 19.8
@export var uphill_slide_speed: float = 14.0
@export_range(0.01, 3.0) var ramp_slide_return_seconds: float = 0.8
@export var slide_height: float = 0.9
@export var slide_camera_height: float = 0.7
@export var slide_camera_transition_speed: float = 20.0

@export_group("Ground pound")
@export var ground_pound_speed: float = 81.25

@export_group("Dash")
@export var dash_speed: float = 90.0
@export var dash_duration: float = 0.15
@export var dash_recharge_seconds: float = 1.5
@export var dash_jump_window: float = 0.2
@export var air_dash_push_speed: float = 6.0
@export var air_dash_push_duration: float = 0.15

const MAX_DASH_CHARGES: int = 3
const MAX_AIR_DASH_JUMPS: int = 2
var dash_charges: int = MAX_DASH_CHARGES
var dash_recharge_elapsed: float = 0.0
var dash_remaining: float = 0.0
var dash_jump_remaining: float = 0.0
var air_dash_push_remaining: float = 0.0
var air_dash_jumps_used: int = 0
var dash_direction: Vector3 = Vector3.FORWARD

@onready var dash_display = $HUD/Reticle
@onready var camera: Camera3D = $Camera3D
@onready var collision: CollisionShape3D = $CollisionShape3D

var spawn_transform: Transform3D
var coyote_remaining: float = 0.0
var jump_buffer_remaining: float = 0.0
var air_jump_available: bool = true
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
var ramp_slide_return_remaining: float = 0.0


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
	air_dash_push_remaining = maxf(air_dash_push_remaining - delta, 0.0)
	dash_jump_remaining = maxf(dash_jump_remaining - delta, 0.0)
	var was_dashing := dash_remaining > 0.0
	dash_remaining = maxf(dash_remaining - delta, 0.0)
	if was_dashing and dash_remaining <= 0.0:
		dash_jump_remaining = dash_jump_window
		if not is_on_floor():
			air_dash_push_remaining = air_dash_push_duration
	var grounded := is_on_floor()
	if grounded:
		air_dash_jumps_used = 0
		air_jump_available = true
		dash_jump_remaining = 0.0
		air_dash_push_remaining = 0.0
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
	if _has_movement_control() and Input.is_action_just_pressed("dash") and dash_charges > 0 and dash_remaining <= 0.0:
		dash_direction = direction.normalized() if not direction.is_zero_approx() else -global_transform.basis.z.normalized()
		dash_remaining = dash_duration
		dash_charges -= 1
		dash_jump_remaining = 0.0
		air_dash_push_remaining = 0.0
		# Keep an existing slide posture while dash motion takes priority.
		if is_sliding:
			slide_direction = dash_direction
		is_dash_sliding = false
		slide_wall_elapsed = 0.0
		slide_wall_head_on = false
		is_ground_pounding = false
	
	# A fresh slide press cancels a grounded dash immediately.
	if _has_movement_control() and grounded and Input.is_action_just_pressed("slide") and dash_remaining > 0.0 and not slide_requires_release:
		dash_remaining = 0.0
		dash_jump_remaining = 0.0
		air_dash_push_remaining = 0.0
		is_sliding = true
		slide_direction = dash_direction
		is_dash_sliding = true

	# start ground pound on fresh midair ctrl press
	if _has_movement_control() and not grounded and Input.is_action_just_pressed("slide"):
		dash_remaining = 0.0
		dash_jump_remaining = 0.0
		air_dash_push_remaining = 0.0
		is_ground_pounding = true
		is_sliding = false
		ramp_slide_return_remaining = 0.0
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

	_update_slide_posture(delta)
	var dash_jump_ready: bool = not grounded and dash_jump_remaining > 0.0 and dash_charges > 0 and air_dash_jumps_used < MAX_AIR_DASH_JUMPS
	var jumping: bool = dash_remaining <= 0.0 and jump_buffer_remaining > 0.0 and (coyote_remaining > 0.0 or air_jump_available or dash_jump_ready) and (collision.shape.height >= standing_height or _can_stand())
	if jumping:
		# Jumping exits the slide and starts at normal movement speed.
		is_sliding = false
	if not is_sliding:
		slide_wall_elapsed = 0.0
		slide_wall_head_on = false
		is_dash_sliding = false
		ramp_slide_return_remaining = 0.0
	if dash_remaining > 0.0:
		# Cubic easing front-loads speed and flattens to a gentle finish.
		# The normalized curve keeps dash_speed as the average speed.
		var remaining_fraction := clampf(dash_remaining / dash_duration, 0.0, 1.0)
		var speed_multiplier := (1.0 + 0.8 * pow(remaining_fraction, 3.0)) / 1.2
		horizontal_velocity = dash_direction * dash_speed * speed_multiplier
	elif is_ground_pounding:
		horizontal_velocity = Vector3.ZERO
	elif is_sliding:
		var sliding_uphill := false
		# The floor normal points downhill horizontally; only descending holds the boost.
		if grounded and get_floor_angle() > deg_to_rad(1.0):
			var downhill_direction := get_floor_normal().slide(up_direction).normalized()
			var downhill_alignment := slide_direction.dot(downhill_direction)
			sliding_uphill = downhill_alignment < -0.001
			ramp_slide_return_remaining = ramp_slide_return_seconds if downhill_alignment > 0.001 else 0.0
		else:
			ramp_slide_return_remaining = maxf(ramp_slide_return_remaining - delta, 0.0)
		var boost_weight := smoothstep(0.0, ramp_slide_return_seconds, ramp_slide_return_remaining)
		var current_slide_speed := lerpf(slide_speed, ramp_slide_speed, boost_weight)
		if sliding_uphill:
			current_slide_speed = uphill_slide_speed
		if is_dash_sliding:
			current_slide_speed *= dash_slide_speed_multiplier
		# Keep the captured world-space heading, including while looking around.
		horizontal_velocity = slide_direction * current_slide_speed
		if grounded:
			velocity.y = 0.0
	elif grounded:
		# Match air control: input changes speed immediately, without momentum.
		horizontal_velocity = direction * move_speed
		velocity.y = 0.0
	else:
		# Air movement follows input immediately, including stopping on release.
		horizontal_velocity = direction * move_speed
		if air_dash_push_remaining > 0.0:
			var push_weight := air_dash_push_remaining / maxf(air_dash_push_duration, 0.001)
			horizontal_velocity += dash_direction * air_dash_push_speed * push_weight

	if jumping and dash_remaining <= 0.0:
		horizontal_velocity = direction * move_speed

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if dash_remaining > 0.0:
		# Hold altitude throughout the dash, even when entered while falling.
		velocity.y = 0.0
	elif jumping:
		if dash_jump_ready:
			dash_charges -= 1
			air_dash_jumps_used += 1
		elif coyote_remaining <= 0.0:
			air_jump_available = false
		dash_jump_remaining = 0.0
		air_dash_push_remaining = 0.0
		is_sliding = false
		ramp_slide_return_remaining = 0.0
		_update_slide_posture(delta)
		velocity.y = jump_velocity
		jump_buffer_remaining = 0.0
		coyote_remaining = 0.0
	elif is_ground_pounding:
		velocity.y = -ground_pound_speed
	elif not grounded:
		velocity.y = maxf(velocity.y - gravity * delta, -terminal_fall_speed)

	move_and_slide()
	# end gp upon colliding with floor
	if is_ground_pounding and is_on_floor():
		is_ground_pounding = false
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
		slide_direction = remaining_motion.normalized() if remaining_motion.length() > 0.1 else Vector3.ZERO
		if slide_wall_elapsed >= slide_wall_cancel_seconds:
			is_sliding = false
			is_dash_sliding = false
			slide_requires_release = true
			slide_wall_head_on = false
			slide_wall_elapsed = 0.0
			ramp_slide_return_remaining = 0.0
			_update_slide_posture(delta)

	if global_position.y < -20.0:
		global_transform = spawn_transform
		velocity = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		coyote_remaining = 0.0
		jump_buffer_remaining = 0.0
		air_jump_available = true
		slide_wall_elapsed = 0.0
		slide_requires_release = false
		slide_wall_head_on = false
		is_dash_sliding = false
		is_sliding = false
		is_ground_pounding = false
		ramp_slide_return_remaining = 0.0
		dash_remaining = 0.0
		dash_jump_remaining = 0.0
		air_dash_push_remaining = 0.0
		air_dash_jumps_used = 0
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
