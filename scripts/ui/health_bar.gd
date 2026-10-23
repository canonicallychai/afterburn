extends Control

@export var background_color: Color = Color(0.08, 0.1, 0.13, 0.9)
@export var high_health_color: Color = Color(1.0, 0.2, 0.2, 1.0)
@export var ring_radius: float = 31.0
@export var ring_width: float = 3.0
@export_range(0.0, 360.0) var gap_degrees: float = 8.0

var health_ratio: float = 1.0


func set_health(current: float, maximum: float) -> void:
	health_ratio = clampf(current / maximum, 0.0, 1.0) if maximum > 0.0 else 0.0
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var start := -PI * 0.5 + deg_to_rad(gap_degrees * 0.5)
	var end := start + TAU - deg_to_rad(gap_degrees)
	draw_arc(center, ring_radius, start, end, 96, Color(0.0, 0.0, 0.0, 0.85), ring_width + 2.0, true)
	draw_arc(center, ring_radius, start, end, 96, background_color, ring_width, true)
	if health_ratio > 0.0:
		var fill_end := lerpf(start, end, health_ratio)
		draw_arc(center, ring_radius, start, fill_end, 96, high_health_color, ring_width, true)
