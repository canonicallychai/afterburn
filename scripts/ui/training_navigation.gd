extends CanvasLayer

@onready var graphics: Node = get_node("/root/GraphicsSettings")

const SELECT_SCENE := "res://scenes/ui/training_select.tscn"
# Level select screen. The pause menu goes here during the campaign.
const LEVEL_SELECT_SCENE := "res://scenes/ui/campaign_level_select.tscn"

@onready var overlay: Control = $Overlay
@onready var resume_button: Button = %ResumeButton


func _ready() -> void:
	overlay.hide()

	resume_button.pressed.connect(_resume)
	%SelectButton.pressed.connect(_select_training)
	%GraphicsButton.pressed.connect(graphics.open_menu)

	if _find_editor_playtest_campaign() != null:
		%SelectButton.text = "Return to Map Editor"
	elif _find_campaign_level() != null:
		# Campaign wording and routes instead of the training ones.
		$Overlay/Center/Buttons/Title.text = "PAUSED"
		%SelectButton.text = "Level select"

	# Campaign levels can be restarted from the start, skipping checkpoints.
	if _find_campaign_level() != null:
		# Adds a "Restart level" button to the pause menu.
		var restart_button := Button.new()
		restart_button.name = "RestartButton"
		restart_button.text = "Restart level"
		restart_button.custom_minimum_size = resume_button.custom_minimum_size
		restart_button.add_theme_font_size_override("font_size", 22)
		# add_sibling(): puts the new button right after Resume.
		resume_button.add_sibling(restart_button)
		restart_button.pressed.connect(_restart_level)


func _input(event: InputEvent) -> void:
	if is_instance_valid(graphics.menu):
		return

	if event.is_action_pressed("ui_cancel"):
		if overlay.visible:
			_resume()
		else:
			overlay.show()
			get_tree().paused = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			resume_button.grab_focus()

		get_viewport().set_input_as_handled()


func _resume() -> void:
	overlay.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _find_editor_playtest_campaign() -> Node:
	var ancestor: Node = get_parent()

	while ancestor != null:
		if ancestor.has_method("is_campaign_editor_playtest"):
			if ancestor.call("is_campaign_editor_playtest"):
				return ancestor

		ancestor = ancestor.get_parent()

	return null


# Walks up the parent nodes to find the campaign level (the one with restart_from_beginning). Returns null outside the campaign.
func _find_campaign_level() -> Node:
	var ancestor: Node = get_parent()

	while ancestor != null:
		# has_method(): checks if the node has that function.
		if ancestor.has_method("restart_from_beginning"):
			return ancestor

		ancestor = ancestor.get_parent()

	return null


# Restart level button: hide the pause menu and restart from the very start, ignoring checkpoints.
func _restart_level() -> void:
	var campaign := _find_campaign_level()

	if campaign == null:
		return

	overlay.hide()
	# call(): runs a function by its name.
	campaign.call("restart_from_beginning")


func _select_training() -> void:
	var campaign := _find_editor_playtest_campaign()

	if campaign != null:
		campaign.call("request_editor_playtest_exit")
		return

	get_tree().paused = false
	# Campaign goes to level select. Training goes to the main menu.
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE if _find_campaign_level() != null else SELECT_SCENE)
