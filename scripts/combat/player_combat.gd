extends Node

signal shot_blocked
signal damaged(amount: float)

var health: float = 150.0
var blocked_shots: int = 0
const PARRY_SPARKS := preload("res://scripts/combat/parry_sparks.gd")
var last_parry_point: Vector3
var health_label: Label
var hit_tint: ColorRect
var hit_remaining: float = 0.0

func _ready() -> void:
    get_parent().add_to_group("combat_player")
    var layer := CanvasLayer.new()
    layer.layer = 50
    add_child(layer)
    hit_tint = ColorRect.new()
    hit_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hit_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hit_tint.color = Color(1, 0.05, 0.05, 0)
    layer.add_child(hit_tint)
    health_label = Label.new()
    health_label.position = Vector2(24, 110)
    layer.add_child(health_label)
    _update_label()

func receive_shot(source: Vector3, amount: float) -> bool:
    var blade = get_parent().get_node("Camera3D/BladeHolder")
    if blade.can_parry(source):
        blocked_shots += 1
        last_parry_point = blade.get_parry_impact_point(source)
        var sparks := PARRY_SPARKS.new()
        var scene: Node = get_tree().current_scene
        if scene == null:
            scene = get_tree().root
        scene.add_child(sparks)
        sparks.setup(last_parry_point, (source - last_parry_point).normalized(), get_parent())
        blade.successful_parry()
        shot_blocked.emit()
        return true
    health = maxf(0.0, health - amount)
    hit_remaining = 0.15
    damaged.emit(amount)
    if health <= 0.0:
        health = 150.0 # Freeplay practice resets health immediately.
    _update_label()
    return false

func _update_label() -> void:
    health_label.text = "HP %d / 150   |   PARRIES %d" % [health, blocked_shots]

func _process(delta: float) -> void:
    hit_remaining = maxf(hit_remaining - delta, 0.0)
    hit_tint.color.a = 0.22 * hit_remaining / 0.15
    _update_label()
