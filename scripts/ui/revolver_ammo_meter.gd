extends Control

@export var radius: float = 35.0
@export var bar_width: float = 6.0
@export var arc_degrees: float = 60.0
@export var segment_gap_degrees: float = 4.0
var charge: float = 200.0
var displayed_charge: float = 200.0
var initialized: bool = false
var glow_remaining: Array[float] = [0.0, 0.0]
var glow_pending: Array[bool] = [false, false]
const GLOW_SECONDS: float = 0.4
const CHANGE_DELAY: float = 0.035
var change_delay_remaining: float = 0.0
var visual_target: float = 200.0
var visual_active: bool = false
var pending_changes: Array[float] = []

func _ready() -> void:
    resized.connect(queue_redraw)

func set_charge(value: float) -> void:
    var previous := charge
    charge = clampf(value, 0.0, 200.0)
    if not initialized:
        initialized = true
        displayed_charge = charge
        visual_target = charge
    elif not is_equal_approx(previous, charge):
        # Preserve spending and rewards even when both arrive before a rendered frame.
        pending_changes.append(charge)
        if not visual_active:
            _begin_next_change()
    queue_redraw()

func _begin_next_change() -> void:
    if pending_changes.is_empty():
        visual_active = false
        return
    var previous := visual_target
    visual_target = pending_changes.pop_front()
    visual_active = true
    change_delay_remaining = CHANGE_DELAY
    for segment in range(2):
        var threshold := (segment + 1) * 100.0
        glow_pending[segment] = previous < threshold and visual_target >= threshold
        if visual_target < threshold:
            glow_remaining[segment] = 0.0

func _process(delta: float) -> void:
    var ease_delta := maxf(0.0, delta - change_delay_remaining)
    change_delay_remaining = maxf(0.0, change_delay_remaining - delta)
    if visual_active:
        displayed_charge = lerpf(displayed_charge, visual_target, 1.0 - exp(-28.0 * ease_delta))
        if absf(displayed_charge - visual_target) < 0.5:
            displayed_charge = visual_target
    for segment in range(2):
        glow_remaining[segment] = maxf(0.0, glow_remaining[segment] - delta)
        if glow_pending[segment] and displayed_charge >= (segment + 1) * 100.0 - 0.5:
            glow_pending[segment] = false
            glow_remaining[segment] = GLOW_SECONDS
    if visual_active and is_equal_approx(displayed_charge, visual_target):
        _begin_next_change()
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    var span := deg_to_rad(arc_degrees)
    var gap := deg_to_rad(segment_gap_degrees)
    var segment_span := (span - gap) * 0.5
    for segment in range(2):
        var end := PI * 0.5 + span * 0.5 - segment * (segment_span + gap)
        var start := end - segment_span
        var glow := glow_remaining[segment] / GLOW_SECONDS
        if glow > 0.0:
            draw_arc(center, radius, start, end, 24, Color(1, 1, 1, glow * 0.22), bar_width + 16.0, true)
            draw_arc(center, radius, start, end, 24, Color(1, 1, 1, glow * 0.5), bar_width + 9.0, true)
            draw_arc(center, radius, start, end, 24, Color(1, 1, 1, glow * 0.85), bar_width + 3.0, true)
        draw_arc(center, radius, start, end, 24, Color(1, 1, 1, 0.3), bar_width, true)
        var fill := clampf((displayed_charge - segment * 100.0) / 100.0, 0.0, 1.0)
        if fill > 0.0:
            draw_arc(center, radius, end - segment_span * fill, end, maxi(2, ceili(24 * fill)), Color.WHITE, bar_width, true)
