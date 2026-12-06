extends SceneTree

var failures := 0

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func click_arrow(row: Button, direction: int) -> void:
    var arrow: Label = row.left_arrow if direction < 0 else row.right_arrow
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = true
    click.position = row.get_global_transform().affine_inverse() * arrow.get_global_rect().get_center()
    row._gui_input(click)

func run() -> void:
    var graphics = root.get_node("GraphicsSettings")
    var original: Dictionary = graphics.values.duplicate()
    var settings_path: String = graphics.SAVE_PATH
    var had_settings := FileAccess.file_exists(settings_path)
    var old_file := PackedByteArray()
    if had_settings:
        var saved := FileAccess.open(settings_path, FileAccess.READ)
        if saved == null:
            check(false, "Existing graphics settings can be backed up")
            quit(1)
            return
        old_file = saved.get_buffer(saved.get_length())
        saved.close()
    graphics.apply_settings(graphics.DEFAULTS, false)
    var baseline: Dictionary = graphics.values.duplicate()
    var world := Node3D.new()
    root.add_child(world)
    current_scene = world
    var pause = load("res://scenes/ui/training_navigation.tscn").instantiate()
    world.add_child(pause)
    await pause.open_pause()
    await pause._open_options()
    var view = pause.options_view
    check(view.visible and pause._in_options and paused and not pause.title.visible, "OPTIONS replaces PAUSED in the same panel")
    check(view.title is Label and view.title.text == "OPTIONS", "OPTIONS is a centered title")
    check(view.rows.size() == 8 and not view.apply_button.visible, "All eight controls appear without APPLY initially")
    check(view.rows.fps_limit.cycle and view.rows.volume.cycle and view.rows.music_volume.cycle and view.rows.sfx_volume.cycle and view.rows.resolution.cycle, "Cycling controls use separate arrows")
    var fps = view.rows.fps_limit
    var center_click := InputEventMouseButton.new()
    center_click.button_index = MOUSE_BUTTON_LEFT
    center_click.pressed = true
    center_click.position = fps.size * 0.5
    fps._gui_input(center_click)
    check(view.draft.fps_limit == 0, "Clicking a cycle row outside its arrows does not change the value")
    click_arrow(fps, 1)
    check(view.draft.fps_limit == 30 and fps.typing, "Right arrow cycles INF to 30 and locks the row during typing")
    check(fps.prefix_label.visible_characters == -1 and fps.prefix_label.text == "FPS LIMIT: ", "Changing a value leaves its prefix intact")
    await create_timer(0.25).timeout
    click_arrow(fps, -1)
    await create_timer(0.25).timeout
    check(view.draft.fps_limit == 0 and not view.apply_button.visible, "Left arrow wraps back and reverting changes removes APPLY")
    view._toggle("window_mode")
    view._toggle("vsync")
    view._toggle("show_fps")
    check(view.rows.vsync.prefix_label.visible_characters == -1, "Toggle animation affects only ON/OFF")
    await create_timer(0.25).timeout
    check(view.draft.window_mode == 1 and not view.draft.vsync and view.draft.show_fps, "Fullscreen, VSync, and FPS counter have ON/OFF drafts")
    check(graphics.values == baseline, "Editing settings does not apply them immediately")
    check(view.apply_button.visible and not view.apply_button.typing, "APPLY types in when settings differ")
    await pause._back_from_options()
    check(graphics.values == baseline and pause.title.visible and not view.visible, "BACK discards pending settings and restores PAUSED")
    check(FileAccess.file_exists(settings_path) == had_settings and (not had_settings or FileAccess.get_file_as_bytes(settings_path) == old_file), "Discard does not write the settings file")

    await pause._open_options()
    check(not view.rows.has("render_scale") and not view.rows.has("msaa"), "Render scale and anti-aliasing no longer appear")
    click_arrow(view.rows.volume, 1)
    await create_timer(0.25).timeout
    check(view.draft.volume == 0 and view.rows.volume.value_label.text == "0", "Volume wraps from 10 to 0")
    check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "Draft volume does not change sound before APPLY")
    click_arrow(view.rows.volume, -1)
    await create_timer(0.25).timeout
    check(view.draft.volume == 10, "Volume wraps from 0 to 10")
    click_arrow(view.rows.volume, 1)
    click_arrow(view.rows.music_volume, -1)
    click_arrow(view.rows.sfx_volume, 1)
    await create_timer(0.25).timeout
    check(view.draft.sfx_volume == 0, "Sound effects wraps from 10 to 0 independently")
    check(view.draft.music_volume == 9 and view.rows.music_volume.value_label.text == "9", "Music volume cycles independently")
    view._toggle("vsync")
    view._toggle("show_fps")
    click_arrow(view.rows.fps_limit, 1)
    click_arrow(view.rows.resolution, 1)
    await create_timer(0.25).timeout
    check(view.draft.resolution == Vector2i(2560, 1440), "Resolution arrow selects the next resolution")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/options_view_preview.png")
    view._apply()
    await create_timer(0.25).timeout
    check(not graphics.values.vsync and graphics.values.show_fps and Engine.max_fps == 30, "APPLY changes actual engine preferences")
    check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.9) and not view.apply_button.visible, "APPLY mutes zero volume and applies the independent music level")
    check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "APPLY mutes sound effects at zero")
    var config := ConfigFile.new()
    check(config.load(settings_path) == OK and config.get_value("graphics", "fps_limit") == 30 and config.get_value("graphics", "volume") == 0 and config.get_value("graphics", "music_volume") == 9 and config.get_value("graphics", "sfx_volume") == 0, "APPLY persists settings to disk")
    # Later suites must see the same settings they would have seen without this test.
    if had_settings:
        var saved := FileAccess.open(settings_path, FileAccess.WRITE)
        if saved == null:
            check(false, "Original graphics settings can be restored")
        else:
            check(saved.store_buffer(old_file), "Original graphics settings are restored byte for byte")
            saved.close()
    elif FileAccess.file_exists(settings_path):
        check(DirAccess.remove_absolute(settings_path) == OK, "Settings fixture is removed when no settings file existed")
    check(root.content_scale_size == Vector2i(1600, 900) and root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_IGNORE, "Resolution changes keep the stretched canvas instead of clipping")
    await pause._back_from_options()
    await pause._resume()
    graphics.apply_settings(original, false)
    print("Total failures: ", failures)
    quit(1 if failures else 0)
