extends SceneTree
const ARENA = preload("res://scripts/network/online_arena.gd")
var failures := 0

class FakeSteam extends RefCounted:
	var packets: Array[Dictionary] = []
	func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
		packets.append(bytes_to_var(payload))
		return 1
	func closeSessionWithUser(_peer: int) -> bool: return true

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func run() -> void:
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
	session.members.assign([{"id":101,"host":true,"ready":true,"name":"Host"},{"id":202,"host":false,"ready":true,"name":"Guest"}])
	var placeholder := Node.new()
	root.add_child(placeholder)
	current_scene = placeholder
	net.start_test("")
	check(net.state == "preparing" and fake.packets[-1].type == "prepare", "Host should verify maps before loading")
	var packet := {"protocol":1,"lobby":900,"token":net.token,"type":"prepared"}
	net.receive_packet(999, packet)
	check(net.state == "preparing", "Non-member packets must not start a match")
	net.receive_packet(202, packet)
	await process_frame
	await physics_frame
	check(is_instance_valid(net.arena) and net.arena.players.size() == 2, "Movement arena should instantiate both players")
	check(net.arena.active_side == 1 and net.arena.players[1].external_input_enabled, "Host owns P1 and simulates guest from input")
	packet.type = "loaded"
	net.receive_packet(202, packet)
	check(net.state == "playing", "Host should wait for guest load acknowledgment")
	var move := {"tick":1,"round":1,"move":Vector2(1,0),"yaw":0.0,"pitch":0.0,"jump":false,"slide":false,"dash":false}
	var before: Vector3 = net.arena.players[1].position
	var command := {"type":"input","protocol":1,"lobby":900,"token":net.token,"seq":1,"round":1,"commands":[move]}
	net.receive_packet(202, command)
	check(net.last_input == 1 and net.arena.prediction.commands[1].move == Vector2(1,0), "Valid guest input should queue only for P2")
	move.move = Vector2(-1,0)
	net.receive_packet(202, command)
	check(net.arena.prediction.commands[1].move == Vector2(1,0), "Old input must not overwrite new input")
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
	check(fake.packets.any(func(item): return item.type == "snapshot"), "Host should send movement snapshots")
	var snapshot: Dictionary = {}
	for item in fake.packets:
		if item.type == "snapshot": snapshot = item.duplicate(true)
	check(not ARENA.valid_state({"position":Vector3.ZERO}), "Incomplete snapshots must be rejected")
	net.stop("Test complete", false)
	await process_frame
	await process_frame
	check(net.state == "idle", "Stopping should release the match")
	session.steam_id = 202
	var prepare := {"type":"prepare","protocol":1,"lobby":900,"token":"guest-test","map":"missing.json","hash":"bad","physics_hz":Engine.physics_ticks_per_second}
	net.receive_packet(101, prepare)
	check(net.state == "idle" and fake.packets[-1].type == "reject", "Guest must reject a missing map")
	prepare.map = ""
	prepare.hash = net.describe_map("").hash
	net.receive_packet(101, prepare)
	check(net.state == "preparing", "Matching map should pass guest validation")
	net.receive_packet(101, {"type":"begin","protocol":1,"lobby":900,"token":"guest-test"})
	await process_frame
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
	await process_frame
	# Exercise the authored-map path with a disposable fixture.
	var map_path := "res://artifacts/steam_movement_fixture.json"
	var file := FileAccess.open(map_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"pieces":preload("res://scripts/maps/map_document.gd").starter()}))
	file.close()
	var description: Dictionary = net.describe_map(map_path)
	check(not description.is_empty() and description.hash.length() == 64, "Saved maps should have a content hash")
	session.steam_id = 101
	net.start_test(map_path)
	net.receive_packet(202, {"type":"prepared","protocol":1,"lobby":900,"token":net.token})
	await process_frame
	check(net.arena.authored_map and net.arena.has_node("Geometry"), "Authored map geometry should load in online mode")
	net.stop("Map test complete", false)
	await process_frame
	await process_frame
	DirAccess.remove_absolute(map_path)
	session.initialized = false
	session.lobby_id = 0
	session.members.clear()
	print("Steam movement: %d failures" % failures)
	quit(1 if failures else 0)
