extends Node3D

const MAP_DOCUMENT = preload("res://scripts/maps/map_document.gd")
const PLAYER_SCENE = preload("res://scenes/player/first_person_player.tscn")
const PAUSE_MENU = preload("res://scenes/ui/training_navigation.tscn")
const MAP_PATH := "res://Afterburn Maps/s_lvlattempt2.json"

func _ready() -> void:
	var map_data := _load_map_data()
	if map_data.is_empty():
		return

	var map: Node3D = MAP_DOCUMENT.build(map_data["pieces"], false, false)

	add_child(map)
	_spawn_player(map)
	add_child(PAUSE_MENU.instantiate())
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
