extends CharacterBody3D

@export_group("Ground movement")
@export var move_speed: float = 12.0
@export var ground_acceleration: float = 120.0
@export var ground_deceleration: float = 100.0

@export_group("Air movement")
@export var air_acceleration: float = 30.0
@export var gravity: float = 32.0
@export var terminal_fall_speed: float = 55.0

@export_group("Jump")
@export var jump_velocity: float = 11.5
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.12

@export_group("Look")
@export var mouse_sensitivity: float = 0.002

@export_group("Slide")
@export var slide_speed: float = 18.0
@export var slide_height: float = 0.9
@export var slide_camera_height: float = 0.7

@export_group("Dash")
@export var dash_speed: float = 32.0
@export var dash_duration: float = 0.18
@export var dash_recharge_seconds: float = 2.0

const MAX_DASH_CHARGES: int = 3
var dash_charges: int = MAX_DASH_CHARGES
var dash_recharge_elapsed: float = 0.0
var dash_remaining: float = 0.0
var dash_direction: Vector3 = Vector3.FORWARD

@onready var dash_display = $HUD/Reticle
@onready var camera: Camera3D = $Camera3D
@onready var collision: CollisionShape3D = $CollisionShape3D

var spawn_transform: Transform3D
var coyote_remaining: float = 0.0
var jump_buffer_remaining: float = 0.0
var is_sliding: bool = false
var standing_height: float = 1.8
var standing_camera_height: float = 1.65
var standing_shape: CapsuleShape3D
var slide_direction: Vector3 = Vector3.FORWARD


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
	_update_dash_recharge(delta)
	dash_remaining = maxf(dash_remaining - delta, 0.0)
	var grounded := is_on_floor()
	coyote_remaining = coyote_time if grounded else maxf(coyote_remaining - delta, 0.0)
	jump_buffer_remaining = maxf(jump_buffer_remaining - delta, 0.0)

	var input_direction := Vector2.ZERO
	if _has_movement_control():
		input_direction = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		if Input.is_action_just_pressed("jump"):
			jump_buffer_remaining = jump_buffer_time
	else:
		jump_buffer_remaining = 0.0

	var direction := global_transform.basis * Vector3(input_direction.x, 0.0, input_direction.y)
	if _has_movement_control() and Input.is_action_just_pressed("dash") and dash_charges > 0 and dash_remaining <= 0.0:
		dash_direction = direction.normalized() if not direction.is_zero_approx() else -global_transform.basis.z.normalized()
		dash_remaining = dash_duration
		dash_charges -= 1
		is_sliding = false
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var slide_requested := _has_movement_control() and Input.is_action_pressed("slide") and dash_remaining <= 0.0
	if not slide_requested:
		is_sliding = false
	elif grounded and not is_sliding and horizontal_velocity.length() > 0.1:
		is_sliding = true
		slide_direction = horizontal_velocity.normalized() if horizontal_velocity.length() > 0.1 else Vector3.ZERO

	_update_slide_posture(delta)
	if dash_remaining > 0.0:
		horizontal_velocity = dash_direction * dash_speed
		if grounded:
			velocity.y = 0.0
	elif is_sliding:
		# Keep the captured world-space heading, including while looking around.
		horizontal_velocity = slide_direction * slide_speed
		if grounded:
			velocity.y = 0.0
	elif grounded:
		var acceleration := ground_deceleration if input_direction.is_zero_approx() else ground_acceleration
		horizontal_velocity = horizontal_velocity.move_toward(direction * move_speed, acceleration * delta)
		velocity.y = 0.0
	elif not input_direction.is_zero_approx():
		# Steer in the air without erasing momentum or adding diagonal speed boosts.
		var target_speed := maxf(move_speed, horizontal_velocity.length())
		horizontal_velocity = horizontal_velocity.move_toward(direction * target_speed, air_acceleration * delta)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if jump_buffer_remaining > 0.0 and coyote_remaining > 0.0 and (collision.shape.height >= standing_height or _can_stand()):
		is_sliding = false
		_update_slide_posture(delta)
		velocity.y = jump_velocity
		jump_buffer_remaining = 0.0
		coyote_remaining = 0.0
	elif not grounded:
		velocity.y = maxf(velocity.y - gravity * delta, -terminal_fall_speed)

	move_and_slide()
	if is_sliding:
		# Use the motion left by collision resolution; never push a stopped slide forward.
		var remaining_motion := Vector3(velocity.x, 0.0, velocity.z)
		slide_direction = remaining_motion.normalized() if remaining_motion.length() > 0.1 else Vector3.ZERO

	if global_position.y < -20.0:
		global_transform = spawn_transform
		velocity = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		coyote_remaining = 0.0
		jump_buffer_remaining = 0.0
		is_sliding = false
		dash_remaining = 0.0
		dash_charges = MAX_DASH_CHARGES
		dash_recharge_elapsed = 0.0
		_update_slide_posture(1.0)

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


func _update_slide_posture(delta: float) -> void:
	var stay_low: bool = is_sliding or (collision.shape.height < standing_height and not _can_stand())
	var height := slide_height if stay_low else standing_height
	collision.shape.height = height
	collision.position.y = height * 0.5
	var eye_height := slide_camera_height if stay_low else standing_camera_height
	camera.position.y = move_toward(camera.position.y, eye_height, 10.0 * delta)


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
