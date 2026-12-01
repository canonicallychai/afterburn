extends SceneTree

const PROGRESS = preload("res://scripts/campaign/campaign_progress.gd")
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
    PROGRESS.save_path = "user://campaign_select_test_%d.cfg" % Time.get_ticks_usec()
    var screen = load("res://scenes/ui/title_screen.tscn").instantiate()
    root.add_child(screen)
    current_scene = screen
    await process_frame
    check(not screen.get_node("LevelSelect").visible, "Level choices start hidden")
    screen.get_node("Menu/Singleplayer").pressed.emit()
    check(screen.get_node("Menu").visible and screen.get_node("Title").visible, "Main text stays visible while backspacing")
    await create_timer(0.06).timeout
    var title_text: String = screen.get_node("Title").text
    check(title_text.length() > 0 and title_text.length() < "AFTERBURN".length(), "Title erases character by character")
    check(screen.get_node("LeftPanel").position.x < 0.0, "Background moves while text is still erasing")
    check(not screen.get_node("LevelSelect").visible, "Levels wait for triangle animation")
    await create_timer(1.4).timeout
    check(current_scene == screen, "Singleplayer stays in the same scene")
    check(not screen.get_node("LeftPanel").visible, "Original triangle leaves")
    check(not screen.get_node("TestingMargin").visible, "Testing hides after backspacing")
    check(screen.get_node("RightPanel").visible and screen.get_node("RightPanel").inverted, "Inverted triangle appears")
    check(is_equal_approx(screen.get_node("RightPanel").position.x, screen.LEVEL_TRIANGLE_REST_X), "Incoming triangle rests in position")
    check(screen.get_node("LevelSelect").visible, "Levels appear after transition")
    check(screen.level_buttons.size() == 3, "Exactly three level choices")
    check(not screen.level_buttons[0].disabled and screen.level_buttons[1].disabled and screen.level_buttons[2].disabled, "Saved progression locks are respected")
    for i in range(3):
        var button = screen.level_buttons[i]
        check(button.text == "LEVEL %d" % (i + 1), "Simple level caption")
        check(button.alignment == HORIZONTAL_ALIGNMENT_RIGHT, "Level text is right aligned")
        check(button.get_node("PixelEdge").mirrored, "Pixel fringe is on the left")
        var style = button.get_theme_stylebox("hover")
        check(style.content_margin_left > style.content_margin_right, "Hover padding is mirrored")
    check(is_equal_approx(screen.level_buttons[0].size.x, screen.level_buttons[2].size.x), "Level rectangles have equal widths")
    await screen.show_main_menu()
    check(screen.get_node("Menu").visible and not screen.get_node("LevelSelect").visible, "Back restores main menu")
    check(screen.get_node("Title").text == "AFTERBURN", "Returning title types back to its full text")
    screen.queue_free()
    await process_frame
    var selector = load("res://scenes/ui/campaign_level_select.tscn").instantiate()
    root.add_child(selector)
    current_scene = selector
    await process_frame
    check(selector.get_node("LevelSelect").visible and not selector.get_node("Menu").visible, "Campaign returns open shared level view directly")
    PROGRESS.record_cleared(PROGRESS.LEVELS[0]["scene"])
    selector._refresh_levels()
    check(not selector.level_buttons[1].disabled, "Clearing level 1 unlocks level 2")
    selector.level_buttons[1].pressed.emit()
    await root.get_node("LevelTransition").finished
    check(current_scene.scene_file_path == PROGRESS.LEVELS[1]["scene"], "Level 2 launches its campaign scene")
    DirAccess.remove_absolute(PROGRESS.save_path)
    print("Total failures: ", failures)
    quit(1 if failures else 0)
