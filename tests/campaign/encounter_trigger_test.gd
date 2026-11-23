
extends SceneTree

var failures: int = 0


class SignalRecorder:
	extends RefCounted

	var trigger_count: int = 0
	var started_counts: Array[int] = []
	var cleared_count: int = 0

	func on_triggered() -> void:
		trigger_count += 1

	func on_started(count: int) -> void:
		started_counts.append(count)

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
	var trigger_scene := load(
		"res://scenes/campaign/encounter_trigger.tscn"
	) as PackedScene

	var encounter_scene := load(
		"res://scenes/campaign/encounter_manager.tscn"
	) as PackedScene

	if trigger_scene == null or encounter_scene == null:
		push_error("Required encounter scenes could not load")
		quit(1)
		return

	# Create an encounter without automatic spawning.
	var encounter = encounter_scene.instantiate()
	encounter.auto_start = false
	root.add_child(encounter)

	# Create the trigger and assign its encounter.
	var trigger = trigger_scene.instantiate()
	trigger.set_encounter(encounter)
	root.add_child(trigger)

	var recorder := SignalRecorder.new()

	trigger.triggered.connect(recorder.on_triggered)
	encounter.encounter_started.connect(recorder.on_started)
	encounter.encounter_cleared.connect(recorder.on_cleared)

	# Test 1: Trigger configuration
	check(trigger.monitoring, "Trigger monitoring enabled")
	check(
		trigger.collision_layer == 0,
		"Trigger does not block physics bodies"
	)
	check(
		(trigger.collision_mask & 1) != 0,
		"Trigger detects collision layer 1"
	)

	# Test 2: Initial state
	check(
		not trigger.has_triggered,
		"Trigger starts inactive"
	)
	check(
		not encounter.has_started,
		"Encounter has not started"
	)
	check(
		encounter.get_remaining_enemy_count() == 0,
		"No enemies spawned initially"
	)

	# Test 3: Non-player objects cannot activate trigger.
	var dummy := StaticBody3D.new()
	root.add_child(dummy)

	trigger._on_body_entered(dummy)

	check(
		not trigger.has_triggered,
		"Non-player cannot activate trigger"
	)
	check(
		encounter.get_remaining_enemy_count() == 0,
		"Non-player does not spawn enemies"
	)

	# Create a simulated player.
	var player := StaticBody3D.new()
	player.name = "FakePlayer"
	player.add_to_group("combat_player")
	root.add_child(player)

	# Test 4: Player activates the trigger.
	trigger._on_body_entered(player)

	check(
		trigger.has_triggered,
		"Player activates trigger"
	)
	check(
		encounter.has_started,
		"Encounter starts after activation"
	)
	check(
		encounter.get_remaining_enemy_count() == 2,
		"Encounter spawns both default enemies"
	)
	check(
		recorder.trigger_count == 1,
		"Trigger signal emitted once"
	)
	check(
		recorder.started_counts == [2],
		"Encounter started signal reports two enemies"
	)

	# Test 5: Duplicate activation
	trigger._on_body_entered(player)
	trigger._on_body_entered(player)

	check(
		encounter.get_remaining_enemy_count() == 2,
		"Repeated entries do not duplicate enemies"
	)
	check(
		recorder.trigger_count == 1,
		"Trigger activates only once"
	)
	check(
		recorder.started_counts.size() == 1,
		"Encounter starts only once"
	)

	# Test 6: Encounter completion
	var enemies: Array = encounter.active_enemies.duplicate()

	if enemies.size() != 2:
		push_error("Expected two enemies for completion test")
		quit(1)
		return

	enemies[0].apply_damage(
		9999.0,
		Vector3.ZERO,
		Vector3.UP
	)

	check(
		encounter.get_remaining_enemy_count() == 1,
		"One enemy remains after first defeat"
	)
	check(
		not encounter.is_cleared,
		"Encounter remains active"
	)

	enemies[1].apply_damage(
		9999.0,
		Vector3.ZERO,
		Vector3.UP
	)

	check(
		encounter.get_remaining_enemy_count() == 0,
		"All enemies defeated"
	)
	check(
		encounter.is_cleared,
		"Encounter is cleared"
	)
	check(
		recorder.cleared_count == 1,
		"Clear signal emitted exactly once"
	)

	# Test 7: Trigger remains inactive after completion
	trigger._on_body_entered(player)

	check(
		recorder.trigger_count == 1,
		"Cleared encounter cannot reactivate"
	)
	check(
		encounter.get_remaining_enemy_count() == 0,
		"No enemies respawn after completion"
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
