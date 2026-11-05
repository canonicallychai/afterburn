extends StaticBody3D

signal damaged(amount: float, remaining_health: float)
signal destroyed

@export var max_health: float = 150.0
@export var respawn_seconds: float = 2.0
@export var base_color: Color = Color(0.95, 0.45, 0.13, 1.0)

@onready var body_mesh: MeshInstance3D = $Mesh
@onready var body_collision: CollisionShape3D = $Collision
const DAMAGE_NUMBER := preload("res://scripts/combat/damage_number.gd")

@onready var status_label: Label3D = $StatusLabel
@onready var health_bar: Node3D = $HealthBar

var health: float = 150.0
var hit_count: int = 0
var flash_remaining: float = 0.0
var respawn_remaining: float = 0.0
var body_material: StandardMaterial3D


func _ready() -> void:
    add_to_group("aim_targets")
    body_material = StandardMaterial3D.new()
    body_material.albedo_color = base_color
    body_material.roughness = 0.8
    body_mesh.material_override = body_material
    _reset_dummy()

func get_aim_point() -> Vector3:
    return body_collision.global_position

func get_aim_visual_radius() -> float:
    return 1.25

func is_aim_target_active() -> bool:
    return health > 0.0


func apply_damage(amount: float, hit_position: Vector3, hit_normal: Vector3) -> void:
    if health <= 0.0 or amount <= 0.0:
        return
    var dealt := minf(amount, health)
    health = maxf(health - dealt, 0.0)
    _spawn_damage_number(dealt, hit_position + hit_normal * 0.08 + Vector3.UP * 0.15)
    health_bar.set_health(health, max_health)
    hit_count += 1
    flash_remaining = 0.12
    body_material.albedo_color = Color(1.0, 0.93, 0.8, 1.0)
    damaged.emit(dealt, health)
    if health <= 0.0:
        body_mesh.hide()
        body_collision.set_deferred("disabled", true)
        respawn_remaining = respawn_seconds
        status_label.text = "DESTROYED\nRespawning..."
        destroyed.emit()
    else:
        _update_display()


func _process(delta: float) -> void:
    if flash_remaining > 0.0:
        flash_remaining = maxf(flash_remaining - delta, 0.0)
        if flash_remaining <= 0.0:
            body_material.albedo_color = base_color
    if health <= 0.0:
        respawn_remaining = maxf(respawn_remaining - delta, 0.0)
        if respawn_remaining <= 0.0:
            _reset_dummy()


func _reset_dummy() -> void:
    health = max_health
    hit_count = 0
    flash_remaining = 0.0
    respawn_remaining = 0.0
    body_mesh.show()
    body_collision.set_deferred("disabled", false)
    body_material.albedo_color = base_color
    _update_display()


func _update_display() -> void:
    status_label.text = "BOX DUMMY"
    health_bar.set_health(health, max_health)


func _spawn_damage_number(amount: float, at: Vector3) -> void:
    var number := DAMAGE_NUMBER.new()
    number.name = "DamageNumber"
    var scene: Node = get_tree().current_scene
    if scene == null:
        scene = get_tree().root
    scene.add_child(number)
    number.setup(amount, at)
