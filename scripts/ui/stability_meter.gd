extends Control
const PIXEL_FILL := preload("res://scripts/ui/pixel_bar_fill.gd")

const SOFT_GLOW := preload("res://scripts/ui/soft_glow.gd")
const LOCK_RED := Color("c42b47")
const GLOW_SECONDS: float = 0.4
const SHAKE_SECONDS: float = 0.22
var glow_remaining: float = 0.0
var glow_color := Color.WHITE
var shake_remaining: float = 0.0
var shake_offset := Vector2.ZERO
var motion_offset := Vector2.ZERO

@export var center_offset_y: float = -260.0
@export var bar_width: float = 26.0
@export var bar_length: float = 280.0
@export var fill_pixel_size: float = 3.0
@export var caution_gap: float = 12.0
const CAUTION_PIXEL: float = 3.0
const CAUTION_ROWS: int = 11
var dissolve_seed: float = 0.0
var dissolve_tick: int = 0
var frame_style := StyleBoxFlat.new()
var weapon: Node3D
var displayed_fill: float = 0.0

func _ready() -> void:
    frame_style.set_corner_radius_all(0)
    frame_style.set_border_width_all(0)
    frame_style.anti_aliasing = true
    modulate.a = 0.0
    resized.connect(queue_redraw)
    weapon.stability_increased.connect(_on_stability_increased)
    weapon.parry_rejected.connect(_on_parry_rejected)

func _on_stability_increased(locked: bool) -> void:
    shake_remaining = SHAKE_SECONDS
    glow_remaining = GLOW_SECONDS
    glow_color = LOCK_RED if locked else Color.WHITE
    queue_redraw()

func _on_parry_rejected() -> void:
    shake_remaining = SHAKE_SECONDS

func bar_color() -> Color:
    return LOCK_RED if weapon.stability_locked else Color.WHITE

func _process(delta: float) -> void:
    glow_remaining = maxf(0.0, glow_remaining - delta)
    shake_remaining = maxf(0.0, shake_remaining - delta)
    var elapsed := SHAKE_SECONDS - shake_remaining
    var strength := pow(shake_remaining / SHAKE_SECONDS, 2.0)
    shake_offset = Vector2(sin(elapsed * 110.0) * 4.0, sin(elapsed * 83.0) * 1.5) * strength
    displayed_fill = lerpf(displayed_fill, weapon.stability, 1.0 - exp(-18.0 * delta))
    if weapon.stability == 0.0 and displayed_fill < 0.002:
        displayed_fill = 0.0
    var target := 0.7 if weapon.stability > 0.0 else 0.0
    modulate.a = move_toward(modulate.a, target, delta * (14.0 if target > 0.0 else 6.0))
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5 + Vector2(0, center_offset_y) + shake_offset + motion_offset
    SOFT_GLOW.begin(self, center, Vector2(bar_length, bar_width))
    var rect := Rect2(center - Vector2(bar_length, bar_width) * 0.5, Vector2(bar_length, bar_width))
    var tint := bar_color()
    frame_style.bg_color = Color(tint, 0.3)
    draw_style_box(frame_style, rect)
    _draw_caution(Vector2(center.x, rect.position.y - caution_gap - float(CAUTION_ROWS) * CAUTION_PIXEL))
    var interior := rect
    var fill := clampf(weapon.stability, 0.0, 1.0)
    if fill > 0.0:
        PIXEL_FILL.draw(self, interior, fill, tint, dissolve_seed, true, false, fill_pixel_size)
        if glow_remaining > 0.0:
            var glow := glow_color
            glow.a = glow_remaining / GLOW_SECONDS
            var half_fill := bar_length * fill * 0.5
            SOFT_GLOW.polyline(self, PackedVector2Array([center - Vector2(half_fill, 0), center + Vector2(half_fill, 0)]), glow, bar_width)

func _physics_process(_delta: float) -> void:
    dissolve_tick += 1
    if dissolve_tick >= 3:
        dissolve_tick = 0
        dissolve_seed = float(randi() % 10000)
        queue_redraw()

func _draw_caution(top_center: Vector2) -> void:
    # Build a stepped triangle from square cells, with a translucent interior.
    var origin := top_center - Vector2(CAUTION_PIXEL * 0.5, 0)
    var tint := bar_color()
    for row in range(CAUTION_ROWS):
        var half_width := ceili(float(row) * 0.6)
        for column in range(-half_width, half_width + 1):
            var edge := absi(column) >= half_width - 1 or row >= CAUTION_ROWS - 2
            var color := Color(tint, 1.0 if edge else 0.3)
            draw_rect(Rect2(origin + Vector2(column, row) * CAUTION_PIXEL, Vector2.ONE * CAUTION_PIXEL), color)
    # A compact centered stem, with breathing room above the separated dot.
    for row in [4, 5, 6, 8]:
        draw_rect(Rect2(origin + Vector2(0, row) * CAUTION_PIXEL, Vector2.ONE * CAUTION_PIXEL), tint)
