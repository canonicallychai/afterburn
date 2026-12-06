extends SceneTree
const MOTION = preload("res://scripts/network/movement_prediction.gd")
const COMBAT = preload("res://scripts/network/combat_replication.gd")
var failures := 0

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
func command(dash := false, move := Vector2(1,0)) -> Dictionary:
	return {"round":1,"move":move,"yaw":0.0,"pitch":0.0,"jump":false,"slide":false,"dash":dash}

func run() -> void:
	var session := root.get_node("SteamSession")
	var net := root.get_node("SteamMatch")
	net.set_process(false)
	var fake := FakeSteam.new()
	session.steam = fake
	session.initialized = true
	session.steam_id = 202
	session.lobby_id = 900
	session.members.assign([{"id":101,"host":true,"ready":true,"name":"Host"},{"id":202,"host":false,"ready":true,"name":"Guest"}])
	var placeholder := Node.new()
	root.add_child(placeholder)
	current_scene = placeholder
	net.host = false
	net.peer = 101
	net.token = "prediction-test"
	net.state = "loading"
	net.map_info = net.describe_map("")
	await net.load_arena()
	var arena: Node = net.arena
	if not check(is_instance_valid(arena) and current_scene == arena and arena.players.size() == 2 and arena.active_side == 2, "Prediction fixture loads both players from the guest perspective"):
		quit(1)
		return
	net.receive_packet(101, {"type":"go","protocol":1,"lobby":900,"token":net.token})
	if not check(net.state == "playing", "Host go starts the guest prediction fixture"):
		quit(1)
		return
	arena.set_physics_process(false)
	var local: Node = arena.players[1]
	var host: Node = arena.players[0]
	host.replica = false
	host.manual_movement = true
	host.set_external_input_enabled(true)
	for actor in [local,host]:
		actor.position = Vector3(-2,0.01,0)
		actor.rotation = Vector3.ZERO
		actor.velocity = Vector3.ZERO
		actor.collision_layer = 2 # Compare the same world without mutual body overlap.
		actor.collision_mask = 1
		actor.dash_recharge_seconds = 100 # Isolate one-shot consumption from recharge timing.
		actor.restore_simulation_aim(0,0,false)
	var delta := 1.0/Engine.physics_ticks_per_second
	var client := MOTION.new()
	var server := MOTION.new()
	await physics_frame
	var start: Vector3 = local.position
	client.predict(local,command(),delta)
	check(local.position.x > start.x, "Guest must move before any host reply")
	check(client.history.size() == 1 and client.acknowledged == 0, "Unacknowledged input must stay in history")
	client.predict(local,command(),delta)
	client.predict(local,command(),delta)
	if not check(client.history.size() == 3, "Three local commands are available to reconcile"):
		quit(1)
		return
	var old: Vector3 = local.position
	var correction: Dictionary = client.history[0].state.duplicate()
	correction.position.x -= 0.5
	client.reconcile(local,correction,1,delta)
	check(client.history.size() == 2 and client.acknowledged == 1, "Correction must keep and replay unacknowledged commands")
	check(absf(local.position.x-(old.x-0.5)) < 0.03, "Reconciliation must replay movement from the corrected state")
	check(local.prediction_offset.length() > 0, "Small corrections should be softened in the camera")
	# Simulate 100 ms each way with dropped and duplicated input bundles.
	client.reset()
	local.clear_prediction()
	for actor in [local,host]:
		actor.reset_for_round()
		actor.position = Vector3(-2,0.01,0)
		actor.rotation.y = 0
		actor.restore_simulation_aim(0,0,false)
	var to_host: Array[Dictionary] = []
	var to_client: Array[Dictionary] = []
	for frame in 110:
		await physics_frame
		while not to_host.is_empty() and to_host[0].due <= frame:
			var batch: Array = to_host.pop_front().batch
			server.enqueue(batch,1)
			server.enqueue(batch,1)
		while not to_client.is_empty() and to_client[0].due <= frame:
			var snapshot: Dictionary = to_client.pop_front()
			client.reconcile(local,snapshot.state,snapshot.ack,delta)
		var input := command(frame == 30,Vector2(1,0) if frame < 60 else Vector2.ZERO)
		input.jump = frame == 15
		input.slide = frame >= 45 and frame < 55
		client.predict(local,input,delta)
		if frame % 2 == 0 and frame % 10 != 0:
			to_host.append({"due":frame+6,"batch":client.bundle()})
		server.step_server(host,delta)
		if frame % 2 == 0:
			to_client.append({"due":frame+6,"state":MOTION.capture(host),"ack":server.server_tick})
	check(client.acknowledged > 70 and client.history.size() < 30, "Delayed acknowledgments should continuously drain input history")
	check(local.position.distance_to(host.position) < 0.2, "Prediction should converge after delayed/dropped traffic and stopping")
	check(local.dash_charges == host.dash_charges, "Duplicate input bundles must not duplicate dash consumption")
	check(server.commands.size() <= MOTION.MAX_HISTORY, "Server input queue must stay bounded")
	# Presentation prediction never grants ammo, health, hits, or parry success.
	local.reset_for_round()
	local.clear_prediction()
	local.predicted_local = true
	var blade := local.get_node_or_null("Camera3D/BladeHolder")
	var gun := local.get_node_or_null("Camera3D/WeaponHolder")
	if not check(blade != null and gun != null, "Prediction fixture has both combat controllers"):
		quit(1)
		return
	var authoritative := COMBAT.capture(local)
	local.predict_action("swing",1)
	check(blade.swing_active, "Sword animation must start without a host acknowledgment")
	blade._process(0.3)
	check(blade.pending_strikes.is_empty() and gun.ammo_charge == 0, "Predicted sword cannot resolve strikes or award ammo")
	COMBAT.apply(local,authoritative,0)
	check(blade.swing_active, "Old host state must not erase a pending animation")
	COMBAT.apply(local,authoritative,1)
	check(not blade.swing_active and local.pending_predictions.is_empty(), "Host rejection must cancel the predicted action")
	local.predict_action("swing",10)
	local.predict_action("swing",11)
	check(blade.queued_swing, "A second predicted sword click should buffer a combo")
	COMBAT.apply(local,authoritative,11)
	check(not blade.queued_swing and not blade.swing_active, "Rejected combo must not leave an extra predicted swing queued")
	local.predict_action("parry",12)
	check(blade.parry_active and not blade.parry_success_active, "Parry stance must predict immediately without predicting success")
	COMBAT.apply(local,authoritative,12)
	gun._set_ammo_charge(100)
	var flash_count := [0]
	gun.shot_fired.connect(func(): flash_count[0] += 1)
	local.predict_action("fire",13)
	check(gun.sequence_active, "Revolver draw must start immediately when ammo is available")
	gun._process(1.1)
	check(flash_count[0] == 1 and gun.pending_shots.is_empty() and gun.ammo_charge == 100, "Predicted muzzle flash cannot run a hitscan or spend authoritative ammo")
	var state: Dictionary = arena.make_snapshot()
	state.action_ack = 13
	state.players[1].combat.gun = true
	state.players[1].combat.gun_time = 1.1
	arena.receive_combat({"id":1,"snapshot":state,"events":[{"round":arena.round_id,"side":2,"kind":"shot"}]})
	check(flash_count[0] == 1, "Host confirmation must not duplicate predicted muzzle flash/recoil")
	local.clear_prediction()
	check(local.pending_predictions.is_empty() and local.prediction_offset == Vector3.ZERO, "Round/death reset must clear prediction state")
	# A stalled connection cannot grow history forever.
	client.reset()
	for i in MOTION.MAX_HISTORY+10: client.predict(local,command(),delta)
	check(client.history.size() == MOTION.MAX_HISTORY and client.tick == MOTION.MAX_HISTORY, "Prediction history must have a fixed memory/time bound")
	net.stop("Prediction test complete",false)
	await process_frame
	var transition := root.get_node("LevelTransition")
	if transition.phase != "idle":
		await transition.finished
	session.initialized = false
	session.lobby_id = 0
	session.members.clear()
	print("Steam prediction: %d failures" % failures)
	quit(1 if failures else 0)
