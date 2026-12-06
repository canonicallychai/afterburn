extends SceneTree
const ARENA = preload("res://scripts/network/online_arena.gd")
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
var map_path := "user://steam_movement_fixture_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]

class FakeSteam extends RefCounted:
	var packets: Array[Dictionary] = []
	func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
		packets.append(bytes_to_var(payload))
		return 1
	func closeSessionWithUser(_peer: int) -> bool: return true
	func setLobbyMemberData(_lobby: int, _key: String, _value: String) -> void: pass
	func leaveLobby(_lobby: int) -> void: pass
	func steamShutdown() -> void: pass

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		failures += 1
	return ok

func finish() -> void:
	if FileAccess.file_exists(map_path):
		check(DirAccess.remove_absolute(map_path) == OK, "Steam movement fixture is removed")
	print("Steam movement: %d failures" % failures)
	quit(1 if failures else 0)

func wait_for_transition() -> void:
	var transition := root.get_node("LevelTransition")
	if transition.phase != "idle":
		await transition.finished

func ready_fixture_members(session: Node) -> void:
	session.local_ready = true
	session.members.assign([{"id":101,"host":true,"ready":true,"name":"Host"},{"id":202,"host":false,"ready":true,"name":"Guest"}])

func run() -> void:
	if check(Engine.has_singleton("Steam"), "Official Steam native extension must load"):
		var backend := Engine.get_singleton("Steam")
		for method in ["sendMessageToUser", "receiveMessagesOnChannel", "acceptSessionWithUser", "closeSessionWithUser"]:
			check(backend.has_method(method), "Steam movement transport method " + method)
	var session := root.get_node("SteamSession")
	var net := root.get_node("SteamMatch")
	net.set_process(false)
	var fake := FakeSteam.new()
	session.steam = fake
	session.initialized = true
	session.steam_id = 101
	session.lobby_id = 900
	ready_fixture_members(session)
	var placeholder := Node.new()
	root.add_child(placeholder)
	current_scene = placeholder
	net.start_test("")
	if not check(net.state == "preparing" and not fake.packets.is_empty() and fake.packets.back().type == "prepare", "Host should verify maps before loading"):
		finish()
		return
	var packet := {"protocol":1,"lobby":900,"token":net.token,"type":"prepared"}
	net.receive_packet(999, packet)
	check(net.state == "preparing", "Non-member packets must not start a match")
	net.receive_packet(202, packet)
	await wait_for_transition()
	if not check(is_instance_valid(net.arena) and current_scene == net.arena and net.arena.players.size() == 2, "Movement arena should instantiate both players"):
		finish()
		return
	check(net.arena.active_side == 1 and net.arena.players[1].external_input_enabled, "Host owns P1 and simulates guest from input")
	check(net.state == "loading", "Host does not play before the guest load acknowledgment")
	packet.type = "loaded"
	net.receive_packet(202, packet)
	if not check(net.state == "playing", "Guest load acknowledgment starts play"):
		finish()
		return
	var move := {"tick":1,"round":1,"move":Vector2(1,0),"yaw":0.0,"pitch":0.0,"jump":false,"slide":false,"dash":false}
	var before: Vector3 = net.arena.players[1].position
	var command := {"type":"input","protocol":1,"lobby":900,"token":net.token,"seq":1,"round":1,"commands":[move]}
	net.receive_packet(202, command)
	check(net.last_input == 1 and net.arena.prediction.commands.get(1, {}).get("move") == Vector2(1,0), "Valid guest input should queue only for P2")
	move.move = Vector2(-1,0)
	net.receive_packet(202, command)
	check(net.arena.prediction.commands.get(1, {}).get("move") == Vector2(1,0), "Old input must not overwrite new input")
	command.seq = 2
	move.tick = 2
	move.move = Vector2(INF,0)
	net.receive_packet(202, command)
	check(net.last_input == 1, "Non-finite input must be rejected")
	move.move = Vector2(0,-1)
	move.dash = true
	net.receive_packet(202, command)
	for i in 3:
		await physics_frame
		await process_frame
	check(net.arena.prediction.server_tick == 2 and net.arena.players[1].dash_charges == 2, "Dash input tick should be consumed once")
	var guest: Node3D = net.arena.players[1]
	for i in 12: await physics_frame
	check(guest.position.distance_to(before) > 0.1, "Host must actually simulate guest movement")
	var snapshot: Dictionary = {}
	for item in fake.packets:
		if item.type == "snapshot": snapshot = item.duplicate(true)
	if not check(not snapshot.is_empty(), "Host should send movement snapshots"):
		finish()
		return
	check(not ARENA.valid_state({"position":Vector3.ZERO}), "Incomplete snapshots must be rejected")
	net.stop("Test complete", false)
	# stop defers the return transition. Let it start before awaiting its end.
	await process_frame
	await wait_for_transition()
	if not check(net.state == "idle" and not is_instance_valid(net.arena), "Stopping should release the match"):
		finish()
		return
	session.steam_id = 202
	ready_fixture_members(session)
	var prepare := {"type":"prepare","protocol":1,"lobby":900,"token":"guest-test","map":"missing.json","hash":"bad","physics_hz":Engine.physics_ticks_per_second}
	net.receive_packet(101, prepare)
	check(net.state == "idle" and fake.packets.back().type == "reject", "Guest must reject a missing map")
	prepare.map = ""
	prepare.hash = net.describe_map("").hash
	net.receive_packet(101, prepare)
	check(net.state == "preparing", "Matching map should pass guest validation")
	net.receive_packet(101, {"type":"begin","protocol":1,"lobby":900,"token":"guest-test"})
	await wait_for_transition()
	if not check(is_instance_valid(net.arena) and current_scene == net.arena and net.arena.players.size() == 2 and is_instance_valid(net.arena.player), "Guest should load both players before accepting go"):
		finish()
		return
	check(net.arena.active_side == 2 and net.arena.player.replica, "Guest should view P2 without authoritative physics")
	net.receive_packet(101, {"type":"go","protocol":1,"lobby":900,"token":"guest-test"})
	snapshot.token = "guest-test"
	net.receive_packet(101, snapshot)
	check(net.last_snapshot == snapshot.seq, "Guest should accept host snapshots")
	var target: Vector3 = snapshot.players[0].position
	for i in 6: await process_frame
	check(net.arena.players[0].position.distance_to(target) < 4.0, "Guest should apply authoritative player positions")
	var previous_seq: int = net.last_snapshot
	snapshot.seq -= 1
	net.receive_packet(101, snapshot)
	check(net.last_snapshot == previous_seq, "Guest must ignore stale snapshots")
	net.stop("Guest test complete", false)
	await process_frame
	await wait_for_transition()
	# Exercise the authored-map path with a disposable fixture.
	var file := FileAccess.open(map_path, FileAccess.WRITE)
	if not check(file != null, "Authored movement fixture opens for writing"):
		finish()
		return
	var stored := file.store_string(JSON.stringify({"version":1,"pieces":DOC.starter()}))
	file.close()
	if not check(stored, "Authored movement fixture is saved"):
		finish()
		return
	var description: Dictionary = net.describe_map(map_path)
	if not check(not description.is_empty() and description.hash.length() == 64, "Saved maps should have a content hash"):
		finish()
		return
	session.steam_id = 101
	ready_fixture_members(session)
	net.start_test(map_path)
	net.receive_packet(202, {"type":"prepared","protocol":1,"lobby":900,"token":net.token})
	await wait_for_transition()
	if check(is_instance_valid(net.arena) and current_scene == net.arena and net.arena.authored_map and net.arena.has_node("Geometry"), "Authored map geometry should load in online mode"):
		net.stop("Map test complete", false)
		await process_frame
		await wait_for_transition()
	session.initialized = false
	session.lobby_id = 0
	session.members.clear()
	finish()
