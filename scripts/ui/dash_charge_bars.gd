extends Control

const PIXEL_FILL := preload("res://scripts/ui/pixel_bar_fill.gd")
@export var ready_color: Color = Color.WHITE
@export var empty_color: Color = Color(1.0, 1.0, 1.0, 0.3)
@export var bar_length: float = 78.0
@export var bar_height: float = 12.0
@export var center_offset_y: float = 78.0
const VISIBLE_OPACITY: float = 0.63
var charges: int = 3
var capacity: int = 3
var recharge_progress: float = 0.0

func _ready() -> void:
    modulate.a = 0.0 if charges >= capacity else VISIBLE_OPACITY
    resized.connect(queue_redraw)

func _process(delta: float) -> void:
    var target := VISIBLE_OPACITY if charges < capacity else 0.0
    modulate.a = move_toward(modulate.a, target, delta * (14.0 if target > 0.0 else 6.0) * 0.7)
    queue_redraw()

func set_dash_state(available: int, maximum: int, progress: float) -> void:
    capacity = maxi(maximum, 1)
    charges = clampi(available, 0, capacity)
    recharge_progress = clampf(progress, 0.0, 1.0)
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5 + Vector2(0, center_offset_y)
    var rect := Rect2(center - Vector2(bar_length, bar_height) * 0.5, Vector2(bar_length, bar_height))
    draw_rect(rect, empty_color)
    var stored := float(charges) + (recharge_progress if charges < capacity else 0.0)
    var fill := clampf(stored / float(capacity), 0.0, 1.0)
    PIXEL_FILL.draw(self, rect, fill, ready_color, PIXEL_FILL.seed_for(self), true)
