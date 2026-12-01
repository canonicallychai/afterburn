extends Control

signal back_requested

var button_factory: Callable
var panel: ColorRect
var content: Control
var account_button: Button
var avatar: TextureRect
var session: Node
var join_button: Button
var lobby_input: LineEdit
var submit_join: Button
var host_button: Button
var joining := false
var _join_leaving := false
var _host_typing: Tween
var _submit_wanted := false
var _join_typing: Tween
var _join_flash: Tween
var _flash_styles: Dictionary = {}
var _flash_colors: Dictionary = {}
var _lobby_rows: VBoxContainer
var code_button: Button
var ready_button: Button
var start_button: Button
var opponent_avatar: TextureRect
var _lobby_mode := false
var _view_busy := false
var _copy_serial := 0
var _label_tweens: Dictionary = {}
var _start_typing: Tween
var _start_wanted := false
var _start_label := "START"
var match_status: Label
const READY_GREEN := Color("52ff83")
const HUD_RED := Color("c42b47")

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel = ColorRect.new()
    panel.name = "CenterPanel"
    panel.color = Color(0, 0, 0, 0.7)
    panel.anchor_left = 0.5
    panel.anchor_right = 0.5
    panel.anchor_bottom = 1.0
    panel.offset_left = -140
    panel.offset_right = 140
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(panel)
    panel.resized.connect(func(): panel.pivot_offset = Vector2(panel.size.x * 0.5, 0))
    panel.pivot_offset = Vector2(140, 0)

    content = Control.new()
    content.name = "Content"
    content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    content.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(content)
    var title := Label.new()
    title.name = "DuelTitle"
    title.text = "DUEL"
    title.anchor_right = 1.0
    title.offset_top = 64
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_override("font", preload("res://assets/fonts/OverusedGrotesk-Medium.otf"))
    title.add_theme_font_size_override("font_size", 144)
    content.add_child(title)

    account_button = Button.new()
    account_button.name = "SteamAccount"
    account_button.set_meta("skip_typing", true)
    account_button.text = "+"
    account_button.anchor_left = 0.5
    account_button.anchor_right = 0.5
    account_button.anchor_top = 0.35
    account_button.anchor_bottom = 0.35
    account_button.offset_left = -281
    account_button.offset_right = -89
    account_button.offset_bottom = 192
    account_button.add_theme_font_override("font", preload("res://assets/fonts/OverusedGrotesk-Medium.otf"))
    account_button.add_theme_font_size_override("font_size", 80)
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        var style := StyleBoxFlat.new()
        style.bg_color = Color.WHITE
        account_button.add_theme_stylebox_override(state, style)
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        account_button.add_theme_color_override(state, Color.BLACK)
    account_button.pressed.connect(connect_steam)
    content.add_child(account_button)
    avatar = TextureRect.new()
    avatar.name = "Avatar"
    avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    avatar.offset_left = 4
    avatar.offset_top = 4
    avatar.offset_right = -4
    avatar.offset_bottom = -4
    avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    account_button.add_child(avatar)

    var opponent := ColorRect.new()
    opponent.name = "EmptyOpponent"
    opponent.color = Color.WHITE
    opponent.anchor_left = 0.5
    opponent.anchor_right = 0.5
    opponent.anchor_top = 0.35
    opponent.anchor_bottom = 0.35
    opponent.offset_left = 89
    opponent.offset_right = 281
    opponent.offset_bottom = 192
    opponent.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.add_child(opponent)
    opponent_avatar = TextureRect.new()
    opponent_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    opponent_avatar.offset_left = 4
    opponent_avatar.offset_top = 4
    opponent_avatar.offset_right = -4
    opponent_avatar.offset_bottom = -4
    opponent_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    opponent_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    opponent_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    opponent.add_child(opponent_avatar)

    var options := VBoxContainer.new()
    options.name = "Options"
    options.anchor_left = 0.5
    options.anchor_right = 0.5
    options.anchor_top = 0.62
    options.anchor_bottom = 0.62
    options.offset_left = -180
    options.offset_right = 180
    options.grow_horizontal = Control.GROW_DIRECTION_BOTH
    options.add_theme_constant_override("separation", 12)
    content.add_child(options)
    for caption in ["HOST", "JOIN"]:
        var button: Button = button_factory.call(caption, 36, false, true)
        button.size_flags_horizontal = Control.SIZE_FILL
        options.add_child(button)
        if caption == "HOST":
            host_button = button
            host_button.custom_minimum_size.y = host_button.get_combined_minimum_size().y
            host_button.pressed.connect(_host_lobby)
        if caption == "JOIN":
            join_button = button
            _build_lobby_input()
            button.pressed.connect(_begin_join_edit)
    submit_join = button_factory.call("JOIN", 36, false, true)
    submit_join.name = "SubmitJoin"
    submit_join.size_flags_horizontal = Control.SIZE_FILL
    submit_join.custom_minimum_size.y = submit_join.get_combined_minimum_size().y
    submit_join.add_theme_color_override("font_disabled_color", Color.WHITE)
    submit_join.pressed.connect(_submit_lobby_code)
    options.add_child(submit_join)
    submit_join.hide()
    _lobby_rows = VBoxContainer.new()
    _lobby_rows.name = "LobbyRows"
    _lobby_rows.add_theme_constant_override("separation", 12)
    options.add_child(_lobby_rows)
    var code_title: Button = button_factory.call("CODE", 36, false, true)
    code_title.name = "CodeTitle"
    code_title.size_flags_horizontal = Control.SIZE_FILL
    _make_passive(code_title)
    _lobby_rows.add_child(code_title)
    code_button = button_factory.call("0000", 36, false, true)
    code_button.name = "CopyCode"
    code_button.size_flags_horizontal = Control.SIZE_FILL
    code_button.pressed.connect(_copy_code)
    _lobby_rows.add_child(code_button)
    ready_button = button_factory.call("READY", 36, false, true)
    ready_button.name = "Ready"
    ready_button.size_flags_horizontal = Control.SIZE_FILL
    ready_button.pressed.connect(func():
        if not _view_busy and get_node("/root/SteamMatch").state == "idle":
            session.toggle_ready()
    )
    _lobby_rows.add_child(ready_button)
    start_button = button_factory.call("START", 36, false, true)
    start_button.name = "Start"
    start_button.set_meta("skip_typing", true)
    start_button.size_flags_horizontal = Control.SIZE_FILL
    start_button.pressed.connect(_start_match)
    _lobby_rows.add_child(start_button)
    start_button.hide()
    _lobby_rows.hide()
    var gap := Control.new()
    gap.custom_minimum_size.y = 12
    gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    options.add_child(gap)
    var back: Button = button_factory.call("BACK", 36, false, true)
    back.size_flags_horizontal = Control.SIZE_FILL
    back.pressed.connect(handle_back)
    options.add_child(back)
    match_status = Label.new()
    match_status.name = "MatchStatus"
    match_status.set_meta("skip_typing", true)
    match_status.anchor_left = 0.5
    match_status.anchor_right = 0.5
    match_status.anchor_top = 1.0
    match_status.anchor_bottom = 1.0
    match_status.offset_left = -370
    match_status.offset_right = 370
    match_status.offset_top = -38
    match_status.offset_bottom = -8
    match_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    match_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    match_status.add_theme_font_override("font", preload("res://assets/fonts/bitpop.otf"))
    match_status.add_theme_font_size_override("font_size", 16)
    content.add_child(match_status)

    session = get_node("/root/SteamSession")
    session.status_changed.connect(refresh_account)
    session.avatar_changed.connect(_avatar_changed)
    session.code_join_failed.connect(_invalid_code)
    refresh_account()

func connect_steam() -> void:
    _end_join_edit()
    session.connect_steam()
    refresh_account()

func _build_lobby_input() -> void:
    lobby_input = LineEdit.new()
    lobby_input.name = "LobbyCode"
    lobby_input.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    lobby_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_input.placeholder_text = "CODE"
    lobby_input.max_length = 4
    lobby_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
    lobby_input.text_changed.connect(_on_lobby_code_changed)
    lobby_input.add_theme_font_override("font", join_button.get_theme_font("font"))
    lobby_input.add_theme_font_size_override("font_size", 36)
    for state in ["normal", "focus", "read_only"]:
        var style := StyleBoxFlat.new()
        style.bg_color = Color.WHITE
        style.content_margin_left = 72
        style.content_margin_right = 72
        style.content_margin_top = 10
        style.content_margin_bottom = 10
        lobby_input.add_theme_stylebox_override(state, style)
    lobby_input.add_theme_color_override("font_color", Color.BLACK)
    lobby_input.add_theme_color_override("caret_color", Color.BLACK)
    lobby_input.add_theme_color_override("font_placeholder_color", Color(0, 0, 0, 0.4))
    lobby_input.gui_input.connect(func(event: InputEvent):
        if event.is_action_pressed("ui_cancel"):
            lobby_input.accept_event()
            _end_join_edit()
    )
    join_button.add_child(lobby_input)
    lobby_input.hide()

func _begin_join_edit() -> void:
    if _join_leaving or _view_busy or _lobby_mode or get_parent().get("_transitioning") == true:
        return
    if not joining:
        joining = true
        _type_host(false)
    join_button.get_node("PixelEdge").force_active = true
    lobby_input.show()
    lobby_input.grab_focus()
    lobby_input.caret_column = lobby_input.text.length()
    _update_submit_join()

func _end_join_edit() -> void:
    if not is_instance_valid(lobby_input) or _join_leaving:
        return
    var returning := joining
    _join_leaving = returning
    lobby_input.hide()
    if returning:
        join_button.hide()
    _update_submit_join()
    join_button.get_node("PixelEdge").force_active = false
    if lobby_input.has_focus():
        lobby_input.release_focus()
    if not returning:
        return
    if is_instance_valid(_join_typing) and _join_typing.is_running():
        await _join_typing.finished
    joining = false
    _type_host(true)
    join_button.text = ""
    join_button.show()
    var returning_join := create_tween()
    join_button.call("set_menu_typing", true)
    returning_join.tween_method(func(count: float):
        join_button.text = "JOIN".left(roundi(count))
    , 0.0, 4.0, 0.14)
    await returning_join.finished
    join_button.call("set_menu_typing", false)
    _join_leaving = false

func handle_back() -> void:
    if _join_leaving or _view_busy:
        return
    if _lobby_mode:
        _copy_serial += 1
        var match_node := get_node("/root/SteamMatch")
        if match_node.state != "idle":
            match_node.stop("Match cancelled.")
        session.leave_lobby()
        return
    if session.busy:
        session.leave_lobby()
    if joining:
        _end_join_edit()
    else:
        back_requested.emit()

func _type_host(appearing: bool) -> void:
    if is_instance_valid(_host_typing):
        _host_typing.kill()
    var start := host_button.text.length() if host_button.visible else 0
    host_button.text = "HOST".left(start)
    host_button.show()
    host_button.call("set_menu_typing", true)
    _host_typing = create_tween()
    _host_typing.tween_method(func(count: float):
        host_button.text = "HOST".left(roundi(count))
    , float(start), 4.0 if appearing else 0.0, randf_range(0.11, 0.18))
    _host_typing.tween_callback(func():
        if joining:
            host_button.hide()
            host_button.text = "HOST"
        host_button.call("set_menu_typing", false)
    )

func _on_lobby_code_changed(value: String) -> void:
    var digits := ""
    var caret := lobby_input.caret_column
    var filtered_caret := 0
    for i in range(value.length()):
        if value[i] >= "0" and value[i] <= "9":
            digits += value[i]
            if i < caret:
                filtered_caret += 1
    if digits != value:
        lobby_input.text = digits
        lobby_input.caret_column = filtered_caret
    _update_submit_join()

func _update_submit_join() -> void:
    if not is_instance_valid(submit_join):
        return
    var wanted := lobby_input.visible and lobby_input.text.length() == 4
    if wanted == _submit_wanted:
        return
    _submit_wanted = wanted
    _reset_join_flash()
    if is_instance_valid(_join_typing):
        _join_typing.kill()
    var start := submit_join.text.length() if submit_join.visible else 0
    submit_join.text = "JOIN".left(start)
    submit_join.show()
    submit_join.call("set_menu_disabled", not wanted)
    submit_join.call("set_menu_typing", true)
    _join_typing = create_tween()
    _join_typing.tween_method(func(count: float):
        submit_join.text = "JOIN".left(roundi(count))
    , float(start), 4.0 if wanted else 0.0, randf_range(0.11, 0.18))
    _join_typing.tween_callback(func():
        submit_join.call("set_menu_disabled", not _submit_wanted)
        submit_join.call("set_menu_typing", false)
        if not _submit_wanted:
            submit_join.hide()
            submit_join.text = "JOIN"
    )

func _submit_lobby_code() -> void:
    if not _submit_wanted or (is_instance_valid(_join_flash) and _join_flash.is_running()):
        return
    session.join_lobby_code(lobby_input.text)

func _invalid_code() -> void:
    if not joining or not _submit_wanted:
        return
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        _flash_styles[state] = submit_join.get_theme_stylebox(state)
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        _flash_colors[state] = submit_join.get_theme_color(state)
    _set_join_flash(true)
    _join_flash = create_tween()
    _join_flash.tween_interval(0.09)
    _join_flash.tween_callback(func(): _set_join_flash(false))
    _join_flash.tween_interval(0.09)
    _join_flash.tween_callback(func(): _set_join_flash(true))
    _join_flash.tween_interval(0.09)
    _join_flash.tween_callback(_reset_join_flash)

func _set_join_flash(red: bool) -> void:
    for state in _flash_styles:
        var style := _flash_styles[state].duplicate() as StyleBoxFlat
        if red:
            style.bg_color = HUD_RED
        submit_join.add_theme_stylebox_override(state, style)
    for state in _flash_colors:
        submit_join.add_theme_color_override(state, Color.WHITE if red else _flash_colors[state])
    var edge := submit_join.get_node("PixelEdge")
    edge.fringe_color = HUD_RED if red else Color.WHITE
    edge.force_active = red

func _reset_join_flash() -> void:
    if is_instance_valid(_join_flash):
        _join_flash.kill()
    if not is_instance_valid(submit_join):
        return
    for state in _flash_styles:
        submit_join.add_theme_stylebox_override(state, _flash_styles[state])
    for state in _flash_colors:
        submit_join.add_theme_color_override(state, _flash_colors[state])
    submit_join.get_node("PixelEdge").fringe_color = Color.WHITE
    submit_join.get_node("PixelEdge").force_active = false
    _flash_styles.clear()
    _flash_colors.clear()

func refresh_account() -> void:
    var connected: bool = session.initialized and session.steam_id > 0
    account_button.text = "" if connected else "+"
    account_button.disabled = connected
    account_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if connected else Control.CURSOR_POINTING_HAND
    account_button.tooltip_text = session.persona_name if connected else session.message
    avatar.texture = session.request_avatar(session.steam_id) if connected else null
    var own_color := READY_GREEN if session.local_ready and session.lobby_id != 0 else Color.WHITE
    for state in ["normal", "hover", "pressed", "disabled", "focus"]:
        account_button.get_theme_stylebox(state).bg_color = own_color
    var other = content.get_node("EmptyOpponent")
    other.color = Color.WHITE
    opponent_avatar.texture = null
    for member in session.members:
        if member.id != session.steam_id:
            opponent_avatar.texture = session.request_avatar(member.id)
            other.color = READY_GREEN if member.ready else Color.WHITE
    if session.lobby_id != 0:
        if not _lobby_mode:
            _enter_lobby()
        else:
            _refresh_lobby()
    elif _lobby_mode and not _view_busy:
        _leave_lobby_view()
    host_button.tooltip_text = session.message
    var match_node := get_node("/root/SteamMatch")
    match_status.text = session.message
    match_status.visible = match_node.state != "idle"
    for keyword in ["failed", "mismatch", "timed out", "differ", "could not", "cancelled", "ended", "host left"]:
        if keyword in session.message.to_lower():
            match_status.show()

func _avatar_changed(id: int) -> void:
    refresh_account()

func _exit_tree() -> void:
    if is_instance_valid(session):
        if session.status_changed.is_connected(refresh_account):
            session.status_changed.disconnect(refresh_account)
        if session.avatar_changed.is_connected(_avatar_changed):
            session.avatar_changed.disconnect(_avatar_changed)
        if session.code_join_failed.is_connected(_invalid_code):
            session.code_join_failed.disconnect(_invalid_code)
        var match_node := get_node_or_null("/root/SteamMatch")
        var loading_arena: bool = match_node != null and is_instance_valid(match_node.arena) and match_node.state in ["loading", "playing"]
        if not loading_arena and match_node != null and match_node.state != "idle":
            match_node.stop("Match cancelled.")
        if not loading_arena and (session.lobby_id != 0 or session.busy):
            session.leave_lobby()

func _make_passive(button: Button) -> void:
    button.call("set_menu_disabled", true)
    button.call("set_menu_interaction", Control.MOUSE_FILTER_IGNORE, Control.FOCUS_NONE)
    button.call("set_menu_disabled_color", Color.WHITE)

func _host_lobby() -> void:
    if _view_busy or session.busy or _lobby_mode:
        return
    if not session.initialized:
        session.connect_steam()
    session.host_lobby()

func _enter_lobby() -> void:
    _lobby_mode = true
    _view_busy = true
    joining = false
    _copy_serial += 1
    if is_instance_valid(_host_typing):
        _host_typing.kill()
    if is_instance_valid(_join_typing):
        _join_typing.kill()
    _reset_join_flash()
    lobby_input.hide()
    join_button.get_node("PixelEdge").force_active = false
    var outgoing: Array[Node] = []
    for button in [host_button, join_button, submit_join]:
        if button.visible:
            outgoing.append(button)
    if not outgoing.is_empty():
        await get_parent()._animate_menu_text(outgoing, false)
    if session.lobby_id == 0:
        _view_busy = false
        _leave_lobby_view()
        return
    content.get_node("Options").anchor_top = 0.56
    content.get_node("Options").anchor_bottom = 0.56
    code_button.text = session.lobby_code
    code_button.set_meta("desired_text", session.lobby_code)
    ready_button.text = "UNREADY" if session.local_ready else "READY"
    ready_button.set_meta("desired_text", ready_button.text)
    _refresh_lobby()
    await get_parent()._animate_menu_text([_lobby_rows], true)
    _view_busy = false
    if session.lobby_id == 0:
        _leave_lobby_view()

func _leave_lobby_view() -> void:
    _view_busy = true
    _copy_serial += 1
    for tween in _label_tweens.values():
        if is_instance_valid(tween):
            tween.kill()
    _label_tweens.clear()
    await get_parent()._animate_menu_text([_lobby_rows], false)
    _lobby_mode = false
    _submit_wanted = false
    submit_join.hide()
    content.get_node("Options").anchor_top = 0.62
    content.get_node("Options").anchor_bottom = 0.62
    host_button.text = "HOST"
    join_button.text = "JOIN"
    await get_parent()._animate_menu_text([host_button, join_button], true)
    _view_busy = false

func _refresh_lobby() -> void:
    var starting: bool = get_node("/root/SteamMatch").state != "idle"
    ready_button.call("set_menu_disabled", starting)
    var ready_text := "UNREADY" if session.local_ready else "READY"
    if ready_button.get_meta("desired_text", ready_button.text) != ready_text:
        _replace_text(ready_button, ready_text)
    var is_host := false
    for member in session.members:
        if member.id == session.steam_id:
            is_host = member.host
    var start_text := "START" if is_host else "WAITING"
    if not is_host:
        _make_passive(start_button)
    else:
        start_button.call("set_menu_disabled", starting)
        start_button.call("set_menu_interaction", Control.MOUSE_FILTER_STOP, Control.FOCUS_ALL)
    var show_start: bool = session.all_ready()
    _animate_start(show_start, start_text)

func _start_match() -> void:
    if _view_busy or not _lobby_mode or not session.all_ready():
        return
    var match_node := get_node("/root/SteamMatch")
    if not match_node.is_host() or match_node.state != "idle":
        return
    match_node.return_scene = "res://scenes/ui/multiplayer_menu.tscn"
    match_node.start_test("res://Afterburn Maps/protoduel.json")

func _animate_start(wanted: bool, value: String) -> void:
    if _start_wanted == wanted and _start_label == value:
        return
    _start_wanted = wanted
    _start_label = value
    if is_instance_valid(_start_typing):
        _start_typing.kill()
    var previous := start_button.text if start_button.visible else ""
    start_button.custom_minimum_size.y = maxf(start_button.size.y, start_button.get_combined_minimum_size().y)
    start_button.show()
    start_button.text = previous
    start_button.call("set_menu_typing", true)
    _start_typing = create_tween()
    if not previous.is_empty():
        _start_typing.tween_method(func(count: float): start_button.text = previous.left(roundi(count)), float(previous.length()), 0.0, 0.1)
    if wanted:
        _start_typing.tween_method(func(count: float): start_button.text = value.left(roundi(count)), 0.0, float(value.length()), 0.12)
    _start_typing.tween_callback(func():
        if not _start_wanted:
            start_button.hide()
            start_button.text = _start_label
        start_button.call("set_menu_typing", false)
    )

func _replace_text(button: Button, value: String) -> void:
    var key := button.get_instance_id()
    if _label_tweens.has(key) and is_instance_valid(_label_tweens[key]):
        _label_tweens[key].kill()
    button.set_meta("desired_text", value)
    button.custom_minimum_size.y = maxf(button.size.y, button.get_combined_minimum_size().y)
    var old_text := button.text
    button.call("set_menu_typing", true)
    var tween := create_tween()
    _label_tweens[key] = tween
    tween.tween_method(func(count: float): button.text = old_text.left(roundi(count)), float(old_text.length()), 0.0, 0.1)
    tween.tween_method(func(count: float): button.text = value.left(roundi(count)), 0.0, float(value.length()), 0.12)
    await tween.finished
    button.call("set_menu_typing", false)

func _copy_code() -> void:
    if _view_busy or not _lobby_mode or session.lobby_code.is_empty():
        return
    DisplayServer.clipboard_set(session.lobby_code)
    _copy_serial += 1
    var serial := _copy_serial
    await _replace_text(code_button, "COPIED")
    await get_tree().create_timer(1.0).timeout
    if serial == _copy_serial and _lobby_mode:
        _replace_text(code_button, session.lobby_code)
