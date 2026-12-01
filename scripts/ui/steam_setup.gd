extends Control

var status: Label
var connect_button: Button
var host_button: Button
var join_button: Button
var lobby_input: LineEdit
var lobby_panel: VBoxContainer
var lobby_label: Label
var members_list: VBoxContainer
var avatar_views: Dictionary = {}
var own_avatar: TextureRect
var own_name: Label
var own_profile: HBoxContainer
var ready_button: Button
var ready_status: Label
var map_choice: OptionButton
var map_paths: Array[String] = []
var start_button: Button
@onready var session: Node = get_node("/root/SteamSession")

func _ready() -> void:
	get_node("/root/SteamMatch").return_scene = "res://scenes/ui/steam_setup.tscn"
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
	instructions.text = "Connect to Steam, then host or join your friend's lobby.\nBoth PCs need the same Afterburn build and saved map file.\nSword, parry, revolver, and rounds are enabled. Players start with no ammo."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(instructions)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(status)
	own_profile = HBoxContainer.new()
	own_profile.add_theme_constant_override("separation", 12)
	content.add_child(own_profile)
	own_avatar = make_avatar(own_profile)
	own_name = Label.new()
	own_profile.add_child(own_name)
	connect_button = Button.new()
	connect_button.text = "Connect to Steam"
	connect_button.custom_minimum_size.y = 50
	connect_button.pressed.connect(session.connect_steam)
	content.add_child(connect_button)
	host_button = add_button(content, "Host 1v1 lobby", session.host_lobby)
	lobby_input = LineEdit.new()
	lobby_input.placeholder_text = "Enter your friend's four-digit code"
	lobby_input.max_length = 4
	content.add_child(lobby_input)
	lobby_input.text_submitted.connect(func(value): session.join_lobby_text(value))
	join_button = add_button(content, "Join by code", func(): session.join_lobby_text(lobby_input.text))
	lobby_panel = VBoxContainer.new()
	lobby_panel.add_theme_constant_override("separation", 12)
	content.add_child(lobby_panel)
	lobby_label = Label.new()
	lobby_panel.add_child(lobby_label)
	add_button(lobby_panel, "Copy Lobby Code", func(): DisplayServer.clipboard_set(session.lobby_code))
	add_button(lobby_panel, "Invite Friend", session.invite_friend)
	members_list = VBoxContainer.new()
	members_list.add_theme_constant_override("separation", 8)
	lobby_panel.add_child(members_list)
	ready_button = add_button(lobby_panel, "Ready", session.toggle_ready)
	ready_status = Label.new()
	ready_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lobby_panel.add_child(ready_status)
	map_choice = OptionButton.new()
	for option in get_node("/root/SteamMatch").map_options():
		map_choice.add_item(option.name)
		map_paths.append(option.path)
	lobby_panel.add_child(map_choice)
	start_button = add_button(lobby_panel, "Start 1v1", func(): get_node("/root/SteamMatch").start_test(map_paths[map_choice.selected]))
	add_button(lobby_panel, "Leave Lobby", session.leave_lobby)
	var back := Button.new()
	back.name = "BackButton"
	back.text = "Back"
	back.custom_minimum_size.y = 50
	back.pressed.connect(_back)
	content.add_child(back)
	session.status_changed.connect(refresh)
	session.avatar_changed.connect(update_avatar)
	refresh()
	connect_button.grab_focus()

func _back() -> void:
	if get_tree().current_scene != self:
		return

	var match_node := get_node("/root/SteamMatch")
	if match_node.state != "idle":
		match_node.stop("Match cancelled.")
	session.leave_lobby()
	get_tree().change_scene_to_file("res://scenes/ui/training_select.tscn")

func _exit_tree() -> void:
	if not is_instance_valid(session):
		return

	session.status_changed.disconnect(refresh)
	var match_node := get_node_or_null("/root/SteamMatch")
	var arena_loaded: bool = match_node != null and is_instance_valid(match_node.arena)
	if not arena_loaded and (session.lobby_id != 0 or session.busy):
		session.leave_lobby()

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
	own_profile.visible = session.initialized
	own_name.text = session.persona_name
	own_avatar.texture = session.request_avatar(session.steam_id)
	var in_lobby: bool = session.lobby_id != 0
	host_button.disabled = not session.initialized or session.busy or in_lobby
	join_button.disabled = host_button.disabled
	lobby_input.editable = not host_button.disabled
	lobby_panel.visible = in_lobby
	lobby_label.text = "Lobby code: %s / %d of 2 players" % [session.lobby_code, session.members.size()]
	avatar_views.clear()
	for child in members_list.get_children():
		members_list.remove_child(child)
		child.queue_free()
	for member in session.members:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		members_list.add_child(row)
		var picture := make_avatar(row)
		avatar_views[member.id] = picture
		picture.texture = session.request_avatar(member.id)
		var label := Label.new()
		label.text = "%s%s / %s" % [member.name, " (Host)" if member.host else "", "Ready" if member.ready else "Not ready"]
		row.add_child(label)
	ready_button.text = "Cancel Ready" if session.local_ready else "Ready"
	var match_session := get_node("/root/SteamMatch")
	ready_status.text = "Both players ready. Host can start the 1v1." if session.all_ready() else "Waiting for two ready players."
	map_choice.disabled = not match_session.is_host() or match_session.state != "idle"
	start_button.disabled = not session.all_ready() or not match_session.is_host() or match_session.state != "idle"

func make_avatar(parent: Node) -> TextureRect:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(48, 48)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("334155")
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var placeholder := Label.new()
	placeholder.text = "?"
	placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(placeholder)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(48, 48)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_child(picture)
	return picture

func update_avatar(id: int) -> void:
	if id == session.steam_id:
		own_avatar.texture = session.avatars.get(id)
	if avatar_views.has(id):
		avatar_views[id].texture = session.avatars.get(id)
