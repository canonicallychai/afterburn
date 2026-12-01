extends SceneTree

const FIXTURE = preload("res://tests/integration/title_multiplayer_match_test.gd")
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

func wait_for_message(popups: Node, expected: String) -> void:
    while true:
        var message: String = await popups.popup_finished
        if message == expected:
            return

func run() -> void:
    var popups := root.get_node("Popups")
    popups.clear()
    popups.popup_started.connect(func(message: String): messages.append(message))
    var arena = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(arena)
    current_scene = arena
    arena.set_physics_process(false)
    arena.rounds_to_win = 5
    arena.kills.assign([1, 2])
    check(arena._round_start_message() == "ROUND 4", "Ordinary rounds display their round number")
    arena.kills.assign([4, 1])
    check(arena._round_start_message() == "MATCH POINT", "One player on their last life displays MATCH POINT")
    arena.kills.assign([1, 4])
    check(arena._round_start_message() == "MATCH POINT", "MATCH POINT works for either player")
    arena.kills.assign([4, 4])
    check(arena._round_start_message() == "SUDDEN DEATH", "Both players on their last life displays SUDDEN DEATH")
    arena.kills.assign([0, 0])
    arena.rounds_to_win = 2
    arena._on_eliminated(2)
    check(popups.current_message == "Player 1 WINS THE ROUND", "Round winner appears in the shared popup")
    if DisplayServer.get_name() != "headless":
        await create_timer(0.4).timeout
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png("res://artifacts/duel_popup_preview.png")
    for i in range(10):
        arena._process(0.0)
    await wait_for_message(popups, "Player 1 WINS THE ROUND")
    check(messages.size() == 1, "Repeated HUD updates never replay the result")
    arena.reset_round()
    await process_frame
    check(popups.current_message == "MATCH POINT", "Next round uses the same popup")
    await wait_for_message(popups, "MATCH POINT")
    arena._on_eliminated(2)
    await wait_for_message(popups, "PRESS R FOR A REMATCH")
    check(messages == ["Player 1 WINS THE ROUND", "MATCH POINT", "Player 1 WINS THE MATCH", "PRESS R FOR A REMATCH"], "Local duel announces results and rematch prompt in order")
    arena.queue_free()
    current_scene = null
    await process_frame
    popups.clear()
    messages.clear()
    var session := root.get_node("SteamSession")
    var net := root.get_node("SteamMatch")
    net.set_process(false)
    session.steam = FIXTURE.FakeSteam.new()
    session.initialized = true
    session.steam_id = 101
    session.lobby_id = 900
    session.members.assign([{"id": 202, "host": true, "ready": true, "name": "Host"}, {"id": 101, "host": false, "ready": true, "name": "Guest"}])
    net.host = false
    net.state = "loading"
    var guest := Node3D.new()
    guest.set_script(load("res://scripts/network/online_arena.gd"))
    net.arena = guest
    root.add_child(guest)
    current_scene = guest
    net.state = "playing"
    guest.begin_match()
    var snapshot: Dictionary = guest.make_snapshot()
    snapshot.phase = guest.MatchPhase.MATCH_OVER
    snapshot.winner = 2
    snapshot.score = [0, 5]
    for i in range(5):
        snapshot.seq += 1
        guest.receive_snapshot(snapshot)
        guest._process(0.0)
    await wait_for_message(popups, "RETURNING TO LOBBY...")
    check(messages == ["Guest WINS THE MATCH", "RETURNING TO LOBBY..."], "Guest uses Steam names and shows each authoritative result only once")
    session.initialized = false
    net.arena = null
    net.state = "idle"
    print("Total failures: ", failures)
    quit(1 if failures else 0)
