extends SceneTree
## Audio manager: buses, saved volumes, file overrides, placeholder music,
## menu/match crossfades and the settings menu volume sliders.

var failures: int = 0
var audio: Node

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, description: String) -> void:
	if value:
		print("PASS: ", description)
	else:
		push_error(description)
		failures += 1

func peak(stream: AudioStreamWAV) -> float:
	var loudest := 0
	for i in range(0, stream.data.size() / 2, 37):
		loudest = maxi(loudest, absi(stream.data.decode_s16(i * 2)))
	return loudest / 32767.0

func player_for(track: StringName) -> AudioStreamPlayer:
	var slot: int = audio.slot_tracks.find(track)
	return audio.music_players[slot] if slot != -1 else null

func run() -> void:
	audio = root.get_node("AudioManager")
	var graphics: Node = root.get_node("GraphicsSettings")
	var original: Dictionary = audio.values.duplicate()
	var original_graphics: Dictionary = graphics.values.duplicate()
	audio.automatic_music = false
	for bus in ["SFX", "Music"]:
		var index := AudioServer.get_bus_index(bus)
		check(index > 0 and AudioServer.get_bus_send(index) == &"Master", "%s bus exists and feeds Master" % bus)
	check(audio.music_players.size() == 2 and audio.music_players.all(func(player): return player.bus == &"Music"), "Both music players route through the Music bus")

	check(audio.validate({"master": "loud", "sfx": NAN, "music": null}) == audio.DEFAULTS, "Invalid saved volumes fall back to defaults")
	var clamped: Dictionary = audio.validate({"master": 2.5, "sfx": -1.0, "music": 0.25})
	check(clamped["master"] == 1.0 and clamped["sfx"] == 0.0 and is_equal_approx(clamped["music"], 0.25), "Out-of-range volumes clamp to 0-100%")
	check(audio.apply_settings({"master": 0.5, "sfx": 0.0, "music": 0.8}, false) == OK, "Volumes apply without writing a file during the test")
	check(is_equal_approx(audio.bus_volume("master"), 0.5) and is_equal_approx(audio.bus_volume("music"), 0.8), "Bus volumes follow the linear settings")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and audio.bus_volume("sfx") == 0.0, "Zero volume mutes its bus")
	var config := ConfigFile.new()
	for key in audio.values:
		config.set_value("audio", key, audio.values[key])
	var roundtrip := ConfigFile.new()
	roundtrip.parse(config.encode_to_text())
	var restored := {}
	for key in audio.DEFAULTS:
		restored[key] = roundtrip.get_value("audio", key)
	check(audio.validate(restored) == audio.values, "Volumes survive configuration serialization")

	audio.wait_for_music()
	for track in [&"menu", &"match"]:
		var stream: AudioStreamWAV = audio.get_music_stream(track)
		check(stream != null and audio.is_placeholder_track(track), "Missing %s music uses a generated placeholder" % track)
		check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end == stream.data.size() / 2 and stream.get_length() > 6.0, "%s placeholder is a whole-buffer loop longer than six seconds" % track)
		check(peak(stream) > 0.3, "%s placeholder is audible" % track)

	var directory := "user://audio_manager_test"
	DirAccess.make_dir_recursive_absolute(directory)
	var custom := AudioStreamWAV.new()
	custom.format = AudioStreamWAV.FORMAT_16_BITS
	custom.mix_rate = 22050
	var silence := PackedByteArray()
	silence.resize(22050 * 2)
	custom.data = silence
	check(ResourceSaver.save(custom, directory.path_join("menu_music.tres")) == OK, "Test music resource can be written")
	var generated_menu: AudioStream = audio.music_streams[&"menu"]
	audio.music_directory = directory
	audio.music_streams.erase(&"menu")
	audio.placeholder_tracks.erase(&"menu")
	var loaded: AudioStream = audio.get_music_stream(&"menu")
	check(loaded is AudioStreamWAV and loaded != generated_menu and not audio.is_placeholder_track(&"menu"), "A file in the music folder replaces the placeholder")
	check(loaded.loop_mode == AudioStreamWAV.LOOP_FORWARD and loaded.loop_end == 22050, "Supplied music is set to loop")
	audio.music_directory = audio.MUSIC_DIRECTORY
	audio.music_streams[&"menu"] = generated_menu
	audio.placeholder_tracks[&"menu"] = true
	DirAccess.remove_absolute(directory.path_join("menu_music.tres"))
	DirAccess.remove_absolute(directory)

	audio.music_fade_seconds = 1.0
	audio.play_music(&"menu")
	audio.update_music(1.0)
	var menu_player := player_for(&"menu")
	check(menu_player != null and menu_player.playing and is_equal_approx(audio.music_weight(&"menu"), 1.0), "Menu music fades fully in")
	var full_db := menu_player.volume_db
	audio.play_music(&"match")
	audio.update_music(0.5)
	var match_player := player_for(&"match")
	check(match_player != null and match_player != menu_player and menu_player.playing and match_player.playing, "Starting a match keeps both tracks playing during the crossfade")
	check(is_equal_approx(audio.music_weight(&"menu"), 0.5) and is_equal_approx(audio.music_weight(&"match"), 0.5) and menu_player.volume_db < full_db - 2.5, "Halfway through, both tracks sit about 3 dB down")
	audio.play_music(&"menu")
	audio.update_music(0.25)
	check(player_for(&"menu") == menu_player and is_equal_approx(audio.music_weight(&"menu"), 0.75), "Going back mid-fade reverses the fade instead of restarting the track")
	audio.play_music(&"match")
	audio.update_music(1.0)
	check(not menu_player.playing and audio.music_weight(&"match") == 1.0 and not audio.slot_tracks.has(&"menu"), "A finished crossfade stops the outgoing track")
	audio.play_music(&"")
	audio.update_music(1.0)
	check(not audio.music_players[0].playing and not audio.music_players[1].playing, "An empty track fades all music out")

	var plain := Node.new()
	root.add_child(plain)
	check(audio.track_for_scene(plain) == &"menu", "A scene without players picks the menu loop")
	var stand_in := Node3D.new()
	stand_in.add_to_group("combat_player")
	plain.add_child(stand_in)
	check(audio.track_for_scene(plain) == &"match", "A scene containing a player picks the match loop")
	check(audio.track_for_scene(null) == audio.current_track, "A missing scene mid-change keeps the current track")
	var chooser := GDScript.new()
	chooser.source_code = "extends Node\nfunc get_music_track() -> StringName:\n\treturn &\"menu\"\n"
	chooser.reload()
	var explicit := Node.new()
	explicit.set_script(chooser)
	check(audio.track_for_scene(explicit) == &"menu", "A scene can choose its track explicitly")
	explicit.free()
	plain.free()

	audio.music_fade_seconds = 0.5
	audio.automatic_music = true
	var selector: Node = load("res://scenes/ui/training_select.tscn").instantiate()
	root.add_child(selector)
	current_scene = selector
	await create_timer(0.7).timeout
	check(audio.current_track == &"menu" and is_equal_approx(audio.music_weight(&"menu"), 1.0), "The training selector plays the menu loop")
	selector.queue_free()
	var duel: Node = load("res://scenes/testing/duel_test.tscn").instantiate()
	root.add_child(duel)
	current_scene = duel
	await process_frame
	await process_frame
	check(audio.current_track == &"match" and audio.music_weight(&"menu") > 0.0, "Opening a 1v1 starts the match loop while the menu loop fades")
	await create_timer(0.7).timeout
	check(audio.music_weight(&"match") == 1.0 and not audio.slot_tracks.has(&"menu"), "The menu loop finishes fading out during the match")
	duel.queue_free()
	await process_frame
	audio.automatic_music = false

	audio.apply_settings({"master": 1.0, "sfx": 1.0, "music": 0.7}, false)
	paused = true
	graphics.open_menu()
	await process_frame
	var menu = graphics.menu
	check(menu.audio_choices.size() == 3 and menu.choices.size() == 8, "Settings adds three volume sliders beside the eight graphics and effects controls")
	check(menu.find_children("*", "Label", true, false).any(func(label): return label.text == "SETTINGS"), "The menu is titled SETTINGS")
	check(is_equal_approx(menu.audio_choices["music"].value, 70.0), "Sliders open at the current volumes")
	menu.audio_choices["music"].value = 30.0
	check(is_equal_approx(audio.bus_volume("music"), 0.3), "Moving a slider is heard immediately")
	menu._close()
	await process_frame
	check(is_equal_approx(audio.values["music"], 0.7) and is_equal_approx(audio.bus_volume("music"), 0.7), "Back discards an unapplied volume change")
	graphics.open_menu()
	await process_frame
	graphics.menu.audio_choices["sfx"].value = 45.0
	graphics.menu._apply(false)
	check(is_equal_approx(audio.values["sfx"], 0.45) and graphics.menu.status_label.text.contains("SFX 45%"), "Apply keeps the new volume and reports it")
	graphics.menu._load_defaults()
	check(is_equal_approx(graphics.menu.audio_choices["sfx"].value, 100.0) and is_equal_approx(audio.bus_volume("sfx"), 1.0), "Defaults reset the sliders and preview default volumes")
	graphics.menu._close()
	await process_frame
	check(paused and is_equal_approx(audio.values["sfx"], 0.45) and is_equal_approx(audio.bus_volume("sfx"), 0.45), "Back after Defaults restores the applied volumes and keeps the game paused")
	paused = false

	audio.apply_settings(original, false)
	graphics.apply_settings(original_graphics, false)
	audio.music_fade_seconds = 1.5
	audio.automatic_music = true
	print("Audio manager failures: ", failures)
	quit(0 if failures == 0 else 1)
