extends SceneTree

var failures := 0

class AvatarSteam extends RefCounted:
	var requests := 0
	func getPlayerAvatar(_size: int, _id: int) -> void: requests += 1

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func run() -> void:
	check(Engine.has_singleton("Steam"), "Official Steam native extension must load")
	if Engine.has_singleton("Steam"):
		var steam := Engine.get_singleton("Steam")
		for method in ["steamInitEx", "run_callbacks", "getPersonaName", "getSteamID", "steamShutdown", "getPlayerAvatar"]:
			check(steam.has_method(method), "Steam backend must provide " + method)
	var session := root.get_node("SteamSession")
	check(not session.initialized, "Steam must not connect during offline startup")
	check(not session.is_processing(), "Callbacks should wait for initialization")
	change_scene_to_file("res://scenes/ui/training_select.tscn")
	await process_frame
	await process_frame
	current_scene.get_node("Center/Content/OnlineButton").pressed.emit()
	await process_frame
	await process_frame
	check(not current_scene.connect_button.disabled, "Connection button should allow retry")
	# Exercise UI states without depending on a signed-in Steam client.
	session.message = "Steam connection failed: test failure"
	session.status_changed.emit()
	check(current_scene.status.text.contains("test failure"), "Initialization errors should be visible")
	session.initialized = true
	var avatar_steam := AvatarSteam.new()
	session.steam = avatar_steam
	session.persona_name = "Test player"
	session.steam_id = 123
	session.message = "Connected as Test player"
	session.status_changed.emit()
	check(current_scene.connect_button.disabled, "Successful initialization should prevent duplicate init")
	check(current_scene.status.text.contains("123"), "Connected screen should display Steam identity")
	check(avatar_steam.requests == 1, "Profile should request its avatar once")
	session.request_avatar(123)
	check(avatar_steam.requests == 1, "Pending avatar requests must not be repeated")
	session._on_avatar_loaded(123, 2, PackedByteArray([1,2,3]))
	check(not session.avatars.has(123), "Malformed image data must keep the placeholder")
	var pixels := PackedByteArray()
	pixels.resize(16)
	pixels.fill(255)
	session._on_avatar_loaded(123, 2, pixels)
	check(session.avatars.has(123) and current_scene.own_avatar.texture != null, "Loaded RGBA avatars should update the profile asynchronously")
	check(session.request_avatar(123).get_width() == 2 and avatar_steam.requests == 1, "Loaded avatar should be cached")
	session.members.assign([{"id":123,"name":"Host","host":true,"ready":false},{"id":456,"name":"Guest","host":false,"ready":true}])
	session.status_changed.emit()
	session._on_avatar_loaded(456, 2, pixels)
	check(current_scene.avatar_views.size() == 2 and current_scene.avatar_views[456].texture != null, "Lobby rows should show each member's own avatar")
	session.status_changed.emit()
	check(avatar_steam.requests == 2, "Lobby readiness refresh must reuse cached avatars")
	session.members.clear()
	session.initialized = false
	change_scene_to_file("res://scenes/ui/training_select.tscn")
	await process_frame
	await process_frame
	check(current_scene.name == "TrainingSelect", "Setup should allow returning to local modes")
	print("Steam setup: %d failures" % failures)
	quit(1 if failures else 0)
