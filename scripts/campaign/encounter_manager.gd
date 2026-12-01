
extends Node3D

signal encounter_started(enemy_count: int)
signal enemy_defeated(enemy: Node3D, remaining: int)
signal encounter_cleared
signal encounter_failed(reason: String)

@export var auto_start: bool = true
@export var spawn_marker_enemies: bool = true
@export var debug_one_hit_enemies: bool = false

@export_group("Enemy Types")
@export var pursuer_scene: PackedScene = preload("res://scenes/enemies/campaign_melee_enemy.tscn")
@export var gunner_scene: PackedScene = preload("res://scenes/enemies/campaign_orb_enemy.tscn")

@export_group("Additional Enemy Spawns")
@export var extra_pursuer_positions: Array[Vector3] = []
@export var extra_gunner_positions: Array[Vector3] = []

@onready var pursuer_spawn: Marker3D = $PursuerSpawn
@onready var gunner_spawn: Marker3D = $GunnerSpawn


var active_enemies: Array[Node3D] = []
var has_started: bool = false
var is_cleared: bool = false
var has_failed: bool = false
var failure_reason: String = ""


func _ready() -> void:
	if auto_start:
		start_encounter()




func start_encounter() -> void:
	if has_started:
		return

	has_started = true

	var expected_count: int = (
		extra_pursuer_positions.size()
		+ extra_gunner_positions.size()
	)

	if spawn_marker_enemies:
		expected_count += 2

	if expected_count == 0:
		_fail_encounter("No enemies configured.")
		return

	if spawn_marker_enemies:
		_spawn_enemy(
			pursuer_scene,
			pursuer_spawn.global_position
		)
		_spawn_enemy(
			gunner_scene,
			gunner_spawn.global_position
		)

	for spawn_position in extra_pursuer_positions:
		_spawn_enemy(pursuer_scene, spawn_position)

	for spawn_position in extra_gunner_positions:
		_spawn_enemy(gunner_scene, spawn_position)

	var actual_count: int = active_enemies.size()

	if actual_count != expected_count:
		_fail_encounter(
			"Expected %d enemies but spawned %d." % [
				expected_count,
				actual_count
			]
		)
		return

	encounter_started.emit(actual_count)

	print("Encounter started: ", actual_count, " enemies")






func _spawn_enemy(
	scene: PackedScene,
	spawn_position: Vector3
) -> void:
	if scene == null:
		push_warning("Encounter enemy scene is missing")
		return

	if not scene.can_instantiate():
		push_warning("Encounter enemy scene cannot instantiate")
		return

	var instance := scene.instantiate()

	if instance == null:
		push_warning("Could not instantiate encounter enemy")
		return

	var enemy := instance as Node3D

	if enemy == null:
		instance.free()
		push_warning("Enemy scene must have a Node3D root")
		return

	if not enemy.has_signal("defeated"):
		enemy.free()
		push_warning("Encounter enemy is missing defeated signal")
		return

	enemy.set("debug_one_hit", debug_one_hit_enemies)

	add_child(enemy)
	enemy.global_position = spawn_position

	enemy.connect(
		"defeated",
		Callable(self, "_on_enemy_defeated")
	)

	active_enemies.append(enemy)


func _on_enemy_defeated(enemy: Node3D) -> void:
	if has_failed:
		return
	if not active_enemies.has(enemy):
		return
	active_enemies.erase(enemy)
	enemy_defeated.emit(enemy, active_enemies.size())
	print("Enemy defeated. Remaining: ", active_enemies.size())

	if active_enemies.is_empty():
		_clear_encounter()

func _clear_encounter() -> void:
	if has_failed:
		return
	if is_cleared:
		return
	is_cleared = true
	encounter_cleared.emit()
	print("ENCOUNTER CLEARED!")

func get_remaining_enemy_count() -> int:
	return active_enemies.size()


func _fail_encounter(reason: String) -> void:
	if has_failed:
		return

	has_failed = true
	failure_reason = reason

	for enemy in active_enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()

	active_enemies.clear()

	push_warning(
		"Encounter %s failed: %s" % [name, reason]
	)

	encounter_failed.emit(reason)
