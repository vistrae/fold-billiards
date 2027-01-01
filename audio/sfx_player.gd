class_name SfxPlayer
extends Node
## Synthesizes crisp procedural billiards SFX at startup and plays them velocity-scaled.
## Used by main.gd; requires zero external audio files so APK stays tiny and self-contained.

const SAMPLE_RATE := 22050

var _clack_stream: AudioStreamWAV
var _cushion_stream: AudioStreamWAV
var _cue_stream: AudioStreamWAV
var _pocket_stream: AudioStreamWAV
var _foul_stream: AudioStreamWAV
var _win_stream: AudioStreamWAV

var _pool: Array[AudioStreamPlayer] = []
var _last_clack_ms: int = 0
var _last_cushion_ms: int = 0


func _ready() -> void:
	_clack_stream = _build_clack()
	_cushion_stream = _build_cushion()
	_cue_stream = _build_cue_tap()
	_pocket_stream = _build_pocket_drop()
	_foul_stream = _build_foul_tone()
	_win_stream = _build_win_chime()
	for i in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)


func play_cue_shot(power: float) -> void:
	var vol := lerpf(-12.0, -1.0, clampf(power, 0.0, 1.0))
	var pitch := lerpf(0.92, 1.12, clampf(power, 0.0, 1.0))
	_play(_cue_stream, vol, pitch)


func play_ball_hit(speed: float) -> void:
	if speed < 0.08:
		return
	var now := Time.get_ticks_msec()
	if now - _last_clack_ms < 24:
		return
	_last_clack_ms = now
	var norm := clampf(speed / 4.5, 0.0, 1.0)
	var vol := lerpf(-22.0, -1.5, sqrt(norm))
	var pitch := randf_range(0.93, 1.08) + norm * 0.06
	_play(_clack_stream, vol, pitch)


func play_cushion_hit(speed: float) -> void:
	if speed < 0.08:
		return
	var now := Time.get_ticks_msec()
	if now - _last_cushion_ms < 36:
		return
	_last_cushion_ms = now
	var norm := clampf(speed / 3.8, 0.0, 1.0)
	var vol := lerpf(-24.0, -4.0, sqrt(norm))
	_play(_cushion_stream, vol, randf_range(0.94, 1.06))


func play_pocket() -> void:
	_play(_pocket_stream, -3.5, randf_range(0.94, 1.08))


func play_foul() -> void:
	_play(_foul_stream, -6.0, 1.0)


func play_win() -> void:
	_play(_win_stream, -4.0, 1.0)


func _play(stream: AudioStreamWAV, volume_db: float, pitch_scale: float) -> void:
	if stream == null or _pool.is_empty():
		return
	for player in _pool:
		if not player.playing:
			player.stream = stream
			player.volume_db = volume_db
			player.pitch_scale = pitch_scale
			player.play()
			return
	var fallback := _pool[0]
	fallback.stream = stream
	fallback.volume_db = volume_db
	fallback.pitch_scale = pitch_scale
	fallback.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		var clamped := clampf(samples[i], -1.0, 1.0)
		var val := int(round(clamped * 32767.0))
		pcm.encode_s16(i * 2, val)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


func _build_clack() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.065)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 95.0)
		var tone := sin(TAU * 2180.0 * t) * 0.55 + sin(TAU * 4250.0 * t) * 0.28
		var click := rng.randf_range(-1.0, 1.0) * exp(-t * 420.0) * 0.65
		out[i] = (tone * env + click) * 0.85
	return _make_wav(out)


func _build_cushion() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.11)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 36.0)
		var thump := sin(TAU * lerpf(165.0, 82.0, minf(t * 14.0, 1.0)) * t)
		out[i] = thump * env * 0.8
	return _make_wav(out)


func _build_cue_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.08)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var wood := sin(TAU * 360.0 * t) * exp(-t * 70.0) * 0.55
		var leather := rng.randf_range(-1.0, 1.0) * exp(-t * 240.0) * 0.45
		out[i] = (wood + leather) * 0.9
	return _make_wav(out)


func _build_pocket_drop() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.28)
	var out := PackedFloat32Array()
	out.resize(count)
	var hits := [0.0, 0.075, 0.155]
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var sum := 0.0
		for h_idx in range(hits.size()):
			var dt := t - float(hits[h_idx])
			if dt >= 0.0:
				var gain := pow(0.65, float(h_idx))
				var freq := 210.0 - float(h_idx) * 28.0
				sum += sin(TAU * freq * dt) * exp(-dt * 42.0) * gain
		out[i] = sum * 0.72
	return _make_wav(out)


func _build_foul_tone() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.34)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var freq := 220.0 if t < 0.16 else 164.81
		var local_t := t if t < 0.16 else t - 0.16
		var env := exp(-local_t * 14.0) * minf(local_t * 120.0, 1.0)
		out[i] = (sin(TAU * freq * t) * 0.7 + sin(TAU * freq * 2.0 * t) * 0.2) * env
	return _make_wav(out)


func _build_win_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.65)
	var out := PackedFloat32Array()
	out.resize(count)
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var starts := [0.0, 0.11, 0.22, 0.34]
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var sum := 0.0
		for n_idx in range(notes.size()):
			var dt := t - float(starts[n_idx])
			if dt >= 0.0:
				var env := exp(-dt * 7.5) * minf(dt * 90.0, 1.0)
				sum += sin(TAU * float(notes[n_idx]) * dt) * env * 0.42
		out[i] = sum
	return _make_wav(out)
