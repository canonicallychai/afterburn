
extends SceneTree

const ENCOUNTER_SCENE = preload(
	"res://scenes/campaign/encounter_manager.tscn"
)

var failures: int = 0


class SignalRecorder:
	extends RefCounted

	var started_count: int = 0
	var cleared_count: int = 0
	var failed_count: int = 0
	var failure_reason: String = ""

	func on_started(_count: int) -> void:
		started_count += 1

	func on_cleared() -> void:
		cleared_count += 1

	func on_failed(reason: String) -> void:
		failed_count += 1
		failure_reason = reason


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func create_encounter():
	var encounter = ENCOUNTER_SCENE.instantiate()

	encounter.auto_start = false
	encounter.spawn_marker_enemies = false

	root.add_child(encounter)

	return encounter


func connect_recorder(encounter) -> SignalRecorder:
	var recorder := SignalRecorder.new()

	encounter.encounter_started.connect(
		recorder.on_started
	)
	encounter.encounter_cleared.connect(
		recorder.on_cleared
	)
	encounter.encounter_failed.connect(
		recorder.on_failed
	)

	return recorder


func test_empty_encounter() -> void:
	var encounter = create_encounter()
	var recorder := connect_recorder(encounter)

	encounter.start_encounter()

	check(
		encounter.has_failed,
		"Empty encounter is marked failed"
	)
	check(
		not encounter.is_cleared,
		"Empty encounter does not clear"
	)
	check(
		recorder.failed_count == 1,
		"Empty encounter emits failure signal"
	)
	check(
		recorder.started_count == 0,
		"Empty encounter does not emit started signal"
	)
	check(
		recorder.cleared_count == 0,
		"Empty encounter does not emit cleared signal"
	)
	check(
		not recorder.failure_reason.is_empty(),
		"Failure includes an explanation"
	)

	encounter.queue_free()


func test_missing_enemy_scene() -> void:
	var encounter = create_encounter()
	var recorder := connect_recorder(encounter)

	encounter.pursuer_scene = null
	encounter.extra_pursuer_positions.append(
		Vector3(5, 0, 0)
	)

	encounter.start_encounter()

	check(
		encounter.has_failed,
		"Missing enemy scene fails encounter"
	)
	check(
		not encounter.is_cleared,
		"Missing scene does not clear encounter"
	)
	check(
		encounter.get_remaining_enemy_count() == 0,
		"No enemies remain after failure"
	)
	check(
		recorder.failed_count == 1,
		"Missing scene emits failure signal"
	)
	check(
		recorder.cleared_count == 0,
		"Missing scene does not emit cleared signal"
	)

	encounter.queue_free()


func test_partial_spawn_failure() -> void:
	var encounter = create_encounter()
	var recorder := connect_recorder(encounter)

	encounter.extra_pursuer_positions.append(
		Vector3(5, 0, 0)
	)
	encounter.extra_gunner_positions.append(
		Vector3(10, 0, 0)
	)

	# Pursuer can spawn, but Gunner cannot.
	encounter.gunner_scene = null

	encounter.start_encounter()

	check(
		encounter.has_failed,
		"Partial spawn fails encounter"
	)
	check(
		encounter.get_remaining_enemy_count() == 0,
		"Partial enemy spawns are removed from tracking"
	)
	check(
		not encounter.is_cleared,
		"Partial spawn does not clear encounter"
	)
	check(
		recorder.started_count == 0,
		"Partial encounter does not report successful start"
	)
	check(
		recorder.failed_count == 1,
		"Partial spawn emits failure exactly once"
	)

	# Ensure failed encounters cannot accidentally restart.
	encounter.start_encounter()

	check(
		recorder.failed_count == 1,
		"Repeated start does not duplicate failure"
	)
	check(
		recorder.cleared_count == 0,
		"Failed encounter never emits cleared signal"
	)

	encounter.queue_free()


func test_valid_encounter() -> void:
	var encounter = create_encounter()
	var recorder := connect_recorder(encounter)

	encounter.extra_pursuer_positions.append(
		Vector3(5, 0, 0)
	)
	encounter.extra_gunner_positions.append(
		Vector3(10, 0, 0)
	)

	encounter.start_encounter()

	check(
		not encounter.has_failed,
		"Valid encounter does not fail"
	)
	check(
		encounter.get_remaining_enemy_count() == 2,
		"Valid encounter spawns all configured enemies"
	)
	check(
		recorder.started_count == 1,
		"Valid encounter emits started signal"
	)

	var enemies: Array = encounter.active_enemies.duplicate()

	for enemy in enemies:
		enemy.apply_damage(
			9999.0,
			Vector3.ZERO,
			Vector3.UP
		)

	check(
		encounter.is_cleared,
		"Valid encounter clears after defeating enemies"
	)
	check(
		recorder.cleared_count == 1,
		"Valid encounter emits cleared signal once"
	)
	check(
		recorder.failed_count == 0,
		"Valid encounter never emits failure signal"
	)

	encounter.queue_free()


func run() -> void:
	test_empty_encounter()
	test_missing_enemy_scene()
	test_partial_spawn_failure()
	test_valid_encounter()

	await process_frame

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
