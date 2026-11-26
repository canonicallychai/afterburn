extends RefCounted
## Generated stand-ins for files missing from assets/audio/. Everything is
## deterministic mono 16-bit PCM built in memory; nothing is written to disk.

const MIX_RATE := 22050
const MUSIC_PEAK := 0.7
const SFX_PEAK := 0.85

static func midi_frequency(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

## Short one-shot for an effect id; `variant` changes the seed and tone.
static func effect(id: StringName, variant: int = 0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(id)) + variant * 7919
	var buffer := PackedFloat32Array()
	match id:
		&"revolver_shot":
			buffer.resize(int(0.5 * MIX_RATE))
			add_noise(buffer, 0.0, 1.0, 0.012, 0.0, 9000.0, rng, false)
			add_noise(buffer, 0.0, 0.8, 0.06, 0.0, 2600.0, rng, false)
			add_sweep(buffer, 0.0, 0.25, 140.0, 45.0, 0.9, 0.07)
			add_noise(buffer, 0.01, 0.18, 0.22, 200.0, 1800.0, rng, false)
		&"revolver_draw":
			buffer.resize(int(0.3 * MIX_RATE))
			for click in [[0.0, 2900.0], [0.12, 2300.0]]:
				add_noise(buffer, click[0], 0.7, 0.004, 1500.0, 9000.0, rng, false)
				add_sweep(buffer, click[0], 0.05, click[1], click[1] * 0.97, 0.35, 0.012)
		&"sword_swing":
			buffer.resize(int(0.34 * MIX_RATE))
			add_swish(buffer, 0.0, 0.3, 1.0, 500.0, 4200.0, 0.45, rng)
		&"parry":
			buffer.resize(int(0.24 * MIX_RATE))
			add_swish(buffer, 0.0, 0.2, 0.8, 900.0, 5200.0, 0.3, rng)
			add_sweep(buffer, 0.0, 0.06, 1900.0, 1850.0, 0.15, 0.02)
		&"parry_success":
			buffer.resize(int(0.8 * MIX_RATE))
			add_noise(buffer, 0.0, 0.9, 0.006, 1000.0, 10000.0, rng, false)
			for partial in [[1180.0, 1.0, 0.32], [1847.0, 0.7, 0.24], [2633.0, 0.5, 0.17], [3471.0, 0.35, 0.11], [4709.0, 0.2, 0.07]]:
				add_sweep(buffer, 0.0, partial[2] * 5.0, partial[0], partial[0], partial[1], partial[2])
		&"dash":
			buffer.resize(int(0.3 * MIX_RATE))
			add_swish(buffer, 0.0, 0.26, 1.0, 250.0, 2600.0, 0.25, rng)
			add_sweep(buffer, 0.0, 0.12, 95.0, 60.0, 0.35, 0.05)
		&"slide":
			buffer.resize(int(0.26 * MIX_RATE))
			add_noise(buffer, 0.0, 1.0, 0.09, 200.0, 2400.0, rng, false)
			add_sweep(buffer, 0.0, 0.08, 85.0, 55.0, 0.4, 0.03)
		&"slide_loop":
			return _slide_loop(rng)
		&"jump":
			buffer.resize(int(0.18 * MIX_RATE))
			add_noise(buffer, 0.0, 0.5, 0.035, 150.0, 1400.0, rng, false)
			add_sweep(buffer, 0.0, 0.1, 170.0, 260.0, 0.45, 0.05)
		&"land":
			buffer.resize(int(0.32 * MIX_RATE))
			add_sweep(buffer, 0.0, 0.25, 100.0, 48.0, 1.0, 0.075)
			add_noise(buffer, 0.0, 0.7, 0.05, 0.0, 800.0, rng, false)
			add_noise(buffer, 0.0, 0.25, 0.025, 2000.0, 7000.0, rng, false)
		&"footstep":
			buffer.resize(int(0.13 * MIX_RATE))
			add_noise(buffer, 0.0, 1.0, 0.022, 90.0, [900.0, 1150.0, 780.0, 1320.0][variant % 4], rng, false)
			add_sweep(buffer, 0.0, 0.05, 120.0 + variant * 9.0, 80.0, 0.35, 0.018)
		&"hit_confirm":
			buffer.resize(int(0.12 * MIX_RATE))
			add_noise(buffer, 0.0, 0.4, 0.003, 2000.0, 9000.0, rng, false)
			add_sweep(buffer, 0.0, 0.12, 1700.0, 1650.0, 0.8, 0.03)
			add_sweep(buffer, 0.0, 0.08, 2550.0, 2500.0, 0.35, 0.02)
		&"kill_confirm":
			buffer.resize(int(0.55 * MIX_RATE))
			add_noise(buffer, 0.0, 0.4, 0.004, 2000.0, 9000.0, rng, false)
			for note in [[0.0, 990.0, 0.07], [0.06, 1480.0, 0.1], [0.12, 1980.0, 0.18]]:
				add_sweep(buffer, note[0], note[2] * 5.0, note[1], note[1], 0.7, note[2])
		&"hurt":
			buffer.resize(int(0.3 * MIX_RATE))
			add_sweep(buffer, 0.0, 0.25, 240.0, 110.0, 0.9, 0.1)
			add_noise(buffer, 0.0, 0.5, 0.05, 200.0, 1500.0, rng, false)
		&"level_complete":
			buffer.resize(int(1.4 * MIX_RATE))
			for step in 4:
				var frequency := midi_frequency([72, 76, 79, 84][step])
				add_sweep(buffer, step * 0.11, 1.4 - step * 0.11, frequency, frequency, 0.6, 0.3 + step * 0.12)
				add_sweep(buffer, step * 0.11, 0.6, frequency * 2.0, frequency * 2.0, 0.15, 0.12)
		_:
			buffer.resize(int(0.12 * MIX_RATE))
			add_sweep(buffer, 0.0, 0.12, 660.0, 660.0, 1.0, 0.04)
	return to_stream(buffer, SFX_PEAK)

## Steady friction noise with a crossfaded seam so it loops without a click.
static func _slide_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var length := int(1.2 * MIX_RATE)
	var overlap := int(0.15 * MIX_RATE)
	var raw := PackedFloat32Array()
	raw.resize(length + overlap)
	add_noise(raw, 0.0, 1.0, 1000.0, 60.0, 700.0, rng, false)
	add_noise(raw, 0.0, 0.25, 1000.0, 2500.0, 7000.0, rng, false)
	var buffer := PackedFloat32Array()
	buffer.resize(length)
	for i in length:
		buffer[i] = raw[i]
	for i in overlap:
		var blend := float(i) / overlap
		buffer[i] = raw[i] * blend + raw[length + i] * (1.0 - blend)
	return to_stream(buffer, SFX_PEAK * 0.8, true)

static func music(track: StringName) -> AudioStreamWAV:
	match track:
		&"menu":
			return _menu_music()
		&"match":
			return _match_music()
	return null

## Calm A-minor loop: pads, a held bass and a sparse plucked arpeggio.
static func _menu_music() -> AudioStreamWAV:
	var beat := 60.0 / 76.0
	var bar := beat * 4.0
	var buffer := PackedFloat32Array()
	buffer.resize(int(bar * 4.0 * MIX_RATE))
	var pads := [[57, 60, 64], [53, 57, 60, 64], [55, 60, 64], [55, 59, 62]]
	var bass := [45, 41, 48, 43]
	var arpeggios := [[69, 72, 76, 81], [65, 69, 72, 76], [67, 72, 76, 79], [67, 71, 74, 79]]
	var pattern := [0, 2, 1, 3, 2, 1, -1, 1]
	for chord in 4:
		var start := chord * bar
		for note in pads[chord]:
			add_tone(buffer, start, bar - 0.2, note, 0.09, 1.1, 1.5, 0.22, 0.06)
		add_tone(buffer, start, bar - 0.3, bass[chord], 0.2, 0.25, 0.9, 0.18)
		for step in pattern.size():
			if pattern[step] >= 0:
				add_pluck(buffer, start + step * beat * 0.5, arpeggios[chord][pattern[step]], 0.06, 0.32, 0.3, 0.1)
	return to_stream(buffer, MUSIC_PEAK, true)

## Driving E-minor loop: four-on-the-floor kick, offbeat hats, bass and arpeggio.
static func _match_music() -> AudioStreamWAV:
	var beat := 60.0 / 118.0
	var bar := beat * 4.0
	var buffer := PackedFloat32Array()
	buffer.resize(int(bar * 4.0 * MIX_RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xAF7E
	var roots := [40, 36, 43, 38]
	var pads := [[52, 55, 59], [48, 52, 55], [50, 55, 59], [50, 54, 57]]
	var arpeggios := [[64, 67, 71, 76], [64, 67, 72, 76], [62, 67, 71, 74], [62, 66, 69, 74]]
	var bass_line := [0, 0, 12, 0, 0, 12, 0, 7]
	var arpeggio_line := [0, 1, 2, 3, 2, 1, 0, 1, 0, 1, 2, 3, 3, 2, 1, 2]
	for chord in 4:
		var start := chord * bar
		for note in pads[chord]:
			add_tone(buffer, start, bar - 0.1, note, 0.045, 0.35, 0.45, 0.3, 0.1)
		for step in bass_line.size():
			add_pluck(buffer, start + step * beat * 0.5, roots[chord] + bass_line[step], 0.26, 0.15, 0.45, 0.25)
		for step in arpeggio_line.size():
			add_pluck(buffer, start + step * beat * 0.25, arpeggios[chord][arpeggio_line[step]], 0.035, 0.085, 0.25)
		for beat_index in 4:
			var time := start + beat_index * beat
			add_kick(buffer, time, 0.5)
			if beat_index % 2 == 1:
				add_noise(buffer, time, 0.3, 0.08, 700.0, 4200.0, rng)
			add_noise(buffer, time + beat * 0.5, 0.11, 0.022, 5000.0, 10000.0, rng)
	return to_stream(buffer, MUSIC_PEAK, true)

## Sustained voice: linear attack, hold, then linear release, with optional
## second and third harmonics. Looping buffers wrap tails back to the start.
static func add_tone(buffer: PackedFloat32Array, start: float, hold: float, midi: float, amplitude: float, attack: float, release: float, second: float = 0.0, third: float = 0.0, wrap: bool = true) -> void:
	var size := buffer.size()
	var first := int(start * MIX_RATE)
	var attack_samples := maxf(attack * MIX_RATE, 1.0)
	var hold_samples := hold * MIX_RATE
	var release_samples := maxf(release * MIX_RATE, 1.0)
	var step := TAU * midi_frequency(midi) / MIX_RATE
	for i in int(hold_samples + release_samples):
		var index := first + i
		if index >= size:
			if not wrap:
				return
			index %= size
		var envelope := minf(i / attack_samples, 1.0)
		if i > hold_samples:
			envelope *= 1.0 - (i - hold_samples) / release_samples
		var phase := step * i
		buffer[index] += (sin(phase) + second * sin(phase * 2.0) + third * sin(phase * 3.0)) * envelope * amplitude

## Plucked voice: a few-millisecond attack and an exponential decay, cut once inaudible.
static func add_pluck(buffer: PackedFloat32Array, start: float, midi: float, amplitude: float, decay: float, second: float = 0.0, third: float = 0.0, wrap: bool = true) -> void:
	var size := buffer.size()
	var first := int(start * MIX_RATE)
	var step := TAU * midi_frequency(midi) / MIX_RATE
	var decay_factor := exp(-1.0 / (decay * MIX_RATE))
	var attack_samples := 0.004 * MIX_RATE
	var envelope := 1.0
	for i in int(decay * 4.5 * MIX_RATE):
		var index := first + i
		if index >= size:
			if not wrap:
				return
			index %= size
		var phase := step * i
		buffer[index] += (sin(phase) + second * sin(phase * 2.0) + third * sin(phase * 3.0)) * envelope * minf(i / attack_samples, 1.0) * amplitude
		envelope *= decay_factor

## Kick drum: a sine falling from about 110 Hz to 42 Hz.
static func add_kick(buffer: PackedFloat32Array, start: float, amplitude: float, wrap: bool = true) -> void:
	var size := buffer.size()
	var first := int(start * MIX_RATE)
	var decay_factor := exp(-1.0 / (0.13 * MIX_RATE))
	var envelope := 1.0
	var phase := 0.0
	for i in int(0.45 * MIX_RATE):
		var index := first + i
		if index >= size:
			if not wrap:
				return
			index %= size
		phase += TAU * (42.0 + 70.0 * exp(-float(i) / (0.035 * MIX_RATE))) / MIX_RATE
		buffer[index] += sin(phase) * envelope * amplitude
		envelope *= decay_factor

## Noise burst limited to the band between two one-pole corners.
static func add_noise(buffer: PackedFloat32Array, start: float, amplitude: float, decay: float, low_hz: float, high_hz: float, rng: RandomNumberGenerator, wrap: bool = true) -> void:
	var size := buffer.size()
	var first := int(start * MIX_RATE)
	var high_coefficient := 1.0 - exp(-TAU * high_hz / MIX_RATE)
	var low_coefficient := 1.0 - exp(-TAU * low_hz / MIX_RATE) if low_hz > 0.0 else 0.0
	var decay_factor := exp(-1.0 / (decay * MIX_RATE))
	var high_state := 0.0
	var low_state := 0.0
	var envelope := 1.0
	for i in int(decay * 5.0 * MIX_RATE):
		var index := first + i
		if index >= size:
			if not wrap:
				return
			index %= size
		high_state += high_coefficient * (rng.randf_range(-1.0, 1.0) - high_state)
		low_state += low_coefficient * (high_state - low_state)
		buffer[index] += (high_state - low_state) * envelope * amplitude
		envelope *= decay_factor

## Sine gliding exponentially from `from_hz` to `to_hz` over `length`, with a
## 2 ms attack and an exponential decay. Never wraps.
static func add_sweep(buffer: PackedFloat32Array, start: float, length: float, from_hz: float, to_hz: float, amplitude: float, decay: float) -> void:
	var size := buffer.size()
	var first := int(start * MIX_RATE)
	var count := int(length * MIX_RATE)
	var decay_factor := exp(-1.0 / (decay * MIX_RATE))
	var attack_samples := 0.002 * MIX_RATE
	var ratio := to_hz / from_hz
	var envelope := 1.0
	var phase := 0.0
	for i in count:
		var index := first + i
		if index >= size:
			return
		phase += TAU * from_hz * pow(ratio, float(i) / count) / MIX_RATE
		buffer[index] += sin(phase) * envelope * minf(i / attack_samples, 1.0) * amplitude
		envelope *= decay_factor

## Air movement: noise through a low-pass whose cutoff rises and falls with a
## swell that peaks at `peak` (0-1) of the sound's length. Never wraps.
static func add_swish(buffer: PackedFloat32Array, start: float, length: float, amplitude: float, low_hz: float, high_hz: float, peak: float, rng: RandomNumberGenerator) -> void:
	var size := buffer.size()
	var first := int(start * MIX_RATE)
	var count := int(length * MIX_RATE)
	var rumble_coefficient := 1.0 - exp(-TAU * 120.0 / MIX_RATE)
	var state := 0.0
	var rumble := 0.0
	for i in count:
		var index := first + i
		if index >= size:
			return
		var t := float(i) / count
		var swell := sin(PI * 0.5 * t / peak) if t < peak else cos(PI * 0.5 * (t - peak) / (1.0 - peak))
		swell *= swell
		var cutoff := low_hz + (high_hz - low_hz) * swell
		state += (1.0 - exp(-TAU * cutoff / MIX_RATE)) * (rng.randf_range(-1.0, 1.0) - state)
		rumble += rumble_coefficient * (state - rumble)
		buffer[index] += (state - rumble) * swell * amplitude

## Normalizes to `peak` and packs 16-bit PCM. Loops cover the whole buffer.
static func to_stream(buffer: PackedFloat32Array, peak: float, loop: bool = false) -> AudioStreamWAV:
	var maximum := 0.0
	for value in buffer:
		maximum = maxf(maximum, absf(value))
	var gain := peak / maximum if maximum > 0.0 else 0.0
	var data := PackedByteArray()
	data.resize(buffer.size() * 2)
	for i in buffer.size():
		data.encode_s16(i * 2, int(clampf(buffer[i] * gain, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = buffer.size()
	return stream
