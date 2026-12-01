extends SceneTree
var failures := 0
var action_id := 0
var input_seq := 0

class FakeSteam extends RefCounted:
	var packets: Array[Dictionary] = []
	func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
		packets.append(bytes_to_var(payload))
		return 1
	func closeSessionWithUser(_peer: int) -> bool: return true
	# The lobby screen leaves the lobby when it closes (see steam_setup.gd).
	func leaveLobby(_id: int) -> void: pass
	func setLobbyMemberData(_id: int, _key: String, _value: String) -> void: pass
	func steamShutdown() -> void: pass

func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func place(arena: Node) -> void:
	for i in 2:
		var actor: Node3D = arena.players[i]
		actor.position = Vector3(0,0.05,1.5 if i == 0 else -1.5)
		actor.rotation.y = 0 if i == 0 else PI
		actor.velocity = Vector3.ZERO
		actor.reset_physics_interpolation()
		actor._update_camera_follow(0)

func action(net: Node, name: String) -> Dictionary:
	action_id += 1
	input_seq += 1
	var data := {"type":"action","protocol":1,"lobby":900,"token":net.token,"action":name,
		"id":action_id,"seq":input_seq,"round":net.arena.round_id,"yaw":float(PI),"pitch":0.0}
	net.receive_packet(202,data)
	return data

func run() -> void:
	var session := root.get_node("SteamSession")
	var net := root.get_node("SteamMatch")
	net.set_process(false)
	# This suite isolates combat snapshots; match/lobby navigation has its own integration suite.
	net.return_scene = "res://scenes/ui/font_preview.tscn"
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
	net.receive_packet(202,{"type":"prepared","protocol":1,"lobby":900,"token":net.token})
	await root.get_node("LevelTransition").finished
	net.receive_packet(202,{"type":"loaded","protocol":1,"lobby":900,"token":net.token})
	var arena: Node = net.arena
	arena.rounds_to_win = 2
	var p1: Node = arena.players[0]
	var p2: Node = arena.players[1]
	p1.set_external_input_enabled(true)
	var gun1 := p1.get_node("Camera3D/WeaponHolder")
	var gun2 := p2.get_node("Camera3D/WeaponHolder")
	check(gun1.ammo_charge == 0 and gun2.ammo_charge == 0, "Online players should start with no ammo")
	place(arena)
	await frames(3)
	var parry := action(net,"parry")
	p1.submit_input({"swing":true})
	await frames(25)
	check(p2.health == 150 and p2.combat.blocked_shots == 1 and gun2.ammo_charge == 50, "Guest action should parry a real host sword hit and earn ammo")
	net.receive_packet(202,parry)
	check(arena.last_action == 1 and p2.pending_external_actions.is_empty(), "Duplicate action must not replay parry")
	arena.reset_round()
	place(arena)
	await frames(3)
	action(net,"swing")
	await frames(25)
	check(p1.health == 125 and gun2.ammo_charge == 25, "Guest sword request should deal authoritative damage and earn ammo")
	arena.reset_round()
	place(arena)
	await frames(3)
	action(net,"fire")
	await frames(2)
	check(not gun2.sequence_active and gun2.ammo_charge == 0, "Guest cannot fire without authoritative ammo")
	gun2.add_ammo_charge(200)
	action(net,"fire")
	await frames(80)
	check(p1.health == 100 and gun2.ammo_charge == 150, "Guest revolver should consume ammo once and reward its authoritative hit")
	var shot_event: Dictionary = {}
	for packet in fake.packets:
		if packet.type == "combat" and packet.events.any(func(event): return event.kind == "shot"): shot_event = packet.duplicate(true)
	check(not shot_event.is_empty(), "Gun fire should produce a reliable guest presentation event")
	var health_before: float = p1.health
	action(net,"damage")
	check(p1.health == health_before, "Client cannot submit a damage command")
	var stale := parry.duplicate()
	stale.id = 1000
	stale.seq = 1000
	net.receive_packet(202,stale)
	check(arena.last_action < 1000, "An action from a previous round must be rejected")
	p1.death_state_seconds = 0.1
	p1.receive_attack(p2.camera.global_position,150,p2)
	check(arena.kills == [0,1] and arena.phase == arena.MatchPhase.ROUND_OVER, "Lethal damage should score one online round")
	arena._process(0)
	check(arena._last_result_message.begins_with("Guest WINS THE ROUND"), "Round announcement should use the winner's Steam name")
	var finished_round: int = arena.round_id
	await frames(15)
	check(arena.round_id > finished_round and p1.health == 150 and gun2.ammo_charge == 0, "Host should respawn both actors and clear ammo for the next round")
	p1.receive_attack(p2.camera.global_position,150,p2)
	check(arena.phase == arena.MatchPhase.MATCH_OVER and arena.kills == [0,2], "Host should finish the match at the winning score")
	arena._process(0)
	check(arena._last_result_message.begins_with("Guest WINS THE MATCH"), "Match announcement should use the winner's Steam name")
	var final_state: Dictionary = arena.make_snapshot()
	arena.restart_match()
	await frames(2)
	var rematch_state: Dictionary = arena.make_snapshot()
	check(arena.kills == [0,0] and p1.health == 150 and arena.phase == arena.MatchPhase.ACTIVE, "Host rematch should reset scores and players")
	net.stop("Host test finished",false)
	await root.get_node("LevelTransition").finished
	# Guest playback must animate outcomes without running damage queries.
	session.steam_id = 202
	net.host = false
	net.peer = 101
	net.token = "guest-combat"
	net.state = "loading"
	net.last_snapshot = -1
	net.map_info = net.describe_map("")
	await net.load_arena()
	net.state = "playing"
	arena = net.arena
	arena.begin_match()
	var local: Node = arena.player
	gun2 = local.get_node("Camera3D/WeaponHolder")
	var flashes := [0]
	gun2.shot_fired.connect(func(): flashes[0] += 1)
	arena.receive_combat(shot_event)
	arena.receive_combat(shot_event)
	check(flashes[0] == 1, "Reliable shot effects must play once even if replayed")
	var parry_event := {"id": arena.last_event + 1, "snapshot": shot_event.snapshot.duplicate(true), "events": [{"kind": "parry", "side": 2, "round": arena.round_id, "point": local.global_position + Vector3.UP}]}
	arena.receive_combat(parry_event)
	check(local.combat.parry_sound.playing and local.combat.parry_sound.bus == "SFX", "Guest hears an authoritative successful parry through SFX")
	local.combat.parry_sound.stop()
	arena.receive_combat(parry_event)
	check(not local.combat.parry_sound.playing, "Duplicate reliable parry packets do not replay the sound")
	parry_event.id += 1
	parry_event.events[0].side = 1
	arena.receive_combat(parry_event)
	check(not arena.opponent.combat.parry_sound.playing and not local.combat.parry_sound.playing, "Opponent parries do not play the local HUD sound")
	arena.receive_snapshot(final_state)
	check(local.health == 150 and arena.players[0].health == 0 and arena.players[0].death_state.active, "Guest must apply authoritative health and death")
	check(arena.kills == [0,2] and arena.phase == arena.MatchPhase.MATCH_OVER and arena.rounds_to_win == 2, "Guest must display the authoritative match result")
	arena._process(0)
	check(arena._last_result_message.begins_with("Guest WINS THE MATCH"), "Guest should display the same winner's Steam name")
	check(arena.scoreboard.remaining == [0,2] and arena.scoreboard.profile_ids == [101,202], "Guest scoreboard must remove the loser's lives and map Steam portraits by side")
	arena.receive_snapshot(rematch_state)
	check(not arena.players[0].death_state.active and arena.players[0].health == 150 and arena.kills == [0,0], "Guest must revive and reset on authoritative rematch")
	check(arena.scoreboard.remaining == [2,2], "Guest rematch must restore every life circle")
	var before: float = arena.players[0].health
	local.receive_attack(Vector3.ZERO,150)
	gun2._queue_hitscan()
	gun2._physics_process(0)
	local.get_node("Camera3D/BladeHolder")._resolve_strike(local.camera.global_transform)
	check(local.health == 150 and arena.players[0].health == before and gun2.pending_shots.is_empty(), "Guest replicas cannot resolve damage locally")
	net.stop("Guest test finished",false)
	await frames(2)
	session.initialized = false
	session.lobby_id = 0
	session.members.clear()
	print("Steam combat: %d failures" % failures)
	quit(1 if failures else 0)
