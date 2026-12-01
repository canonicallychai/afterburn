extends SceneTree

var failures := 0
var messages: Array[String] = []

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    var popups := root.get_node("Popups")
    popups.clear()
    popups.popup_started.connect(func(message: String): messages.append(message))
    var level = load("res://scenes/campaign/campaign_level.tscn").instantiate()
    level.enable_enemies = false
    root.add_child(level)
    current_scene = level
    await process_frame
    level._show_next_level_countdown()
    while true:
        var message: String = await popups.popup_finished
        if message == "MOVING TO NEXT LEVEL...":
            break
    check(messages == ["LEVEL CLEARED", "MOVING TO NEXT LEVEL..."], "Level completion shows both popups in order")
    check(current_scene == level, "Level stays loaded throughout the popup sequence")
    check(level.get_node_or_null("NextLevelCountdown") == null, "Legacy countdown UI is removed")
    var transition := root.get_node("LevelTransition")
    await process_frame
    check(transition.phase == "covering", "White transition begins immediately after popups")
    check(current_scene == level, "Old level stays loaded while the curtain fills")
    await transition.finished
    check(current_scene != level, "Next level loads behind the curtain")
    check(transition.phase == "idle" and not transition.curtain.visible, "Curtain reveals the new level and hides")
    print("Total failures: ", failures)
    quit(0 if failures == 0 else 1)
