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


func _ready() -> void:
	_rng.seed = 314159
	_ensure_baked()
	_build_player_pool()


func _process(delta: float) -> void:
	_now += delta


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _players:
		if p != null:
			p.stop()
			p.stream = null
	_clips.clear()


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


func set_muted(muted: bool) -> void:
	_muted = muted
	if _muted:
		for p: AudioStreamPlayer in _players:
			if p.playing:
				p.stop()


func is_muted() -> bool:
	return _muted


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


func play_bonk_hit() -> void:
	if (_now - _last_bonk_time) < BONK_HIT_MIN_GAP:
		return
	_last_bonk_time = _now
	var pitch: float = _rng.randf_range(0.92, 1.12)
	_play_clip("bonk_hit", pitch, -1.5)


func play_enemy_kill() -> void:
	if (_now - _last_kill_time) < ENEMY_KILL_MIN_GAP:
		return
	_last_kill_time = _now
	var pitch: float = _rng.randf_range(0.94, 1.08)
	_play_clip("enemy_kill", pitch, 0.0)


func play_xp_pickup() -> void:
	if (_now - _last_xp_time) <= XP_COMBO_WINDOW:
		_xp_combo = mini(_xp_combo + 1, 14)
	else:
		_xp_combo = 0
	_last_xp_time = _now
	var pitch: float = 1.0 + float(_xp_combo) * 0.065
	_play_clip("xp_pickup", pitch, -2.0)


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


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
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

