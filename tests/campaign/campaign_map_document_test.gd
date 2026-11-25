
extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func make_campaign() -> Array:
	var pieces: Array = DOC.starter()

	# Remove Player 2 from the starter map.
	for i in range(pieces.size() - 1, -1, -1):
		if pieces[i].type == "spawn2":
			pieces.remove_at(i)

	pieces.append(
		DOC.piece(
			"pursuer_spawn",
			Vector3(5, 0, 2),
			Vector3(1, 2.1, 1)
		)
	)

	pieces.append(
		DOC.piece(
			"gunner_spawn",
			Vector3(8, 0, -2),
			Vector3(1, 2.1, 1)
		)
	)

	pieces.append(
		DOC.piece(
			"encounter_trigger",
			Vector3(2, 1.5, 0),
			Vector3(6, 3, 9)
		)
	)

	return pieces


func test_legacy_maps() -> void:
	var pieces: Array = DOC.starter()

	check(
		DOC.valid(pieces),
		"Existing starter map remains valid"
	)

	check(
		DOC.issues(pieces).is_empty(),
		"Existing duel validation remains compatible"
	)

	check(
		not DOC.campaign_issues(pieces).is_empty(),
		"Campaign validation rejects maps without encounters"
	)

	var legacy_map: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(
			"res://Afterburn Maps/s_lvlattempt2.json"
		)
	)

	check(
		legacy_map is Dictionary,
		"Existing campaign JSON can be parsed"
	)

	if legacy_map is Dictionary:
		check(
			DOC.valid(legacy_map.get("pieces")),
			"Existing campaign map remains schema-compatible"
		)


func test_campaign_types() -> void:
	for kind in [
		"pursuer_spawn",
		"gunner_spawn",
		"encounter_trigger"
	]:
		var item: Dictionary = DOC.piece(kind)

		check(
			item.type == kind,
			"Creates " + kind
		)

		check(
			item.get("encounter_id") == 1,
			kind + " defaults to Encounter 1"
		)

		check(
			DOC.valid([item]),
			kind + " passes schema validation"
		)

		var decoded: Variant = JSON.parse_string(
			JSON.stringify([item])
		)

		check(
			DOC.valid(decoded),
			kind + " survives JSON round trip"
		)


func test_encounter_ids() -> void:
	for value in [1, 2, 3.0, 500]:
		var item: Dictionary = DOC.piece("pursuer_spawn")
		item.encounter_id = value

		check(
			DOC.valid([item]),
			"Accepts encounter ID " + str(value)
		)

	for value in [
		0, -1, 1.5, 501, "1",
		null, true, INF, NAN
	]:
		var item: Dictionary = DOC.piece("pursuer_spawn")
		item.encounter_id = value

		check(
			not DOC.valid([item]),
			"Rejects invalid encounter ID " + str(value)
		)

	var missing_id: Dictionary = DOC.piece("gunner_spawn")
	missing_id.erase("encounter_id")

	check(
		not DOC.valid([missing_id]),
		"Rejects missing encounter ID"
	)


func test_invalid_geometry() -> void:
	var item: Dictionary = DOC.piece("pursuer_spawn")
	item.extensions = []

	check(
		not DOC.valid([item]),
		"Campaign objects reject geometry extensions"
	)

	item.erase("extensions")
	item.tiles = []

	check(
		not DOC.valid([item]),
		"Campaign objects reject surface tiles"
	)

	item.erase("tiles")
	item.size = [0, 2, 1]

	check(
		not DOC.valid([item]),
		"Campaign objects reject invalid dimensions"
	)


func test_campaign_validation() -> void:
	var pieces: Array = make_campaign()

	check(
		DOC.valid(pieces),
		"Campaign map passes schema validation"
	)

	check(
		DOC.campaign_issues(pieces).is_empty(),
		"Valid campaign passes structural validation"
	)

	check(
		not DOC.issues(pieces).is_empty(),
		"Duel validation still requires Player 2"
	)

	# Add an empty encounter.
	var empty_encounter: Array = pieces.duplicate(true)
	var extra_trigger: Dictionary = DOC.piece(
		"encounter_trigger"
	)
	extra_trigger.encounter_id = 2
	empty_encounter.append(extra_trigger)

	check(
		not DOC.campaign_issues(empty_encounter).is_empty(),
		"Rejects encounter without enemies"
	)

	# Add an enemy with no associated trigger.
	var missing_trigger: Array = pieces.duplicate(true)
	var extra_enemy: Dictionary = DOC.piece(
		"pursuer_spawn"
	)
	extra_enemy.encounter_id = 2
	missing_trigger.append(extra_enemy)

	check(
		not DOC.campaign_issues(missing_trigger).is_empty(),
		"Rejects encounter without a trigger"
	)

	# Add a second trigger to Encounter 1.
	var duplicate_trigger: Array = pieces.duplicate(true)
	duplicate_trigger.append(
		DOC.piece("encounter_trigger")
	)

	check(
		not DOC.campaign_issues(duplicate_trigger).is_empty(),
		"Rejects duplicate encounter triggers"
	)

	# Create a second valid encounter.
	var multiple: Array = pieces.duplicate(true)

	multiple.append(extra_enemy.duplicate(true))
	multiple.append(extra_trigger.duplicate(true))

	check(
		DOC.campaign_issues(multiple).is_empty(),
		"Supports multiple valid encounters"
	)


func test_json_round_trip() -> void:
	var pieces: Array = make_campaign()

	var decoded: Variant = JSON.parse_string(
		JSON.stringify({
			"version": 1,
			"pieces": pieces
		})
	)

	check(
		decoded is Dictionary,
		"Campaign document survives JSON serialization"
	)

	if not decoded is Dictionary:
		return

	check(
		decoded.get("version") == 1,
		"Existing document version is preserved"
	)

	check(
		DOC.valid(decoded.get("pieces")),
		"Decoded campaign pieces remain valid"
	)

	check(
		DOC.campaign_issues(decoded.pieces).is_empty(),
		"Decoded campaign passes structural validation"
	)



func test_build_compatibility() -> void:
	var pieces: Array = DOC.starter()

	pieces.append(DOC.piece("pursuer_spawn"))
	pieces.append(DOC.piece("gunner_spawn"))
	pieces.append(DOC.piece("encounter_trigger"))

	# Test editor preview compatibility.
	var preview: Node3D = DOC.build(pieces, true)

	check(
		preview != null,
		"Preview map builds successfully"
	)

	if preview != null:
		var geometry := preview.get_node_or_null("Geometry")

		check(
			geometry != null,
			"Preview contains geometry container"
		)

		if geometry != null:
			check(
				geometry.get_child_count() == 1,
				"Campaign objects do not become preview geometry"
			)

		preview.free()

	# Test campaign compatibility.
	var campaign: Node3D = DOC.build(
		pieces, false, false
	)

	check(
		campaign != null,
		"Campaign map builds successfully"
	)

	if campaign != null:
		var geometry := campaign.get_node_or_null("Geometry")

		check(
			geometry != null,
			"Campaign contains geometry container"
		)

		if geometry != null:
			check(
				geometry.get_child_count() == 1,
				"Campaign objects do not become runtime geometry"
			)

		check(
			campaign.get_script() == null,
			"Campaign map does not attach duel controller"
		)

		campaign.free()

	# Test duel compatibility.
	var duel: Node3D = DOC.build(pieces)

	check(
		duel != null,
		"Duel map builds successfully"
	)

	if duel != null:
		var geometry := duel.get_node_or_null("Geometry")

		check(
			geometry != null,
			"Duel contains geometry container"
		)

		if geometry != null:
			check(
				geometry.get_child_count() == 1,
				"Duel map ignores campaign objects"
			)

		var duel_script := duel.get_script() as Script

		check(
			duel_script != null,
			"Existing duel controller is preserved"
		)

		if duel_script != null:
			check(
				duel_script.can_instantiate(),
				"Duel controller script is valid"
			)

		duel.free()



func run() -> void:
	test_legacy_maps()
	test_campaign_types()
	test_encounter_ids()
	test_invalid_geometry()
	test_campaign_validation()
	test_json_round_trip()
	test_build_compatibility()

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
