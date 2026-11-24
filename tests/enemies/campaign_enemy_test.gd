extends SceneTree

var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func run() -> void:
	var scene = load("res://scenes/enemies/campaign_enemy.tscn")
	var enemy = scene.instantiate()
	root.add_child(enemy)

	# Test 1: Initial state
	check(enemy.health == 100.0, "Starts with 100 HP")
	check(not enemy.is_dead, "Starts alive")
	check(enemy.is_aim_target_active(), "Can be targeted")

	# Test 2: Normal damage
	enemy.apply_damage(25.0, Vector3.ZERO, Vector3.UP)
	check(enemy.health == 75.0, "Takes 25 damage")
	check(
		is_equal_approx(enemy.health_bar.fraction, 0.75),
		"Health bar updates"
	)
	# Test 3: Invalid damage
	enemy.apply_damage(-10.0, Vector3.ZERO, Vector3.UP)
	check(enemy.health == 75.0, "Ignores negative damage")

	# Test 4: Lethal damage
	enemy.apply_damage(1000.0, Vector3.ZERO, Vector3.UP)
	check(enemy.health == 0.0, "Health cannot go below zero")
	check(enemy.is_dead, "Enemy dies at zero HP")
	check(not enemy.is_aim_target_active(), "Dead enemy cannot be targeted")
	check(not enemy.visual.visible, "Dead enemy is hidden")

	# Test 5: Damage after death
	enemy.apply_damage(25.0, Vector3.ZERO, Vector3.UP)
	check(enemy.health == 0.0, "Dead enemy ignores damage")

	# Test 6: Collision after death
	await physics_frame
	await process_frame
	check(enemy.collision.disabled, "Death disables collision")

	# Test 7: No automatic respawn
	check(enemy.is_dead, "Enemy stays dead")

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
