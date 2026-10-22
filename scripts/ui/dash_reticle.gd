extends Control

@export var dot_radius: float = 2.0
@export var bar_radius: float = 24.0
@export var bar_width: float = 3.0
@export var slot_gap_degrees: float = 18.0
@export var ready_color: Color = Color(0.3, 0.9, 1.0, 1.0)
@export var empty_color: Color = Color(0.12, 0.17, 0.2, 0.85)

var charges: int = 3
var capacity: int = 3
var recharge_progress: float = 0.0


func _ready() -> void:
	resized.connect(queue_redraw)


func set_dash_state(available: int, maximum: int, progress: float) -> void:
	charges = available
	capacity = maxi(maximum, 1)
	recharge_progress = clampf(progress, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var slot_angle := TAU / capacity
	var gap := deg_to_rad(slot_gap_degrees)
	for index in capacity:
		var start := -PI * 0.5 + index * slot_angle + gap * 0.5
		var end := start + slot_angle - gap
		# Dark outlines keep the thin bars readable against bright geometry.
		draw_arc(center, bar_radius, start, end, 48, Color(0, 0, 0, 0.8), bar_width + 2.0, true)
		draw_arc(center, bar_radius, start, end, 48, empty_color, bar_width, true)
		var fill := 1.0 if index < charges else (recharge_progress if index == charges else 0.0)
		if fill > 0.0:
			draw_arc(center, bar_radius, start, lerpf(start, end, fill), 48, ready_color, bar_width, true)

	draw_circle(center, dot_radius + 1.0, Color(0, 0, 0, 0.85), true, -1.0, true)
	draw_circle(center, dot_radius, Color.WHITE, true, -1.0, true)
