extends SceneTree

const SESSION = preload("res://scripts/network/steam_session.gd")
var failures := 0

class FakeSteam:
    extends RefCounted
    var data := {}
    var filters := {}
    var created: Array = []
    var joins: Array = []
    var left: Array = []
    var ready := {101: "0", 202: "0"}
    var packets: Array = []
    func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
        packets.append(bytes_to_var(payload))
        return 1
    func addRequestLobbyListStringFilter(key: String, value: String, _comparison: int) -> void: filters[key] = value
    func addRequestLobbyListDistanceFilter(_distance: int) -> void: pass
    func requestLobbyList() -> void: pass
    func createLobby(kind: int, count: int) -> void: created.append([kind, count])
    func joinLobby(id: int) -> void: joins.append(id)
    func leaveLobby(id: int) -> void: left.append(id)
    func setLobbyData(id: int, key: String, value: String) -> bool:
        if not data.has(id): data[id] = {}
        data[id][key] = value
        return true
    func getLobbyData(id: int, key: String) -> String: return data.get(id, {}).get(key, "")
    func setLobbyMemberData(_id: int, _key: String, value: String) -> void: ready[101] = value
    func getLobbyMemberData(_id: int, user: int, _key: String) -> String: return ready.get(user, "0")
    func getLobbyOwner(id: int) -> int: return int(getLobbyData(id, "host"))
    func getNumLobbyMembers(_id: int) -> int: return 2
    func getLobbyMemberByIndex(_id: int, index: int) -> int: return [101, 202][index]
    func getFriendPersonaName(user: int) -> String: return "Player %d" % user

func _initialize() -> void: run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    var fake := FakeSteam.new()
    var session := SESSION.new()
    root.add_child(session)
    session.steam = fake
    session.initialized = true
    session.steam_id = 101
    var invalid: Array[int] = []
    session.code_join_failed.connect(func(): invalid.append(1))
    session.host_lobby()
    check(session.busy and session._requested_code.length() == 4 and fake.filters.code_lookup.length() == 64, "Host searches for an unused four-digit code")
    check(fake.filters.game == SESSION.LOBBY_GAME and fake.filters.protocol == SESSION.PROTOCOL, "Lookup isolates this game and protocol")
    session._on_code_lobbies([])
    check(fake.created == [[2, SESSION.RAW_LOBBY_CAPACITY]], "Host creates discoverable Steam space while admission limits gameplay slots")
    session._on_created(1, 900)
    check(not fake.data[900].has("code") and fake.data[900].code_lookup == SESSION.ADMISSION.lookup(session.lobby_code), "Host publishes lookup metadata without its plaintext code")
    session._on_joined(900, 0, false, 1)
    check(session.lobby_id == 900 and session.lobby_code.length() == 4, "Host enters with a four-digit code")
    session.leave_lobby()
    fake.data[901] = {"game": SESSION.LOBBY_GAME, "protocol": SESSION.PROTOCOL, "host": "202", "code_lookup": SESSION.ADMISSION.lookup("0123"), "guest": "101"}
    session.join_lobby_code("0123")
    check(fake.filters.code_lookup == SESSION.ADMISSION.lookup("0123"), "Lookup preserves leading zeroes")
    session._on_code_lobbies([901])
    check(fake.joins.back() == 901 and session.pending_id == 901, "Code resolves to the actual Steam lobby ID")
    session._on_joined(901, 0, false, 1)
    check(session.busy and session.lobby_id == 0, "Client waits for host admission after entering Steam")
    var nonce := "01".repeat(24)
    session.admission.receive(202, {"type": "challenge", "protocol": SESSION.PROTOCOL, "lobby": 901, "nonce": nonce})
    session.admission.receive(202, {"type": "accepted", "protocol": SESSION.PROTOCOL, "lobby": 901, "nonce": nonce})
    check(session.lobby_id == 901 and session.lobby_code == "0123", "Client enters only after host validates its code proof")
    session.leave_lobby()
    session.join_lobby_code("9999")
    session._on_code_lobbies([])
    check(invalid.size() == 1 and not session.busy, "Unknown codes report failure and allow retry")
    fake.data[902] = fake.data[901].duplicate()
    session.join_lobby_code("0123")
    session._on_code_lobbies([901, 902])
    check(invalid.size() == 2 and not session.busy, "Ambiguous codes never join an arbitrary lobby")
    session.join_lobby_code("0123")
    session.leave_lobby()
    var join_count := fake.joins.size()
    session._on_code_lobbies([901])
    check(fake.joins.size() == join_count, "Back cancels an outstanding code lookup")
    session._join_requests.clear()
    session.join_lobby_code("0123")
    session._on_code_lobbies([901])
    session._on_joined(901, 0, false, 4)
    check(invalid.size() == 3 and not session.busy, "Full or failed joins trigger invalid-code feedback")
    session.host_lobby()
    var colliding_code: String = fake.filters.code_lookup
    fake.data[903] = {"game": SESSION.LOBBY_GAME, "protocol": SESSION.PROTOCOL, "host": "202", "code_lookup": colliding_code}
    var create_count := fake.created.size()
    session._on_code_lobbies([903])
    check(fake.created.size() == create_count and session.busy, "Host retries an occupied code before creating a lobby")
    session.leave_lobby()
    session.initialized = false
    session.free()
    print("Total failures: ", failures)
    quit(1 if failures else 0)
