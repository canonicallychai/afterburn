extends Control
## Screen-space handles use the same camera projection for rendering and dragging.
var editor: Control
var mode := "move"
var snap_step := 0.5
var snapping: bool:
	get: return snap_step > 0.0
var gesture := ""
var axis := -1
var start_mouse := Vector2.ZERO
var start_item: Dictionary
var start_objects: Dictionary = {}
var saved_redo: Array
var changed := false
var start_world := Vector3.ZERO
var axis_screen := Vector2.ZERO
var units_per_pixel := 1.0
var extrusion_tiles: Array = []
var extrusion_selection: Array = []
var extrusion_distance := 0.0
const GRID = preload("res://scripts/maps/map_grid.gd")
const COLORS = [Color(1,0.25,0.25), Color(0.35,1,0.35), Color(0.3,0.6,1)]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	gui_input.connect(on_gui_input)
	resized.connect(queue_redraw)
func set_mode(value: String) -> void:
	finish_drag(true)
	mode = value
	queue_redraw()
func center_world() -> Vector3:
	return editor.selection_center()
func axes() -> Array[Vector3]:
	var basis := Basis.IDENTITY
	if mode == "scale": basis = editor.DOC.piece_basis(editor.pieces[editor.selected])
	return [basis.x,basis.y,basis.z]
func handle_length() -> float:
	return maxf(0.5,editor.camera.global_position.distance_to(center_world()) * 0.13)
func project(point: Vector3) -> Vector2:
	return editor.camera.unproject_position(point)
func visible_point(point: Vector3) -> bool:
	return not editor.camera.is_position_behind(point)
func _draw() -> void:
	if not is_instance_valid(editor.camera): return
	# Ground grid stays separate from saved geometry.
	for i in range(-40,41):
		var coordinate := i * GRID.STEP
		for pair in [[Vector3(coordinate,0,-20),Vector3(coordinate,0,20)],[Vector3(-20,0,coordinate),Vector3(20,0,coordinate)]]:
			if visible_point(pair[0]) and visible_point(pair[1]):
				draw_line(project(pair[0]),project(pair[1]),Color(0.5,0.65,0.8,0.2 if i % 2 == 0 else 0.1),1,true)
	if editor.edit_mode:
		draw_extrusion_handles()
		return
	if editor.selected < 0 or editor.selected >= editor.pieces.size(): return
	var origin := center_world()
	if not visible_point(origin): return
	var screen := project(origin)
	var length := handle_length()
	if mode == "rotate":
		for ring_axis in 3:
			var previous := origin + ring_offset(ring_axis,0.0)*length
			for i in range(1,65):
				var point := origin + ring_offset(ring_axis,TAU*i/64.0)*length
				if visible_point(point) and visible_point(previous): draw_line(project(previous),project(point),COLORS[ring_axis],4,true)
				previous = point
			var label_point := origin + ring_offset(ring_axis,0.65)*length
			if visible_point(label_point): draw_string(ThemeDB.fallback_font,project(label_point)+Vector2(5,-5),["X","Y","Z"][ring_axis],HORIZONTAL_ALIGNMENT_LEFT,-1,16,COLORS[ring_axis])
	else:
		var directions := axes()
		for i in 3:
			var endpoint := origin + directions[i]*length
			if not visible_point(endpoint): continue
			var end := project(endpoint)
			draw_line(screen,end,COLORS[i],4,true)
			if mode == "scale": draw_rect(Rect2(end-Vector2(6,6),Vector2(12,12)),COLORS[i])
			else:
				var direction := (end-screen).normalized()
				draw_colored_polygon(PackedVector2Array([end+direction*5,end-direction*10+direction.orthogonal()*6,end-direction*10-direction.orthogonal()*6]),COLORS[i])
			draw_string(ThemeDB.fallback_font,end+Vector2(8,-8),["X","Y","Z"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,COLORS[i])
	draw_circle(screen,6,Color.YELLOW)
	draw_string(ThemeDB.fallback_font,screen+Vector2(10,20),mode.capitalize(),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.YELLOW)
func ring_offset(ring_axis: int, angle: float) -> Vector3:
	if ring_axis == 0: return Vector3(0,cos(angle),sin(angle))
	if ring_axis == 1: return Vector3(cos(angle),0,-sin(angle))
	return Vector3(cos(angle),sin(angle),0)
func rotation_plane_point(point: Vector2, ring_axis: int, pivot: Vector3) -> Variant:
	var normal: Vector3 = [Vector3.RIGHT,Vector3.UP,Vector3.BACK][ring_axis]
	return Plane(normal,normal.dot(pivot)).intersects_ray(editor.camera.project_ray_origin(point),editor.camera.project_ray_normal(point))
func segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point,a,b))
func hit_handle(point: Vector2) -> int:
	if editor.selected < 0: return -1
	var origin := center_world()
	if not visible_point(origin): return -1
	var length := handle_length()
	if mode == "rotate":
		var best_distance := 9.0
		var found_axis := -1
		for ring_axis in 3:
			for i in 64:
				var a := origin + ring_offset(ring_axis,TAU*i/64.0)*length
				var b := origin + ring_offset(ring_axis,TAU*(i+1)/64.0)*length
				if not visible_point(a) or not visible_point(b): continue
				var distance := segment_distance(point,project(a),project(b))
				if distance < best_distance:
					best_distance = distance
					found_axis = ring_axis
		return found_axis
	var directions := axes()
	var best := 12.0
	var found := -1
	for i in 3:
		var endpoint := origin + directions[i]*length
		if not visible_point(endpoint): continue
		var end := project(endpoint)
		var origin_screen := project(origin)
		if end.distance_to(origin_screen) < 18: continue
		var distance := segment_distance(point,origin_screen.lerp(end,0.2),end)
		if distance < best: best = distance; found = i
	return found
func pick(point: Vector2) -> int:
	var origin: Vector3 = editor.camera.project_ray_origin(point)
	var ray: Vector3 = editor.camera.project_ray_normal(point)
	var nearest := INF
	var found := -1
	for i in editor.pieces.size():
		var item: Dictionary = editor.pieces[i]
		var transform := Transform3D(editor.DOC.piece_basis(item),editor.DOC.vector(item.position))
		var bounds_size: Vector3 = Vector3.ONE*0.6 if editor.DOC.LIGHTS.is_light(item) else editor.DOC.vector(item.size)
		var offset := Vector3.ZERO
		if item.type.begins_with("spawn"):
			bounds_size = editor.DOC.PLAYER_REFERENCE.SIZE
			offset = editor.DOC.PLAYER_REFERENCE.CENTER
		elif item.type in ["pursuer_spawn", "gunner_spawn"]:
			offset = editor.DOC.visual_center(item)
		# Ramp volume is tested using its actual triangular prism, not an enclosing box.
		var local_origin := transform.affine_inverse() * origin
		var local_ray := transform.basis.inverse() * ray
		var hit: Variant
		if not item.get("extensions",[]).is_empty():
			var nearest_local := INF
			for polygon in editor.DOC.TILES.faces(item):
				for triangle in range(1,polygon.size()-1):
					var candidate = Geometry3D.ray_intersects_triangle(local_origin,local_ray,polygon[0],polygon[triangle],polygon[triangle+1])
					if candidate != null and local_origin.distance_to(candidate) < nearest_local and editor.DOC.TILES.boundary_hit(item,candidate,editor.DOC.TILES.normal(polygon)):
						nearest_local = local_origin.distance_to(candidate)
						hit = candidate
		elif item.type == "ramp":
			hit = ramp_hit(local_origin,local_ray,bounds_size)
		else:
			hit = AABB(offset-bounds_size/2,bounds_size).intersects_ray(local_origin,local_ray)
		if hit == null: continue
		var world_hit: Vector3 = transform * hit
		var distance := origin.distance_to(world_hit)
		if distance < nearest: nearest = distance; found = i
	return found
func ramp_hit(origin: Vector3, ray: Vector3, dimensions: Vector3) -> Variant:
	var points: PackedVector3Array = editor.DOC.ramp_vertices(dimensions)
	var nearest := INF
	var result: Variant = null
	for face in editor.DOC.RAMP_TRIANGLES:
		var hit = Geometry3D.ray_intersects_triangle(origin,ray,points[face[0]],points[face[1]],points[face[2]])
		if hit != null and origin.distance_to(hit) < nearest:
			nearest = origin.distance_to(hit)
			result = hit
	return result
func plane_point(point: Vector2, height: float) -> Variant:
	return Plane(Vector3.UP,height).intersects_ray(editor.camera.project_ray_origin(point),editor.camera.project_ray_normal(point))
func begin_drag(point: Vector2, handle: int) -> void:
	if mode == "scale" and editor.DOC.PLAYER_REFERENCE.is_reference(editor.pieces[editor.selected]) and editor.selection_indices().size() == 1:
		editor.message.text = "Player reference size is fixed. Scale the world around it."
		return
	if mode == "scale" and editor.DOC.LIGHTS.is_light(editor.pieces[editor.selected]):
		editor.message.text = "Use light range instead of scaling the light marker."
		return
	axis = handle
	start_mouse = point
	start_item = editor.pieces[editor.selected].duplicate(true)
	start_objects = editor.selection_snapshot()
	saved_redo = editor.redo_stack.duplicate(true)
	changed = false
	gesture = "object"
	start_world = center_world()
	if axis >= 0 and mode != "rotate":
		var length := handle_length()
		var delta := project(start_world+axes()[axis]*length)-project(start_world)
		axis_screen = delta.normalized()
		units_per_pixel = length / maxf(delta.length(),1)
func drag_to(point: Vector2) -> void:
	if gesture != "object": return
	var item := start_item.duplicate(true)
	var pixels := point-start_mouse
	if mode == "rotate":
		if axis < 0: return
		var first = rotation_plane_point(start_mouse,axis,start_world)
		var current = rotation_plane_point(point,axis,start_world)
		if first == null or current == null: return
		var a: Vector3 = first-start_world
		var b: Vector3 = current-start_world
		if a.length_squared() < 0.000001 or b.length_squared() < 0.000001: return
		var normal: Vector3 = [Vector3.RIGHT,Vector3.UP,Vector3.BACK][axis]
		var turn := a.signed_angle_to(b,normal)
		if snapping: turn = snappedf(turn,deg_to_rad(15.0))
		var rotation: Basis = Basis(normal,turn) * editor.DOC.piece_basis(start_item)
		editor.DOC.set_basis(item,rotation)
		var pivot: Vector3 = start_world - rotation * editor.DOC.visual_center(start_item)
		item.position = [pivot.x,pivot.y,pivot.z]
	elif axis >= 0:
		var amount := pixels.dot(axis_screen)*units_per_pixel
		var field := "size" if mode == "scale" else "position"
		var value: float = start_item[field][axis]+amount
		if snapping:
			if mode == "scale": value = snappedf(value,snap_step)
			else: value = start_item[field][axis]+snappedf(amount,snap_step)
		var minimum := (snap_step if snapping else 0.1) if mode == "scale" else -2000.0
		item[field][axis] = clampf(value,minimum,2000)
	else:
		var first = plane_point(start_mouse,start_world.y)
		var current = plane_point(point,start_world.y)
		if first == null or current == null: return
		var movement: Vector3 = current-first
		for i in [0,2]:
			var amount: float = snappedf(movement[i],snap_step) if snapping else movement[i]
			item.position[i] = clampf(start_item.position[i]+amount,-2000,2000)
	if item == editor.pieces[editor.selected]: return
	if not changed:
		editor.checkpoint()
		changed = true
	if start_objects.size() > 1:
		var updates: Dictionary = editor.group_transform(start_objects,item,start_world,mode)
		for index in updates: editor.pieces[index] = updates[index]
	else: editor.pieces[editor.selected] = item
	editor.refresh()
func finish_drag(cancel := false) -> void:
	if gesture == "extrude":
		if cancel or not changed:
			editor.pieces[editor.selected] = start_item.duplicate(true)
			editor.selected_tiles = extrusion_selection.duplicate(true)
		elif changed:
			var result: Dictionary = editor.pieces[editor.selected]
			editor.pieces[editor.selected] = start_item
			editor.checkpoint()
			editor.pieces[editor.selected] = result
		gesture = ""
		changed = false
		editor.refresh()
		return
	if gesture == "object" and changed and cancel:
		for index in start_objects: editor.pieces[index] = start_objects[index].duplicate(true)
		editor.undo_stack.pop_back()
		editor.redo_stack = saved_redo
		editor.refresh()
	gesture = ""
	changed = false
func on_gui_input(event: InputEvent) -> void:
	if not editor.ui.visible: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			editor.distance = clampf(editor.distance * (0.85 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.18),3,500)
			editor.update_camera()
		elif event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
			gesture = "orbit" if event.button_index == MOUSE_BUTTON_RIGHT else "pan"
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if editor.edit_mode:
				for handle in extrusion_handles():
					if segment_distance(event.position,handle.start.lerp(handle.end,0.2),handle.end) < 12:
						begin_extrusion(event.position,handle)
						accept_event()
						return
				editor.select_surface_tile(event.position,event.shift_pressed)
				gesture = "tiles"
				accept_event()
				return
			var handle := -1 if event.shift_pressed else hit_handle(event.position)
			if handle >= 0: begin_drag(event.position,handle)
			else:
				var picked := pick(event.position)
				editor.select_object(picked,event.shift_pressed,true)
				if picked >= 0 and not event.shift_pressed and mode == "move": begin_drag(event.position,-1)
		accept_event()
func _input(event: InputEvent) -> void:
	if gesture.is_empty(): return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		finish_drag(true)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed:
		var expected := MOUSE_BUTTON_LEFT if gesture in ["object","tiles","extrude"] else (MOUSE_BUTTON_RIGHT if gesture == "orbit" else MOUSE_BUTTON_MIDDLE)
		if event.button_index == expected:
			finish_drag()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if gesture == "extrude": drag_extrusion(get_global_transform_with_canvas().affine_inverse() * event.position)
		elif gesture == "tiles": editor.select_surface_tile(get_global_transform_with_canvas().affine_inverse() * event.position,true,false)
		elif gesture == "object": drag_to(get_global_transform_with_canvas().affine_inverse() * event.position)
		elif gesture == "orbit":
			editor.angle -= event.relative.x*0.35
			editor.elevation = clampf(editor.elevation+event.relative.y*0.35,5,89)
			editor.update_camera()
		elif gesture == "pan":
			var units: float = 2.0*editor.distance*tan(deg_to_rad(editor.camera.fov)/2)/maxf(size.y,1)
			editor.target += (-editor.camera.global_basis.x*event.relative.x+editor.camera.global_basis.y*event.relative.y)*units
			editor.update_camera()
		get_viewport().set_input_as_handled()
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		finish_drag(true)

func extrusion_handles() -> Array:
	var result := []
	if not editor.edit_mode or editor.selected < 0 or editor.selected >= editor.pieces.size(): return result
	var item: Dictionary = editor.pieces[editor.selected]
	
	if (
		item.type in ["spawn1", "spawn2", "kill_zone"]
		or item.type in editor.DOC.CAMPAIGN_TYPES
		or editor.DOC.LIGHTS.is_light(item)
	):
		return result

	var groups := {}
	for tile in editor.selected_tiles:
		if tile.piece != editor.selected: continue
		var normal: Vector3 = editor.DOC.TILES.face_normal(item,int(tile.face))
		var first_point: Vector3 = editor.DOC.TILES.vector(tile.vertices[0])*editor.DOC.vector(item.size)
		var key := "%s:%s" % [normal.snapped(Vector3.ONE*0.0001),snappedf(normal.dot(first_point),0.0001)]
		if not groups.has(key): groups[key] = {"tiles":[],"normal":normal}
		groups[key].tiles.append(tile)
	var transform := Transform3D(editor.DOC.piece_basis(item),editor.DOC.vector(item.position))
	for key in groups:
		var center := Vector3.ZERO
		var count := 0
		for tile in groups[key].tiles:
			for point in editor.DOC.TILES.decode(tile.vertices,editor.DOC.vector(item.size)):
				center += transform*point
				count += 1
		center /= maxf(count,1)
		var normal: Vector3 = transform.basis * groups[key].normal
		if not visible_point(center): continue
		var length := maxf(0.5,editor.camera.global_position.distance_to(center)*0.13)
		var screen_start := project(center)
		var screen_end := project(center+normal*length)
		var screen_length := screen_start.distance_to(screen_end)
		# A face viewed straight-on has no projected normal; show an upward handle.
		if screen_length < 30:
			screen_end = screen_start+Vector2(0,-90)
			screen_length = 90
		result.append({"start":screen_start,"end":screen_end,"units":length/screen_length,"tiles":groups[key].tiles})
	return result
func draw_extrusion_handles() -> void:
	for handle in extrusion_handles():
		var start: Vector2 = handle.start
		var end: Vector2 = handle.end
		var direction := (end-start).normalized()
		var color := Color("40e4ef")
		draw_line(start,end,color,4,true)
		draw_colored_polygon(PackedVector2Array([end+direction*5,end-direction*12+direction.orthogonal()*7,end-direction*12-direction.orthogonal()*7]),color)
		draw_circle(start,5,color)
		var caption := "Out: extend / In: cut"
		if gesture == "extrude": caption = ("Intrude: %s units" % -extrusion_distance) if extrusion_distance < 0 else ("Extend: %s units" % extrusion_distance)
		draw_string(ThemeDB.fallback_font,end+Vector2(8,-8),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16,color)
func begin_extrusion(point: Vector2, handle: Dictionary) -> void:
	gesture = "extrude"
	start_mouse = point
	start_item = editor.pieces[editor.selected].duplicate(true)
	extrusion_tiles = handle.tiles.duplicate(true)
	extrusion_selection = editor.selected_tiles.duplicate(true)
	axis_screen = (handle.end-handle.start).normalized()
	units_per_pixel = handle.units
	extrusion_distance = 0.0
	changed = false
func drag_extrusion(point: Vector2) -> void:
	if gesture != "extrude": return
	var distance := (point-start_mouse).dot(axis_screen)*units_per_pixel
	if snapping: distance = snappedf(distance,snap_step)
	distance = clampf(distance,-100.0,100.0)
	if is_equal_approx(distance,extrusion_distance): return
	var updated := start_item.duplicate(true)
	if not is_zero_approx(distance):
		if not editor.DOC.TILES.extrude(updated,extrusion_tiles,distance) or not editor.DOC.valid([updated]):
			editor.message.text = "Cannot extend this selection further."
			return
		editor.selected_tiles = editor.DOC.TILES.visible_caps(updated,editor.DOC.TILES.extrusion_caps(start_item,extrusion_tiles,distance))
	else: editor.selected_tiles = extrusion_selection.duplicate(true)
	extrusion_distance = distance
	changed = not is_zero_approx(distance)
	editor.pieces[editor.selected] = updated
	editor.refresh()
