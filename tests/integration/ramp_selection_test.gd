extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	await process_frame
	for yaw in [0.0,90.0,37.0]:
		for dimensions in [Vector3(6,3,4),Vector3(8,5,7)]:
			var item := DOC.piece("ramp",Vector3(3,1,-4),dimensions,yaw)
			if yaw == 37.0:
				item.pitch = 23.0
				item.roll = -31.0
			editor.pieces = [item]
			editor.selected = 0
			editor.refresh()
			await process_frame
			var ramp: Node3D = editor.preview.get_node("Geometry/Ramp")
			var highlight: MeshInstance3D = editor.preview.get_node("SelectionHighlight")
			var baked: Array = ramp.get_meshes()
			var actual: AABB = baked[1].get_aabb()
			var bounds := highlight.mesh.get_aabb()
			check(actual.is_equal_approx(bounds),"Selection prism bounds match actual CSG ramp geometry")
			var center := ramp.global_transform * actual.get_center()
			check((highlight.global_transform * bounds.get_center()).is_equal_approx(center),"Highlight stays centered on translated/rotated ramp")
			check(editor.tools.center_world().is_equal_approx(center),"Gizmo center follows ramp bounds")
			# Aim straight at the triangular end face to distinguish empty upper half.
			editor.camera.position = ramp.global_transform * Vector3(0,dimensions.y/2,12)
			editor.camera.look_at(center)
			await process_frame
			var inside := ramp.global_transform * Vector3(dimensions.x/3,dimensions.y/3,0)
			var outside := ramp.global_transform * Vector3(-dimensions.x/3,dimensions.y*0.8,0)
			check(editor.tools.pick(editor.camera.unproject_position(inside)) == 0,"Clicking visible wedge selects ramp (%s, %s)" % [yaw,dimensions])
			check(editor.tools.pick(editor.camera.unproject_position(outside)) == -1,"Empty part of enclosing box is not clickable (%s, %s)" % [yaw,dimensions])
			var hit = editor.tools.ramp_hit(Vector3(-dimensions.x/3,dimensions.y*0.8,1),Vector3.FORWARD,dimensions)
			check(hit == null,"Selection triangles exclude empty region above slope")
	editor.camera.position = editor.tools.center_world()+Vector3(8,8,10)
	editor.camera.look_at(editor.tools.center_world())
	var mouse = editor.tools
	mouse.set_mode("rotate")
	var center_before: Vector3 = mouse.center_world()
	mouse.begin_drag(mouse.project(center_before+Vector3(2,0,0)),1)
	mouse.drag_to(mouse.project(center_before+Vector3(0,0,-2)))
	mouse.finish_drag()
	check(mouse.center_world().is_equal_approx(center_before),"Rotation keeps ramp visual pivot stationary")
	for ring_axis in 3:
		var original: Dictionary = editor.pieces[0].duplicate(true)
		var initial_basis := DOC.piece_basis(original)
		var pivot: Vector3 = mouse.center_world()
		var from_point: Vector2 = mouse.project(pivot+mouse.ring_offset(ring_axis,0.35)*3)
		var to_point: Vector2 = mouse.project(pivot+mouse.ring_offset(ring_axis,0.35+PI/2)*3)
		mouse.begin_drag(from_point,ring_axis)
		mouse.drag_to(to_point)
		mouse.finish_drag()
		var normal: Vector3 = [Vector3.RIGHT,Vector3.UP,Vector3.BACK][ring_axis]
		var expected := Basis(normal,PI/2)*initial_basis
		check(DOC.piece_basis(editor.pieces[0]).is_equal_approx(expected),"Ring rotates around requested world axis %d" % ring_axis)
		check(mouse.center_world().is_equal_approx(pivot),"Any-axis rotation preserves visual pivot")
		var saved: Array = JSON.parse_string(JSON.stringify(editor.pieces))
		check(DOC.valid(saved) and DOC.piece_basis(saved[0]).is_equal_approx(expected),"Any-axis rotation survives map serialization")
		editor.undo()
		check(editor.pieces[0] == original,"Undo restores all rotation axes and pivot")
		editor.redo()
		check(DOC.piece_basis(editor.pieces[0]).is_equal_approx(expected),"Redo restores full rotation")
		editor.undo()
		var selectable := false
		for sample in range(1,32):
			var screen_point: Vector2 = mouse.project(mouse.center_world()+mouse.ring_offset(ring_axis,TAU*sample/32.0)*mouse.handle_length())
			if mouse.hit_handle(screen_point) == ring_axis: selectable = true
		check(selectable,"Each rotation ring can be selected separately")
	editor.edit_selected(15.0,6)
	editor.edit_selected(-30.0,8)
	check(editor.pieces[0].pitch == 15.0 and editor.pieces[0].roll == -30.0,"Numeric pitch and roll controls update independent axes")
	var legacy := DOC.piece("cube")
	legacy.erase("pitch")
	legacy.erase("roll")
	legacy.yaw = 45.0
	check(DOC.valid([legacy]) and DOC.piece_basis(legacy).is_equal_approx(Basis(Vector3.UP,PI/4)),"Legacy yaw-only maps retain orientation")
	legacy.pitch = INF
	check(not DOC.valid([legacy]),"Invalid new rotation values are rejected")
	editor.queue_free()
	await process_frame
	print("Ramp selection failures: ",failures)
	quit(1 if failures else 0)
