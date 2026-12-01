extends SceneTree

const MUSIC = preload("res://scripts/audio/crossfade_music.gd")
const TRACK = preload("res://assets/music/telemist - envy.mp3")
var failures := 0
var overlaps := 0
var completions := 0

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func run() -> void:
    print("1v1 track duration: ", TRACK.get_length())
    check(TRACK.get_length() > 10 and not TRACK.loop, "Uploaded song loads and uses custom crossfading instead of a hard native loop")
    var short_track := AudioStreamWAV.new()
    short_track.format = AudioStreamWAV.FORMAT_16_BITS
    short_track.mix_rate = 44100
    var silence := PackedByteArray()
    silence.resize(44100 * 2)
    short_track.data = silence
    var music := MUSIC.new()
    music.stream = short_track
    root.add_child(music)
    music.loop_crossfade_started.connect(func(): overlaps += 1)
    music.loop_crossfade_finished.connect(func(): completions += 1)
    music.start()
    check(music.running and music.voices[0].playing and music.voices[0].bus == "Music", "Music starts on its dedicated volume bus")
    await music.loop_crossfade_started
    check(music.voices[0].playing and music.voices[1].playing, "Loop overlaps both playback voices")
    paused = true
    await music.loop_crossfade_finished
    check(completions == 1 and music.voices[music.active_voice].playing, "Crossfade completes and music continues while paused")
    paused = false
    await music.loop_crossfade_finished
    check(overlaps >= 2 and completions >= 2, "Crossfaded looping repeats across multiple cycles")
    music.stop()
    check(not music.voices[0].playing and not music.voices[1].playing and not music.running, "Stopping music clears both voices")
    music.queue_free()
    await process_frame
    var arena = load("res://scenes/testing/duel_test.tscn").instantiate()
    root.add_child(arena)
    current_scene = arena
    check(arena.duel_music.running and arena.duel_music.stream == TRACK, "Local 1v1 plays the uploaded song")
    var playback = arena.duel_music
    arena.reset_round()
    check(arena.duel_music == playback and playback.running, "Round resets keep the same music playback")
    arena.queue_free()
    current_scene = null
    await process_frame
    check(not is_instance_valid(playback), "Leaving 1v1 removes its music player")
    print("Total failures: ", failures)
    quit(1 if failures else 0)
