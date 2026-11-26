extends SceneTree
## Player action sounds: every movement and weapon action triggers its effect,
## footsteps follow speed, the viewed player is unpanned while others are 3D,
## replicated state changes sound the same as local play, and the online
## guest's prediction replays never repeat a sound.

const MOTION = preload("res://scripts/network/movement_prediction.gd")
var failures := 0
var heard := {1: [], 2: []}

class FakeSteam extends RefCounted:
	var packets: Array[Dictionary] = []
	func sendMessageToUser(_peer: int, payload: PackedByteArray, _flags: int, _channel: int) -> int:
		packets.append(bytes_to_var(payload))
		return 1
	func closeSessionWithUser(_peer: int) -> bool: return true

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, description: String) -> void:
	if value:
		print("PASS: ", description)
	else:
		push_error(description)
		failures += 1

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func hold(actor: Node, command: Dictionary, count: int) -> void:
	for i in count:
		actor.submit_input(command)
		await physics_frame
		await process_frame

func ids(side: int) -> Array:
	return heard[side].map(func(entry: Dictionary): return entry["id"])

func count_of(side: int, id: StringName) -> int:
	return ids(side).count(id)

func last(side: int, id: StringName) -> Dictionary:
	for index in range(heard[side].size() - 1, -1, -1):
		if heard[side][index]["id"] == id:
			return heard[side][index]
	return {}

func listen(actor: Node, side: int) -> void:
	actor.player_audio.sound_played.connect(func(id: StringName, volume: float, pitch: float, positional: bool):
		heard[side].append({"id": id, "volume": volume, "pitch": pitch, "positional": positional}))

func place(actor: Node, position: Vector3) -> void:
	actor.global_position = position
	actor.velocity = Vector3.ZERO
	actor.reset_physics_interpolation()

func run() -> void:
	var audio: Node = root.get_node("AudioManager")
	audio.automatic_music = false
	var all_ready := true
	for id in audio.SOUNDS:
		all_ready = all_ready and audio.get_effect_stream(id) != null and audio.is_placeholder_effect(id)
	check(all_ready, "Every player effect has a generated placeholder while assets/audio/sfx/ is empty")
	check(audio.get_effect_stream(&"footstep").streams_count == 4 and audio.get_effect_stream(&"slide_loop").loop_mode == AudioStreamWAV.LOOP_FORWARD, "Footsteps rotate four variants and the slide friction loops")

	var scene: Node = load("res://scenes/testing/duel_test.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(4)
	var p1: Node = scene.players[0]
	var p2: Node = scene.players[1]
	check(p1.player_audio == p1.get_node("PlayerAudio") and p2.player_audio != null, "Every player owns a PlayerAudio node")
	listen(p1, 1)
	listen(p2, 2)
	p1.set_external_input_enabled(true)
	p2.set_external_input_enabled(true)
	place(p2, Vector3(8, 0.05, -8))
	await frames(3)
	heard[1].clear()
	heard[2].clear()

	p1.submit_input({"jump": true})
	await frames(4)
	check(count_of(1, &"jump") == 1 and not last(1, &"jump")["positional"], "The viewed player's jump plays once, unpanned")
	await frames(50)
	var landing := last(1, &"land")
	check(not landing.is_empty() and landing["volume"] > -10.0 and landing["pitch"] < 1.06, "Landing plays a thud scaled by fall speed")
	heard[1].clear()
	p1.submit_input({"dash": true})
	await frames(3)
	check(count_of(1, &"dash") == 1, "A dash plays one whoosh")
	await frames(30)

	place(p1, Vector3(-6, 0.05, 8))
	await frames(2)
	heard[1].clear()
	await hold(p1, {"move": Vector2(0, -1)}, 55)
	var steps := count_of(1, &"footstep")
	check(steps >= 2 and steps <= 5, "Walking for about a second plays a few footsteps (%d)" % steps)
	check(heard[1].all(func(entry): return not entry["positional"]), "The viewed player's footsteps are unpanned")
	var sound: Node = p1.player_audio
	check(sound.footstep_rate(31.25) > sound.footstep_rate(15.625) and sound.footstep_volume_db(31.25) > sound.footstep_volume_db(8.0), "Faster movement steps more often and louder")

	place(p1, Vector3(-6, 0.05, 8))
	await frames(2)
	heard[1].clear()
	await hold(p1, {"move": Vector2(0, -1)}, 15)
	await hold(p1, {"move": Vector2(0, -1), "slide": true}, 15)
	check(count_of(1, &"slide") == 1 and sound.is_slide_loop_playing(), "Sliding plays an entry scrape and a speed-scaled friction loop")
	check(count_of(1, &"footstep") <= 2, "Footsteps stop while sliding")
	await hold(p1, {"move": Vector2.ZERO}, 30)
	check(not sound.is_slide_loop_playing(), "The friction loop stops after the slide")

	scene.reset_round()
	place(p1, Vector3(0, 0.05, 1.5))
	place(p2, Vector3(0, 0.05, -1.5))
	await frames(4)
	heard[1].clear()
	heard[2].clear()
	p2.submit_input({"parry": true})
	p1.submit_input({"swing": true})
	await frames(25)
	check(count_of(1, &"sword_swing") == 1, "A sword swing plays one swing whoosh")
	check(count_of(2, &"parry") == 1 and count_of(2, &"parry_success") == 1, "The opponent's parry and deflection both play")
	check(last(2, &"parry_success")["positional"] and not last(1, &"sword_swing")["positional"], "The opponent is positioned in 3D while the viewed player is not")
	check(p2.player_audio.emitters.get("parry_success_3d") is AudioStreamPlayer3D, "Opponent sounds come from a 3D emitter on their body")
	await frames(30)
	heard[1].clear()
	p1.submit_input({"swing": true})
	await frames(5)
	p1.submit_input({"swing": true})
	await frames(45)
	var swings: Array = heard[1].filter(func(entry): return entry["id"] == &"sword_swing")
	check(swings.size() == 2 and swings[0]["pitch"] != swings[1]["pitch"], "A buffered combo plays both swings at alternating pitch")

	scene.reset_round()
	place(p1, Vector3(0, 0.05, 1.5))
	place(p2, Vector3(0, 0.05, -1.5))
	await frames(4)
	p1.get_node("Camera3D/WeaponHolder").add_ammo_charge(200)
	heard[1].clear()
	p1.submit_input({"fire": true})
	await frames(5)
	check(count_of(1, &"revolver_draw") == 1 and count_of(1, &"revolver_shot") == 0, "Starting the revolver plays the draw before the shot")
	await frames(70)
	check(count_of(1, &"revolver_shot") == 1, "The revolver shot plays once when it fires")

	scene.switch_sides()
	heard[2].clear()
	p2.submit_input({"jump": true})
	await frames(4)
	check(count_of(2, &"jump") == 1 and not last(2, &"jump")["positional"], "Switching the viewed player makes their sounds unpanned")
	scene.switch_sides()

	var replica: Node = p2.player_audio
	replica.set_physics_process(false)
	heard[2].clear()
	var base: Dictionary = replica.capture_state()
	base.merge({"alive": true, "grounded": true, "vertical_speed": 0.0, "horizontal_speed": 0.0, "sliding": false, "dash_charges": 3, "dash_remaining": 0.0, "swinging": false, "swing_index": 0, "parrying": false, "parry_success": false, "gun_active": false}, true)
	replica.tracking = false
	replica.observe(base, 1.0 / 30.0)
	var falling := base.duplicate()
	falling.merge({"grounded": false, "vertical_speed": -15.0}, true)
	replica.observe(falling, 1.0 / 30.0)
	var rising := falling.duplicate()
	rising["vertical_speed"] = 17.0
	replica.observe(rising, 1.0 / 30.0)
	check(ids(2) == [&"land", &"jump"], "A bunny hop between two snapshots still plays its landing and jump")
	heard[2].clear()
	var dash := rising.duplicate()
	dash.merge({"dash_charges": 2, "dash_remaining": 0.2}, true)
	replica.observe(dash, 1.0 / 30.0)
	var dashing := dash.duplicate()
	dashing["dash_remaining"] = 0.15
	replica.observe(dashing, 1.0 / 30.0)
	check(ids(2) == [&"dash"], "A replicated dash plays once across several snapshots")
	heard[2].clear()
	var guard := dashing.duplicate()
	guard.merge({"dash_remaining": 0.0, "parrying": true}, true)
	replica.observe(guard, 1.0 / 30.0)
	var deflect := guard.duplicate()
	deflect.merge({"parrying": false, "parry_success": true}, true)
	replica.observe(deflect, 1.0 / 30.0)
	var cut := deflect.duplicate()
	cut.merge({"parry_success": false, "swinging": true, "swing_index": 0}, true)
	replica.observe(cut, 1.0 / 30.0)
	var follow_up := cut.duplicate()
	follow_up["swing_index"] = 1
	replica.observe(follow_up, 1.0 / 30.0)
	var draw := follow_up.duplicate()
	draw.merge({"swinging": false, "gun_active": true}, true)
	replica.observe(draw, 1.0 / 30.0)
	check(ids(2) == [&"parry", &"parry_success", &"sword_swing", &"sword_swing", &"revolver_draw"], "Replicated weapon states play parry, deflection, both combo swings and the draw")
	heard[2].clear()
	var respawn := draw.duplicate()
	respawn.merge({"gun_active": false, "position": draw["position"] + Vector3(20, 0, 0), "grounded": true, "vertical_speed": 0.0}, true)
	replica.observe(respawn, 1.0 / 30.0)
	var dead := respawn.duplicate()
	dead["alive"] = false
	replica.observe(dead, 1.0 / 30.0)
	var revived := respawn.duplicate()
	revived["dash_charges"] = 0
	replica.observe(revived, 1.0 / 30.0)
	check(heard[2].is_empty(), "Teleports, death and revival reset tracking instead of playing differences")
	replica.set_physics_process(true)
	scene.queue_free()
	await frames(2)

	var arena: Node = load("res://scenes/testing/combat_test.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await frames(2)
	var dummy: Node = arena.get_node("ParryDummy")
	dummy.set_physics_process(false)
	dummy.fire_at(arena.get_node("Player"))
	var shot: AudioStreamPlayer3D = null
	for node in arena.get_children():
		if node is AudioStreamPlayer3D and node.stream == audio.get_effect_stream(&"revolver_shot"):
			shot = node
	check(shot != null and shot.playing and shot.global_position.is_equal_approx(dummy.gun.get_node("Muzzle").global_position), "The ranged dummy's shot plays a revolver shot at its muzzle")
	await create_timer(1.0).timeout
	check(not is_instance_valid(shot), "World one-shots free themselves when finished")
	arena.queue_free()
	await frames(2)

	var session := root.get_node("SteamSession")
	var net := root.get_node("SteamMatch")
	net.set_process(false)
	session.steam = FakeSteam.new()
	session.initialized = true
	session.steam_id = 202
	session.lobby_id = 900
	session.members.assign([{"id": 101, "host": true, "ready": true, "name": "Host"}, {"id": 202, "host": false, "ready": true, "name": "Guest"}])
	var placeholder := Node.new()
	root.add_child(placeholder)
	current_scene = placeholder
	net.host = false
	net.peer = 101
	net.token = "audio-test"
	net.state = "playing"
	net.map_info = net.describe_map("")
	net.load_arena()
	var online: Node = net.arena
	online.begin_match()
	online.set_physics_process(false)
	var guest: Node = online.players[1]
	guest.position = Vector3(-2, 0.01, 0)
	guest.velocity = Vector3.ZERO
	guest.dash_recharge_seconds = 100.0
	guest.restore_simulation_aim(0.0, 0.0, false)
	heard[2].clear()
	listen(guest, 2)
	var delta := 1.0 / Engine.physics_ticks_per_second
	var client := MOTION.new()
	var walk := {"round": 1, "move": Vector2(1, 0), "yaw": 0.0, "pitch": 0.0, "jump": false, "slide": false, "dash": false}
	var burst := walk.duplicate()
	burst["dash"] = true
	await frames(3)
	await physics_frame
	client.predict(guest, walk, delta)
	client.predict(guest, burst, delta)
	client.predict(guest, walk, delta)
	await process_frame
	check(guest.predicted_local and count_of(2, &"dash") == 1, "The guest hears its predicted dash immediately")
	await physics_frame
	var correction: Dictionary = client.history[0]["state"].duplicate()
	correction.position.x -= 0.4
	client.reconcile(guest, correction, 1, delta)
	await process_frame
	await frames(2)
	check(client.corrections == 1 and guest.dash_charges == 2 and count_of(2, &"dash") == 1, "Replaying the dash during reconciliation does not repeat its sound")
	net.stop("Audio test complete", false)
	await process_frame
	await process_frame
	session.initialized = false
	session.lobby_id = 0
	session.members.clear()

	audio.automatic_music = true
	print("Player audio failures: ", failures)
	quit(0 if failures == 0 else 1)
