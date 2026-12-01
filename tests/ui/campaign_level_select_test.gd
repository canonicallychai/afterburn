extends SceneTree

const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")
const SELECT_SCENE = preload("res://scenes/ui/campaign_level_select.tscn")

var failures: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func run() -> void:
	PROGRESS.save_path = "user://campaign_select_test_%d.cfg" % (
		Time.get_ticks_usec()
	)

	var select = SELECT_SCENE.instantiate()
	root.add_child(select)
	current_scene = select

	await process_frame

	var buttons: Array[Button] = select.level_buttons

	check(buttons.size() == 3, "Level select shows all three levels")

	if buttons.size() != 3:
		print("Total failures: ", failures)
		quit(1)
		return

	check(not buttons[0].disabled, "Level 1 is playable on a fresh save")
	check(buttons[1].disabled, "Level 2 is locked on a fresh save")
	check(buttons[2].disabled, "Level 3 is locked on a fresh save")
	check("LOCKED" in buttons[1].text, "Locked level says it is locked")
	check("Level 1" in buttons[1].text, "Locked level names what to beat")

	# Pressing a locked level must not leave the menu.
	select._launch(2)
	await process_frame
	await process_frame

	check(current_scene == select, "Locked level cannot be launched")

	# Dev unlock button opens every level, then relocks them.
	var dev_button: Button = select.dev_unlock_button

	check(dev_button != null, "Dev unlock button is shown in the editor")

	if dev_button != null:
		check("Unlock all" in dev_button.text, "Dev button offers to unlock")

		dev_button.pressed.emit()

		check(
			not buttons[1].disabled and not buttons[2].disabled,
			"Dev unlock makes levels 2 and 3 playable"
		)
		check(
			"dev unlocked" in buttons[2].text,
			"Dev-opened level is labelled as dev unlocked"
		)
		check("Relock" in dev_button.text, "Dev button offers to relock")
		check(PROGRESS.cleared_count() == 0, "Dev unlock does not mark clears")

		dev_button.pressed.emit()

		check(
			buttons[1].disabled and buttons[2].disabled,
			"Relocking restores the locks"
		)

	PROGRESS.record_cleared(PROGRESS.LEVELS[0]["scene"])
	select.refresh()

	check("CLEARED" in buttons[0].text, "Beaten level shows as cleared")
	check(not buttons[1].disabled, "Level 2 unlocks after beating level 1")
	check(buttons[2].disabled, "Level 3 stays locked")

	PROGRESS.record_cleared(PROGRESS.LEVELS[1]["scene"])
	PROGRESS.record_cleared(PROGRESS.LEVELS[2]["scene"])
	select.refresh()

	var all_open := true
	for button in buttons:
		all_open = all_open and not button.disabled

	check(all_open, "Every level is replayable after finishing the campaign")
	check(
		"complete" in select.details.text,
		"Finishing the campaign is announced"
	)

	# Pressing an unlocked level opens that level.
	buttons[1].pressed.emit()
	for i in range(6):
		await process_frame
	check(
		current_scene != null and current_scene.scene_file_path == PROGRESS.LEVELS[1]["scene"],
		"Pressing Level 2 opens Level 2"
	)

	if current_scene != null:
		current_scene.queue_free()
	current_scene = null
	paused = false

	await process_frame

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(PROGRESS.save_path)
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
