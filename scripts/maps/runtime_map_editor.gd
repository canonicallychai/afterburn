extends Control
const DOC = preload("res://scripts/maps/map_document.gd")
const STORAGE = preload("res://scripts/maps/map_storage.gd")
const DIRECTORY = STORAGE.PROJECT_DIRECTORY
const CAMPAIGN_PLAYTEST_PATH := "res://scenes/campaign/campaign_level.tscn"

var pieces: Array = DOC.starter()
var selected := -1
var selected_objects: Array[int] = []
var undo_stack: Array = []
var redo_stack: Array = []
var list: ItemList
var selection_info: Label
var saved: ItemList
var title: LineEdit
var message: Label
var fields: Array[SpinBox] = []
var ui: HBoxContainer
var view: SubViewport
var camera: Camera3D
var preview: Node3D

var campaign_playtest_snapshot: Array = []
var live: Node3D
var return_layer: CanvasLayer
var updating := false
var angle := 45.0
var elevation := 45.0
var distance := 35.0
var target := Vector3.ZERO
var confirm: ConfirmationDialog
var pending := Callable()
var tools: Control
var save_dialog: FileDialog
var load_dialog: FileDialog
var active_path := ""
var edit_mode := false
var edit_step: float:
	get: return tools.snap_step if is_instance_valid(tools) and tools.snapping else 0.1
var selected_tiles: Array = []
var object_mode_button: Button
var edit_mode_button: Button
const SNAP_STEPS = [0.0,0.5,1.0,2.0]
var snap_slider: HSlider
var snap_caption: Label
var color_hex: LineEdit
var color_status: Label
var color_heading: Label

var campaign_panel: VBoxContainer
var encounter_id_field: SpinBox
var encounter_info: Label
var campaign_one_hit_enemies: CheckButton
var light_panel: VBoxContainer
var light_fields := {}
var light_shadows: CheckButton
var world_fields := {}
var sky_enabled: CheckButton
var sky_presets: OptionButton
var aurora_panel: VBoxContainer
var aurora_fields := {}
var world_color_fields := {}
var color_buttons: Array[Button] = []
const COLOR_PRESETS = {
	"Black":"000000", "Light gray":"b8bfc9", "Orange":"ff8a24", "Blue":"3984ff",
	"Red":"ef4444", "Purple":"9955ef", "Pink":"f472b6", "Green":"43bf70",
	"Yellow":"f7d548", "Cyan":"35d4e4", "Teal":"209e98", "Gray":"8893a3",
	"Navy":"203454", "Brown":"996542", "Cream":"f5e7c6", "Mint":"95e8ba"
}

func _ready() -> void:
	if not OS.has_feature("editor") and not OS.has_feature("dev_maps"):
		get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn")
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	STORAGE.ensure_directory()
	ui = HBoxContainer.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 340
	ui.add_child(scroll)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size.x = 320
	scroll.add_child(panel)
	label(panel,"AFTERBURN / DEV MAP EDITOR")
	button(panel,"Back to menu",func(): ask(func(): get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn")))
	button(panel,"New map",func(): ask(func(): checkpoint(); pieces = DOC.starter(); active_path = ""; selected = -1; refresh()))
	label(panel,"ADD A PIECE (at view center)")
	var grid := GridContainer.new()
	grid.name = "PiecePalette"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	panel.add_child(grid)
	for kind in DOC.TYPES:
		var card := Button.new()
		card.set_script(preload("res://scripts/maps/piece_palette_card.gd"))
		card.configure(kind)
		grid.add_child(card)
		card.pressed.connect(add_piece.bind(kind))
	selection_info = Label.new()
	panel.add_child(selection_info)
	list = ItemList.new()
	list.custom_minimum_size.y = 150
	list.select_mode = ItemList.SELECT_MULTI
	panel.add_child(list)
	list.multi_selected.connect(on_list_selection)
	button(panel,"Duplicate selected",duplicate_selected)
	button(panel,"Delete selected",delete_selected)
	for field in ["X","Y","Z","Width","Height","Depth","Pitch (X)","Yaw (Y)","Roll (Z)"]:
		var row := HBoxContainer.new()
		panel.add_child(row)
		var text := Label.new()
		text.text = field
		text.custom_minimum_size.x = 90
		row.add_child(text)
		var spin := SpinBox.new()
		spin.min_value = -2000 if fields.size() < 3 else (DOC.GRID.STEP if fields.size() < 6 else -36000)
		spin.max_value = 2000 if fields.size() < 6 else 36000
		spin.step = 0.5 if fields.size() < 6 else 15
		spin.allow_greater = false
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spin)
		fields.append(spin)
		spin.value_changed.connect(edit_selected.bind(fields.size()-1))


	campaign_panel = VBoxContainer.new()
	campaign_panel.name = "CampaignSettings"
	panel.add_child(campaign_panel)

	label(campaign_panel, "CAMPAIGN SETTINGS")

	encounter_id_field = settings_spin(
		campaign_panel,
		"Encounter ID",
		1.0,
		500.0,
		1.0
	)

	encounter_id_field.name = "EncounterId"
	encounter_id_field.allow_greater = false
	encounter_id_field.allow_lesser = false
	encounter_id_field.rounded = true

	encounter_id_field.tooltip_text = (
		"Assign this object to a campaign encounter."
	)

	encounter_id_field.value_changed.connect(
		edit_encounter_id
	)

	encounter_info = Label.new()
	encounter_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	campaign_panel.add_child(encounter_info)

	campaign_panel.hide()


	light_panel = VBoxContainer.new()
	panel.add_child(light_panel)
	label(light_panel,"SELECTED LIGHT")
	for config in [["light_energy","Brightness",0.0,64.0,0.1],["light_range","Range",0.1,500.0,0.1],["spot_angle","Cone angle",1.0,89.0,1.0]]:
		var key: String = config[0]
		var spin := settings_spin(light_panel,config[1],config[2],config[3],config[4])
		light_fields[key] = spin
		spin.value_changed.connect(func(value): edit_light_setting(key,value))
	light_shadows = CheckButton.new()
	light_shadows.text = "Cast shadows"
	light_panel.add_child(light_shadows)
	light_shadows.toggled.connect(func(enabled): edit_light_setting("light_shadows",enabled))
	label(panel,"WORLD LIGHTING")
	sky_enabled = CheckButton.new()
	sky_enabled.text = "Skybox background"
	panel.add_child(sky_enabled)
	sky_enabled.toggled.connect(func(enabled): edit_world_setting("sky_enabled",enabled))
	label(panel,"Sky preset")
	sky_presets = OptionButton.new()
	panel.add_child(sky_presets)
	for id in DOC.SKY.PRESETS:
		var preset: Dictionary = DOC.SKY.PRESETS[id]
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(preset.top),Color(preset.horizon)])
		var icon := GradientTexture2D.new()
		icon.width = 32
		icon.height = 20
		icon.fill_to = Vector2(0,1)
		icon.gradient = gradient
		sky_presets.add_icon_item(icon,preset.name)
		sky_presets.set_item_metadata(sky_presets.item_count-1,id)
	sky_presets.item_selected.connect(select_sky_preset)
	button(panel,"Match sun + ambient to sky",match_lighting_to_sky)
	aurora_panel = VBoxContainer.new()
	panel.add_child(aurora_panel)
	label(aurora_panel,"AURORA")
	for config in [["aurora_brightness","Brightness",0.0,5.0,0.1],["aurora_speed","Motion speed",0.0,1.0,0.01],["aurora_height","Curtain height",1.0,100.0,1.0],["aurora_scale","Curtain scale",0.1,3.0,0.05]]:
		var key: String = config[0]
		var spin := settings_spin(aurora_panel,config[1],config[2],config[3],config[4])
		aurora_fields[key] = spin
		spin.value_changed.connect(func(value): edit_world_setting(key,value))
	button(panel,"Select / position world sun",select_world_light)
	for config in [["light_energy","Sun brightness",0.0,64.0,0.1],["ambient_energy","Ambient fill",0.0,8.0,0.1]]:
		var key: String = config[0]
		var spin := settings_spin(panel,config[1],config[2],config[3],config[4])
		world_fields[key] = spin
		spin.value_changed.connect(func(value): edit_world_setting(key,value))
	for config in [["color","Sun color"],["ambient_color","Ambient color"],["background_color","Background"]]:
		var key: String = config[0]
		label(panel,config[1]+" / hex")
		var row := HBoxContainer.new()
		panel.add_child(row)
		var input := LineEdit.new()
		input.custom_minimum_size.x = 200
		input.max_length = 7
		row.add_child(input)
		world_color_fields[key] = input
		if key == "background_color": input.tooltip_text = "Solid background color when Skybox background is off."
		input.text_submitted.connect(func(value): edit_world_color(key,value))
		button(row,"Apply",func(): edit_world_color(key,input.text))
	color_heading = Label.new()
	color_heading.text = "OBJECT COLOR"
	panel.add_child(color_heading)
	var colors := GridContainer.new()
	colors.columns = 4
	colors.add_theme_constant_override("h_separation",4)
	colors.add_theme_constant_override("v_separation",4)
	panel.add_child(colors)
	for color_name in COLOR_PRESETS:
		var swatch := Button.new()
		swatch.text = color_name
		swatch.name = "Color_" + color_name
		swatch.custom_minimum_size = Vector2(75,34)
		swatch.add_theme_font_size_override("font_size",12)
		swatch.tooltip_text = color_name + " / #" + COLOR_PRESETS[color_name]
		var color := Color.html(COLOR_PRESETS[color_name])
		for state in ["normal","hover","pressed","focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = color.lightened(0.12) if state == "hover" else color
			style.border_color = Color("69e1ee") if state == "focus" else color.lightened(0.25)
			style.set_border_width_all(2)
			style.set_corner_radius_all(5)
			swatch.add_theme_stylebox_override(state,style)
		var text_color := Color.BLACK if color.get_luminance() > 0.4 else Color.WHITE
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			swatch.add_theme_color_override(state,text_color)
		colors.add_child(swatch)
		color_buttons.append(swatch)
		swatch.pressed.connect(apply_color.bind(COLOR_PRESETS[color_name]))
	var color_row := HBoxContainer.new()
	panel.add_child(color_row)
	color_hex = LineEdit.new()
	color_hex.placeholder_text = "#RRGGBB"
	color_hex.max_length = 7
	color_hex.custom_minimum_size.x = 200
	color_hex.tooltip_text = "Hex RGB, e.g. #FF8A24. Three-digit hex also works."
	color_row.add_child(color_hex)
	color_hex.text_submitted.connect(apply_color)
	button(color_row,"Apply",func(): apply_color(color_hex.text))
	color_status = Label.new()
	color_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	color_status.custom_minimum_size.x = 300
	panel.add_child(color_status)
	button(panel,"Undo",undo)
	button(panel,"Redo",redo)
	button(panel,"Focus selected",focus_selected)
	label(panel,"VIEW / MOUSE CONTROLS")
	button(panel,"Rotate left",func(): angle -= 15; update_camera())
	button(panel,"Rotate right",func(): angle += 15; update_camera())
	button(panel,"Top view",func(): elevation = 89; update_camera())
	button(panel,"Perspective view",func(): elevation = 45; update_camera())
	button(panel,"Zoom in",func(): distance = maxf(3,distance * 0.8); update_camera())
	button(panel,"Zoom out",func(): distance = minf(500,distance * 1.25); update_camera())
	button(panel,"Center map",func(): target = Vector3.ZERO; update_camera())
	label(panel,"SAVE / LOAD")
	title = LineEdit.new()
	title.placeholder_text = "Map name"
	title.text = "My arena"
	panel.add_child(title)
	button(panel,"Save map (Ctrl+S)",save_map)
	button(panel,"Save map as (Ctrl+Shift+S)",show_save_dialog)
	button(panel,"Open map (Ctrl+O)",show_load_dialog)
	saved = ItemList.new()
	saved.custom_minimum_size.y = 100
	panel.add_child(saved)
	button(panel,"Load selected map",func(): ask(load_map))
	button(panel,"Refresh saved maps",refresh_saved)
	button(panel,"Validate map",validate_map)

	campaign_one_hit_enemies = CheckButton.new()
	campaign_one_hit_enemies.name = "CampaignOneHitEnemies"
	campaign_one_hit_enemies.text = "One-hit enemies (campaign playtest)"
	campaign_one_hit_enemies.tooltip_text = (
		"Any positive hit defeats campaign enemies during campaign playtests."
	)
	panel.add_child(campaign_one_hit_enemies)
	
	button(panel,"PLAYTEST DUEL",playtest)
	button(panel, "PLAYTEST CAMPAIGN", playtest_campaign)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 300
	panel.add_child(message)
	var workspace := VBoxContainer.new()
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.add_child(workspace)
	var files := HBoxContainer.new()
	workspace.add_child(files)
	button(files,"Save  Ctrl+S",save_map)
	button(files,"Save as",show_save_dialog)
	button(files,"Open  Ctrl+O",show_load_dialog)
	button(files,"Undo  Ctrl+Z",undo)
	button(files,"Redo  Ctrl+Shift+Z",redo)
	button(files,"Duplicate  Ctrl+D",duplicate_selected)
	var modes := HBoxContainer.new()
	workspace.add_child(modes)
	object_mode_button = Button.new()
	object_mode_button.text = "OBJECT MODE"
	object_mode_button.toggle_mode = true
	object_mode_button.button_pressed = true
	modes.add_child(object_mode_button)
	object_mode_button.pressed.connect(set_edit_mode.bind(false))
	edit_mode_button = Button.new()
	edit_mode_button.text = "EDIT MODE / Tile colors"
	edit_mode_button.toggle_mode = true
	modes.add_child(edit_mode_button)
	edit_mode_button.pressed.connect(set_edit_mode.bind(true))
	button(modes,"Clear tile selection",func(): selected_tiles.clear(); refresh())
	button(modes,"Intrude cell (I)",intrude_selected_tiles)
	label(workspace,"Edit: click a tile / Shift-click to add or remove / drag to select more / drag cyan arrows to extrude / choose a color to paint")
	var toolbar := HBoxContainer.new()
	workspace.add_child(toolbar)
	for mode in ["Move", "Rotate", "Scale"]:
		button(toolbar, mode, func(): tools.set_mode(mode.to_lower()))
	button(toolbar,"Recalculate normals",recalculate_normals)
	var snap_controls := VBoxContainer.new()
	toolbar.add_child(snap_controls)
	snap_caption = Label.new()
	snap_caption.text = "Snap: 0.5 units"
	snap_controls.add_child(snap_caption)
	snap_slider = HSlider.new()
	snap_slider.min_value = 0
	snap_slider.max_value = 3
	snap_slider.step = 1
	snap_slider.value = 1
	snap_slider.tick_count = 4
	snap_slider.ticks_on_borders = true
	snap_slider.custom_minimum_size.x = 200
	snap_slider.tooltip_text = "Shared Object/Edit snap: Off / 0.5 / 1 / 2 units. Off uses 0.1-unit paint cells and free extrusion. Rotation snaps to 15 degrees when enabled."
	snap_controls.add_child(snap_slider)
	label(snap_controls,"0        0.5        1        2")
	snap_slider.value_changed.connect(func(index): set_snap_step(SNAP_STEPS[int(index)]))
	label(workspace,"Click: select / drag   |   RMB: orbit   |   MMB: pan   |   Wheel: zoom   |   Esc: cancel drag")
	var container := SubViewportContainer.new()
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.stretch = true
	workspace.add_child(container)
	view = SubViewport.new()
	view.size = Vector2i(1000,800)
	view.own_world_3d = true
	container.add_child(view)
	camera = Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(camera)
	camera.current = true
	tools = Control.new()
	tools.set_script(preload("res://scripts/maps/map_editor_mouse.gd"))
	tools.editor = self
	container.add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Continue? Unsaved edits may be lost."
	add_child(confirm)
	confirm.confirmed.connect(func(): pending.call())
	for saving in [true,false]:
		var dialog := FileDialog.new()
		dialog.access = FileDialog.ACCESS_FILESYSTEM
		dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
		dialog.filters = PackedStringArray(["*.json ; Afterburn map"])
		dialog.current_dir = ProjectSettings.globalize_path(STORAGE.writable_directory())
		dialog.title = "Save map as" if saving else "Open map"
		add_child(dialog)
		if saving:
			save_dialog = dialog
			dialog.file_selected.connect(write_map)
		else:
			load_dialog = dialog
			dialog.file_selected.connect(func(path): ask(load_path.bind(path)))
	refresh()
	refresh_saved()
	update_camera()
	message.text = "Click a piece, then drag it or its colored handles. Rotate uses X/Y/Z rings; scale uses local axes. Cyan/orange mark spawns; red marks lethal volumes."

func label(parent: Node, text: String) -> void:
	var node := Label.new()
	node.text = text
	parent.add_child(node)
func button(parent: Node, text: String, action: Callable) -> void:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 34
	parent.add_child(node)
	node.pressed.connect(action)
func ask(action: Callable, text := "Continue? Unsaved edits may be lost.") -> void:
	confirm.dialog_text = text
	pending = action
	confirm.popup_centered()
func checkpoint() -> void:
	undo_stack.append(pieces.duplicate(true))
	if undo_stack.size() > 100: undo_stack.pop_front()
	redo_stack.clear()
func refresh() -> void:
	if is_instance_valid(preview):
		view.remove_child(preview)
		preview.queue_free()
	preview = DOC.build(pieces,true)
	view.add_child(preview)
	if not edit_mode:
		for selected_index in selection_indices():
			var item: Dictionary = pieces[selected_index]
			var highlight := MeshInstance3D.new()
			highlight.name = "SelectionHighlight"
			if not item.get("extensions",[]).is_empty():
				highlight.mesh = DOC.EXTENSIONS.mesh(DOC.TILES.faces(item))
				highlight.scale = Vector3.ONE*1.005
			elif item.type == "ramp":
				highlight.mesh = DOC.ramp_selection_mesh(DOC.vector(item.size))
				# Expand around the prism center, not its corner origin, to avoid z-fighting.
				highlight.scale = Vector3.ONE * 1.005
			else:
				var box := BoxMesh.new()
				box.size = DOC.vector(item.size) + Vector3.ONE * 0.08
				if item.type.begins_with("spawn"): box.size = DOC.PLAYER_REFERENCE.SIZE+Vector3.ONE*0.08
				elif DOC.LIGHTS.is_light(item): box.size = Vector3.ONE*0.6
				highlight.mesh = box
			var center := DOC.visual_center(item)
			var basis := DOC.piece_basis(item)
			highlight.position = DOC.vector(item.position) + basis * (center * (Vector3.ONE-highlight.scale) if item.type == "ramp" or not item.get("extensions",[]).is_empty() else center)
			highlight.basis = basis.scaled(highlight.scale)
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(1,0.85,0.1,0.3)
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			highlight.material_override = material
			preview.add_child(highlight)
			if not item.get("extensions",[]).is_empty():
				for candidate in preview.get_node("Geometry").get_children():
					if candidate.get_meta("piece_index",-1) == selected_index:
						update_boolean_highlight(weakref(highlight),weakref(candidate))
	if edit_mode:
		set_preview_grid(preview)
		show_tile_selection()

	list.clear()

	for i in pieces.size():
		var item: Dictionary = pieces[i]

		var object_name := "%d: %s" % [
			i + 1,
			item.type.capitalize()
		]

		if item.type in DOC.CAMPAIGN_TYPES:
			object_name += " [E%d]" % int(
				item.get("encounter_id", 1)
			)

		list.add_item(object_name)

	if selected >= pieces.size(): selected = pieces.size()-1
	for index in selection_indices(): list.select(index,false)
	update_fields()
	var palette := find_child("PiecePalette", true, false)
	if palette != null:
		for card in palette.get_children(): card.disabled = edit_mode
		for kind in ["spawn1", "spawn2"]:
			var exists := false
			for item in pieces:
				if item.type == kind: exists = true
			palette.get_node("Piece_" + kind).tooltip_text = "Select existing player spawn" if exists else "Add player spawn at the view center"
	if is_instance_valid(tools): tools.queue_redraw()
func update_fields() -> void:
	updating = true
	selection_info.text = "Editing surface cells" if edit_mode else "%d objects selected / Shift-click to add" % selection_indices().size()
	if not edit_mode and selection_indices().size() == 1 and pieces[selected].type in ["spawn1","spawn2"]:
		selection_info.text = "Player reference / fixed gameplay size"
	for index in fields.size():
		var reference := selected >= 0 and DOC.PLAYER_REFERENCE.is_reference(pieces[selected])
		fields[index].editable = selected >= 0 and not edit_mode and not (index in [3,4,5] and (DOC.LIGHTS.is_light(pieces[selected]) or reference))
		if index in [3,4,5]:
			fields[index].step = 0.001 if reference else (tools.snap_step if tools.snapping else 0.1)
			fields[index].min_value = 0.001 if reference else 0.1
	if selected >= 0:
		var item: Dictionary = pieces[selected]
		for i in 3:
			fields[i].value = item.position[i]
			fields[i+3].value = item.size[i]
		var rotation := DOC.rotation_degrees(item)
		for i in 3: fields[i+6].value = rotation[i]


	campaign_panel.visible = can_edit_encounter_id()

	if campaign_panel.visible:
		var campaign_item: Dictionary = pieces[selected]
		var encounter_id := int(
			campaign_item.get("encounter_id", 1)
		)

		encounter_id_field.set_value_no_signal(
			encounter_id
		)

		if campaign_item.type == "encounter_trigger":
			encounter_info.text = (
				"Activates Encounter %d." % encounter_id
			)
		else:
			encounter_info.text = (
				"Enemy belongs to Encounter %d." % encounter_id
			)

	light_panel.visible = selected >= 0 and DOC.LIGHTS.is_light(pieces[selected]) and not edit_mode
	if light_panel.visible:
		var item: Dictionary = pieces[selected]
		for key in light_fields:
			var control: SpinBox = light_fields[key]
			control.value = item.get(key,1.5 if key == "light_energy" else (10.0 if key == "light_range" else 40.0))
			control.get_parent().visible = key == "light_energy" or (key == "light_range" and item.type != "world_light") or (key == "spot_angle" and item.type == "spot_light")
		light_shadows.set_pressed_no_signal(item.get("light_shadows",false))
	var world := current_world_settings()
	var defaults := DOC.LIGHTS.default_world()
	sky_enabled.set_pressed_no_signal(world.get("sky_enabled",true))
	var preset_id: String = world.get("sky_preset","blue_day")
	for index in sky_presets.item_count:
		if sky_presets.get_item_metadata(index) == preset_id: sky_presets.select(index)
	aurora_panel.visible = preset_id == "aurora" and world.get("sky_enabled",true)
	var aurora_defaults := {"aurora_brightness":1.7,"aurora_speed":0.12,"aurora_height":42.0,"aurora_scale":0.8}
	for key in aurora_fields: aurora_fields[key].value = world.get(key,aurora_defaults[key])
	for key in world_fields: world_fields[key].value = world.get(key,defaults[key])
	for key in world_color_fields: world_color_fields[key].text = "#"+str(world.get(key,defaults[key])).trim_prefix("#").to_upper()
	color_heading.text = "TILE COLOR" if edit_mode else ("LIGHT COLOR" if light_panel.visible else "OBJECT COLOR")
	color_hex.editable = selected >= 0
	for swatch in color_buttons: swatch.disabled = selected < 0
	color_hex.text = "#" + DOC.piece_color(pieces[selected]).to_html(false).to_upper() if selected >= 0 else ""
	color_status.text = ("%d tiles selected. Choose a color to paint." % selected_tiles.size()) if edit_mode else ("Choose a preset or enter hex and press Apply." if selected >= 0 else "Select an object to color it.")
	updating = false
func apply_color(value: String) -> void:
	if selected < 0:
		color_status.text = "Select an object first."
		return
	var hex := value.strip_edges()
	if not DOC.valid_hex(hex):
		color_status.text = "Use #RRGGBB or #RGB, e.g. #FF8A24."
		return
	var normalized := Color.html(hex).to_html(false)
	if edit_mode:
		paint_selected_tiles(normalized)
		return
	var indices := selection_indices()
	var needs_change := false
	for index in indices:
		if DOC.piece_color(pieces[index]).to_html(false) != normalized: needs_change = true
	if not needs_change:
		color_hex.text = "#" + normalized.to_upper()
		return
	checkpoint()
	for index in indices: pieces[index].color = normalized
	refresh()
func edit_selected(value: float, index: int) -> void:
	if updating or selected < 0 or edit_mode: return
	if index in [3,4,5] and DOC.PLAYER_REFERENCE.is_reference(pieces[selected]):
		message.text = "Player reference size is fixed. Scale the world instead."
		return
	var field: String = "position" if index < 3 else ("size" if index < 6 else ["pitch","yaw","roll"][index-6])
	if field == "size" and tools.snapping:
		value = maxf(tools.snap_step,snappedf(value,tools.snap_step))
	elif field == "position" and tools.snapping:
		value = snappedf(value,tools.snap_step)
	var old: float = pieces[selected][field][index % 3] if index < 6 else pieces[selected].get(field,0.0)
	if is_equal_approx(old,value):
		update_fields()
		return
	var originals := selection_snapshot()
	var primary: Dictionary = pieces[selected].duplicate(true)
	if index < 6: primary[field][index % 3] = value
	else: primary[field] = value
	var updates := group_transform(originals,primary,selection_center(),"move" if index < 3 else ("scale" if index < 6 else "rotate")) if originals.size() > 1 else {selected:primary}
	checkpoint()
	for selected_index in updates: pieces[selected_index] = updates[selected_index]
	refresh()
func set_snapping(enabled: bool) -> void:
	set_snap_step(0.5 if enabled else 0.0)
func set_snap_step(spacing: float) -> void:
	var index := SNAP_STEPS.find(spacing)
	if index < 0: return
	tools.finish_drag()
	tools.snap_step = spacing
	snap_slider.set_value_no_signal(index)
	snap_caption.text = "Snap: Off" if spacing == 0.0 else "Snap: %s units" % spacing
	# Changing the slider does not change existing objects or add undo entries.
	updating = true
	for field_index in 6:
		fields[field_index].step = spacing if spacing > 0 else 0.1
		if field_index >= 3: fields[field_index].min_value = 0.1
	if edit_mode:
		selected_tiles.clear()
		refresh()
	else: update_fields()
func add_piece(kind: String) -> void:
	if edit_mode: return
	if kind in ["spawn1", "spawn2", "world_light"]:
		for i in pieces.size():
			if pieces[i].type == kind:
				selected = i
				selected_objects.assign([i])
				refresh()
				focus_selected()
				message.text = "Selected the existing world sun." if kind == "world_light" else "This player already has a spawn. Move the selected spawn to reposition it."
				return
	checkpoint()

	var sizes := {
		"cube": Vector3(2, 2, 2),
		"floor": Vector3(20, 1, 20),
		"wall": Vector3(10, 8, 1),
		"cover": Vector3(3, 3, 2),
		"platform": Vector3(6, 1, 6),
		"ramp": Vector3(6, 3, 4),
		"kill_zone": Vector3(100, 4, 100),
		"pursuer_spawn": Vector3(1, 2.1, 1),
		"gunner_spawn": Vector3(1, 2.1, 1),
		"encounter_trigger": Vector3(6, 3, 9)
	}

	var dimensions: Vector3 = sizes.get(kind,Vector3.ONE)
	var position := target.snapped(Vector3.ONE * tools.snap_step) if tools.snapping else target
	# Boxes are centered on their origin: put their base on the placement plane.
	# Ramps and spawn markers already have their base at local y=0.
	if kind in ["cube","wall","cover","platform","encounter_trigger"]:
		position.y += dimensions.y * 0.5
	if kind in ["point_light","spot_light"]: position.y += 2.0
	pieces.append(DOC.piece(kind,position,dimensions))
	selected = pieces.size()-1
	selected_objects.assign([selected])
	refresh()
func duplicate_selected() -> void:
	if edit_mode: return
	var eligible: Array[int] = []
	for index in selection_indices():
		if not pieces[index].type in ["spawn1","spawn2","world_light"]: eligible.append(index)
	if eligible.is_empty():
		message.text = "Player spawns and the world sun are unique and cannot be duplicated."
		return
	checkpoint()
	selected_objects.clear()
	for index in eligible:
		var copy: Dictionary = pieces[index].duplicate(true)
		copy.position[0] += 2
		pieces.append(copy)
		selected_objects.append(pieces.size()-1)
	selected = selected_objects.back()
	refresh()
func delete_selected() -> void:
	if edit_mode:
		if selected >= 0: paint_selected_tiles(DOC.piece_color(pieces[selected]).to_html(false),true)
		return
	var indices := selection_indices()
	if indices.is_empty(): return
	checkpoint()
	indices.sort()
	indices.reverse()
	for index in indices: pieces.remove_at(index)
	selected_objects.clear()
	selected = mini(selected,pieces.size()-1)
	refresh()
func undo() -> void:
	if undo_stack.is_empty(): return
	selected_tiles.clear()
	selected_objects.clear()
	redo_stack.append(pieces.duplicate(true))
	pieces = undo_stack.pop_back()
	refresh()
func redo() -> void:
	if redo_stack.is_empty(): return
	selected_tiles.clear()
	selected_objects.clear()
	undo_stack.append(pieces.duplicate(true))
	pieces = redo_stack.pop_back()
	refresh()
func update_camera() -> void:
	var yaw := deg_to_rad(angle)
	var pitch := deg_to_rad(elevation)
	camera.position = target + Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*distance
	camera.look_at(target)
	if is_instance_valid(tools): tools.queue_redraw()
func focus_selected() -> void:
	if selected < 0: return
	target = selection_center()
	update_camera()
func map_path() -> String:
	var clean := title.text.strip_edges().validate_filename()
	return STORAGE.writable_directory().path_join(clean + ".json") if not clean.is_empty() else ""
func save_map() -> void:
	var path := map_path()
	if path.is_empty(): message.text = "Enter a map name."; return
	if path == active_path:
		write_map(path)
	elif FileAccess.file_exists(path):
		ask(write_map.bind(path), "Replace the saved map with this name?")
	else: write_map(path)
func write_map(path: String) -> void:
	path = ProjectSettings.localize_path(path)
	STORAGE.ensure_directory()
	var contents := JSON.stringify({"version":1,"pieces":pieces},"\t")
	if contents.to_utf8_buffer().size() > 16000000:
		message.text = "Map is too large to save. Reduce painted tiles or geometry."
		return
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: message.text = "Could not save map."; return
	file.store_string(contents)
	var error := file.get_error()
	file.close()
	if error != OK:
		message.text = "Could not finish saving map."
		return
	active_path = path
	title.text = path.get_file().get_basename()
	message.text = "Saved: " + path
	refresh_saved()
func refresh_saved() -> void:
	saved.clear()
	for path in STORAGE.list_maps():
		saved.add_item(path.get_file())
		saved.set_item_metadata(saved.item_count-1,path)
func load_map() -> void:
	var selection := saved.get_selected_items()
	if selection.is_empty(): message.text = "Select a saved map first."; return
	var path: String = saved.get_item_metadata(selection[0])
	load_path(path)
func load_path(path: String) -> void:
	if not FileAccess.file_exists(path): message.text = "Map file is missing."; return
	if FileAccess.get_file_as_bytes(path).size() > 16000000: message.text = "Map file is too large."; return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("version") != 1 or not DOC.valid(data.get("pieces")):
		message.text = "Invalid or unsupported map file."; return
	checkpoint()
	selected_tiles.clear()
	selected_objects.clear()
	pieces = DOC.normalize_player_references(data.pieces)
	selected = -1
	active_path = path
	title.text = path.get_file().get_basename()
	refresh()
	message.text = "Loaded " + path.get_file()
func validate_map() -> bool:
	var issues := DOC.issues(pieces)
	message.text = "Structure passed. Playtest spawn clearance and routes." if issues.is_empty() else "\n".join(issues)
	return issues.is_empty()

func playtest() -> void:
	if is_instance_valid(live):
		return

	if not validate_map():
		return

	var duel_map = DOC.build(pieces)

	if duel_map == null:
		message.text = "Could not create duel playtest."
		return

	_begin_playtest(duel_map)



func _begin_playtest(
	playable_map: Node3D,
	show_return_button: bool = true
) -> void:
	ui.hide()

	mouse_filter = Control.MOUSE_FILTER_IGNORE

	view.render_target_update_mode = (
		SubViewport.UPDATE_DISABLED
	)

	live = playable_map
	add_child(live)

	if not show_return_button:
		return

	return_layer = CanvasLayer.new()
	return_layer.layer = 3000
	return_layer.process_mode = Node.PROCESS_MODE_ALWAYS

	add_child(return_layer)

	var back := Button.new()

	back.text = "STOP PLAYTEST / Return to map editor"
	back.position = Vector2(400, 12)
	back.custom_minimum_size = Vector2(360, 44)

	return_layer.add_child(back)

	back.pressed.connect(stop_playtest)




func stop_playtest() -> void:
	get_tree().paused = false

	if is_instance_valid(live):
		remove_child(live)
		live.queue_free()

	live = null

	if is_instance_valid(return_layer):
		return_layer.queue_free()

	return_layer = null

	campaign_playtest_snapshot.clear()

	ui.show()

	mouse_filter = Control.MOUSE_FILTER_STOP

	view.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS
	)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func show_save_dialog() -> void:
	save_dialog.current_file = title.text.strip_edges().validate_filename() + ".json"
	save_dialog.popup_centered_ratio(0.7)
func show_load_dialog() -> void:
	load_dialog.invalidate()
	load_dialog.popup_centered_ratio(0.7)
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if not is_instance_valid(ui) or not ui.visible: return
	if confirm.visible or save_dialog.visible or load_dialog.visible: return
	if not tools.gesture.is_empty(): return
	var modifier: bool = event.ctrl_pressed or event.meta_pressed
	var key: int = event.keycode
	if modifier and key == KEY_S:
		if event.shift_pressed: show_save_dialog()
		else: save_map()
	elif modifier and key == KEY_O: show_load_dialog()
	else:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		if modifier and key == KEY_Z:
			if event.shift_pressed: redo()
			else: undo()
		elif modifier and key == KEY_Y: redo()
		elif modifier and key == KEY_D: duplicate_selected()
		elif not modifier and key == KEY_DELETE: delete_selected()
		elif not modifier and key == KEY_F: focus_selected()
		elif not modifier and key == KEY_I and edit_mode: intrude_selected_tiles()
		elif modifier and key == KEY_A and not edit_mode: selected_objects.assign(range(pieces.size())); selected = pieces.size()-1; refresh()
		elif not modifier and key in [KEY_W,KEY_E,KEY_R]:
			tools.set_mode({KEY_W:"move",KEY_E:"rotate",KEY_R:"scale"}[key])
		else: return
	get_viewport().set_input_as_handled()

func set_edit_mode(enabled: bool) -> void:
	tools.finish_drag()
	edit_mode = enabled
	if enabled:
		selected_objects.clear()
	selected_tiles.clear()
	object_mode_button.set_pressed_no_signal(not enabled)
	edit_mode_button.set_pressed_no_signal(enabled)
	refresh()
func set_preview_grid(node: Node) -> void:
	var material: Material
	if node is CSGBox3D or node is CSGPolygon3D or node is CSGMesh3D: material = node.material
	elif node is MeshInstance3D: material = node.material_override
	if material is ShaderMaterial: material.set_shader_parameter("grid_spacing",edit_step)
	for child in node.get_children(): set_preview_grid(child)
func select_surface_tile(point: Vector2, additive := false, toggle := true) -> void:
	var tile := DOC.TILES.pick(pieces,camera.project_ray_origin(point),camera.project_ray_normal(point),edit_step)
	if tile.is_empty():
		if not additive: selected_tiles.clear(); refresh()
		return
	if selected != tile.piece or not additive: selected_tiles.clear()
	selected = tile.piece
	var existing := -1
	for i in selected_tiles.size():
		if selected_tiles[i].key == tile.key: existing = i; break
	if existing < 0: selected_tiles.append(tile)
	elif additive and toggle: selected_tiles.remove_at(existing)
	refresh()
func show_tile_selection() -> void:
	for tile in selected_tiles:
		if tile.piece != selected or selected < 0 or selected >= pieces.size(): continue
		var item: Dictionary = pieces[selected]
		var polygon := DOC.TILES.decode(tile.vertices,DOC.vector(item.size))
		var marker := MeshInstance3D.new()
		marker.name = "SelectedTile"
		var n := DOC.TILES.face_normal(item,int(tile.face))
		marker.mesh = DOC.TILES.mesh(polygon,n*0.004)
		marker.transform = Transform3D(DOC.piece_basis(item),DOC.vector(item.position))
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(1,0.8,0.05,0.6)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		marker.material_override = material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		preview.add_child(marker)
func paint_selected_tiles(color: String, erase := false) -> void:
	if selected_tiles.is_empty():
		color_status.text = "Select one or more surface tiles first."
		return
	var updated: Dictionary = pieces[selected].duplicate(true)
	DOC.TILES.paint(updated,selected_tiles,color,erase)
	if not DOC.TILES.valid(updated.get("tiles",[])):
		color_status.text = "Too many painted patches on this object."
		return
	if updated == pieces[selected]: return
	checkpoint()
	pieces[selected] = updated
	refresh()
	color_status.text = "Painted %d selected tiles." % selected_tiles.size()


func selection_indices() -> Array[int]:
	var result: Array[int] = []
	if selected < 0 or selected >= pieces.size(): return result
	if not selected_objects.has(selected): return [selected]
	for index in selected_objects:
		if index >= 0 and index < pieces.size() and not result.has(index): result.append(index)
	return result
func selection_center() -> Vector3:
	var indices := selection_indices()
	var center := Vector3.ZERO
	for index in indices:
		center += DOC.vector(pieces[index].position)+DOC.piece_basis(pieces[index])*DOC.visual_center(pieces[index])
	return center/maxi(1,indices.size())
func select_object(index: int, additive := false, preserve_group := false) -> void:
	selected_tiles.clear()
	var indices := selection_indices()
	if additive:
		if index >= 0:
			if indices.has(index): indices.erase(index)
			else: indices.append(index)
	elif not preserve_group or not indices.has(index):
		indices.clear()
		if index >= 0: indices.append(index)
	selected_objects = indices
	selected = index if indices.has(index) else (-1 if indices.is_empty() else indices.back())
	refresh()
func on_list_selection(index: int, enabled: bool) -> void:
	selected_tiles.clear()
	selected_objects.assign(list.get_selected_items())
	selected = index if enabled else (-1 if selected_objects.is_empty() else selected_objects.back())
	refresh()
func intrude_selected_tiles() -> void:
	if not edit_mode or selected < 0 or selected_tiles.is_empty():
		message.text = "Select grid cells in Edit mode to remove a block."
		return
	var updated: Dictionary = pieces[selected].duplicate(true)
	if not DOC.TILES.extrude(updated,selected_tiles,-edit_step) or not DOC.valid([updated]):
		message.text = "Could not intrude this selection."
		return
	var caps := DOC.TILES.extrusion_caps(pieces[selected],selected_tiles,-edit_step)
	checkpoint()
	pieces[selected] = updated
	selected_tiles = DOC.TILES.visible_caps(updated,caps)
	refresh()

func selection_snapshot() -> Dictionary:
	var result := {}
	for index in selection_indices(): result[index] = pieces[index].duplicate(true)
	return result
func group_transform(originals: Dictionary, primary: Dictionary, pivot: Vector3, kind: String) -> Dictionary:
	var result := {}
	var reference: Dictionary = originals[selected]
	var position_delta := DOC.vector(primary.position)-DOC.vector(reference.position)
	var rotation_delta := DOC.piece_basis(primary)*DOC.piece_basis(reference).inverse()
	var factors := DOC.vector(primary.size)/DOC.vector(reference.size)
	var reference_basis := DOC.piece_basis(reference)
	for index in originals:
		var old: Dictionary = originals[index]
		var item: Dictionary = old.duplicate(true)
		var center := DOC.vector(old.position)+DOC.piece_basis(old)*DOC.visual_center(old)
		if kind == "move":
			var pos := DOC.vector(old.position)+position_delta
			item.position = [pos.x,pos.y,pos.z]
		elif kind == "rotate":
			var rotation := rotation_delta*DOC.piece_basis(old)
			DOC.set_basis(item,rotation)
			var pos := pivot+rotation_delta*(center-pivot)-rotation*DOC.visual_center(item)
			item.position = [pos.x,pos.y,pos.z]
		else:
			var dimensions := DOC.vector(old.size)*factors
			if DOC.PLAYER_REFERENCE.is_reference(old):
				dimensions = DOC.PLAYER_REFERENCE.SIZE
			else:
				for axis in 3:
					if tools.snapping: dimensions[axis] = snappedf(dimensions[axis],tools.snap_step)
					dimensions[axis] = clampf(dimensions[axis],tools.snap_step if tools.snapping else 0.1,2000)
			item.size = [dimensions.x,dimensions.y,dimensions.z]
			var new_center := pivot+reference_basis*((reference_basis.inverse()*(center-pivot))*factors)
			var pos := new_center-DOC.piece_basis(item)*DOC.visual_center(item)
			item.position = [pos.x,pos.y,pos.z]
		result[index] = item
	return result

func update_boolean_highlight(highlight_ref: WeakRef, source_ref: WeakRef) -> void:
	await get_tree().process_frame
	var highlight = highlight_ref.get_ref()
	var source = source_ref.get_ref()
	if not is_instance_valid(highlight) or not is_instance_valid(source) or not source.is_inside_tree(): return
	var meshes: Array = source.get_meshes()
	if meshes.size() < 2:
		highlight.hide()
		return
	highlight.mesh = meshes[1]
	var center: Vector3 = meshes[1].get_aabb().get_center()
	highlight.position = source.position+source.basis*(center*-0.005)
	highlight.basis = source.basis.scaled(Vector3.ONE*1.005)

func find_preview_piece(root: Node3D, index: int) -> Node3D:
	for container in [root.get_node("Geometry"),root.get_node("Spawns"),root]:
		for child in container.get_children():
			if child.get_meta("piece_index",-1) == index: return child as Node3D
	return null
func recalculate_normals() -> void:
	tools.finish_drag()
	var count := 0
	for index in selection_indices():
		var old := find_preview_piece(preview,index)
		if old == null: continue
		# Mesh normals are derived from saved shape polygons, not stored separately.
		# Rebuild only the selected piece, including its CSG cuts and paint patches.
		var temporary := DOC.build([pieces[index]],true)
		var replacement := find_preview_piece(temporary,0)
		if replacement == null:
			temporary.free()
			continue
		replacement.get_parent().remove_child(replacement)
		temporary.free()
		var parent := old.get_parent()
		parent.remove_child(old)
		old.queue_free()
		replacement.set_meta("piece_index",index)
		parent.add_child(replacement)
		if edit_mode: set_preview_grid(replacement)
		count += 1
	message.text = "Recalculated normals for %d selected objects." % count if count > 0 else "Select objects first to recalculate their normals."

func settings_spin(parent: Node, title_text: String, minimum: float, maximum: float, increment: float) -> SpinBox:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var caption := Label.new()
	caption.text = title_text
	caption.custom_minimum_size.x = 110
	row.add_child(caption)
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = increment
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spin)
	return spin
func world_index() -> int:
	for index in pieces.size():
		if pieces[index].type == "world_light": return index
	return -1
func current_world_settings() -> Dictionary:
	var index := world_index()
	return pieces[index] if index >= 0 else DOC.LIGHTS.default_world()
func select_world_light() -> void:
	if edit_mode: set_edit_mode(false)
	var index := world_index()
	if index < 0:
		checkpoint()
		pieces.append(DOC.LIGHTS.default_world())
		index = pieces.size()-1
	select_object(index)
	focus_selected()
func edit_world_setting(key: String, value: Variant) -> void:
	edit_world_changes({key:value})
func edit_world_changes(changes: Dictionary) -> void:
	if updating: return
	var index := world_index()
	var updated := current_world_settings().duplicate(true)
	for key in changes: updated[key] = changes[key]
	if updated == current_world_settings() or not DOC.valid([updated]): return
	checkpoint()
	if index < 0: pieces.append(updated)
	else: pieces[index] = updated
	refresh()
func select_sky_preset(index: int) -> void:
	if updating: return
	edit_world_changes({"sky_preset":sky_presets.get_item_metadata(index),"sky_enabled":true})
func match_lighting_to_sky() -> void:
	var id: String = current_world_settings().get("sky_preset","blue_day")
	var preset: Dictionary = DOC.SKY.PRESETS[id]
	edit_world_changes({"pitch":preset.sun[0],"yaw":preset.sun[1],"roll":0.0,"color":preset.light,"light_energy":preset.energy,"ambient_color":preset.ambient,"ambient_energy":preset.fill})
func edit_world_color(key: String, value: String) -> void:
	if not DOC.valid_hex(value.strip_edges()):
		message.text = "Use #RRGGBB or #RGB for lighting colors."
		return
	edit_world_setting(key,Color.html(value.strip_edges()).to_html(false))
func edit_light_setting(key: String, value: Variant) -> void:
	if updating or edit_mode: return
	var indices: Array[int] = []
	for index in selection_indices():
		if DOC.LIGHTS.is_light(pieces[index]) and pieces[index].get(key) != value: indices.append(index)
	if indices.is_empty(): return
	checkpoint()
	for index in indices: pieces[index][key] = value
	refresh()


func can_edit_encounter_id() -> bool:
	if edit_mode:
		return false

	if selected < 0 or selected >= pieces.size():
		return false

	if selection_indices().size() != 1:
		return false

	return pieces[selected].type in DOC.CAMPAIGN_TYPES


func edit_encounter_id(value: float) -> void:
	if updating or not can_edit_encounter_id():
		return

	if not DOC.valid_encounter_id(value):
		message.text = "Encounter ID must be a whole number from 1 to 500."
		update_fields()
		return

	var encounter_id := int(value)
	var old_id := int(
		pieces[selected].get("encounter_id", 1)
	)

	if old_id == encounter_id:
		return

	var updated: Dictionary = pieces[selected].duplicate(true)
	updated["encounter_id"] = encounter_id

	if not DOC.valid([updated]):
		message.text = "Invalid campaign object configuration."
		update_fields()
		return

	checkpoint()

	pieces[selected] = updated

	refresh()

	message.text = "Assigned object to Encounter %d." % encounter_id


func validate_campaign_map() -> bool:
	if not DOC.valid(pieces):
		message.text = "Campaign map contains invalid pieces."
		return false

	var has_campaign_objects := false

	for item in pieces:
		if item.type in DOC.CAMPAIGN_TYPES:
			has_campaign_objects = true
			break

	var issues: PackedStringArray

	if has_campaign_objects:
		issues = DOC.campaign_issues(pieces)
	else:
		issues = DOC.issues(pieces, false)

	if not issues.is_empty():
		message.text = "\n".join(issues)
		return false

	message.text = "Campaign validation passed."

	return true



func _make_campaign_playtest() -> Node3D:
	var scene := load(
		CAMPAIGN_PLAYTEST_PATH
	) as PackedScene

	if scene == null:
		return null

	var campaign = scene.instantiate()

	campaign.is_editor_playtest = true

	campaign.playtest_pieces = (
		campaign_playtest_snapshot.duplicate(true)
	)

	campaign.enable_enemies = true
	campaign.debug_one_hit_enemies = campaign_one_hit_enemies.button_pressed

	campaign.playtest_restart_requested.connect(
		_restart_campaign_playtest.bind(campaign),
		CONNECT_DEFERRED
	)

	campaign.playtest_exit_requested.connect(
		_exit_campaign_playtest.bind(campaign),
		CONNECT_DEFERRED
	)

	return campaign




func playtest_campaign() -> void:
	if is_instance_valid(live):
		return

	if not validate_campaign_map():
		return

	campaign_playtest_snapshot = pieces.duplicate(true)

	var campaign := _make_campaign_playtest()

	if campaign == null:
		campaign_playtest_snapshot.clear()

		message.text = "Could not create campaign playtest."
		return

	_begin_playtest(campaign, false)



func _restart_campaign_playtest(
	previous_campaign: Node3D
) -> void:
	if not is_instance_valid(live):
		return

	if live != previous_campaign:
		return

	get_tree().paused = false

	remove_child(live)
	live.queue_free()

	live = null

	var campaign := _make_campaign_playtest()

	if campaign == null:
		stop_playtest()

		message.text = "Could not restart campaign playtest."
		return

	live = campaign

	add_child(live)

	print("Campaign playtest restarted")


func _exit_campaign_playtest(campaign: Node3D) -> void:
	if not is_instance_valid(live):
		return

	if live != campaign:
		return

	stop_playtest()
