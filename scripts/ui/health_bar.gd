extends Control

@export var fill_color: Color = Color(0.9, 0.08, 0.12, 1.0)
@export var empty_color: Color = Color(0.12, 0.04, 0.05, 0.9)

var health_ratio: float = 1.0


func _ready() -> void:
	resized.connect(queue_redraw)


func set_health(current: float, maximum: float) -> void:
	health_ratio = clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, Color(0.0, 0.0, 0.0, 0.85))
	var inner_bounds := bounds.grow(-1.0)
	draw_rect(inner_bounds, empty_color)
	if health_ratio > 0.0:
		var fill_width := inner_bounds.size.x * health_ratio
		draw_rect(Rect2(inner_bounds.position, Vector2(fill_width, inner_bounds.size.y)), fill_color)
