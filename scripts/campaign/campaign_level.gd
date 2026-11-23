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
		_start_opening_encounter()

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
	player.global_transform = spawn.global_transform
	add_child(player)

	print("Campaign player spawned")



func _start_opening_encounter() -> void:
	var encounter = ENCOUNTER_SCENE.instantiate()

	encounter.auto_start = false
	encounter.name = "OpeningEncounter"

	add_child(encounter)

	var pursuer_spawn: Marker3D = encounter.get_node("PursuerSpawn") as Marker3D

	var gunner_spawn: Marker3D = encounter.get_node("GunnerSpawn") as Marker3D

	pursuer_spawn.global_position = pursuer_spawn_position
	gunner_spawn.global_position = gunner_spawn_position

	encounter.extra_pursuer_positions = extra_pursuer_spawns
	encounter.extra_gunner_positions = extra_gunner_spawns

	encounter.encounter_cleared.connect(_on_opening_encounter_cleared)

	_create_encounter_trigger(encounter)

	print("Opening campaign encounter ready")


func _create_encounter_trigger(encounter: Node3D) -> void:
	var trigger = ENCOUNTER_TRIGGER_SCENE.instantiate()

	trigger.name = "OpeningEncounterTrigger"

	trigger.set_encounter(encounter)

	add_child(trigger)
	trigger.global_position = trigger_position

	var collision := trigger.get_node("CollisionShape3D") as CollisionShape3D

	var shape := BoxShape3D.new()
	shape.size = trigger_size

	collision.shape = shape

	print("Encounter trigger positioned at: ", trigger_position)


func _on_opening_encounter_cleared() -> void:
	print("Opening campaign encounter cleared!")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_F9:
			var player := get_node_or_null("CampaignPlayer") as Node3D

			if player != null:
				print("Player position: ", player.global_position)
