extends Control
const PIXEL_FILL := preload("res://scripts/ui/pixel_bar_fill.gd")
const SOFT_GLOW := preload("res://scripts/ui/soft_glow.gd")

const HEALTH_RED := Color("c42b47")
const HEAL_GREEN := Color("52ff83")
const CHANGE_DELAY: float = 0.3
const FOLLOW_RESPONSE: float = 8.0
const GLOW_SECONDS: float = 0.4
@export var bar_width: float = 6.0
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

func _ready() -> void:
    resized.connect(queue_redraw)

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

func _draw_fill(value: float, color: Color, width: float) -> void:
    var fill := clampf(value / maximum, 0.0, 1.0)
    if fill <= 0.0:
        return
    var y := size.y * 0.5
    PIXEL_FILL.draw(self, Rect2(0, y - width * 0.5, size.x, width), fill, color, PIXEL_FILL.seed_for(self))

func _draw() -> void:
    SOFT_GLOW.begin(self)
    var glow := glow_remaining / GLOW_SECONDS
    if glow > 0.0:
        var color := glow_color
        color.a = glow
        var fill := clampf(maxf(damage_back_health, maxf(displayed_health, leading_health)) / maximum, 0.0, 1.0)
        if fill > 0.0:
            var y := size.y * 0.5
            SOFT_GLOW.polyline(self, PackedVector2Array([Vector2(0, y), Vector2(size.x * fill, y)]), color, bar_width)
    _draw_fill(maximum, Color(1, 1, 1, 0.3), bar_width)
    var damage_color := HEALTH_RED
    damage_color.a = 0.3
    _draw_fill(damage_back_health, damage_color, bar_width)
    if healing and visual_active:
        _draw_fill(leading_health, HEAL_GREEN, bar_width)
    _draw_fill(displayed_health, HEALTH_RED, bar_width)
