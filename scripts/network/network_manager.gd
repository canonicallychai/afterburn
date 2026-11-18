extends Node

signal status_changed(message: String)
signal player_count_changed(count: int)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal session_ended(reason: String)

const PORT: int = 7000
const MAX_REMOTE_CLIENTS: int = 1

var player_count: int = 0
var is_host: bool = false

var _peer: ENetMultiplayerPeer

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	
func session_active() -> bool:
	return _peer != null

func host_game() -> Error:
	if session_active():
		return ERR_ALREADY_IN_USE
	var new_peer := ENetMultiplayerPeer.new()
	var result := new_peer.create_server(PORT, MAX_REMOTE_CLIENTS)
	if result != OK:
		status_changed.emit("Hosting failed: error %d" % result)
		return result
	_peer = new_peer
	multiplayer.multiplayer_peer = _peer
	
	is_host = true
	_set_player_count(1)
	
	status_changed.emit("Hosting on port %d. Waiting..." % PORT)
	return OK

func join_game(ip_address: String) -> Error:
	if session_active():
		return ERR_ALREADY_IN_USE
	var address := ip_address.strip_edges()
	if address.is_empty():
		return ERR_INVALID_PARAMETER
	
	var new_peer := ENetMultiplayerPeer.new()
	var result := new_peer.create_client(address, PORT)
	
	if result != OK:
		status_changed.emit("Connection error: %d" % result)
		return result
	
	_peer = new_peer
	multiplayer.multiplayer_peer = _peer
	is_host = false
	_set_player_count(0)
	
	status_changed.emit("Connecting to %s..." % address)
	return OK

func _set_player_count(count: int) -> void:
	player_count = count
	player_count_changed.emit(count)

func _on_peer_connected(peer_id: int) -> void:
	peer_joined.emit(peer_id)
	if is_host:
		_set_player_count(1 + multiplayer.get_peers().size())
		status_changed.emit("Opponent connected!")

func _on_peer_disconnected(peer_id: int) -> void:
	peer_left.emit(peer_id)
	if is_host:
		_set_player_count(1 + multiplayer.get_peers().size())
		status_changed.emit("Opponent disconnected.")

func _on_connected_to_server() -> void:
	#set for 2 player lobby. will need to adjust depending if we want bigger lobbies
	_set_player_count(2)
	status_changed.emit("Connected to host!")

func disconnect_game() -> void:
	_end_session("Disconnected.")

func _end_session(reason: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _peer != null:
		_peer.close()
	
	_peer = null
	is_host = false
	_set_player_count(0)
	
	status_changed.emit(reason)
	session_ended.emit(reason)

func _on_connection_failed() -> void:
	_end_session("Connection failed.")

func _on_server_disconnected() -> void:
	_end_session("Host disconnected.")
