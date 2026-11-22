extends CharacterBody3D

signal damaged(amount: float, remaining_health: float)
signal defeated(enemy: Node3D)

@export var max_health: float = 100.0

@onready var collision: CollisionShape3D = $Collision
@onready var visual: MeshInstance3D = $Visual
@onready var health_bar: Node3D = $HealthBar

var health: float = 0.0
var is_dead: bool = false

func _ready() -> void:
	health = maxf(max_health, 1.0)
	health_bar.set_health(health, health)
	add_to_group("aim_targets")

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
	remove_from_group("aim_targets")
	visual.hide()
	health_bar.hide()
	collision.set_deferred("disabled", true)
	defeated.emit(self)
