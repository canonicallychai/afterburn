extends RefCounted
## The campaign's levels in order, and the player's saved progress.
## The level select sets current_index before loading the campaign scene. A
## static value survives the scene reloads used for death restarts and for
## moving to the next level. Opening the campaign scene directly (editor,
## tests, map-editor playtest) leaves it at -1 and plays the scene's own map.

const SAVE_PATH := "user://campaign.cfg"
const SCENE := "res://scenes/campaign/campaign_level.tscn"
const SELECT_SCENE := "res://scenes/ui/campaign_select.tscn"
const LEVELS := [
	{
		"title": "Level 1",
		"name": "The Climb",
		"map": "res://Afterburn Maps/s_lvl.json",
		"summary": "Fight up the corridor, clear both rooms of the hall, then make the last jump under fire.",
	},
	{
		"title": "Level 2",
		"name": "The Long Run",
		"map": "res://Afterburn Maps/s_lvlattempt2.json",
		"summary": "A long run east through two ambushes of pursuers and gunners.",
	},
]

## The level being played, or -1 when the campaign scene was opened directly.
static var current_index: int = -1


static func count() -> int:
	return LEVELS.size()


static func level(index: int) -> Dictionary:
	return LEVELS[clampi(index, 0, LEVELS.size() - 1)]


static func display_name(index: int) -> String:
	var info := level(index)
	return "%s · %s" % [info["title"], info["name"]]


static func is_last(index: int) -> bool:
	return index >= LEVELS.size() - 1


## How many levels are playable; the first always is.
static func unlocked_count(path: String = SAVE_PATH) -> int:
	var config := ConfigFile.new()
	var value: Variant = 1
	if config.load(path) == OK:
		value = config.get_value("progress", "unlocked", 1)
	if not (value is int or value is float):
		value = 1
	return clampi(int(value), 1, LEVELS.size())


static func is_unlocked(index: int, path: String = SAVE_PATH) -> bool:
	return index >= 0 and index < unlocked_count(path)


## Records that `index` was finished, which unlocks the level after it.
static func complete(index: int, path: String = SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("progress", "unlocked", maxi(unlocked_count(path), mini(index + 2, LEVELS.size())))
	return config.save(path)


static func start(tree: SceneTree, index: int) -> Error:
	current_index = clampi(index, 0, LEVELS.size() - 1)
	tree.paused = false
	return tree.change_scene_to_file(SCENE)
