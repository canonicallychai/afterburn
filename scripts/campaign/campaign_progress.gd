extends RefCounted

## Saved campaign progress. Level 1 is always unlocked; clearing a level
## unlocks the one after it. Progress is stored in user:// so it survives
## restarts.

const LEVELS: Array[Dictionary] = [
	{
		"title": "LEVEL 1",
		"scene": "res://scenes/campaign/campaign_level.tscn",
	},
	{
		"title": "LEVEL 2",
		"scene": "res://scenes/campaign/campaign_level_2.tscn",
	},
	{
		"title": "LEVEL 3",
		"scene": "res://scenes/campaign/campaign_level_3.tscn",
	},
]

const DEFAULT_SAVE_PATH := "user://campaign_progress.cfg"
const SECTION := "campaign"
const CLEARED_KEY := "cleared_levels"
const DEV_SECTION := "dev"
const DEV_UNLOCK_KEY := "unlock_all_levels"

## Tests point this at a temporary file so they never touch real progress.
static var save_path: String = DEFAULT_SAVE_PATH


static func level_count() -> int:
	return LEVELS.size()


static func level_index(scene_path: String) -> int:
	for i in range(LEVELS.size()):
		if LEVELS[i]["scene"] == scene_path:
			return i

	return -1


static func cleared_count() -> int:
	var config := ConfigFile.new()

	if config.load(save_path) != OK:
		return 0

	var value: Variant = config.get_value(SECTION, CLEARED_KEY, 0)

	if not value is int:
		return 0

	return clampi(value, 0, LEVELS.size())


static func is_unlocked(index: int) -> bool:
	if index < 0 or index >= LEVELS.size():
		return false

	if is_dev_unlocked():
		return true

	return index <= cleared_count()


## Dev tools exist only when running from the Godot editor or a dev_maps
## export, matching the DEV MAP EDITOR menu entry.
static func dev_tools_available() -> bool:
	return OS.has_feature("editor") or OS.has_feature("dev_maps")


## Dev override that opens every level without marking any as cleared.
## Ignored outside dev builds, so players can never skip ahead.
static func is_dev_unlocked() -> bool:
	if not dev_tools_available():
		return false

	var config := ConfigFile.new()

	if config.load(save_path) != OK:
		return false

	return config.get_value(DEV_SECTION, DEV_UNLOCK_KEY, false) == true


static func set_dev_unlocked(enabled: bool) -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	config.set_value(DEV_SECTION, DEV_UNLOCK_KEY, enabled)
	_write(config)


static func is_cleared(index: int) -> bool:
	return index >= 0 and index < cleared_count()


## Records that the level at scene_path was beaten. Replaying an earlier
## level never removes progress. Returns true when this unlocked something new.
static func record_cleared(scene_path: String) -> bool:
	var index := level_index(scene_path)

	if index < 0:
		return false

	var previous := cleared_count()

	# Levels are cleared in order, so only the next uncleared level counts.
	if index != previous:
		return false

	_save(index + 1)
	return true


## Back to a fresh campaign: nothing cleared and the dev unlock off.
static func reset() -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	config.set_value(SECTION, CLEARED_KEY, 0)
	config.set_value(DEV_SECTION, DEV_UNLOCK_KEY, false)
	_write(config)


static func _save(count: int) -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	config.set_value(SECTION, CLEARED_KEY, count)
	_write(config)


static func _write(config: ConfigFile) -> void:
	var error := config.save(save_path)

	if error != OK:
		push_error("Could not save campaign progress (error %d)" % error)
