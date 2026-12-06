extends SceneTree

const EXPECTED_HOLD_SECONDS := 2.5
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> bool:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)
    return condition

func wait_for_phase(popups: Node, phase: String, timeout_ms: int) -> bool:
    var deadline := Time.get_ticks_msec() + timeout_ms
    while popups.phase != phase and Time.get_ticks_msec() < deadline:
        await process_frame
    return check(popups.phase == phase, "Popup reaches phase " + phase)

func finish() -> void:
    paused = false
    Engine.time_scale = 1.0
    print("Total failures: ", failures)
    quit(1 if failures else 0)

func run() -> void:
    var popups = root.get_node_or_null("Popups")
    if not check(popups != null and is_instance_valid(popups.bar) and is_instance_valid(popups.label), "Popup UI is initialized"):
        finish()
        return
    popups.clear()
    Engine.time_scale = 0.25
    var timing := {}
    var started: Array[String] = []
    var finished: Array[String] = []
    popups.phase_changed.connect(func(phase: String):
        if phase == "holding" and not timing.has("start_usec"):
            timing.start_usec = Time.get_ticks_usec()
            # Use an independent unscaled deadline. The popup observes timer
            # expiry from process_frame, which can occur one frame later.
            create_timer(EXPECTED_HOLD_SECONDS, true, false, true).timeout.connect(func():
                timing.deadline_frame = Engine.get_process_frames()
            )
        elif phase == "closing" and not timing.has("close_frame"):
            timing.close_frame = Engine.get_process_frames()
            timing.close_usec = Time.get_ticks_usec()
    )
    popups.popup_started.connect(func(value: String): started.append(value))
    popups.popup_finished.connect(func(value: String): finished.append(value))
    popups.notify("AREA CLEARED")
    check(popups.phase == "opening" and popups.bar.visible, "Popup opens when requested")
    check(popups.layer > 2100 and popups.process_mode == Node.PROCESS_MODE_ALWAYS, "Popup renders above menus and runs while paused")
    check(popups.bar.mouse_filter == Control.MOUSE_FILTER_IGNORE and popups.label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Popup does not intercept input")
    var edge = load("res://scripts/ui/pixel_button_edge.gd")
    var bar_script = popups.bar.get_script()
    check(bar_script.PIXEL_SIZE == edge.PIXEL_SIZE and bar_script.EDGE_CELLS == edge.FRINGE_CELLS, "Popup fringe matches the options grid and depth")
    if not await wait_for_phase(popups, "holding", 3000):
        finish()
        return
    check(popups.label.text == "AREA CLEARED" and is_equal_approx(popups.bar.fill, 1.0), "Text and center-out fill finish before the hold")
    check(popups.label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and popups.label.get_theme_color("font_color") == Color.BLACK, "Popup text is centered black Bitpop")
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/popup_preview.png")
    popups.notify("SECOND MESSAGE")
    check(started == ["AREA CLEARED"], "Overlapping notifications queue rather than replacing the popup")
    paused = true
    var placeholder := Node.new()
    root.add_child(placeholder)
    current_scene = placeholder
    var replacement := PackedScene.new()
    var replacement_root := Node.new()
    replacement_root.name = "Replacement"
    var packed := replacement.pack(replacement_root)
    replacement_root.free()
    if not check(packed == OK and change_scene_to_packed(replacement) == OK, "Scene replacement starts while paused"):
        finish()
        return
    await scene_changed
    check(current_scene.name == "Replacement" and popups.is_inside_tree() and popups.bar.visible, "Popup survives scene changes")
    if not await wait_for_phase(popups, "closing", 5000):
        finish()
        return
    var close_frame: int = timing.get("close_frame", -1)
    var deadline_frame: int = timing.get("deadline_frame", -1)
    var hold_seconds := float(timing.get("close_usec", 0) - timing.get("start_usec", 0)) / 1000000.0
    print("Measured first hold: %.3f s (%d frames after the unscaled deadline)" % [hold_seconds, close_frame - deadline_frame])
    check(deadline_frame >= 0 and close_frame >= deadline_frame and close_frame <= deadline_frame + 1, "Popup holds for 2.5 unscaled seconds excluding animations")
    var finish_deadline := Time.get_ticks_msec() + 3000
    while finished.is_empty() and Time.get_ticks_msec() < finish_deadline:
        await process_frame
    check(not finished.is_empty() and finished[0] == "AREA CLEARED", "Popup types out and closes while gameplay is paused")
    if not await wait_for_phase(popups, "idle", 5000):
        finish()
        return
    check(started == ["AREA CLEARED", "SECOND MESSAGE"] and finished == started, "Queued messages complete in order")
    check(not popups.bar.visible, "Popup hides after closing")
    paused = false
    popups.notify("CANCELLED")
    popups.clear()
    check(popups.phase == "idle" and not popups.bar.visible, "Popup queue can be cleared safely")
    finish()
