extends Node3D

const MAP_DOCUMENT = preload("res://scripts/maps/map_document.gd")
const PLAYER_SCENE = preload("res://scenes/player/first_person_player.tscn")
const PAUSE_MENU = preload("res://scenes/ui/training_navigation.tscn")
const MAP_PATH := "res://Afterburn Maps/s_lvlattempt2.json"
const ENCOUNTER_SCENE = preload("res://scenes/campaign/encounter_manager.tscn")
const ENCOUNTER_TRIGGER_SCENE = preload("res://scenes/campaign/encounter_trigger.tscn")

@export_group("Opening Encounter")
@export var pursuer_spawn_position := Vector3(16.0, 0.0, -2.0)
@export var gunner_spawn_position := Vector3(28.0, 0.0, 2.0)

@export var extra_pursuer_spawns: Array[Vector3] = []
@export var extra_gunner_spawns: Array[Vector3] = []

@export var enable_enemies: bool = true

@export_group("Encounter Trigger")
@export var trigger_position := Vector3(20.0, 1.5, 0.0)
@export var trigger_size := Vector3(6.0, 3.0, 9.0)
@export var middle_trigger_position := Vector3(115.0, 1.5, -20.0)
@export var middle_trigger_size := Vector3(8.0, 4.0, 14.0)
@export var final_trigger_position := Vector3(220.0, 1.5, -30.0)
@export var final_trigger_size := Vector3(8.0, 4.0, 14.0)

var campaign_encounters: Array[Node3D] = []
var campaign_triggers: Array[Area3D] = []
var next_encounter_index: int = 0

@export_group("Encounter Boundaries")
@export var middle_encounter_start_x: float = 110.0
@export var final_encounter_start_x: float = 185.0


func _ready() -> void:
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
		_create_campaign_encounters()

	print("Campaign level loaded successfully")

func _load_map_data() -> Dictionary:
	var file := FileAccess.open(MAP_PATH, FileAccess.READ)

	if file == null:
		push_error("Campaign map could not be opened")
		return {}

	var data: Variant = JSON.parse_string(file.get_as_text())

	if not data is Dictionary:
		push_error("Campaign map has invalid JSON")
		return {}

	if data.get("version") != 1:
		push_error("Unsupported campaign map version")
		return {}

	var pieces: Variant = data.get("pieces")

	if not MAP_DOCUMENT.valid(pieces):
		push_error("Campaign map contains invalid pieces")
		return {}

	var issues: PackedStringArray = MAP_DOCUMENT.issues(pieces)

	if not issues.is_empty():
		push_error("Campaign map: " + "; ".join(issues))
		return {}

	return data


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



func _create_campaign_encounters() -> void:
	var groups: Array[Dictionary] = _get_encounter_groups()
	var positions: Array[Vector3] = [trigger_position, middle_trigger_position, final_trigger_position]
	var sizes: Array[Vector3] = [trigger_size, middle_trigger_size, final_trigger_size]
	
	for i in range(groups.size()):
		var group: Dictionary = groups[i]
		var encounter = ENCOUNTER_SCENE.instantiate()
		encounter.name = str(group["name"])
		encounter.auto_start = false
		encounter.spawn_marker_enemies = false
		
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
		encounter.encounter_cleared.connect(_on_campaign_encounter_cleared.bind(i))
		
		var trigger := _create_campaign_trigger(encounter, i, positions[i], sizes[i])
		campaign_triggers.append(trigger)
		print(encounter.name, " ready with ", pursuers.size() + gunners.size(), " enemies")
	
func _create_campaign_trigger(encounter: Node3D, index: int, position: Vector3, size: Vector3) -> Area3D:
	var trigger = ENCOUNTER_TRIGGER_SCENE.instantiate()
	trigger.name = encounter.name + "Trigger"
	trigger.set_encounter(encounter)
	trigger.is_armed = index == 0
	add_child(trigger)
	trigger.global_position = position
	
	var collision := trigger.get_node("CollisionShape3D") as CollisionShape3D
	var shape:= BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	
	return trigger as Area3D

func _on_campaign_encounter_cleared(index: int) -> void:
	if index != next_encounter_index:
		return
	print("Campaign encounter ", index + 1, " cleared")
	
	next_encounter_index += 1
	if next_encounter_index < campaign_triggers.size():
		var next_trigger := campaign_triggers[next_encounter_index]
		next_trigger.call("arm")
		print("Campaign encounter ", next_encounter_index + 1, " unlocked")
	else:
		print("All campaign encounters cleared!")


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


func _get_encounter_groups() -> Array[Dictionary]:
	var groups: Array[Dictionary] = [
		{
			"name": "OpeningEncounter",
			"pursuers": [],
			"gunners": []
		},
		{
			"name": "MiddleEncounter",
			"pursuers": [],
			"gunners": []
		},
		{
			"name": "FinalEncounter",
			"pursuers": [],
			"gunners": []
		}
	]
	
	var all_pursuers: Array[Vector3] = [pursuer_spawn_position]
	all_pursuers.append_array(extra_pursuer_spawns)
	var all_gunners: Array[Vector3] = [gunner_spawn_position]
	all_gunners.append_array(extra_gunner_spawns)
	
	for position in all_pursuers:
		var index: int = _encounter_index_for_x(position.x)
		var spawns: Array = groups[index]["pursuers"]
		spawns.append(position)
	for position in all_gunners:
		var index: int = _encounter_index_for_x(position.x)
		var spawns: Array = groups[index]["gunners"]
		spawns.append(position)
	
	return groups

func _encounter_index_for_x(x: float) -> int:
	if x < middle_encounter_start_x:
		return 0
	if x < final_encounter_start_x:
		return 1
	return 2

func _on_campaign_death_finished() -> void:
	print("Player defeated. Restarting campaign.")
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")
