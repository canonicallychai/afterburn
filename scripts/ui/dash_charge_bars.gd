extends Control

@export var ready_color: Color = Color.WHITE
@export var empty_color: Color = Color(1.0, 1.0, 1.0, 0.3)
@export var radius: float = 44.0
@export var bar_width: float = 4.0
@export var arc_degrees: float = 70.0

var charges: int = 3
var capacity: int = 3
var recharge_progress: float = 0.0

func _ready() -> void:
    modulate.a = 0.9
    resized.connect(queue_redraw)
    _process(0.0)

func _process(_delta: float) -> void:
    # Both weapon reticles now display dash charge directly.
    visible = false

func set_dash_state(available: int, maximum: int, progress: float) -> void:
    capacity = maxi(maximum, 1)
    charges = clampi(available, 0, capacity)
    recharge_progress = clampf(progress, 0.0, 1.0)
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    var span := deg_to_rad(arc_degrees)
    var start := PI * 0.5 - span * 0.5
    var end := PI * 0.5 + span * 0.5
    draw_arc(center, radius, start, end, 48, empty_color, bar_width, true)
    var stored := float(charges) + (recharge_progress if charges < capacity else 0.0)
    var fill := clampf(stored / capacity, 0.0, 1.0)
    if fill > 0.0:
        draw_arc(center, radius, end - span * fill, end, maxi(2, ceili(48 * fill)), ready_color, bar_width, true)
