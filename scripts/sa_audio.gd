class_name SAAudio
extends Node
## Procedural 16-bit WAV sound synthesizer for GTA San Andreas × Skate 3.
## Zero external assets required; generates crisp SFX in memory at startup.

const MIX_RATE := 22050
var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0
var muted := false

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_pool.append(p)
	_build_all_sfx()

func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _build_all_sfx() -> void:
	_streams["pistol"] = _gen_shot(0.14, 190.0, 0.85)
	_streams["smg"] = _gen_shot(0.085, 290.0, 0.72)
	_streams["rifle"] = _gen_shot(0.13, 155.0, 0.92)
	_streams["shotgun"] = _gen_shot(0.24, 95.0, 1.0)
	_streams["explosion"] = _gen_explosion(0.65)
	_streams["melee"] = _gen_sweep(0.14, 480.0, 140.0, 0.45, true)
	_streams["ollie"] = _gen_ollie(0.16)
	_streams["land"] = _gen_shot(0.09, 110.0, 0.55)
	_streams["grind"] = _gen_grind(0.12)
	_streams["bail"] = _gen_explosion(0.32)
	_streams["trick"] = _gen_chime(587.3, 880.0, 0.18)
	_streams["cash"] = _gen_chime(784.0, 1174.6, 0.16)
	_streams["dash"] = _gen_sweep(0.18, 220.0, 760.0, 0.42, true)
	_streams["hydraulics"] = _gen_sweep(0.22, 160.0, 420.0, 0.5, false)
	_streams["horn"] = _gen_horn(0.28)
	_load_cc0_audio()
	_build_engine_loop()

## CC0 audio pack (OpenGameArt): combat SFX by untamedpixels (150 pack),
## reload clicks by BMacZero, footsteps/bullet hits by Spring Spring.
## Loaded at runtime from assets/cc0/audio; procedural synth stays as fallback.
const CC0_DIR := "res://assets/cc0/audio"

func _load_cc0_audio() -> void:
	var mapping := {
		"pistol": "combat150/02_combat_ranged/ShootShort_s01.wav",
		"rifle": "combat150/02_combat_ranged/Shoot_01_s01.wav",
		"smg": "combat150/02_combat_ranged/Shoot_04_s01.wav",
		"shotgun": "combat150/02_combat_ranged/HeavyShot_01_s01.wav",
		"explosion": "combat150/03_explosions_destruction/explosion_crunch_001_48kHz_16bit_1.36s_5803a7f0_s04.wav",
		"explosion_big": "dull_explosion.wav",
		"melee": "combat150/01_combat_melee/impact_punch_medium_000_48kHz_16bit_0.36s_bd322da3_s02.wav",
		"melee_heavy": "combat150/01_combat_melee/impact_punch_heavy_000_48kHz_16bit_0.65s_8fb58ba7_s02.wav",
		"reload": "clipload2.wav",
		"reload_bullet": "singlebullet1.wav",
		"footsteps": "footsteps1.wav",
		"bullethit": "bullethit.wav",
		"ricochet": "bulletcrackle.wav",
		"player_hit": "player_hit.wav",
		"glass": "combat150/03_explosions_destruction/BreakGlass_01_s01.wav",
		"land_impact": "combat150/01_combat_melee/SmallImpact_02_s01.wav"
	}
	for key in mapping:
		var path := CC0_DIR + "/" + str(mapping[key])
		var stream := _load_wav_file(path)
		if stream != null:
			_streams[key] = stream

func _load_wav_file(path: String) -> AudioStreamWAV:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var data := f.get_buffer(f.get_length())
	f.close()
	if data.size() < 44:
		return null
	if data.slice(0, 4).get_string_from_ascii() != "RIFF" or data.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var pos := 12
	var fmt_bits := 0
	var fmt_chans := 0
	var fmt_rate := 0
	var pcm_data := PackedByteArray()
	var fmt_ok := false
	while pos + 8 <= data.size():
		var cid := data.slice(pos, pos + 4).get_string_from_ascii()
		var clen := data.decode_u32(pos + 4)
		if cid == "fmt ":
			fmt_chans = data.decode_u16(pos + 10)
			fmt_rate = data.decode_u32(pos + 12)
			fmt_bits = data.decode_u16(pos + 22)
			fmt_ok = fmt_bits == 16
			if not fmt_ok:
				return null
		elif cid == "data":
			pcm_data = data.slice(pos + 8, pos + 8 + clen)
			break
		pos += 8 + clen + (clen & 1)
	if not fmt_ok or pcm_data.is_empty():
		return null
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = fmt_rate if fmt_rate > 0 else 44100
	wav.stereo = fmt_chans >= 2
	wav.data = pcm_data
	return wav

## Procedural engine rumble for driving (pitch scales with speed).
var _engine_player: AudioStreamPlayer = null

func _build_engine_loop() -> void:
	var dur := 0.9
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6161
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var u := float(i) / float(max(1, n - 1))
		var env := sin(u * PI)
		var sub := sin(TAU * 38.0 * t) * 0.5
		var wob := sin(TAU * 57.0 * t) * (0.32 + 0.1 * sin(TAU * 2.3 * t))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.06)
		s[i] = clampf((sub + wob + lp * 0.5) * env, -1.0, 1.0) * 0.7
	_engine_player = AudioStreamPlayer.new()
	_engine_player.volume_db = -16.0
	add_child(_engine_player)
	_streams["engine"] = _make_wav(s)

func update_engine(driving: bool, speed_ms := 0.0) -> void:
	if _engine_player == null or muted:
		if _engine_player != null and _engine_player.playing:
			_engine_player.stop()
		return
	if driving and _streams.has("engine"):
		if not _engine_player.playing:
			_engine_player.stream = _streams["engine"]
			_engine_player.play()
		_engine_player.pitch_scale = clampf(0.72 + speed_ms * 0.017, 0.7, 2.1)
	elif _engine_player.playing:
		_engine_player.stop()

func _gen_shot(dur: float, base_hz: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base_hz * 100.0)
	for i in n:
		var t := float(i) / MIX_RATE
		var env := exp(-t * (28.0 / maxf(0.08, dur * 4.0)))
		var punch := sin(TAU * base_hz * exp(-t * 14.0) * t)
		var noise := rng.randf_range(-1.0, 1.0)
		s[i] = (noise * 0.68 + punch * 0.55) * env * gain
	return _make_wav(s)

func _gen_explosion(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var env := exp(-t * (4.5 / maxf(0.2, dur)))
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.14)
		var sub := sin(TAU * 52.0 * t * exp(-t * 2.5))
		s[i] = (lp * 0.85 + sub * 0.6) * env * 0.95
	return _make_wav(s)

func _gen_sweep(dur: float, f0: float, f1: float, gain: float, noisy: bool) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var phase := 0.0
	for i in n:
		var u := float(i) / float(max(1, n - 1))
		var freq := lerpf(f0, f1, u)
		phase += TAU * freq / MIX_RATE
		var env := sin(u * PI)
		var sig := sin(phase) * (0.55 if noisy else 0.9)
		if noisy:
			sig += rng.randf_range(-0.45, 0.45)
		s[i] = sig * env * gain
	return _make_wav(s)

func _gen_ollie(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for i in n:
		var t := float(i) / MIX_RATE
		var snap := exp(-t * 55.0) * (sin(TAU * 360.0 * t) * 0.6 + rng.randf_range(-0.6, 0.6))
		var pop := exp(-maxf(0.0, t - 0.03) * 32.0) * sin(TAU * 185.0 * t) * 0.45
		s[i] = (snap + pop) * 0.85
	return _make_wav(s)

func _gen_grind(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in n:
		var u := float(i) / float(max(1, n - 1))
		var t := float(i) / MIX_RATE
		var env := sin(u * PI)
		var metal := sin(TAU * 1420.0 * t) * 0.25 + sin(TAU * 2310.0 * t) * 0.18 + rng.randf_range(-0.45, 0.45)
		s[i] = metal * env * 0.42
	return _make_wav(s)

func _gen_chime(f1: float, f2: float, dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var u := float(i) / float(max(1, n - 1))
		var t := float(i) / MIX_RATE
		var f := f1 if u < 0.45 else f2
		var env := exp(-t * 10.0)
		s[i] = (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.2) * env * 0.55
	return _make_wav(s)

func _gen_horn(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var u := float(i) / float(max(1, n - 1))
		var t := float(i) / MIX_RATE
		var env := minf(1.0, u * 12.0) * minf(1.0, (1.0 - u) * 10.0)
		var sig := sin(TAU * 370.0 * t) * 0.5 + sin(TAU * 466.0 * t) * 0.45
		s[i] = clampf(sig * 1.4, -0.8, 0.8) * env * 0.5
	return _make_wav(s)

func play(sfx_name: String, vol_db := -7.0, pitch := 1.0) -> void:
	if muted or not _streams.has(sfx_name) or _pool.is_empty():
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _streams[sfx_name]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

# ------------------------------------------------------------------
# Procedural radio: ORIGINAL synthesized station loops (bass + drums +
# lead patterns per station character). No copyrighted tracks are
# extracted from the game install; each station is generated in memory.
# ------------------------------------------------------------------
var _radio_loops: Dictionary = {}
var _radio_player: AudioStreamPlayer = null
var _radio_current := ""

func ensure_radio_player() -> void:
	if _radio_player == null:
		_radio_player = AudioStreamPlayer.new()
		_radio_player.volume_db = -13.0
		add_child(_radio_player)

func station_params(station: String) -> Dictionary:
	match station.to_upper():
		"RADIO LOS SANTOS":
			return {"bpm": 92.0, "bass": [0, 3, 5, 3, 0, -2, 0, 3], "wave": "saw", "lead": true, "lead_wave": "sine", "swing": 0.16}
		"PLAYBACK FM":
			return {"bpm": 86.0, "bass": [0, 0, 7, 5, 3, 3, 0, -5], "wave": "square", "lead": true, "lead_wave": "triangle", "swing": 0.1}
		"K-DST":
			return {"bpm": 118.0, "bass": [0, 5, 7, 5, 0, 5, 10, 7], "wave": "saw", "lead": true, "lead_wave": "saw", "swing": 0.0}
		"RADIO X":
			return {"bpm": 164.0, "bass": [0, 0, 5, 5, 3, 3, 7, 7], "wave": "square", "lead": false, "lead_wave": "saw", "swing": 0.0}
		"BOUNCE FM":
			return {"bpm": 104.0, "bass": [0, 3, 5, 7, 5, 3, 0, -2], "wave": "triangle", "lead": true, "lead_wave": "square", "swing": 0.2}
		"K-JAH WEST":
			return {"bpm": 76.0, "bass": [0, 0, -5, 0, 3, 0, -2, 0], "wave": "sine", "lead": true, "lead_wave": "sine", "swing": 0.24}
		"SF-UR":
			return {"bpm": 128.0, "bass": [0, 0, 0, 0, 5, 5, 3, 3], "wave": "saw", "lead": true, "lead_wave": "saw", "swing": 0.0}
		"CSR 103.9":
			return {"bpm": 94.0, "bass": [0, 4, 7, 4, 0, 5, 3, 0], "wave": "sine", "lead": true, "lead_wave": "sine", "swing": 0.12}
	return {"bpm": 100.0, "bass": [0, 3, 5, 7, 5, 3, 0, -2], "wave": "saw", "lead": false, "lead_wave": "sine", "swing": 0.1}

func _note_hz(root: float, semi: float) -> float:
	return root * pow(2.0, semi / 12.0)

func build_radio_loop(station: String) -> void:
	if _radio_loops.has(station.to_upper()):
		return
	ensure_radio_player()
	var p := station_params(station)
	var bpm := float(p["bpm"])
	var beat := 60.0 / bpm
	var bars := 4
	var total := beat * 4.0 * float(bars)
	var n := int(total * MIX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var root := 55.0
	var bass: Array = p["bass"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(station.to_upper()) & 0x7FFFFFFF
	for i in n:
		var t := float(i) / MIX_RATE
		var bpos := fposmod(t, beat * 4.0)
		var beat_idx := int(bpos / beat)
		var in_beat := fposmod(bpos, beat)
		var env := exp(-in_beat * 9.0)
		# Bass line: one note per beat from the station pattern
		var bass_hz := _note_hz(root, float(bass[beat_idx % bass.size()]))
		var wtype := str(p["wave"])
		var bass_sig := sin(TAU * bass_hz * t)
		if wtype == "saw":
			bass_sig = (2.0 * fposmod(bass_hz * t, 1.0) - 1.0) * 0.8
		elif wtype == "square":
			bass_sig = signf(sin(TAU * bass_hz * t)) * 0.7
		elif wtype == "triangle":
			bass_sig = (2.0 / PI) * asin(sin(TAU * bass_hz * t)) * 0.9
		var v := bass_sig * env * 0.34
		# Drums: kick on beat 0/2, snare 1/3, hats on 8ths
		if beat_idx == 0 or beat_idx == 2:
			if in_beat < 0.09:
				v += sin(TAU * 52.0 * in_beat) * exp(-in_beat * 26.0) * 0.5
		else:
			if in_beat < 0.07:
				v += rng.randf_range(-1.0, 1.0) * exp(-in_beat * 34.0) * 0.32
		if fposmod(in_beat, beat * 0.5) < 0.02:
			v += rng.randf_range(-1.0, 1.0) * 0.08
		# Lead: melodic answering phrase every other bar
		if bool(p["lead"]) and int(t / (beat * 4.0)) % 2 == 1:
			var lpos := fposmod(bpos, beat * 2.0)
			var lsemi: float = [12.0, 15.0, 17.0, 19.0, 17.0, 15.0][int(lpos / (beat * 0.5)) % 6]
			var lhz := _note_hz(root * 4.0, lsemi)
			var lwave := str(p["lead_wave"])
			var lsig := sin(TAU * lhz * t)
			if lwave == "saw":
				lsig = (2.0 * fposmod(lhz * t, 1.0) - 1.0) * 0.6
			elif lwave == "square":
				lsig = signf(sin(TAU * lhz * t)) * 0.5
			elif lwave == "triangle":
				lsig = (2.0 / PI) * asin(sin(TAU * lhz * t)) * 0.7
			v += lsig * exp(-fposmod(lpos, beat * 0.5) * 10.0) * 0.16
		s[i] = clampf(v, -1.0, 1.0)
	# Fade the loop seam
	var fade_n := mini(int(0.02 * MIX_RATE), n / 8)
	for i in fade_n:
		s[i] *= float(i) / float(fade_n)
		s[n - 1 - i] *= float(i) / float(fade_n)
	_radio_loops[station.to_upper()] = _make_wav(s)

func play_radio(station: String) -> void:
	ensure_radio_player()
	var su := station.to_upper()
	if not _radio_loops.has(su):
		build_radio_loop(su)
	if _radio_player == null or muted:
		return
	if _radio_current == su and _radio_player.playing:
		return
	_radio_player.stream = _radio_loops[su]
	_radio_player.play()
	_radio_current = su

func stop_radio() -> void:
	if _radio_player != null:
		_radio_player.stop()
	_radio_current = ""

func radio_playing() -> bool:
	return _radio_player != null and _radio_player.playing
