
extends SceneTree

const DOC = preload("res://scripts/maps/map_document.gd")
const EDITOR_SCENE = preload("res://scenes/ui/map_editor.tscn")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func find_playtest_button(editor) -> Button:
	for node in editor.find_children(
		"*", "Button", true, false
	):
		if node.text == "PLAYTEST CAMPAIGN":
			return node as Button

	return null


func find_navigation(campaign: Node) -> Node:
	for node in campaign.find_children(
		"*", "CanvasLayer", true, false
	):
		if node.has_method("_find_editor_playtest_campaign"):
			return node

	return null


func add_campaign_piece(
	editor,
	kind: String,
	id: int,
	x: float
) -> void:
	editor.add_piece(kind)
	editor.edit_selected(x, 0)
	editor.edit_encounter_id(float(id))


func test_geometry_only(editor) -> void:
	check(
		editor.validate_campaign_map(),
		"Geometry-only map passes campaign validation"
	)

	var button := find_playtest_button(editor)

	check(
		button != null,
		"Playtest Campaign button exists"
	)

	if button == null:
		return

	button.pressed.emit()

	check(
		is_instance_valid(editor.live),
		"Campaign button launches gameplay"
	)

	if not is_instance_valid(editor.live):
		return

	check(
		editor.live.is_editor_playtest,
		"Campaign is configured as editor playtest"
	)

	check(
		editor.live.campaign_encounters.is_empty(),
		"Geometry-only playtest creates no encounters"
	)

	check(
		not editor.ui.visible,
		"Editor interface is hidden during playtest"
	)

	check(
		not is_instance_valid(editor.return_layer),
		"Campaign has no floating return button"
	)

	check(
		current_scene == editor,
		"Map editor remains the current scene"
	)

	editor.stop_playtest()

	await process_frame

	check(
		not is_instance_valid(editor.live),
		"Stopping playtest removes campaign instance"
	)

	check(
		editor.ui.visible,
		"Stopping playtest restores editor interface"
	)


func test_invalid_campaign(editor) -> void:
	add_campaign_piece(
		editor, "pursuer_spawn", 2, 3.0
	)

	check(
		not editor.validate_campaign_map(),
		"Enemy without trigger fails validation"
	)

	editor.playtest_campaign()

	check(
		not is_instance_valid(editor.live),
		"Invalid campaign cannot launch"
	)

	check(
		editor.ui.visible,
		"Invalid campaign leaves editor visible"
	)

	# Complete Encounter 2.
	add_campaign_piece(
		editor, "encounter_trigger", 2, 1000.0
	)

	check(
		editor.validate_campaign_map(),
		"Adding missing trigger fixes validation"
	)

	# Add Encounter 5.
	add_campaign_piece(
		editor, "gunner_spawn", 5, -3.0
	)

	add_campaign_piece(
		editor, "encounter_trigger", 5, 1020.0
	)

	check(
		editor.validate_campaign_map(),
		"Two authored encounters pass validation"
	)


func test_authored_playtest(editor) -> void:
	var original: Array = editor.pieces.duplicate(true)

	editor.playtest_campaign()

	check(
		is_instance_valid(editor.live),
		"Authored campaign launches successfully"
	)

	if not is_instance_valid(editor.live):
		return

	var campaign = editor.live

	check(
		campaign.playtest_pieces == original,
		"Playtest includes unsaved editor objects"
	)

	check(
		editor.campaign_playtest_snapshot == original,
		"Editor stores complete map snapshot"
	)

	check(
		campaign.campaign_encounters.size() == 2,
		"Playtest creates two authored encounters"
	)

	check(
		campaign.campaign_triggers.size() == 2,
		"Playtest creates two authored triggers"
	)

	check(
		editor.pieces == original,
		"Launching playtest preserves editor data"
	)

	check(
		not is_instance_valid(editor.return_layer),
		"Authored campaign has no floating return button"
	)

	if (
		campaign.campaign_encounters.size() != 2
		or campaign.campaign_triggers.size() != 2
	):
		editor.stop_playtest()
		return

	var first = campaign.campaign_encounters[0]
	var second = campaign.campaign_encounters[1]

	check(
		first.get_meta("encounter_id") == 2,
		"Encounter 2 is loaded first"
	)

	check(
		second.get_meta("encounter_id") == 5,
		"Encounter 5 is loaded second"
	)

	var player := get_first_node_in_group("combat_player")

	check(
		player != null,
		"Playtest creates a combat player"
	)

	if player == null:
		editor.stop_playtest()
		return

	# Activate and complete the first encounter.
	campaign.campaign_triggers[0].call(
		"_on_body_entered",
		player
	)

	check(
		first.has_started,
		"First playtest encounter activates"
	)

	check(
		first.get_remaining_enemy_count() == 1,
		"First encounter spawns one enemy"
	)

	var enemies: Array = first.active_enemies.duplicate()

	for enemy in enemies:
		enemy.apply_damage(
			9999.0,
			Vector3.ZERO,
			Vector3.UP
		)

	check(
		first.is_cleared,
		"First playtest encounter clears"
	)

	check(
		campaign.next_encounter_index == 1,
		"Playtest progression advances"
	)

	check(
		campaign.campaign_triggers[1].is_armed,
		"Second playtest encounter unlocks"
	)

	# Verify the snapshot is independent of runtime data.
	campaign.playtest_pieces.clear()

	check(
		editor.pieces == original,
		"Runtime data changes cannot modify editor pieces"
	)

	check(
		editor.campaign_playtest_snapshot == original,
		"Runtime data changes cannot modify restart snapshot"
	)

	# Simulate the death timer completing.
	var death_state := player.get_node_or_null(
		"PlayerDeathState"
	)

	check(
		death_state != null,
		"Playtest player has a death state"
	)

	if death_state == null:
		editor.stop_playtest()
		return

	var old_instance_id: int = campaign.get_instance_id()

	death_state.emit_signal("duration_finished")

	await process_frame
	await process_frame

	check(
		is_instance_valid(editor.live),
		"Campaign restarts after death signal"
	)

	if not is_instance_valid(editor.live):
		return

	var restarted = editor.live

	check(
		restarted.get_instance_id() != old_instance_id,
		"Restart creates a new campaign instance"
	)

	check(
		current_scene == editor,
		"Restart does not replace map editor scene"
	)

	check(
		restarted.playtest_pieces == original,
		"Restart restores original map snapshot"
	)

	check(
		restarted.next_encounter_index == 1,
		"Death restores cleared encounter progression"
	)

	check(
		restarted.campaign_encounters.size() == 2,
		"Restart restores authored encounters"
	)

	if restarted.campaign_encounters.size() == 2:
		check(
			restarted.campaign_encounters[0].is_cleared,
			"Death keeps the completed encounter cleared"
		)

		check(
			not restarted.campaign_encounters[1].has_started,
			"Restart resets second encounter"
		)

	if restarted.campaign_triggers.size() == 2:
		check(
			not restarted.campaign_triggers[0].is_armed,
			"Death leaves the cleared trigger disabled"
		)

		check(
			restarted.campaign_triggers[1].is_armed,
			"Death arms the next uncleared trigger"
		)

	check(
		not is_instance_valid(editor.return_layer),
		"Floating return button stays hidden after restart"
	)

	check(
		editor.pieces == original,
		"Restart preserves unsaved editor data"
	)

	# Test the actual pause menu exit button.
	var navigation := find_navigation(restarted)

	check(
		navigation != null,
		"Restarted campaign contains pause navigation"
	)

	if navigation == null:
		editor.stop_playtest()
		return

	var retry_instance_id: int = restarted.get_instance_id()
	await navigation.open_pause()
	navigation.get_node("%RetryButton").pressed.emit()
	await root.get_node("LevelTransition").finished
	restarted = editor.live
	check(restarted.get_instance_id() != retry_instance_id and current_scene == editor, "RETRY rebuilds the embedded campaign behind the white transition")
	check(restarted.next_encounter_index == 0 and restarted.playtest_pieces == original and not paused, "RETRY restores the original editor campaign from the start")
	navigation = find_navigation(restarted)

	var select_button := navigation.get_node_or_null(
		"%SelectButton"
	) as Button

	check(
		select_button != null,
		"Pause menu exit button exists"
	)

	if select_button == null:
		editor.stop_playtest()
		return

	check(
		select_button.text == "LEAVE",
		"Pause menu displays correct exit label"
	)

	var pause_event := InputEventAction.new()
	pause_event.action = "ui_cancel"
	pause_event.pressed = true

	navigation.call("_input", pause_event)

	check(
		paused,
		"Campaign pause menu pauses gameplay"
	)

	await create_timer(0.5).timeout
	select_button.pressed.emit()

	await process_frame
	await process_frame

	check(
		current_scene == editor,
		"Pause menu exit retains map editor scene"
	)

	if not is_instance_valid(editor):
		return

	check(
		not is_instance_valid(editor.live),
		"Pause menu exit removes campaign instance"
	)

	check(
		not paused,
		"Returning to editor unpauses game"
	)

	check(
		editor.ui.visible,
		"Returning restores editor interface"
	)

	check(
		editor.pieces == original,
		"Returning preserves all unsaved map objects"
	)

	check(
		editor.campaign_playtest_snapshot.is_empty(),
		"Returning clears playtest snapshot"
	)

	check(
		Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"Returning restores visible mouse cursor"
	)

	check(
		editor.view.render_target_update_mode
		== SubViewport.UPDATE_ALWAYS,
		"Returning restores editor viewport"
	)

	# Verify undo history survived gameplay.
	var last_index: int = editor.pieces.size() - 1

	editor.undo()

	check(
		editor.pieces.size() == original.size(),
		"Undo history survives campaign playtest"
	)

	if editor.pieces.size() == original.size():
		check(
			editor.pieces[last_index].encounter_id == 1,
			"Undo restores previous encounter assignment"
		)

	editor.redo()

	check(
		editor.pieces == original,
		"Redo restores complete authored map"
	)

	# Verify repeated playtesting works.
	editor.playtest_campaign()

	check(
		is_instance_valid(editor.live),
		"Campaign can be launched repeatedly"
	)

	editor.stop_playtest()

	await process_frame

	check(
		editor.pieces == original,
		"Repeated playtesting preserves map objects"
	)


func run() -> void:
	var editor = EDITOR_SCENE.instantiate()

	root.add_child(editor)
	current_scene = editor

	await process_frame

	# Start with a controlled geometry-only fixture.
	editor.pieces = DOC.starter()
	editor.refresh()

	await test_geometry_only(editor)

	test_invalid_campaign(editor)

	await test_authored_playtest(editor)

	paused = false

	if is_instance_valid(editor):
		if is_instance_valid(editor.live):
			editor.stop_playtest()

		current_scene = null
		editor.queue_free()

	await process_frame
	await process_frame

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
