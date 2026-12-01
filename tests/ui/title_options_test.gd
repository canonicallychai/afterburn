extends SceneTree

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
    change_scene_to_file("res://scenes/ui/title_screen.tscn")
    await scene_changed
    var screen = current_scene
    var graphics := root.get_node("GraphicsSettings")
    var baseline: Dictionary = graphics.values.duplicate()
    check(is_equal_approx(screen._options_panel.pivot_offset.x, screen._options_panel.size.x * 0.5), "Options panel starts with a centered expansion pivot")
    screen.get_node("Menu").get_child(2).pressed.emit()
    await create_timer(1.2).timeout
    check(screen._in_options and screen._options.visible, "Main-menu OPTIONS opens the shared settings screen")
    check(not screen.get_node("Title").visible and not screen.get_node("Menu").visible, "Main menu types out before settings appear")
    check(screen._options.rows.size() == 7 and not screen._options.transitioning, "All seven settings are available")
    screen._options._toggle("vsync")
    await create_timer(0.6).timeout
    check(screen._options.apply_button.visible, "Editing a setting reveals APPLY")
    screen._options.back_button.pressed.emit()
    await create_timer(1.6).timeout
    check(not screen._in_options and not screen._options.visible and screen.get_node("Menu").visible, "BACK restores the main menu")
    check(graphics.values == baseline, "BACK discards unapplied changes")
    await screen.show_options()
    check(screen._options.draft == baseline, "Reopening settings reloads the saved values")
    var escape := InputEventAction.new()
    escape.action = "ui_cancel"
    escape.pressed = true
    screen._unhandled_input(escape)
    await create_timer(1.6).timeout
    check(not screen._in_options and not screen._transitioning, "Escape returns from options")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
