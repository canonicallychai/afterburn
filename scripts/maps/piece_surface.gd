@tool
extends Node3D
## Keeps edge width independent of authored box dimensions in editor and game.
const GRID = preload("res://scripts/maps/map_grid.gd")
const EDGES = preload("res://scripts/maps/piece_edges.gdshader")
@export var surface_color := Color("b8bfc9")
var last_size := Vector3.ZERO
var last_color := Color.TRANSPARENT
func _ready() -> void:
	update_surface()
	set_process(Engine.is_editor_hint())
func _process(_delta: float) -> void:
	update_surface()
func update_surface() -> void:
	var dimensions := Vector3.ONE
	if is_class("CSGBox3D"): dimensions = get("size")
	elif is_class("CSGPolygon3D"):
		var points: PackedVector2Array = get("polygon")
		var bounds := Rect2(points[0],Vector2.ZERO)
		for point in points: bounds = bounds.expand(point)
		dimensions = Vector3(bounds.size.x,bounds.size.y,get("depth"))
	if dimensions == last_size and surface_color == last_color and get("material") is ShaderMaterial: return
	last_size = dimensions
	last_color = surface_color
	var surface := ShaderMaterial.new()
	surface.shader = EDGES
	surface.set_shader_parameter("base_color",surface_color)
	surface.set_shader_parameter("piece_size",dimensions)
	surface.set_shader_parameter("grid_spacing",GRID.STEP)
	surface.set_shader_parameter("ramp",is_class("CSGPolygon3D"))
	set("material",surface)
