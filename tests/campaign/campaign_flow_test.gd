extends SceneTree
## Campaign flow around the fights: campaign pause menu (wording, Restart
## level, Level select), the NEXT FIGHT marker, and the campaign-complete
## screen after the final level.

const LEVEL_1 := "res://scenes/campaign/campaign_level.tscn"
const LEVEL_SELECT := "res://scenes/ui/campaign_level_select.tscn"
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


func frames(count: int) -> void:
	for i in range(count):
		await process_frame


func open_level() -> Node:
	var level = load(LEVEL_1).instantiate()
	root.add_child(level)
	current_scene = level
	return level


func clear_fight(level, index: int) -> void:
	var player: Node3D = level.get_node("CampaignPlayer")
	level.campaign_triggers[index].call("_on_body_entered", player)
	var encounter = level.campaign_encounters[index]
	for enemy in encounter.active_enemies.duplicate():
		enemy.apply_damage(9999.0, enemy.global_position, Vector3.UP)


func run() -> void:
	PROGRESS.save_path = "user://campaign_flow_test_%d.cfg" % Time.get_ticks_usec()
	root.get_node("Popups").clear()

	# --- Pause menu in the campaign ---
	var level = open_level()
	await frames(3)
	var menu: Node = level.find_child("TrainingNavigation", true, false)
	check(menu != null, "Campaign has a pause menu")
	check(menu.get_node("Overlay/Center/Title").text == "PAUSED", "Campaign pause has a PAUSED title")
	check(menu.buttons.get_child_count() == 4, "Campaign pause offers RESUME, RETRY, OPTIONS, and LEAVE")
	check(menu.get_node("%SelectButton").text == "LEAVE", "Campaign pause offers LEAVE")

	# --- NEXT FIGHT marker ---
	var marker: Label3D = level.next_fight_marker
	check(marker != null and marker.visible, "NEXT FIGHT marker shows at the start")
	check(marker.global_position.distance_to(level.campaign_triggers[0].global_position) < 6.0, "Marker floats over the first fight's trigger")
	check("NEXT FIGHT" in marker.text and " m" in marker.text, "Marker shows the distance")

	var player: Node3D = level.get_node("CampaignPlayer")
	level.campaign_triggers[0].call("_on_body_entered", player)
	await frames(1)
	check(not marker.visible, "Marker hides during a fight")
	for enemy in level.campaign_encounters[0].active_enemies.duplicate():
		enemy.apply_damage(9999.0, enemy.global_position, Vector3.UP)
	await frames(1)
	check(marker.visible and marker.global_position.distance_to(level.campaign_triggers[1].global_position) < 6.0, "Marker moves to the next fight")
	check(root.get_node("Popups").current_message == "AREA CLEARED", "Clearing a campaign encounter triggers AREA CLEARED")

	# --- Restart level reloads from the start ---
	await menu.open_pause()
	menu.retry_button.pressed.emit()
	check(root.get_node("LevelTransition").phase == "covering" and paused and current_scene == level, "RETRY freezes the old level while the white curtain fills")
	await root.get_node("LevelTransition").finished
	check(current_scene != level and current_scene.scene_file_path == LEVEL_1, "Restart level reloads the level")
	check(not paused, "Restart level unpauses")
	check(current_scene.next_encounter_index == 0, "Restarted level begins at the first fight")
	level = current_scene

	# --- Level select from the pause menu ---
	level.find_child("TrainingNavigation", true, false).get_node("%SelectButton").pressed.emit()
	await root.get_node("LevelTransition").finished
	check(current_scene.scene_file_path == LEVEL_SELECT, "Pause menu Level select opens the level picker")
	current_scene.queue_free()
	current_scene = null
	await frames(2)

	# --- Campaign complete after the final level ---
	# Level 1 stands in for the last level: no next level means it is final.
	level = open_level()
	level.next_level_scene = ""
	await frames(3)
	for i in range(level.campaign_triggers.size()):
		clear_fight(level, i)
	await frames(3)
	var complete: Node = level.get_node_or_null("CampaignComplete")
	await create_timer(0.5).timeout
	check(complete != null, "Clearing the final level shows the campaign-complete screen")
	check(complete != null and complete.find_child("Title", true, false).text == "CAMPAIGN\nCLEARED", "Screen announces CAMPAIGN CLEARED on two lines")
	check(paused, "Game pauses behind the complete screen")
	check(not level.next_fight_marker.visible, "No NEXT FIGHT marker once everything is won")
	if complete != null:
		check(complete.find_children("*", "Button", true, false).size() == 1, "Campaign-cleared screen has only MAIN MENU")
		complete.find_child("MainMenuButton", true, false).pressed.emit()
		await root.get_node("LevelTransition").finished
		check(current_scene.scene_file_path == "res://scenes/ui/title_screen.tscn" and not paused, "MAIN MENU opens the new title screen and unpauses")

	if current_scene != null:
		current_scene.queue_free()
	current_scene = null
	paused = false
	await frames(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS.save_path))

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
