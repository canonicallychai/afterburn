extends CharacterBody3D

signal damaged(amount: float, remaining_health: float)
signal defeated(enemy: Node3D)
signal target_acquired(player: Node3D)
signal target_lost(player: Node3D)

@export var max_health: float = 100.0
@export var detection_range: float = 18.0
@export var disengage_range: float = 25.0
@export var line_of_sight_timeout: float = 1.5

@onready var collision: CollisionShape3D = $Collision
@onready var visual: MeshInstance3D = $Visual
@onready var health_bar: Node3D = $HealthBar

var health: float = 0.0
var is_dead: bool = false
var current_target: Node3D = null
var time_without_sight: float = 0.0

func _ready() -> void:
	health = maxf(max_health, 1.0)
	health_bar.set_health(health, health)
	add_to_group("aim_targets")

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if is_instance_valid(current_target):
		var distance := global_position.distance_to(current_target.global_position)
		if distance > maxf(disengage_range, detection_range):
			_lose_target()
			return
		if _has_line_of_sight(current_target):
			time_without_sight = 0.0
		else:
			time_without_sight += delta
			if time_without_sight >= line_of_sight_timeout:
				_lose_target()
		return
	
	current_target =  null
	var player := get_tree().get_first_node_in_group("combat_player") as Node3D
	if player == null:
		return
	
	var distance := global_position.distance_to(player.global_position)
	if distance <= detection_range and _has_line_of_sight(player):
		current_target = player
		time_without_sight = 0.0
		target_acquired.emit(player)
		print("Campaign enemy acquired player")

func _lose_target() -> void:
	var previous_target := current_target
	current_target = null
	
	if is_instance_valid(previous_target):
		target_lost.emit(previous_target)
		print("Campaign enemy lost player")

func _has_line_of_sight(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	
	var origin: Vector3 = collision.global_position
	var destination: Vector3 = player.global_position + Vector3.UP
	
	var ray := PhysicsRayQueryParameters3D.create(origin, destination, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	
	return not hit.is_empty() and hit["collider"] == player

func get_aim_point() -> Vector3:
	return collision.global_position

func get_aim_visual_radius() -> float:
	return 0.9

func is_aim_target_active() -> bool:
	return not is_dead

func get_hit_feedback_meshes() -> Array[MeshInstance3D]:
	return [visual]

func apply_damage(amount: float, _hit_position: Vector3, _hit_normal: Vector3) -> void:
	if is_dead or amount <= 0.0:
		return
	var dealt: float = minf(amount, health)
	health = maxf(health - dealt, 0.0)
	health_bar.set_health(health, maxf(max_health, 1.0))
	damaged.emit(dealt, health)
	
	if health <= 0.0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	_lose_target()
	remove_from_group("aim_targets")
	visual.hide()
	health_bar.hide()
	collision.set_deferred("disabled", true)
	defeated.emit(self)
