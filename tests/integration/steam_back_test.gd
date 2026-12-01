extends SceneTree
## Leaving the Steam lobby screen leaves the lobby, so a host pressing Start
## cannot pull the player out of the campaign (or anything else) into a 1v1.

var failures := 0


class FakeSteam extends RefCounted:
	var left: Array = []
	var packets: Array = []
	func leaveLobby(id: int) -> void: left.append(id)
	func getLobbyData(_id: int, key: String) -> String:
		return {"game": "afterburn-dev-1v1", "protocol": "5", "host": "202", "guest": "101"}.get(key, "")
	func joinLobby(_id: int) -> void: pass
	func getLobbyOwner(_id: int) -> int: return 202
	func getNumLobbyMembers(_id: int) -> int: return 2
	func getLobbyMemberByIndex(_id: int, index: int) -> int: return [101, 202][index]
	func getFriendPersonaName(user: int) -> String: return "Player %d" % user
	func getPersonaName() -> String: return "Player 101"
	func getLobbyMemberData(_id: int, _user: int, _key: String) -> String: return "1"
	func setLobbyMemberData(_id: int, _key: String, _value: String) -> void: pass
	func getPlayerAvatar(_size: int = 2, _user: int = 0) -> Dictionary: return {}
	func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
		packets.append(bytes_to_var(payload))
		return 1
	func closeSessionWithUser(_peer: int) -> bool: return true
	func steamShutdown() -> void: pass


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func join_lobby(session, fake: FakeSteam) -> void:
	session.steam = fake
	session.initialized = true
	session.steam_id = 101
	session.lobby_id = 900
	session.members.assign([
		{"id": 202, "host": true, "ready": true, "name": "Host"},
		{"id": 101, "host": false, "ready": true, "name": "Guest"},
	])


func run() -> void:
	var session := root.get_node("SteamSession")
	var net := root.get_node("SteamMatch")
	net.set_process(false)
	var fake := FakeSteam.new()
	var prepare := {
		"type": "prepare", "protocol": 1, "lobby": 900, "token": "host-start",
		"map": "", "hash": "default-movement-v1", "physics_hz": Engine.physics_ticks_per_second,
	}
	var begin := {"type": "begin", "protocol": 1, "lobby": 900, "token": "host-start"}

	# --- Back button ---
	join_lobby(session, fake)
	var setup = load("res://scenes/ui/steam_setup.tscn").instantiate()
	root.add_child(setup)
	current_scene = setup
	await process_frame

	var back := setup.find_child("BackButton", true, false) as Button
	check(back != null, "Lobby screen has a Back button")
	back.pressed.emit()
	check(session.lobby_id == 0, "Back leaves the Steam lobby")
	check(900 in fake.left, "Steam is told the player left")

	await process_frame
	await process_frame

	# The host's start can no longer reach the player.
	net.receive_packet(202, prepare)
	check(net.state == "idle", "A host's start after Back does not begin a match")

	# Back while the host is waiting for the client to load the arena.
	join_lobby(session, fake)
	change_scene_to_file("res://scenes/ui/steam_setup.tscn")
	await scene_changed
	net.receive_packet(202, prepare)
	check(net.state == "preparing", "The client's match preparation has begun")
	current_scene.find_child("BackButton", true, false).pressed.emit()
	check(net.state == "idle" and session.lobby_id == 0, "Back cancels preparation and leaves the lobby")
	check(fake.packets.back().get("type") == "stop", "Back tells the host the match was cancelled")
	await scene_changed
	var title := current_scene
	net.receive_packet(202, begin)
	check(current_scene == title and not is_instance_valid(net.arena), "A delayed start cannot replace the title")

	# Steam can confirm a join after the player has left the setup screen.
	change_scene_to_file("res://scenes/ui/steam_setup.tscn")
	await scene_changed
	session._joining_by_code = true
	session._requested_code = "0123"
	session.join_lobby(901, "0123")
	check(session.busy, "A lobby join is pending")
	current_scene.find_child("BackButton", true, false).pressed.emit()
	check(not session.busy and session.pending_id == 0, "Back cancels the pending join")
	await scene_changed
	session._on_joined(901, 0, false, 1)
	check(session.lobby_id == 0 and 901 in fake.left, "A late join is discarded and Steam leaves it")

	# --- Closing the screen another way also leaves ---
	join_lobby(session, fake)
	setup = load("res://scenes/ui/steam_setup.tscn").instantiate()
	root.add_child(setup)
	await process_frame
	setup.free()
	check(session.lobby_id == 0, "Closing the lobby screen leaves the lobby")

	# --- The actual arena transition keeps the lobby ---
	join_lobby(session, fake)
	change_scene_to_file("res://scenes/ui/steam_setup.tscn")
	await scene_changed
	net.receive_packet(202, prepare)
	net.receive_packet(202, begin)
	await root.get_node("LevelTransition").finished
	check(is_instance_valid(net.arena) and current_scene == net.arena, "Starting normally opens the arena")
	check(session.lobby_id == 900, "Loading into a match keeps the lobby")
	net.state = "idle"
	session.lobby_id = 0

	print("Total failures: ", failures)
	quit(0 if failures == 0 else 1)
