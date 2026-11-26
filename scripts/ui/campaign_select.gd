extends Control
## Campaign level select. Finishing a level unlocks the next one.
const LEVELS := preload("res://scripts/campaign/campaign_levels.gd")

## Where progress is read from; tests point this at a scratch file.
var progress_path: String = LEVELS.SAVE_PATH
var levels: ItemList
var details: Label
var play: Button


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
	hint.text = "Clear every encounter in a level to unlock the next one."
	content.add_child(hint)
	levels = ItemList.new()
	levels.name = "Levels"
	levels.size_flags_vertical = Control.SIZE_EXPAND_FILL
	levels.add_theme_font_size_override("font_size", 22)
	content.add_child(levels)
	var unlocked := LEVELS.unlocked_count(progress_path)
	for index in LEVELS.count():
		var open := index < unlocked
		levels.add_item(LEVELS.display_name(index) + ("" if open else "   (locked)"))
		levels.set_item_disabled(index, not open)
	levels.item_selected.connect(_selected)
	levels.item_activated.connect(func(_index: int): launch())
	details = Label.new()
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size.y = 60
	content.add_child(details)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	play = _add_button(actions, "PLAY", launch)
	_add_button(actions, "Back", func(): get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn"))
	var latest := unlocked - 1
	levels.select(latest)
	_selected(latest)
	play.grab_focus()


func _add_button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(180, 50)
	parent.add_child(button)
	button.pressed.connect(action)
	return button


func _selected(index: int) -> void:
	var open := LEVELS.is_unlocked(index, progress_path)
	var info := LEVELS.level(index)
	details.text = info["summary"] if open else "Finish %s to unlock this level." % LEVELS.level(index - 1)["title"]
	play.disabled = not open


func launch() -> void:
	var selected := levels.get_selected_items()
	if selected.is_empty() or not LEVELS.is_unlocked(selected[0], progress_path):
		return
	LEVELS.start(get_tree(), selected[0])
