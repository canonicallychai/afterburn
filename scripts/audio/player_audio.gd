extends Node3D
## Movement and weapon sounds for one player. Triggers come from the player's
## presentation state, sampled once per physics tick after movement, network
## simulation and snapshot smoothing. Local, host-simulated and online replica
## actors therefore share one path, and the guest's prediction replays cannot
## repeat a sound. The player whose camera is current hears their own sounds
## unpanned; every other player is positioned in 3D.

signal sound_played(id: StringName, volume_offset_db: float, pitch: float, positional: bool)

const CHEST_SOUNDS: Array[StringName] = [&"revolver_draw", &"revolver_shot", &"sword_swing", &"parry", &"parry_success"]
## A jump this large between samples is a respawn or snap correction, not movement.
const TELEPORT_DISTANCE := 6.0
## Phase after standing still, so the first footstep follows quickly.
const FIRST_STEP_PHASE := 0.65
enum Feedback { NONE, HIT, KILL }

@export var footstep_stride: float = 4.6
@export var max_footsteps_per_second: float = 4.4
@export var min_footstep_speed: float = 2.5
@export var loud_footstep_speed: float = 31.0
@export var min_landing_speed: float = 4.0
@export var hard_landing_speed: float = 45.0
@export var slide_loop_full_speed: float = 45.0
@export var emitter_unit_size: float = 9.0
@export var emitter_max_distance: float = 110.0

var player: CharacterBody3D
var blade: Node
var gun: Node
var audio: Node
var emitters: Dictionary = {}
var previous: Dictionary = {}
var tracking: bool = false
var air_fall_speed: float = 0.0
var footstep_phase: float = FIRST_STEP_PHASE
var slide_loop_target: float = 0.0
var slide_loop_level: float = 0.0
var pending_feedback: Feedback = Feedback.NONE


func setup(owner_player: CharacterBody3D) -> void:
	player = owner_player
	blade = player.get_node("Camera3D/BladeHolder")
	gun = player.get_node("Camera3D/WeaponHolder")
	audio = get_node_or_null("/root/AudioManager")
	# Replicated and predicted shots re-emit this signal exactly once per shot.
	gun.shot_fired.connect(play.bind(&"revolver_shot"))
	# Online, the guest re-emits hit and kill notices from replicated events.
	gun.successful_hit.connect(func(_is_gun: bool): _queue_feedback(Feedback.HIT))
	gun.kill_confirmed.connect(_queue_feedback.bind(Feedback.KILL))
	player.get_node("CombatReceiver").damaged.connect(_on_damaged)
	process_physics_priority = 100


func _physics_process(delta: float) -> void:
	if is_instance_valid(player):
		observe(capture_state(), delta)


func capture_state() -> Dictionary:
	var motion: Vector3 = player._presentation_velocity()
	return {
		"alive": not (is_instance_valid(player.death_state) and player.death_state.active),
		"position": player.global_position,
		"vertical_speed": player.velocity.y,
		"horizontal_speed": Vector2(motion.x, motion.z).length(),
		"grounded": player._presentation_grounded(),
		"sliding": player.is_sliding,
		"dash_charges": player.dash_charges,
		"dash_remaining": player.dash_remaining,
		"swinging": blade.swing_active,
		"swing_index": blade.swing_index,
		"parrying": blade.parry_active,
		"parry_success": blade.parry_success_active,
		"gun_active": gun.sequence_active,
	}


## Compares a sampled state with the previous sample and plays what changed.
func observe(state: Dictionary, delta: float) -> void:
	if not state["alive"]:
		tracking = false
		slide_loop_target = 0.0
		return
	if not tracking or state["position"].distance_to(previous["position"]) > TELEPORT_DISTANCE:
		previous = state
		tracking = true
		air_fall_speed = 0.0
		footstep_phase = FIRST_STEP_PHASE
		return
	var jump_threshold: float = player.jump_velocity * 0.5
	var dashed: bool = state["dash_charges"] < previous["dash_charges"] or state["dash_remaining"] > previous["dash_remaining"] + 0.02
	var dashing: bool = dashed or state["dash_remaining"] > 0.0
	if dashed:
		play(&"dash")
	if not previous["grounded"]:
		air_fall_speed = maxf(air_fall_speed, -previous["vertical_speed"])
	var impulse: bool = not dashing and state["vertical_speed"] - previous["vertical_speed"] > jump_threshold
	var took_off: bool = not dashing and previous["grounded"] and not state["grounded"] and state["vertical_speed"] > jump_threshold
	var landed: bool = state["grounded"] and not previous["grounded"]
	# A bunny hop can land and jump again between two 30 Hz snapshots.
	if impulse and not previous["grounded"] and previous["vertical_speed"] < -1.0:
		landed = true
	if landed:
		_play_landing(air_fall_speed)
		air_fall_speed = 0.0
		footstep_phase = 0.0
	if impulse or took_off:
		play(&"jump")
	if state["sliding"] and state["grounded"] and not previous["sliding"]:
		play(&"slide")
	slide_loop_target = clampf(state["horizontal_speed"] / slide_loop_full_speed, 0.0, 1.0) if state["sliding"] and state["grounded"] else 0.0
	_advance_footsteps(state, delta)
	if state["swinging"] and (not previous["swinging"] or state["swing_index"] != previous["swing_index"]):
		play(&"sword_swing", 0.0, 1.0 if state["swing_index"] == 0 else 1.07)
	if state["parrying"] and not previous["parrying"]:
		play(&"parry")
	if state["parry_success"] and not previous["parry_success"]:
		play(&"parry_success")
	if state["gun_active"] and not previous["gun_active"]:
		play(&"revolver_draw")
	previous = state


func footstep_rate(speed: float) -> float:
	return clampf(speed / maxf(footstep_stride, 0.1), 0.0, max_footsteps_per_second)


func footstep_volume_db(speed: float) -> float:
	return remap(clampf(speed, min_footstep_speed, loud_footstep_speed), min_footstep_speed, loud_footstep_speed, -8.0, 2.0)


func _advance_footsteps(state: Dictionary, delta: float) -> void:
	var speed: float = state["horizontal_speed"]
	var walking: bool = state["grounded"] and not state["sliding"] and state["dash_remaining"] <= 0.0 and speed >= min_footstep_speed
	if not walking:
		if state["grounded"] and not state["sliding"]:
			footstep_phase = FIRST_STEP_PHASE
		return
	footstep_phase += delta * footstep_rate(speed)
	if footstep_phase >= 1.0:
		footstep_phase -= floorf(footstep_phase)
		play(&"footstep", footstep_volume_db(speed))


func _play_landing(fall_speed: float) -> void:
	if fall_speed < min_landing_speed:
		return
	var weight := clampf(inverse_lerp(min_landing_speed, hard_landing_speed, fall_speed), 0.0, 1.0)
	play(&"land", lerpf(-10.0, 3.0, weight), lerpf(1.06, 0.86, weight))


func _queue_feedback(kind: Feedback) -> void:
	if pending_feedback == Feedback.NONE:
		_flush_feedback.call_deferred()
	pending_feedback = maxi(pending_feedback, kind) as Feedback


## A kill also reports its hit in the same frame; the kill sound replaces it.
func _flush_feedback() -> void:
	var kind := pending_feedback
	pending_feedback = Feedback.NONE
	if kind == Feedback.KILL:
		play_feedback(&"kill_confirm")
	elif kind == Feedback.HIT:
		play_feedback(&"hit_confirm")


func _on_damaged(amount: float) -> void:
	if amount > 0.0:
		play_feedback(&"hurt", clampf(remap(amount, 25.0, 50.0, -3.0, 1.5), -4.0, 2.0))


## Hit confirmations and the hurt cue are personal: only the viewed player hears them.
func play_feedback(id: StringName, volume_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	if is_local_listener():
		play(id, volume_offset_db, pitch)


func is_local_listener() -> bool:
	return is_instance_valid(player) and is_instance_valid(player.camera) and player.camera.current


func play(id: StringName, volume_offset_db: float = 0.0, pitch: float = 1.0) -> void:
	var positional := not is_local_listener()
	if audio != null:
		var emitter: Node = _emitter(id, positional)
		emitter.volume_db = audio.effect_volume_db(id) + volume_offset_db
		emitter.pitch_scale = pitch
		emitter.play()
	sound_played.emit(id, volume_offset_db, pitch, positional)


func _emitter(id: StringName, positional: bool) -> Node:
	var key := "%s_%s" % [id, "3d" if positional else "2d"]
	if emitters.has(key):
		return emitters[key]
	var emitter: Node
	if positional:
		var spatial := AudioStreamPlayer3D.new()
		spatial.unit_size = emitter_unit_size
		spatial.max_distance = emitter_max_distance
		spatial.position = Vector3.UP * (player.standing_camera_height * 0.8 if id in CHEST_SOUNDS else 0.1)
		emitter = spatial
	else:
		emitter = AudioStreamPlayer.new()
	emitter.name = key
	emitter.set("stream", audio.get_effect_stream(id))
	emitter.set("bus", audio.SFX_BUS)
	emitter.set("max_polyphony", 4)
	add_child(emitter)
	emitters[key] = emitter
	return emitter


## The friction loop fades with slide speed on whichever emitter suits the
## current listener, so switching the viewed player moves it seamlessly.
func _process(delta: float) -> void:
	slide_loop_level = move_toward(slide_loop_level, slide_loop_target, delta * 5.0)
	if audio == null:
		return
	var positional := not is_local_listener()
	for spatial in [false, true]:
		var key := "slide_loop_%s" % ("3d" if spatial else "2d")
		if slide_loop_level <= 0.01 or spatial != positional:
			if emitters.has(key) and emitters[key].playing:
				emitters[key].stop()
			continue
		var emitter: Node = _emitter(&"slide_loop", spatial)
		emitter.volume_db = audio.effect_volume_db(&"slide_loop") + linear_to_db(slide_loop_level)
		if not emitter.playing:
			emitter.play()


func is_slide_loop_playing() -> bool:
	for key in ["slide_loop_2d", "slide_loop_3d"]:
		if emitters.has(key) and emitters[key].playing:
			return true
	return false
