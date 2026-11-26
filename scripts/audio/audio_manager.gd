extends Node
## Volume buses, saved volume preferences, the sound effect library and the
## menu/match music. Missing effect files fall back to generated one-shots and
## missing music to loops generated on a worker thread.
## See docs/AUDIO.md for file names and the track selection rule.

signal music_changed(track: StringName)

const SAVE_PATH := "user://audio.cfg"
const MASTER_BUS := &"Master"
const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
## Saved setting -> bus. Volumes are linear: 0 mutes the bus, 1 is full volume.
const BUS_KEYS := {"master": MASTER_BUS, "sfx": SFX_BUS, "music": MUSIC_BUS}
const DEFAULTS := {"master": 1.0, "sfx": 1.0, "music": 0.7}
const MUSIC_DIRECTORY := "res://assets/audio/music/"
const SFX_DIRECTORY := "res://assets/audio/sfx/"
const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3", "tres", "res"]
## Numbered files (footstep_1, footstep_2, ...) are played in random order.
const MAX_VARIANTS := 8
## Effect -> mix level, random pitch range (1.1 = up to 10% either way),
## whether it loops, and how many placeholder variants to generate.
const SOUNDS := {
	&"revolver_draw": {"volume_db": -6.0, "pitch": 1.02},
	&"revolver_shot": {"volume_db": 0.0, "pitch": 1.04},
	&"sword_swing": {"volume_db": -4.0, "pitch": 1.08},
	&"parry": {"volume_db": -6.0, "pitch": 1.05},
	&"parry_success": {"volume_db": -2.0, "pitch": 1.04},
	&"dash": {"volume_db": -5.0, "pitch": 1.06},
	&"slide": {"volume_db": -7.0, "pitch": 1.06},
	&"slide_loop": {"volume_db": -10.0, "loop": true},
	&"jump": {"volume_db": -9.0, "pitch": 1.06},
	&"land": {"volume_db": -5.0, "pitch": 1.04},
	&"footstep": {"volume_db": -11.0, "pitch": 1.1, "variants": 4},
	&"hit_confirm": {"volume_db": -6.0, "pitch": 1.03},
	&"kill_confirm": {"volume_db": -3.0},
	&"hurt": {"volume_db": -4.0, "pitch": 1.06},
	&"level_complete": {"volume_db": -4.0},
}
## Track -> file name without extension, and its mix level.
const MUSIC_TRACKS := {
	&"menu": {"file": "menu_music", "volume_db": -6.0},
	&"match": {"file": "match_music", "volume_db": -8.0},
}
const PLACEHOLDERS := preload("res://scripts/audio/placeholder_sounds.gd")
const SILENT_DB := -80.0

@export var music_fade_seconds: float = 1.5
var values: Dictionary = DEFAULTS.duplicate()
var music_directory: String = MUSIC_DIRECTORY
var sfx_directory: String = SFX_DIRECTORY
var effect_streams: Dictionary = {}
var placeholder_effects: Dictionary = {}
## When enabled, every frame picks the track for the current scene.
var automatic_music: bool = true
## Temporary offset applied to all music, for moments that should sit lower.
var music_duck_db: float = 0.0
var current_track: StringName = &""
var music_players: Array[AudioStreamPlayer] = []
var slot_tracks: Array[StringName] = [&"", &""]
var slot_weights: Array[float] = [0.0, 0.0]
var music_streams: Dictionary = {}
var placeholder_tracks: Dictionary = {}
var music_tasks: Dictionary = {}
var generated_music: Dictionary = {}
var generated_mutex := Mutex.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	for index in 2:
		var player := AudioStreamPlayer.new()
		player.name = "Music%d" % (index + 1)
		player.bus = MUSIC_BUS
		player.volume_db = SILENT_DB
		add_child(player)
		music_players.append(player)
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		for key in DEFAULTS:
			values[key] = config.get_value("audio", key, DEFAULTS[key])
	apply_settings(values, false)
	# Start loading or generating both loops so a match never waits for its music.
	for track in MUSIC_TRACKS:
		get_music_stream(track)
	# Effects are short; building them now avoids a hitch on first use.
	for id in SOUNDS:
		get_effect_stream(id)


func _exit_tree() -> void:
	for track in music_tasks.keys():
		_finish_music_task(track, false)
	# At quit every sound player has already left the tree, which only pauses it.
	# The mixer frees a stopped playback on a later pass; quitting before then
	# makes Godot report a playing sound as leaked. So stop every player still in
	# the hierarchy (music, footsteps, gunshots) and wait until they are released.
	var released: Array[WeakRef] = []
	for node in get_tree().root.find_children("*", "", true, false):
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
			if node.has_stream_playback():
				released.append(weakref(node.get_stream_playback()))
			node.stop()
	var deadline := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < deadline and released.any(func(playback: WeakRef): return playback.get_ref() != null):
		OS.delay_msec(5)


static func ensure_buses() -> void:
	for bus in [SFX_BUS, MUSIC_BUS]:
		if AudioServer.get_bus_index(bus) == -1:
			var index := AudioServer.bus_count
			AudioServer.add_bus(index)
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, MASTER_BUS)


func validate(candidate: Dictionary) -> Dictionary:
	var clean := DEFAULTS.duplicate()
	for key in DEFAULTS:
		var value: Variant = candidate.get(key)
		if (value is float or value is int) and is_finite(float(value)):
			clean[key] = clampf(float(value), 0.0, 1.0)
	return clean


func apply_settings(candidate: Dictionary, save_to_disk: bool = true) -> Error:
	values = validate(candidate)
	for key in BUS_KEYS:
		var index := AudioServer.get_bus_index(BUS_KEYS[key])
		if index == -1:
			continue
		var volume: float = values[key]
		AudioServer.set_bus_mute(index, volume <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
	if not save_to_disk:
		return OK
	var config := ConfigFile.new()
	for key in values:
		config.set_value("audio", key, values[key])
	return config.save(SAVE_PATH)


func bus_volume(key: String) -> float:
	var index := AudioServer.get_bus_index(BUS_KEYS[key])
	if index == -1 or AudioServer.is_bus_mute(index):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


func runtime_summary() -> String:
	return "Audio: Master %d%% | SFX %d%% | Music %d%%" % [roundi(values["master"] * 100.0), roundi(values["sfx"] * 100.0), roundi(values["music"] * 100.0)]


## Returns a user-supplied stream from `directory`, trying each supported extension.
func load_audio_file(directory: String, file_name: String) -> AudioStream:
	for extension in EXTENSIONS:
		var path := directory.path_join("%s.%s" % [file_name, extension])
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				return stream
	return null


func get_effect_stream(id: StringName) -> AudioStream:
	if not effect_streams.has(id):
		effect_streams[id] = _build_effect(id)
	return effect_streams[id]


func _build_effect(id: StringName) -> AudioStream:
	var info: Dictionary = SOUNDS.get(id, {})
	var variants: Array[AudioStream] = []
	var single := load_audio_file(sfx_directory, String(id))
	if single != null:
		variants.append(single)
	else:
		for index in range(1, MAX_VARIANTS + 1):
			var variant := load_audio_file(sfx_directory, "%s_%d" % [id, index])
			if variant == null:
				break
			variants.append(variant)
	if variants.is_empty():
		placeholder_effects[id] = true
		for index in int(info.get("variants", 1)):
			variants.append(PLACEHOLDERS.effect(id, index))
	if info.get("loop", false):
		return make_looping(variants[0])
	var randomizer := AudioStreamRandomizer.new()
	randomizer.random_pitch = float(info.get("pitch", 1.0))
	randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS if variants.size() > 1 else AudioStreamRandomizer.PLAYBACK_RANDOM
	for variant in variants:
		randomizer.add_stream(-1, variant)
	return randomizer


func effect_volume_db(id: StringName) -> float:
	return float(SOUNDS.get(id, {}).get("volume_db", 0.0))


func is_placeholder_effect(id: StringName) -> bool:
	return placeholder_effects.has(id)


## Unpositioned one-shot for interface moments such as finishing a level. It
## lives under this autoload, so it keeps playing through a scene change.
func play_ui(id: StringName, volume_offset_db: float = 0.0) -> AudioStreamPlayer:
	var emitter := AudioStreamPlayer.new()
	emitter.stream = get_effect_stream(id)
	emitter.bus = SFX_BUS
	emitter.volume_db = effect_volume_db(id) + volume_offset_db
	add_child(emitter)
	emitter.finished.connect(emitter.queue_free)
	emitter.play()
	return emitter


## Fire-and-forget positional effect for world sources without their own
## emitters, such as enemy guns. Frees itself when finished.
func play_at(id: StringName, world_position: Vector3, volume_offset_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer3D:
	var parent: Node = get_tree().current_scene if is_instance_valid(get_tree().current_scene) else get_tree().root
	var emitter := AudioStreamPlayer3D.new()
	emitter.stream = get_effect_stream(id)
	emitter.bus = SFX_BUS
	emitter.volume_db = effect_volume_db(id) + volume_offset_db
	emitter.pitch_scale = pitch
	emitter.unit_size = 9.0
	emitter.max_distance = 110.0
	parent.add_child(emitter)
	emitter.global_position = world_position
	emitter.finished.connect(emitter.queue_free)
	emitter.play()
	return emitter


static func make_looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
	elif "loop" in stream:
		stream.set("loop", true)
	return stream


## Returns null while a placeholder is still being generated.
func get_music_stream(track: StringName) -> AudioStream:
	if music_streams.has(track):
		return music_streams[track]
	if not MUSIC_TRACKS.has(track) or music_tasks.has(track):
		return null
	var file := load_audio_file(music_directory, MUSIC_TRACKS[track]["file"])
	if file != null:
		music_streams[track] = make_looping(file)
		return music_streams[track]
	placeholder_tracks[track] = true
	music_tasks[track] = WorkerThreadPool.add_task(_generate_music.bind(track), false, "Placeholder music")
	return null


func is_placeholder_track(track: StringName) -> bool:
	return placeholder_tracks.has(track)


## Runs on a worker thread; it touches only the result dictionary.
func _generate_music(track: StringName) -> void:
	var stream := PLACEHOLDERS.music(track)
	generated_mutex.lock()
	generated_music[track] = stream
	generated_mutex.unlock()


func _finish_music_task(track: StringName, start_playback: bool = true) -> void:
	WorkerThreadPool.wait_for_task_completion(music_tasks[track])
	music_tasks.erase(track)
	generated_mutex.lock()
	if generated_music.has(track):
		music_streams[track] = generated_music[track]
		generated_music.erase(track)
	generated_mutex.unlock()
	if start_playback and track == current_track:
		_start_current_track()


## Blocks until every placeholder loop exists. Used by tests.
func wait_for_music() -> void:
	for track in music_tasks.keys():
		_finish_music_task(track)


func play_music(track: StringName) -> void:
	if track == current_track:
		return
	current_track = track
	music_changed.emit(track)
	_start_current_track()


func _start_current_track() -> void:
	if current_track == &"" or slot_tracks.has(current_track):
		return # Silence, or the track is still fading and only needs retargeting.
	var stream := get_music_stream(current_track)
	if stream == null:
		return # Starts when its placeholder finishes generating.
	# Reuse the quieter slot so the louder outgoing track keeps fading smoothly.
	var slot := 0 if slot_weights[0] <= slot_weights[1] else 1
	var player := music_players[slot]
	player.stop()
	player.stream = stream
	player.volume_db = SILENT_DB
	slot_tracks[slot] = current_track
	slot_weights[slot] = 0.0
	player.play()


## Menu screens get the menu loop; any scene containing a player gets the match
## loop. A scene can choose explicitly by defining get_music_track().
func track_for_scene(scene: Node) -> StringName:
	if not is_instance_valid(scene):
		return current_track # Mid scene change; keep what is playing.
	if scene.has_method("get_music_track"):
		return StringName(scene.call("get_music_track"))
	return &"match" if get_tree().get_first_node_in_group("combat_player") != null else &"menu"


func _process(delta: float) -> void:
	for track in music_tasks.keys():
		if WorkerThreadPool.is_task_completed(music_tasks[track]):
			_finish_music_task(track)
	if automatic_music:
		play_music(track_for_scene(get_tree().current_scene))
	update_music(delta)


## Equal-power crossfade: the current track rises while every other slot falls.
func update_music(delta: float) -> void:
	var step := delta / maxf(music_fade_seconds, 0.001)
	for slot in 2:
		var target := 1.0 if current_track != &"" and slot_tracks[slot] == current_track else 0.0
		slot_weights[slot] = move_toward(slot_weights[slot], target, step)
		var player := music_players[slot]
		if slot_weights[slot] <= 0.0 and target <= 0.0:
			if player.playing:
				player.stop()
			slot_tracks[slot] = &""
			continue
		var level := float(MUSIC_TRACKS.get(slot_tracks[slot], {}).get("volume_db", 0.0))
		player.volume_db = level + music_duck_db + linear_to_db(maxf(sin(slot_weights[slot] * PI * 0.5), 0.0001))


func music_weight(track: StringName) -> float:
	var slot := slot_tracks.find(track)
	return slot_weights[slot] if slot != -1 else 0.0
