extends SceneTree
var failures := 0
func _initialize() -> void:
    run.call_deferred()
func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)
func run() -> void:
    var level = load("res://scenes/campaign/campaign_level.tscn").instantiate()
    level.enable_enemies = false
    root.add_child(level)
    current_scene = level
    var music = level.level_music
    check(music != null and music.running and music.stream.resource_path == "res://assets/music/RFM Beats - 3 minute.mp3", "Campaign level 1 plays the new track")
    check(is_equal_approx(db_to_linear(music.volume_db), 0.1) and music.voices[0].bus == "Music", "Campaign music uses 10 percent base volume and the Music bus")
    check(music.crossfade_seconds == 2.0 and not music.stream.loop, "Campaign music uses crossfaded looping")
    paused = true
    await process_frame
    check(music.process_mode == Node.PROCESS_MODE_ALWAYS and music.running, "Campaign music continues while paused")
    paused = false
    var next_level = load("res://scenes/campaign/campaign_level_2.tscn").instantiate()
    next_level.enable_enemies = false
    var transition := root.get_node("LevelTransition")
    transition.change_to_node(func(): return next_level)
    await transition.finished
    check(not is_instance_valid(music), "Level 1 music stops when entering level 2")
    var level2_music = next_level.level_music
    check(level2_music != null and level2_music.running and level2_music.stream.resource_path.contains("acegleem"), "Level 2 plays the newly uploaded track")
    check(is_equal_approx(db_to_linear(level2_music.volume_db), 0.1) and level2_music.voices[0].bus == "Music" and level2_music.crossfade_seconds == 2.0, "Level 2 music uses 10 percent volume and crossfaded looping")
    var final_level = load("res://scenes/campaign/campaign_level_3.tscn").instantiate()
    final_level.enable_enemies = false
    transition.change_to_node(func(): return final_level)
    await transition.finished
    check(not is_instance_valid(level2_music), "Level 2 music stops when entering level 3")
    var level3_music = final_level.level_music
    check(level3_music != null and level3_music.running and level3_music.stream.resource_path.contains("hellsing"), "Level 3 plays the new hellsing track")
    check(is_equal_approx(db_to_linear(level3_music.volume_db), 0.1) and level3_music.voices[0].bus == "Music" and level3_music.crossfade_seconds == 2.0, "Level 3 music uses 10 percent volume and crossfaded looping")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
