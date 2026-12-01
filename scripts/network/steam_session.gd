extends Node
## Steam connection, lobby discovery, and host-owned code admission.
signal status_changed
signal avatar_changed(id: int)
signal code_join_failed
var avatars: Dictionary = {}
var avatar_requests: Dictionary = {}

const TEST_APP_ID := 480
var steam: Object
var initialized := false
var persona_name := ""
var steam_id: int = 0
var message := "Open Steam, then click Connect to Steam."
const LOBBY_GAME := "afterburn-dev-1v1"
const PROTOCOL := "5"
const ADMISSION = preload("res://scripts/network/lobby_admission.gd")
const RAW_LOBBY_CAPACITY := 32 # Pending Steam members are not gameplay slots.
var admission: RefCounted
var _join_requests: Array[int] = []
var lobby_id: int = 0
var members: Array[Dictionary] = []
var busy := false
var pending_id: int = 0
var creating := false
var deadline := 0
var local_ready := false
var lobby_code := ""
var _code_search := ""
var _requested_code := ""
var _code_attempts := 0
var _joining_by_code := false

func _ready() -> void:
	admission = ADMISSION.new()
	admission.session = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

func connect_steam() -> void:
	if initialized:
		return
	if not Engine.has_singleton("Steam"):
		message = "Steam extension is unavailable. Restart Godot after installing GodotSteam."
		status_changed.emit()
		return
	steam = Engine.get_singleton("Steam")
	var result: Dictionary = steam.call("steamInitEx", TEST_APP_ID, false)
	if int(result.get("status", -1)) != 0:
		message = "Steam connection failed: %s. Open Steam and sign in, then retry." % result.get("verbal", "Unknown initialization error")
		status_changed.emit()
		return
	initialized = true
	bind_lobby_signals()
	persona_name = str(steam.call("getPersonaName"))
	steam_id = int(steam.call("getSteamID"))
	request_avatar(steam_id)
	set_process(true)
	message = "Connected as %s. Steam test App ID: %d." % [persona_name, TEST_APP_ID]
	status_changed.emit()

func _process(_delta: float) -> void:
	if initialized:
		steam.call("run_callbacks")
		admission.tick()
		if busy and Time.get_ticks_msec() > deadline:
			if _joining_by_code:
				fail_code_admission("Lobby request timed out. Please retry.")
			else:
				_code_search = ""
				busy = false
				creating = false
				pending_id = 0
				message = "Lobby request timed out. Please retry."
				status_changed.emit()

func _exit_tree() -> void:
	if initialized:
		if admission.pending_lobby != 0:
			steam.call("leaveLobby", admission.pending_lobby)
		if lobby_id != 0:
			steam.call("leaveLobby", lobby_id)
		steam.call("steamShutdown")

func bind_lobby_signals() -> void:
	if steam.has_signal("network_messages_session_request") and not steam.is_connected("network_messages_session_request", admission.accept_transport):
		steam.connect("network_messages_session_request", admission.accept_transport)
	for entry in [["lobby_created", _on_created], ["lobby_joined", _on_joined],
		["lobby_chat_update", _on_members_changed], ["lobby_data_update", _on_data_changed],
		["join_requested", _on_invite], ["lobby_kicked", _on_kicked],
		["avatar_loaded", _on_avatar_loaded], ["persona_state_change", _on_persona_changed]]:
		if not steam.is_connected(entry[0], entry[1]):
			steam.connect(entry[0], entry[1])
	if steam.has_signal("lobby_match_list") and not steam.is_connected("lobby_match_list", _on_code_lobbies):
		steam.connect("lobby_match_list", _on_code_lobbies)

func host_lobby() -> void:
	if not initialized or busy or lobby_id != 0:
		return
	busy = true
	creating = true
	deadline = Time.get_ticks_msec() + 20000
	message = "Creating a two-player lobby..."
	status_changed.emit()
	_code_attempts = 0
	_search_code("host", "%04d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 10000))

func join_lobby_code(code: String) -> void:
	var now := Time.get_ticks_msec()
	while not _join_requests.is_empty() and now - _join_requests[0] >= 60000:
		_join_requests.pop_front()
	if _join_requests.size() >= 5:
		message = "Too many code attempts. Wait a minute before retrying."
		status_changed.emit()
		code_join_failed.emit()
		return
	if not initialized or busy or lobby_id != 0:
		code_join_failed.emit()
		return
	if code.length() != 4 or not code.is_valid_int() or code.contains("+") or code.contains("-"):
		code_join_failed.emit()
		return
	_join_requests.append(now)
	busy = true
	creating = false
	_joining_by_code = true
	deadline = Time.get_ticks_msec() + 20000
	_search_code("join", code)

func _search_code(mode: String, code: String) -> void:
	_code_search = mode
	_requested_code = code
	message = "Creating a lobby..." if mode == "host" else "Looking up lobby code..."
	status_changed.emit()
	steam.call("addRequestLobbyListStringFilter", "game", LOBBY_GAME, 0)
	steam.call("addRequestLobbyListStringFilter", "protocol", PROTOCOL, 0)
	steam.call("addRequestLobbyListStringFilter", "code_lookup", ADMISSION.lookup(code), 0)
	steam.call("addRequestLobbyListDistanceFilter", 3) # Worldwide code lookup.
	steam.call("requestLobbyList")

func _on_code_lobbies(lobbies: Array) -> void:
	if not busy or _code_search.is_empty():
		return
	var matches: Array[int] = []
	for id in lobbies:
		if str(steam.call("getLobbyData", id, "game")) == LOBBY_GAME and str(steam.call("getLobbyData", id, "protocol")) == PROTOCOL and str(steam.call("getLobbyData", id, "code_lookup")) == ADMISSION.lookup(_requested_code):
			matches.append(int(id))
	if _code_search == "host":
		if not matches.is_empty():
			_code_attempts += 1
			if _code_attempts < 10:
				_search_code("host", "%04d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 10000))
				return
			busy = false
			creating = false
			_code_search = ""
			message = "Could not allocate a lobby code. Try HOST again."
			status_changed.emit()
			return
		lobby_code = _requested_code
		_code_search = ""
		steam.call("createLobby", 2, RAW_LOBBY_CAPACITY) # Admission still permits only two actual players.
		return
	_code_search = ""
	if matches.size() != 1:
		busy = false
		_joining_by_code = false
		message = "Invalid or unavailable lobby code."
		status_changed.emit()
		code_join_failed.emit()
		return
	busy = false
	join_lobby(matches[0], _requested_code)

func join_lobby_text(value: String) -> void:
	join_lobby_code(value.strip_edges())

func join_lobby(id: int, code: String = "") -> void:
	if not _joining_by_code or code != _requested_code or code.length() != 4:
		message = "Enter the host's four-digit code to join."
		status_changed.emit()
		return
	if not initialized or busy or lobby_id != 0 or id <= 0:
		return
	busy = true
	creating = false
	pending_id = id
	deadline = Time.get_ticks_msec() + 20000
	message = "Joining lobby..."
	status_changed.emit()
	steam.call("joinLobby", id)

func _on_created(result: int, id: int) -> void:
	if not busy or not creating:
		if result == 1 and id != lobby_id:
			steam.call("leaveLobby", id)
		return
	if result != 1:
		busy = false
		creating = false
		message = "Could not create lobby (Steam result %d)." % result
		status_changed.emit()
		return
	pending_id = id
	steam.call("setLobbyData", id, "game", LOBBY_GAME)
	steam.call("setLobbyData", id, "protocol", PROTOCOL)
	steam.call("setLobbyData", id, "host", str(steam_id))
	steam.call("setLobbyData", id, "code_lookup", ADMISSION.lookup(lobby_code))
	steam.call("setLobbyData", id, "guest", "0")
	# LobbyEnter follows LobbyCreated; keep pending until it arrives.

func _on_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if not busy or id != pending_id:
		if response == 1 and id != lobby_id:
			steam.call("leaveLobby", id)
		return
	var was_host := creating
	creating = false
	if response != 1:
		if _joining_by_code:
			fail_code_admission("Could not join lobby. It may be full or closed.")
		else:
			busy = false
			pending_id = 0
			message = "Could not join lobby (Steam response %d)." % response
			status_changed.emit()
		return
	if str(steam.call("getLobbyData", id, "game")) != LOBBY_GAME or str(steam.call("getLobbyData", id, "protocol")) != PROTOCOL or str(steam.call("getLobbyData", id, "host")) != str(steam.call("getLobbyOwner", id)):
		steam.call("leaveLobby", id)
		fail_code_admission("This is not a compatible Afterburn lobby. Both PCs need the same build.")
		return
	if was_host and int(steam.call("getLobbyOwner", id)) == steam_id:
		finish_code_admission(id, lobby_code)
	elif _joining_by_code and not _requested_code.is_empty():
		message = "Verifying lobby code with the host..."
		deadline = Time.get_ticks_msec() + 15000
		admission.begin(id, _requested_code)
		status_changed.emit()
	else:
		steam.call("leaveLobby", id)
		fail_code_admission("Enter the host's four-digit code to join.")

func finish_code_admission(id: int, code: String) -> void:
	lobby_id = id
	lobby_code = code
	busy = false
	pending_id = 0
	_joining_by_code = false
	local_ready = false
	steam.call("setLobbyMemberData", id, "ready", "0")
	message = "Lobby joined. Share the code and mark yourselves ready."
	refresh_members()

func fail_code_admission(reason: String) -> void:
	leave_lobby()
	message = reason
	status_changed.emit()
	code_join_failed.emit()

func leave_lobby() -> void:
	if admission.pending_lobby != 0:
		steam.call("leaveLobby", admission.pending_lobby)
	admission.reset()
	_code_search = ""
	_joining_by_code = false
	lobby_code = ""
	busy = false
	creating = false
	pending_id = 0
	if lobby_id != 0:
		steam.call("leaveLobby", lobby_id)
	lobby_id = 0
	members.clear()
	local_ready = false
	message = "Left lobby. You can host or join another."
	status_changed.emit()

func invite_friend() -> void:
	if lobby_id == 0:
		return
	steam.call("activateGameOverlayInviteDialog", lobby_id)
	message = "Steam invite dialog requested. Your friend must enter the lobby code to join."
	status_changed.emit()

func toggle_ready() -> void:
	if lobby_id == 0 or (int(steam.call("getLobbyOwner", lobby_id)) != steam_id and admission.guest_id != steam_id):
		return
	local_ready = not local_ready
	steam.call("setLobbyMemberData", lobby_id, "ready", "1" if local_ready else "0")
	refresh_members()

func reset_match_readiness() -> void:
	local_ready = false
	if lobby_id != 0:
		steam.call("setLobbyMemberData", lobby_id, "ready", "0")
	for member in members:
		member.ready = false
	status_changed.emit()

func refresh_members() -> void:
	if lobby_id == 0:
		return
	var host := str(steam.call("getLobbyData", lobby_id, "host"))
	var owner := int(steam.call("getLobbyOwner", lobby_id))
	if host != str(owner):
		leave_lobby()
		message = "The host left. Create or join a new lobby."
		status_changed.emit()
		return
	var ids: Array[int] = []
	for index in int(steam.call("getNumLobbyMembers", lobby_id)):
		ids.append(int(steam.call("getLobbyMemberByIndex", lobby_id, index)))
	if owner == steam_id:
		admission.sync_host(ids)
	else:
		admission.guest_id = int(str(steam.call("getLobbyData", lobby_id, "guest")).to_int())
	members.clear()
	for id in ids:
		if id != owner and id != admission.guest_id:
			continue
		members.append({"id": id, "name": str(steam.call("getFriendPersonaName", id)),
			"host": id == owner, "ready": local_ready if id == steam_id else str(steam.call("getLobbyMemberData", lobby_id, id, "ready")) == "1"})
		request_avatar(id)
	status_changed.emit()

func all_ready() -> bool:
	return members.size() == 2 and members[0].ready and members[1].ready

func _on_members_changed(id: int, _changed: int, _actor: int, _state: int) -> void:
	if id == admission.pending_lobby and id != 0:
		if str(steam.call("getLobbyOwner", id)) != str(steam.call("getLobbyData", id, "host")):
			fail_code_admission("The host left during code verification.")
		return
	if id == lobby_id:
		refresh_members()

func _on_data_changed(success: int, id: int, _member: int) -> void:
	if success == 1 and id == lobby_id:
		refresh_members()

func _on_invite(id: int, _friend: int) -> void:
	if lobby_id != 0 or busy:
		message = "Leave your current lobby before accepting another invite."
		status_changed.emit()
		return
	message = "Enter the host's four-digit code to join this lobby."
	status_changed.emit()

func _on_kicked(id: int, _admin: int, _disconnected: bool) -> void:
	if id == admission.pending_lobby and id != 0:
		fail_code_admission("Steam disconnected you during code verification.")
		return
	if id == lobby_id:
		leave_lobby()
		message = "Steam disconnected you from the lobby."
		status_changed.emit()

func request_avatar(id: int) -> Texture2D:
	if initialized and is_instance_valid(steam) and id > 0 and not avatar_requests.has(id) and steam.has_method("getPlayerAvatar"):
		avatar_requests[id] = true
		steam.call("getPlayerAvatar", 3, id) # Large (184 px), delivered asynchronously.
	return avatars.get(id)

func _on_avatar_loaded(id: int, width: int, data: PackedByteArray) -> void:
	if not avatar_requests.has(id) or width < 1 or width > 256 or data.size() != width * width * 4:
		return
	var image := Image.create_from_data(width, width, false, Image.FORMAT_RGBA8, data)
	avatars[id] = ImageTexture.create_from_image(image)
	avatar_changed.emit(id)

func _on_persona_changed(id: int, flags: int) -> void:
	var known := id == steam_id
	for member in members:
		if member.id == id:
			known = true
			member.name = str(steam.call("getFriendPersonaName", id))
	if not known: return
	if flags & 64:
		avatars.erase(id)
		avatar_requests.erase(id)
		request_avatar(id)
		avatar_changed.emit(id)
	if id == steam_id and flags & 1:
		persona_name = str(steam.call("getPersonaName"))
	status_changed.emit()
