extends SceneTree
## Hit feedback: hit, kill and hurt sounds; the red edge flash; camera shake on
## big hits; hit-stop on kills; the Screen shake setting; and the same cues on
## the online guest from replicated events.

const HIT_STOP := preload("res://scripts/combat/hit_stop.gd")
const EDGE_FLASH := preload("res://scripts/combat/hit_edge_flash.gdshader")
var failures := 0
var heard := {1: [], 2: []}

class FakeSteam extends RefCounted:
	func sendMessageToUser(_peer: int, _payload: PackedByteArray, _flags: int, _channel: int) -> int: return 1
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

func real_seconds(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func listen(actor: Node, side: int) -> void:
	actor.player_audio.sound_played.connect(func(id: StringName, volume: float, _pitch: float, positional: bool):
		heard[side].append({"id": id, "volume": volume, "positional": positional}))

func count_of(side: int, id: StringName) -> int:
	return heard[side].filter(func(entry): return entry["id"] == id).size()

func volumes(side: int, id: StringName) -> Array:
	return heard[side].filter(func(entry): return entry["id"] == id).map(func(entry): return entry["volume"])

func place(actor: Node, position: Vector3) -> void:
	actor.global_position = position
	actor.velocity = Vector3.ZERO
	actor.reset_physics_interpolation()

func fresh_round(scene: Node, p1: Node, p2: Node) -> void:
	scene.reset_round()
	place(p1, Vector3(0, 0.05, 1.5))
	place(p2, Vector3(0, 0.05, -1.5))
	await frames(4)
	heard[1].clear()
	heard[2].clear()

func is_dead(target: Node) -> bool:
	if "death_state" in target and target.death_state != null:
		return target.death_state.active
	return target.health <= 0.0

## Starts an attack and runs frames until `target` dies; reports whether
## hit-stop was active on the frame the kill landed.
func swing_until_dead(target: Node, swing: Callable) -> bool:
	swing.call()
	for i in 45:
		await physics_frame
		await process_frame
		if is_dead(target):
			return HIT_STOP.is_active() and Engine.time_scale < 1.0
	return false

func run() -> void:
	var audio: Node = root.get_node("AudioManager")
	audio.automatic_music = false
	var graphics: Node = root.get_node("GraphicsSettings")
	var original_graphics: Dictionary = graphics.values.duplicate()
	var shake_on: Dictionary = graphics.values.duplicate()
	shake_on["screen_shake"] = true
	var shake_off: Dictionary = graphics.values.duplicate()
	shake_off["screen_shake"] = false
	graphics.apply_settings(shake_on, false)
	for id in [&"hit_confirm", &"kill_confirm", &"hurt"]:
		check(audio.get_effect_stream(id) != null and audio.is_placeholder_effect(id), "%s has a generated placeholder" % id)

	HIT_STOP.trigger(self, 0.1)
	check(is_equal_approx(Engine.time_scale, HIT_STOP.KILL_TIME_SCALE) and HIT_STOP.is_active(), "Hit-stop slows time")
	await real_seconds(0.05)
	HIT_STOP.trigger(self, 0.1)
	await real_seconds(0.08)
	check(Engine.time_scale < 1.0, "A second request extends the hit-stop instead of ending it early")
	await real_seconds(0.1)
	check(Engine.time_scale == 1.0 and not HIT_STOP.is_active(), "The extended hit-stop still ends on time")
	# A timer's first countdown step is the whole frame it was created in,
	# including the part before the kill, so it can fire before the stop's
	# clock time is up. A long frame just before the kill forces that case,
	# which used to leave the whole game at 5% speed.
	await process_frame
	OS.delay_msec(60)
	await process_frame
	HIT_STOP.trigger(self)
	await real_seconds(0.25)
	check(Engine.time_scale == 1.0 and not HIT_STOP.is_active(), "A hit-stop whose timer fires early still restores normal speed")
	Engine.time_scale = 1.0

	var scene: Node = load("res://scenes/testing/duel_test.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(4)
	var p1: Node = scene.players[0]
	var p2: Node = scene.players[1]
	listen(p1, 1)
	listen(p2, 2)
	p1.set_external_input_enabled(true)
	p2.set_external_input_enabled(true)
	check(p1.combat.hit_tint.material is ShaderMaterial and p1.combat.hit_tint.material.shader == EDGE_FLASH, "The damage tint is shaped into an edge vignette")

	await fresh_round(scene, p1, p2)
	p1.submit_input({"swing": true})
	await frames(25)
	check(p2.health == 125.0 and count_of(1, &"hit_confirm") == 1 and count_of(1, &"kill_confirm") == 0, "Landing a sword hit plays the hit confirmation for the attacker")
	check(not heard[1].filter(func(entry): return entry["id"] == &"hit_confirm")[0]["positional"], "Hit confirmations play unpanned")
	check(count_of(2, &"hurt") == 0, "The opponent's hurt cue stays silent while they are not on screen")

	await fresh_round(scene, p1, p2)
	p1.receive_attack(p2.camera.global_position, 25.0, p2)
	var small_strength: float = p1.combat.hit_strength
	await process_frame
	check(p1.combat.hit_tint.color.a > 0.0, "Taking damage flashes the screen edges red")
	check(p1.impact_trauma == 0.0, "Sword-sized hits do not shake the camera")
	await real_seconds(0.3)
	check(p1.combat.hit_tint.color.a == 0.0, "The edge flash fades out within a quarter second")
	p1.receive_attack(p2.camera.global_position, 50.0, p2)
	check(p1.combat.hit_strength > small_strength and is_equal_approx(p1.combat.hit_strength, 1.0), "Bigger hits flash harder")
	var hurt_volumes := volumes(1, &"hurt")
	check(hurt_volumes.size() == 2 and hurt_volumes[1] > hurt_volumes[0], "Taking damage plays the hurt cue, louder for bigger hits")
	check(p1.impact_trauma > 0.0, "A revolver-sized hit shakes the camera")
	var pitch: float = p1.camera_pitch
	var yaw: float = p1.rotation.y
	await process_frame
	await process_frame # The hit landed from a timer, after this frame's node updates.
	check(p1.impact_shake_motion.length() > 0.0, "The shake moves the camera")
	await real_seconds(0.35)
	check(p1.impact_trauma == 0.0 and p1.impact_shake_motion == Vector3.ZERO, "The shake settles within a third of a second")
	check(p1.camera_pitch == pitch and p1.rotation.y == yaw, "Shaking never changes the player's aim")

	p1.set_process(false)
	p1.impact_shake_motion = Vector3.ZERO
	p1.slide_shake_motion = Vector3.ZERO
	p1._update_camera_follow(0.0)
	var still: Transform3D = p1.camera.global_transform
	p1.impact_shake_motion = Vector3.ONE
	p1._update_camera_follow(0.0)
	check(not p1.camera.global_transform.is_equal_approx(still), "Impact shake offsets the camera")
	p1.impact_shake_motion = Vector3.ZERO
	p1.slide_shake_motion = Vector3.ONE
	p1._update_camera_follow(0.0)
	check(not p1.camera.global_transform.is_equal_approx(still), "With Screen shake on, slide vibration still moves the camera")
	graphics.apply_settings(shake_off, false)
	p1.impact_shake_motion = Vector3.ONE
	p1._update_camera_follow(0.0)
	check(p1.camera.global_transform.is_equal_approx(still), "With Screen shake off, neither impact nor slide shake moves the camera")
	p1.impact_shake_motion = Vector3.ZERO
	p1.slide_shake_motion = Vector3.ZERO
	p1.set_process(true)
	await fresh_round(scene, p1, p2)
	p1.receive_attack(p2.camera.global_position, 50.0, p2)
	check(p1.impact_trauma == 0.0 and p1.combat.hit_strength == 1.0, "With Screen shake off, big hits still flash but add no shake")
	graphics.apply_settings(shake_on, false)

	await fresh_round(scene, p1, p2)
	p2.combat.health = 20.0
	var slowed: bool = await swing_until_dead(p2, func(): p1.submit_input({"swing": true}))
	check(p2.death_state.active and slowed, "A kill briefly slows time")
	await process_frame
	check(count_of(1, &"kill_confirm") == 1 and count_of(1, &"hit_confirm") == 0, "A kill plays the kill confirmation instead of the hit sound")
	await real_seconds(0.15)
	check(Engine.time_scale == 1.0, "Time returns to normal after the hit-stop")
	scene.queue_free()
	await frames(2)

	var arena: Node = load("res://scenes/testing/combat_test.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await frames(2)
	for passive in ["ParryDummy", "MeleeDummy"]:
		arena.get_node(passive).set_physics_process(false)
		arena.get_node(passive).set_process(false)
	var trainee: Node = arena.get_node("Player")
	listen(trainee, 1)
	heard[1].clear()
	place(trainee, Vector3(0, 0.05, 12.5))
	trainee.rotation = Vector3.ZERO
	await frames(3)
	trainee.get_node("Camera3D/BladeHolder").request_swing()
	await frames(25)
	check(arena.get_node("TrainingDummy").health < 150.0 and count_of(1, &"hit_confirm") == 1, "Hitting a training dummy plays the hit confirmation")
	await frames(20)
	heard[1].clear()
	var fragile: Node = arena.get_node("LowHealthDummy")
	fragile.health = 20.0
	place(trainee, fragile.global_position + Vector3(0, -1.2, 2.5))
	await frames(3)
	var dummy_slowed: bool = await swing_until_dead(fragile, func(): trainee.get_node("Camera3D/BladeHolder").request_swing())
	await process_frame
	check(dummy_slowed and count_of(1, &"kill_confirm") == 1, "Killing a dummy plays the kill confirmation with hit-stop")
	await real_seconds(0.15)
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
	net.token = "feedback-test"
	net.state = "playing"
	net.last_snapshot = -1
	net.map_info = net.describe_map("")
	net.load_arena()
	var online: Node = net.arena
	online.begin_match()
	online.set_physics_process(false)
	var guest: Node = online.players[1]
	heard[2].clear()
	listen(guest, 2)
	await frames(2)
	var state: Dictionary = online.make_snapshot()
	state.players[1].combat.health = 100.0
	online.receive_combat({"id": 1, "snapshot": state, "events": [
		{"round": online.round_id, "side": 2, "kind": "hit", "gun": true},
		{"round": online.round_id, "side": 2, "kind": "kill"}]})
	check(HIT_STOP.is_active(), "A replicated kill gives the guest its hit-stop")
	check(count_of(2, &"hurt") == 1 and is_equal_approx(guest.combat.hit_strength, 1.0) and guest.impact_trauma > 0.0, "Authoritative damage gives the guest the hurt cue, edge flash and shake")
	await process_frame
	check(count_of(2, &"kill_confirm") == 1 and count_of(2, &"hit_confirm") == 0, "The guest hears its replicated kill confirmation once")
	await real_seconds(0.15)
	net.stop("Feedback test complete", false)
	await process_frame
	await process_frame
	session.initialized = false
	session.lobby_id = 0
	session.members.clear()

	graphics.apply_settings(original_graphics, false)
	audio.automatic_music = true
	print("Hit feedback failures: ", failures)
	quit(0 if failures == 0 else 1)
