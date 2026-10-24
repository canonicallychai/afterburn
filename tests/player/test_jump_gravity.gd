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

func test_gravity_increases_falling_speed() -> void:
	var initial_velocity := player.velocity.y
	
	await runner.simulate_frames(3)
	
	assert_bool(player.velocity.y < initial_velocity).is_true()

func test_terminal_fall_speed() -> void:
	var terminal_speed: float = player.get("terminal_fall_speed")
	player.velocity.y = -terminal_speed
	
	await runner.simulate_frames(3)
	
	assert_bool(player.is_on_floor()).is_false()
	assert_bool(absf(player.velocity.y + terminal_speed) < 0.01).is_true()

func test_fall_speed_above_limit_is_clamped() -> void:
	var terminal_speed: float = player.get("terminal_fall_speed")
	player.velocity.y = -(terminal_speed + 10.0)
	
	await runner.simulate_frames(1)
	
	assert_bool(player.is_on_floor()).is_false()
	assert_bool(absf(player.velocity.y + terminal_speed) < 0.01).is_true()
