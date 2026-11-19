extends Control

@onready var graphics: Node = get_node("/root/GraphicsSettings")

const MOVEMENT_SCENE := "res://scenes/testing/movement_test.tscn"
const DUEL_SCENE := "res://scenes/ui/duel_map_select.tscn"
const COMBAT_SCENE := "res://scenes/testing/combat_test.tscn"

@onready var movement_button: Button = %MovementButton
@onready var combat_button: Button = %CombatButton

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    movement_button.pressed.connect(_open_training.bind(MOVEMENT_SCENE))
    combat_button.pressed.connect(_open_training.bind(COMBAT_SCENE))
    %DuelButton.pressed.connect(_open_training.bind(DUEL_SCENE))
    %GalleryButton.pressed.connect(_open_training.bind("res://scenes/testing/animation_gallery.tscn"))
    %FontsButton.pressed.connect(_open_training.bind("res://scenes/ui/font_preview.tscn"))
    for button in [movement_button, combat_button, %DuelButton, %GalleryButton]:
        button.add_theme_stylebox_override("normal", _card_style(Color(0.075, 0.1, 0.14), Color(0.22, 0.3, 0.39)))
        button.add_theme_stylebox_override("hover", _card_style(Color(0.11, 0.16, 0.21), Color(0.3, 0.85, 0.9)))
        button.add_theme_stylebox_override("pressed", _card_style(Color(0.12, 0.22, 0.27), Color(0.4, 0.95, 1.0)))
        button.add_theme_stylebox_override("focus", _card_style(Color(0, 0, 0, 0), Color(0.4, 0.9, 0.95)))
    %GraphicsButton.pressed.connect(graphics.open_menu)
    var online_button := Button.new()
    online_button.name = "OnlineButton"
    online_button.text = "ONLINE 1v1 / STEAM SETUP"
    online_button.custom_minimum_size.y = 44
    $Center/Content.add_child(online_button)
    $Center/Content.move_child(online_button, 4)
    online_button.pressed.connect(_open_training.bind("res://scenes/ui/steam_setup.tscn"))
    if OS.has_feature("editor") or OS.has_feature("dev_maps"):
        var editor_button := Button.new()
        editor_button.text = "DEV MAP EDITOR"
        editor_button.custom_minimum_size.y = 44
        $Center/Content.add_child(editor_button)
        $Center/Content.move_child(editor_button, 4)
        editor_button.pressed.connect(_open_training.bind("res://scenes/ui/map_editor.tscn"))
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
    get_tree().change_scene_to_file(scene_path)
