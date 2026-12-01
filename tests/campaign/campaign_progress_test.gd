extends SceneTree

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


func scene(index: int) -> String:
	return PROGRESS.LEVELS[index]["scene"]


func run() -> void:
	PROGRESS.save_path = "user://campaign_progress_unit_%d.cfg" % (
		Time.get_ticks_usec()
	)

	check(PROGRESS.level_count() == 3, "Campaign lists three levels")

	for i in range(PROGRESS.level_count()):
		check(
			ResourceLoader.exists(scene(i)),
			"Level %d scene exists" % (i + 1)
		)

	# Fresh save: only level 1 is playable.
	check(PROGRESS.cleared_count() == 0, "No levels cleared without a save")
	check(PROGRESS.is_unlocked(0), "Level 1 is always unlocked")
	check(not PROGRESS.is_unlocked(1), "Level 2 starts locked")
	check(not PROGRESS.is_unlocked(2), "Level 3 starts locked")

	# Beating a locked level directly (e.g. F6 in the editor) cannot skip ahead.
	check(
		not PROGRESS.record_cleared(scene(2)),
		"Clearing a locked level does not count"
	)
	check(not PROGRESS.is_unlocked(2), "Level 3 is still locked")

	# Dev unlock opens everything without faking any clears.
	check(
		PROGRESS.dev_tools_available(),
		"Dev tools are available when running from the editor"
	)

	PROGRESS.set_dev_unlocked(true)
	check(PROGRESS.is_dev_unlocked(), "Dev unlock turns on")
	check(PROGRESS.is_unlocked(1), "Dev unlock opens level 2")
	check(PROGRESS.is_unlocked(2), "Dev unlock opens level 3")
	check(not PROGRESS.is_unlocked(3), "Dev unlock adds no extra levels")
	check(PROGRESS.cleared_count() == 0, "Dev unlock leaves saved progress alone")
	check(
		not PROGRESS.record_cleared(scene(2)),
		"Beating level 3 early with dev unlock does not count"
	)

	PROGRESS.set_dev_unlocked(false)
	check(not PROGRESS.is_unlocked(1), "Turning dev unlock off relocks level 2")

	check(
		PROGRESS.record_cleared(scene(0)),
		"Clearing level 1 is recorded"
	)
	check(PROGRESS.is_cleared(0), "Level 1 shows as cleared")
	check(PROGRESS.is_unlocked(1), "Level 2 unlocks after level 1")
	check(not PROGRESS.is_unlocked(2), "Level 3 stays locked")

	# Replaying an earlier level never moves progress backward.
	check(
		not PROGRESS.record_cleared(scene(0)),
		"Replaying level 1 does not change progress"
	)
	check(PROGRESS.cleared_count() == 1, "Progress stays at one level")

	PROGRESS.record_cleared(scene(1))
	check(PROGRESS.is_unlocked(2), "Level 3 unlocks after level 2")

	PROGRESS.record_cleared(scene(2))
	check(PROGRESS.cleared_count() == 3, "All three levels cleared")
	check(not PROGRESS.is_unlocked(3), "No level exists past level 3")

	check(
		not PROGRESS.record_cleared("res://scenes/testing/movement_test.tscn"),
		"Non-campaign scenes do not affect progress"
	)

	# Progress is read from disk, so a fresh ConfigFile sees the same value.
	var config := ConfigFile.new()
	check(config.load(PROGRESS.save_path) == OK, "Progress file is written")
	check(
		config.get_value(PROGRESS.SECTION, PROGRESS.CLEARED_KEY) == 3,
		"Progress file stores the cleared count"
	)

	# A damaged save falls back to a fresh campaign instead of crashing.
	config.set_value(PROGRESS.SECTION, PROGRESS.CLEARED_KEY, "garbage")
	config.save(PROGRESS.save_path)
	check(PROGRESS.cleared_count() == 0, "Invalid save value resets progress")

	config.set_value(PROGRESS.SECTION, PROGRESS.CLEARED_KEY, 99)
	config.save(PROGRESS.save_path)
	check(PROGRESS.cleared_count() == 3, "Out-of-range save value is clamped")

	PROGRESS.set_dev_unlocked(true)
	PROGRESS.reset()
	check(PROGRESS.cleared_count() == 0, "Reset clears progress")
	check(not PROGRESS.is_dev_unlocked(), "Reset turns dev unlock off")
	check(not PROGRESS.is_unlocked(1), "Reset relocks level 2")

	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(PROGRESS.save_path)
	)

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
