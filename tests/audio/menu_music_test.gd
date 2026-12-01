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
    change_scene_to_file("res://scenes/ui/title_screen.tscn")
    await scene_changed
    var screen = current_scene
    var music = screen.menu_music
    check(music.running and music.stream == screen.MENU_TRACK, "Main menu plays the newly uploaded song")
    print("Menu track duration: ", music.stream.get_length())
    check(is_equal_approx(db_to_linear(music.volume_db), 0.1) and music.voices[0].bus == "Music", "Menu music uses 10 percent base volume and the Music slider bus")
    check(music.crossfade_seconds == 2.0 and not music.stream.loop, "Menu track uses the shared two-second crossfaded loop")
    await screen.show_level_select()
    check(screen.menu_music == music and music.running, "Level select keeps the same song playing")
    await screen.show_main_menu()
    await screen.show_options()
    check(screen.menu_music == music and music.running, "Options keeps the same song playing")
    await screen.show_main_menu()
    var transition := root.get_node("LevelTransition")
    transition.change_level("res://scenes/testing/duel_test.tscn")
    await transition.finished
    check(not is_instance_valid(music), "Entering gameplay removes the menu music")
    check(current_scene.duel_music.running and is_equal_approx(db_to_linear(current_scene.duel_music.volume_db), 0.1), "1v1 takes over with its own song at 10 percent")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
