extends Node

# Процедурный генератор звуков без внешних ассетов.

var muted: bool = false
var _cache := {}
var _player_pool: Array[AudioStreamPlayer] = []
const SAMPLE_RATE := 22050

func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_player_pool.append(p)
	_build_sounds()

func toggle_mute() -> bool:
	muted = not muted
	return muted

func play_sfx(sfx_name: String) -> void:
	if muted or not _cache.has(sfx_name):
		return
	for p in _player_pool:
		if not p.playing:
			p.stream = _cache[sfx_name]
			p.play()
			return

func _build_sounds() -> void:
	_cache["click"] = _tone(520.0, 0.045, 0.25, "tri")
	_cache["paper"] = _noise_burst(0.09, 0.16)
	_cache["coin"] = _dual_tone(1240.0, 1660.0, 0.14, 0.22)
	_cache["chop"] = _impact_wood(0.11, 0.35)
	_cache["hammer"] = _dual_tone(420.0, 860.0, 0.14, 0.28)
	_cache["build"] = _chord([261.6, 329.6, 392.0], 0.28, 0.22)
	_cache["chime"] = _chord([523.2, 659.2, 784.0], 0.32, 0.20)
	_cache["day"] = _tone(392.0, 0.35, 0.18, "sine")
	_cache["alert"] = _dual_tone(290.0, 220.0, 0.36, 0.26)
	_cache["victory"] = _chord([392.0, 493.8, 587.3, 784.0], 0.55, 0.22)

func _make_wav(samples: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SAMPLE_RATE
	w.stereo = false
	w.data = samples
	return w

func _pack_sample(buf: PackedByteArray, idx: int, val: float) -> void:
	var s := int(clamp(val, -1.0, 1.0) * 32000.0)
	buf.encode_s16(idx * 2, s)

func _tone(freq: float, dur: float, amp: float, kind: String) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		var env := pow(1.0 - float(i) / count, 1.8)
		var ph := fmod(t * freq, 1.0)
		var v := sin(ph * TAU)
		if kind == "tri":
			v = 2.0 * abs(2.0 * ph - 1.0) - 1.0
		_pack_sample(buf, i, v * env * amp)
	return _make_wav(buf)

func _dual_tone(f1: float, f2: float, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		var f := f1 if i < int(count * 0.5) else f2
		var env := pow(1.0 - float(i) / count, 1.5)
		_pack_sample(buf, i, sin(t * f * TAU) * env * amp)
	return _make_wav(buf)

func _chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		var env := pow(1.0 - float(i) / count, 1.6)
		var v := 0.0
		for f in freqs:
			v += sin(t * float(f) * TAU)
		v /= max(1.0, float(freqs.size()))
		_pack_sample(buf, i, v * env * amp)
	return _make_wav(buf)

func _noise_burst(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	var prev := 0.0
	for i in range(count):
		var env := sin(float(i) / count * PI)
		var n := rng.randf_range(-1.0, 1.0)
		prev = prev * 0.6 + n * 0.4
		_pack_sample(buf, i, prev * env * amp)
	return _make_wav(buf)

func _impact_wood(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(dur * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		var env := pow(1.0 - float(i) / count, 3.0)
		var f := lerpf(160.0, 65.0, float(i) / count)
		var v := sin(t * f * TAU) * 0.75 + rng.randf_range(-1.0, 1.0) * 0.25
		_pack_sample(buf, i, v * env * amp)
	return _make_wav(buf)
