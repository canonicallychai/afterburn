extends CanvasLayer

@onready var graphics: Node = get_node("/root/GraphicsSettings")
@onready var audio: Node = get_node_or_null("/root/AudioManager")

var choices: Dictionary = {}
var audio_choices: Dictionary = {}
## Last saved volumes; sliders preview live and Back restores these.
var saved_audio: Dictionary = {}
var loading_audio: bool = false
var status_label: Label
var previous_focus: Control
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	previous_focus = get_viewport().gui_get_focus_owner()
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if audio != null:
		saved_audio = audio.values.duplicate()
	_build_screen()
	_load_controls(graphics.values)
	if audio != null:
		_load_audio_controls(audio.values)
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
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color(0.4, 0.9, 0.95)
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Display, performance, image quality and audio"
	subtitle.add_theme_font_size_override("font_size", 16)
	content.add_child(subtitle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	_add_section(rows, "Graphics")
	_add_toggle(rows, "vsync", "VSync")
	_add_options(rows, "fps_limit", "FPS limit", ["Unlimited", "30", "60", "90", "120", "144", "165", "180", "240", "360"], graphics.FPS_LIMITS)
	_add_options(rows, "window_mode", "Display mode", ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"], [0, 1, 2])
	var resolution_labels: Array[String] = []
	for resolution in graphics.RESOLUTIONS:
		resolution_labels.append("%d x %d" % [resolution.x, resolution.y])
	_add_options(rows, "resolution", "Window resolution", resolution_labels, graphics.RESOLUTIONS)
	_add_options(rows, "render_scale", "3D render scale", ["50%", "75%", "100%", "125%", "150%"], graphics.RENDER_SCALES)
	_add_options(rows, "msaa", "Anti-aliasing (MSAA)", ["Off", "2x", "4x", "8x"], [0, 1, 2, 3])
	_add_toggle(rows, "show_fps", "Show FPS counter")
	_add_section(rows, "Effects")
	_add_toggle(rows, "screen_shake", "Screen shake")
	if audio != null:
		_add_section(rows, "Audio")
		_add_slider(rows, "master", "Master volume")
		_add_slider(rows, "sfx", "Sound effects")
		_add_slider(rows, "music", "Music")
	var hint := Label.new()
	hint.text = "VSync can limit FPS to your display refresh rate.
Window resolution applies in windowed mode; render scale affects 3D only.
Screen shake covers hit impacts and the slide camera vibration.
Volume changes are heard immediately; Apply saves them."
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
			"Defaults": button.pressed.connect(_load_defaults)
			"Back": button.pressed.connect(_close)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.y = 42
	status_label.text = graphics.runtime_summary()
	status_label.add_theme_font_size_override("font_size", 14)
	content.add_child(status_label)


func _add_section(parent: VBoxContainer, title: String) -> void:
	var heading := Label.new()
	heading.text = title.to_upper()
	heading.add_theme_font_size_override("font_size", 14)
	heading.modulate = Color(0.4, 0.9, 0.95)
	parent.add_child(heading)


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


func _add_slider(parent: VBoxContainer, key: String, title: String) -> void:
	var row := _row(parent, title)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.custom_minimum_size = Vector2(200, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var readout := Label.new()
	readout.custom_minimum_size.x = 56
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(value: float):
		readout.text = "%d%%" % roundi(value)
		_preview_audio())
	row.add_child(slider)
	row.add_child(readout)
	audio_choices[key] = slider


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


func _load_audio_controls(settings: Dictionary) -> void:
	loading_audio = true
	for key in audio_choices:
		var slider: HSlider = audio_choices[key]
		slider.set_value_no_signal(roundf(float(settings[key]) * 100.0))
		slider.value_changed.emit(slider.value) # Refreshes the percentage readout.
	loading_audio = false
	_preview_audio()


func _load_defaults() -> void:
	_load_controls(graphics.DEFAULTS)
	if audio != null:
		_load_audio_controls(audio.DEFAULTS)


func _audio_candidate() -> Dictionary:
	var candidate: Dictionary = {}
	for key in audio_choices:
		candidate[key] = audio_choices[key].value / 100.0
	return candidate


func _preview_audio() -> void:
	if audio != null and not loading_audio and audio_choices.size() == audio.DEFAULTS.size():
		audio.apply_settings(_audio_candidate(), false)


func _apply(save_to_disk: bool = true) -> void:
	var candidate: Dictionary = {}
	for key in choices:
		var control: Control = choices[key]
		if control is CheckButton:
			candidate[key] = control.button_pressed
		elif control is OptionButton:
			candidate[key] = control.get_item_metadata(control.selected)
	var result: Error = graphics.apply_settings(candidate, save_to_disk)
	status_label.text = graphics.runtime_summary()
	if audio != null:
		var audio_result: Error = audio.apply_settings(_audio_candidate(), save_to_disk)
		saved_audio = audio.values.duplicate()
		status_label.text += "\n" + audio.runtime_summary()
		if result == OK:
			result = audio_result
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
	if audio != null:
		audio.apply_settings(saved_audio, false) # Discard unapplied volume previews.
	Input.mouse_mode = previous_mouse_mode
	if is_instance_valid(previous_focus):
		previous_focus.grab_focus()
	graphics.menu = null
	queue_free()
