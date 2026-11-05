extends Control

@export var dot_radius: float = 2.0

func _ready() -> void:
    resized.connect(queue_redraw)

func _draw() -> void:
    var center := size * 0.5
    draw_circle(center, dot_radius + 1.0, Color(0, 0, 0, 0.85), true, -1.0, true)
    draw_circle(center, dot_radius, Color.WHITE, true, -1.0, true)
