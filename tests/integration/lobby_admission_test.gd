extends SceneTree
const SESSION = preload("res://scripts/network/steam_session.gd")
const AUTH = preload("res://scripts/network/lobby_admission.gd")
var failures := 0

class Bus extends RefCounted:
    var metadata := {}
    var users: Array = [101]
    var owner := 101
    var ready := {}
    var packets := {}

class FakeSteam extends RefCounted:
    var bus: Bus
    var id := 101
    var filters := {}
    var joins: Array = []
    var created: Array = []
    var left: Array = []
    func addRequestLobbyListStringFilter(key: String, value: String, _comparison: int) -> void: filters[key] = value
    func addRequestLobbyListDistanceFilter(_distance: int) -> void: pass
    func requestLobbyList() -> void: pass
    func createLobby(kind: int, count: int) -> void: created.append([kind, count])
    func joinLobby(lobby: int) -> void: joins.append(lobby)
    func leaveLobby(lobby: int) -> void:
        left.append(lobby)
        bus.users.erase(id)
    func setLobbyData(_lobby: int, key: String, value: String) -> bool:
        if id != bus.owner: return false
        bus.metadata[key] = value
        return true
    func getLobbyData(_lobby: int, key: String) -> String: return bus.metadata.get(key, "")
    func getLobbyOwner(_lobby: int) -> int: return bus.owner
    func getNumLobbyMembers(_lobby: int) -> int: return bus.users.size()
    func getLobbyMemberByIndex(_lobby: int, index: int) -> int: return bus.users[index]
    func getFriendPersonaName(user: int) -> String: return "Player %d" % user
    func setLobbyMemberData(_lobby: int, _key: String, value: String) -> void: bus.ready[id] = value
    func getLobbyMemberData(_lobby: int, user: int, _key: String) -> String: return bus.ready.get(user, "0")
    func sendMessageToUser(peer: int, payload: PackedByteArray, _flags: int, channel: int) -> int:
        if not bus.packets.has(peer): bus.packets[peer] = []
        bus.packets[peer].append({"identity": id, "payload": payload, "channel": channel})
        return 1
    func receiveMessagesOnChannel(channel: int, maximum: int) -> Array:
        var result := []
        var remaining := []
        for packet in bus.packets.get(id, []):
            if packet.channel == channel and result.size() < maximum: result.append(packet)
            else: remaining.append(packet)
        bus.packets[id] = remaining
        return result
    func acceptSessionWithUser(_peer: int) -> bool: return true
    func steamShutdown() -> void: pass

func _initialize() -> void: run.call_deferred()
func check(condition: bool, message: String) -> void:
    if condition: print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func make_session(bus: Bus, id: int) -> Node:
    var fake := FakeSteam.new()
    fake.bus = bus
    fake.id = id
    var session := SESSION.new()
    root.add_child(session)
    session.steam = fake
    session.initialized = true
    session.steam_id = id
    return session

func pump(host: Node, client: Node) -> void:
    for i in range(5):
        host.admission.tick()
        client.admission.tick()

func run() -> void:
    var bus := Bus.new()
    var host := make_session(bus, 101)
    host.host_lobby()
    host._on_code_lobbies([])
    host._on_created(1, 900)
    host._on_joined(900, 0, false, 1)
    check(not bus.metadata.has("code") and bus.metadata.code_lookup != host.lobby_code, "Public metadata does not disclose the plaintext code")
    check(host.members.size() == 1, "Only the owner is admitted initially")
    var client := make_session(bus, 202)
    client.join_lobby(900)
    check(client.steam.joins.is_empty(), "Direct lobby-ID joins cannot bypass code entry")
    client._on_invite(900, 101)
    check(client.steam.joins.is_empty(), "Steam invites still require the lobby code")
    client.join_lobby_code(host.lobby_code)
    client._on_code_lobbies([900])
    bus.users.append(202)
    host.refresh_members()
    client._on_joined(900, 0, false, 1)
    check(client.busy and client.lobby_id == 0 and host.members.size() == 1, "Steam membership alone does not admit the joining player")
    client.admission.receive(303, {"type": "accepted", "protocol": SESSION.PROTOCOL, "lobby": 900, "nonce": "fake"})
    check(client.lobby_id == 0, "A third party cannot forge admission approval")
    pump(host, client)
    check(client.lobby_id == 900 and not client.busy and host.admission.guest_id == 202, "A correct code completes the host-owned challenge handshake")
    host.toggle_ready()
    client.toggle_ready()
    host.refresh_members()
    client.refresh_members()
    check(host.members.size() == 2 and client.members.size() == 2 and host.all_ready() and client.all_ready(), "Only authenticated members can ready up and start")
    bus.users.append(303)
    bus.ready[303] = "1"
    host.refresh_members()
    check(host.members.size() == 2 and not host.members.any(func(member): return member.id == 303), "An extra unverified member cannot take a slot or forge readiness")
    client.leave_lobby()
    host.refresh_members()
    check(host.members.size() == 1 and host.admission.guest_id == 0, "A guest departure releases the authenticated slot")
    var challenge: Dictionary = host.admission._challenges[303]
    var wrong := {"type": "proof", "protocol": SESSION.PROTOCOL, "lobby": 900, "proof": "0".repeat(64)}
    for i in range(3): host.admission.receive(303, wrong)
    host.admission.receive(303, {"type": "proof", "protocol": SESSION.PROTOCOL, "lobby": 900, "proof": AUTH.proof(host.lobby_code, challenge.nonce, 900, 101, 303)})
    check(host.admission.guest_id == 0 and host.admission._blocked(303), "Three failed proofs rate-limit that Steam identity even if a later proof is correct")
    bus.users.append(404)
    host.refresh_members()
    var fresh: Dictionary = host.admission._challenges[404]
    host.admission.receive(404, {"type": "proof", "protocol": SESSION.PROTOCOL, "lobby": 900, "proof": AUTH.proof(host.lobby_code, fresh.nonce, 900, 101, 303)})
    check(host.admission.guest_id == 0, "Proofs cannot be replayed under a different Steam identity")
    host.admission.receive(404, {"type": "proof", "protocol": SESSION.PROTOCOL, "lobby": 900, "proof": AUTH.proof(host.lobby_code, fresh.nonce, 900, 101, 404)})
    check(host.admission.guest_id == 404 and host.members.size() == 2, "Unverified Steam members do not block a valid player's gameplay slot")
    bus.users.erase(404)
    host.refresh_members()
    var wrong_client := make_session(bus, 505)
    wrong_client._joining_by_code = true
    wrong_client._requested_code = "9999" if host.lobby_code != "9999" else "9998"
    wrong_client.join_lobby(900, wrong_client._requested_code)
    bus.users.append(505)
    host.refresh_members()
    wrong_client._on_joined(900, 0, false, 1)
    var denied: Array = []
    wrong_client.code_join_failed.connect(func(): denied.append(true))
    pump(host, wrong_client)
    check(denied.size() == 1 and wrong_client.lobby_id == 0 and not wrong_client.busy and host.admission.guest_id == 0, "A wrong code is denied by the host and automatically leaves pending membership")
    host.refresh_members()
    var cancelled := make_session(bus, 606)
    cancelled.join_lobby_code(host.lobby_code)
    cancelled._on_code_lobbies([900])
    bus.users.append(606)
    cancelled._on_joined(900, 0, false, 1)
    cancelled.leave_lobby()
    host.refresh_members()
    pump(host, cancelled)
    check(cancelled.lobby_id == 0 and not cancelled.busy and not bus.users.has(606), "BACK cancels pending code verification and late messages cannot restore it")
    bus.users.append(707)
    host.refresh_members()
    var expired: Dictionary = host.admission._challenges[707]
    host.admission._challenges[707].until = Time.get_ticks_msec() - 1
    host.admission.receive(707, {"type": "proof", "protocol": SESSION.PROTOCOL, "lobby": 900, "proof": AUTH.proof(host.lobby_code, expired.nonce, 900, 101, 707)})
    check(host.admission.guest_id == 0, "Expired admission challenges cannot be replayed")
    wrong_client.initialized = false
    cancelled.initialized = false
    wrong_client.free()
    cancelled.free()
    client._join_requests.assign([Time.get_ticks_msec(), Time.get_ticks_msec(), Time.get_ticks_msec(), Time.get_ticks_msec(), Time.get_ticks_msec()])
    client.join_lobby_code("0000")
    check(not client.busy and client.message.contains("Too many"), "Repeated code lookups are locally rate limited")
    host.initialized = false
    client.initialized = false
    host.free()
    client.free()
    print("Total failures: ", failures)
    quit(1 if failures else 0)
