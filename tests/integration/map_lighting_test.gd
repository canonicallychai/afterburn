extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	editor.add_piece("point_light")
	var point_index: int = editor.selected
	check(editor.find_preview_piece(editor.preview,point_index) is OmniLight3D,"Point light appears in editor")
	editor.light_fields.light_energy.value = 3.0
	editor.light_fields.light_range.value = 18.0
	editor.light_shadows.set_pressed(true)
	editor.apply_color("#ff8a24")
	var point: Light3D = editor.find_preview_piece(editor.preview,point_index)
	check(point.light_energy == 3.0 and point.omni_range == 18.0 and point.shadow_enabled,"Point settings update actual light")
	check(point.light_color.is_equal_approx(Color.html("ff8a24")),"Preset/hex object colors change emitted light")
	editor.edit_selected(4.0,0)
	point = editor.find_preview_piece(editor.preview,point_index)
	check(is_equal_approx(point.position.x,4.0),"Light position follows ordinary editor controls")
	editor.camera.position = Vector3(4,4,10)
	editor.camera.look_at(point.position)
	await process_frame
	check(editor.tools.pick(editor.camera.unproject_position(point.position)) == point_index,"Placed light is selectable in the 3D viewport")
	editor.add_piece("spot_light")
	var spot_index: int = editor.selected
	editor.light_fields.spot_angle.value = 55.0
	editor.edit_selected(-45.0,6)
	var spot: Light3D = editor.find_preview_piece(editor.preview,spot_index)
	check(spot is SpotLight3D and spot.spot_angle == 55.0 and is_equal_approx(spot.rotation_degrees.x,-45.0),"Spot light angle and direction are editable")
	editor.world_fields.light_energy.value = 2.5
	editor.world_fields.ambient_energy.value = 0.3
	editor.world_color_fields.ambient_color.text_submitted.emit("#aabbcc")
	editor.world_color_fields.background_color.text_submitted.emit("#102030")
	check(editor.current_world_settings().ambient_color == "aabbcc" and editor.current_world_settings().background_color == "102030","World color controls target correct environment settings")
	editor.select_world_light()
	var world_index: int = editor.selected
	editor.edit_selected(-25.0,6)
	editor.apply_color("#3984ff")
	var count: int = editor.pieces.size()
	editor.add_piece("world_light")
	check(editor.pieces.size() == count and editor.selected == world_index,"World sun is unique and selectable")
	var data: Array = JSON.parse_string(JSON.stringify(editor.pieces))
	check(DOC.valid(data),"Lighting settings survive map JSON round trip")
	var game := DOC.build(data)
	root.add_child(game)
	var suns := 0
	var environment: Environment
	for child in game.get_children():
		if child is DirectionalLight3D:
			suns += 1
			check(child.light_energy == 2.5 and child.light_color.is_equal_approx(Color.html("3984ff")),"Gameplay preserves sun color and brightness")
			check(is_equal_approx(child.rotation_degrees.x,-25.0),"Gameplay preserves world sun orientation")
		if child is OmniLight3D:
			check(child.get_node_or_null("EditorLightMarker") == null,"Editor-only light markers are hidden in gameplay")
			check(child.omni_range == 18.0,"Gameplay preserves placed light range")
		if child is WorldEnvironment: environment = child.environment
	check(environment.background_mode == Environment.BG_SKY and environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial,"Default skybox appears in gameplay maps")
	check(suns == 1,"Authored world sun replaces default light")
	check(environment != null and environment.ambient_light_color.is_equal_approx(Color.html("aabbcc")) and is_equal_approx(environment.ambient_light_energy,0.3),"Gameplay preserves ambient world lighting")
	check(environment.background_color.is_equal_approx(Color.html("102030")),"Gameplay preserves world background")
	game.queue_free()
	await process_frame
	editor.sky_enabled.set_pressed(false)
	check(editor.current_world_settings().sky_enabled == false,"World skybox toggle is editable")
	var flat_world := DOC.build(editor.pieces,true)
	for child in flat_world.get_children():
		if child is WorldEnvironment:
			check(child.environment.background_mode == Environment.BG_COLOR and child.environment.sky == null,"Skybox can switch back to solid background")
	flat_world.free()
	editor.undo()
	check(editor.current_world_settings().get("sky_enabled",true),"Skybox toggle supports undo")
	var invalid: Array = data.duplicate(true)
	invalid[point_index].light_range = -1
	check(not DOC.valid(invalid),"Invalid light ranges are rejected")
	editor.edit_world_setting("light_energy",0.0)
	check(editor.current_world_settings().light_energy == 0.0,"World sun can be turned off")
	editor.undo()
	check(editor.current_world_settings().light_energy == 2.5,"World lighting supports undo")
	editor.queue_free()
	await process_frame
	print("Map lighting failures: ",failures)
	quit(1 if failures else 0)
