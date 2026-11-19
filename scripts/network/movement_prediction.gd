extends RefCounted
## Fixed-step input history. The host executes at most one command per physics tick.
const MAX_HISTORY := 120
const BUNDLE_SIZE := 12
const VECTORS := ["position", "velocity", "dash_direction", "slide_direction"]
const FLOATS := ["dash_remaining", "dash_recharge_elapsed", "mouse_turn_speed_degrees", "last_mouse_turn_sign", "air_mouse_yaw", "slide_pending_yaw", "slide_mouse_turn_rate", "camera_eye_height", "dash_side", "dash_pendulum_angle", "dash_pendulum_velocity"]
const FLAGS := ["is_sliding", "slide_resume_steering", "slide_reversal_braking", "slide_exit_braking", "turn_reversal_braking", "dash_forward_fov", "dash_backward_fov"]
var tick := 0
var acknowledged := 0
var history: Array[Dictionary] = []
var commands: Dictionary = {}
var server_tick := 0
var gap_ticks := 0
var corrections := 0

static func capture(actor: Node) -> Dictionary:
	var state := {}
	for key in VECTORS + FLOATS + FLAGS + ["last_move_input", "dash_charges"]:
		state[key] = actor.get(key)
	state["yaw"] = actor.simulation_yaw if actor.manual_movement and actor.simulation_initialized else actor.rotation.y
	state["pitch"] = actor.simulation_pitch if actor.manual_movement and actor.simulation_initialized else actor.camera_pitch
	state["grounded"] = actor._movement_grounded()
	state["height"] = actor.collision.shape.height
	state["collision_position"] = actor.collision.position
	return state

static func valid_state(state: Variant) -> bool:
	if not state is Dictionary: return false
	for key in VECTORS + ["collision_position"]:
		if not state.get(key) is Vector3 or not state[key].is_finite(): return false
	for key in FLOATS + ["yaw", "pitch", "height"]:
		if not (state.get(key) is float or state.get(key) is int) or not is_finite(float(state[key])): return false
	for key in FLAGS + ["grounded"]:
		if not state.get(key) is bool: return false
	return state.get("last_move_input") is Vector2 and state.last_move_input.is_finite() and state.get("dash_charges") is int and state.dash_charges >= 0 and state.dash_charges <= 3 and state.height > 0 and state.height < 10

static func restore(actor: Node, state: Dictionary) -> void:
	for key in VECTORS + FLOATS + FLAGS + ["last_move_input", "dash_charges"]:
		actor.set(key, state[key])
	actor.rotation.y = state.yaw
	actor.camera_pitch = state.pitch
	actor.collision.shape.height = state.height
	actor.collision.position = state.collision_position
	actor.pending_mouse_turns.clear()
	actor.external_dash = false
	actor.restore_simulation_aim(state.yaw, state.pitch, state.grounded)

static func valid_command(command: Variant, round_id: int) -> bool:
	return command is Dictionary and command.get("tick") is int and command.tick > 0 and command.get("round") == round_id and command.get("move") is Vector2 and command.move.is_finite() and command.move.length() <= 1.001 and command.get("yaw") is float and is_finite(command.yaw) and absf(command.yaw) <= TAU and command.get("pitch") is float and is_finite(command.pitch) and absf(command.pitch) <= PI/2 and command.get("jump") is bool and command.get("slide") is bool and command.get("dash") is bool

func predict(actor: Node, command: Dictionary, delta: float) -> bool:
	if history.size() >= MAX_HISTORY: return false
	tick += 1
	command["tick"] = tick
	actor.simulate_command(command, delta)
	history.append({"command":command.duplicate(), "state":capture(actor)})
	return true

func bundle() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(maxi(0,history.size()-BUNDLE_SIZE),history.size()):
		result.append(history[i].command.duplicate())
	return result

func enqueue(batch: Array, round_id: int) -> bool:
	if batch.size() > BUNDLE_SIZE: return false
	for command in batch:
		if not valid_command(command,round_id): return false
	for command in batch:
		if command.tick > server_tick and command.tick <= server_tick+MAX_HISTORY and not commands.has(command.tick):
			commands[command.tick] = command.duplicate()
	return true

func step_server(actor: Node, delta: float) -> void:
	if commands.is_empty():
		gap_ticks += 1
		if gap_ticks > 2: actor.simulate_idle(delta)
		return
	var next := server_tick+1
	if not commands.has(next):
		gap_ticks += 1
		if gap_ticks < 2: return
		var keys := commands.keys()
		keys.sort()
		next = keys[0] # Missing packets older than the redundant input window.
	gap_ticks = 0
	actor.simulate_command(commands[next], delta)
	commands.erase(next)
	server_tick = next

func reconcile(actor: Node, state: Dictionary, ack: int, delta: float) -> void:
	if ack < acknowledged or ack > tick: return
	acknowledged = ack
	var predicted: Dictionary = {}
	while not history.is_empty() and history[0].command.tick <= ack:
		var record: Dictionary = history.pop_front()
		if record.command.tick == ack: predicted = record.state
	# Avoid unnecessary replay when the acknowledged state already agrees.
	if not predicted.is_empty() and states_agree(predicted,state):
		return
	var before: Vector3 = actor.position
	restore(actor,state)
	for record in history:
		actor.simulate_command(record.command, delta)
		record.state = capture(actor)
	corrections += 1
	actor.smooth_prediction_correction(before-actor.position)

static func states_agree(predicted: Dictionary, state: Dictionary) -> bool:
	if predicted.position.distance_to(state.position) >= 0.015 or predicted.velocity.distance_to(state.velocity) >= 0.05 or predicted.dash_charges != state.dash_charges: return false
	for key in FLAGS + ["grounded"]:
		if predicted[key] != state[key]: return false
	for key in ["dash_remaining","dash_recharge_elapsed","mouse_turn_speed_degrees","last_mouse_turn_sign","slide_pending_yaw"]:
		if absf(predicted[key]-state[key]) > 0.002: return false
	return predicted.last_move_input.distance_to(state.last_move_input) < 0.001 and absf(wrapf(predicted.yaw-state.yaw,-PI,PI)) < 0.002 and absf(predicted.pitch-state.pitch) < 0.002

func reset() -> void:
	tick = 0
	acknowledged = 0
	server_tick = 0
	gap_ticks = 0
	history.clear()
	commands.clear()
