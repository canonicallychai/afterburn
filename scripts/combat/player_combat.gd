extends Node

signal shot_blocked
signal damaged(amount: float)

var health: float = 150.0
var blocked_shots: int = 0
var impact: ColorRect
const IMPACT_SECONDS: float = 0.15
const PARRY_SPARKS := preload("res://scripts/combat/parry_sparks.gd")
var impact_remaining: float = 0.0
var last_parry_point: Vector3
var health_label: Label
var health_bar: Control
var death_screen: Control
var is_dead: bool = false
var hit_tint: ColorRect
var hit_remaining: float = 0.0

func _ready() -> void:
    get_parent().add_to_group("combat_player")
    health_bar = get_parent().get_node_or_null("HUD/HealthBar") as Control
    death_screen = get_parent().get_node_or_null("HUD/DeathScreen") as Control
    var layer := CanvasLayer.new()
    layer.layer = 50
    add_child(layer)
    impact = ColorRect.new()
    impact.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    impact.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var shader := Shader.new()
    shader.code = "shader_type canvas_item; uniform sampler2D screen_texture : hint_screen_texture, filter_nearest; void fragment() { vec3 c = texture(screen_texture, SCREEN_UV).rgb; float l = dot(c, vec3(0.299, 0.587, 0.114)); float v = step(0.45, l); COLOR = vec4(vec3(v), 1.0); }"
    var material := ShaderMaterial.new()
    material.shader = shader
    impact.material = material
    layer.add_child(impact)
    impact.hide()
    hit_tint = ColorRect.new()
    hit_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hit_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hit_tint.color = Color(1, 0.05, 0.05, 0)
    layer.add_child(hit_tint)
    health_label = Label.new()
    health_label.position = Vector2(24, 110)
    layer.add_child(health_label)
    layer.move_child(impact, -1)
    _update_label()
    _update_health_display()

func receive_shot(source: Vector3, amount: float) -> bool:
    var blade = get_parent().get_node("Camera3D/BladeHolder")
    if blade.can_parry(source):
        blocked_shots += 1
        impact.show()
        impact_remaining = IMPACT_SECONDS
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
    take_damage(amount)
    return false

func take_damage(amount: float) -> void:
    if amount <= 0.0 or is_dead:
        return
    health = maxf(0.0, health - amount)
    hit_remaining = 0.15
    damaged.emit(amount)
    if health <= 0.0:
        is_dead = true
        var player := get_parent() as CharacterBody3D
        if player != null:
            player.velocity = Vector3.ZERO
        if is_instance_valid(death_screen):
            death_screen.show()
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _update_label()
    _update_health_display()

func respawn() -> void:
    if not is_dead:
        return
    health = 150.0
    is_dead = false
    if is_instance_valid(death_screen):
        death_screen.hide()
    _update_label()
    _update_health_display()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _update_health_display() -> void:
    if is_instance_valid(health_bar) and health_bar.has_method("set_health"):
        health_bar.set_health(health, 150.0)

func _update_label() -> void:
    health_label.text = "HP %d / 150   |   PARRIES %d" % [health, blocked_shots]

func _process(delta: float) -> void:
    impact_remaining = maxf(impact_remaining - delta, 0.0)
    if impact_remaining <= 0.0:
        impact.hide()
    hit_remaining = maxf(hit_remaining - delta, 0.0)
    hit_tint.color.a = 0.22 * hit_remaining / 0.15
    _update_label()
