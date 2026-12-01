extends SceneTree

var failures := 0

class OnlineParent:
    extends Node3D
    func is_online_match() -> bool: return true

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    var world := Node3D.new()
    root.add_child(world)
    current_scene = world
    var menu = load("res://scenes/ui/training_navigation.tscn").instantiate()
    world.add_child(menu)
    check(menu.title is Label and menu.title.text == "PAUSED", "PAUSED is a title label, not a button")
    check(menu.buttons.get_child_count() == 3, "Pause has exactly three options")
    var captions := ["RESUME", "OPTIONS", "LEAVE"]
    for i in range(3):
        var button = menu.buttons.get_child(i)
        check(button.text == captions[i] and button.alignment == HORIZONTAL_ALIGNMENT_CENTER, "Pause option is correctly labeled and centered")
        check(button.get_node("PixelEdge").both_sides, "Pause buttons have pixel fringes on both edges")
    menu.open_pause()
    check(paused and menu.overlay.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Local pause stops gameplay and releases the cursor")
    check(menu.resume_button.disabled, "Pause buttons cannot be clicked while typing in")
    await create_timer(0.5).timeout
    check(is_equal_approx(menu.panel.scale.x, 1.0) and not menu.resume_button.disabled, "Panel expands and buttons unlock")
    check(menu.resume_button.text == "RESUME", "Button captions finish typing")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/pause_menu_preview.png")
    menu.options_button.pressed.emit()
    await create_timer(1.0).timeout
    check(menu.options_view.visible and paused, "OPTIONS opens inline settings while local gameplay stays paused")
    await menu._back_from_options()
    await menu._resume()
    check(not paused and not menu.overlay.visible, "RESUME closes the menu and resumes local play")
    if DisplayServer.get_name() != "headless":
        check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "RESUME captures the cursor")
    world.queue_free()
    await process_frame

    var online := OnlineParent.new()
    root.add_child(online)
    current_scene = online
    var online_menu = load("res://scenes/ui/training_navigation.tscn").instantiate()
    online.add_child(online_menu)
    online_menu.open_pause()
    check(online_menu.online_mode and not paused, "Online pause keeps the match simulation running")
    await create_timer(0.5).timeout
    online_menu.options_button.pressed.emit()
    await create_timer(1.0).timeout
    check(online_menu.options_view.visible and not paused, "Online OPTIONS does not freeze the match")
    await online_menu._back_from_options()
    await online_menu._resume()
    check(not paused and not online_menu.overlay.visible, "Online RESUME closes only the local overlay")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
