extends Control

## Campaign level select. Every level is listed; a level stays locked until
## the one before it has been beaten.

const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")
const MENU_SCENE := "res://scenes/ui/training_select.tscn"

var level_buttons: Array[Button] = []
var details: Label
var dev_unlock_button: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var background := ColorRect.new()
	background.color = Color("0b1220")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	var heading := Label.new()
	heading.text = "CAMPAIGN / CHOOSE A LEVEL"
	heading.add_theme_font_size_override("font_size", 32)
	content.add_child(heading)

	var hint := Label.new()
	hint.text = "Beat a level to unlock the next one. Clearing a level carries you straight into the next."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)

	var levels := VBoxContainer.new()
	levels.name = "Levels"
	levels.add_theme_constant_override("separation", 12)
	levels.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(levels)

	for i in range(PROGRESS.level_count()):
		var button := Button.new()
		button.name = "Level%dButton" % (i + 1)
		button.custom_minimum_size.y = 68
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 22)
		_apply_card_styles(button)
		levels.add_child(button)
		button.pressed.connect(_launch.bind(i))
		level_buttons.append(button)

	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size.y = 30
	content.add_child(details)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)

	_add_action(actions, "Back", _back)

	# Developers can open every level, or replay the lock flow from scratch.
	if PROGRESS.dev_tools_available():
		dev_unlock_button = _add_action(actions, "", _toggle_dev_unlock)
		dev_unlock_button.name = "DevUnlockButton"
		_add_action(actions, "Reset progress (dev)", _reset_progress)

	refresh()


func refresh() -> void:
	var cleared := PROGRESS.cleared_count()
	var dev_unlocked := PROGRESS.is_dev_unlocked()

	for i in range(level_buttons.size()):
		var button := level_buttons[i]
		var title: String = PROGRESS.LEVELS[i]["title"]

		if PROGRESS.is_cleared(i):
			button.text = "%s   /   CLEARED" % title
			button.disabled = false
		elif dev_unlocked and i > cleared:
			button.text = "%s   /   PLAY (dev unlocked)" % title
			button.disabled = false
		elif PROGRESS.is_unlocked(i):
			button.text = "%s   /   PLAY" % title
			button.disabled = false
		else:
			button.text = "%s   /   LOCKED - beat %s first" % [
				title,
				PROGRESS.LEVELS[i - 1]["title"].capitalize(),
			]
			button.disabled = true

		button.mouse_default_cursor_shape = (
			Control.CURSOR_FORBIDDEN
			if button.disabled
			else Control.CURSOR_POINTING_HAND
		)

	if cleared >= PROGRESS.level_count():
		details.text = "Campaign complete. Replay any level."
	else:
		details.text = "%d of %d levels cleared." % [cleared, PROGRESS.level_count()]

	if dev_unlocked:
		details.text += "  Dev unlock is on: every level is open, saved progress is unchanged."

	if dev_unlock_button != null:
		dev_unlock_button.text = (
			"Relock levels (dev)"
			if dev_unlocked
			else "Unlock all levels (dev)"
		)

	# Focus the furthest level the player can play. Deferred, so the screen may
	# already be gone if a level was opened this frame.
	var focus_index := mini(cleared, level_buttons.size() - 1)
	_focus_later.call_deferred(level_buttons[focus_index])


func _focus_later(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()


func _launch(index: int) -> void:
	if not PROGRESS.is_unlocked(index):
		return

	get_tree().change_scene_to_file(PROGRESS.LEVELS[index]["scene"])


func _back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _reset_progress() -> void:
	PROGRESS.reset()
	refresh()


func _toggle_dev_unlock() -> void:
	PROGRESS.set_dev_unlocked(not PROGRESS.is_dev_unlocked())
	refresh()


func _add_action(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(180, 50)
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _apply_card_styles(button: Button) -> void:
	button.add_theme_stylebox_override(
		"normal",
		_card_style(Color(0.075, 0.1, 0.14), Color(0.22, 0.3, 0.39))
	)
	button.add_theme_stylebox_override(
		"hover",
		_card_style(Color(0.11, 0.16, 0.21), Color(0.3, 0.85, 0.9))
	)
	button.add_theme_stylebox_override(
		"pressed",
		_card_style(Color(0.12, 0.22, 0.27), Color(0.4, 0.95, 1.0))
	)
	button.add_theme_stylebox_override(
		"focus",
		_card_style(Color(0, 0, 0, 0), Color(0.4, 0.9, 0.95))
	)
	button.add_theme_stylebox_override(
		"disabled",
		_card_style(Color(0.05, 0.065, 0.09), Color(0.13, 0.16, 0.2))
	)


func _card_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	return style
