extends Control

const PIXEL_FILL = preload("res://scripts/ui/pixel_bar_fill.gd")
const OPTION_EDGE = preload("res://scripts/ui/pixel_button_edge.gd")
const PIXEL_SIZE := OPTION_EDGE.PIXEL_SIZE
const EDGE_CELLS := OPTION_EDGE.FRINGE_CELLS
var fill := 0.0:
    set(value):
        fill = clampf(value, 0.0, 1.0)
        queue_redraw()

func _process(_delta: float) -> void:
    if is_visible_in_tree():
        queue_redraw()

func _draw() -> void:
    var fringe := PIXEL_SIZE * EDGE_CELLS
    var bounds := Rect2(Vector2(-fringe, 0), size + Vector2(fringe * 2.0, 0))
    var centered_fill := fill * size.x / maxf(bounds.size.x, 1.0)
    PIXEL_FILL.draw(self, bounds, centered_fill, Color.WHITE, PIXEL_FILL.seed_for(self), true, false, PIXEL_SIZE, EDGE_CELLS)
