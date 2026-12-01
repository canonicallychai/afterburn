extends SceneTree

const SESSION = preload("res://scripts/network/steam_session.gd")
var failures := 0

class FakeSteam extends RefCounted:
	var metadata := {}
	var users := [101, 202]
	var owner := 101
	var left := []
	var ready := {202: "0"}
	var limit := 0
	func sendMessageToUser(_peer: int, _payload: PackedByteArray, _flags: int, _channel: int) -> int: return 1
	func createLobby(_type: int, count: int) -> void: limit = count
	func addRequestLobbyListStringFilter(_key: String, _value: String, _comparison: int) -> void: pass
	func addRequestLobbyListDistanceFilter(_distance: int) -> void: pass
	func requestLobbyList() -> void: pass
	func joinLobby(_id: int) -> void: pass
	func leaveLobby(id: int) -> void: left.append(id)
	func setLobbyData(_id: int, key: String, value: String) -> bool:
		metadata[key] = value
		return true
	func getLobbyData(_id: int, key: String) -> String: return metadata.get(key, "")
	func setLobbyMemberData(_id: int, _key: String, value: String) -> void: ready[101] = value
	func getLobbyMemberData(_id: int, user: int, _key: String) -> String: return ready.get(user, "0")
	func getLobbyOwner(_id: int) -> int: return owner
	func getNumLobbyMembers(_id: int) -> int: return users.size()
	func getLobbyMemberByIndex(_id: int, index: int) -> int: return users[index]
	func getFriendPersonaName(user: int) -> String: return "Player %d" % user

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func run() -> void:
	var backend := Engine.get_singleton("Steam")
	var signatures := {"lobby_created": 2, "lobby_joined": 4, "lobby_chat_update": 4,
		"lobby_data_update": 3, "join_requested": 2, "lobby_kicked": 3, "lobby_match_list": 1}
	for entry in backend.get_signal_list():
		if signatures.has(entry.name):
			check(entry.args.size() == signatures[entry.name], "Native callback signature: " + entry.name)
			signatures.erase(entry.name)
	check(signatures.is_empty(), "All required native lobby callbacks must exist")
	for method in ["addRequestLobbyListStringFilter", "addRequestLobbyListDistanceFilter", "requestLobbyList"]:
		check(backend.has_method(method), "Native code lookup API exists: " + method)
	var fake := FakeSteam.new()
	var session := SESSION.new()
	root.add_child(session)
	session.steam = fake
	session.initialized = true
	session.steam_id = 101
	session.host_lobby()
	session._on_code_lobbies([])
	check(session.busy and fake.limit == SESSION.RAW_LOBBY_CAPACITY, "Hosting reserves raw Steam capacity for admission")
	session._on_created(1, 900)
	session._on_joined(900, 0, false, 1)
	check(session.lobby_id == 900 and session.members.size() == 1, "Host should enter without admitting an unverified guest")
	check(not session.all_ready(), "Joining should reset readiness")
	var nonce: String = session.admission._challenges[202].nonce
	session.admission.receive(202, {"type": "proof", "protocol": SESSION.PROTOCOL, "lobby": 900, "proof": SESSION.ADMISSION.proof(session.lobby_code, nonce, 900, 101, 202)})
	session.toggle_ready()
	check(not session.all_ready(), "One ready player cannot start")
	fake.ready[202] = "1"
	session._on_data_changed(1, 900, 202)
	check(session.all_ready(), "Remote ready update should propagate")
	fake.users = [101]
	session._on_members_changed(900, 202, 202, 2)
	check(not session.all_ready(), "Departed player cannot remain ready")
	session.leave_lobby()
	check(session.lobby_id == 0 and session.members.is_empty(), "Leaving should clear lobby state")
	fake.metadata.game = "another-game"
	session.join_lobby(901)
	session._on_joined(901, 0, false, 1)
	check(session.lobby_id == 0 and fake.left.has(901), "Reject unrelated App ID 480 lobbies")
	fake.metadata.game = SESSION.LOBBY_GAME
	session.join_lobby(902)
	session._on_joined(902, 0, false, 4)
	check(not session.busy and session.lobby_id == 0, "Join failure should allow retry")
	session._on_joined(903, 0, false, 1)
	check(fake.left.has(903), "Late unsolicited join must be cleaned up")
	session.join_lobby_text("garbage")
	check(not session.busy, "Invalid lobby ID must not trigger a request")
	fake.users = [101,202]
	session.lobby_id = 904
	fake.owner = 202
	session._on_members_changed(904, 101, 101, 2)
	check(session.lobby_id == 0 and session.message.contains("host left"), "Host departure should close the session")
	session.initialized = false
	session.free()
	print("Steam lobby: %d failures" % failures)
	quit(1 if failures else 0)
