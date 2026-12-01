extends Control

const PIXEL_FILL = preload("res://scripts/ui/pixel_bar_fill.gd")
const PIXEL_SIZE := 12.0
const FRINGE_CELLS := 5

var _seed := -1.0
var _active := false
var mirrored := false
var both_sides := false
var force_active := false
var fringe_color := Color.WHITE


func _ready() -> void:
    resized.connect(queue_redraw)


func _process(_delta: float) -> void:
    var button := get_parent() as Button
    var active := not button.disabled and (force_active or button.is_hovered() or button.is_pressed())
    var next_seed := PIXEL_FILL.seed_for(self)
    if active != _active or (active and next_seed != _seed):
        _active = active
        _seed = next_seed
        queue_redraw()


func _draw() -> void:
    if not _active:
        return
    var columns := ceili(size.x / PIXEL_SIZE)
    var rows := ceili(size.y / PIXEL_SIZE)
    for layer in range(FRINGE_CELLS):
        var probability := 0.85 * (1.0 - float(layer) / FRINGE_CELLS)
        for row in range(rows):
            var y := row * PIXEL_SIZE
            var height := minf(PIXEL_SIZE, size.y - y)
            var x := -(layer + 1) * PIXEL_SIZE if mirrored else size.x + layer * PIXEL_SIZE
            _cell(Rect2(x, y, PIXEL_SIZE, height), columns + layer, row, probability)
            if both_sides:
                _cell(Rect2(-(layer + 1) * PIXEL_SIZE, y, PIXEL_SIZE, height), -layer - 1, row, probability)


func _cell(rect: Rect2, column: int, row: int, probability: float) -> void:
    if PIXEL_FILL.cell_noise(column, row, _seed) < probability:
        draw_rect(rect, fringe_color)
