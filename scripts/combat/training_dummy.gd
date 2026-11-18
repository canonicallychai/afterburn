extends StaticBody3D

signal damaged(amount: float, remaining_health: float)
signal destroyed

@export var max_health: float = 150.0
@export var respawn_seconds: float = 2.0
@export var base_color: Color = Color(0.95, 0.45, 0.13, 1.0)
@export var enemy_title: String = "THE HUSK"
@export var enemy_role: String = "TRAINING SHELL"

@onready var body_mesh: MeshInstance3D = $Mesh
@onready var body_collision: CollisionShape3D = $Collision
const DAMAGE_FILL := preload("res://scripts/combat/damage_fill.gd")
var hit_feedback: Node3D

@onready var status_label: Label3D = $StatusLabel
@onready var role_label: Label3D = $RoleLabel
@onready var health_bar: Node3D = $HealthBar

var health: float = 150.0
var hit_count: int = 0
var flash_remaining: float = 0.0
var respawn_remaining: float = 0.0
var body_material: StandardMaterial3D


func _ready() -> void:
    add_to_group("aim_targets")
    var title_font := SystemFont.new()
    title_font.font_names = PackedStringArray(["Bahnschrift", "Arial"])
    title_font.font_weight = 700
    status_label.font = title_font
    role_label.font = title_font
    role_label.modulate = base_color.lightened(0.35)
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
    health_bar.set_health(health, max_health)
    hit_count += 1
    hit_feedback.set_health(health / maxf(max_health, 0.001))
    if health > 0.0:
        _show_hit_feedback()
    flash_remaining = 0.12
    damaged.emit(dealt, health)
    if health <= 0.0:
        body_mesh.hide()
        body_collision.set_deferred("disabled", true)
        respawn_remaining = respawn_seconds
        status_label.hide()
        role_label.hide()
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
    _show_hit_feedback(false)
    hit_feedback.set_health(health / maxf(max_health, 0.001))
    _update_display()


func _update_display() -> void:
    status_label.text = "‹  " + enemy_title.to_upper() + "  ›"
    role_label.text = "—  " + enemy_role.to_upper() + "  —"
    status_label.visible = health > 0.0
    role_label.visible = health > 0.0
    health_bar.set_health(health, max_health)


func _show_hit_feedback(flash: bool = true) -> void:
    if not is_instance_valid(hit_feedback) or hit_feedback.is_queued_for_deletion():
        hit_feedback = DAMAGE_FILL.new()
        hit_feedback.name = "DamageFill"
        add_child(hit_feedback)
        hit_feedback.setup(body_mesh)
    if flash:
        hit_feedback.flash()
    else:
        hit_feedback.clear()

func get_hit_feedback_meshes() -> Array[MeshInstance3D]:
    return hit_feedback.source_meshes
