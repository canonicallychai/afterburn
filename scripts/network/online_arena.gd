extends "res://scripts/testing/duel_test.gd"
## Host-authoritative 1v1 with guest movement and weapon-pose prediction.
const ONLINE_PLAYER = preload("res://scripts/network/online_player.gd")
const COMBAT = preload("res://scripts/network/combat_replication.gd")
const PREDICTION = preload("res://scripts/network/movement_prediction.gd")
var prediction := PREDICTION.new()
var pending_motion: Dictionary = {}
var server_actions: Array[Dictionary] = []
var action_ack := 0
var net: Node
var input_yaw := 0.0
var input_pitch := 0.0
var send_elapsed := 0.0
var targets: Array = []
var stop_button: Button
var rematch_button: Button
var round_id := 1
var action_sequence := 0
var last_action := 0
var event_sequence := 0
var last_event := 0
var event_queue: Array[Dictionary] = []
var event_flush_pending := false

func _ready() -> void:
	process_physics_priority = 10
	net = get_node("/root/SteamMatch")
	super._ready()
	player.set_controlled(false)
	active_side = 1 if net.host else 2
	player = players[active_side - 1]
	opponent = players[2 - active_side]
	player.set_controlled(true)
	input_yaw = player.rotation.y
	input_pitch = player.camera_pitch
	for actor in players:
		actor.replica = not net.host
		actor.predicted_local = not net.host and actor.side == active_side
		actor.manual_movement = actor.side == 2
		if actor.manual_movement:
			actor.restore_simulation_aim(actor.rotation.y,actor.camera_pitch,actor.is_on_floor())
		if actor.replica:
			actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		actor.set_external_input_enabled(not net.host or actor.side == 2)
		actor.set_process_unhandled_input(net.host and actor.side == 1)
		actor.get_node("Camera3D/BladeHolder").network_replica = actor.replica
		actor.get_node("Camera3D/BladeHolder").predicting_local = actor.predicted_local
		actor.get_node("Camera3D/WeaponHolder").network_replica = actor.replica
		actor.set_combat_enabled(false)
		actor.automatic_respawn = false
		if net.host: bind_combat_events(actor)
	# Online has its own exit menu; pausing one client must not pause the host.
	for node in get_children():
		if node.scene_file_path == "res://scenes/ui/training_navigation.tscn":
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.queue_free()
	pov_panel.hide()
	toggle_hitboxes()
	stop_button = Button.new()
	stop_button.text = "Return to lobby"
	stop_button.position = Vector2(24, 170)
	stop_button.pressed.connect(func(): net.stop("1v1 ended."))
	status.get_parent().add_child(stop_button)
	stop_button.hide()
	rematch_button = Button.new()
	rematch_button.text = "Start rematch"
	rematch_button.position = Vector2(24, 220)
	rematch_button.pressed.connect(restart_match)
	status.get_parent().add_child(rematch_button)
	rematch_button.hide()
	_update_status()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _player_script() -> Script:
	return ONLINE_PLAYER

func _configure_scoreboard() -> void:
	var ids: Array[int] = [0,0]
	var names: Array[String] = ["Player 1","Player 2"]
	for member in net.session.members:
		var index := 0 if member.host else 1
		ids[index] = member.id
		names[index] = member.name
	scoreboard.set_profiles(net.session, ids, names)

func _player_display_name(side: int) -> String:
	if net != null:
		for member in net.session.members:
			if (1 if member.host else 2) == side:
				var display_name := str(member.name).strip_edges()
				if not display_name.is_empty(): return display_name
	return super._player_display_name(side)

func _unhandled_key_input(_event: InputEvent) -> void:
	pass # Disable the local test's side switching and reset commands.

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		stop_button.visible = not stop_button.visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if stop_button.visible else Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	if not net.host and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		input_yaw = wrapf(input_yaw - event.relative.x * player.mouse_sensitivity, -PI, PI)
		input_pitch = clampf(input_pitch - event.relative.y * player.mouse_sensitivity, deg_to_rad(-89), deg_to_rad(89))
		player.rotation.y = input_yaw
		player.camera_pitch = input_pitch
		player._sync_camera_orientation()
	if not net.host and net.state == "playing" and phase == MatchPhase.ACTIVE and player.health > 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		for entry in [["blade_swing", "swing"], ["blade_parry", "parry"], ["use_revolver", "fire"]]:
			if event.is_action_pressed(entry[0]) and not event.is_echo():
				send_action(entry[1])
				get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if net == null or net.state != "playing":
		return
	if net.host:
		super._physics_process(delta)
		if phase == MatchPhase.ACTIVE:
			prediction.step_server(players[1],delta)
			apply_server_actions()
	else:
		if not pending_motion.is_empty():
			prediction.reconcile(player,pending_motion.state,pending_motion.ack,delta)
			pending_motion.clear()
			player.rotation.y = input_yaw
			player.camera_pitch = input_pitch
			player._sync_camera_orientation()
		if phase == MatchPhase.ACTIVE and player.health > 0:
			var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			prediction.predict(player,{"round":round_id,"move":Input.get_vector("move_left","move_right","move_forward","move_backward") if captured else Vector2.ZERO,
				"yaw":input_yaw,"pitch":input_pitch,"jump":captured and Input.is_action_pressed("jump"),
				"slide":captured and Input.is_action_pressed("slide"),"dash":captured and Input.is_action_just_pressed("dash")},delta)
	send_elapsed += delta
	if send_elapsed < 1.0 / 30.0:
		return
	send_elapsed = 0.0
	if net.host:
		net.send_packet(make_snapshot(), false)
	else:
		net.sequence += 1
		net.send_packet({"type":"input", "seq":net.sequence,"commands":prediction.bundle(),"round":round_id}, false)

func receive_input(data: Dictionary) -> void:
	if not valid_input(data) or int(data.seq) <= net.last_input:
		return
	if data.round != round_id: return
	net.last_input = int(data.seq)
	if phase == MatchPhase.ACTIVE: prediction.enqueue(data.commands,round_id)

static func valid_input(data: Dictionary) -> bool:
	if not data.get("round") is int or data.round < 1 or not data.get("seq") is int or not data.get("commands") is Array or data.commands.size() > PREDICTION.BUNDLE_SIZE: return false
	for command in data.commands:
		if not PREDICTION.valid_command(command,data.round): return false
	return true

func receive_snapshot(data: Dictionary) -> void:
	if not data.get("seq") is int or data.seq <= net.last_snapshot or not data.get("players") is Array or data.players.size() != 2:
		return
	if not valid_match_state(data): return
	for item in data.players:
		if not valid_state(item): return
	net.last_snapshot = data.seq
	if data.round != round_id:
		for actor in players: actor.reset_for_round()
		prediction.reset()
		pending_motion.clear()
		for actor in players: actor.clear_prediction()
		round_id = data.round
		input_yaw = data.players[active_side-1].yaw
		input_pitch = data.players[active_side-1].pitch
		player.rotation.y = input_yaw
		player.camera_pitch = input_pitch
		player._sync_camera_orientation()
		for i in 2: players[i].position = data.players[i].position
	phase = data.phase
	rounds_to_win = data.goal
	kills.assign(data.score)
	last_winner = data.winner
	round_remaining = data.remaining
	if phase != MatchPhase.ACTIVE:
		prediction.history.clear()
		player.clear_prediction()
	for i in 2: COMBAT.apply(players[i], data.players[i].combat,data.action_ack)
	pending_motion = {"state":data.players[active_side-1].motion,"ack":data.input_ack}
	_update_status()
	targets = data.players
	if net.last_snapshot == 1:
		for i in 2: players[i].position = targets[i].position

static func valid_state(item: Variant) -> bool:
	if not item is Dictionary: return false
	for key in ["position", "velocity", "dash_direction", "collision_position"]:
		if not item.get(key) is Vector3 or not item[key].is_finite(): return false
	for key in ["yaw", "pitch", "height", "eye", "dash"]:
		if not (item.get(key) is float or item.get(key) is int) or not is_finite(float(item[key])): return false
	return item.get("grounded") is bool and item.get("slide") is bool and item.get("dashes") is int and item.height > 0 and item.height < 10 and COMBAT.valid(item.get("combat")) and PREDICTION.valid_state(item.get("motion"))

func _process(delta: float) -> void:
	if net != null:
		super._process(delta)
		if is_instance_valid(rematch_button): rematch_button.visible = net.host and phase == MatchPhase.MATCH_OVER
		if phase == MatchPhase.MATCH_OVER:
			round_banner.text = "%s WINS THE MATCH\n%s" % [_player_display_name(last_winner), "Press Esc for the rematch button" if net.host else "Waiting for the host to start a rematch"]
	if net == null or net.host or targets.is_empty(): return
	for i in 2:
		var actor: Node = players[i]
		var target: Dictionary = targets[i]
		if actor.predicted_local: continue
		actor.position = actor.position.lerp(target.position, 1.0-exp(-25.0*delta)) if actor.position.distance_to(target.position) < 4.0 else target.position
		if actor != player:
			actor.rotation.y = lerp_angle(actor.rotation.y, target.yaw, 1.0-exp(-25.0*delta))
			actor.camera_pitch = target.pitch
		actor.velocity = target.velocity
		actor.network_grounded = target.grounded
		actor.is_sliding = target.slide
		actor.collision.shape.height = target.height
		actor.collision.position = target.collision_position
		actor.camera_eye_height = target.eye
		actor.dash_charges = target.dashes
		actor.dash_remaining = target.dash
		actor.dash_direction = target.dash_direction

func _on_eliminated(side: int) -> void:
	if net != null and net.host:
		super._on_eliminated(side)
		queue_event({"kind":"state"})

func begin_match() -> void:
	for actor in players: actor.set_combat_enabled(true)
	_update_status()

func reset_round() -> void:
	if net == null or not net.host: return
	round_id += 1
	prediction.reset()
	server_actions.clear()
	action_ack = last_action
	for actor in players: actor.clear_prediction()
	super.reset_round()
	queue_event({"kind":"state"})

func restart_match() -> void:
	if net == null or not net.host or phase != MatchPhase.MATCH_OVER: return
	super.restart_match()

func _update_status() -> void:
	if not is_instance_valid(status): return
	_refresh_scoreboard()
	status.text = "ONLINE 1v1 / Player %d\nLMB: sword / F: parry / Q: revolver / Esc: menu" % active_side

func make_snapshot() -> Dictionary:
	net.sequence += 1
	var states: Array = []
	for actor in players:
		states.append({"position":actor.position, "yaw":actor.rotation.y, "pitch":actor.camera_pitch,
			"velocity":actor.velocity, "grounded":actor.is_on_floor(), "slide":actor.is_sliding,
			"height":actor.collision.shape.height, "eye":actor.camera_eye_height, "collision_position":actor.collision.position,
			"dashes":actor.dash_charges, "dash":actor.dash_remaining, "dash_direction":actor.dash_direction,
			"combat":COMBAT.capture(actor),"motion":PREDICTION.capture(actor)})
	return {"type":"snapshot", "seq":net.sequence, "players":states, "round":round_id, "goal":rounds_to_win,
		"phase":phase, "score":kills.duplicate(), "winner":last_winner, "remaining":round_remaining,
		"input_ack":prediction.server_tick,"action_ack":action_ack}

static func valid_match_state(data: Dictionary) -> bool:
	if not data.get("input_ack") is int or data.input_ack < 0 or not data.get("action_ack") is int or data.action_ack < 0: return false
	if not data.get("goal") is int or data.goal < 1 or data.goal > 99: return false
	return data.get("round") is int and data.round > 0 and data.get("phase") is int and data.phase in [0,1,2] and data.get("score") is Array and data.score.size() == 2 and data.score[0] is int and data.score[1] is int and data.score[0] >= 0 and data.score[1] >= 0 and data.get("winner") is int and data.winner in [0,1,2] and (data.get("remaining") is float or data.get("remaining") is int) and is_finite(float(data.remaining)) and data.remaining >= 0

func send_action(action: String) -> void:
	action_sequence += 1
	net.sequence += 1
	player.predict_action(action,action_sequence)
	net.send_packet({"type":"action", "action":action, "id":action_sequence, "seq":net.sequence,
		"round":round_id,"tick":prediction.tick, "yaw":input_yaw, "pitch":input_pitch}, true)

func receive_action(data: Dictionary) -> void:
	if not data.get("id") is int or data.id <= last_action or not data.get("seq") is int or data.get("round") != round_id or phase != MatchPhase.ACTIVE or players[1].health <= 0: return
	if not data.get("action") in ["swing", "parry", "fire"]: return
	if not data.get("yaw") is float or not is_finite(data.yaw) or not data.get("pitch") is float or not is_finite(data.pitch) or absf(data.pitch) > PI/2: return
	if not data.get("tick",0) is int or int(data.get("tick",0)) < 0 or int(data.get("tick",0)) > prediction.server_tick+PREDICTION.MAX_HISTORY or server_actions.size() >= 16: return
	last_action = data.id
	server_actions.append(data.duplicate())

func apply_server_actions() -> void:
	while not server_actions.is_empty():
		var data: Dictionary = server_actions[0]
		if int(data.get("tick",0)) > prediction.server_tick: return
		server_actions.pop_front()
		action_ack = data.id
		if data.round != round_id or phase != MatchPhase.ACTIVE or players[1].health <= 0: continue
		var actor: Node = players[1]
		if int(data.get("tick",0)) >= prediction.server_tick:
			actor.rotation.y = data.yaw
			actor.camera_pitch = data.pitch
			actor._sync_camera_orientation()
		match data.action:
			"swing": actor.get_node("Camera3D/BladeHolder").request_swing()
			"parry": actor.get_node("Camera3D/BladeHolder").request_parry()
			"fire": actor.get_node("Camera3D/WeaponHolder").start_sequence()
		queue_event({"kind":"state"}) # Confirm rejected requests as well as accepted ones.

func bind_combat_events(actor: Node) -> void:
	var gun := actor.get_node("Camera3D/WeaponHolder")
	gun.shot_fired.connect(func(): queue_event({"kind":"shot", "side":actor.side}))
	gun.tracer_spawned.connect(func(from: Vector3, to: Vector3): queue_event({"kind":"tracer", "side":actor.side, "from":from, "to":to}))
	gun.successful_hit.connect(func(is_gun: bool): queue_event({"kind":"hit", "side":actor.side, "gun":is_gun}))
	gun.enemy_killed.connect(func(): queue_event({"kind":"kill", "side":actor.side}))
	actor.get_node("Camera3D/BladeHolder").target_hit.connect(func(target: Node):
		if target.has_method("get_aim_point"):
			queue_event({"kind":"slash", "side":actor.side, "point":target.get_aim_point(), "index":actor.get_node("Camera3D/BladeHolder").swing_index}))
	actor.combat.damaged.connect(func(amount: float):
		var hits: Array = actor.combat.damage_indicator.hits
		queue_event({"kind":"damage", "side":actor.side, "source":hits.back().position if not hits.is_empty() else actor.position, "amount":amount}))
	actor.combat.shot_blocked.connect(func(): queue_event({"kind":"parry", "side":actor.side, "point":actor.combat.last_parry_point}))
	actor.get_node("Camera3D/BladeHolder").parry_rejected.connect(func(): queue_event({"kind":"reject", "side":actor.side}))

func queue_event(event: Dictionary) -> void:
	if not net.host or net.state != "playing": return
	event["round"] = round_id
	event_queue.append(event)
	if not event_flush_pending:
		event_flush_pending = true
		flush_events.call_deferred()

func flush_events() -> void:
	event_flush_pending = false
	if net.state != "playing":
		event_queue.clear()
		return
	event_sequence += 1
	net.send_packet({"type":"combat", "id":event_sequence, "events":event_queue.duplicate(true), "snapshot":make_snapshot()}, true)
	event_queue.clear()

func receive_combat(data: Dictionary) -> void:
	if not data.get("id") is int or data.id <= last_event or not data.get("snapshot") is Dictionary or not data.get("events") is Array or data.events.size() > 128: return
	last_event = data.id
	receive_snapshot(data.snapshot)
	for event in data.events:
		if not event is Dictionary or event.get("round") != round_id or not event.get("side") in [1,2]: continue
		var actor: Node = players[event.side-1]
		var gun := actor.get_node("Camera3D/WeaponHolder")
		match event.get("kind"):
			"shot":
				if actor.predicted_local:
					gun.confirmed_flash = true
					if gun.predicted_flash: continue
				gun.muzzle_flash.restart()
				gun.muzzle_flash.emitting = true
				gun.shot_fired.emit()
			"tracer":
				if event.get("from") is Vector3 and event.from.is_finite() and event.get("to") is Vector3 and event.to.is_finite(): gun._spawn_tracer(event.from, event.to)
			"hit":
				if event.get("gun") is bool: gun.successful_hit.emit(event.gun)
			"kill":
				actor.get_node("Camera3D/ViewmodelRenderer").flash_kill(players[2-event.side])
				gun.kill_confirmed.emit()
			"slash":
				if event.get("point") is Vector3 and event.point.is_finite() and event.get("index") is int:
					var slash := MeshInstance3D.new()
					slash.set_script(preload("res://scripts/weapons/blade_hit_slash.gd"))
					add_child(slash)
					slash.setup(actor.camera.global_basis, event.point, 2.6, event.index == 1)
			"damage":
				if event.get("source") is Vector3 and event.source.is_finite(): actor.combat.damage_indicator.add_hit(event.source)
			"parry":
				if event.get("point") is Vector3 and event.point.is_finite():
					var sparks := preload("res://scripts/combat/parry_sparks.gd").new()
					add_child(sparks)
					sparks.setup(event.point, -actor.global_basis.z, actor)
			"reject":
				actor.get_node("Camera3D/BladeHolder").parry_rejected.emit()
