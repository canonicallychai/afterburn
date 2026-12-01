extends SceneTree

var failures := 0
var elapsed := 0.0

func _initialize() -> void: run.call_deferred()

func _process(delta: float) -> bool:
    elapsed += delta
    return false

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    var popups = root.get_node("Popups")
    popups.clear()
    var phases: Array[Dictionary] = []
    var started: Array[String] = []
    var finished: Array[String] = []
    popups.phase_changed.connect(func(value: String): phases.append({"phase": value, "time": elapsed}))
    popups.popup_started.connect(func(value: String): started.append(value))
    popups.popup_finished.connect(func(value: String): finished.append(value))
    popups.notify("AREA CLEARED")
    check(popups.phase == "opening" and popups.bar.visible, "Popup opens when requested")
    check(popups.layer > 2100 and popups.process_mode == Node.PROCESS_MODE_ALWAYS, "Popup renders above menus and runs while paused")
    check(popups.bar.mouse_filter == Control.MOUSE_FILTER_IGNORE and popups.label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Popup does not intercept input")
    var edge = load("res://scripts/ui/pixel_button_edge.gd")
    var bar_script = popups.bar.get_script()
    check(bar_script.PIXEL_SIZE == edge.PIXEL_SIZE and bar_script.EDGE_CELLS == edge.FRINGE_CELLS, "Popup fringe matches the options grid and depth")
    while popups.phase != "holding":
        await process_frame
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
    var replacement := Node.new()
    root.add_child(replacement)
    current_scene = replacement
    placeholder.queue_free()
    check(popups.is_inside_tree() and popups.bar.visible, "Popup survives scene changes")
    while popups.phase != "closing":
        await process_frame
    var hold_time := 0.0
    for entry in phases:
        if entry.phase == "holding": hold_time = -float(entry.time)
        if entry.phase == "closing": hold_time += float(entry.time)
    check(absf(hold_time - 2.5) < 0.06, "Popup holds for 2.5 seconds excluding animations")
    while finished.size() < 1:
        await process_frame
    check(finished[0] == "AREA CLEARED", "Popup types out and closes while gameplay is paused")
    while popups.phase != "idle":
        await process_frame
    check(started == ["AREA CLEARED", "SECOND MESSAGE"] and finished == started, "Queued messages complete in order")
    check(not popups.bar.visible, "Popup hides after closing")
    paused = false
    popups.notify("CANCELLED")
    popups.clear()
    check(popups.phase == "idle" and not popups.bar.visible, "Popup queue can be cleared safely")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
