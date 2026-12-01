extends SceneTree

class FakeSteam:
    extends RefCounted
    var owner := 101
    var advertised_host := 0
    var users := [101, 202]
    var ready := {101: "1", 202: "1"}
    var packets: Array = []
    var left: Array = []
    var closed: Array[int] = []
    var admitted_guest := 202
    func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
        packets.append(bytes_to_var(payload))
        return 1
    func closeSessionWithUser(id: int) -> bool:
        closed.append(id)
        return true
    func leaveLobby(id: int) -> void: left.append(id)
    func getPlayerAvatar(_size: int, _id: int) -> void: pass
    func getLobbyData(_id: int, key: String) -> String:
        return {"game": "afterburn-dev-1v1", "protocol": "5", "host": str(owner if advertised_host == 0 else advertised_host), "code_lookup": "0123".sha256_text(), "guest": str(admitted_guest if owner == 101 else 101)}.get(key, "")
    func setLobbyData(_id: int, key: String, value: String) -> bool:
        if key == "guest": admitted_guest = value.to_int()
        return true
    func getLobbyOwner(_id: int) -> int: return owner
    func getNumLobbyMembers(_id: int) -> int: return users.size()
    func getLobbyMemberByIndex(_id: int, index: int) -> int: return users[index]
    func getFriendPersonaName(id: int) -> String: return "Player %d" % id
    func getLobbyMemberData(_id: int, id: int, _key: String) -> String: return ready[id]
    func setLobbyMemberData(_id: int, _key: String, value: String) -> void: ready[101] = value
    func steamShutdown() -> void: pass

var failures := 0

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    var session = root.get_node("SteamSession")
    var net = root.get_node("SteamMatch")
    net.set_process(false)
    var fake := FakeSteam.new()
    session.steam = fake
    session.initialized = true
    session.steam_id = 101
    session.persona_name = "Host"
    session.lobby_id = 900
    session.lobby_code = "0123"
    session.local_ready = true
    session.admission.guest_id = 202
    session.refresh_members()
    change_scene_to_file("res://scenes/ui/multiplayer_menu.tscn")
    await scene_changed
    await create_timer(0.7).timeout
    var menu = current_scene.get_node("Multiplayer")
    check(menu.visible and menu._lobby_mode, "Return entry opens the new lobby directly")
    menu.start_button.pressed.emit()
    check(net.state == "preparing" and fake.packets.back().type == "prepare", "Host START initiates the existing Steam handshake")
    check(net.map_info.name == "protoduel.json", "START selects protoduel")
    check(menu.ready_button.disabled and menu.start_button.disabled, "Readiness and duplicate starts are disabled during preparation")
    check(menu.match_status.visible, "Preparation status is visible")
    menu.ready_button.pressed.emit()
    check(session.local_ready, "Readiness cannot change while preparing")
    var token: String = net.token
    net.receive_packet(202, {"type": "prepared", "protocol": 1, "lobby": 900, "token": token})
    await root.get_node("LevelTransition").finished
    check(current_scene == net.arena and session.lobby_id == 900 and fake.left.is_empty(), "Loading the arena preserves the Steam lobby")
    check(not net.arena.duel_music.running, "Online music waits until the match begins")
    net.receive_packet(202, {"type": "loaded", "protocol": 1, "lobby": 900, "token": token})
    check(net.state == "playing", "Host begins when the client confirms loading")
    check(net.arena.duel_music.running, "Host starts the 1v1 song when play begins")
    net.arena.rounds_to_win = 1
    net.arena._on_eliminated(2)
    await scene_changed
    await create_timer(0.7).timeout
    menu = current_scene.get_node("Multiplayer")
    check(menu.visible and menu._lobby_mode and session.lobby_id == 900, "Ending a match returns to the new lobby without leaving Steam")
    check(not session.local_ready and menu.ready_button.text == "READY", "Returning requires a fresh ready confirmation")
    check(not session.members[0].ready and not session.members[1].ready and not menu.start_button.visible, "Match completion returns both player slots to unready")
    check(fake.packets.back().type == "stop" and not fake.packets.back().left_lobby, "Host tells the client to return while preserving the lobby")
    check(fake.closed.is_empty(), "Returning to a shared lobby keeps Steam transport open for queued end messages")

    fake.owner = 202
    fake.ready = {101: "1", 202: "1"}
    session.local_ready = true
    session.refresh_members()
    await create_timer(0.3).timeout
    menu.start_button.pressed.emit()
    check(net.state == "idle", "Client cannot initiate a match")
    var map_info: Dictionary = net.describe_map("res://maps/protoduel.json")
    var prepare := {"type": "prepare", "protocol": 1, "lobby": 900, "token": "client-start", "map": "protoduel.json", "hash": map_info.hash, "physics_hz": Engine.physics_ticks_per_second}
    net.receive_packet(202, prepare)
    check(net.state == "preparing", "Client verifies the host's protoduel map")
    net.receive_packet(202, {"type": "begin", "protocol": 1, "lobby": 900, "token": "client-start"})
    await root.get_node("LevelTransition").finished
    check(current_scene == net.arena and session.lobby_id == 900, "Client also loads without losing its lobby")
    net.receive_packet(202, {"type": "go", "protocol": 1, "lobby": 900, "token": "client-start"})
    check(net.state == "playing", "Client begins on the host's go message")
    check(net.arena.duel_music.running, "Client also starts the 1v1 song when play begins")
    # The host's final stop message is deliberately absent. The authoritative
    # match-over snapshot must be sufficient to return the client on its own.
    var final_snapshot: Dictionary = net.arena.make_snapshot()
    final_snapshot.phase = net.arena.MatchPhase.MATCH_OVER
    final_snapshot.winner = 1
    final_snapshot.score = [final_snapshot.goal, 0]
    net.arena.receive_snapshot(final_snapshot)
    await scene_changed
    await create_timer(0.7).timeout
    menu = current_scene.get_node("Multiplayer")
    check(menu.visible and current_scene.scene_file_path == "res://scenes/ui/multiplayer_menu.tscn", "Client returns to the lobby after match results even without a host stop packet")
    check(not session.local_ready and not session.members[0].ready and not session.members[1].ready, "Client also resets both slots when the host ends the match")
    session.local_ready = true
    fake.ready[101] = "1"
    session.refresh_members()
    net.receive_packet(202, prepare)
    menu.handle_back()
    check(net.state == "idle" and session.lobby_id == 0, "BACK cancels preparation and leaves the lobby")
    net.receive_packet(202, {"type": "begin", "protocol": 1, "lobby": 900, "token": "client-start"})
    check(not is_instance_valid(net.arena), "Late start packets cannot load an abandoned match")
    await create_timer(0.6).timeout
    check(menu.host_button.visible and menu.join_button.visible, "Cancellation returns to HOST/JOIN")
    session.initialized = false
    print("Total failures: ", failures)
    quit(1 if failures else 0)
