extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")
const CAMPAIGN_SCENE = preload("res://scenes/campaign/campaign_level.tscn")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func make_piece(
	kind: String,
	id: int,
	position: Vector3,
	size: Vector3 = Vector3(1, 2.1, 1),
	yaw: float = 0.0
) -> Dictionary:
	var item: Dictionary = DOC.piece(kind)

	item["encounter_id"] = id
	item["position"] = [position.x, position.y, position.z]
	item["size"] = [size.x, size.y, size.z]
	item["yaw"] = yaw

	return item


func test_empty_groups(level) -> void:
	var pieces: Array = DOC.starter()

	var groups: Array[Dictionary] = (
		level._get_authored_encounter_groups(pieces)
	)

	check(
		groups.is_empty(),
		"Geometry-only map creates no encounter groups"
	)


func test_authored_groups(level) -> void:
	var pieces: Array = DOC.starter()

	# Intentionally use unordered and nonconsecutive IDs.
	pieces.append(make_piece(
		"gunner_spawn", 10, Vector3(-100, 0, 0)
	))

	pieces.append(make_piece(
		"pursuer_spawn", 2, Vector3(200, 0, 0)
	))

	pieces.append(make_piece(
		"pursuer_spawn", 5, Vector3(50, 0, 0)
	))

	pieces.append(make_piece(
		"gunner_spawn", 2, Vector3(-200, 0, 0)
	))

	pieces.append(make_piece(
		"pursuer_spawn", 10, Vector3(100, 0, 0)
	))

	var trigger_2 := make_piece(
		"encounter_trigger",
		2,
		Vector3(20, 1.5, 0),
		Vector3(6, 3, 9),
		45.0
	)

	pieces.append(trigger_2)

	pieces.append(make_piece(
		"encounter_trigger",
		5,
		Vector3(40, 1.5, 0),
		Vector3(8, 3, 10)
	))

	pieces.append(make_piece(
		"encounter_trigger",
		10,
		Vector3(60, 1.5, 0),
		Vector3(10, 4, 12)
	))

	check(
		DOC.valid(pieces),
		"Authored encounter fixture is schema-valid"
	)

	check(
		DOC.campaign_issues(pieces).is_empty(),
		"Authored encounter fixture is structurally valid"
	)

	var groups: Array[Dictionary] = (
		level._get_authored_encounter_groups(pieces)
	)

	check(
		groups.size() == 3,
		"Creates exactly three encounter groups"
	)

	if groups.size() != 3:
		return

	check(
		groups[0]["id"] == 2,
		"Encounter 2 is first"
	)

	check(
		groups[1]["id"] == 5,
		"Encounter 5 is second"
	)

	check(
		groups[2]["id"] == 10,
		"Encounter 10 is third"
	)

	check(
		groups[0]["pursuers"].size() == 1,
		"Encounter 2 has one Pursuer"
	)

	check(
		groups[0]["gunners"].size() == 1,
		"Encounter 2 has one Gunner"
	)

	check(
		groups[1]["pursuers"].size() == 1,
		"Encounter 5 has one Pursuer"
	)

	check(
		groups[1]["gunners"].is_empty(),
		"Encounter 5 has no Gunners"
	)

	check(
		groups[2]["pursuers"].size() == 1,
		"Encounter 10 has one Pursuer"
	)

	check(
		groups[2]["gunners"].size() == 1,
		"Encounter 10 has one Gunner"
	)

	# Positions on opposite sides of the map still belong
	# to the same encounter when their IDs match.
	check(
		groups[0]["pursuers"].has(Vector3(200, 0, 0)),
		"Positive X does not affect encounter assignment"
	)

	check(
		groups[0]["gunners"].has(Vector3(-200, 0, 0)),
		"Negative X does not affect encounter assignment"
	)

	check(
		groups[0]["trigger_position"].is_equal_approx(
			Vector3(20, 1.5, 0)
		),
		"Trigger position is preserved"
	)

	check(
		groups[0]["trigger_size"].is_equal_approx(
			Vector3(6, 3, 9)
		),
		"Trigger dimensions are preserved"
	)

	check(
		groups[0]["trigger_basis"].is_equal_approx(
			DOC.piece_basis(trigger_2)
		),
		"Trigger rotation is preserved"
	)

	var total_enemies: int = 0

	for group in groups:
		total_enemies += group["pursuers"].size()
		total_enemies += group["gunners"].size()

	check(
		total_enemies == 5,
		"Every configured enemy belongs to an encounter"
	)


func run() -> void:
	var level = CAMPAIGN_SCENE.instantiate()

	test_empty_groups(level)
	test_authored_groups(level)

	level.free()

	await process_frame

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
