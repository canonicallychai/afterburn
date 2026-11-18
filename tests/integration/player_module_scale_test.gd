extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var baseline = load("res://scenes/testing/duel_test.tscn").instantiate()
	root.add_child(baseline)
	var actor = baseline.players[0]
	var height: float = actor.collision.shape.height
	var radius: float = actor.collision.shape.radius
	var eye: float = actor.standing_camera_height
	check(is_equal_approx(height,DOC.PLAYER_REFERENCE.HEIGHT) and is_equal_approx(radius,DOC.PLAYER_REFERENCE.RADIUS),"Editor reference matches actual standing player collision")
	check(is_equal_approx(eye,DOC.PLAYER_REFERENCE.EYE_HEIGHT),"Reference eye height matches normal player")
	baseline.queue_free()
	await process_frame
	var data := DOC.starter()
	# Older maps may have both oversized and undersized player modules.
	data[1].size = [2.0,2.0,2.0]
	data[2].size = [0.5,0.5,0.5]
	var map := DOC.build(JSON.parse_string(JSON.stringify(data)))
	root.add_child(map)
	current_scene = map
	for player in map.players:
		check(is_equal_approx(player.collision.shape.height,height) and is_equal_approx(player.collision.shape.radius,radius),"Legacy module scale cannot resize gameplay players")
		check(is_equal_approx(player.standing_camera_height,eye) and player.scale.is_equal_approx(Vector3.ONE),"Camera and physics stay at normal gameplay size")
	map.reset_round()
	check(is_equal_approx(map.player.collision.shape.height,height) and is_equal_approx(map.opponent.collision.shape.radius,radius),"Round resets preserve normal player size")
	map.queue_free()
	await process_frame
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	editor.pieces = DOC.starter()
	editor.selected = 1
	editor.refresh()
	var before: Dictionary = editor.pieces[1].duplicate(true)
	editor.edit_selected(2.0,3)
	check(editor.pieces[1] == before,"Reference size property cannot scale player marker")
	check(not editor.fields[3].editable and not editor.fields[4].editable and not editor.fields[5].editable,"Reference dimension fields are read-only")
	var marker = editor.preview.get_node("Spawns/Player1")
	var capsule: CapsuleMesh = marker.get_child(0).mesh
	check(is_equal_approx(capsule.height,height) and is_equal_approx(capsule.radius,radius),"Visible capsule reference matches normal player's collider")
	var mouse = editor.tools
	mouse.set_mode("scale")
	mouse.begin_drag(mouse.project(mouse.center_world()),1)
	check(mouse.gesture.is_empty(),"Single player reference cannot be scaled with gizmo")
	editor.select_object(0)
	editor.select_object(1,true)
	mouse.begin_drag(mouse.project(mouse.center_world()),0)
	mouse.drag_to(mouse.start_mouse+mouse.axis_screen*(0.5/mouse.units_per_pixel))
	mouse.finish_drag()
	check(DOC.vector(editor.pieces[1].size).is_equal_approx(DOC.PLAYER_REFERENCE.SIZE),"Scaling world group keeps player reference size fixed")
	check(editor.pieces[0].size[0] != 20.0,"World geometry still scales around the player reference")
	var normalized := DOC.normalize_player_references(data)
	check(DOC.vector(normalized[1].size).is_equal_approx(DOC.PLAYER_REFERENCE.SIZE),"Old saved markers normalize to reference dimensions")
	editor.queue_free()
	await process_frame
	print("Player reference failures: ",failures)
	quit(1 if failures else 0)
