extends SceneTree

class FakeSession:
    extends Node
    signal status_changed
    signal avatar_changed(id: int)
    signal code_join_failed
    var initialized := false
    var steam_id := 0
    var persona_name := "Test Player"
    var message := "Open Steam and retry."
    var attempts := 0
    var picture: Texture2D
    var local_ready := false
    var lobby_id := 0
    var lobby_code := ""
    var busy := false
    var members: Array[Dictionary] = []
    func connect_steam() -> void:
        attempts += 1
        status_changed.emit()
    func request_avatar(_id: int) -> Texture2D:
        return picture
    func join_lobby_code(_code: String) -> void:
        code_join_failed.emit()
    func host_lobby() -> void:
        lobby_id = 900
        lobby_code = "0123"
        members.assign([{"id": steam_id, "host": true, "ready": false}, {"id": 202, "host": false, "ready": false}])
        status_changed.emit()
    func leave_lobby() -> void:
        lobby_id = 0
        local_ready = false
        members.clear()
        status_changed.emit()
    func toggle_ready() -> void:
        local_ready = not local_ready
        for member in members:
            if member.id == steam_id:
                member.ready = local_ready
        status_changed.emit()
    func all_ready() -> bool:
        return members.size() == 2 and members[0].ready and members[1].ready

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
    root.add_child(screen)
    current_scene = screen
    var menu = screen.get_node("Multiplayer")
    menu.session.status_changed.disconnect(menu.refresh_account)
    menu.session.avatar_changed.disconnect(menu._avatar_changed)
    menu.session.code_join_failed.disconnect(menu._invalid_code)
    var fake := FakeSession.new()
    root.add_child(fake)
    menu.session = fake
    fake.status_changed.connect(menu.refresh_account)
    fake.avatar_changed.connect(menu._avatar_changed)
    fake.code_join_failed.connect(menu._invalid_code)
    menu.refresh_account()
    await process_frame
    screen.get_node("Menu/Multiplayer").pressed.emit()
    check(fake.attempts == 1, "Opening multiplayer automatically tries Steam")
    await create_timer(0.5).timeout
    check(menu.visible and menu.panel.scale.x > 0.0 and menu.panel.scale.x < 1.0, "Center panel grows after outgoing transition")
    check(menu.host_button.disabled and menu.host_button.mouse_filter == Control.MOUSE_FILTER_IGNORE and menu.host_button.focus_mode == Control.FOCUS_NONE, "Incoming typing blocks mouse and keyboard interaction")
    await create_timer(0.6).timeout
    check(current_scene == screen and not screen.get_node("Menu").visible, "Multiplayer uses the same screen")
    check(is_equal_approx(menu.panel.scale.x, 1.0), "Panel reaches its final width")
    check(menu.panel.pivot_offset.x == menu.panel.size.x * 0.5, "Panel expands symmetrically from the center")
    check(menu.account_button.text == "+" and menu.avatar.texture == null, "Disconnected account shows a plus on white")
    check(menu.account_button.get_theme_stylebox("normal").bg_color == Color.WHITE, "Account placeholder is white")
    menu.account_button.pressed.emit()
    check(fake.attempts == 2, "Clicking the plus retries Steam")
    var options = menu.get_node("Content/Options")
    for name in ["Host", "Join"]:
        var button = options.get_node(name)
        check(button.alignment == HORIZONTAL_ALIGNMENT_CENTER, "Options have centered text")
        check(button.get_node("PixelEdge").both_sides, "Options fringe both edges")
        var style = button.get_theme_stylebox("hover")
        check(style.content_margin_left == style.content_margin_right, "Hover padding is symmetric")
        if name == "Host":
            check(not button.pressed.get_connections().is_empty(), "HOST is connected to lobby creation")
    menu.join_button.pressed.emit()
    await process_frame
    check(menu.host_button.disabled and menu.host_button.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Typing HOST out blocks hover and clicks")
    check(menu.lobby_input.visible and menu.lobby_input.has_focus(), "JOIN becomes a focused lobby input")
    check(menu.lobby_input.size.is_equal_approx(menu.join_button.size), "Input uses the same button rectangle")
    check(menu.lobby_input.alignment == HORIZONTAL_ALIGNMENT_CENTER, "Lobby code is centered")
    check(menu.lobby_input.placeholder_text == "CODE", "Empty centered input says CODE")
    check(menu.lobby_input.get_theme_font("font") == menu.join_button.get_theme_font("font"), "Lobby input retains the menu font")
    menu.lobby_input.insert_text_at_caret("1234567890")
    menu.lobby_input.text_changed.emit(menu.lobby_input.text)
    check(menu.lobby_input.text == "1234", "Lobby code is limited to four digits")
    check(menu.submit_join.visible and menu.submit_join.disabled, "Complete code starts typing in the JOIN action")
    await create_timer(0.25).timeout
    check(menu.submit_join.text == "JOIN" and not menu.submit_join.disabled, "JOIN becomes actionable after typing")
    check(not menu.host_button.visible, "HOST types out while entering the JOIN screen")
    menu.submit_join.pressed.emit()
    check(menu.submit_join.get_theme_stylebox("normal").bg_color == Color("c42b47"), "Invalid code flashes HUD red immediately")
    check(menu.submit_join.get_theme_color("font_hover_color") == Color.WHITE, "Text remains white during red flash")
    await create_timer(0.1).timeout
    check(menu.submit_join.get_theme_stylebox("normal").bg_color != Color("c42b47"), "First flash clears")
    await create_timer(0.1).timeout
    check(menu.submit_join.get_theme_stylebox("normal").bg_color == Color("c42b47"), "Second red flash occurs")
    await create_timer(0.12).timeout
    check(menu.submit_join.get_theme_stylebox("normal").bg_color != Color("c42b47"), "Flash restores normal styling")
    menu.lobby_input.delete_char_at_caret()
    # Explicit selection works independently of the caret's insertion behavior.
    menu.lobby_input.text = "123"
    menu.lobby_input.text_changed.emit("123")
    check(menu.submit_join.visible and menu.submit_join.disabled, "Incomplete code starts typing JOIN out")
    await create_timer(0.25).timeout
    check(not menu.submit_join.visible, "JOIN hides after typing out")
    menu.lobby_input.text = "1234"
    menu.lobby_input.text_changed.emit("1234")
    await create_timer(0.25).timeout
    check(menu.join_button.get_node("PixelEdge").force_active, "Both pixel edges stay active while editing")
    var escape := InputEventKey.new()
    escape.keycode = KEY_ESCAPE
    escape.pressed = true
    menu.lobby_input.gui_input.emit(escape)
    check(not menu.lobby_input.visible and menu.visible, "Escape closes code entry without leaving multiplayer")
    check(not menu.join_button.visible, "Original JOIN waits while code-entry JOIN types out")
    await create_timer(0.4).timeout
    check(menu.join_button.visible and menu.join_button.text == "JOIN", "Original JOIN types back in after the submit action disappears")
    menu.join_button.pressed.emit()
    check(menu.lobby_input.text == "1234", "Reopening the field preserves the entered code")
    options.get_node("Back").pressed.emit()
    await create_timer(0.4).timeout
    check(not menu.joining and menu.host_button.visible and menu.host_button.text == "HOST", "BACK from JOIN types HOST back in")
    check(not menu.lobby_input.visible and menu.visible and not screen.get_node("Menu").visible, "BACK from JOIN returns to HOST/JOIN without leaving multiplayer")
    fake.initialized = true
    fake.steam_id = 101
    fake.status_changed.emit()
    check(menu.account_button.text.is_empty() and menu.avatar.texture == null, "Connected account with no avatar remains a white square")
    var pixels := Image.create(8, 8, false, Image.FORMAT_RGBA8)
    pixels.fill(Color.RED)
    fake.picture = ImageTexture.create_from_image(pixels)
    fake.avatar_changed.emit(101)
    check(menu.avatar.texture == fake.picture and menu.account_button.disabled, "Steam avatar replaces the local placeholder")
    check(menu.get_node("Content/EmptyOpponent").color == Color.WHITE, "Empty opponent slot remains white")
    # Drop out again to verify stale avatars do not remain visible.
    fake.initialized = false
    fake.status_changed.emit()
    check(menu.avatar.texture == null and menu.account_button.text == "+", "Disconnected state clears the old avatar")
    fake.initialized = true
    fake.status_changed.emit()
    menu.host_button.pressed.emit()
    await create_timer(0.65).timeout
    check(menu._lobby_mode and not menu.host_button.visible and not menu.join_button.visible, "HOST switches to the lobby view")
    check(menu.code_button.text == "0123", "Four-digit lobby code preserves leading zero")
    var code_title = menu.get_node("Content/Options/LobbyRows/CodeTitle")
    check(code_title.disabled and code_title.mouse_filter == Control.MOUSE_FILTER_IGNORE, "CODE heading cannot be clicked or hovered")
    menu.code_button.pressed.emit()
    check(menu.code_button.disabled and menu.code_button.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Copy-feedback typing blocks code-button interaction")
    await create_timer(0.3).timeout
    check(menu.code_button.text == "COPIED", "Copy action types COPIED")
    check(not menu.code_button.disabled, "Code button unlocks once COPIED finishes typing")
    await create_timer(1.3).timeout
    check(menu.code_button.text == "0123", "Copy feedback restores the code")
    menu.code_button.pressed.emit()
    await create_timer(1.6).timeout
    check(menu.code_button.text == "0123", "Code copying is repeatable")
    menu.ready_button.pressed.emit()
    check(menu.ready_button.disabled and menu.ready_button.focus_mode == Control.FOCUS_NONE, "Readiness label cannot be activated while typing")
    await create_timer(0.3).timeout
    check(fake.local_ready and menu.ready_button.text == "UNREADY", "READY toggles and types UNREADY")
    check(menu.account_button.get_theme_stylebox("normal").bg_color == Color("52ff83"), "Ready local player square turns green")
    check(not menu.start_button.visible, "One ready player does not reveal START")
    fake.members[1].ready = true
    fake.status_changed.emit()
    await create_timer(0.3).timeout
    check(menu.start_button.visible and menu.start_button.text == "START" and not menu.start_button.disabled, "Both ready reveals host START")
    check(not menu.start_button.pressed.get_connections().is_empty(), "START connects to the 1v1 flow")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/host_lobby_preview.png")
    fake.members[0].host = false
    fake.members[1].host = true
    fake.status_changed.emit()
    await create_timer(0.3).timeout
    check(menu.start_button.text == "WAITING" and menu.start_button.disabled and menu.start_button.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Client sees passive WAITING instead of START")
    menu.ready_button.pressed.emit()
    await create_timer(0.3).timeout
    check(not fake.local_ready and menu.ready_button.text == "READY", "UNREADY toggles back to READY")
    check(menu.account_button.get_theme_stylebox("normal").bg_color == Color.WHITE, "Unready restores the white square")
    check(not menu.start_button.visible, "Unready removes the start option")
    menu.handle_back()
    await create_timer(0.6).timeout
    check(fake.lobby_id == 0 and not menu._lobby_mode and menu.host_button.visible and menu.join_button.visible, "Lobby BACK leaves Steam and restores HOST/JOIN")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/multiplayer_menu_preview.png")
    await screen.show_main_menu()
    check(screen.get_node("Menu").visible and not menu.visible, "Back restores the main title menu")
    check(is_equal_approx(screen.get_node("LeftPanel").position.x, 0.0), "Main triangle returns to rest")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
