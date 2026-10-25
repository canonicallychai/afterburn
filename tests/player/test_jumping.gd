extends GdUnitTestSuite

const TEST_SCENE = "res://tests/fixtures/jump_test_scene.tscn"

var runner: GdUnitSceneRunner
var player: CharacterBody3D

func before_test() -> void:
	Input.action_release("jump")
	Input.flush_buffered_events()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	runner = scene_runner(TEST_SCENE)
	player = runner.scene().get_node("Player") as CharacterBody3D
	
	player.velocity = Vector3.ZERO
	
	var grounded := false
	
	for i in range(30):
		await runner.simulate_frames(1, 20)
		
		if player.is_on_floor():
			grounded = true
			break
	
	assert_bool(grounded).is_true()

func after_test() -> void:
	if Input.is_action_pressed("jump"):
		runner.simulate_action_release("jump")
		await runner.await_input_processed()
	Input.action_release("jump")

#making this function so i stop writing this same thing over and over lmao
func _tap_jump() -> void:
	runner.simulate_action_press("jump")
	await runner.await_input_processed()
	runner.simulate_action_release("jump")
	await runner.await_input_processed()

func _leave_platform() -> void:
	player.global_position = Vector3(30.0, 0.15, 0.0)
	player.velocity = Vector3.ZERO
	
	var airborne := false
	
	for i in range(3):
		await runner.simulate_frames(1, 20)
		
		if not player.is_on_floor():
			airborne = true
			break
	
	assert_bool(airborne).is_true()

func test_ground_jump_launches_player_upward() -> void:
	await _tap_jump()
	
	assert_bool(player.velocity.y > 0.0).is_true()
	assert_bool(player.is_on_floor()).is_false()

func test_air_jump_launches_player_upward() -> void:
	await _tap_jump()
	
	assert_bool(player.is_on_floor()).is_false()
	assert_bool(bool(player.get("air_jump_available"))).is_true()
	
	player.velocity.y = -5.0
	await _tap_jump()
	
	assert_bool(player.velocity.y > 0.0).is_true()
	assert_bool(bool(player.get("air_jump_available"))).is_false()

func test_third_normal_jump_is_rejected() -> void:
	await _tap_jump()
	await _tap_jump()
	
	assert_bool(bool(player.get("air_jump_available"))).is_false()
	
	player.velocity.y = -5.0
	await _tap_jump()
	
	assert_bool(player.velocity.y < 0.0).is_true()
	assert_bool(bool(player.get("air_jump_available"))).is_false()

# copied and pasted from chatgpt
# this test kept failing and it was making no sense i dont know why
func test_holding_jump_does_not_trigger_air_jump() -> void:
	# ARRANGE: The player starts grounded.
	assert_bool(player.is_on_floor()).is_true()
	assert_bool(
		bool(player.get("air_jump_available"))
	).is_true()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# ACT: Press Space without releasing it.
	Input.action_press("jump")
	await runner.simulate_frames(2, 20)

	# Diagnostic output.
	print(
		"Holding jump: ",
		"pressed=", Input.is_action_pressed("jump"),
		" control=", player.call("_has_movement_control"),
		" grounded=", player.is_on_floor(),
		" vy=", player.velocity.y,
		" air_jump=", player.get("air_jump_available")
	)

	# ASSERT: Initial ground jump occurred.
	assert_bool(player.velocity.y > 0.0).is_true()
	assert_bool(player.is_on_floor()).is_false()

	# ACT: Continue holding for ten frames.
	await runner.simulate_frames(10, 20)

	# ASSERT: Holding Space cannot consume another jump.
	assert_bool(
		bool(player.get("air_jump_available"))
	).is_true()

	# CLEANUP
	Input.action_release("jump")


func test_landing_restores_air_jump() -> void:
	await _tap_jump()
	await _tap_jump()
	
	assert_bool(bool(player.get("air_jump_available"))).is_false()
	
	var landed := false
	
	for i in range(20):
		await runner.simulate_frames(10, 16)
		if player.is_on_floor():
			landed = true
			break
	
	assert_bool(landed).is_true()
	
	if not landed:
		return
	
	await runner.simulate_frames(2, 16)
	
	assert_bool(bool(player.get("air_jump_available"))).is_true()

func test_coyote_jump_within_grace_period() -> void:
	await _leave_platform()
	
	var remaining: float = player.get("coyote_remaining")
	assert_bool(remaining > 0.0).is_true()
	
	player.set("air_jump_available", false)
	
	await _tap_jump()
	
	assert_bool(player.velocity.y > 0.0).is_true()

func test_coyote_jump_after_grace_period_expires() -> void:
	await _leave_platform()
	
	player.set("air_jump_available", false)
	
	var grace_time: float = player.get("coyote_time")
	var max_checks := ceili(grace_time * Engine.physics_ticks_per_second) + 20
	var expired := false
	
	for i in range(max_checks):
		await runner.simulate_frames(1, 16)
		if float(player.get("coyote_remaining")) <= 0.0:
			expired = true
			break
	
	assert_bool(expired).is_true()
	assert_bool(player.is_on_floor()).is_false()
	
	if not expired:
		return
	
	player.set("air_jump_available", false)
	
	await _tap_jump()
	
	assert_bool(player.velocity.y < 0.0).is_true()


func test_jump_buffer_activates_on_landing() -> void:
	# ARRANGE: Start airborne and falling.
	player.global_position = Vector3(0.0, 3.0, 0.0)
	player.velocity = Vector3(0.0, -3.0, 0.0)

	await runner.simulate_frames(2, 20)

	assert_bool(player.is_on_floor()).is_false()

	# Disable other jumping mechanics.
	player.set("air_jump_available", false)
	player.set("coyote_remaining", 0.0)

	# ACT: Press jump while airborne.
	Input.action_press("jump")
	await runner.simulate_frames(2, 20)

	# ASSERT: The input should be buffered.
	var buffer_remaining: float = player.get(
		"jump_buffer_remaining"
	)

	assert_bool(buffer_remaining > 0.0).is_true()
	assert_bool(player.velocity.y < 0.0).is_true()

	# Release jump without advancing more frames.
	Input.action_release("jump")

	# Move close to the floor while the buffer is active.
	player.global_position = Vector3(0.0, 0.15, 0.0)
	player.velocity = Vector3(0.0, -8.0, 0.0)

	# Wait for the buffered jump to activate.
	var jumped := false

	for i in range(12):
		await runner.simulate_frames(1, 20)

		if player.velocity.y > 0.0 and not player.is_on_floor():
			jumped = true
			break

	# Diagnostics if the buffered jump never activates.
	if not jumped:
		print("Final buffer: ", player.get("jump_buffer_remaining"))
		print("Final grounded: ", player.is_on_floor())
		print("Final velocity: ", player.velocity)
		print("Final Y position: ", player.global_position.y)

	# ASSERT: The stored jump should launch the player.
	assert_bool(jumped).is_true()



func test_airborne_jump_input_creates_buffer() -> void:
	# ARRANGE: Start airborne, above the floor.
	player.global_position = Vector3(0.0, 3.0, 0.0)
	player.velocity = Vector3(0.0, -3.0, 0.0)

	await runner.simulate_frames(2, 20)

	assert_bool(player.is_on_floor()).is_false()

	# Disable other jump mechanics.
	player.set("air_jump_available", false)
	player.set("coyote_remaining", 0.0)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# ACT: Press jump while falling.
	Input.action_press("jump")
	await runner.simulate_frames(2, 20)

	# DIAGNOSTICS
	print(
		"Buffer test: ",
		"pressed=", Input.is_action_pressed("jump"),
		" control=", player.call("_has_movement_control"),
		" grounded=", player.is_on_floor(),
		" coyote=", player.get("coyote_remaining"),
		" air_jump=", player.get("air_jump_available"),
		" buffer=", player.get("jump_buffer_remaining"),
		" vy=", player.velocity.y
	)

	# ASSERT: Jump should be stored for landing.
	assert_bool(
		float(player.get("jump_buffer_remaining")) > 0.0
	).is_true()

	# CLEANUP
	Input.action_release("jump")
