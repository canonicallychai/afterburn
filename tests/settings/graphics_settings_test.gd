extends SceneTree

var failures: int = 0
var graphics: Node

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, description: String) -> void:
    if value:
        print("PASS: ", description)
    else:
        push_error(description)
        failures += 1

func run() -> void:
    graphics = root.get_node("GraphicsSettings")
    var original: Dictionary = graphics.values.duplicate()
    var invalid := {"vsync": "wrong", "fps_limit": -1, "window_mode": 77, "resolution": Vector2i(-1, 0), "render_scale": -3.0, "msaa": 99, "volume": -1, "music_volume": 11, "sfx_volume": 99}
    check(graphics.validate(invalid) == graphics.DEFAULTS, "Invalid saved values fall back to safe defaults")
    var candidate: Dictionary = graphics.DEFAULTS.duplicate()
    candidate["vsync"] = false
    candidate["fps_limit"] = 120
    candidate["render_scale"] = 0.7
    candidate["msaa"] = 2
    candidate["show_fps"] = true
    candidate["volume"] = 7
    candidate["music_volume"] = 3
    candidate["sfx_volume"] = 5
    check(graphics.apply_settings(candidate, false) == OK, "Settings apply without writing a file during the test")
    check(not graphics.values["vsync"] and Engine.max_fps == 120, "VSync off and FPS cap are independent saved preferences")
    check(is_equal_approx(root.scaling_3d_scale, 0.7) and root.msaa_3d == 2, "Render scale and anti-aliasing apply to the viewport")
    check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.7) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.3), "Audio levels apply to Master and Music independently")
    check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))), 0.5), "Sound effects has its own independent volume bus")
    check(graphics.fps_label.visible, "FPS counter can be enabled")
    var config := ConfigFile.new()
    for key in candidate:
        config.set_value("graphics", key, candidate[key])
    var roundtrip := ConfigFile.new()
    roundtrip.parse(config.encode_to_text())
    var restored := {}
    for key in candidate:
        restored[key] = roundtrip.get_value("graphics", key)
    check(graphics.validate(restored) == candidate, "All preferences survive configuration serialization")
    paused = true
    graphics.open_menu()
    await process_frame
    check(is_instance_valid(graphics.menu) and graphics.menu.choices.size() == 8, "Graphics menu opens with all eight controls while paused")
    graphics.menu.choices["vsync"].button_pressed = false
    graphics.menu.choices["fps_limit"].select(graphics.FPS_LIMITS.find(60))
    check(not graphics.menu.choices.has("render_scale") and not graphics.menu.choices.has("msaa"), "Legacy menu also removes render scale and anti-aliasing")
    graphics.menu.choices["volume"].select(5)
    graphics.menu.choices["music_volume"].select(0)
    graphics.menu._apply(false)
    check(Engine.max_fps == 60 and graphics.values.volume == 5 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Apply reads menu selections and changes actual engine settings")
    check(graphics.menu.status_label.text.contains("FPS cap 60") and graphics.menu.status_label.text.contains("Volume 5"), "Menu reports actual runtime settings after Apply")
    check(graphics.menu.choices["vsync"].text == "Off", "Disabled VSync toggle clearly says Off")
    var first_menu = graphics.menu
    graphics.open_menu()
    check(graphics.menu == first_menu, "Repeated open requests cannot duplicate the menu")
    graphics.menu._close()
    await process_frame
    check(paused and not is_instance_valid(graphics.menu), "Closing graphics settings preserves the paused training state")
    paused = false
    graphics.apply_settings(original, false)
    print("Graphics settings failures: ", failures)
    quit(0 if failures == 0 else 1)
