extends Control

@onready var graphics: Node = get_node("/root/GraphicsSettings")

const MOVEMENT_SCENE := "res://scenes/testing/movement_test.tscn"
const DUEL_SCENE := "res://scenes/ui/duel_map_select.tscn"
const COMBAT_SCENE := "res://scenes/testing/combat_test.tscn"
const CAMPAIGN_SCENE := "res://scenes/ui/campaign_level_select.tscn"

@onready var movement_button: Button = %MovementButton
@onready var combat_button: Button = %CombatButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	movement_button.pressed.connect(
		_open_training.bind(MOVEMENT_SCENE)
	)
	combat_button.pressed.connect(
		_open_training.bind(COMBAT_SCENE)
	)
	%DuelButton.pressed.connect(
		_open_training.bind(DUEL_SCENE)
	)
	%GalleryButton.pressed.connect(
		_open_training.bind(
			"res://scenes/testing/animation_gallery.tscn"
		)
	)

	# Add a single-player campaign button.
	var campaign_button := Button.new()
	campaign_button.name = "CampaignButton"
	campaign_button.text = "CAMPAIGN / SINGLE PLAYER"
	campaign_button.custom_minimum_size.y = 68
	campaign_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	campaign_button.add_theme_font_size_override("font_size", 22)

	$Center/Content.add_child(campaign_button)
	$Center/Content.move_child(
		campaign_button,
		%DuelButton.get_index()
	)

	campaign_button.pressed.connect(
		_open_training.bind(CAMPAIGN_SCENE)
	)

	# Preserve existing menu styling.
	for button in [
		movement_button,
		combat_button,
		%DuelButton,
		%GalleryButton,
		campaign_button
	]:
		button.add_theme_stylebox_override(
			"normal",
			_card_style(
				Color(0.075, 0.1, 0.14),
				Color(0.22, 0.3, 0.39)
			)
		)
		button.add_theme_stylebox_override(
			"hover",
			_card_style(
				Color(0.11, 0.16, 0.21),
				Color(0.3, 0.85, 0.9)
			)
		)
		button.add_theme_stylebox_override(
			"pressed",
			_card_style(
				Color(0.12, 0.22, 0.27),
				Color(0.4, 0.95, 1.0)
			)
		)
		button.add_theme_stylebox_override(
			"focus",
			_card_style(
				Color(0, 0, 0, 0),
				Color(0.4, 0.9, 0.95)
			)
		)

	%GraphicsButton.pressed.connect(graphics.open_menu)

	# Preserve online multiplayer access.
	var online_button := Button.new()
	online_button.name = "OnlineButton"
	online_button.text = "ONLINE 1v1 / STEAM SETUP"
	online_button.custom_minimum_size.y = 44

	$Center/Content.add_child(online_button)
	$Center/Content.move_child(online_button, 4)

	online_button.pressed.connect(
		_open_training.bind(
			"res://scenes/ui/steam_setup.tscn"
		)
	)

	# Preserve development map editor access.
	if OS.has_feature("editor") or OS.has_feature("dev_maps"):
		var editor_button := Button.new()
		editor_button.text = "DEV MAP EDITOR"
		editor_button.custom_minimum_size.y = 44

		$Center/Content.add_child(editor_button)
		$Center/Content.move_child(editor_button, 4)

		editor_button.pressed.connect(
			_open_training.bind(
				"res://scenes/ui/map_editor.tscn"
			)
		)

	var main_menu_button := Button.new()
	main_menu_button.name = "MainMenuButton"
	main_menu_button.text = "MAIN MENU"
	main_menu_button.custom_minimum_size.y = 44
	main_menu_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	$Center/Content.add_child(main_menu_button)
	$Center/Content.move_child(main_menu_button, $Center/Content/Hint.get_index())
	main_menu_button.pressed.connect(
		_open_training.bind("res://scenes/ui/title_screen.tscn")
	)

	movement_button.grab_focus()


func _card_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	return style


func _open_training(scene_path: String) -> void:
	get_node("/root/LevelTransition").change_level(scene_path)
