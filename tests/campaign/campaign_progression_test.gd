extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")
const CAMPAIGN_SCENE = preload("res://scenes/campaign/campaign_level.tscn")
const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")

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
	size: Vector3
) -> Dictionary:
	var item: Dictionary = DOC.piece(kind)

	item["encounter_id"] = id
	item["position"] = [position.x, position.y, position.z]
	item["size"] = [size.x, size.y, size.z]

	return item


func create_test_map() -> Array:
	var pieces: Array = DOC.starter()

	var enemy_size := Vector3(1, 2.1, 1)
	var trigger_size := Vector3(6, 3, 9)

	# Encounter 1: One Pursuer.
	pieces.append(make_piece(
		"pursuer_spawn",
		1,
		Vector3(3, 0, 0),
		enemy_size
	))

	pieces.append(make_piece(
		"encounter_trigger",
		1,
		Vector3(1000, 1000, 1000),
		trigger_size
	))

	# Encounter 2: One Gunner.
	pieces.append(make_piece(
		"gunner_spawn",
		2,
		Vector3(-3, 0, 0),
		enemy_size
	))

	pieces.append(make_piece(
		"encounter_trigger",
		2,
		Vector3(1020, 1000, 1000),
		trigger_size
	))

	# Encounter 3: Mixed combat.
	pieces.append(make_piece(
		"pursuer_spawn",
		3,
		Vector3(3, 0, -5),
		enemy_size
	))

	pieces.append(make_piece(
		"gunner_spawn",
		3,
		Vector3(-3, 0, -5),
		enemy_size
	))

	pieces.append(make_piece(
		"encounter_trigger",
		3,
		Vector3(1040, 1000, 1000),
		trigger_size
	))

	return pieces


func defeat_all_enemies(encounter) -> void:
	var enemies: Array = encounter.active_enemies.duplicate()

	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.apply_damage(
				9999.0,
				Vector3.ZERO,
				Vector3.UP
			)


func test_progression(level) -> void:
	check(
		level.campaign_encounters.size() == 3,
		"Three encounter managers are created"
	)

	check(
		level.campaign_triggers.size() == 3,
		"Three encounter triggers are created"
	)

	if (
		level.campaign_encounters.size() != 3
		or level.campaign_triggers.size() != 3
	):
		return

	var player := get_first_node_in_group("combat_player")

	check(
		player != null,
		"Campaign creates a combat player"
	)

	if player == null:
		return

	check(
		level.next_encounter_index == 0,
		"Campaign starts at first encounter"
	)

	for i in range(3):
		check(
			level.campaign_triggers[i].is_armed == (i == 0),
			"Initial trigger state is correct for Encounter %d" % (i + 1)
		)

		check(
			not level.campaign_encounters[i].has_started,
			"Encounter %d waits for activation" % (i + 1)
		)

	# Attempt to activate later encounters early.
	for i in range(1, 3):
		level.campaign_triggers[i].call(
			"_on_body_entered",
			player
		)

		check(
			not level.campaign_encounters[i].has_started,
			"Encounter %d cannot activate early" % (i + 1)
		)

	var expected_counts := [1, 1, 2]

	# Complete each encounter sequentially.
	for i in range(3):
		var encounter = level.campaign_encounters[i]
		var trigger = level.campaign_triggers[i]

		check(
			trigger.is_armed,
			"Encounter %d is unlocked" % (i + 1)
		)

		trigger.call("_on_body_entered", player)

		check(
			encounter.has_started,
			"Encounter %d starts" % (i + 1)
		)

		check(
			not encounter.has_failed,
			"Encounter %d starts successfully" % (i + 1)
		)

		check(
			encounter.get_remaining_enemy_count() == expected_counts[i],
			"Encounter %d spawns correct enemy count" % (i + 1)
		)

		# Reentering the trigger must not spawn more enemies.
		trigger.call("_on_body_entered", player)

		check(
			encounter.get_remaining_enemy_count() == expected_counts[i],
			"Repeated trigger entry does not duplicate enemies"
		)

		if i < 2:
			check(
				not level.campaign_triggers[i + 1].is_armed,
				"Next encounter remains locked during combat"
			)

		# For mixed combat, defeat just one enemy first.
		if expected_counts[i] > 1 and encounter.active_enemies.size() > 1:
			encounter.active_enemies[0].apply_damage(
				9999.0,
				Vector3.ZERO,
				Vector3.UP
			)

			check(
				not encounter.is_cleared,
				"Partial enemy defeat does not clear encounter"
			)

			check(
				level.next_encounter_index == i,
				"Partial enemy defeat does not advance campaign"
			)

		defeat_all_enemies(encounter)

		check(
			encounter.is_cleared,
			"Encounter %d clears" % (i + 1)
		)

		check(
			encounter.get_remaining_enemy_count() == 0,
			"No enemies remain in completed encounter"
		)

		check(
			level.next_encounter_index == i + 1,
			"Campaign advances after Encounter %d" % (i + 1)
		)

		if i < 2:
			check(
				level.campaign_triggers[i + 1].is_armed,
				"Next encounter unlocks after completion"
			)

	check(
		level.next_encounter_index == 3,
		"All three encounters are completed"
	)

	# Duplicate completion notifications must not advance again.
	level._on_campaign_encounter_cleared(2)

	check(
		level.next_encounter_index == 3,
		"Duplicate completion does not advance campaign"
	)


func run() -> void:
	var pieces := create_test_map()

	check(
		DOC.valid(pieces),
		"Progression fixture is schema-valid"
	)

	check(
		DOC.campaign_issues(pieces).is_empty(),
		"Progression fixture is structurally valid"
	)

	var path := "user://campaign_progression_%d.json" % (
		Time.get_ticks_usec()
	)

	var file := FileAccess.open(path, FileAccess.WRITE)

	if file == null:
		check(false, "Creates temporary campaign map")
		print("Total failures: ", failures)
		quit(1)
		return

	file.store_string(JSON.stringify({
		"version": 1,
		"pieces": pieces
	}))

	file.close()

	# Keep the real save file untouched.
	PROGRESS.save_path = "user://campaign_progress_test_%d.cfg" % (
		Time.get_ticks_usec()
	)

	var level = CAMPAIGN_SCENE.instantiate()

	level.map_path = path
	level.enable_enemies = true

	root.add_child(level)
	current_scene = level

	test_progression(level)

	check(
		PROGRESS.is_cleared(0) and PROGRESS.is_unlocked(1),
		"Clearing level 1 saves progress and unlocks level 2"
	)

	check(
		not PROGRESS.is_unlocked(2),
		"Level 3 stays locked after only level 1 is cleared"
	)

	current_scene = null
	level.queue_free()

	await process_frame
	await process_frame

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(path)
	)

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(PROGRESS.save_path)
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
