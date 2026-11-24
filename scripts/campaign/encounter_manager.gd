
extends Node3D

signal encounter_started(enemy_count: int)
signal enemy_defeated(enemy: Node3D, remaining: int)
signal encounter_cleared

@export var auto_start: bool = true
@export var spawn_marker_enemies: bool = true

@export_group("Enemy Types")
@export var pursuer_scene: PackedScene = preload("res://scenes/enemies/campaign_melee_enemy.tscn")
@export var gunner_scene: PackedScene = preload("res://scenes/enemies/campaign_gunner.tscn")

@export_group("Additional Enemy Spawns")
@export var extra_pursuer_positions: Array[Vector3] = []
@export var extra_gunner_positions: Array[Vector3] = []

@onready var pursuer_spawn: Marker3D = $PursuerSpawn
@onready var gunner_spawn: Marker3D = $GunnerSpawn


var active_enemies: Array[Node3D] = []
var has_started: bool = false
var is_cleared: bool = false


func _ready() -> void:
	if auto_start:
		start_encounter()



func start_encounter() -> void:
	if has_started:
		return

	has_started = true
	
	if spawn_marker_enemies:
		_spawn_enemy(pursuer_scene, pursuer_spawn.global_position)
		_spawn_enemy(gunner_scene, gunner_spawn.global_position)

	for spawn_position in extra_pursuer_positions:
		_spawn_enemy(pursuer_scene, spawn_position)

	for spawn_position in extra_gunner_positions:
		_spawn_enemy(gunner_scene, spawn_position)

	encounter_started.emit(active_enemies.size())

	print("Encounter started: ", active_enemies.size(), " enemies")

	if active_enemies.is_empty():
		_clear_encounter()




func _spawn_enemy(scene: PackedScene, spawn_position: Vector3) -> void:
	if scene == null:
		push_error("Encounter enemy scene is missing")
		return

	var enemy := scene.instantiate() as Node3D

	if enemy == null:
		push_error("Enemy scene must have a Node3D root")
		return

	add_child(enemy)
	enemy.global_position = spawn_position

	if not enemy.has_signal("defeated"):
		push_error("Encounter enemy is missing defeated signal")
		enemy.queue_free()
		return

	enemy.connect("defeated", Callable(self, "_on_enemy_defeated"))

	active_enemies.append(enemy)

func _on_enemy_defeated(enemy: Node3D) -> void:
	if not active_enemies.has(enemy):
		return
	active_enemies.erase(enemy)
	enemy_defeated.emit(enemy, active_enemies.size())
	print("Enemy defeated. Remaining: ", active_enemies.size())

	if active_enemies.is_empty():
		_clear_encounter()

func _clear_encounter() -> void:
	if is_cleared:
		return
	is_cleared = true
	encounter_cleared.emit()
	print("ENCOUNTER CLEARED!")

func get_remaining_enemy_count() -> int:
	return active_enemies.size()
