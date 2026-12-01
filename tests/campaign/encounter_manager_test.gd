
extends SceneTree

var failures: int = 0


class SignalRecorder:
	extends RefCounted

	var started_counts: Array[int] = []
	var remaining_counts: Array[int] = []
	var cleared_count: int = 0

	func on_started(count: int) -> void:
		started_counts.append(count)

	func on_enemy_defeated(
		_enemy: Node3D,
		remaining: int
	) -> void:
		remaining_counts.append(remaining)

	func on_cleared() -> void:
		cleared_count += 1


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
		"res://scenes/campaign/encounter_manager.tscn"
	) as PackedScene

	if scene == null:
		push_error("Could not load encounter manager")
		quit(1)
		return

	var encounter = scene.instantiate()

	# Disable automatic spawning so tests control
	# exactly when the encounter starts.
	encounter.auto_start = false

	root.add_child(encounter)

	var recorder := SignalRecorder.new()

	encounter.encounter_started.connect(
		recorder.on_started
	)
	encounter.enemy_defeated.connect(
		recorder.on_enemy_defeated
	)
	encounter.encounter_cleared.connect(
		recorder.on_cleared
	)

	# Test 1: Initial state
	check(
		not encounter.has_started,
		"Encounter starts inactive"
	)
	check(
		not encounter.is_cleared,
		"Encounter starts uncleared"
	)
	check(
		encounter.get_remaining_enemy_count() == 0,
		"No enemies before activation"
	)

	# Test 2: Spawn both enemy types
	encounter.start_encounter()

	check(
		encounter.has_started,
		"Encounter starts successfully"
	)
	check(
		encounter.get_remaining_enemy_count() == 2,
		"Spawns two enemies"
	)
	check(
		recorder.started_counts == [2],
		"Emits encounter_started with correct count"
	)

	var enemies: Array = encounter.active_enemies.duplicate()

	if enemies.size() != 2:
		push_error("Expected two enemies; cannot continue")
		quit(1)
		return

	var pursuer = enemies[0]
	var gunner = enemies[1]

	check(
		pursuer.get_script().resource_path ==
		"res://scripts/enemies/campaign_melee_enemy.gd",
		"First enemy is a Pursuer"
	)

	check(
		gunner.get_script().resource_path ==
		"res://scripts/enemies/campaign_orb_enemy.gd",
		"Second enemy is an Orb caster"
	)

	check(
		pursuer.global_position.distance_to(
			encounter.pursuer_spawn.global_position
		) < 0.01,
		"Pursuer spawns at its marker"
	)

	check(
		gunner.global_position.distance_to(
			encounter.gunner_spawn.global_position
		) < 0.01,
		"Gunner spawns at its marker"
	)

	# Test 3: Starting twice must not duplicate enemies
	encounter.start_encounter()

	check(
		encounter.get_remaining_enemy_count() == 2,
		"Starting twice does not duplicate enemies"
	)
	check(
		recorder.started_counts.size() == 1,
		"Start signal is emitted only once"
	)

	# Test 4: Defeat the Pursuer
	pursuer.apply_damage(
		9999.0,
		Vector3.ZERO,
		Vector3.UP
	)

	check(pursuer.is_dead, "Pursuer is defeated")
	check(
		encounter.get_remaining_enemy_count() == 1,
		"One enemy remains"
	)
	check(
		not encounter.is_cleared,
		"Encounter is not cleared after first defeat"
	)
	check(
		recorder.remaining_counts == [1],
		"Defeat signal reports one remaining enemy"
	)

	# Test 5: Duplicate defeat must not change counts
	encounter._on_enemy_defeated(pursuer)

	check(
		encounter.get_remaining_enemy_count() == 1,
		"Duplicate defeat does not reduce count"
	)
	check(
		recorder.remaining_counts.size() == 1,
		"Duplicate defeat does not emit another signal"
	)

	# Test 6: Defeat the Gunner
	gunner.apply_damage(
		9999.0,
		Vector3.ZERO,
		Vector3.UP
	)

	check(gunner.is_dead, "Gunner is defeated")
	check(
		encounter.get_remaining_enemy_count() == 0,
		"No enemies remain"
	)
	check(
		encounter.is_cleared,
		"Encounter is marked cleared"
	)
	check(
		recorder.remaining_counts == [1, 0],
		"Defeat counts progress from one to zero"
	)
	check(
		recorder.cleared_count == 1,
		"Encounter cleared signal fires once"
	)

	# Test 7: Clearing again must be harmless
	encounter._clear_encounter()

	check(
		recorder.cleared_count == 1,
		"Encounter cannot clear twice"
	)

	# Test 8: Cleared encounters cannot restart
	encounter.start_encounter()

	check(
		encounter.get_remaining_enemy_count() == 0,
		"Cleared encounter cannot respawn enemies"
	)
	
	# Test 9: Additional enemy spawns
	test_additional_spawns(scene)

	await process_frame

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)


func test_additional_spawns(scene: PackedScene) -> void:
	var encounter = scene.instantiate()
	encounter.auto_start = false

	var pursuer_positions: Array[Vector3] = [
		Vector3(5, 0, 10),
		Vector3(7, 0, 10)
	]

	var gunner_positions: Array[Vector3] = [
		Vector3(9, 0, 10)
	]

	encounter.extra_pursuer_positions = pursuer_positions
	encounter.extra_gunner_positions = gunner_positions

	root.add_child(encounter)

	var recorder := SignalRecorder.new()

	encounter.encounter_started.connect(recorder.on_started)
	encounter.encounter_cleared.connect(recorder.on_cleared)

	encounter.start_encounter()

	# Two original enemies plus three additional enemies.
	check(
		encounter.get_remaining_enemy_count() == 5,
		"Spawns five enemies"
	)

	check(
		recorder.started_counts == [5],
		"Reports correct total enemy count"
	)

	# Verify additional spawn positions.
	for position in pursuer_positions:
		check(
			has_enemy_at(encounter, position),
			"Pursuer spawns at configured position"
		)

	for position in gunner_positions:
		check(
			has_enemy_at(encounter, position),
			"Gunner spawns at configured position"
		)

	# Defeat every enemy.
	var enemies: Array = encounter.active_enemies.duplicate()

	for enemy in enemies:
		enemy.apply_damage(
			9999.0,
			Vector3.ZERO,
			Vector3.UP
		)

	check(
		encounter.get_remaining_enemy_count() == 0,
		"All five enemies are removed from active count"
	)

	check(
		encounter.is_cleared,
		"Encounter clears after all five enemies die"
	)

	check(
		recorder.cleared_count == 1,
		"Encounter cleared signal emits exactly once"
	)


func has_enemy_at(encounter: Node, position: Vector3) -> bool:
	for enemy in encounter.active_enemies:
		if enemy.global_position.distance_to(position) < 0.01:
			return true

	return false
