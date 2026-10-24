extends GdUnitTestSuite

const PLAYER_SCENE = "res://scenes/player/first_person_player.tscn"

var runner: GdUnitSceneRunner
var player: CharacterBody3D

func before_test() -> void:
	runner = scene_runner(PLAYER_SCENE)
	player = runner.scene() as CharacterBody3D
	
	player.global_position = Vector3(0, 10, 0)
	player.velocity = Vector3.ZERO
	
	await runner.simulate_frames(1)
	
	assert_bool(player.is_on_floor()).is_false()

# integration testing between input, player controller, and physics processing
func test_forward_movement_in_air() -> void:
	runner.simulate_action_press("move_forward")
	await runner.await_input_processed()
	await runner.simulate_frames(2)
	
	var expected_speed: float = player.get("move_speed")
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	
	var horizontal_velocity := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var expected_velocity := forward * expected_speed
	
	assert_bool(horizontal_velocity.distance_to(forward * expected_speed) < 0.05).is_true()
	
	runner.simulate_action_release("move_forward")
	await runner.await_input_processed()

func test_releasing_input_stops_air_movement() -> void:
	runner.simulate_action_press("move_forward")
	await runner.await_input_processed()
	await runner.simulate_frames(2)
	
	var initial_horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	
	assert_bool(initial_horizontal_speed > 0.0).is_true()
	
	runner.simulate_action_release("move_forward")
	await runner.await_input_processed()
	await runner.simulate_frames(2)
	
	assert_bool(is_zero_approx(player.velocity.x)).is_true()
	assert_bool(is_zero_approx(player.velocity.z)).is_true()

func test_diagonal_air_movement_speed() -> void:
	runner.simulate_action_press("move_forward")
	runner.simulate_action_press("move_right")
	await runner.await_input_processed()
	await runner.simulate_frames(2)
	
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var expected_speed: float = player.get("move_speed")
	
	assert_bool(absf(horizontal_speed - expected_speed) < 0.05).is_true()
	
	runner.simulate_action_release("move_forward")
	runner.simulate_action_release("move_right")
	await runner.await_input_processed()
	
