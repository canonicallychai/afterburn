extends SceneTree
## Campaign levels: the level list, saved progress, the level select, playing
## Level 1's three encounters through their real triggers, moving on to Level 2,
## death restarts staying on the same level, and finishing the campaign.

const LEVELS := preload("res://scripts/campaign/campaign_levels.gd")
const MAP_DOCUMENT := preload("res://scripts/maps/map_document.gd")
const PROGRESS := "user://campaign_levels_test.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func until_scene_changes(previous: Node) -> Node:
	for i in 120:
		await process_frame
		if current_scene != previous and is_instance_valid(current_scene) and current_scene.is_node_ready():
			return current_scene
	return null

func run() -> void:
	var audio: Node = root.get_node("AudioManager")
	audio.automatic_music = false
	DirAccess.remove_absolute(PROGRESS)
	LEVELS.current_index = -1

	check(LEVELS.count() >= 2, "The campaign has at least two levels")
	for index in LEVELS.count():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEVELS.level(index)["map"]))
		check(data is Dictionary and MAP_DOCUMENT.campaign_issues(data.pieces).is_empty(), "%s's map is a valid campaign map" % LEVELS.display_name(index))
	check(LEVELS.level(0)["map"] == "res://Afterburn Maps/s_lvl.json" and LEVELS.level(1)["map"] == "res://Afterburn Maps/s_lvlattempt2.json", "Level 1 is the s_lvl course and Level 2 is s_lvlattempt2")

	check(LEVELS.unlocked_count(PROGRESS) == 1 and LEVELS.is_unlocked(0, PROGRESS) and not LEVELS.is_unlocked(1, PROGRESS), "A new player can only play Level 1")
	var corrupt := ConfigFile.new()
	corrupt.set_value("progress", "unlocked", "lots")
	corrupt.save(PROGRESS)
	check(LEVELS.unlocked_count(PROGRESS) == 1, "Unreadable progress falls back to Level 1")
	DirAccess.remove_absolute(PROGRESS)

	var select: Node = load(LEVELS.SELECT_SCENE).instantiate()
	select.progress_path = PROGRESS
	root.add_child(select)
	current_scene = select
	await frames(1)
	check(select.levels.item_count == LEVELS.count() and select.levels.is_item_disabled(1) and not select.levels.is_item_disabled(0), "The level select lists every level and locks the ones not reached")
	select._selected(1)
	check(select.play.disabled and select.details.text.contains("Finish Level 1"), "A locked level explains how to unlock it")
	select.levels.select(0)
	select._selected(0)
	check(not select.play.disabled, "Level 1 can be played")
	select.launch()
	var level: Node = await until_scene_changes(select)
	check(level != null and level.level_index == 0 and level.map_path == LEVELS.level(0)["map"], "Playing Level 1 loads its map")
	level.progress_path = PROGRESS
	check(level.banner.visible and level.banner_title.text == "LEVEL 1 · THE CLIMB", "The level's name shows as it starts")
	check(level.campaign_encounters.size() == 3, "Level 1 has three encounters")

	var player: Node3D = level.get_node("CampaignPlayer")
	var stand := [Vector3(0, 0.1, -20), Vector3(0, 0.1, -62), Vector3(2.25, 7.1, -82)]
	var expected := [3, 4, 3]
	var completed := [false]
	level.level_completed.connect(func(): completed[0] = true)
	for index in 3:
		var encounter: Node = level.campaign_encounters[index]
		player.global_position = stand[index]
		player.velocity = Vector3.ZERO
		await frames(4)
		check(encounter.has_started and encounter.active_enemies.size() == expected[index], "Walking into encounter %d's trigger releases its %d enemies" % [index + 1, expected[index]])
		check(encounter.active_enemies.all(func(enemy): return enemy.body.avatar.visible), "Encounter %d's enemies are 3D characters" % (index + 1))
		for enemy in encounter.active_enemies.duplicate():
			enemy.apply_damage(1000.0, enemy.global_position, Vector3.UP)
		await frames(2)
		check(encounter.is_cleared and level.next_encounter_index == index + 1, "Defeating them clears encounter %d" % (index + 1))
	check(completed[0] and level.level_complete, "Clearing the last encounter completes the level")
	check(LEVELS.unlocked_count(PROGRESS) == 2, "Finishing Level 1 saves that Level 2 is unlocked")
	check(level.banner_title.text == "LEVEL 1 COMPLETE" and level.banner_detail.text.contains("Level 2"), "The banner announces the next level")
	check(audio.get_children().any(func(node): return node is AudioStreamPlayer and node.stream == audio.get_effect_stream(&"level_complete")), "A jingle plays for finishing the level")

	level.complete_remaining = 0.05
	var second: Node = await until_scene_changes(level)
	check(second != null and second.level_index == 1 and second.map_path == LEVELS.level(1)["map"] and second.campaign_encounters.size() == 2, "The countdown moves on to Level 2")
	second.progress_path = PROGRESS
	second._on_campaign_death_finished()
	var restarted: Node = await until_scene_changes(second)
	check(restarted != null and restarted.level_index == 1 and restarted.map_path == LEVELS.level(1)["map"], "Dying restarts the same level, not the first one")
	restarted.progress_path = PROGRESS
	for index in restarted.campaign_encounters.size():
		restarted._on_campaign_encounter_cleared(index)
	check(restarted.level_complete and restarted.banner_title.text == "CAMPAIGN COMPLETE", "Finishing the last level completes the campaign")
	restarted.complete_remaining = 0.05
	var back: Node = await until_scene_changes(restarted)
	check(back != null and back.scene_file_path == LEVELS.SELECT_SCENE and LEVELS.current_index == -1, "After the last level the game returns to the level select")
	back.queue_free()
	await frames(2)

	var direct: Node = load(LEVELS.SCENE).instantiate()
	direct.progress_path = PROGRESS
	root.add_child(direct)
	current_scene = direct
	await frames(2)
	check(direct.level_index == -1 and direct.map_path == direct.MAP_PATH, "Opening the campaign scene directly still plays its own map")
	for index in direct.campaign_encounters.size():
		direct._on_campaign_encounter_cleared(index)
	await frames(3)
	check(direct.level_complete and direct.banner_title.text == "LEVEL COMPLETE" and current_scene == direct, "A direct launch announces completion without changing level")
	direct.queue_free()
	await frames(2)

	DirAccess.remove_absolute(PROGRESS)
	LEVELS.current_index = -1
	audio.automatic_music = true
	print("Campaign levels failures: ", failures)
	quit(1 if failures else 0)
