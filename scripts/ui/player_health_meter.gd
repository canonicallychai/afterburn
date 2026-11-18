extends Control
const FILL_SHADER := preload("res://scripts/ui/health_arc_fill.gdshader")
const SOFT_GLOW := preload("res://scripts/ui/soft_glow.gd")

const HEALTH_RED := Color("c42b47")
const HEAL_GREEN := Color("52ff83")
const CHANGE_DELAY: float = 0.3
const FOLLOW_RESPONSE: float = 8.0
const GLOW_SECONDS: float = 0.4
@export var bar_width: float = 28.0
@export var bar_radius: float = 84.0
@export var start_degrees: float = 90.0
@export var arc_degrees: float = 240.0
@export var pixel_size: float = 4.0
var maximum: float = 150.0
var health: float = 150.0
var displayed_health: float = 150.0
var leading_health: float = 150.0
var damage_back_health: float = 150.0
var visual_target: float = 150.0
var healing: bool = false
var visual_active: bool = false
var delay_remaining: float = 0.0
var glow_remaining: float = 0.0
var glow_color := HEALTH_RED
var fill_surface: ColorRect
var fill_material: ShaderMaterial

func _ready() -> void:
    resized.connect(queue_redraw)
    fill_surface = ColorRect.new()
    fill_surface.name = "SmoothMaskedFill"
    fill_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fill_material = ShaderMaterial.new()
    fill_material.shader = FILL_SHADER
    fill_surface.material = fill_material
    add_child(fill_surface)
    fill_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_health(value: float) -> void:
    var previous := health
    health = clampf(value, 0.0, maximum)
    if is_equal_approx(previous, health):
        return
    healing = health > previous
    if healing:
        # Healing appears immediately in green; the solid red bar catches up later.
        leading_health = health
        damage_back_health = displayed_health
    else:
        # Damage appears immediately in solid red; the faint trail holds its old value.
        damage_back_health = maxf(damage_back_health, maxf(displayed_health, leading_health))
        displayed_health = health
        leading_health = health
    visual_target = health
    visual_active = true
    delay_remaining = CHANGE_DELAY
    glow_color = HEAL_GREEN if healing else HEALTH_RED
    glow_remaining = GLOW_SECONDS
    queue_redraw()

func _process(delta: float) -> void:
    glow_remaining = maxf(0.0, glow_remaining - delta)
    if visual_active:
        var ease_delta := maxf(0.0, delta - delay_remaining)
        delay_remaining = maxf(0.0, delay_remaining - delta)
        if healing:
            displayed_health = lerpf(displayed_health, visual_target, 1.0 - exp(-FOLLOW_RESPONSE * ease_delta))
        else:
            damage_back_health = lerpf(damage_back_health, visual_target, 1.0 - exp(-FOLLOW_RESPONSE * ease_delta))
        var settling_value := displayed_health if healing else damage_back_health
        if absf(settling_value - visual_target) < 0.5:
            displayed_health = visual_target
            leading_health = visual_target
            damage_back_health = visual_target
            visual_active = false
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    SOFT_GLOW.begin(self, center, size)
    if not is_instance_valid(fill_material):
        return
    fill_material.set_shader_parameter("rect_size", size)
    fill_material.set_shader_parameter("radius", bar_radius)
    fill_material.set_shader_parameter("bar_width", bar_width)
    fill_material.set_shader_parameter("start_angle", deg_to_rad(start_degrees))
    fill_material.set_shader_parameter("arc_angle", deg_to_rad(arc_degrees))
    fill_material.set_shader_parameter("pixel_size", pixel_size)
    fill_material.set_shader_parameter("solid_fill", displayed_health / maximum)
    fill_material.set_shader_parameter("damage_fill", damage_back_health / maximum)
    fill_material.set_shader_parameter("healing_fill", leading_health / maximum)
    fill_material.set_shader_parameter("healing_active", healing and visual_active)
    fill_material.set_shader_parameter("seed", float(Engine.get_physics_frames() / 3))
    fill_material.set_shader_parameter("health_red", HEALTH_RED)
    fill_material.set_shader_parameter("heal_green", HEAL_GREEN)
    var glow := glow_remaining / GLOW_SECONDS
    var fill := clampf(maxf(damage_back_health, maxf(displayed_health, leading_health)) / maximum, 0.0, 1.0)
    if glow > 0.0 and fill > 0.0:
        var start := deg_to_rad(start_degrees)
        SOFT_GLOW.arc(self, center, bar_radius, start, start + deg_to_rad(arc_degrees) * fill, 64, Color(glow_color, glow), bar_width)

func reset_health(value: float) -> void:
    health = clampf(value, 0.0, maximum)
    displayed_health = health
    leading_health = health
    damage_back_health = health
    visual_target = health
    healing = false
    visual_active = false
    delay_remaining = 0.0
    glow_remaining = 0.0
    queue_redraw()
