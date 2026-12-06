extends SceneTree

const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")
const TITLE_SCENE = preload("res://scenes/ui/title_screen.tscn")
const SELECT_SCENE = preload("res://scenes/ui/campaign_level_select.tscn")
const TITLE_TEXT := "AFTERBURN"
const ANIMATION_STEP := 1.0 / 120.0
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> bool:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)
    return condition

func finish() -> void:
    if FileAccess.file_exists(PROGRESS.save_path):
        check(DirAccess.remove_absolute(PROGRESS.save_path) == OK, "Campaign progress fixture is removed")
    print("Total failures: ", failures)
    quit(1 if failures else 0)

func check_level_select_animation(screen: Node, singleplayer: Button) -> void:
    var title := screen.get_node("Title") as Label
    var left_panel := screen.get_node("LeftPanel") as Control
    var levels := screen.get_node("LevelSelect") as Control
    var previous_tweens := get_processed_tweens()
    singleplayer.pressed.emit()
    check(screen.get_node("Menu").visible and title.visible and title.text == TITLE_TEXT, "Main text starts visible before backspacing")
    var previous_length := TITLE_TEXT.length()
    var prefix_changes := 0
    var erases_in_order := true
    var panel_moves_during_erasure := false
    var levels_hidden_during_exit := true
    # Step only tweens started by this transition. Startup work and saved FPS
    # settings cannot skip the intermediate title states we need to observe.
    for step in range(180):
        var previous_x := left_panel.position.x
        for tween in get_processed_tweens():
            if tween not in previous_tweens and tween.is_valid():
                tween.custom_step(ANIMATION_STEP)
        if title.visible:
            var length := title.text.length()
            erases_in_order = erases_in_order and title.text == TITLE_TEXT.left(length) and length <= previous_length
            if length > 0 and length < TITLE_TEXT.length():
                if length < previous_length:
                    prefix_changes += 1
                panel_moves_during_erasure = panel_moves_during_erasure or left_panel.position.x < previous_x
            previous_length = length
        if left_panel.visible and levels.visible:
            levels_hidden_during_exit = false
        if not screen._transitioning:
            break
    check(erases_in_order and prefix_changes == TITLE_TEXT.length() - 1, "Title erases one character at a time")
    check(panel_moves_during_erasure, "Background moves while text is still erasing")
    check(levels_hidden_during_exit, "Levels wait for the outgoing triangle to leave")
    check(not screen._transitioning, "Level selection animation completes")

func run() -> void:
    PROGRESS.save_path = "user://campaign_select_test_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
    var screen = TITLE_SCENE.instantiate()
    root.add_child(screen)
    current_scene = screen
    await process_frame
    check(not screen.get_node("LevelSelect").visible, "Level choices start hidden")
    var singleplayer := screen.get_node_or_null("Menu/Singleplayer") as Button
    if not check(singleplayer != null, "Title offers Singleplayer"):
        finish()
        return
    check_level_select_animation(screen, singleplayer)
    check(current_scene == screen, "Singleplayer stays in the same scene")
    check(not screen.get_node("LeftPanel").visible, "Original triangle leaves")
    check(not screen.get_node("TestingMargin").visible, "Testing hides after backspacing")
    check(screen.get_node("RightPanel").visible and screen.get_node("RightPanel").inverted, "Inverted triangle appears")
    check(is_equal_approx(screen.get_node("RightPanel").position.x, screen.LEVEL_TRIANGLE_REST_X), "Incoming triangle rests in position")
    check(screen.get_node("LevelSelect").visible, "Levels appear after transition")
    if not check(screen.level_buttons.size() == 3, "Exactly three level choices"):
        finish()
        return
    check(not screen.level_buttons[0].disabled and screen.level_buttons[1].disabled and screen.level_buttons[2].disabled, "Saved progression locks are respected")
    for i in range(3):
        var button = screen.level_buttons[i]
        check(button.text == "LEVEL %d" % (i + 1), "Simple level caption")
        check(button.alignment == HORIZONTAL_ALIGNMENT_RIGHT, "Level text is right aligned")
        var fringe = button.get_node_or_null("PixelEdge")
        check(fringe != null and fringe.mirrored, "Pixel fringe is on the left")
        var style = button.get_theme_stylebox("hover")
        check(style.content_margin_left > style.content_margin_right, "Hover padding is mirrored")
    check(is_equal_approx(screen.level_buttons[0].size.x, screen.level_buttons[2].size.x), "Level rectangles have equal widths")
    await screen.show_main_menu()
    check(screen.get_node("Menu").visible and not screen.get_node("LevelSelect").visible, "Back restores main menu")
    check(screen.get_node("Title").text == TITLE_TEXT, "Returning title types back to its full text")
    screen.queue_free()
    await process_frame
    var selector = SELECT_SCENE.instantiate()
    root.add_child(selector)
    current_scene = selector
    await process_frame
    check(selector.get_node("LevelSelect").visible and not selector.get_node("Menu").visible, "Campaign returns open shared level view directly")
    check(PROGRESS.record_cleared(PROGRESS.LEVELS[0]["scene"]), "Fresh campaign accepts the Level 1 clear")
    selector._refresh_levels()
    if not check(selector.level_buttons.size() == 3 and not selector.level_buttons[1].disabled, "Clearing level 1 unlocks level 2"):
        finish()
        return
    var transition := root.get_node("LevelTransition")
    selector.level_buttons[1].pressed.emit()
    if transition.phase != "idle":
        await transition.finished
    check(current_scene != null and current_scene.scene_file_path == PROGRESS.LEVELS[1]["scene"], "Level 2 launches its campaign scene")
    finish()
