extends Node

# Процедурный генератор звуковых эффектов и фоновой дворянской музыки (фортепиано + скрипка).
# Два плавно сменяющихся зацикленных трека: дневной вальс (G major) и ночной ноктюрн (E minor).

var muted: bool = false
var music_enabled: bool = true
var music_volume: float = 0.70 # 0.0 .. 1.0 (регулируется кнопками − / + в настройках)

var _cache := {}
var _player_pool: Array[AudioStreamPlayer] = []
var _music_day: AudioStreamPlayer
var _music_night: AudioStreamPlayer
var _music_blend: float = 0.0 # 0.0 = день, 1.0 = ночь

const SAMPLE_RATE := 22050
const MUSIC_RATE := 16000
const MUSIC_VOL_DB := -9.0

func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_player_pool.append(p)
	_build_sounds()
	_setup_music_players()

func _process(delta: float) -> void:
	if _music_day == null or _music_night == null:
		return
	var target := 1.0 if GameState.is_night() else 0.0
	_music_blend = move_toward(_music_blend, target, delta * 0.38) # ~2.6 сек кроссфейд

	if muted or not music_enabled:
		_music_day.volume_db = -80.0
		_music_night.volume_db = -80.0
		return

	# Равномощный кроссфейд (cos / sin) с учётом пользовательской громкости музыки
	var master_gain := clampf(music_volume, 0.0, 1.0)
	if master_gain <= 0.001:
		_music_day.volume_db = -80.0
		_music_night.volume_db = -80.0
		return
	var day_gain := cos(_music_blend * PI * 0.5) * master_gain
	var night_gain := sin(_music_blend * PI * 0.5) * master_gain
	_music_day.volume_db = MUSIC_VOL_DB + linear_to_db(maxf(0.0001, day_gain))
	_music_night.volume_db = MUSIC_VOL_DB + linear_to_db(maxf(0.0001, night_gain))

func toggle_mute() -> bool:
	muted = not muted
	return muted

func toggle_music() -> bool:
	music_enabled = not music_enabled
	return music_enabled

func change_music_volume(delta_vol: float) -> float:
	music_volume = clampf(snappedf(music_volume + delta_vol, 0.05), 0.0, 1.0)
	if music_volume > 0.0 and not music_enabled:
		music_enabled = true
	return music_volume

func play_sfx(sfx_name: String) -> void:
	if muted or not _cache.has(sfx_name):
		return
	for p in _player_pool:
		if not p.playing:
			p.stream = _cache[sfx_name]
			p.play()
			return

# === ФОНОВАЯ МУЗЫКА (ФОРТЕПИАНО + СКРИПКА) ===
func _setup_music_players() -> void:
	_music_day = AudioStreamPlayer.new()
	_music_day.stream = _compose_day_waltz()
	_music_day.volume_db = MUSIC_VOL_DB
	add_child(_music_day)

	_music_night = AudioStreamPlayer.new()
	_music_night.stream = _compose_night_nocturne()
	_music_night.volume_db = -80.0
	add_child(_music_night)

	_music_day.play()
	_music_night.play()

func _midi_hz(m: int) -> float:
	return 440.0 * pow(2.0, float(m - 69) / 12.0)

func _add_piano_note(buf: PackedFloat32Array, start_s: float, dur_s: float, midi: int, amp: float) -> void:
	var n := buf.size()
	var s0 := int(start_s * MUSIC_RATE)
	var len_s := int(dur_s * MUSIC_RATE)
	var freq := _midi_hz(midi)
	for i in range(len_s):
		var idx := s0 + i
		if idx < 0 or idx >= n:
			continue
		var t := float(i) / MUSIC_RATE
		var atk := minf(1.0, t / 0.014)
		var env := atk * exp(-t * 1.45) * (1.0 - maxf(0.0, (t - (dur_s - 0.12)) / 0.12))
		var ph := t * freq * TAU
		var v := sin(ph) * 0.72 + sin(ph * 2.0) * 0.20 * exp(-t * 2.8) + sin(ph * 3.0) * 0.08 * exp(-t * 4.5)
		buf[idx] += v * env * amp

func _add_violin_note(buf: PackedFloat32Array, start_s: float, dur_s: float, midi: int, amp: float) -> void:
	var n := buf.size()
	var s0 := int(start_s * MUSIC_RATE)
	var len_s := int(dur_s * MUSIC_RATE)
	var freq := _midi_hz(midi)
	var phase := 0.0
	var atk_len := minf(0.24, dur_s * 0.28)
	var rel_len := minf(0.32, dur_s * 0.30)
	for i in range(len_s):
		var idx := s0 + i
		if idx < 0 or idx >= n:
			continue
		var t := float(i) / MUSIC_RATE
		var atk := minf(1.0, t / maxf(0.01, atk_len))
		var rel := minf(1.0, (dur_s - t) / maxf(0.01, rel_len))
		var env := sin(atk * PI * 0.5) * sin(maxf(0.0, rel) * PI * 0.5)
		# Лёгкое тёплое вибрато смычка после вступления
		var vib_amt := clampf((t - 0.15) / 0.4, 0.0, 1.0) * 0.0042
		var inst_f := freq * (1.0 + sin(t * 5.2 * TAU) * vib_amt)
		phase += inst_f * TAU / MUSIC_RATE
		var v := sin(phase) * 0.58 + sin(phase * 2.0) * 0.26 + sin(phase * 3.0) * 0.11 + sin(phase * 4.0) * 0.05
		buf[idx] += v * env * amp

func _finalize_loop(buf: PackedFloat32Array, lp_alpha: float) -> AudioStreamWAV:
	var n := buf.size()
	# Мягкое камерное эхо (реверберация зала), завёрнутое в цикл для бесшовности
	var wet := PackedFloat32Array()
	wet.resize(n)
	var taps := [[0.23, 0.20], [0.43, 0.12], [0.67, 0.07]]
	for i in range(n):
		var s := buf[i]
		for tap in taps:
			var d := int(float(tap[0]) * MUSIC_RATE)
			s += buf[(i - d + n) % n] * float(tap[1])
		wet[i] = s

	# Фильтр низких частот для бархатистого «салонного» звучания
	var out := PackedByteArray()
	out.resize(n * 2)
	var prev := 0.0
	for i in range(n):
		prev = prev + lp_alpha * (wet[i] - prev)
		# Мягкое ограничение, чтобы не было клиппинга
		var lim := prev / (1.0 + absf(prev) * 0.35)
		out.encode_s16(i * 2, int(clampf(lim, -1.0, 1.0) * 28000.0))

	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MUSIC_RATE
	w.stereo = false
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	w.data = out
	return w

func _compose_day_waltz() -> AudioStreamWAV:
	# Светлый дворянский вальс (3/4, G major: G - Em - C - D - G - Em - Am - D)
	var beat := 0.78 # ~77 BPM
	var bars := 8
	var total_s := float(bars * 3) * beat
	var buf := PackedFloat32Array()
	buf.resize(int(total_s * MUSIC_RATE))

	var chords := [
		[43, 55, 59, 62], # G
		[40, 52, 55, 59], # Em
		[48, 55, 60, 64], # C
		[50, 57, 62, 66], # D
		[43, 55, 59, 62], # G
		[40, 52, 55, 59], # Em
		[45, 52, 57, 60], # Am
		[50, 57, 62, 66], # D
	]
	for b in range(bars):
		var t0 := float(b * 3) * beat
		var ch: Array = chords[b]
		# Бас + мягкие арпеджио фортепиано (раз-два-три)
		_add_piano_note(buf, t0, beat * 2.8, ch[0], 0.24)
		_add_piano_note(buf, t0 + beat * 0.5, beat * 1.6, ch[1], 0.14)
		_add_piano_note(buf, t0 + beat * 1.0, beat * 1.8, ch[2], 0.15)
		_add_piano_note(buf, t0 + beat * 1.5, beat * 1.3, ch[3], 0.12)
		_add_piano_note(buf, t0 + beat * 2.0, beat * 1.4, ch[2], 0.13)

	# Певучая мелодия скрипки: {такт, доля, длит_в_долях, midi}
	var melody := [
		[0, 0.0, 2.0, 74], [0, 2.0, 1.0, 71],
		[1, 0.0, 1.5, 72], [1, 1.5, 1.5, 71],
		[2, 0.0, 2.0, 69], [2, 2.0, 1.0, 72],
		[3, 0.0, 2.8, 74],
		[4, 0.0, 1.5, 79], [4, 1.5, 1.5, 76],
		[5, 0.0, 2.0, 74], [5, 2.0, 1.0, 71],
		[6, 0.0, 1.5, 72], [6, 1.5, 1.5, 69],
		[7, 0.0, 2.8, 66],
	]
	for n in melody:
		var ts := (float(n[0] * 3) + float(n[1])) * beat
		var ds := float(n[2]) * beat
		_add_violin_note(buf, ts, ds, int(n[3]), 0.19)

	return _finalize_loop(buf, 0.42)

func _compose_night_nocturne() -> AudioStreamWAV:
	# Тихий вечерний ноктюрн (4/4, E minor: Em - C - Am - B7 - Em - C - F#dim - B)
	var beat := 0.96 # ~62 BPM
	var bars := 8
	var total_s := float(bars * 4) * beat
	var buf := PackedFloat32Array()
	buf.resize(int(total_s * MUSIC_RATE))

	var chords := [
		[40, 47, 52, 55, 59], # Em
		[36, 48, 52, 55, 60], # C
		[45, 52, 57, 60, 64], # Am
		[47, 54, 57, 59, 63], # B7
		[40, 47, 52, 55, 59], # Em
		[36, 48, 52, 55, 60], # C
		[42, 48, 54, 57, 60], # F#dim
		[47, 51, 54, 59, 63], # B
	]
	for b in range(bars):
		var t0 := float(b * 4) * beat
		var ch: Array = chords[b]
		_add_piano_note(buf, t0, beat * 3.8, ch[0], 0.25)
		_add_piano_note(buf, t0 + beat * 0.65, beat * 2.6, ch[1], 0.11)
		_add_piano_note(buf, t0 + beat * 1.35, beat * 2.2, ch[2], 0.12)
		_add_piano_note(buf, t0 + beat * 2.10, beat * 1.9, ch[3], 0.11)
		_add_piano_note(buf, t0 + beat * 2.95, beat * 1.8, ch[4], 0.10)

	# Меланхоличная приглушённая скрипка
	var melody := [
		[0, 0.5, 3.3, 67],
		[1, 0.0, 2.2, 64], [1, 2.2, 1.7, 67],
		[2, 0.0, 2.6, 69], [2, 2.6, 1.3, 67],
		[3, 0.0, 3.8, 66],
		[4, 0.5, 2.0, 71], [4, 2.5, 1.4, 67],
		[5, 0.0, 3.5, 64],
		[6, 0.0, 2.0, 66], [6, 2.0, 1.8, 63],
		[7, 0.0, 3.8, 64],
	]
	for n in melody:
		var ts := (float(n[0] * 4) + float(n[1])) * beat
		var ds := float(n[2]) * beat
		_add_violin_note(buf, ts, ds, int(n[3]), 0.16)

	return _finalize_loop(buf, 0.30)

# === ЗВУКОВЫЕ ЭФФЕКТЫ ===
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
