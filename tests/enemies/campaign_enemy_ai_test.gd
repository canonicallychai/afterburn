
extends SceneTree

var failures: int = 0

const IDLE: int = 0
const PURSUING: int = 1


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func run() -> void:
	var scene := load(
		"res://scenes/enemies/campaign_enemy.tscn"
	)

	if scene == null:
		push_error("Could not load campaign enemy scene")
		quit(1)
		return

	var enemy = scene.instantiate()
	root.add_child(enemy)

	# Increase timeout so our test target does not need
	# a physics body for line-of-sight raycasts.
	enemy.line_of_sight_timeout = 10.0

	# Test 1: Initial AI state
	check(enemy.ai_state == IDLE, "Starts in IDLE")
	check(enemy.current_target == null, "Starts without target")

	# Create a simulated target.
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = enemy.global_position + Vector3(0, 0, -10)

	# Test 2: Pursuit state
	enemy.current_target = target
	enemy._update_ai_state()

	check(
		enemy.ai_state == PURSUING,
		"Enters PURSUING when target exists"
	)

	# Test 3: Pursuit movement
	var starting_position: Vector3 = enemy.global_position

	for i in range(12):
		await physics_frame

	var movement: Vector3 = enemy.global_position - starting_position
	movement.y = 0.0

	check(
		movement.length() > 0.01,
		"Moves horizontally toward target"
	)

	# Test 4: Stopping distance
	target.global_position = enemy.global_position + Vector3(0, 0, -1)

	for i in range(3):
		await physics_frame

	check(
		absf(enemy.velocity.x) < 0.01
		and absf(enemy.velocity.z) < 0.01,
		"Stops moving within stopping distance"
	)

	# Test 5: Disengagement
	target.global_position = enemy.global_position + Vector3(
		0, 0, -(enemy.disengage_range + 10.0)
	)

	for i in range(3):
		await physics_frame

	check(enemy.current_target == null, "Loses distant target")
	check(enemy.ai_state == IDLE, "Returns to IDLE")

	# Test 6: Death prevents further AI movement
	enemy.current_target = target
	enemy._update_ai_state()
	enemy.die()

	var death_position: Vector3 = enemy.global_position

	for i in range(3):
		await physics_frame

	check(enemy.is_dead, "Enemy remains defeated")
	check(
		enemy.global_position.distance_to(death_position) < 0.01,
		"Defeated enemy stops moving"
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
