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


# How many campaign levels exist.
static func level_count() -> int:
	return LEVELS.size()


# Turns a scene path into a level number (0, 1, 2). Returns -1 if it is not a campaign level.
static func level_index(scene_path: String) -> int:
	for i in range(LEVELS.size()):
		if LEVELS[i]["scene"] == scene_path:
			return i

	return -1


# Reads the save file and returns how many levels are beaten. Missing or broken file = 0.
static func cleared_count() -> int:
	# ConfigFile (Godot): a simple key/value save file, like an .ini file.
	var config := ConfigFile.new()

	# ConfigFile.load(): reads the file from disk. Returns OK if it worked.
	if config.load(save_path) != OK:
		return 0

	# get_value(section, key, default): reads one saved value, or the default if it is missing.
	var value: Variant = config.get_value(SECTION, CLEARED_KEY, 0)

	if not value is int:
		return 0

	# clampi(): keeps the number between 0 and the number of levels.
	return clampi(value, 0, LEVELS.size())


# True if the level can be played: dev unlock is on, or every level before it is beaten.
static func is_unlocked(index: int) -> bool:
	if index < 0 or index >= LEVELS.size():
		return false

	if is_dev_unlocked():
		return true

	return index <= cleared_count()


## Dev tools exist only when running from the Godot editor or a dev_maps
## export, matching the DEV MAP EDITOR menu entry.
# True only in the Godot editor or a dev_maps build.
static func dev_tools_available() -> bool:
	# OS.has_feature(): checks if the game is running in the editor or a dev build.
	return OS.has_feature("editor") or OS.has_feature("dev_maps")


## Dev override that opens every level without marking any as cleared.
## Ignored outside dev builds, so players can never skip ahead.
# True if "unlock all levels" is on. Always false for normal players.
static func is_dev_unlocked() -> bool:
	if not dev_tools_available():
		return false

	var config := ConfigFile.new()

	if config.load(save_path) != OK:
		return false

	return config.get_value(DEV_SECTION, DEV_UNLOCK_KEY, false) == true


# Turns the dev unlock on or off. Real progress is not changed.
static func set_dev_unlocked(enabled: bool) -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	# set_value(section, key, value): changes a value in memory. _write() saves it to disk.
	config.set_value(DEV_SECTION, DEV_UNLOCK_KEY, enabled)
	_write(config)


# True if this level is beaten.
static func is_cleared(index: int) -> bool:
	return index >= 0 and index < cleared_count()


## Records that the level at scene_path was beaten. Replaying an earlier
## level never removes progress. Returns true when this unlocked something new.
# Saves a win. Only the next uncleared level counts, so replaying an old level never undoes progress.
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
# Wipes progress: nothing beaten, dev unlock off.
static func reset() -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	config.set_value(SECTION, CLEARED_KEY, 0)
	config.set_value(DEV_SECTION, DEV_UNLOCK_KEY, false)
	_write(config)


# Writes the number of beaten levels into the config, then saves it.
static func _save(count: int) -> void:
	var config := ConfigFile.new()
	config.load(save_path)
	config.set_value(SECTION, CLEARED_KEY, count)
	_write(config)


# Saves the config file to disk. Shows an error if saving fails.
static func _write(config: ConfigFile) -> void:
	# ConfigFile.save(): writes the file to disk. Returns OK if it worked.
	var error := config.save(save_path)

	if error != OK:
		# push_error(): prints a red error in the Godot debugger.
		push_error("Could not save campaign progress (error %d)" % error)
