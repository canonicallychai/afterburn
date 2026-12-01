extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")
const CAMPAIGN_SCENE = preload("res://scenes/campaign/campaign_level.tscn")
const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")
const CHECKPOINT_META := &"campaign_checkpoint"

var failures: int = 0
var map_path: String = ""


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


# Three one-enemy fights. Triggers sit far away so only the test fires them.
func create_test_map() -> Array:
	var pieces: Array = DOC.starter()
	var enemy_size := Vector3(1, 2.1, 1)
	var trigger_size := Vector3(6, 3, 9)

	for id in [1, 2, 3]:
		pieces.append(make_piece(
			"pursuer_spawn",
			id,
			Vector3(3 * id, 0, -4),
			enemy_size
		))

		pieces.append(make_piece(
			"encounter_trigger",
			id,
			Vector3(1000 + 20 * id, 1000, 1000),
			trigger_size
		))

	return pieces


func load_level():
	var level = CAMPAIGN_SCENE.instantiate()
	level.map_path = map_path
	level.enable_enemies = true
	root.add_child(level)
	current_scene = level
	return level


func unload_level(level) -> void:
	current_scene = null
	level.queue_free()
	await process_frame
	await process_frame


func defeat_all_enemies(encounter) -> void:
	for enemy in encounter.active_enemies.duplicate():
		if is_instance_valid(enemy):
			enemy.apply_damage(9999.0, Vector3.ZERO, Vector3.UP)


func player_of(level) -> CharacterBody3D:
	return level.get_node_or_null("CampaignPlayer") as CharacterBody3D


func spawn_position(level) -> Vector3:
	var spawn := level.find_child("Player1", true, false) as Node3D
	return spawn.global_position if spawn != null else Vector3.INF


func run() -> void:
	var pieces := create_test_map()

	check(DOC.campaign_issues(pieces).is_empty(), "Checkpoint fixture is valid")

	map_path = "user://campaign_checkpoint_test_%d.json" % Time.get_ticks_usec()
	PROGRESS.save_path = "user://campaign_checkpoint_progress_%d.cfg" % (
		Time.get_ticks_usec()
	)

	var file := FileAccess.open(map_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "pieces": pieces}))
	file.close()

	# --- Fresh level: no checkpoint until a fight starts. ---
	var level = load_level()
	var player := player_of(level)

	check(player != null, "Campaign spawns a player")
	check(not level.has_checkpoint, "No checkpoint before the first fight")

	var restart_button := level.find_child("RestartButton", true, false) as Button
	check(
		restart_button != null and restart_button.text == "Restart level",
		"Campaign pause menu offers Restart level"
	)
	check(not level.restored_from_checkpoint, "Fresh load is not a respawn")

	# Dying before any checkpoint restarts from the beginning.
	level._save_checkpoint_for_restart()
	check(
		not has_meta(CHECKPOINT_META),
		"Death before any fight saves no checkpoint"
	)

	# --- Fight 1: entering it saves a checkpoint at the last grounded spot. ---
	var reached: Array[int] = []
	level.checkpoint_reached.connect(func(index: int): reached.append(index))

	var ground_1 := Transform3D(Basis.IDENTITY, Vector3(5, 1, 5))
	level.last_grounded_transform = ground_1
	level.campaign_triggers[0].call("_on_body_entered", player)

	check(level.has_checkpoint, "Entering fight 1 saves a checkpoint")
	check(reached == [0], "Checkpoint signal reports fight 1")
	check(
		level.checkpoint_transform.origin.is_equal_approx(ground_1.origin),
		"Checkpoint uses the last grounded position"
	)
	check(
		level.get_node_or_null("CheckpointNotice") != null,
		"Player is told a checkpoint was reached"
	)

	defeat_all_enemies(level.campaign_encounters[0])
	check(level.next_encounter_index == 1, "Fight 1 clears")

	# --- Fight 2 moves the checkpoint forward. ---
	var ground_2 := Transform3D(Basis.IDENTITY, Vector3(7, 1, 7))
	level.last_grounded_transform = ground_2
	level.campaign_triggers[1].call("_on_body_entered", player)

	check(
		level.checkpoint_transform.origin.is_equal_approx(ground_2.origin),
		"Entering fight 2 moves the checkpoint"
	)
	check(
		level.campaign_encounters[1].get_remaining_enemy_count() == 1,
		"Fight 2 is in progress"
	)

	# Die mid-fight 2.
	level._save_checkpoint_for_restart()
	check(has_meta(CHECKPOINT_META), "Death saves the checkpoint")

	await unload_level(level)

	# --- Respawn: player at checkpoint, fight 1 stays won, fight 2 resets. ---
	level = load_level()
	player = player_of(level)

	check(level.restored_from_checkpoint, "Reloaded level respawns at checkpoint")
	check(
		not has_meta(CHECKPOINT_META),
		"Checkpoint is used once and then cleared"
	)
	check(
		player.global_position.is_equal_approx(ground_2.origin),
		"Player respawns at the fight 2 checkpoint"
	)
	check(level.next_encounter_index == 1, "Campaign resumes at fight 2")

	var first = level.campaign_encounters[0]
	check(first.is_cleared, "Fight 1 stays cleared after respawn")
	check(
		first.get_remaining_enemy_count() == 0,
		"Fight 1 enemies do not come back"
	)
	check(
		not level.campaign_triggers[0].is_armed,
		"Fight 1 trigger stays off"
	)

	var second = level.campaign_encounters[1]
	check(not second.has_started, "Fight 2 waits for the player again")
	check(level.campaign_triggers[1].is_armed, "Fight 2 trigger is re-armed")
	check(
		not level.campaign_triggers[2].is_armed,
		"Fight 3 is still locked"
	)

	# Re-entering fight 2 starts it fresh with a full set of enemies.
	level.campaign_triggers[1].call("_on_body_entered", player)
	check(
		second.get_remaining_enemy_count() == 1,
		"Fight 2 restarts with its enemies"
	)

	# Clearing it carries on normally to fight 3.
	defeat_all_enemies(second)
	check(level.next_encounter_index == 2, "Fight 2 clears after respawn")
	check(level.campaign_triggers[2].is_armed, "Fight 3 unlocks after respawn")

	# Dying again before fight 3 returns to the fight 2 checkpoint.
	level._save_checkpoint_for_restart()
	var saved: Dictionary = get_meta(CHECKPOINT_META)
	check(int(saved["cleared"]) == 2, "Second death keeps both cleared fights")
	check(
		(saved["transform"] as Transform3D).origin.is_equal_approx(ground_2.origin),
		"Second death still uses the fight 2 checkpoint"
	)

	await unload_level(level)

	# --- Next normal load ignores old checkpoints for other maps. ---
	set_meta(CHECKPOINT_META, {
		"scene": "res://scenes/campaign/campaign_level.tscn",
		"map": "res://Afterburn Maps/some_other_map.json",
		"cleared": 2,
		"transform": Transform3D(Basis.IDENTITY, Vector3(9, 9, 9)),
	})

	level = load_level()
	player = player_of(level)

	check(
		not level.restored_from_checkpoint,
		"Checkpoint from a different map is ignored"
	)
	check(
		player.global_position.is_equal_approx(spawn_position(level)),
		"Player starts at the level spawn"
	)
	check(level.next_encounter_index == 0, "Campaign starts at fight 1")
	check(not has_meta(CHECKPOINT_META), "Stale checkpoint is discarded")

	await unload_level(level)

	# --- Dying after the last fight still finishes the level. ---
	set_meta(CHECKPOINT_META, {
		"scene": "res://scenes/campaign/campaign_level.tscn",
		"map": map_path,
		"cleared": 3,
		"transform": Transform3D(Basis.IDENTITY, Vector3(7, 1, 7)),
	})

	level = load_level()
	await process_frame

	check(level.next_encounter_index == 3, "All fights stay cleared")
	check(
		level.is_advancing_to_next_level,
		"Level still advances when every fight was already won"
	)
	check(PROGRESS.is_cleared(0), "Level clear is still saved")

	await unload_level(level)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(map_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS.save_path))

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
