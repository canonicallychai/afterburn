
extends SceneTree

const DOC = preload(
	"res://scripts/maps/map_document.gd"
)

const CAMPAIGN_SCENE = preload(
	"res://scenes/campaign/campaign_level.tscn"
)

const PROGRESS = preload(
	"res://scripts/campaign/campaign_progress.gd"
)

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func campaign_piece(
	kind: String,
	id: int,
	position: Vector3,
	size: Vector3,
	yaw: float = 0.0
) -> Dictionary:
	var item: Dictionary = DOC.piece(kind)

	item["encounter_id"] = id
	item["position"] = [
		position.x,
		position.y,
		position.z
	]
	item["size"] = [
		size.x,
		size.y,
		size.z
	]
	item["yaw"] = yaw

	return item


func create_test_map() -> Array:
	var pieces: Array = DOC.starter()

	# Encounter 5 deliberately appears before Encounter 2.
	pieces.append(campaign_piece(
		"gunner_spawn",
		5,
		Vector3(-3, 0, -6),
		Vector3(1, 2.1, 1)
	))

	pieces.append(campaign_piece(
		"pursuer_spawn",
		2,
		Vector3(3, 0, 1),
		Vector3(1, 2.1, 1)
	))

	pieces.append(campaign_piece(
		"encounter_trigger",
		5,
		Vector3(-50, 1.5, -3),
		Vector3(8, 3, 6)
	))

	pieces.append(campaign_piece(
		"pursuer_spawn",
		5,
		Vector3(-6, 0, -6),
		Vector3(1, 2.1, 1)
	))

	pieces.append(campaign_piece(
		"encounter_trigger",
		2,
		Vector3(50, 1.5, 3),
		Vector3(4, 3, 9),
		45.0
	))

	return pieces


func write_test_map(
	path: String,
	pieces: Array
) -> bool:
	var file := FileAccess.open(
		path,
		FileAccess.WRITE
	)

	if file == null:
		return false

	file.store_string(JSON.stringify({
		"version": 1,
		"pieces": pieces
	}))

	file.close()

	return true


func create_level(path: String):
	var level = CAMPAIGN_SCENE.instantiate()

	level.map_path = path
	level.enable_enemies = true

	root.add_child(level)
	current_scene = level

	return level


func defeat_all_enemies(encounter) -> void:
	var enemies: Array = encounter.active_enemies.duplicate()

	for enemy in enemies:
		enemy.apply_damage(
			9999.0,
			Vector3.ZERO,
			Vector3.UP
		)


func test_authored_loading(level, pieces: Array) -> void:
	check(
		level.campaign_encounters.size() == 2,
		"Creates exactly two authored encounters"
	)

	check(
		level.campaign_triggers.size() == 2,
		"Creates exactly two authored triggers"
	)

	if (
		level.campaign_encounters.size() != 2
		or level.campaign_triggers.size() != 2
	):
		return

	var first = level.campaign_encounters[0]
	var second = level.campaign_encounters[1]

	var first_trigger = level.campaign_triggers[0]
	var second_trigger = level.campaign_triggers[1]

	# Verify explicit encounter ordering.
	check(
		first.get_meta("encounter_id") == 2,
		"Encounter 2 is ordered first"
	)

	check(
		second.get_meta("encounter_id") == 5,
		"Encounter 5 is ordered second"
	)

	check(
		first_trigger.get_meta("encounter_id") == 2,
		"First trigger belongs to Encounter 2"
	)

	check(
		second_trigger.get_meta("encounter_id") == 5,
		"Second trigger belongs to Encounter 5"
	)

	# Verify enemy configuration.
	check(
		first.extra_pursuer_positions.size() == 1,
		"Encounter 2 contains one Pursuer"
	)

	check(
		first.extra_gunner_positions.is_empty(),
		"Encounter 2 contains no Gunners"
	)

	check(
		second.extra_pursuer_positions.size() == 1,
		"Encounter 5 contains one Pursuer"
	)

	check(
		second.extra_gunner_positions.size() == 1,
		"Encounter 5 contains one Gunner"
	)

	check(
		first.extra_pursuer_positions.has(
			Vector3(3, 0, 1)
		),
		"First Pursuer position matches authored data"
	)

	check(
		second.extra_pursuer_positions.has(
			Vector3(-6, 0, -6)
		),
		"Second Pursuer position matches authored data"
	)

	check(
		second.extra_gunner_positions.has(
			Vector3(-3, 0, -6)
		),
		"Gunner position matches authored data"
	)

	# Verify trigger transforms.
	check(
		first_trigger.global_position.is_equal_approx(
			Vector3(50, 1.5, 3)
		),
		"First trigger uses authored position"
	)

	check(
		second_trigger.global_position.is_equal_approx(
			Vector3(-50, 1.5, -3)
		),
		"Second trigger uses authored position"
	)

	var first_shape := first_trigger.get_node(
		"CollisionShape3D"
	).shape as BoxShape3D

	var second_shape := second_trigger.get_node(
		"CollisionShape3D"
	).shape as BoxShape3D

	check(
		first_shape != null,
		"First trigger uses a box collision shape"
	)

	check(
		second_shape != null,
		"Second trigger uses a box collision shape"
	)

	if first_shape != null:
		check(
			first_shape.size.is_equal_approx(
				Vector3(4, 3, 9)
			),
			"First trigger uses authored dimensions"
		)

	if second_shape != null:
		check(
			second_shape.size.is_equal_approx(
				Vector3(8, 3, 6)
			),
			"Second trigger uses authored dimensions"
		)

	for item in pieces:
		if (
			item.type == "encounter_trigger"
			and item.encounter_id == 2
		):
			check(
				first_trigger.global_transform.basis.is_equal_approx(
					DOC.piece_basis(item)
				),
				"Trigger rotation matches editor rotation"
			)

	# Verify initial progression state.
	check(
		first_trigger.is_armed,
		"First authored trigger starts armed"
	)

	check(
		not second_trigger.is_armed,
		"Second authored trigger starts locked"
	)

	check(
		not first.has_started,
		"First encounter waits for player"
	)

	check(
		not second.has_started,
		"Second encounter waits for progression"
	)

	var player := get_first_node_in_group(
		"combat_player"
	)

	check(
		player != null,
		"Authored campaign creates a combat player"
	)

	if player == null:
		return

	# Simulate entering the locked trigger.
	second_trigger.call(
		"_on_body_entered",
		player
	)

	check(
		not second.has_started,
		"Locked encounter cannot activate early"
	)

	# Simulate entering the first trigger.
	first_trigger.call(
		"_on_body_entered",
		player
	)

	check(
		first.has_started,
		"First authored encounter activates"
	)

	check(
		first.get_remaining_enemy_count() == 1,
		"First encounter spawns one enemy"
	)

	if first.active_enemies.size() == 1:
		check(
			first.active_enemies[0].global_position.is_equal_approx(
				Vector3(3, 0, 1)
			),
			"Runtime enemy spawns at authored position"
		)

	defeat_all_enemies(first)

	check(
		first.is_cleared,
		"First authored encounter clears"
	)

	check(
		level.next_encounter_index == 1,
		"Campaign advances to second encounter"
	)

	check(
		second_trigger.is_armed,
		"Clearing Encounter 2 unlocks Encounter 5"
	)

	second_trigger.call(
		"_on_body_entered",
		player
	)

	check(
		second.has_started,
		"Second authored encounter activates"
	)

	check(
		second.get_remaining_enemy_count() == 2,
		"Second encounter spawns two enemies"
	)

	defeat_all_enemies(second)

	check(
		second.is_cleared,
		"Second authored encounter clears"
	)

	check(
		level.next_encounter_index == 2,
		"Campaign completes all authored encounters"
	)


func test_failed_progression(level) -> void:
	if (
		level.campaign_encounters.size() != 2
		or level.campaign_triggers.size() != 2
	):
		check(false, "Failure test campaign loads")
		return

	var first = level.campaign_encounters[0]
	var second = level.campaign_encounters[1]

	var first_trigger = level.campaign_triggers[0]
	var second_trigger = level.campaign_triggers[1]

	var player := get_first_node_in_group(
		"combat_player"
	)

	check(
		player != null,
		"Failure test has a combat player"
	)

	if player == null:
		return

	# Deliberately prevent the first enemy from spawning.
	first.pursuer_scene = null

	first_trigger.call(
		"_on_body_entered",
		player
	)

	check(
		first.has_failed,
		"Authored encounter reports spawn failure"
	)

	check(
		not first.is_cleared,
		"Failed authored encounter does not clear"
	)

	check(
		level.next_encounter_index == 0,
		"Failed encounter does not advance campaign"
	)

	check(
		not second_trigger.is_armed,
		"Failed encounter leaves next trigger locked"
	)

	second_trigger.call(
		"_on_body_entered",
		player
	)

	check(
		not second.has_started,
		"Cannot bypass failed encounter"
	)


func run() -> void:
	var pieces := create_test_map()

	check(
		DOC.valid(pieces),
		"Authored test map passes schema validation"
	)

	check(
		DOC.campaign_issues(pieces).is_empty(),
		"Authored test map passes campaign validation"
	)

	var path := "user://campaign_loading_test_%d.json" % (
		Time.get_ticks_usec()
	)

	var saved := write_test_map(path, pieces)

	check(saved, "Temporary campaign map saved")

	if not saved:
		print("Total failures: ", failures)
		quit(1)
		return

	# Keep the real save file untouched.
	PROGRESS.save_path = "user://campaign_progress_test_%d.cfg" % (
		Time.get_ticks_usec()
	)

	var level = create_level(path)

	test_authored_loading(level, pieces)

	current_scene = null
	level.queue_free()

	await process_frame
	await process_frame

	# Load a fresh campaign for the failure test.
	level = create_level(path)

	test_failed_progression(level)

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
