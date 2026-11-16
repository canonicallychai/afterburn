extends Node

signal shot_blocked
signal damaged(amount: float)

var health: float = 150.0
var blocked_shots: int = 0
const PARRY_SPARKS := preload("res://scripts/combat/parry_sparks.gd")
var last_parry_point: Vector3
const MAX_HEALTH: float = 150.0
const KILL_HEAL: float = 75.0
const HEALTH_METER := preload("res://scripts/ui/player_health_meter.gd")
const DAMAGE_INDICATOR := preload("res://scripts/ui/damage_direction_indicator.gd")
var damage_indicator: Control
var gun_sequence_indicator: Control
var health_meter: Control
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
    hit_tint.color = Color("c42b4700")
    layer.add_child(hit_tint)
    damage_indicator = Control.new()
    damage_indicator.name = "DamageDirectionIndicator"
    damage_indicator.set_script(DAMAGE_INDICATOR)
    damage_indicator.camera = get_parent().get_node("Camera3D")
    damage_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(damage_indicator)
    damage_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    gun_sequence_indicator = preload("res://scripts/ui/gun_sequence_indicator.gd").new()
    gun_sequence_indicator.name = "GunSequenceIndicator"
    gun_sequence_indicator.camera = damage_indicator.camera
    gun_sequence_indicator.observer = get_parent()
    gun_sequence_indicator.damage_indicator = damage_indicator
    gun_sequence_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(gun_sequence_indicator)
    gun_sequence_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    health_meter = Control.new()
    health_meter.name = "HealthMeter"
    health_meter.set_script(HEALTH_METER)
    get_parent().get_node("HUD").add_child(health_meter)
    health_meter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    health_meter.offset_left = 24.0
    health_meter.offset_right = 224.0
    health_meter.offset_top = -224.0
    health_meter.offset_bottom = -24.0
    health_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    get_parent().get_node("Camera3D/WeaponHolder").enemy_killed.connect(_on_enemy_killed)

func receive_shot(source: Vector3, amount: float, attacker: Node3D = null) -> bool:
    if health <= 0.0: return false
    var blade = get_parent().get_node("Camera3D/BladeHolder")
    if blade.can_parry(source):
        blocked_shots += 1
        blade.successful_parry()
        last_parry_point = blade.get_parry_impact_point(source)
        var sparks := PARRY_SPARKS.new()
        var scene: Node = get_tree().current_scene
        if scene == null:
            scene = get_tree().root
        scene.add_child(sparks)
        sparks.setup(last_parry_point, (source - last_parry_point).normalized(), get_parent())
        get_parent().get_node("Camera3D/WeaponHolder").add_ammo_charge(50.0)
        shot_blocked.emit()
        return true
    if amount > 0.0:
        damage_indicator.add_hit(source, attacker)
    health = maxf(0.0, health - maxf(amount, 0.0))
    health_meter.set_health(health)
    hit_remaining = 0.15
    damaged.emit(amount)
    return false

func heal(amount: float) -> void:
    if health <= 0.0:
        return
    health = minf(MAX_HEALTH, health + maxf(amount, 0.0))
    health_meter.set_health(health)

func _on_enemy_killed() -> void:
    heal(KILL_HEAL)

func _process(delta: float) -> void:
    hit_remaining = maxf(hit_remaining - delta, 0.0)
    hit_tint.color.a = 0.22 * hit_remaining / 0.15

