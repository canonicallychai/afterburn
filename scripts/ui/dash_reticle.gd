extends Control

@export var center_gap: float = 4.0
@export var arm_length: float = 6.0
@export var line_width: float = 1.5

func _ready() -> void:
    resized.connect(queue_redraw)

func _draw() -> void:
    var center := size * 0.5
    for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
        var direction := corner.normalized()
        var start := center + direction * center_gap
        var end := center + direction * (center_gap + arm_length)
        draw_line(start, end, Color.BLACK, line_width + 2.0, true)
        draw_line(start, end, Color.WHITE, line_width, true)
