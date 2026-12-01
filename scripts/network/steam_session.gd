extends Node
## Steam connection setup only. Match networking is added separately.
signal status_changed
signal avatar_changed(id: int)
var avatars: Dictionary = {}
var avatar_requests: Dictionary = {}

const TEST_APP_ID := 480
var steam: Object
var initialized := false
var persona_name := ""
var steam_id: int = 0
var message := "Open Steam, then click Connect to Steam."
const LOBBY_GAME := "afterburn-dev-1v1"
const PROTOCOL := "4"
var lobby_id: int = 0
var members: Array[Dictionary] = []
var busy := false
var pending_id: int = 0
var creating := false
var deadline := 0
var local_ready := false

func _ready() -> void:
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
		if busy and Time.get_ticks_msec() > deadline:
			busy = false
			creating = false
			pending_id = 0
			message = "Lobby request timed out. Please retry."
			status_changed.emit()

func _exit_tree() -> void:
	if initialized:
		if lobby_id != 0:
			steam.call("leaveLobby", lobby_id)
		steam.call("steamShutdown")

func bind_lobby_signals() -> void:
	for entry in [["lobby_created", _on_created], ["lobby_joined", _on_joined],
		["lobby_chat_update", _on_members_changed], ["lobby_data_update", _on_data_changed],
		["join_requested", _on_invite], ["lobby_kicked", _on_kicked],
		["avatar_loaded", _on_avatar_loaded], ["persona_state_change", _on_persona_changed]]:
		if not steam.is_connected(entry[0], entry[1]):
			steam.connect(entry[0], entry[1])

func host_lobby() -> void:
	if not initialized or busy or lobby_id != 0:
		return
	busy = true
	creating = true
	deadline = Time.get_ticks_msec() + 20000
	message = "Creating a two-player lobby..."
	status_changed.emit()
	steam.call("createLobby", 1, 2) # Friends-only, two members.

func join_lobby_text(value: String) -> void:
	var cleaned := value.strip_edges()
	if not cleaned.is_valid_int() or cleaned.to_int() <= 0:
		message = "Enter a valid numeric lobby ID."
		status_changed.emit()
		return
	join_lobby(cleaned.to_int())

func join_lobby(id: int) -> void:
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
	# LobbyEnter follows LobbyCreated; keep pending until it arrives.

func _on_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if not busy or id != pending_id:
		if response == 1 and id != lobby_id:
			steam.call("leaveLobby", id)
		return
	busy = false
	creating = false
	pending_id = 0
	if response != 1:
		message = "Could not join lobby (Steam response %d). It may be full or closed." % response
		status_changed.emit()
		return
	if str(steam.call("getLobbyData", id, "game")) != LOBBY_GAME or str(steam.call("getLobbyData", id, "protocol")) != PROTOCOL:
		steam.call("leaveLobby", id)
		message = "This is not a compatible Afterburn lobby. Check that both PCs have the same build."
		status_changed.emit()
		return
	lobby_id = id
	local_ready = false
	steam.call("setLobbyMemberData", id, "ready", "0")
	message = "Lobby joined. Invite your friend and mark yourselves ready."
	refresh_members()

func leave_lobby() -> void:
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
	message = "Steam invite dialog requested. If it does not open, share the lobby ID instead."
	status_changed.emit()

func toggle_ready() -> void:
	if lobby_id == 0:
		return
	local_ready = not local_ready
	steam.call("setLobbyMemberData", lobby_id, "ready", "1" if local_ready else "0")
	refresh_members()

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
	members.clear()
	for index in int(steam.call("getNumLobbyMembers", lobby_id)):
		var id := int(steam.call("getLobbyMemberByIndex", lobby_id, index))
		members.append({"id": id, "name": str(steam.call("getFriendPersonaName", id)),
			"host": id == owner, "ready": local_ready if id == steam_id else str(steam.call("getLobbyMemberData", lobby_id, id, "ready")) == "1"})
		request_avatar(id)
	status_changed.emit()

func all_ready() -> bool:
	return members.size() == 2 and members[0].ready and members[1].ready

func _on_members_changed(id: int, _changed: int, _actor: int, _state: int) -> void:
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
	join_lobby(id)

func _on_kicked(id: int, _admin: int, _disconnected: bool) -> void:
	if id == lobby_id:
		leave_lobby()
		message = "Steam disconnected you from the lobby."
		status_changed.emit()

func request_avatar(id: int) -> Texture2D:
	if initialized and is_instance_valid(steam) and id > 0 and not avatar_requests.has(id) and steam.has_method("getPlayerAvatar"):
		avatar_requests[id] = true
		steam.call("getPlayerAvatar", 2, id) # Medium (64 px), delivered asynchronously.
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
