extends CanvasLayer

@onready var graphics: Node = get_node("/root/GraphicsSettings")

var choices: Dictionary = {}
var status_label: Label
var previous_focus: Control
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	previous_focus = get_viewport().gui_get_focus_owner()
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_screen()
	_load_controls(graphics.values)
	choices["vsync"].grab_focus()


func _build_screen() -> void:
	var background := ColorRect.new()
	background.color = Color(0.02, 0.03, 0.05, 0.98)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.065, 0.085, 0.12)
	style.border_color = Color(0.2, 0.3, 0.38)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var title := Label.new()
	title.text = "OPTIONS"
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color(0.4, 0.9, 0.95)
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Display, performance and audio"
	subtitle.add_theme_font_size_override("font_size", 16)
	content.add_child(subtitle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	_add_toggle(rows, "vsync", "VSync")
	var fps_labels: Array[String] = []
	for limit in graphics.FPS_LIMITS:
		fps_labels.append("INF" if limit == 0 else str(limit))
	_add_options(rows, "fps_limit", "FPS limit", fps_labels, graphics.FPS_LIMITS)
	_add_options(rows, "window_mode", "Display mode", ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"], [0, 1, 2])
	var resolution_labels: Array[String] = []
	for resolution in graphics.RESOLUTIONS:
		resolution_labels.append("%d x %d" % [resolution.x, resolution.y])
	_add_options(rows, "resolution", "Window resolution", resolution_labels, graphics.RESOLUTIONS)
	var volume_labels: Array[String] = []
	var volume_values: Array[int] = []
	for level in range(11):
		volume_labels.append(str(level))
		volume_values.append(level)
	_add_options(rows, "volume", "Volume", volume_labels, volume_values)
	_add_options(rows, "music_volume", "Music", volume_labels, volume_values)
	_add_options(rows, "sfx_volume", "Sound effects", volume_labels, volume_values)
	_add_toggle(rows, "show_fps", "Show FPS counter")
	var hint := Label.new()
	hint.text = "VSync can limit FPS to your display refresh rate.
Window resolution applies in windowed mode. Volume controls all audio; Music controls music."
	hint.add_theme_font_size_override("font_size", 14)
	hint.modulate = Color(0.65, 0.73, 0.8)
	content.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	for caption in ["Apply", "Defaults", "Back"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(160, 40)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
		match caption:
			"Apply": button.pressed.connect(_apply)
			"Defaults": button.pressed.connect(_load_controls.bind(graphics.DEFAULTS))
			"Back": button.pressed.connect(_close)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.y = 42
	status_label.text = graphics.runtime_summary()
	status_label.add_theme_font_size_override("font_size", 14)
	content.add_child(status_label)


func _row(parent: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 240
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	parent.add_child(row)
	return row


func _add_toggle(parent: VBoxContainer, key: String, title: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = "Off"
	toggle.toggled.connect(func(enabled: bool): toggle.text = "On" if enabled else "Off")
	toggle.custom_minimum_size.x = 260
	_row(parent, title).add_child(toggle)
	choices[key] = toggle


func _add_options(parent: VBoxContainer, key: String, title: String, labels: Array, values: Array) -> void:
	var option := OptionButton.new()
	option.custom_minimum_size.x = 260
	for index in range(labels.size()):
		option.add_item(labels[index])
		option.set_item_metadata(index, values[index])
	_row(parent, title).add_child(option)
	choices[key] = option


func _load_controls(settings: Dictionary) -> void:
	for key in choices:
		var control: Control = choices[key]
		if control is CheckButton:
			control.button_pressed = settings[key]
		elif control is OptionButton:
			for index in range(control.item_count):
				if control.get_item_metadata(index) == settings[key]:
					control.select(index)
					break


func _apply(save_to_disk: bool = true) -> void:
	var candidate: Dictionary = graphics.values.duplicate()
	for key in choices:
		var control: Control = choices[key]
		if control is CheckButton:
			candidate[key] = control.button_pressed
		elif control is OptionButton:
			candidate[key] = control.get_item_metadata(control.selected)
	var result: Error = graphics.apply_settings(candidate, save_to_disk)
	status_label.text = graphics.runtime_summary()
	if result != OK:
		status_label.text += "\nCould not save: " + error_string(result)
	elif save_to_disk:
		status_label.text += "\nSaved."
	if not graphics.last_display_note.is_empty():
		status_label.text += "\n" + graphics.last_display_note


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Input.mouse_mode = previous_mouse_mode
	if is_instance_valid(previous_focus):
		previous_focus.grab_focus()
	graphics.menu = null
	queue_free()
