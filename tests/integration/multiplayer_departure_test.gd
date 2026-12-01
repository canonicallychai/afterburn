extends SceneTree

const FIXTURE = preload("res://tests/integration/title_multiplayer_match_test.gd")
var session: Node
var net: Node
var fake: RefCounted
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func load_round(as_host: bool) -> void:
    fake.owner = 101 if as_host else 202
    fake.advertised_host = 0
    fake.users = [101, 202]
    fake.admitted_guest = 202
    fake.ready = {101: "1", 202: "1"}
    session.lobby_id = 900
    session.lobby_code = "0123"
    session.local_ready = true
    session.admission.guest_id = 202 if as_host else 101
    session.refresh_members()
    await create_timer(0.7).timeout
    net.host = as_host
    net.peer = 202
    net.token = "departure-test"
    net.map_info = net.describe_map("")
    net.return_scene = "res://scenes/ui/multiplayer_menu.tscn"
    net.state = "loading"
    net.load_arena()
    await root.get_node("LevelTransition").finished
    net.state = "playing"
    net.arena.begin_match()

func settle_return() -> void:
    await scene_changed
    await create_timer(0.7).timeout

func run() -> void:
    session = root.get_node("SteamSession")
    net = root.get_node("SteamMatch")
    net.set_process(false)
    fake = FIXTURE.FakeSteam.new()
    session.steam = fake
    session.initialized = true
    session.steam_id = 101
    change_scene_to_file("res://scenes/ui/multiplayer_menu.tscn")
    await scene_changed

    await load_round(true)
    fake.users = [101]
    session._on_members_changed(900, 202, 202, 2)
    await settle_return()
    var menu = current_scene.get_node("Multiplayer")
    check(net.state == "idle" and session.lobby_id == 900 and menu._lobby_mode, "Client departure returns host to the same hosted lobby")
    check(menu.code_button.text == "0123" and not session.local_ready, "Host keeps its code and resets readiness")
    check(menu.opponent_avatar.texture == null and not menu.start_button.visible, "Departed client slot is cleared and START is hidden")

    await load_round(false)
    # Host membership can disappear before Steam migrates ownership.
    fake.users = [101]
    session._on_members_changed(900, 202, 202, 2)
    await settle_return()
    menu = current_scene.get_node("Multiplayer")
    check(session.lobby_id == 0 and not menu._lobby_mode and menu.host_button.visible and menu.join_button.visible, "Host departure returns client to HOST/JOIN even before owner migration")

    await load_round(false)
    fake.users = [101]
    fake.advertised_host = 202
    fake.owner = 101
    session._on_members_changed(900, 202, 202, 2)
    await settle_return()
    menu = current_scene.get_node("Multiplayer")
    check(session.lobby_id == 0 and not menu._lobby_mode, "Steam host migration also returns client to HOST/JOIN")

    await load_round(true)
    fake.users = [101]
    net.receive_packet(202, {"type": "stop", "protocol": 1, "lobby": 900, "token": net.token, "left_lobby": true})
    await settle_return()
    menu = current_scene.get_node("Multiplayer")
    check(session.lobby_id == 900 and menu._lobby_mode, "Client leave packet preserves the host's lobby")

    await load_round(false)
    net.receive_packet(202, {"type": "stop", "protocol": 1, "lobby": 900, "token": net.token, "left_lobby": true})
    await settle_return()
    menu = current_scene.get_node("Multiplayer")
    check(session.lobby_id == 0 and menu.host_button.visible and menu.join_button.visible, "Host leave packet immediately returns client to HOST/JOIN")

    await load_round(false)
    net.arena.stop_button.pressed.emit()
    check(fake.packets.back().get("left_lobby") == true, "In-round leave tells the other player that this participant departed")
    await settle_return()
    menu = current_scene.get_node("Multiplayer")
    check(session.lobby_id == 0 and not menu._lobby_mode, "Leaving player also returns to HOST/JOIN")
    session.initialized = false
    print("Total failures: ", failures)
    quit(1 if failures else 0)
