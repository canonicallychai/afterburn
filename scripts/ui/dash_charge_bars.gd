extends Control

@export var ready_color: Color = Color(0.3, 0.9, 1.0, 1.0)
@export var empty_color: Color = Color(0.12, 0.17, 0.2, 0.85)
@export var bar_gap: float = 8.0
@export var bar_height: float = 12.0

var charges: int = 3
var capacity: int = 3
var recharge_progress: float = 0.0

func _ready() -> void:
    resized.connect(queue_redraw)

func set_dash_state(available: int, maximum: int, progress: float) -> void:
    capacity = maxi(maximum, 1)
    charges = clampi(available, 0, capacity)
    recharge_progress = clampf(progress, 0.0, 1.0)
    queue_redraw()

func _draw() -> void:
    draw_string(ThemeDB.fallback_font, Vector2(0, 14), "DASH", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.86, 0.9))
    var bar_width := maxf((size.x - bar_gap * (capacity - 1)) / capacity, 1.0)
    for index in range(capacity):
        var bar := Rect2(Vector2(index * (bar_width + bar_gap), 24), Vector2(bar_width, bar_height))
        draw_rect(bar.grow(2.0), Color(0.0, 0.0, 0.0, 0.8))
        draw_rect(bar, empty_color)
        var fill := 1.0 if index < charges else (recharge_progress if index == charges else 0.0)
        if fill > 0.0:
            draw_rect(Rect2(bar.position, Vector2(bar_width * fill, bar_height)), ready_color)
