extends Node
## Host-authoritative 1v1 over SteamNetworkingMessages.
const STORAGE = preload("res://scripts/maps/map_storage.gd")
const DOC = preload("res://scripts/maps/map_document.gd")
const CONTROL_CHANNEL := 6
const STATE_CHANNEL := 7
const PROTOCOL := 1
var session: Node
var state := "idle"
var token := ""
var peer: int = 0
var host := false
var map_info: Dictionary = {}
var arena: Node
var last_received := 0
var sequence := 0
var last_input := -1
var last_snapshot := -1
var return_scene := "res://scenes/ui/steam_setup.tscn"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session = get_node("/root/SteamSession")
	session.status_changed.connect(_lobby_changed)

func _lobby_changed() -> void:
	if state == "idle":
		return
	if session.lobby_id == 0 or session.members.size() != 2:
		stop("The client left the 1v1." if host else "The host left the 1v1.", false, not host)

func is_host() -> bool:
	for member in session.members:
		if member.id == session.steam_id:
			return member.host
	return false

func other_player() -> int:
	for member in session.members:
		if member.id != session.steam_id:
			return member.id
	return 0

func map_options() -> Array[Dictionary]:
	var options: Array[Dictionary] = [{"name": "Default arena", "path": ""}]
	for path in STORAGE.list_maps():
		options.append({"name": path.get_file().get_basename(), "path": path})
	return options

func describe_map(path: String) -> Dictionary:
	if path.is_empty():
		return {"name": "", "hash": "default-movement-v1", "pieces": []}
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 16000000:
		return {}
	var raw := file.get_as_text()
	var data: Variant = JSON.parse_string(raw)
	if not data is Dictionary or data.get("version") != 1 or not DOC.valid(data.get("pieces")):
		return {}
	if not DOC.issues(data.pieces).is_empty():
		return {}
	return {"name": path.get_file(), "hash": raw.sha256_text(), "pieces": data.pieces}

func start_test(path: String) -> void:
	if state != "idle" or not session.all_ready() or not is_host():
		return
	map_info = describe_map(path)
	if map_info.is_empty():
		announce("This map is missing or not ready for 1v1.")
		return
	host = true
	peer = other_player()
	token = str(Time.get_ticks_usec()) + "-" + str(randi())
	state = "preparing"
	last_received = Time.get_ticks_msec()
	last_input = -1
	sequence = 0
	announce("Checking the guest's map...")
	send_packet({"type": "prepare", "map": map_info.name, "hash": map_info.hash,"physics_hz":Engine.physics_ticks_per_second}, true)

func announce(text: String) -> void:
	session.message = text
	session.status_changed.emit()

func send_packet(data: Dictionary, reliable: bool) -> bool:
	if peer == 0 or not session.initialized:
		return false
	data["protocol"] = PROTOCOL
	data["lobby"] = session.lobby_id
	data["token"] = token
	var result: int = session.steam.call("sendMessageToUser", peer, var_to_bytes(data), 8 if reliable else 0, CONTROL_CHANNEL if reliable else STATE_CHANNEL)
	if result != 1:
		stop("Steam could not send game data (result %d). Try starting again." % result, false)
		return false
	return true

func _process(_delta: float) -> void:
	if not session.initialized:
		return
	var steam: Object = session.steam
	if not steam.is_connected("network_messages_session_request", _session_request):
		steam.connect("network_messages_session_request", _session_request)
	for channel in [CONTROL_CHANNEL, STATE_CHANNEL]:
		for packet in steam.call("receiveMessagesOnChannel", channel, 64):
			if int(packet.get("identity", 0)) != other_player() or other_player() == 0:
				continue
			var bytes: PackedByteArray = packet.get("payload", PackedByteArray())
			if bytes.size() > 16000 or bytes.is_empty():
				continue
			var data: Variant = bytes_to_var(bytes) # Object decoding is disabled.
			if data is Dictionary:
				receive_packet(int(packet.identity), data)
	if state == "idle":
		return
	if Time.get_ticks_msec() - last_received > 15000:
		stop("Game connection timed out. Check the other PC and try again.")
		return
	if state == "playing" and not is_instance_valid(arena):
		stop("1v1 ended.")

func _session_request(id: int) -> void:
	if session.lobby_id != 0 and id == other_player():
		session.steam.call("acceptSessionWithUser", id)

func receive_packet(sender: int, data: Dictionary) -> void:
	if sender == 0 or sender != other_player() or data.get("protocol") != PROTOCOL or data.get("lobby") != session.lobby_id:
		return
	var kind: String = str(data.get("type", ""))
	if kind == "prepare" and not is_host() and state == "idle" and session.all_ready():
		if not data.get("map") is String or not data.get("hash") is String or not data.get("token") is String:
			return
		host = false
		peer = sender
		token = data.token
		if data.get("physics_hz") != Engine.physics_ticks_per_second:
			send_packet({"type":"reject"},true)
			announce("Physics settings differ. Both PCs need the same updated build.")
			return
		map_info = {}
		for option in map_options():
			if option.path.get_file() == data.map:
				var candidate := describe_map(option.path)
				if candidate.get("hash") == data.hash:
					map_info = candidate
		if map_info.is_empty():
			send_packet({"type": "reject"}, true)
			announce("Map mismatch. Copy the host's saved map into your maps folder on this PC, then retry.")
			return
		state = "preparing"
		last_received = Time.get_ticks_msec()
		last_snapshot = -1
		sequence = 0
		announce("Map verified. Waiting for the host...")
		send_packet({"type": "prepared"}, true)
		return
	if state == "idle" or sender != peer or data.get("token") != token:
		return
	last_received = Time.get_ticks_msec()
	match kind:
		"reject":
			if host: stop("Guest's map differs. Both PCs need the same map file.", false)
		"prepared":
			if host and state == "preparing":
				state = "loading"
				if send_packet({"type": "begin"}, true): load_arena()
		"begin":
			if not host and state == "preparing":
				state = "loading"
				load_arena()
		"loaded":
			if host and state == "loading":
				var loading_token := token
				var transition := get_node("/root/LevelTransition")
				while state == "loading" and token == loading_token and (transition.phase != "idle" or not is_instance_valid(arena)):
					await get_tree().process_frame
				if state != "loading" or token != loading_token:
					return
				state = "playing"
				arena.begin_match()
				send_packet({"type": "go"}, true)
		"go":
			if not host and state == "loading":
				state = "playing"
				arena.begin_match()
		"input":
			if host and state == "playing" and is_instance_valid(arena): arena.receive_input(data)
		"snapshot":
			if not host and state in ["loading", "playing"] and is_instance_valid(arena): arena.receive_snapshot(data)
		"action":
			if host and state == "playing" and is_instance_valid(arena): arena.receive_action(data)
		"combat":
			if not host and state in ["loading", "playing"] and is_instance_valid(arena): arena.receive_combat(data)
		"stop":
			var departed: bool = data.get("left_lobby", false) == true
			stop("The other player left the 1v1." if departed else "The other player ended the 1v1.", false, departed and not host)

func load_arena() -> void:
	await get_node("/root/LevelTransition").change_to_node(_build_online_arena)
	if not host and state in ["loading", "playing"] and is_instance_valid(arena):
		send_packet({"type": "loaded"}, true)

func _build_online_arena() -> Node:
	# A disconnect while the curtain is opening cancels the pending arena.
	if state != "loading":
		return null
	var map: Node3D
	if map_info.name.is_empty():
		map = Node3D.new()
	else:
		map = DOC.build(map_info.pieces)
	map.set_script(load("res://scripts/network/online_arena.gd"))
	map.authored_map = not map_info.name.is_empty()
	arena = map
	return map

func leave_match() -> void:
	stop("You left the 1v1.", true, true)

func stop(reason: String, tell_peer := true, leave_session := false) -> void:
	if tell_peer and state != "idle":
		# Send without recursive error handling during teardown.
		var packet := {"type":"stop", "protocol":PROTOCOL, "lobby":session.lobby_id, "token":token, "left_lobby":leave_session}
		session.steam.call("sendMessageToUser", peer, var_to_bytes(packet), 8, CONTROL_CHANNEL)
	# Keep the transport alive while both users stay in the same lobby. Closing
	# immediately after sending the stop packet can discard that queued message.
	if peer != 0 and session.initialized and (leave_session or session.lobby_id == 0 or session.members.size() != 2):
		session.steam.call("closeSessionWithUser", peer)
	state = "idle"
	token = ""
	peer = 0
	if leave_session and session.lobby_id != 0:
		session.leave_lobby()
	elif session.lobby_id != 0:
		session.reset_match_readiness()
	if is_instance_valid(arena):
		arena = null
		get_tree().paused = false
		get_node("/root/LevelTransition").change_level.call_deferred(return_scene)
	announce(reason)
