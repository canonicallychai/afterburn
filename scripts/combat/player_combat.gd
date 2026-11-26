extends Node

signal shot_blocked
signal damaged(amount: float)

var health: float = 150.0
var blocked_shots: int = 0
const PARRY_SPARKS := preload("res://scripts/combat/parry_sparks.gd")
var last_parry_point: Vector3
const MAX_HEALTH: float = 150.0
const KILL_HEAL: float = 75.0
const HUD_SCALE: float = 0.85
const HUD_PADDING: float = 24.0
const HUD_RENDER_SCALE: float = 4.0
const HUD_CLUSTER_ZOOM: float = 1.54
const HEALTH_METER := preload("res://scripts/ui/player_health_meter.gd")
const DAMAGE_INDICATOR := preload("res://scripts/ui/damage_direction_indicator.gd")
const HIT_EDGE_FLASH := preload("res://scripts/combat/hit_edge_flash.gdshader")
const HIT_FLASH_SECONDS: float = 0.22
## Damage that gives the strongest edge flash; smaller hits scale down to 35%.
const HIT_FLASH_FULL_DAMAGE: float = 50.0
const HIT_FLASH_PEAK_ALPHA: float = 0.75
var damage_indicator: Control
var gun_sequence_indicator: Control
var health_meter: Control
var hud_motion: Node
var hit_tint: ColorRect
var hit_remaining: float = 0.0
var hit_strength: float = 0.0

func _ready() -> void:
    get_parent().add_to_group("combat_player")
    var layer := CanvasLayer.new()
    layer.layer = 50
    add_child(layer)
    hit_tint = ColorRect.new()
    hit_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hit_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hit_tint.color = Color("c42b4700")
    var edge_flash := ShaderMaterial.new()
    edge_flash.shader = HIT_EDGE_FLASH
    hit_tint.material = edge_flash
    layer.add_child(hit_tint)
    damaged.connect(_start_hit_flash)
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
    var main_viewport := get_viewport()
    var instrument_viewport := SubViewport.new()
    instrument_viewport.name = "InstrumentViewport"
    instrument_viewport.size = Vector2i(288, 544) * int(HUD_RENDER_SCALE)
    instrument_viewport.transparent_bg = true
    instrument_viewport.disable_3d = true
    instrument_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    instrument_viewport.msaa_2d = Viewport.MSAA_4X
    get_parent().get_node("HUD").add_child(instrument_viewport)
    var instruments := Node2D.new()
    instruments.name = "InstrumentCluster"
    instrument_viewport.add_child(instruments)
    instruments.position = Vector2(0, 416) * HUD_RENDER_SCALE
    instruments.scale = Vector2.ONE * HUD_RENDER_SCALE
    var instrument_display := Sprite2D.new()
    instrument_display.name = "InstrumentDisplay"
    instrument_display.scale = Vector2(1.3, 1.0) * HUD_CLUSTER_ZOOM
    instrument_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    instrument_display.texture = instrument_viewport.get_texture()
    var perspective := ShaderMaterial.new()
    perspective.shader = preload("res://scripts/ui/instrument_perspective.gdshader")
    perspective.set_shader_parameter("render_scale", HUD_RENDER_SCALE)
    instrument_display.material = perspective
    get_parent().get_node("HUD").add_child(instrument_display)
    var position_instruments := func():
        var half_width := float(instrument_viewport.size.x) / HUD_RENDER_SCALE * 0.5
        var angle := deg_to_rad(45.0)
        var projected_left := -half_width * cos(angle) / (1.0 - half_width * sin(angle) / 360.0)
        var stretch_offset := projected_left * (1.0 - instrument_display.scale.x)
        instrument_display.position = Vector2(148.0 + stretch_offset, main_viewport.get_visible_rect().size.y - 144.0 * HUD_CLUSTER_ZOOM - 24.0)
        instrument_display.set_meta("rest_position", instrument_display.position)
    main_viewport.size_changed.connect(position_instruments)
    position_instruments.call()
    hud_motion = preload("res://scripts/ui/hud_motion.gd").new()
    hud_motion.name = "HUDMotion"
    hud_motion.player = get_parent() as CharacterBody3D
    hud_motion.instrument_display = instrument_display
    add_child(hud_motion)
    damaged.connect(hud_motion._on_damage)
    health_meter = Control.new()
    health_meter.name = "HealthMeter"
    health_meter.set_script(HEALTH_METER)
    instruments.add_child(health_meter)
    health_meter.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    health_meter.scale = Vector2.ONE * HUD_SCALE
    # The shared center leaves the outer speedometer 24 units from both edges.
    var cluster_extent := 124.0 * HUD_SCALE
    var cluster_center := Vector2(HUD_PADDING + cluster_extent, -HUD_PADDING - cluster_extent)
    health_meter.offset_left = cluster_center.x - 144.0 * HUD_SCALE
    health_meter.offset_right = health_meter.offset_left + 288.0
    health_meter.offset_top = cluster_center.y - 144.0 * HUD_SCALE
    health_meter.offset_bottom = health_meter.offset_top + 288.0
    health_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var bottom_circle := preload("res://scripts/ui/bottom_circle.gd").new()
    bottom_circle.name = "BottomCircle"
    health_meter.start_degrees = bottom_circle.start_degrees
    health_meter.arc_degrees = bottom_circle.arc_degrees
    health_meter.bar_radius = 84.0
    instruments.add_child(bottom_circle)
    bottom_circle.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    health_meter.item_rect_changed.connect(_position_speedometer.bind(bottom_circle))
    _position_speedometer(bottom_circle)
    var speed_needle := preload("res://scripts/ui/speedometer_needle.gd").new()
    speed_needle.name = "Needle"
    speed_needle.player = get_parent() as CharacterBody3D
    speed_needle.minimum_base_radius = health_meter.bar_radius + health_meter.bar_width * 0.5 + 4.0
    bottom_circle.add_child(speed_needle)
    speed_needle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var speed_fire := preload("res://scripts/ui/speed_fire.gd").new()
    speed_fire.name = "SpeedFire"
    speed_fire.player = get_parent() as CharacterBody3D
    bottom_circle.add_child(speed_fire)
    speed_fire.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    speed_fire.offset_left = -30.0
    speed_fire.offset_top = -190.0
    speed_fire.offset_right = 30.0
    speed_fire.offset_bottom = 30.0
    get_parent().get_node("Camera3D/WeaponHolder").enemy_killed.connect(_on_enemy_killed)

func _position_speedometer(dial: Control) -> void:
    var extent: float = ceilf((dial.radius + dial.line_width * 0.5 + dial.pixel_size * 0.5) / dial.pixel_size) * dial.pixel_size
    var center := Vector2(health_meter.offset_left, health_meter.offset_top) + health_meter.size * health_meter.scale * 0.5
    dial.scale = health_meter.scale
    dial.offset_left = center.x - extent * dial.scale.x
    dial.offset_right = dial.offset_left + extent * 2.0
    dial.offset_top = center.y - extent * dial.scale.y
    dial.offset_bottom = dial.offset_top + extent * 2.0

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

## Replicated damage reaches this through the same signal, so online hits flash too.
func _start_hit_flash(amount: float) -> void:
    if amount <= 0.0:
        return
    hit_strength = clampf(amount / HIT_FLASH_FULL_DAMAGE, 0.35, 1.0)
    hit_remaining = HIT_FLASH_SECONDS

func _process(delta: float) -> void:
    hit_remaining = maxf(hit_remaining - delta, 0.0)
    var fade := hit_remaining / HIT_FLASH_SECONDS
    hit_tint.color.a = HIT_FLASH_PEAK_ALPHA * hit_strength * fade * fade

