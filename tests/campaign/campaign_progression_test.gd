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


func wait_for_campaign_scene(previous_id: int, expected_path: String) -> Node:
	var deadline := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline:
		var scene := current_scene
		if is_instance_valid(scene) and scene.get_instance_id() != previous_id:
			if scene.scene_file_path == expected_path:
				return scene
			check(false, "Expected %s, got %s" % [expected_path, scene.scene_file_path])
			return null
		await process_frame

	check(false, "Timed out waiting for %s" % expected_path)
	return null


func check_campaign_entry(level, level_number: int) -> bool:
	var label := "Shipped level %d" % level_number
	var player := level.get_node_or_null("CampaignPlayer") as Node3D
	var has_encounters: bool = (
		not level.campaign_encounters.is_empty()
		and level.campaign_triggers.size() == level.campaign_encounters.size()
	)
	check(player != null and player.is_in_group("combat_player"), label + " spawns a combat player")
	check(has_encounters, label + " loads its encounter managers and triggers")
	if player == null or not has_encounters:
		return false

	var starts_at_first: bool = level.next_encounter_index == 0
	var first_armed: bool = level.campaign_triggers[0].is_armed
	var first_waiting: bool = (
		not level.campaign_triggers[0].has_triggered
		and not level.campaign_encounters[0].has_started
	)
	check(starts_at_first, label + " starts at encounter index zero")
	check(first_armed and first_waiting, label + " arms its first encounter before activation")
	return starts_at_first and first_armed and first_waiting


func clear_shipped_encounters(
	level, level_number: int, first_encounter: int,
	before_final_clear: Callable = Callable()
) -> bool:
	var player := level.get_node("CampaignPlayer") as Node3D
	var encounter_count: int = level.campaign_encounters.size()
	for i in range(first_encounter, encounter_count):
		var label := "Level %d encounter %d" % [level_number, i + 1]
		var encounter = level.campaign_encounters[i]
		var trigger: Area3D = level.campaign_triggers[i]
		trigger.body_entered.emit(player)
		var spawned: bool = (
			encounter.has_started and not encounter.has_failed
			and encounter.get_remaining_enemy_count() > 0
		)
		check(spawned, label + " starts through its trigger and spawns enemies")
		if not spawned:
			return false

		if i == encounter_count - 1 and before_final_clear.is_valid():
			before_final_clear.call()
		defeat_all_enemies(encounter)
		var advanced: bool = encounter.is_cleared and level.next_encounter_index == i + 1
		var should_transition := i == encounter_count - 1
		var transition_state_correct: bool = level.is_advancing_to_next_level == should_transition
		check(advanced, label + " clears and advances the encounter index")
		check(transition_state_correct, label + " has the expected level transition state")
		if not advanced or not transition_state_correct:
			return false

	return true



func test_checkpoint_reload(level, scene_path: String) -> Node:
	if level.campaign_encounters.size() < 2:
		check(false, "Level 1 has two encounters for the checkpoint regression")
		return null

	var player := level.get_node("CampaignPlayer") as CharacterBody3D
	var floor_deadline := Time.get_ticks_msec() + 2000
	while not player.is_on_floor() and Time.get_ticks_msec() < floor_deadline:
		await physics_frame
	check(player.is_on_floor(), "Player reaches solid ground before a checkpoint")
	if not player.is_on_floor():
		return null
	await process_frame

	level.campaign_triggers[0].body_entered.emit(player)
	defeat_all_enemies(level.campaign_encounters[0])
	level.campaign_triggers[1].body_entered.emit(player)
	var checkpoint: Transform3D = level.checkpoint_transform
	var interrupted = level.campaign_encounters[1]
	var enemy_count: int = interrupted.get_remaining_enemy_count()
	check(level.has_checkpoint and enemy_count > 0, "Fight 2 records a checkpoint and spawns enemies")
	if not level.has_checkpoint or enemy_count == 0:
		return null

	var previous_id: int = level.get_instance_id()
	var receiver := player.get_node("CombatReceiver")
	var death := player.get_node("PlayerDeathState")
	var completions: Array[bool] = []
	death.duration_finished.connect(func(): completions.append(true))
	receiver.receive_shot(player.global_position + Vector3.RIGHT, receiver.health)
	check(is_zero_approx(receiver.health), "Lethal combat damage drains player health")
	check(death.active and death.remaining > 0.0 and death.overlay.visible,
		"Lethal damage starts the visible death countdown")
	await physics_frame
	await process_frame
	check(current_scene == level and death.remaining > 0.0
		and death.remaining < player.death_state_seconds,
		"Death countdown ticks before the scene is replaced")

	var reloaded := await wait_for_campaign_scene(previous_id, scene_path)
	if reloaded == null:
		return null
	check(completions == [true], "Death countdown finishes once before automatic reload")
	check(reloaded.restored_from_checkpoint and not has_meta(&"campaign_checkpoint"),
		"The fresh scene consumes the checkpoint")
	var respawned := reloaded.get_node("CampaignPlayer") as CharacterBody3D
	check(respawned.global_position.distance_to(checkpoint.origin) < 0.1,
		"New player spawns at the grounded checkpoint")
	var restored_receiver := respawned.get_node("CombatReceiver")
	check(restored_receiver.health == restored_receiver.MAX_HEALTH
		and not respawned.get_node("PlayerDeathState").active,
		"Reload creates a living player with full health")
	check(reloaded.next_encounter_index == 1 and reloaded.campaign_encounters[0].is_cleared
		and reloaded.campaign_encounters[0].get_remaining_enemy_count() == 0
		and not reloaded.campaign_triggers[0].is_armed,
		"The completed fight stays cleared and disarmed")
	check(reloaded.campaign_triggers[1].is_armed and not reloaded.campaign_encounters[1].has_started,
		"The interrupted fight is reset and re-armed")

	await physics_frame
	var capsule := respawned.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule.shape
	query.transform = capsule.global_transform
	query.collision_mask = respawned.collision_mask
	query.exclude = [respawned.get_rid()]
	check(respawned.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(),
		"Restored player capsule has clearance from solid map bodies")
	return reloaded


func finish_during_death(level, scene_path: String) -> Node:
	var player := level.get_node("CampaignPlayer") as CharacterBody3D
	var receiver := player.get_node("CombatReceiver")
	var death := player.get_node("PlayerDeathState")
	# Make the death timer win while leaving both real countdowns active.
	player.death_state_seconds = 1.0
	var kill_player := func():
		receiver.receive_shot(player.global_position + Vector3.RIGHT, receiver.health)
	var previous_id: int = level.get_instance_id()
	if not clear_shipped_encounters(level, 2, 0, kill_player):
		return null
	await process_frame
	check(death.active and death.remaining > 0.0 and level.get_node_or_null("NextLevelCountdown") != null,
		"Death and next-level countdowns are active together")

	var reloaded := await wait_for_campaign_scene(previous_id, scene_path)
	if reloaded == null:
		return null
	check(reloaded.restored_from_checkpoint
		and reloaded.next_encounter_index == reloaded.campaign_encounters.size()
		and reloaded.is_advancing_to_next_level,
		"Death wins the first countdown and the restored clear resumes the transition")
	return reloaded


func test_shipped_campaign_transitions() -> void:
	var scene_paths := [
		"res://scenes/campaign/campaign_level.tscn",
		"res://scenes/campaign/campaign_level_2.tscn",
		"res://scenes/campaign/campaign_level_3.tscn",
	]
	var error := change_scene_to_file(scene_paths[0])
	check(error == OK, "Loads shipped campaign level 1")
	if error != OK:
		return

	var level := await wait_for_campaign_scene(0, scene_paths[0])
	for i in range(scene_paths.size()):
		if level == null or not check_campaign_entry(level, i + 1):
			return
		if i == scene_paths.size() - 1:
			return

		var previous_id := level.get_instance_id()
		if i == 0:
			level = await test_checkpoint_reload(level, scene_paths[0])
			if level == null:
				return
			previous_id = level.get_instance_id()
			if not clear_shipped_encounters(level, i + 1, 1):
				return
		else:
			level = await finish_during_death(level, scene_paths[i])
			if level == null:
				return
			previous_id = level.get_instance_id()
		level = await wait_for_campaign_scene(previous_id, scene_paths[i + 1])
		check(PROGRESS.is_cleared(i) and PROGRESS.is_unlocked(i + 1),
			"Shipped level %d saves its clear and unlocks the next level" % (i + 1))
		check(level != null, "Shipped campaign hands off from level %d to level %d" % [i + 1, i + 2])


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

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS.save_path))
	await test_shipped_campaign_transitions()
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(PROGRESS.save_path)
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
