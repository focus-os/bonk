class_name SfxSynth
extends Node

const MIX_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 8
const VOLUME_DB: float = -8.0

const BONK_HIT_MIN_GAP: float = 0.045
const ENEMY_KILL_MIN_GAP: float = 0.035
const XP_COMBO_WINDOW: float = 0.55

const CLIP_NAMES: Array[String] = [
	"bonk_hit",
	"enemy_kill",
	"xp_pickup",
	"jump_slam",
	"level_up",
	"player_hurt",
	"gold_pickup",
	"shrine_complete",
	"chest_open",
]

var _clips: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _muted: bool = false
var _rng := RandomNumberGenerator.new()

var _now: float = 0.0
var _last_bonk_time: float = -10.0
var _last_kill_time: float = -10.0
var _last_xp_time: float = -10.0
var _last_gold_time: float = -10.0
var _xp_combo: int = 0
var _baked: bool = false


const WIND_BUS_NAME: String = "Wind"
const WIND_BASE_CUTOFF_HZ: float = 350.0
const WIND_CUTOFF_RATIO: float = 12.0
const WIND_MAX_VOL_LINEAR: float = 0.42
const SLIDE_MAX_VOL_LINEAR: float = 0.30
const BHOP_MAX_POLYPHONY: int = 4

var _wind_player: AudioStreamPlayer = null
var _slide_player: AudioStreamPlayer = null
var _bhop_player: AudioStreamPlayer = null
var _wind_lp: AudioEffectLowPassFilter = null
var _smooth_wt: float = 0.0
var _smooth_slide: float = 0.0


const HIT_COOLDOWN_MS: int = 45
const KILL_COOLDOWN_MS: int = 40
const XP_COOLDOWN_MS: int = 35
const XP_COMBO_RESET_MS: int = 350
const ENEMY_CAST_COOLDOWN_MS: int = 120
const TELEGRAPH_POP_COOLDOWN_MS: int = 90
const REAR_WARNING_COOLDOWN_MS: int = 350

var _poly_hit_player: AudioStreamPlayer = null
var _poly_kill_player: AudioStreamPlayer = null
var _poly_xp_player: AudioStreamPlayer = null
var _poly_cast_player: AudioStreamPlayer = null
var _poly_pop_player: AudioStreamPlayer = null
var _poly_warn_player: AudioStreamPlayer = null
var _last_bonk_ms: int = -1000
var _last_kill_ms: int = -1000
var _last_xp_ms: int = -1000
var _last_xp_combo_ms: int = -1000
var _last_cast_ms: int = -1000
var _last_pop_ms: int = -1000
var _last_rear_warn_ms: int = -1000


func _ready() -> void:
	_rng.seed = 314159
	_ensure_master_limiter()
	_ensure_wind_bus()
	_ensure_baked()
	_build_player_pool()
	_build_poly_players()
	_build_speed_audio_players()


func _process(delta: float) -> void:
	_now += delta


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _players:
		if p != null:
			p.stop()
			p.stream = null
	for pp: AudioStreamPlayer in [_poly_hit_player, _poly_kill_player, _poly_xp_player]:
		if pp != null:
			pp.stop()
			pp.stream = null
	_poly_hit_player = null
	_poly_kill_player = null
	_poly_xp_player = null
	if _wind_player != null:
		_wind_player.stop()
		_wind_player.stream = null
	if _slide_player != null:
		_slide_player.stop()
		_slide_player.stream = null
	if _bhop_player != null:
		_bhop_player.stop()
		_bhop_player.stream = null
	_wind_lp = null
	_clips.clear()


func _ensure_master_limiter() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx == -1:
		return
	for i: int in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.3
	limiter.pre_gain_db = 0.0
	limiter.release = 0.1
	AudioServer.add_bus_effect(master_idx, limiter)


func _ensure_wind_bus() -> void:
	var bus_idx: int = AudioServer.get_bus_index(WIND_BUS_NAME)
	if bus_idx == -1:
		bus_idx = AudioServer.bus_count
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, WIND_BUS_NAME)
		AudioServer.set_bus_send(bus_idx, "Master")
	_wind_lp = null
	for i: int in range(AudioServer.get_bus_effect_count(bus_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_wind_lp = fx as AudioEffectLowPassFilter
			break
	if _wind_lp == null:
		_wind_lp = AudioEffectLowPassFilter.new()
		_wind_lp.cutoff_hz = WIND_BASE_CUTOFF_HZ
		_wind_lp.resonance = 0.65
		AudioServer.add_bus_effect(bus_idx, _wind_lp)


func _ensure_baked() -> void:
	if _baked:
		return
	_baked = true
	_clips["bonk_hit"] = _bake_bonk_hit()
	_clips["enemy_kill"] = _bake_enemy_kill()
	_clips["xp_pickup"] = _bake_xp_pickup()
	_clips["jump_slam"] = _bake_jump_slam()
	_clips["level_up"] = _bake_level_up()
	_clips["player_hurt"] = _bake_player_hurt()
	_clips["gold_pickup"] = _bake_gold_pickup()
	_clips["shrine_complete"] = _bake_shrine_complete()
	_clips["chest_open"] = _bake_chest_open()
	_clips["wind_loop"] = _bake_wind_loop()
	_clips["slide_loop"] = _bake_slide_loop()
	_clips["bhop_cue"] = _bake_bhop_cue()
	_clips["enemy_cast"] = _bake_enemy_cast()
	_clips["telegraph_pop"] = _bake_telegraph_pop()
	_clips["shield_break"] = _bake_shield_break()
	_clips["rear_warning"] = _bake_rear_warning()


func _build_player_pool() -> void:
	if not _players.is_empty():
		return
	for i: int in range(PLAYER_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.volume_db = VOLUME_DB
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func _build_poly_players() -> void:
	_poly_hit_player = _make_poly_player("PolyHitPlayer", 6)
	_poly_kill_player = _make_poly_player("PolyKillPlayer", 4)
	_poly_xp_player = _make_poly_player("PolyXpPlayer", 6)
	_poly_cast_player = _make_poly_player("PolyCastPlayer", 4)
	_poly_pop_player = _make_poly_player("PolyPopPlayer", 4)
	_poly_warn_player = _make_poly_player("PolyWarnPlayer", 2)


func _make_poly_player(node_name: String, max_voices: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.volume_db = VOLUME_DB
	p.bus = "Master"
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = max_voices
	p.stream = poly
	add_child(p)
	p.play()
	return p


func _build_speed_audio_players() -> void:
	if _wind_player != null:
		return
	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "WindLoopPlayer"
	_wind_player.bus = WIND_BUS_NAME
	_wind_player.stream = _clips.get("wind_loop", null)
	_wind_player.volume_linear = 0.0
	add_child(_wind_player)
	if _wind_player.stream != null and not _muted:
		_wind_player.play()

	_slide_player = AudioStreamPlayer.new()
	_slide_player.name = "SlideLoopPlayer"
	_slide_player.bus = "Master"
	_slide_player.stream = _clips.get("slide_loop", null)
	_slide_player.volume_linear = 0.0
	add_child(_slide_player)
	if _slide_player.stream != null and not _muted:
		_slide_player.play()

	_bhop_player = AudioStreamPlayer.new()
	_bhop_player.name = "BhopCuePlayer"
	_bhop_player.bus = "Master"
	_bhop_player.max_polyphony = BHOP_MAX_POLYPHONY
	_bhop_player.stream = _clips.get("bhop_cue", null)
	_bhop_player.volume_linear = 0.50
	add_child(_bhop_player)


func set_muted(muted: bool) -> void:
	_muted = muted
	if _muted:
		for p: AudioStreamPlayer in _players:
			if p.playing:
				p.stop()
		for pp: AudioStreamPlayer in [_poly_hit_player, _poly_kill_player, _poly_xp_player]:
			if pp != null and pp.playing:
				pp.stop()
		_smooth_wt = 0.0
		_smooth_slide = 0.0
		if _wind_player != null:
			_wind_player.volume_linear = 0.0
		if _slide_player != null:
			_slide_player.volume_linear = 0.0
		if _bhop_player != null and _bhop_player.playing:
			_bhop_player.stop()


func is_muted() -> bool:
	return _muted


func step_speed_audio(delta: float, horiz_spd: float, grounded_slide: bool) -> void:
	if _wind_player == null or _slide_player == null:
		return
	if _muted:
		_wind_player.volume_linear = 0.0
		_slide_player.volume_linear = 0.0
		return
	if _wind_player.stream != null and not _wind_player.playing:
		_wind_player.play()
	if _slide_player.stream != null and not _slide_player.playing:
		_slide_player.play()

	var dt: float = minf(delta, 0.05)
	var target_wt: float = clampf((horiz_spd - 10.0) / 36.0, 0.0, 1.0)
	_smooth_wt = lerpf(_smooth_wt, target_wt, 1.0 - exp(-6.0 * dt))
	_wind_player.volume_linear = _smooth_wt * _smooth_wt * WIND_MAX_VOL_LINEAR
	_wind_player.pitch_scale = lerpf(0.80, 1.55, _smooth_wt)
	if _wind_lp != null:
		_wind_lp.cutoff_hz = WIND_BASE_CUTOFF_HZ * pow(WIND_CUTOFF_RATIO, _smooth_wt)

	var slide_spd_t: float = clampf((horiz_spd - 4.0) / 28.0, 0.0, 1.0)
	var target_slide: float = slide_spd_t if grounded_slide else 0.0
	var slide_rate: float = 12.0 if grounded_slide else 25.0
	_smooth_slide = lerpf(_smooth_slide, target_slide, 1.0 - exp(-slide_rate * dt))
	_slide_player.volume_linear = _smooth_slide * SLIDE_MAX_VOL_LINEAR
	_slide_player.pitch_scale = lerpf(0.82, 1.42, slide_spd_t)


func play_bhop_cue(chain_count: int) -> void:
	if _muted or _bhop_player == null or _bhop_player.stream == null:
		return
	_bhop_player.pitch_scale = minf(1.0 + float(chain_count) * 0.04, 1.24)
	_bhop_player.play()


func reset_speed_audio() -> void:
	_smooth_wt = 0.0
	_smooth_slide = 0.0
	if _wind_player != null:
		_wind_player.volume_linear = 0.0
		_wind_player.pitch_scale = 0.80
	if _slide_player != null:
		_slide_player.volume_linear = 0.0
		_slide_player.pitch_scale = 0.82
	if _wind_lp != null:
		_wind_lp.cutoff_hz = WIND_BASE_CUTOFF_HZ


func _bake_wind_loop() -> AudioStreamWAV:
	var n: int = int(float(MIX_RATE) * 1.5)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var b0: float = 0.0
	var b1: float = 0.0
	for i: int in range(n):
		var white: float = _rng.randf_range(-1.0, 1.0)
		b0 = 0.96 * b0 + white * 0.04
		b1 = 0.84 * b1 + (white - b0) * 0.16
		var phase: float = float(i) / float(n)
		var breathe: float = 0.92 + 0.08 * sin(TAU * 2.0 * phase)
		raw[i] = clampf((b0 * 2.8 + b1 * 1.1) * breathe, -1.0, 1.0)
	_apply_loop_crossfade(raw, int(float(n) * 0.10))
	return _make_wav(raw, true)


func _bake_slide_loop() -> AudioStreamWAV:
	var n: int = int(float(MIX_RATE) * 1.0)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var prev: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var white: float = _rng.randf_range(-1.0, 1.0)
		var hp: float = white - prev
		prev = white
		lp = lp * 0.55 + hp * 0.45
		var phase: float = float(i) / float(n)
		var grit: float = 0.82 + 0.18 * sin(TAU * 13.0 * phase)
		raw[i] = clampf(lp * 0.42 * grit, -1.0, 1.0)
	_apply_loop_crossfade(raw, int(float(n) * 0.10))
	return _make_wav(raw, true)


func _bake_bhop_cue() -> AudioStreamWAV:
	var n: int = int(float(MIX_RATE) * 0.11)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(MIX_RATE)
		var env: float = exp(-t * 28.0)
		var freq: float = lerpf(260.0, 560.0, clampf(t / 0.08, 0.0, 1.0))
		phase += TAU * freq / float(MIX_RATE)
		var snap: float = _rng.randf_range(-1.0, 1.0) * exp(-t * 75.0) * 0.35
		var tone: float = sin(phase) * env * 0.52
		samples[i] = clampf(tone + snap, -1.0, 1.0)
	return _make_wav(samples, false)


func _apply_loop_crossfade(buf: PackedFloat32Array, fade_len: int) -> void:
	var n: int = buf.size()
	var fl: int = mini(fade_len, n / 4)
	for i: int in range(fl):
		var alpha: float = float(i) / float(max(fl, 1))
		var tail_idx: int = n - fl + i
		buf[tail_idx] = lerpf(buf[tail_idx], buf[i], alpha)



func get_clip(clip_name: String) -> AudioStreamWAV:
	_ensure_baked()
	if _clips.has(clip_name):
		return _clips[clip_name] as AudioStreamWAV
	return null


func get_clip_names() -> Array[String]:
	return CLIP_NAMES.duplicate()


func _play_clip(clip_name: String, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	if _muted:
		return
	_ensure_baked()
	if _players.is_empty():
		return
	var stream: AudioStreamWAV = _clips.get(clip_name, null) as AudioStreamWAV
	if stream == null:
		return
	var p: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = VOLUME_DB + vol_offset_db
	p.play()


func _play_poly(player: AudioStreamPlayer, clip_name: String, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	if _muted or player == null:
		return
	_ensure_baked()
	var stream: AudioStreamWAV = _clips.get(clip_name, null) as AudioStreamWAV
	if stream == null:
		return
	if not player.playing:
		player.play()
	var pb: AudioStreamPlaybackPolyphonic = player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if pb != null:
		pb.play_stream(stream, 0.0, vol_offset_db, pitch)


func play_bonk_hit() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_bonk_ms) < HIT_COOLDOWN_MS:
		return
	_last_bonk_ms = now_ms
	var pitch: float = _rng.randf_range(0.92, 1.12)
	_play_poly(_poly_hit_player, "bonk_hit", pitch, -1.5)


func play_enemy_kill() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_kill_ms) < KILL_COOLDOWN_MS:
		return
	_last_kill_ms = now_ms
	var pitch: float = _rng.randf_range(0.94, 1.08)
	_play_poly(_poly_kill_player, "enemy_kill", pitch, 0.0)


func play_xp_pickup() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_xp_ms) < XP_COOLDOWN_MS:
		return
	if (now_ms - _last_xp_combo_ms) <= XP_COMBO_RESET_MS:
		_xp_combo = mini(_xp_combo + 1, 12)
	else:
		_xp_combo = 0
	_last_xp_ms = now_ms
	_last_xp_combo_ms = now_ms
	var pitch: float = pow(2.0, float(_xp_combo) / 12.0)
	_play_poly(_poly_xp_player, "xp_pickup", pitch, -2.0)


func play_enemy_cast() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_cast_ms) < ENEMY_CAST_COOLDOWN_MS:
		return
	_last_cast_ms = now_ms
	var pitch: float = _rng.randf_range(0.90, 1.12)
	_play_poly(_poly_cast_player, "enemy_cast", pitch, -3.5)


func play_telegraph_pop() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_pop_ms) < TELEGRAPH_POP_COOLDOWN_MS:
		return
	_last_pop_ms = now_ms
	var pitch: float = _rng.randf_range(0.88, 1.08)
	_play_poly(_poly_pop_player, "telegraph_pop", pitch, -2.0)


func play_shield_break() -> void:
	if _muted:
		return
	var pitch: float = _rng.randf_range(0.95, 1.08)
	_play_clip("shield_break", pitch, -1.0)


func play_rear_warning() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_rear_warn_ms) < REAR_WARNING_COOLDOWN_MS:
		return
	_last_rear_warn_ms = now_ms
	var pitch: float = _rng.randf_range(0.90, 1.12)
	_play_poly(_poly_warn_player, "rear_warning", pitch, -2.5)


func play_jump_slam() -> void:
	_play_clip("jump_slam", _rng.randf_range(0.96, 1.04), 1.5)


func play_level_up() -> void:
	_play_clip("level_up", 1.0, 1.5)


func play_player_hurt() -> void:
	_play_clip("player_hurt", _rng.randf_range(0.95, 1.05), 0.5)


func play_gold_pickup() -> void:
	if (_now - _last_gold_time) < 0.04:
		return
	_last_gold_time = _now
	_play_clip("gold_pickup", _rng.randf_range(0.96, 1.12), -2.5)


func play_shrine_complete() -> void:
	_play_clip("shrine_complete", 1.0, 2.0)


func play_chest_open() -> void:
	_play_clip("chest_open", 1.0, 2.0)


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var byte_data := PackedByteArray()
	byte_data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var pcm: int = clampi(int(round(s * 32767.0)), -32768, 32767)
		byte_data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = byte_data
	return wav


func _bake_bonk_hit() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.09)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(270.0, 78.0, pow(t, 0.55))
		phase += TAU * freq / float(MIX_RATE)
		var env: float = pow(1.0 - t, 2.2)
		var transient: float = (1.0 - minf(t * 9.0, 1.0)) * 0.35
		var s: float = (sin(phase) * 0.85 + sin(phase * 2.0) * transient) * env
		samples[i] = s * 0.82
	return _make_wav(samples)


func _bake_enemy_kill() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.13)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 77
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(420.0, 110.0, pow(t, 0.45))
		phase += TAU * freq / float(MIX_RATE)
		var body_env: float = pow(1.0 - t, 1.9)
		var pop_env: float = pow(maxf(1.0 - t * 3.8, 0.0), 2.0)
		var pop: float = noise_rng.randf_range(-1.0, 1.0) * pop_env * 0.32
		samples[i] = (sin(phase) * 0.72 * body_env) + pop
	return _make_wav(samples)


func _bake_xp_pickup() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.11)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var f1: float = lerpf(740.0, 880.0, minf(t * 3.0, 1.0))
		p1 += TAU * f1 / float(MIX_RATE)
		p2 += TAU * (f1 * 1.5) / float(MIX_RATE)
		var attack: float = minf(t * 28.0, 1.0)
		var decay: float = pow(1.0 - t, 2.0)
		samples[i] = (sin(p1) * 0.58 + sin(p2) * 0.24) * attack * decay
	return _make_wav(samples)


func _bake_jump_slam() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.26)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 404
	var lp_noise: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(155.0, 38.0, pow(t, 0.42))
		phase += TAU * freq / float(MIX_RATE)
		var env: float = pow(1.0 - t, 1.75)
		var raw: float = noise_rng.randf_range(-1.0, 1.0)
		lp_noise = lerpf(lp_noise, raw, 0.22)
		var thump: float = sin(phase) * 0.85 * env
		var rumble: float = lp_noise * 0.42 * pow(1.0 - t, 2.4)
		samples[i] = tanh((thump + rumble) * 1.2) * 0.88
	return _make_wav(samples)


func _bake_enemy_cast() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.14)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(280.0, 620.0, pow(t, 0.72))
		phase += TAU * freq / float(MIX_RATE)
		var env: float = sin(t * PI) * pow(1.0 - t, 0.85)
		samples[i] = (sin(phase) * 0.65 + sin(phase * 1.5) * 0.25) * env * 0.72
	return _make_wav(samples)


func _bake_telegraph_pop() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.16)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 777
	var lp_noise: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(210.0, 52.0, pow(t, 0.45))
		phase += TAU * freq / float(MIX_RATE)
		var raw: float = noise_rng.randf_range(-1.0, 1.0)
		lp_noise = lerpf(lp_noise, raw, 0.30)
		var env: float = pow(1.0 - t, 2.0)
		samples[i] = tanh((sin(phase) * 0.75 + lp_noise * 0.55) * env * 1.25) * 0.80
	return _make_wav(samples)


func _bake_shield_break() -> AudioStreamWAV:
	# Short crystalline glass-shatter burst (0.24 s).
	var count: int = int(MIX_RATE * 0.24)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4109
	var ph1: float = 0.0
	var ph2: float = 0.0
	var ph3: float = 0.0
	var prev_n: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var f1: float = lerpf(2800.0, 920.0, pow(t, 0.55))
		var f2: float = lerpf(4150.0, 1480.0, pow(t, 0.70))
		var f3: float = lerpf(1620.0, 480.0, pow(t, 0.50))
		ph1 += TAU * f1 / float(MIX_RATE)
		ph2 += TAU * f2 / float(MIX_RATE)
		ph3 += TAU * f3 / float(MIX_RATE)
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		var hp_n: float = raw_n - prev_n * 0.82
		prev_n = raw_n
		var crackle: float = 1.0 if ((i % 410) < 90) else 0.35
		var env: float = pow(1.0 - t, 1.9)
		var shard: float = (sin(ph1) * 0.32 + sin(ph2) * 0.24 + sin(ph3) * 0.18) * crackle
		samples[i] = tanh((shard + hp_n * 0.42 * pow(1.0 - t, 1.2)) * env * 1.45) * 0.78
	return _make_wav(samples)


func _bake_rear_warning() -> AudioStreamWAV:
	# Short dry rattle/growl warning cue (0.18 s).
	var count: int = int(MIX_RATE * 0.18)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9053
	var ph_low: float = 0.0
	var ph_rat: float = 0.0
	var bp_prev: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var f_growl: float = lerpf(135.0, 88.0, t)
		ph_low += TAU * f_growl / float(MIX_RATE)
		ph_rat += TAU * 38.0 / float(MIX_RATE)
		var rattle_gate: float = 0.35 + 0.65 * maxf(0.0, sin(ph_rat))
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		var bp_n: float = lerpf(bp_prev, raw_n, 0.38) - bp_prev * 0.35
		bp_prev = bp_n
		var env: float = sin(t * PI) * pow(1.0 - t, 0.45)
		var sig: float = sin(ph_low) * 0.50 + bp_n * 0.65 * rattle_gate
		samples[i] = tanh(sig * env * 1.35) * 0.72
	return _make_wav(samples)


func _bake_level_up() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.44)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes: Array[float] = [523.25, 659.25, 783.99] # C5, E5, G5
	var note_starts: Array[float] = [0.0, 0.11, 0.22]
	var note_len: float = 0.22
	var phases: Array[float] = [0.0, 0.0, 0.0]

	for i: int in range(count):
		var sec: float = float(i) / float(MIX_RATE)
		var mix: float = 0.0
		for ni: int in range(notes.size()):
			var local_t: float = sec - note_starts[ni]
			if local_t >= 0.0 and local_t <= note_len:
				var nt: float = local_t / note_len
				var f: float = notes[ni]
				phases[ni] += TAU * f / float(MIX_RATE)
				var atk: float = minf(nt * 20.0, 1.0)
				var dec: float = pow(1.0 - nt, 1.65)
				mix += (sin(phases[ni]) * 0.55 + sin(phases[ni] * 2.0) * 0.18) * atk * dec
		samples[i] = clampf(mix * 0.85, -1.0, 1.0)
	return _make_wav(samples)


func _bake_player_hurt() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.16)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 909
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var freq: float = lerpf(185.0, 72.0, t)
		phase += TAU * freq / float(MIX_RATE)
		var saw: float = fmod(phase / TAU, 1.0) * 2.0 - 1.0
		var crunch: float = noise_rng.randf_range(-1.0, 1.0) * 0.45
		var env: float = pow(1.0 - t, 1.8)
		samples[i] = clampf((saw * 0.55 + crunch) * env * 0.85, -1.0, 1.0)
	return _make_wav(samples)


func _bake_gold_pickup() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.12)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var p1: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var f: float = 1046.5 if t < 0.35 else 1567.98 # C6 -> G6 crisp coin chime
		p1 += TAU * f / float(MIX_RATE)
		var atk: float = minf(t * 36.0, 1.0)
		var dec: float = pow(1.0 - t, 2.2)
		samples[i] = (sin(p1) * 0.70 + sin(p1 * 2.0) * 0.22) * atk * dec
	return _make_wav(samples)


func _bake_shrine_complete() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.52)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes: Array[float] = [392.0, 523.25, 659.25, 783.99] # G4 C5 E5 G5
	var starts: Array[float] = [0.0, 0.08, 0.16, 0.24]
	var note_len: float = 0.28
	var phases: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i: int in range(count):
		var sec: float = float(i) / float(MIX_RATE)
		var mix: float = 0.0
		for ni: int in range(notes.size()):
			var lt: float = sec - starts[ni]
			if lt >= 0.0 and lt <= note_len:
				var nt: float = lt / note_len
				phases[ni] += TAU * notes[ni] / float(MIX_RATE)
				var atk: float = minf(nt * 22.0, 1.0)
				var dec: float = pow(1.0 - nt, 1.55)
				mix += (sin(phases[ni]) * 0.45 + sin(phases[ni] * 2.0) * 0.14) * atk * dec
		samples[i] = clampf(mix * 0.85, -1.0, 1.0)
	return _make_wav(samples)


func _bake_chest_open() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.36)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes: Array[float] = [587.33, 739.99, 880.0, 1174.66] # D5 F#5 A5 D6
	var starts: Array[float] = [0.0, 0.06, 0.12, 0.18]
	var note_len: float = 0.18
	var phases: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i: int in range(count):
		var sec: float = float(i) / float(MIX_RATE)
		var mix: float = 0.0
		for ni: int in range(notes.size()):
			var lt: float = sec - starts[ni]
			if lt >= 0.0 and lt <= note_len:
				var nt: float = lt / note_len
				phases[ni] += TAU * notes[ni] / float(MIX_RATE)
				var atk: float = minf(nt * 26.0, 1.0)
				var dec: float = pow(1.0 - nt, 1.9)
				mix += (sin(phases[ni]) * 0.50 + sin(phases[ni] * 2.0) * 0.18) * atk * dec
		samples[i] = clampf(mix * 0.88, -1.0, 1.0)
	return _make_wav(samples)

