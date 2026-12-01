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
    var arena = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(arena)
    current_scene = arena
    arena.set_physics_process(false)
    arena.rounds_to_win = 2
    check(arena._reading_seconds("WIN", 1.5, 3.5) < arena._reading_seconds("A LONG STEAM NAME WINS THE MATCH", 1.5, 3.5), "Long results get more reading time than short messages")
    arena._on_eliminated(2)
    await create_timer(0.4).timeout
    arena.reset_round()
    await create_timer(0.5).timeout
    check(popups.current_message == "MATCH POINT", "An old result closes promptly when the next round starts")
    while popups.phase != "idle":
        await process_frame
    check(messages == ["Player 1 WINS THE ROUND", "MATCH POINT"], "Round messages never build up in a stale queue")
    arena._on_eliminated(2)
    await create_timer(0.4).timeout
    arena.restart_match()
    await create_timer(0.5).timeout
    check(not messages.has("PRESS R FOR A REMATCH") and popups.phase == "idle", "Starting a rematch discards the obsolete queued rematch prompt")
    arena._on_eliminated(2)
    await create_timer(0.4).timeout
    popups.notify("UNRELATED MESSAGE", 0.2)
    arena.queue_free()
    current_scene = null
    await create_timer(0.5).timeout
    check(popups.current_message == "UNRELATED MESSAGE", "Leaving a duel removes its notices without cancelling other gameplay popups")
    while popups.phase != "idle":
        await process_frame
    print("Total failures: ", failures)
    quit(1 if failures else 0)
