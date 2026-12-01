extends Node3D
## Two persistent local actors; Tab transfers control without moving either actor.
const PLAYER := preload("res://scenes/player/first_person_player.tscn")
const AVATAR := preload("res://scripts/player/animation/world_character.gd")
const DUEL_TRACK := preload("res://assets/music/telemist - envy.mp3")
const MUSIC_PLAYER := preload("res://scripts/audio/crossfade_music.gd")
var duel_music: Node

const DUEL_PLAYER := preload("res://scripts/player/duel_player.gd")
var player: CharacterBody3D
var opponent: CharacterBody3D
var players: Array[CharacterBody3D] = []
var status: Label
var pov_panel: PanelContainer
var pov_view: SubViewport
var pov_camera: Camera3D
var pov_title: Label
var hitboxes_visible: bool = true
var hitbox_info: Label
var active_side: int = 1
var kills: Array[int] = [0, 0]
enum MatchPhase { ACTIVE, ROUND_OVER, MATCH_OVER }
@export var authored_map: bool = false
@export_range(1, 99) var rounds_to_win: int = 5
var phase: MatchPhase = MatchPhase.ACTIVE
var round_remaining: float = 0.0
var last_winner: int = 0
var _announced_phase := -1
var _last_result_message := ""
var opponent_status: Label
var scoreboard: Control

func _ready() -> void:
	duel_music = MUSIC_PLAYER.new()
	duel_music.name = "DuelMusic"
	duel_music.stream = DUEL_TRACK
	duel_music.volume_db = linear_to_db(0.08)
	add_child(duel_music)
	if not has_method("is_online_match"):
		duel_music.start()
	if not authored_map:
		_box("Floor", Vector3(20, 1, 20), Vector3(0, -0.5, 0), Color("293344"))
		_box("North", Vector3(21, 8, 1), Vector3(0, 4, -10.5), Color("47556b"))
		_box("South", Vector3(21, 8, 1), Vector3(0, 4, 10.5), Color("47556b"))
		_box("West", Vector3(1, 8, 20), Vector3(-10.5, 4, 0), Color("34465c"))
		_box("East", Vector3(1, 8, 20), Vector3(10.5, 4, 0), Color("34465c"))
		_box("Ceiling", Vector3(21, 1, 21), Vector3(0, 8.5, 0), Color("344052"))
		var environment := WorldEnvironment.new()
		environment.environment = Environment.new()
		preload("res://scripts/maps/map_sky.gd").apply(environment.environment)
		environment.environment.background_color = Color("202936")
		environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.environment.ambient_light_color = Color("c7dcff")
		environment.environment.ambient_light_energy = 0.8
		add_child(environment)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-65, -25, 0)
		sun.light_energy = 1.4
		sun.shadow_enabled = true
		add_child(sun)
	for side in [1, 2]:
		var actor: CharacterBody3D = PLAYER.instantiate()
		actor.set_script(_player_script())
		actor.side = side
		actor.automatic_respawn = false
		actor.name = "Player%d" % side
		actor.transform = _spawn_transform(side)
		actor.get_node("Camera3D/ViewmodelRenderer").viewmodel_layer = DUEL_PLAYER.P1_WEAPON_LAYER if side == 1 else DUEL_PLAYER.P2_WEAPON_LAYER
		add_child(actor)
		players.append(actor)
		actor.eliminated.connect(_on_eliminated)
	player = players[0]
	opponent = players[1]
	player.set_controlled(true)
	var hud := CanvasLayer.new()
	hud.layer = 15
	add_child(hud)
	var score_layer := CanvasLayer.new()
	score_layer.name = "ScoreboardLayer"
	score_layer.layer = 1600 # Keep the white lives readable over the death tint.
	add_child(score_layer)
	scoreboard = preload("res://scripts/ui/duel_scoreboard.gd").new()
	scoreboard.name = "DuelScoreboard"
	score_layer.add_child(scoreboard)
	_configure_scoreboard()
	status = Label.new()
	status.hide()
	status.position = Vector2(24, 104)
	status.add_theme_font_size_override("font_size", 20)
	status.add_theme_color_override("font_shadow_color", Color.BLACK)
	status.add_theme_constant_override("shadow_offset_x", 2)
	status.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(status)
	hitbox_info = Label.new()
	hitbox_info.position = Vector2(24, 180)
	hitbox_info.add_theme_font_size_override("font_size", 16)
	hitbox_info.add_theme_color_override("font_color", Color("b9e8ee"))
	hud.add_child(hitbox_info)
	_update_hitbox_info()
	add_child(preload("res://scenes/ui/training_navigation.tscn").instantiate())
	opponent_status = Label.new()
	opponent_status.hide()
	hud.add_child(opponent_status)
	opponent_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	opponent_status.offset_left = -240
	opponent_status.offset_right = 240
	opponent_status.offset_top = -62
	opponent_status.offset_bottom = -22
	opponent_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	opponent_status.add_theme_font_size_override("font_size", 18)
	_create_pov(hud)
	_update_status()

func _player_script() -> Script:
	return DUEL_PLAYER

func _configure_scoreboard() -> void:
	pass # Local actors use P1/P2 placeholders; online overrides their Steam identities.

func _player_display_name(side: int) -> String:
	return "Player %d" % side

func _refresh_scoreboard() -> void:
	if is_instance_valid(scoreboard): scoreboard.set_score(kills, rounds_to_win)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			switch_sides()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_V:
			toggle_pov()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_H:
			toggle_hitboxes()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			if phase == MatchPhase.MATCH_OVER:
				restart_match()
			else:
				reset_round()
			get_viewport().set_input_as_handled()

func switch_sides() -> void:
	player.set_controlled(false)
	active_side = 3 - active_side
	player = players[active_side - 1]
	opponent = players[2 - active_side]
	player.set_controlled(true)
	_update_status()
	_sync_pov()

func reset_round() -> void:
	phase = MatchPhase.ACTIVE
	round_remaining = 0.0
	last_winner = 0
	for actor in players:
		actor.transform = _spawn_transform(actor.side)
		actor.spawn_transform = actor.global_transform
		actor.reset_for_round()
	_update_status()
	_sync_pov()

func restart_match() -> void:
	kills.assign([0, 0])
	reset_round()

func _on_eliminated(side: int) -> void:
	if phase != MatchPhase.ACTIVE:
		return
	last_winner = 3 - side
	kills[last_winner - 1] += 1
	phase = MatchPhase.MATCH_OVER if kills[last_winner - 1] >= rounds_to_win else MatchPhase.ROUND_OVER
	round_remaining = players[side - 1].death_state.remaining
	for actor in players:
		actor.set_combat_enabled(false)
	_update_status()

func _physics_process(delta: float) -> void:
	if phase == MatchPhase.ROUND_OVER:
		round_remaining = players[2 - last_winner].death_state.remaining
		if round_remaining <= 0.0:
			reset_round()

func _update_status() -> void:
	_update_match_popup()
	_refresh_scoreboard()
	if is_instance_valid(pov_title):
		pov_title.text = "PLAYER %d POV  /  V to hide" % (3 - active_side)
	status.text = "1v1 / Controlling Player %d\nTab: swap  |  V: POV  |  H: hitboxes  |  R: reset  |  Esc: menu" % active_side

func _create_pov(hud: CanvasLayer) -> void:
	pov_panel = PanelContainer.new()
	pov_panel.name = "OpponentPOV"
	hud.add_child(pov_panel)
	pov_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pov_panel.offset_left = -344
	pov_panel.offset_right = -24
	pov_panel.offset_top = 64
	pov_panel.offset_bottom = 270
	pov_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("111b2b")
	style.border_color = Color("59d5e8")
	style.set_border_width_all(2)
	style.set_content_margin_all(4)
	pov_panel.add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pov_panel.add_child(content)
	pov_title = Label.new()
	pov_title.add_theme_font_size_override("font_size", 14)
	content.add_child(pov_title)
	var container := TextureRect.new()
	container.custom_minimum_size = Vector2(308, 174)
	container.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	container.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(container)
	pov_view = SubViewport.new()
	pov_view.name = "OpponentViewport"
	pov_view.tree_exiting.connect(_release_pov_layers)
	pov_view.size = Vector2i(get_viewport().get_visible_rect().size)
	pov_view.world_3d = get_world_3d()
	pov_view.gui_disable_input = true
	pov_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(pov_view)
	container.texture = pov_view.get_texture()
	pov_camera = Camera3D.new()
	pov_camera.name = "OpponentCamera"
	pov_camera.fov = 90
	pov_camera.near = 0.05
	pov_camera.cull_mask = 1 | AVATAR.LOCAL_BODY_LAYER
	pov_view.add_child(pov_camera)
	pov_camera.current = true
	pov_panel.hide()
	_sync_pov()

func _release_pov_layers() -> void:
	for actor in players:
		if is_instance_valid(actor) and actor.is_inside_tree():
			actor.set_preview_viewport(null)

func toggle_pov() -> void:
	pov_panel.visible = not pov_panel.visible
	pov_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if pov_panel.visible else SubViewport.UPDATE_DISABLED
	_sync_pov()

func _process(_delta: float) -> void:
	_refresh_scoreboard()
	_update_match_popup()
	if is_instance_valid(opponent_status):
		var blade = opponent.get_node("Camera3D/BladeHolder")
		var gun = opponent.get_node("Camera3D/WeaponHolder")
		var state := "READY"
		if not opponent.is_aim_target_active():
			state = "ROUND OVER"
		elif gun.sequence_active:
			state = "DRAWING REVOLVER" if gun.is_aiming() else "FIRING"
		elif blade.parry_active:
			state = "PARRY"
		elif blade.parry_success_active:
			state = "PARRY SUCCESS"
		elif blade.swing_active:
			state = "SWORD WINDUP" if blade.swing_elapsed < blade.HIT_SECONDS else "SWORD SWING"
		opponent_status.text = "P%d / %d HP / %s" % [opponent.side, int(opponent.health), state]
	if is_instance_valid(hitbox_info) and hitboxes_visible:
		_update_hitbox_info()
	if is_instance_valid(pov_camera) and pov_panel.visible:
		_sync_pov()

func _match_result_followup() -> String:
	return "PRESS R FOR A REMATCH"

func _popup_context() -> String:
	return "duel:%d" % get_instance_id()

func _reading_seconds(message: String, minimum: float, maximum: float) -> float:
	return clampf(0.65 + float(message.length()) * 0.055, minimum, maximum)

func _exit_tree() -> void:
	get_node("/root/Popups").dismiss(_popup_context())

func _round_start_message() -> String:
	var player_one_last_life := rounds_to_win - kills[1] == 1
	var player_two_last_life := rounds_to_win - kills[0] == 1
	if player_one_last_life and player_two_last_life:
		return "SUDDEN DEATH"
	if player_one_last_life or player_two_last_life:
		return "MATCH POINT"
	return "ROUND %d" % (kills[0] + kills[1] + 1)

func _update_match_popup() -> void:
	# Replace obsolete phase messages instead of letting old results pile up.
	if _announced_phase == phase:
		return
	var previous := _announced_phase
	_announced_phase = phase
	var popups := get_node("/root/Popups")
	var context := _popup_context()
	popups.dismiss(context)
	match phase:
		MatchPhase.ROUND_OVER:
			_last_result_message = "%s WINS THE ROUND" % _player_display_name(last_winner)
			popups.notify(_last_result_message, _reading_seconds(_last_result_message, 1.5, 2.5), context)
		MatchPhase.MATCH_OVER:
			_last_result_message = "%s WINS THE MATCH" % _player_display_name(last_winner)
			popups.notify(_last_result_message, _reading_seconds(_last_result_message, 2.0, 3.5), context)
			var followup := _match_result_followup()
			popups.notify(followup, 0.75 if followup == "RETURNING TO LOBBY..." else 1.5, context)
		MatchPhase.ACTIVE:
			if previous == MatchPhase.ROUND_OVER:
				popups.notify(_round_start_message(), 0.9, context)

func toggle_hitboxes() -> void:
	hitboxes_visible = not hitboxes_visible
	for actor in players:
		actor.set_hitbox_debug(hitboxes_visible)
	hitbox_info.visible = hitboxes_visible

func _update_hitbox_info() -> void:
	var lines := PackedStringArray(["ACTUAL COLLISION CAPSULES / P1 cyan, P2 amber / H to hide"])
	for actor in players:
		var capsule: CapsuleShape3D = actor.collision.shape
		lines.append("P%d: height %.3f | radius %.3f | width %.3f units%s" % [actor.side, capsule.height, capsule.radius, capsule.radius * 2.0, " / disabled" if actor.collision.disabled else ""])
	hitbox_info.text = "\n".join(lines)

func _sync_pov() -> void:
	if not is_instance_valid(pov_camera):
		return
	pov_view.size = Vector2i(get_viewport().get_visible_rect().size).max(Vector2i.ONE)
	player.set_preview_viewport(null)
	opponent.set_preview_viewport(pov_view if pov_panel.visible else null)
	pov_camera.global_transform = opponent.camera.global_transform
	pov_camera.fov = opponent.camera.fov
	pov_camera.near = opponent.camera.near
	pov_camera.far = opponent.camera.far
	pov_camera.keep_aspect = opponent.camera.keep_aspect
	pov_camera.h_offset = opponent.camera.h_offset
	pov_camera.v_offset = opponent.camera.v_offset
	pov_camera.attributes = opponent.camera.attributes
	pov_camera.cull_mask = 1 | (AVATAR.LOCAL_BODY_LAYER if player.side == 1 else AVATAR.REMOTE_BODY_LAYER)

func _box(title: String, size: Vector3, center: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.position = center
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	box.material = material
	mesh.mesh = box
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)






func _spawn_transform(side: int) -> Transform3D:
	if authored_map:
		var marker := get_node_or_null("Spawns/Player%d" % side) as Marker3D
		if marker != null:
			var spawn := global_transform.affine_inverse() * marker.global_transform
			spawn.basis = spawn.basis.orthonormalized()
			return spawn
	return Transform3D(Basis(Vector3.UP, 0.0 if side == 1 else PI), Vector3(0, 0.05, 5 if side == 1 else -5))

