@tool
extends EditorPlugin

var report: AcceptDialog

func _enter_tree() -> void:
	report = AcceptDialog.new()
	report.title = "Afterburn map validation"
	report.min_size = Vector2i(620, 220)
	get_editor_interface().get_base_control().add_child(report)
	add_tool_menu_item("Afterburn: Validate map", _validate)
	add_tool_menu_item("Afterburn: Playtest map", _playtest)

func _exit_tree() -> void:
	remove_tool_menu_item("Afterburn: Validate map")
	remove_tool_menu_item("Afterburn: Playtest map")
	report.queue_free()

func _issues() -> PackedStringArray:
	var issues := PackedStringArray()
	var root := get_editor_interface().get_edited_scene_root()
	if root == null:
		issues.append("Open a map scene first.")
		return issues
	if root.get_script() != preload("res://scripts/testing/duel_test.gd") or root.get("authored_map") != true:
		issues.append("Use a copy of scenes/maps/duel_template.tscn as the map root.")
	for side in [1, 2]:
		var spawn := root.get_node_or_null("Spawns/Player%d" % side)
		if not spawn is Marker3D:
			issues.append("Missing Marker3D: Spawns/Player%d" % side)
		else:
			var size: Vector3 = spawn.transform.basis.get_scale()
			if not size.is_equal_approx(Vector3.ONE):
				issues.append("Player%d is a fixed-size reference; keep marker scale at 1." % side)
	if root.get_node_or_null("Geometry") == null:
		issues.append("Missing Geometry container.")
	elif root.get_node("Geometry").get_child_count() == 0:
		issues.append("Geometry is empty; add collision-enabled map pieces.")
	if root.get_node_or_null("KillZone") == null:
		issues.append("Missing KillZone below the arena.")
	var first := root.get_node_or_null("Spawns/Player1") as Marker3D
	var second := root.get_node_or_null("Spawns/Player2") as Marker3D
	if first != null and second != null and first.global_position.distance_to(second.global_position) < 2.0:
		issues.append("Player spawns must be at least 2 units apart.")
	return issues

func _validate() -> void:
	var issues := _issues()
	report.dialog_text = "Map structure passed. Check spawn clearance, collisions, and routes in playtest." if issues.is_empty() else "\n".join(issues)
	report.popup_centered()

func _playtest() -> void:
	if not _issues().is_empty():
		_validate()
		return
	get_editor_interface().save_scene()
	get_editor_interface().play_current_scene()
