extends Control

const EDGE_SHADER = preload("res://scripts/ui/title_triangle.gdshader")
var inverted := false


func _ready() -> void:
    var triangle_material := ShaderMaterial.new()
    triangle_material.shader = EDGE_SHADER
    material = triangle_material
    resized.connect(queue_redraw)


func _draw() -> void:
    var leg_length := minf(size.x * 0.47, size.y)
    material.set_shader_parameter("leg_length", leg_length)
    material.set_shader_parameter("panel_size", size)
    material.set_shader_parameter("inverted", inverted)
    draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.7))
