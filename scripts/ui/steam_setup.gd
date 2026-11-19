extends Control

var status: Label
var connect_button: Button
var host_button: Button
var join_button: Button
var lobby_input: LineEdit
var lobby_panel: VBoxContainer
var lobby_label: Label
var members_label: Label
var ready_button: Button
var ready_status: Label
@onready var session: Node = get_node("/root/SteamSession")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var background := ColorRect.new()
	background.color = Color("0b1220")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 20)
	scroll.add_child(content)
	var title := Label.new()
	title.text = "ONLINE 1v1 / STEAM LOBBY"
	title.add_theme_font_size_override("font_size", 32)
	content.add_child(title)
	var instructions := Label.new()
	instructions.text = "Connect to Steam, then host or join your friend's lobby.\nBoth PCs need the same Afterburn build and separate Steam accounts.\nThis step tests lobbies and readiness. Online matches are not available yet."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(instructions)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	connect_button = Button.new()
	connect_button.text = "Connect to Steam"
	connect_button.custom_minimum_size.y = 50
	connect_button.pressed.connect(session.connect_steam)
	content.add_child(connect_button)
	host_button = add_button(content, "Host 1v1 lobby", session.host_lobby)
	lobby_input = LineEdit.new()
	lobby_input.placeholder_text = "Paste your friend's lobby ID"
	content.add_child(lobby_input)
	lobby_input.text_submitted.connect(func(value): session.join_lobby_text(value))
	join_button = add_button(content, "Join by Lobby ID", func(): session.join_lobby_text(lobby_input.text))
	lobby_panel = VBoxContainer.new()
	lobby_panel.add_theme_constant_override("separation", 12)
	content.add_child(lobby_panel)
	lobby_label = Label.new()
	lobby_panel.add_child(lobby_label)
	add_button(lobby_panel, "Copy Lobby ID", func(): DisplayServer.clipboard_set(str(session.lobby_id)))
	add_button(lobby_panel, "Invite Friend", session.invite_friend)
	members_label = Label.new()
	lobby_panel.add_child(members_label)
	ready_button = add_button(lobby_panel, "Ready", session.toggle_ready)
	ready_status = Label.new()
	ready_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lobby_panel.add_child(ready_status)
	add_button(lobby_panel, "Leave Lobby", session.leave_lobby)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size.y = 50
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn"))
	content.add_child(back)
	session.status_changed.connect(refresh)
	refresh()
	connect_button.grab_focus()

func add_button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func refresh() -> void:
	status.text = session.message
	if session.initialized:
		status.text += "\nSteam ID: %d" % session.steam_id
	connect_button.disabled = session.initialized
	var in_lobby: bool = session.lobby_id != 0
	host_button.disabled = not session.initialized or session.busy or in_lobby
	join_button.disabled = host_button.disabled
	lobby_input.editable = not host_button.disabled
	lobby_panel.visible = in_lobby
	lobby_label.text = "Lobby ID: %d / %d of 2 players" % [session.lobby_id, session.members.size()]
	var lines := PackedStringArray()
	for member in session.members:
		lines.append("%s%s / %s" % [member.name, " (Host)" if member.host else "", "Ready" if member.ready else "Not ready"])
	members_label.text = "\n".join(lines)
	ready_button.text = "Cancel Ready" if session.local_ready else "Ready"
	ready_status.text = "Both players ready. Next step: connect gameplay." if session.all_ready() else "Waiting for two ready players."
