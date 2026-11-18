extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func run() -> void:
	for id in DOC.SKY.PRESETS:
		var environment := Environment.new()
		DOC.SKY.apply(environment,true,{"sky_preset":id})
		check(environment.background_mode == Environment.BG_SKY and environment.sky != null,"Sky preset builds: " + id)
		if id == "aurora":
			var material: ShaderMaterial = environment.sky.sky_material
			check(material.shader == DOC.SKY.AURORA,"Aurora preset uses supplied sky shader")
			check(material.get_shader_parameter("equirectangular_sky_texture") is GradientTexture2D and material.get_shader_parameter("color_gradient") is GradientTexture1D,"Aurora textures are connected")
			check(environment.sky.process_mode == Sky.PROCESS_MODE_REALTIME,"Aurora sky updates with animation")
		else:
			check(environment.sky.sky_material is ProceduralSkyMaterial,"Colorful time-of-day preset uses generated gradient sky")
	var editor = load("res://scenes/ui/map_editor.tscn").instantiate()
	root.add_child(editor)
	current_scene = editor
	var count: int = editor.sky_presets.item_count
	check(count == DOC.SKY.PRESETS.size(),"Editor lists every preset")
	var aurora_index := -1
	var sunset_index := -1
	for index in count:
		if editor.sky_presets.get_item_metadata(index) == "aurora": aurora_index = index
		if editor.sky_presets.get_item_metadata(index) == "coral_sunset": sunset_index = index
	editor.sky_presets.item_selected.emit(sunset_index)
	check(editor.current_world_settings().sky_preset == "coral_sunset","Picker updates world sky preset")
	check(editor.current_world_settings().light_energy == 1.5,"Picking a sky preserves custom lighting")
	editor.match_lighting_to_sky()
	check(editor.current_world_settings().light_energy == 0.9 and editor.current_world_settings().pitch == -5.0,"Optional lighting match sets sun for time of day")
	editor.undo()
	check(editor.current_world_settings().light_energy == 1.5,"Lighting match is one undo step")
	editor.sky_presets.item_selected.emit(aurora_index)
	check(editor.aurora_panel.visible,"Aurora controls appear for selected preset")
	editor.aurora_fields.aurora_speed.value = 0.25
	editor.aurora_fields.aurora_brightness.value = 2.0
	var data: Array = JSON.parse_string(JSON.stringify(editor.pieces))
	check(DOC.valid(data),"Sky and aurora settings survive JSON round trip")
	var map := DOC.build(data,true)
	var environment: Environment
	for child in map.get_children():
		if child is WorldEnvironment: environment = child.environment
	var material: ShaderMaterial = environment.sky.sky_material
	check(is_equal_approx(material.get_shader_parameter("speed"),0.25) and is_equal_approx(material.get_shader_parameter("brightness"),2.0),"Saved aurora settings rebuild into shader uniforms")
	map.free()
	editor.sky_enabled.set_pressed(false)
	check(not editor.aurora_panel.visible,"Disabling skybox hides aurora controls")
	editor.undo()
	check(editor.aurora_panel.visible,"Skybox undo restores aurora preset")
	var bad := DOC.LIGHTS.default_world()
	bad.sky_preset = "unknown"
	check(not DOC.valid([bad]),"Unknown sky preset is rejected")
	bad.sky_preset = "aurora"
	bad.aurora_height = 0
	check(not DOC.valid([bad]),"Unsafe aurora height is rejected")
	editor.queue_free()
	await process_frame
	print("Sky preset failures: ",failures)
	quit(1 if failures else 0)
