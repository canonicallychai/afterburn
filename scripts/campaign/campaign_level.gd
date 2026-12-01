extends Node3D

const MAP_DOCUMENT = preload("res://scripts/maps/map_document.gd")
const PLAYER_SCENE = preload("res://scenes/player/first_person_player.tscn")
const PAUSE_MENU = preload("res://scenes/ui/training_navigation.tscn")
const CAMPAIGN_PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")
const MAP_PATH := "res://Afterburn Maps/s_lvlattempt2.json"
@export_group("Campaign Map")
@export_file("*.json") var map_path: String = MAP_PATH
@export_file("*.tscn") var next_level_scene: String = ""

const ENCOUNTER_SCENE = preload("res://scenes/campaign/encounter_manager.tscn")
const ENCOUNTER_TRIGGER_SCENE = preload("res://scenes/campaign/encounter_trigger.tscn")

@export_group("Music")
@export var music_track: AudioStream
var level_music: Node

@export var enable_enemies: bool = true
@export_group("Developer Testing")
@export var debug_one_hit_enemies: bool = false

signal playtest_restart_requested
signal playtest_exit_requested

const CHECKPOINT_META := &"campaign_area_checkpoint"
var respawn_checkpoint: Dictionary = {}
var last_grounded_transform := Transform3D.IDENTITY
var _map_signature := 0

var is_editor_playtest: bool = false
var playtest_pieces: Array = []



var campaign_encounters: Array[Node3D] = []
var campaign_triggers: Array[Area3D] = []
var next_encounter_index: int = 0
var is_advancing_to_next_level: bool = false

## Floating "NEXT FIGHT" marker over the next trigger the player has to reach.
var next_fight_marker: Label3D


func _ready() -> void:
	var map_data := _load_map_data()
	if map_data.is_empty():
		return

	_map_signature = hash(map_data["pieces"])
	respawn_checkpoint = _take_respawn_checkpoint()
	var map: Node3D = MAP_DOCUMENT.build(map_data["pieces"], false, false)

	add_child(map)
	_spawn_player(map)

	if get_node_or_null("CampaignPlayer") == null:
		push_error("Cannot start encounter without player")
		return

	add_child(PAUSE_MENU.instantiate())
	if music_track != null and not is_editor_playtest:
		level_music = preload("res://scripts/audio/crossfade_music.gd").new()
		level_music.name = "LevelMusic"
		level_music.stream = music_track
		level_music.volume_db = linear_to_db(0.1)
		add_child(level_music)
		level_music.start()

	if enable_enemies:
		_create_campaign_encounters(map_data["pieces"])
		_restore_checkpoint_progress()
		_create_next_fight_marker()

	print("Campaign level loaded successfully")


func _physics_process(_delta: float) -> void:
	var player := get_node_or_null("CampaignPlayer") as CharacterBody3D
	if player != null and _can_checkpoint_here(player):
		last_grounded_transform = player.global_transform


func _can_checkpoint_here(player: CharacterBody3D) -> bool:
	if not player.is_on_floor() or float(player.get_node("CombatReceiver").health) <= 0.0:
		return false
	# Floor flags can lag behind a teleport or a step off a ledge by one tick.
	var floor_query := PhysicsRayQueryParameters3D.create(
		player.global_position + Vector3.UP * 0.1,
		player.global_position - Vector3.UP * 0.3,
		player.collision_mask, [player.get_rid()]
	)
	var floor_hit := player.get_world_3d().direct_space_state.intersect_ray(floor_query)
	if floor_hit.is_empty() or (floor_hit.normal as Vector3).dot(Vector3.UP) < 0.7:
		return false
	# Respawn standing, even if the area was cleared while sliding under cover.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = player.get("standing_shape")
	query.transform = player.global_transform
	query.transform.origin += Vector3.UP * (float(player.get("standing_height")) * 0.5 + 0.04)
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _save_area_checkpoint() -> void:
	var player := get_node_or_null("CampaignPlayer") as CharacterBody3D
	if player == null:
		return
	var safe_transform := player.global_transform if _can_checkpoint_here(player) else last_grounded_transform
	respawn_checkpoint = {
		"scene": scene_file_path, "map": map_path, "signature": _map_signature,
		"editor": is_editor_playtest, "cleared": next_encounter_index,
		"transform": safe_transform,
	}


func _take_respawn_checkpoint() -> Dictionary:
	var tree := get_tree()
	if not tree.has_meta(CHECKPOINT_META):
		return {}
	var checkpoint: Variant = tree.get_meta(CHECKPOINT_META)
	tree.remove_meta(CHECKPOINT_META)
	if not checkpoint is Dictionary:
		return {}
	if checkpoint.get("scene") != scene_file_path or checkpoint.get("map") != map_path or checkpoint.get("signature") != _map_signature or checkpoint.get("editor") != is_editor_playtest:
		return {}
	if not checkpoint.get("transform") is Transform3D or not checkpoint.get("cleared") is int:
		return {}
	return checkpoint


func _restore_checkpoint_progress() -> void:
	if respawn_checkpoint.is_empty():
		return
	next_encounter_index = clampi(int(respawn_checkpoint.cleared), 0, campaign_encounters.size())
	for i in range(campaign_encounters.size()):
		var cleared := i < next_encounter_index
		campaign_encounters[i].has_started = cleared
		campaign_encounters[i].is_cleared = cleared
		campaign_triggers[i].has_triggered = cleared
		campaign_triggers[i].is_armed = i == next_encounter_index
	if next_encounter_index > 0 and next_encounter_index == campaign_encounters.size():
		_on_all_encounters_cleared.call_deferred()


func clear_respawn_checkpoint() -> void:
	respawn_checkpoint.clear()
	if get_tree().has_meta(CHECKPOINT_META):
		get_tree().remove_meta(CHECKPOINT_META)


func _create_next_fight_marker() -> void:
	next_fight_marker = Label3D.new()
	next_fight_marker.name = "NextFightMarker"
	next_fight_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	next_fight_marker.no_depth_test = true
	next_fight_marker.fixed_size = true
	next_fight_marker.pixel_size = 0.0012
	next_fight_marker.font_size = 40
	next_fight_marker.outline_size = 10
	next_fight_marker.modulate = Color(1.0, 0.82, 0.35)
	next_fight_marker.outline_modulate = Color(0.05, 0.05, 0.08)
	add_child(next_fight_marker)
	_update_next_fight_marker()


## Points at the next armed trigger, with its distance; hidden while a fight
## is on and once every fight is won.
func _update_next_fight_marker() -> void:
	if next_fight_marker == null:
		return

	var showing := next_encounter_index < campaign_triggers.size()
	if showing:
		var encounter := campaign_encounters[next_encounter_index]
		showing = not encounter.get("has_started")

	next_fight_marker.visible = showing
	if not showing:
		return

	var trigger := campaign_triggers[next_encounter_index]
	var shape := trigger.get_node("CollisionShape3D") as CollisionShape3D
	var top := (shape.shape as BoxShape3D).size.y * 0.5 if shape.shape is BoxShape3D else 1.0
	next_fight_marker.global_position = trigger.global_position + Vector3.UP * (top + 0.6)

	var player := get_node_or_null("CampaignPlayer") as Node3D
	if player != null:
		next_fight_marker.text = "NEXT FIGHT\n%d m" % roundi(player.global_position.distance_to(trigger.global_position))
	else:
		next_fight_marker.text = "NEXT FIGHT"


func _process(_delta: float) -> void:
	_update_next_fight_marker()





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
	var spawn_transform: Transform3D = respawn_checkpoint.get("transform", spawn.global_transform)
	player.transform = global_transform.affine_inverse() * spawn_transform
	last_grounded_transform = spawn_transform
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
		encounter.debug_one_hit_enemies = debug_one_hit_enemies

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
	if index + 1 < campaign_triggers.size() or is_editor_playtest or next_level_scene.is_empty():
		get_node("/root/Popups").notify("AREA CLEARED")

	next_encounter_index += 1
	_save_area_checkpoint()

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
		_update_next_fight_marker()
	else:
		_on_all_encounters_cleared()


func _on_all_encounters_cleared() -> void:
	if not is_editor_playtest:
		CAMPAIGN_PROGRESS.record_cleared(scene_file_path)

	if is_editor_playtest or next_level_scene.is_empty():
		print("All campaign encounters cleared!")
		if not is_editor_playtest:
			_show_campaign_complete.call_deferred()
		return

	print("Campaign level cleared. Loading next level.")
	if is_advancing_to_next_level:
		return
	is_advancing_to_next_level = true
	_show_next_level_countdown.call_deferred()

func _show_next_level_countdown() -> void:
	var popups := get_node("/root/Popups")
	popups.notify("LEVEL CLEARED")
	popups.notify("MOVING TO NEXT LEVEL...")
	while true:
		var message: String = await popups.popup_finished
		if message == "MOVING TO NEXT LEVEL...":
			break

	if not is_inside_tree():
		return
	_load_next_campaign_level()


func _load_next_campaign_level() -> void:
	if next_level_scene.is_empty():
		return

	get_node("/root/LevelTransition").change_level(next_level_scene)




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
	get_node("/root/Popups").clear()
	if not respawn_checkpoint.is_empty():
		get_tree().set_meta(CHECKPOINT_META, respawn_checkpoint.duplicate(true))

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


## Pause menu "Restart level": start this level over from its beginning.
func restart_from_beginning() -> void:
	clear_respawn_checkpoint()
	get_tree().paused = false

	if is_editor_playtest:
		playtest_restart_requested.emit()
		return

	get_tree().call_deferred("reload_current_scene")


## Shown after the final level: a clear ending with routes onward, instead of
## leaving the player standing in an empty map.
func _show_campaign_complete() -> void:
	if get_node_or_null("CampaignComplete") != null:
		return
	if next_fight_marker != null:
		next_fight_marker.hide()
	var navigation := get_node_or_null("TrainingNavigation")
	if navigation != null:
		navigation.process_mode = Node.PROCESS_MODE_DISABLED
	var layer := CanvasLayer.new()
	layer.set_script(preload("res://scripts/ui/campaign_cleared.gd"))
	layer.name = "CampaignComplete"
	add_child(layer)
