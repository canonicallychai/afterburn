extends SceneTree

const SELECT_SCENE := "res://scenes/ui/training_select.tscn"
const SETUP_SCENE := "res://scenes/ui/steam_setup.tscn"
var failures := 0

class AvatarSteam extends RefCounted:
	var requests := 0
	func getPlayerAvatar(_size: int, _id: int) -> void: requests += 1
	func leaveLobby(_id: int) -> void: pass
	func steamShutdown() -> void: pass

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		failures += 1
	return ok

func run() -> void:
	check(Engine.has_singleton("Steam"), "Official Steam native extension must load")
	if Engine.has_singleton("Steam"):
		var steam := Engine.get_singleton("Steam")
		for method in ["steamInitEx", "run_callbacks", "getPersonaName", "getSteamID", "steamShutdown", "getPlayerAvatar"]:
			check(steam.has_method(method), "Steam backend must provide " + method)
	var session := root.get_node("SteamSession")
	check(not session.initialized, "Steam must not connect during offline startup")
	check(not session.is_processing(), "Callbacks should wait for initialization")
	# The avatar fixture does not implement the match transport.
	root.get_node("SteamMatch").set_process(false)
	if not check(change_scene_to_file(SELECT_SCENE) == OK, "Training selector loads"):
		quit(1)
		return
	await scene_changed
	var online := current_scene.get_node_or_null("Center/Content/OnlineButton") as Button
	if not check(online != null, "Training selector offers Steam setup"):
		quit(1)
		return
	var transition := root.get_node("LevelTransition")
	online.pressed.emit()
	if transition.phase != "idle":
		await transition.finished
	if not check(current_scene != null and current_scene.scene_file_path == SETUP_SCENE, "Online button opens Steam setup"):
		quit(1)
		return
	var setup = current_scene
	if not check(is_instance_valid(setup.connect_button) and is_instance_valid(setup.status) and is_instance_valid(setup.own_avatar), "Steam setup controls are initialized"):
		quit(1)
		return
	check(not setup.connect_button.disabled, "Connection button should allow retry")
	# Exercise UI states without depending on a signed-in Steam client.
	session.message = "Steam connection failed: test failure"
	session.status_changed.emit()
	check(setup.status.text.contains("test failure") and not setup.connect_button.disabled, "Initialization errors should be visible and allow retry")
	session.initialized = true
	var avatar_steam := AvatarSteam.new()
	session.steam = avatar_steam
	session.persona_name = "Test player"
	session.steam_id = 123
	session.message = "Connected as Test player"
	session.status_changed.emit()
	check(setup.connect_button.disabled, "Successful initialization should prevent duplicate init")
	check(setup.status.text.contains("123"), "Connected screen should display Steam identity")
	check(avatar_steam.requests == 1, "Profile should request its avatar once")
	session.request_avatar(123)
	check(avatar_steam.requests == 1, "Pending avatar requests must not be repeated")
	session._on_avatar_loaded(123, 2, PackedByteArray([1,2,3]))
	check(not session.avatars.has(123), "Malformed image data must keep the placeholder")
	var pixels := PackedByteArray()
	pixels.resize(16)
	pixels.fill(255)
	session._on_avatar_loaded(123, 2, pixels)
	check(session.avatars.has(123) and setup.own_avatar.texture != null, "Loaded RGBA avatars should update the profile asynchronously")
	var cached: Texture2D = session.request_avatar(123)
	check(cached != null and cached.get_width() == 2 and avatar_steam.requests == 1, "Loaded avatar should be cached")
	session.lobby_id = 900
	session.lobby_code = "0123"
	session.members.assign([{"id":123,"name":"Host","host":true,"ready":false},{"id":456,"name":"Guest","host":false,"ready":true}])
	session.status_changed.emit()
	session._on_avatar_loaded(456, 2, pixels)
	var guest_avatar := setup.avatar_views.get(456) as TextureRect
	check(setup.lobby_panel.visible and setup.avatar_views.size() == 2 and guest_avatar != null and guest_avatar.texture == session.avatars.get(456) and guest_avatar.texture != null, "Visible lobby rows should show each member's own avatar")
	session.status_changed.emit()
	check(avatar_steam.requests == 2, "Lobby readiness refresh must reuse cached avatars")
	var back := setup.find_child("BackButton", true, false) as Button
	if not check(back != null, "Steam setup has a Back button"):
		quit(1)
		return
	back.pressed.emit()
	# A successful scene change clears current_scene before scene_changed emits.
	if current_scene == null:
		await scene_changed
	check(current_scene != null and current_scene.scene_file_path == SELECT_SCENE, "Setup Back returns to local modes")
	check(session.lobby_id == 0, "Setup Back leaves the lobby")
	session.initialized = false
	print("Steam setup: %d failures" % failures)
	quit(1 if failures else 0)
