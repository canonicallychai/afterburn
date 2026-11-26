extends Node3D

const MAP_DOCUMENT = preload("res://scripts/maps/map_document.gd")
const PLAYER_SCENE = preload("res://scenes/player/first_person_player.tscn")
const PAUSE_MENU = preload("res://scenes/ui/training_navigation.tscn")
const MAP_PATH := "res://Afterburn Maps/s_lvlattempt2.json"
@export_group("Campaign Map")
@export_file("*.json") var map_path: String = MAP_PATH

const ENCOUNTER_SCENE = preload("res://scenes/campaign/encounter_manager.tscn")
const ENCOUNTER_TRIGGER_SCENE = preload("res://scenes/campaign/encounter_trigger.tscn")
const LEVELS = preload("res://scripts/campaign/campaign_levels.gd")
const ENEMY_BODY = preload("res://scripts/enemies/enemy_body.gd")

@export var enable_enemies: bool = true
## Seconds the "Level complete" banner shows before the next level loads.
@export var complete_seconds: float = 4.0
## Seconds the level's name shows when it starts.
@export var intro_seconds: float = 2.5

signal playtest_restart_requested
signal playtest_exit_requested
signal level_completed

var is_editor_playtest: bool = false
var playtest_pieces: Array = []

## Position in the campaign, or -1 when this scene was opened directly.
var level_index: int = -1
## Where progress is saved; tests point this at a scratch file.
var progress_path: String = LEVELS.SAVE_PATH
var level_complete: bool = false
var complete_remaining: float = 0.0
var banner_remaining: float = 0.0
var banner: CanvasLayer
var banner_title: Label
var banner_detail: Label



var campaign_encounters: Array[Node3D] = []
var campaign_triggers: Array[Area3D] = []
var next_encounter_index: int = 0


func _ready() -> void:
	if not is_editor_playtest and LEVELS.current_index >= 0:
		level_index = LEVELS.current_index
		map_path = LEVELS.level(level_index)["map"]

	var map_data := _load_map_data()
	if map_data.is_empty():
		return

	var map: Node3D = MAP_DOCUMENT.build(map_data["pieces"], false, false)

	add_child(map)
	_spawn_player(map)

	if get_node_or_null("CampaignPlayer") == null:
		push_error("Cannot start encounter without player")
		return

	add_child(PAUSE_MENU.instantiate())

	if enable_enemies:
		_create_campaign_encounters(map_data["pieces"])
		if not campaign_encounters.is_empty():
			ENEMY_BODY.warm_up()

	if level_index >= 0:
		_show_banner(LEVELS.display_name(level_index).to_upper(), LEVELS.level(level_index)["summary"], intro_seconds)

	print("Campaign level loaded successfully")





func _load_map_data() -> Dictionary:
	var data: Variant

	if is_editor_playtest:
		data = {
			"version": 1,
			"pieces": playtest_pieces.duplicate(true)
		}
	else:
		var file := FileAccess.open(
			map_path,
			FileAccess.READ
		)

		if file == null:
			push_error(
				"Campaign map could not be opened: " + map_path
			)
			return {}

		data = JSON.parse_string(file.get_as_text())
		file.close()

	if not data is Dictionary:
		push_error("Campaign map has invalid JSON")
		return {}

	if data.get("version") != 1:
		push_error("Unsupported campaign map version")
		return {}

	var pieces: Variant = data.get("pieces")

	if not pieces is Array:
		push_error("Campaign map is missing its pieces array")
		return {}

	if not MAP_DOCUMENT.valid(pieces):
		push_error("Campaign map contains invalid pieces")
		return {}

	var issues: PackedStringArray

	if _has_campaign_objects(pieces):
		issues = MAP_DOCUMENT.campaign_issues(pieces)
	else:
		issues = MAP_DOCUMENT.issues(pieces, false)

	if not issues.is_empty():
		push_error(
			"Campaign map: " + "; ".join(issues)
		)
		return {}

	return data





func _has_campaign_objects(pieces: Array) -> bool:
	for item in pieces:
		if item.type in MAP_DOCUMENT.CAMPAIGN_TYPES:
			return true

	return false



func _spawn_player(map: Node3D) -> void:
	var spawn := map.get_node_or_null("Spawns/Player1") as Marker3D

	if spawn == null:
		push_error("Campaign player spawn is missing")
		return

	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	if player == null:
		push_error("Could not instantiate campaign player")
		return

	player.name = "CampaignPlayer"
	player.set("automatic_respawn", false)
	player.global_transform = spawn.global_transform
	add_child(player)
	
	var death_state := player.get_node("PlayerDeathState")
	death_state.connect("duration_finished", Callable(self, "_on_campaign_death_finished"))

	print("Campaign player spawned")





func _create_campaign_encounters(pieces: Array) -> void:
	var groups := _get_authored_encounter_groups(pieces)

	if groups.is_empty():
		print("No campaign encounters configured.")
		return

	print("Using map-authored campaign encounters")

	for i in range(groups.size()):
		var group: Dictionary = groups[i]
		var encounter = ENCOUNTER_SCENE.instantiate()

		encounter.name = str(group["name"])
		encounter.auto_start = false
		encounter.spawn_marker_enemies = false

		encounter.set_meta(
			"encounter_id",
			group["id"]
		)

		var pursuers: Array[Vector3] = []
		var gunners: Array[Vector3] = []

		for position in group["pursuers"]:
			pursuers.append(position)

		for position in group["gunners"]:
			gunners.append(position)

		encounter.extra_pursuer_positions = pursuers
		encounter.extra_gunner_positions = gunners

		add_child(encounter)
		campaign_encounters.append(encounter)

		encounter.encounter_cleared.connect(
			_on_campaign_encounter_cleared.bind(i)
		)

		encounter.encounter_failed.connect(
			_on_campaign_encounter_failed.bind(i)
		)

		var trigger := _create_campaign_trigger(
			encounter,
			i,
			group["trigger_position"],
			group["trigger_size"],
			group["trigger_basis"]
		)

		trigger.set_meta(
			"encounter_id",
			group["id"]
		)

		campaign_triggers.append(trigger)

		print(
			"Encounter ",
			group["id"],
			" ready with ",
			pursuers.size() + gunners.size(),
			" enemies"
		)






func _create_campaign_trigger(
	encounter: Node3D,
	index: int,
	position: Vector3,
	size: Vector3,
	trigger_basis: Basis = Basis.IDENTITY
) -> Area3D:
	var trigger = ENCOUNTER_TRIGGER_SCENE.instantiate()

	trigger.name = encounter.name + "Trigger"
	trigger.set_encounter(encounter)

	trigger.is_armed = index == 0

	add_child(trigger)

	trigger.global_transform = Transform3D(
		trigger_basis,
		position
	)

	var collision := trigger.get_node(
		"CollisionShape3D"
	) as CollisionShape3D

	var shape := BoxShape3D.new()
	shape.size = size

	collision.shape = shape

	return trigger as Area3D





func _on_campaign_encounter_cleared(index: int) -> void:
	if index != next_encounter_index:
		return

	var encounter_id := int(
		campaign_encounters[index].get_meta(
			"encounter_id",
			index + 1
		)
	)

	print("Campaign encounter ", encounter_id, " cleared")

	next_encounter_index += 1

	if next_encounter_index < campaign_triggers.size():
		var next_trigger := campaign_triggers[
			next_encounter_index
		]

		var next_id := int(
			next_trigger.get_meta(
				"encounter_id",
				next_encounter_index + 1
			)
		)

		print("Campaign encounter ", next_id, " unlocked")

		next_trigger.call("arm")
	else:
		print("All campaign encounters cleared!")
		_complete_level()


## Clearing the last encounter finishes the level. In the campaign that saves
## progress and moves on; opened directly, it only announces the result.
func _complete_level() -> void:
	if level_complete:
		return
	level_complete = true
	level_completed.emit()
	if is_editor_playtest or level_index < 0:
		_show_banner("LEVEL COMPLETE", "Every encounter cleared.")
		return
	LEVELS.complete(level_index, progress_path)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_ui(&"level_complete")
	complete_remaining = complete_seconds
	_update_complete_banner()


func _update_complete_banner() -> void:
	var seconds := ceili(complete_remaining)
	if LEVELS.is_last(level_index):
		_show_banner("CAMPAIGN COMPLETE", "Every level cleared. Back to level select in %d" % seconds)
	else:
		_show_banner("%s COMPLETE" % str(LEVELS.level(level_index)["title"]).to_upper(), "Next: %s in %d" % [LEVELS.display_name(level_index + 1), seconds])


func _process(delta: float) -> void:
	if banner_remaining > 0.0:
		banner_remaining = maxf(banner_remaining - delta, 0.0)
		var fade := clampf(banner_remaining / 0.5, 0.0, 1.0)
		banner_title.modulate.a = fade
		banner_detail.modulate.a = fade
		if banner_remaining <= 0.0:
			banner.hide()
	if not level_complete or level_index < 0 or complete_remaining <= 0.0:
		return
	complete_remaining = maxf(complete_remaining - delta, 0.0)
	_update_complete_banner()
	if complete_remaining <= 0.0:
		if LEVELS.is_last(level_index):
			LEVELS.current_index = -1
			get_tree().change_scene_to_file(LEVELS.SELECT_SCENE)
		else:
			LEVELS.start(get_tree(), level_index + 1)


## Large centered message. `seconds` > 0 fades it out afterwards; 0 keeps it up.
func _show_banner(title: String, detail: String, seconds: float = 0.0) -> void:
	if not is_instance_valid(banner):
		banner = CanvasLayer.new()
		banner.name = "LevelBanner"
		banner.layer = 1550 # Above the HUD and death tint, below the pause menu.
		add_child(banner)
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		column.offset_left = -360
		column.offset_right = 360
		column.offset_top = 200
		column.add_theme_constant_override("separation", 8)
		banner.add_child(column)
		banner_title = _banner_label(column, 40, Color(0.4, 0.9, 0.95))
		banner_detail = _banner_label(column, 18, Color(0.86, 0.9, 0.95))
	banner_title.text = title
	banner_detail.text = detail
	banner_title.modulate.a = 1.0
	banner_detail.modulate.a = 1.0
	banner_remaining = seconds
	banner.show()


func _banner_label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label




func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_F9:
			var player := get_node_or_null("CampaignPlayer") as Node3D

			if player == null:
				return

			print("========== CAMPAIGN DEBUG ==========")
			print("Player position: ", player.global_position)
			print("Next encounter index: ", next_encounter_index)

			for i in range(campaign_triggers.size()):
				var trigger := campaign_triggers[i]

				print(
					trigger.name,
					" | Position: ", trigger.global_position,
					" | Armed: ", trigger.get("is_armed"),
					" | Triggered: ", trigger.get("has_triggered")
				)

			print("====================================")








func _on_campaign_death_finished() -> void:
	get_tree().paused = false

	if is_editor_playtest:
		playtest_restart_requested.emit()
		return

	get_tree().call_deferred("reload_current_scene")




func _get_authored_encounter_groups(pieces: Array) -> Array[Dictionary]:
	var groups_by_id: Dictionary = {}

	for item in pieces:
		if not item.type in MAP_DOCUMENT.CAMPAIGN_TYPES:
			continue

		var id := int(item.encounter_id)

		if not groups_by_id.has(id):
			groups_by_id[id] = {
				"id": id,
				"name": "Encounter%d" % id,
				"pursuers": [],
				"gunners": [],
				"trigger_position": Vector3.ZERO,
				"trigger_size": Vector3.ONE,
				"trigger_basis": Basis.IDENTITY
			}

		var group: Dictionary = groups_by_id[id]

		match item.type:
			"pursuer_spawn":
				group["pursuers"].append(MAP_DOCUMENT.vector(item.position))

			"gunner_spawn":
				group["gunners"].append(MAP_DOCUMENT.vector(item.position))

			"encounter_trigger":
				group["trigger_position"] = (MAP_DOCUMENT.vector(item.position))
				group["trigger_size"] = (MAP_DOCUMENT.vector(item.size))
				group["trigger_basis"] = (MAP_DOCUMENT.piece_basis(item))
	var ids: Array = groups_by_id.keys()
	ids.sort()

	var groups: Array[Dictionary] = []

	for id in ids:
		groups.append(groups_by_id[id])

	return groups


func _on_campaign_encounter_failed(
	reason: String,
	index: int
) -> void:
	var encounter_id := int(
		campaign_encounters[index].get_meta(
			"encounter_id",
			index + 1
		)
	)

	push_warning(
		"Campaign Encounter %d failed: %s" % [
			encounter_id,
			reason
		]
	)

func is_campaign_editor_playtest() -> bool:
	return is_editor_playtest


func request_editor_playtest_exit() -> void:
	if not is_editor_playtest:
		return

	playtest_exit_requested.emit()
