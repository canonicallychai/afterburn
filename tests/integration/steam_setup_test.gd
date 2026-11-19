extends SceneTree

var failures := 0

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
		for method in ["steamInitEx", "run_callbacks", "getPersonaName", "getSteamID", "steamShutdown"]:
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
	session.persona_name = "Test player"
	session.steam_id = 123
	session.message = "Connected as Test player"
	session.status_changed.emit()
	check(current_scene.connect_button.disabled, "Successful initialization should prevent duplicate init")
	check(current_scene.status.text.contains("123"), "Connected screen should display Steam identity")
	session.initialized = false
	change_scene_to_file("res://scenes/ui/training_select.tscn")
	await process_frame
	await process_frame
	check(current_scene.name == "TrainingSelect", "Setup should allow returning to local modes")
	print("Steam setup: %d failures" % failures)
	quit(1 if failures else 0)
