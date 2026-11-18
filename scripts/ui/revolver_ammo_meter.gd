extends Control
const PIXEL_FILL := preload("res://scripts/ui/pixel_bar_fill.gd")
const SOFT_GLOW := preload("res://scripts/ui/soft_glow.gd")

@export var bar_width: float = 28.0
@export var bar_height: float = 60.0
@export var bar_gap: float = 8.0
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
    modulate.a = 0.9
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
    SOFT_GLOW.begin(self)
    for segment in range(2):
        var x := segment * (bar_width + bar_gap)
        var glow := glow_remaining[segment] / GLOW_SECONDS
        if glow > 0.0:
            SOFT_GLOW.polyline(self, PackedVector2Array([Vector2(x + bar_width * 0.5, 0), Vector2(x + bar_width * 0.5, bar_height)]), Color(1, 1, 1, glow), bar_width)
        var fill := clampf((displayed_charge - segment * 100.0) / 100.0, 0.0, 1.0)
        draw_set_transform(Vector2(x + bar_width, 0.0), PI * 0.5)
        _draw_segment(0.0, fill, PIXEL_FILL.seed_for(self) + segment)
        draw_set_transform(Vector2.ZERO)

func _draw_segment(x: float, fill: float, seed: float) -> void:
    const PIXEL: float = 4.0
    var begin := bar_height * (1.0 - fill)
    for row in range(ceili(bar_width / PIXEL)):
        var y := row * PIXEL
        var height := minf(PIXEL, bar_width - y)
        var edge_distance := minf(y, bar_width - y - height)
        var radius := minf(8.0, bar_width * 0.5)
        var curve_y := maxf(0.0, radius - edge_distance - height * 0.5)
        var inset := snappedf(radius - sqrt(maxf(0.0, radius * radius - curve_y * curve_y)), PIXEL)
        draw_rect(Rect2(x + inset, y, bar_height - inset, height), Color(1, 1, 1, 0.3))
        if fill <= 0.0:
            continue
        var solid_start := maxf(inset, begin)
        if solid_start < bar_height:
            draw_rect(Rect2(x + solid_start, y, bar_height - solid_start, height), Color.WHITE)
        # The pixel fringe leads upward while the rounded silhouette stays fixed.
        for column in range(maxi(0, floori(begin / PIXEL) - 3), ceili(begin / PIXEL)):
            var left := maxf(inset, column * PIXEL)
            var right := minf(begin, (column + 1) * PIXEL)
            var distance := (begin - right) / PIXEL
            if right > left and distance < 3.0 and PIXEL_FILL.cell_noise(column, row, seed) < 0.85 * (1.0 - distance / 3.0):
                draw_rect(Rect2(x + left, y, right - left, height), Color.WHITE)
