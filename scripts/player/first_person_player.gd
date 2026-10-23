extends CharacterBody3D

@export_group("Ground movement")
@export var move_speed: float = 12.0
@export var ground_acceleration: float = 240.0
@export var ground_deceleration: float = 100.0

@export_group("Air movement")
@export var air_acceleration: float = 30.0
@export var bhop_max_speed: float = 26.0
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
@export var ramp_slide_speed: float = 22.0
@export var uphill_slide_speed: float = 16.0
@export_range(0.01, 3.0) var ramp_slide_return_seconds: float = 0.8
@export var slide_height: float = 0.9
@export var slide_camera_height: float = 0.7
@export var slide_camera_transition_speed: float = 20.0

@export_group("Ground pound")
@export var ground_pound_speed: float = 65.0

@export_group("Wall run")
@export var wall_run_speed: float = 16.0
@export var wall_run_min_entry_speed: float = 8.0
@export var wall_run_duration: float = 1.25
@export var wall_run_gravity: float = 5.0
@export var wall_run_max_fall_speed: float = 3.0
#@export var wall_run_stick_speed: float = 2.0
@export var wall_jump_up_speed: float = 11.5
@export var wall_jump_away_speed: float = 10.0
@export var wall_run_camera_tilt: float = 12.0
@export var wall_run_camera_tilt_speed: float = 90.0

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
@onready var wall_probe_left: RayCast3D = $WallProbeLeft
@onready var wall_probe_right: RayCast3D = $WallProbeRight

var spawn_transform: Transform3D
var coyote_remaining: float = 0.0
var jump_buffer_remaining: float = 0.0
var is_sliding: bool = false
var is_ground_pounding: bool = false
var is_wall_running: bool = false
var wall_run_remaining: float = 0.0
var wall_run_normal: Vector3 = Vector3.ZERO
var wall_run_direction: Vector3 = Vector3.ZERO
var wall_run_surface: Object = null
var wall_run_blocked_surface: Object = null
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
		if is_wall_running:
			_end_wall_run(true)
			jump_buffer_remaining = 0.0
		is_ground_pounding = false
	
	# start ground pound on fresh midair ctrl press
	if _has_movement_control() and not grounded and Input.is_action_just_pressed("slide") and dash_remaining <= 0.0:
		is_ground_pounding = true
		
		if is_wall_running:
			_end_wall_run(true)
		
		is_sliding = false
		ramp_slide_return_remaining = 0.0
		coyote_remaining = 0.0
	
	# prevent buffered jumps during gp
	if is_ground_pounding:
		jump_buffer_remaining = 0.0
	
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var wall_jumped := false
	if is_wall_running and _has_movement_control() and Input.is_action_just_pressed("jump") and dash_remaining <= 0.0:
		wall_jumped = true
		
		var launch_speed := maxf(wall_run_speed, horizontal_velocity.dot(wall_run_direction))
		horizontal_velocity = (wall_run_direction * launch_speed + wall_run_normal * wall_jump_away_speed)
		velocity.y = wall_jump_up_speed
		_end_wall_run(true)
		jump_buffer_remaining = 0.0
		coyote_remaining = 0.0
		
	var slide_requested := _has_movement_control() and Input.is_action_pressed("slide") and dash_remaining <= 0.0
	if not slide_requested:
		is_sliding = false
	elif grounded and not is_sliding and horizontal_velocity.length() > 0.1:
		is_sliding = true
		slide_direction = horizontal_velocity.normalized() if horizontal_velocity.length() > 0.1 else Vector3.ZERO

	_update_slide_posture(delta)
	var jumping: bool = jump_buffer_remaining > 0.0 and coyote_remaining > 0.0 and (collision.shape.height >= standing_height or _can_stand())
	if jumping:
		# Resolve takeoff before ground braking or slide speed can erase landing momentum.
		is_sliding = false
	if not is_sliding:
		ramp_slide_return_remaining = 0.0
	_update_wall_run_state(grounded, direction, horizontal_velocity, delta, wall_jumped or jumping)
	if dash_remaining > 0.0:
		horizontal_velocity = dash_direction * dash_speed
		if grounded:
			velocity.y = 0.0
	elif is_ground_pounding:
		horizontal_velocity = Vector3.ZERO
	elif wall_jumped:
		pass
	elif is_wall_running:
		var current_wall_speed := maxf(wall_run_speed, horizontal_velocity.dot(wall_run_direction))
		horizontal_velocity = (wall_run_direction * current_wall_speed)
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
		# Keep the captured world-space heading, including while looking around.
		horizontal_velocity = slide_direction * current_slide_speed
		if grounded:
			velocity.y = 0.0
	elif grounded and not jumping:
		var acceleration := ground_deceleration if input_direction.is_zero_approx() else ground_acceleration
		horizontal_velocity = horizontal_velocity.move_toward(direction * move_speed, acceleration * delta)
		velocity.y = 0.0
	elif not input_direction.is_zero_approx():
		horizontal_velocity = _accelerate_in_air(horizontal_velocity, direction, delta)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if wall_jumped:
		pass
	elif jumping:
		is_sliding = false
		ramp_slide_return_remaining = 0.0
		_update_slide_posture(delta)
		velocity.y = jump_velocity
		jump_buffer_remaining = 0.0
		coyote_remaining = 0.0
	elif is_wall_running:
		velocity.y = maxf(velocity.y - wall_run_gravity * delta, -wall_run_max_fall_speed)
	elif is_ground_pounding:
		velocity.y = -ground_pound_speed
	elif not grounded:
		velocity.y = maxf(velocity.y - gravity * delta, -terminal_fall_speed)

	move_and_slide()
	if is_wall_running and is_on_floor():
		_end_wall_run(false)
		wall_run_blocked_surface = null
	# end gp upon colliding with floor
	if is_ground_pounding and is_on_floor():
		is_ground_pounding = false
		velocity.y = 0.0
	_update_wall_run_camera_tilt(delta)
	if is_sliding:
		# Use the motion left by collision resolution; never push a stopped slide forward.
		var remaining_motion := Vector3(velocity.x, 0.0, velocity.z)
		slide_direction = remaining_motion.normalized() if remaining_motion.length() > 0.1 else Vector3.ZERO

	if global_position.y < -20.0:
		_end_wall_run(false)
		wall_run_blocked_surface = null
		global_transform = spawn_transform
		velocity = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		coyote_remaining = 0.0
		jump_buffer_remaining = 0.0
		is_sliding = false
		is_ground_pounding = false
		ramp_slide_return_remaining = 0.0
		dash_remaining = 0.0
		dash_charges = MAX_DASH_CHARGES
		dash_recharge_elapsed = 0.0
		_update_slide_posture(1.0)

	dash_display.set_dash_state(dash_charges, MAX_DASH_CHARGES, dash_recharge_elapsed / dash_recharge_seconds)


func _accelerate_in_air(horizontal_velocity: Vector3, direction: Vector3, delta: float) -> Vector3:
	var wish_direction := direction.normalized()
	# Limit speed along input, allowing strafing across momentum to build total speed.
	var speed_to_add := move_speed * direction.length() - horizontal_velocity.dot(wish_direction)
	if speed_to_add <= 0.0:
		return horizontal_velocity
	var accelerated := horizontal_velocity + wish_direction * minf(speed_to_add, air_acceleration * delta)
	# Preserve faster dash/slide entries, but do not accelerate them beyond their entry speed.
	var speed_limit := maxf(bhop_max_speed, horizontal_velocity.length())
	return accelerated.limit_length(speed_limit)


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

# searches both probes for vertical wall
# also checks requested movement has meaningful component along wall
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
	if skip_start or dash_remaining > 0.0 or is_ground_pounding or is_sliding or not _has_movement_control():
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
	
	if wish_direction.is_zero_approx():
		return
	if horizontal_velocity.length() < wall_run_min_entry_speed:
		return
	
	var new_wall := _find_wall(wish_direction)
	
	if new_wall.is_empty():
		return
	
	is_wall_running = true
	wall_run_remaining = wall_run_duration
	wall_run_surface = new_wall["surface"]
	wall_run_normal = new_wall["normal"]
	wall_run_direction = new_wall["direction"]
	
	coyote_remaining = 0.0

func _update_wall_run_camera_tilt(delta: float) -> void:
	var target_tilt: float = 0.0
	if is_wall_running:
		var wall_side: float = wall_run_normal.dot(global_transform.basis.x)
		target_tilt = -wall_side * deg_to_rad(wall_run_camera_tilt)
	
	camera.rotation.z = move_toward(camera.rotation.z, target_tilt, deg_to_rad(wall_run_camera_tilt_speed) * delta)
