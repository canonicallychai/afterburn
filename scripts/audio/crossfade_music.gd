extends Node
## Two independent voices overlap the tail and start of a track on each loop.
signal loop_crossfade_started
signal loop_crossfade_finished

var stream: AudioStream
var crossfade_seconds := 2.0
var volume_db := -6.0
var voices: Array[AudioStreamPlayer] = []
var active_voice := 0
var running := false
var crossfading := false
var _fade: Tween

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    for index in range(2):
        var voice := AudioStreamPlayer.new()
        voice.name = "MusicVoice%d" % index
        voice.stream = stream
        voice.bus = "Music"
        voice.volume_db = -80.0
        voice.finished.connect(_on_voice_finished.bind(index))
        add_child(voice)
        voices.append(voice)

func _gain(index: int, gain: float) -> void:
    voices[index].volume_db = volume_db + linear_to_db(maxf(gain, 0.0001))

func start() -> void:
    if running or stream == null or stream.get_length() <= 0.0:
        return
    running = true
    active_voice = 0
    _gain(0, 0.0)
    voices[0].play()
    _fade = create_tween().set_ignore_time_scale(true)
    _fade.tween_method(func(gain: float): _gain(0, gain), 0.0, 1.0, minf(0.5, stream.get_length() * 0.2))

func stop() -> void:
    running = false
    crossfading = false
    if is_instance_valid(_fade):
        _fade.kill()
    for voice in voices:
        voice.stop()

func _process(_delta: float) -> void:
    if not running or crossfading:
        return
    var position := voices[active_voice].get_playback_position() + AudioServer.get_time_since_last_mix()
    var duration := minf(crossfade_seconds, stream.get_length() * 0.25)
    if position >= stream.get_length() - duration:
        _begin_crossfade(duration)

func _begin_crossfade(duration: float) -> void:
    if crossfading or not running:
        return
    crossfading = true
    if is_instance_valid(_fade):
        _fade.kill()
    var outgoing := active_voice
    var incoming := 1 - outgoing
    _gain(incoming, 0.0)
    voices[incoming].play(0.0)
    loop_crossfade_started.emit()
    _fade = create_tween().set_ignore_time_scale(true)
    _fade.tween_method(func(progress: float):
        # Equal-power envelopes avoid the dip of a simple linear crossfade.
        _gain(outgoing, cos(progress * PI * 0.5))
        _gain(incoming, sin(progress * PI * 0.5))
    , 0.0, 1.0, duration)
    _fade.tween_callback(func():
        voices[outgoing].stop()
        active_voice = incoming
        crossfading = false
        loop_crossfade_finished.emit()
    )

func _on_voice_finished(index: int) -> void:
    # Recover if a stalled frame missed the overlap window.
    if running and not crossfading and index == active_voice:
        _gain(index, 1.0)
        voices[index].play(0.0)

func _exit_tree() -> void:
    stop()
