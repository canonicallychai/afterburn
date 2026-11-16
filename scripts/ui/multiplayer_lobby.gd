extends Control

const MENU_SCENE := "res://scenes/ui/training_select.tscn"

@onready var ip_input: LineEdit = %IPInput
@onready var status_label: Label = %StatusLabel
@onready var players_label: Label = %PlayersLabel

func _ready() -> void:
	call_deferred("_force_mouse_visible")
	
	%HostButton.pressed.connect(_on_host_pressed)
	%JoinButton.pressed.connect(_on_join_pressed)
	%DisconnectButton.pressed.connect(_on_disconnect_pressed)
	%BackButton.pressed.connect(_on_back_pressed)
	
	NetworkManager.status_changed.connect(_on_status_changed)
	NetworkManager.player_count_changed.connect(_on_player_count_changed)
	
	_refresh_ui()

func _force_mouse_visible() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_host_pressed() -> void:
	var result: Error = NetworkManager.host_game()
	if result != OK:
		status_label.text = "Could not host. Error: %d" % result
	_refresh_ui()

func _on_join_pressed() -> void:
	var result: Error = NetworkManager.join_game(ip_input.text)
	if result != OK:
		status_label.text = "Could not join. Error: %d" % result
	_refresh_ui()

func _on_disconnect_pressed() -> void:
	NetworkManager.disconnect_game()
	_refresh_ui()

func _on_back_pressed() -> void:
	if NetworkManager.session_active():
		NetworkManager.disconnect_game()
	get_tree().change_scene_to_file(MENU_SCENE)

func _on_status_changed(message: String) -> void:
	status_label.text = message
	_refresh_ui()

func _on_player_count_changed(count: int) -> void:
	players_label.text = "Players: %d / 2" % count

func _refresh_ui() -> void:
	var active: bool = NetworkManager.session_active()
	%HostButton.disabled = active
	%JoinButton.disabled = active
	%DisconnectButton.disabled = not active
	ip_input.editable = not active
	players_label.text = ("Players: %d / 2" % NetworkManager.player_count)
