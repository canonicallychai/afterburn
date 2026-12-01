extends Control

const MENU_TRACK = preload("res://assets/music/MAB-502 - It won't come back.mp3")
const MUSIC_PLAYER = preload("res://scripts/audio/crossfade_music.gd")

const MENU_STYLE = preload("res://scripts/ui/menu_style.gd")
const TITLE_FONT = preload("res://assets/fonts/OverusedGrotesk-Medium.otf")
const TRIANGLE_PANEL = preload("res://scripts/ui/title_triangle_panel.gd")
const TESTING_SCENE := "res://scenes/ui/training_select.tscn"
const OPTIONS_VIEW = preload("res://scripts/ui/options_view.gd")
const MULTIPLAYER_MENU = preload("res://scripts/ui/multiplayer_menu.gd")
const LEFT_PADDING := 88.0
const TEXT_INSET := 16.0
const LEVEL_TRIANGLE_REST_X := 360.0
const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")

var menu_music: Node
var level_buttons: Array[Button] = []
var _level_margin: MarginContainer
var _right_panel: Control
var _transitioning := false
var _in_levels := false
var _in_multiplayer := false
var _in_options := false
var _options: Control
var _options_panel: ColorRect
var _multiplayer: Control


func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

    var background := Control.new()
    background.set_script(preload("res://scripts/ui/menu_backdrop.gd"))
    background.name = "MapBackdrop"
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    menu_music = MUSIC_PLAYER.new()
    menu_music.name = "MenuMusic"
    menu_music.stream = MENU_TRACK
    menu_music.volume_db = linear_to_db(0.1)
    add_child(menu_music)
    menu_music.start()

    var left_panel := Control.new()
    left_panel.set_script(TRIANGLE_PANEL)
    left_panel.name = "LeftPanel"
    left_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(left_panel)

    var title := Label.new()
    title.name = "Title"
    title.text = "AFTERBURN"
    title.add_theme_font_override("font", TITLE_FONT)
    title.add_theme_font_size_override("font_size", 160)
    title.add_theme_color_override("font_color", Color.WHITE)
    title.position = Vector2(LEFT_PADDING, 48)
    title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(title)

    var menu := VBoxContainer.new()
    menu.name = "Menu"
    menu.anchor_top = 0.5
    menu.anchor_bottom = 0.5
    menu.offset_left = LEFT_PADDING - TEXT_INSET
    menu.offset_top = -120
    menu.add_theme_constant_override("separation", 10)
    add_child(menu)

    for caption in ["SINGLEPLAYER", "MULTIPLAYER", "OPTIONS", "EXIT"]:
        var button := _make_button(caption, 36)
        button.size_flags_horizontal = Control.SIZE_FILL
        menu.add_child(button)
        if caption == "EXIT":
            button.pressed.connect(func(): get_tree().quit())
        elif caption == "SINGLEPLAYER":
            button.pressed.connect(show_level_select)
        elif caption == "OPTIONS":
            button.pressed.connect(show_options)
        elif caption == "MULTIPLAYER":
            button.pressed.connect(show_multiplayer)

    var testing_margin := MarginContainer.new()
    testing_margin.name = "TestingMargin"
    testing_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    testing_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    testing_margin.add_theme_constant_override("margin_left", int(LEFT_PADDING - TEXT_INSET))
    testing_margin.add_theme_constant_override("margin_bottom", 40)
    add_child(testing_margin)

    var testing := _make_button("TESTING", 24)
    testing.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    testing.size_flags_vertical = Control.SIZE_SHRINK_END
    testing.pressed.connect(func(): get_node("/root/LevelTransition").change_level(TESTING_SCENE))
    testing_margin.add_child(testing)
    _build_level_select()
    _multiplayer = Control.new()
    _multiplayer.set_script(MULTIPLAYER_MENU)
    _multiplayer.button_factory = _make_button
    _multiplayer.name = "Multiplayer"
    _multiplayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_multiplayer)
    _multiplayer.back_requested.connect(show_main_menu)
    _multiplayer.hide()
    _options_panel = ColorRect.new()
    _options_panel.color = Color(0, 0, 0, 0.7)
    _options_panel.anchor_left = 0.5
    _options_panel.anchor_right = 0.5
    _options_panel.anchor_bottom = 1.0
    _options_panel.offset_left = -140
    _options_panel.offset_right = 140
    _options_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_options_panel)
    _options_panel.pivot_offset = Vector2(_options_panel.size.x * 0.5, 0)
    _options_panel.resized.connect(func(): _options_panel.pivot_offset = Vector2(_options_panel.size.x * 0.5, 0))
    _options_panel.hide()
    _options = Control.new()
    _options.set_script(OPTIONS_VIEW)
    _options.name = "Options"
    _options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_options)
    _options.back_requested.connect(show_main_menu)


func _make_button(caption: String, font_size: int, mirrored: bool = false, centered: bool = false) -> Button:
    return MENU_STYLE.make_button(caption, font_size, mirrored, centered)


func _build_level_select() -> void:
    _right_panel = Control.new()
    _right_panel.set_script(TRIANGLE_PANEL)
    _right_panel.inverted = true
    _right_panel.name = "RightPanel"
    _right_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_right_panel)
    move_child(_right_panel, 2)
    _right_panel.hide()

    _level_margin = MarginContainer.new()
    _level_margin.name = "LevelSelect"
    _level_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _level_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _level_margin.add_theme_constant_override("margin_right", int(LEFT_PADDING - TEXT_INSET))
    _level_margin.add_theme_constant_override("margin_bottom", 64)
    add_child(_level_margin)
    var levels := VBoxContainer.new()
    levels.name = "Levels"
    levels.size_flags_horizontal = Control.SIZE_SHRINK_END
    levels.size_flags_vertical = Control.SIZE_SHRINK_END
    levels.add_theme_constant_override("separation", 10)
    _level_margin.add_child(levels)
    for i in range(PROGRESS.level_count()):
        var button := _make_button("LEVEL %d" % (i + 1), 36, true)
        button.name = "Level%dButton" % (i + 1)
        button.size_flags_horizontal = Control.SIZE_FILL
        button.pressed.connect(_launch_level.bind(i))
        button.mouse_entered.connect(_preview_level.bind(i))
        button.focus_entered.connect(_preview_level.bind(i))
        levels.add_child(button)
        level_buttons.append(button)

    var gap := Control.new()
    gap.custom_minimum_size.y = 12
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    levels.add_child(gap)
    var back := _make_button("BACK", 36, true)
    back.size_flags_horizontal = Control.SIZE_FILL
    back.pressed.connect(show_main_menu)
    levels.add_child(back)
    _level_margin.hide()


func _set_main_visible(value: bool) -> void:
    for node_name in ["Title", "Menu", "TestingMargin"]:
        get_node(node_name).visible = value

func _animate_menu_text(roots: Array, appearing: bool) -> void:
    await MENU_STYLE.animate_text(self, roots, appearing)


func _refresh_levels() -> void:
    for i in range(level_buttons.size()):
        var button := level_buttons[i]
        button.call("set_menu_disabled", not PROGRESS.is_unlocked(i))
        button.tooltip_text = "Beat LEVEL %d to unlock" % i if button.disabled else ""
        button.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if button.disabled else Control.CURSOR_POINTING_HAND


func show_level_select(animated: bool = true) -> void:
    if _transitioning or _in_levels or _in_multiplayer or _in_options:
        return
    _in_levels = true
    get_node("MapBackdrop").set_level_select(true)
    _transitioning = true
    if animated:
        _animate_menu_text([get_node("Title"), get_node("Menu"), get_node("TestingMargin")], false)
    else:
        _set_main_visible(false)
    _refresh_levels()
    var left_panel := get_node("LeftPanel") as Control
    if animated:
        var outgoing := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
        outgoing.tween_property(left_panel, "position:x", -size.x, 0.42)
        await outgoing.finished
    left_panel.hide()
    _right_panel.position.x = size.x if animated else LEVEL_TRIANGLE_REST_X
    _right_panel.show()
    if animated:
        var incoming := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
        incoming.tween_property(_right_panel, "position:x", LEVEL_TRIANGLE_REST_X, 0.52)
        _animate_menu_text([_level_margin], true)
        await incoming.finished
    else:
        _level_margin.show()
    _transitioning = false


func show_main_menu() -> void:
    if _transitioning or (not _in_levels and not _in_multiplayer and not _in_options):
        return
    _transitioning = true
    get_node("MapBackdrop").set_level_select(false)
    var from_multiplayer := _in_multiplayer
    if _in_options:
        await _options.exit()
    else:
        _animate_menu_text([_multiplayer.content if from_multiplayer else _level_margin], false)
    var outgoing := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    if _in_options:
        outgoing.tween_property(_options_panel, "scale:x", 0.0, 0.42)
    elif from_multiplayer:
        outgoing.tween_property(_multiplayer.panel, "scale:x", 0.0, 0.42)
    else:
        outgoing.tween_property(_right_panel, "position:x", size.x, 0.42)
    await outgoing.finished
    _right_panel.hide()
    _options_panel.hide()
    _multiplayer.hide()
    var left_panel := get_node("LeftPanel") as Control
    left_panel.position.x = -size.x
    left_panel.show()
    var incoming := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    incoming.tween_property(left_panel, "position:x", 0.0, 0.52)
    _animate_menu_text([get_node("Title"), get_node("Menu"), get_node("TestingMargin")], true)
    await incoming.finished
    _in_levels = false
    _in_options = false
    _in_multiplayer = false
    _transitioning = false


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel") and (_in_levels or _in_multiplayer or _in_options):
        get_viewport().set_input_as_handled()
        if _in_multiplayer:
            _multiplayer.handle_back()
        else:
            show_main_menu()

func show_multiplayer(animated: bool = true) -> void:
    if _transitioning or _in_levels or _in_multiplayer or _in_options:
        return
    _transitioning = true
    _in_multiplayer = true
    get_node("/root/SteamMatch").return_scene = "res://scenes/ui/multiplayer_menu.tscn"
    if not animated:
        _set_main_visible(false)
        get_node("LeftPanel").hide()
        _multiplayer.panel.scale.x = 1.0
        _multiplayer.show()
        _multiplayer.connect_steam()
        _transitioning = false
        return
    _animate_menu_text([get_node("Title"), get_node("Menu"), get_node("TestingMargin")], false)
    _multiplayer.connect_steam()
    var left_panel := get_node("LeftPanel") as Control
    var outgoing := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    outgoing.tween_property(left_panel, "position:x", -size.x, 0.42)
    await outgoing.finished
    left_panel.hide()
    _multiplayer.panel.scale.x = 0.0
    _multiplayer.show()
    var incoming := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    incoming.tween_property(_multiplayer.panel, "scale:x", 1.0, 0.52)
    _animate_menu_text([_multiplayer.content], true)
    await incoming.finished
    _transitioning = false


func _launch_level(index: int) -> void:
    if _transitioning or not _in_levels or not PROGRESS.is_unlocked(index):
        return
    get_node("/root/LevelTransition").change_level(PROGRESS.LEVELS[index]["scene"])


func show_options() -> void:
    if _transitioning or _in_levels or _in_multiplayer or _in_options:
        return
    _transitioning = true
    _in_options = true
    _animate_menu_text([get_node("Title"), get_node("Menu"), get_node("TestingMargin")], false)
    var left_panel := get_node("LeftPanel") as Control
    var outgoing := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    outgoing.tween_property(left_panel, "position:x", -size.x, 0.42)
    await outgoing.finished
    left_panel.hide()
    _options_panel.pivot_offset = Vector2(_options_panel.size.x * 0.5, 0)
    _options_panel.scale.x = 0.0
    _options_panel.show()
    var incoming := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    incoming.tween_property(_options_panel, "scale:x", 1.0, 0.52)
    await _options.enter()
    if incoming.is_running():
        await incoming.finished
    _transitioning = false


func _preview_level(index: int) -> void:
    if not _in_levels or _transitioning or level_buttons[index].typing:
        return
    get_node("MapBackdrop").preview_level(index)
