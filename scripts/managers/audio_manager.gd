extends Node

## Lightweight procedural cosmic audio engine (Layer 11).
## Routes ambient drone to &"Music" bus and polyphonic one-shot cues to &"SFX" bus.
## Generates crisp 16-bit PCM AudioStreamWAV assets at startup so zero external media is required.

const SAMPLE_RATE := 22050

var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = &"Music"
	_music_player.volume_db = -14.0
	add_child(_music_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	_sfx_player.bus = &"SFX"
	_sfx_player.max_polyphony = 4
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)

	_sfx_cache["ui_click"] = _synth_tone(660.0, 740.0, 0.07, 0.28)
	_sfx_cache["world_create"] = _synth_chord([293.66, 440.0, 587.33], 0.55, 0.24)
	_sfx_cache["divine_power"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.48, 0.22)
	_sfx_cache["disaster"] = _synth_rumble(0.45, 0.30)
	_sfx_cache["milestone"] = _synth_arpeggio([392.0, 493.88, 587.33, 783.99], 0.11, 0.22)
	_sfx_cache["save"] = _synth_arpeggio([440.0, 659.25], 0.09, 0.22)

	_music_player.stream = _synth_ambient_pad(8.0)
	_music_player.play()


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null
	_sfx_cache.clear()


func play_ui_click() -> void:
	_play_cue("ui_click", randf_range(0.96, 1.04))


func play_world_create() -> void:
	_play_cue("world_create", 1.0)


func play_divine_power() -> void:
	_play_cue("divine_power", randf_range(0.97, 1.03))


func play_disaster() -> void:
	_play_cue("disaster", randf_range(0.92, 1.04))


func play_milestone() -> void:
	_play_cue("milestone", 1.0)


func play_save() -> void:
	_play_cue("save", 1.0)


func is_music_playing() -> bool:
	return _music_player != null and _music_player.playing


func get_sfx_bus() -> StringName:
	return _sfx_player.bus if _sfx_player != null else &"Master"


func get_music_bus() -> StringName:
	return _music_player.bus if _music_player != null else &"Master"


func _play_cue(cue_name: String, pitch: float = 1.0) -> void:
	if _sfx_player == null or not _sfx_cache.has(cue_name):
		return
	_sfx_player.stream = _sfx_cache[cue_name]
	_sfx_player.pitch_scale = pitch
	_sfx_player.volume_db = -8.0 + randf_range(-1.5, 1.2)
	_sfx_player.play()


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var s := clampf(samples[i], -1.0, 1.0)
		var pcm := int(round(s * 32767.0))
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


func _synth_ambient_pad(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	# Seamless 8s evolving cosmic fifth/ninth harmonic drone (exact integer cycles!)
	var base_freqs := [82.5, 123.75, 165.0, 247.5]
	var shimmer_freqs := [330.0, 371.25]
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var breath := 0.68 + 0.32 * sin(TAU * t / duration)
		var chime_env := pow(maxf(0.0, sin(TAU * t / duration * 2.0)), 4.0)
		var v := 0.0
		for fi in range(base_freqs.size()):
			var drift := 0.78 + 0.22 * sin(TAU * t / duration + float(fi) * 1.4)
			v += sin(TAU * float(base_freqs[fi]) * t) * 0.22 * drift
		for sf in shimmer_freqs:
			v += sin(TAU * float(sf) * t) * 0.065 * chime_env
		out[i] = v * 0.34 * breath
	return _make_wav(out, true)


func _synth_tone(f_start: float, f_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var u := float(i) / maxf(1.0, float(n - 1))
		var freq := lerpf(f_start, f_end, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(PI * u) * (1.0 - u * 0.4)
		out[i] = sin(phase) * env * amp
	return _make_wav(out, false)


func _synth_chord(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	var inv_cnt := 1.0 / maxf(1.0, float(freqs.size()))
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / maxf(1.0, float(n - 1))
		var attack := minf(1.0, u * 18.0)
		var decay := pow(1.0 - u, 1.7)
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * t)
		out[i] = v * inv_cnt * attack * decay * amp
	return _make_wav(out, false)


func _synth_arpeggio(notes: Array, step_sec: float, amp: float) -> AudioStreamWAV:
	var total := step_sec * float(notes.size()) + 0.16
	var n := int(SAMPLE_RATE * total)
	var out := PackedFloat32Array()
	out.resize(n)
	for idx in range(notes.size()):
		var start_i := int(float(idx) * step_sec * float(SAMPLE_RATE))
		var note_n := int(0.24 * float(SAMPLE_RATE))
		var freq := float(notes[idx])
		for j in range(note_n):
			var pos := start_i + j
			if pos >= n:
				break
			var u := float(j) / maxf(1.0, float(note_n - 1))
			var t := float(j) / float(SAMPLE_RATE)
			var env := minf(1.0, u * 25.0) * pow(1.0 - u, 1.9)
			out[pos] += sin(TAU * freq * t) * env * amp
	return _make_wav(out, false)


func _synth_rumble(duration: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var smooth := 0.0
	for i in range(n):
		var u := float(i) / maxf(1.0, float(n - 1))
		var t := float(i) / float(SAMPLE_RATE)
		smooth = lerpf(smooth, rng.randf_range(-1.0, 1.0), 0.14)
		var bass := sin(TAU * lerpf(92.0, 46.0, u) * t)
		var env := minf(1.0, u * 16.0) * pow(1.0 - u, 1.2)
		out[i] = (bass * 0.65 + smooth * 0.35) * env * amp
	return _make_wav(out, false)
