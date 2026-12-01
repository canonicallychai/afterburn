extends Button
## Lightweight vector thumbnails stay sharp at any UI scale; no preview viewports.
const PLAYER_REFERENCE = preload("res://scripts/maps/player_reference.gd")

const LABELS = {
	"point_light": "Point light",
	"spot_light": "Spot light",
	"world_light": "World sun",
	"cube": "Cube",
	"floor": "Floor",
	"wall": "Wall",
	"platform": "Platform",
	"cover": "Cover",
	"ramp": "Ramp",
	"spawn1": "Player 1",
	"spawn2": "Player 2",
	"kill_zone": "Kill zone",
	"pursuer_spawn": "Pursuer",
	"gunner_spawn": "Orb caster",
	"encounter_trigger": "Encounter Trigger"
}

const DIMENSIONS = {
	"point_light": Vector3.ONE,
	"spot_light": Vector3.ONE,
	"world_light": Vector3.ONE,
	"cube": Vector3(2, 2, 2),
	"floor": Vector3(20, 1, 20),
	"wall": Vector3(10, 8, 1),
	"platform": Vector3(6, 1, 6),
	"cover": Vector3(3, 3, 2),
	"ramp": Vector3(6, 3, 4),
	"spawn1": PLAYER_REFERENCE.SIZE,
	"spawn2": PLAYER_REFERENCE.SIZE,
	"kill_zone": Vector3(100, 4, 100),
	"pursuer_spawn": Vector3(1, 2.1, 1),
	"gunner_spawn": Vector3(1, 2.1, 1),
	"encounter_trigger": Vector3(6, 3, 9)
}

var kind := "floor"
func configure(value: String) -> void:
	kind = value
	name = "Piece_" + kind
	custom_minimum_size = Vector2(150,116)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var dimensions: Vector3 = DIMENSIONS[kind]
	tooltip_text = "Add %s at the view center" % LABELS[kind]
	if kind in ["point_light","spot_light","world_light"]:
		tooltip_text += "\nMove with the gizmo; rotate to aim spot/world lights. Edit brightness and color in the sidebar."
	elif not kind.begins_with("spawn"):
		tooltip_text += "\nDefault size: %s x %s x %s units" % [dimensions.x,dimensions.y,dimensions.z]
	for state in ["normal","hover","pressed","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("182332") if state == "normal" else Color("243d50")
		if state == "focus": style.bg_color = Color.TRANSPARENT
		style.border_color = Color("3a5066") if state == "normal" else Color("67dfeb")
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		add_theme_stylebox_override(state,style)
	var caption := Label.new()
	caption.text = LABELS[kind]
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -30
	caption.offset_bottom = -7
	add_child(caption)
	resized.connect(queue_redraw)
func iso(point: Vector3) -> Vector2:
	return Vector2((point.x-point.z)*sqrt(3.0)/2.0,(point.x+point.z)*0.5-point.y)
func _draw() -> void:
	if kind in ["point_light","spot_light","world_light"]:
		var center := Vector2(size.x/2,(size.y-30)/2)
		var color := Color("ffe190")
		draw_circle(center,13,color)
		for i in 8:
			var ray := Vector2.from_angle(TAU*i/8)
			draw_line(center+ray*19,center+ray*29,color,2,true)
		if kind == "spot_light": draw_polyline(PackedVector2Array([center+Vector2(-20,12),center+Vector2(0,34),center+Vector2(20,12)]),Color.WHITE,2,true)
		return
	var dimensions: Vector3 = DIMENSIONS[kind]
	# Preserve proportions while keeping thin floors and lethal planes readable.
	dimensions /= maxf(dimensions.x,maxf(dimensions.y,dimensions.z))
	dimensions.y = maxf(dimensions.y,0.09)
	var x := dimensions.x/2
	var z := dimensions.z/2
	var h := dimensions.y
	var points: Array[Vector3] = [Vector3(-x,0,-z),Vector3(x,0,-z),Vector3(x,0,z),Vector3(-x,0,z),Vector3(-x,h,-z),Vector3(x,h,-z),Vector3(x,h,z),Vector3(-x,h,z)]
	var faces := [[3,2,6,7],[2,1,5,6],[7,6,5,4]]
	if kind == "ramp":
		points[4].y = 0
		points[7].y = 0
		faces = [[3,2,6],[2,1,5,6],[3,6,5,0]]
	var projected := PackedVector2Array()
	for point in points: projected.append(iso(point))
	var bounds := Rect2(projected[0],Vector2.ZERO)
	for point in projected: bounds = bounds.expand(point)
	var available := Vector2(size.x-32,size.y-48)
	var scale_factor := minf(available.x/maxf(bounds.size.x,0.01),available.y/maxf(bounds.size.y,0.01))
	var center := Vector2(size.x/2,(size.y-30)/2)
	for i in projected.size(): projected[i] = (projected[i]-bounds.get_center())*scale_factor+center
	var color := Color("83a9c7")
	if kind == "spawn1": color = Color("36deed")
	elif kind == "spawn2": color = Color("ffaa50")
	elif kind == "kill_zone": color = Color("f26272")
	elif kind == "pursuer_spawn": color = Color("ff590f")
	elif kind == "gunner_spawn": color = Color("a640ff")
	elif kind == "encounter_trigger": color = Color("36d9b4")
	for i in faces.size():
		var polygon := PackedVector2Array()
		for vertex in faces[i]: polygon.append(projected[vertex])
		draw_colored_polygon(polygon,color * [0.65,0.8,1.0][i])
		polygon.append(polygon[0])
		draw_polyline(polygon,Color.WHITE,1.2,true)
	if kind.begins_with("spawn"):
		var start := center+Vector2(25,7)
		var end := start+Vector2(-18,12)
		draw_line(start,end,Color.WHITE,2,true)
		draw_line(end,end+Vector2(1,-7),Color.WHITE,2,true)
		draw_line(end,end+Vector2(7,1),Color.WHITE,2,true)
	if kind == "kill_zone":
		draw_line(center-Vector2(8,8),center+Vector2(8,8),Color.WHITE,3,true)
		draw_line(center+Vector2(-8,8),center+Vector2(8,-8),Color.WHITE,3,true)
