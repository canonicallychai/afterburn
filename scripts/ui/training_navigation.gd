extends CanvasLayer

const STYLE = preload("res://scripts/ui/menu_style.gd")
const OPTIONS_VIEW = preload("res://scripts/ui/options_view.gd")
const SELECT_SCENE := "res://scenes/ui/training_select.tscn"
const LEVEL_SELECT_SCENE := "res://scenes/ui/campaign_level_select.tscn"

@onready var graphics: Node = get_node("/root/GraphicsSettings")
@onready var overlay: Control = $Overlay
var resume_button: Button
var retry_button: Button
var options_button: Button
var leave_button: Button
var panel: ColorRect
var title: Label
var buttons: VBoxContainer
var online_mode := false
var _transitioning := false
var _was_paused := false
var options_view: Control
var _in_options := false

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    online_mode = get_parent().has_method("is_online_match")
    var center := Control.new()
    center.name = "Center"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.add_child(center)
    panel = ColorRect.new()
    panel.name = "CenterPanel"
    panel.color = Color(0, 0, 0, 0.7)
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.anchor_bottom = 1.0
    panel.offset_left = -140
    panel.offset_right = 140
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    center.add_child(panel)
    panel.pivot_offset = Vector2(140, 0)
    panel.resized.connect(func(): panel.pivot_offset = Vector2(panel.size.x * 0.5, 0))
    title = Label.new()
    title.name = "Title"
    title.text = "PAUSED"
    title.anchor_right = 1.0
    title.offset_top = 64
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_override("font", preload("res://assets/fonts/OverusedGrotesk-Medium.otf"))
    title.add_theme_font_size_override("font_size", 144)
    title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    center.add_child(title)
    buttons = VBoxContainer.new()
    buttons.name = "Buttons"
    buttons.anchor_left = 0.5
    buttons.anchor_right = 0.5
    buttons.anchor_top = 0.5
    buttons.anchor_bottom = 0.5
    buttons.offset_left = -200
    buttons.offset_right = 200
    buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
    buttons.add_theme_constant_override("separation", 12)
    center.add_child(buttons)
    resume_button = _add_button("RESUME", "ResumeButton", _resume)
    if _find_campaign_level() != null:
        retry_button = _add_button("RETRY", "RetryButton", _retry_campaign)
    options_button = _add_button("OPTIONS", "GraphicsButton", _open_options)
    leave_button = _add_button("LEAVE", "SelectButton", _select_training)
    options_view = Control.new()
    options_view.set_script(OPTIONS_VIEW)
    options_view.name = "OptionsView"
    options_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.add_child(options_view)
    options_view.back_requested.connect(_back_from_options)
    overlay.hide()

func _add_button(caption: String, node_name: String, callback: Callable) -> Button:
    var button := STYLE.make_button(caption, 36, false, true)
    button.name = node_name
    button.size_flags_horizontal = Control.SIZE_FILL
    button.pressed.connect(callback)
    buttons.add_child(button)
    button.owner = self
    button.unique_name_in_owner = true
    return button

func _input(event: InputEvent) -> void:
    if is_instance_valid(graphics.menu):
        return
    if event.is_action_pressed("ui_cancel") and not event.is_echo():
        if overlay.visible:
            if _in_options:
                _back_from_options()
            else:
                _resume()
        else:
            open_pause()
        get_viewport().set_input_as_handled()

func open_pause() -> void:
    if _transitioning or overlay.visible:
        return
    _transitioning = true
    _was_paused = get_tree().paused
    if not online_mode:
        get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    overlay.show()
    panel.scale.x = 0.0
    var incoming := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    incoming.tween_property(panel, "scale:x", 1.0, 0.38)
    STYLE.animate_text(self, [title, buttons], true)
    await incoming.finished
    _transitioning = false

func _resume() -> void:
    if _transitioning or not overlay.visible:
        return
    _transitioning = true
    STYLE.animate_text(self, [title, buttons], false)
    var outgoing := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
    outgoing.tween_property(panel, "scale:x", 0.0, 0.38)
    await outgoing.finished
    overlay.hide()
    if not online_mode:
        get_tree().paused = _was_paused
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    _transitioning = false

func _find_editor_playtest_campaign() -> Node:
    var ancestor: Node = get_parent()
    while ancestor != null:
        if ancestor.has_method("is_campaign_editor_playtest") and ancestor.call("is_campaign_editor_playtest"):
            return ancestor
        ancestor = ancestor.get_parent()
    return null

func _open_options() -> void:
    if _transitioning or _in_options:
        return
    _transitioning = true
    _in_options = true
    await STYLE.animate_text(self, [title, buttons], false)
    await options_view.enter()
    _transitioning = false

func _back_from_options() -> void:
    if _transitioning or not _in_options:
        return
    _transitioning = true
    await options_view.exit()
    _in_options = false
    await STYLE.animate_text(self, [title, buttons], true)
    _transitioning = false

func _exit_tree() -> void:
    if not online_mode and is_instance_valid(overlay) and overlay.visible:
        get_tree().paused = _was_paused

func _find_campaign_level() -> Node:
    var ancestor: Node = get_parent()
    while ancestor != null:
        if ancestor.has_method("restart_from_beginning"):
            return ancestor
        ancestor = ancestor.get_parent()
    return null

func _select_training() -> void:
    if _transitioning:
        return
    get_tree().paused = false
    if online_mode:
        get_node("/root/SteamMatch").leave_match()
        return
    var campaign := _find_editor_playtest_campaign()
    if campaign != null:
        campaign.call("request_editor_playtest_exit")
        return
    get_node("/root/LevelTransition").change_level(LEVEL_SELECT_SCENE if _find_campaign_level() != null else SELECT_SCENE)

func _retry_campaign() -> void:
    if _transitioning or _in_options or not overlay.visible:
        return
    var campaign := _find_campaign_level()
    if campaign == null:
        return
    _transitioning = true
    campaign.clear_respawn_checkpoint()
    get_node("/root/Popups").clear()
    var transition := get_node("/root/LevelTransition")
    if campaign.call("is_campaign_editor_playtest"):
        transition.run_action(campaign.restart_from_beginning)
    else:
        # Keep the old level paused until the curtain covers its replacement.
        transition.change_level(campaign.scene_file_path)
