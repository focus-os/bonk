class_name SfxSynth
extends Node

enum MusicState { NONE, HUB, STAGE1, BOSS, OVERTIME }
enum WeaponFamily { SLASH, BONK, FIRE, BALLISTIC, ZAP_FROST, AURA_ACID }

const MIX_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 8
const PRIORITY_POOL_SIZE: int = 4
const UI_POOL_SIZE: int = 4
const VOLUME_DB: float = -6.0

const BUS_MASTER: String = "Master"
const BUS_MUSIC: String = "Music"
const BUS_SFX_COMBAT: String = "SFX_Combat"
const BUS_SFX_UI: String = "SFX_UI"
const BUS_SFX_PRIORITY: String = "SFX_Priority"
const WIND_BUS_NAME: String = "Wind"
const WIND_BUS_OFFSET_DB: float = -4.0

const MUSIC_CROSSFADE_SEC: float = 0.8
const MUSIC_LP_OPEN_HZ: float = 20500.0
const MUSIC_LP_MUFFLED_HZ: float = 720.0
const MUSIC_MODAL_TRIM_DB: float = -3.0
const MUSIC_MUFFLE_RATE: float = 9.0
const MUSIC_PITCH_RATE: float = 4.5
const MUSIC_SWARM_PITCH: float = 1.04
const MUSIC_OVERTIME_PITCH: float = 1.05

const MUSIC_PATHS: Dictionary = {
	MusicState.HUB: "res://assets/audio/music/bgm_hub.ogg",
	MusicState.STAGE1: "res://assets/audio/music/bgm_stage1.ogg",
	MusicState.BOSS: "res://assets/audio/music/bgm_boss.ogg",
	MusicState.OVERTIME: "res://assets/audio/music/bgm_overtime.ogg",
}

const SFX_DIR: String = "res://assets/audio/sfx/"

const WEAPON_FAMILY_CLIPS: Dictionary = {
	WeaponFamily.SLASH: ["slash_1", "slash_2"],
	WeaponFamily.BONK: ["bonk_1", "bonk_2", "bonk_3"],
	WeaponFamily.FIRE: ["fire_blast_1", "fire_blast_2"],
	WeaponFamily.BALLISTIC: ["ballistic_1", "ballistic_2"],
	WeaponFamily.ZAP_FROST: ["zap_frost_1", "zap_frost_2"],
	WeaponFamily.AURA_ACID: ["acid_pulse"],
}

const WEAPON_FIRE_COOLDOWN_MS: Dictionary = {
	WeaponFamily.SLASH: 75,
	WeaponFamily.BONK: 125,
	WeaponFamily.FIRE: 125,
	WeaponFamily.BALLISTIC: 65,
	WeaponFamily.ZAP_FROST: 80,
	WeaponFamily.AURA_ACID: 180,
}

const WEAPON_HIT_COOLDOWN_MS: int = 70
const WEAPON_HIT_CRIT_COOLDOWN_MS: int = 45
const BIG_BONK_COOLDOWN_MS: int = 90
const UI_CLICK_COOLDOWN_MS: int = 25

const XP_PENTATONIC_SEMITONES: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]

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

const WIND_BASE_CUTOFF_HZ: float = 350.0
const WIND_CUTOFF_RATIO: float = 12.0
const WIND_MAX_VOL_LINEAR: float = 0.24
const SLIDE_MAX_VOL_LINEAR: float = 0.17
const BHOP_MAX_POLYPHONY: int = 4

const HIT_COOLDOWN_MS: int = 45
const KILL_COOLDOWN_MS: int = 40
const XP_COOLDOWN_MS: int = 35
const XP_COMBO_RESET_MS: int = 450
const ENEMY_CAST_COOLDOWN_MS: int = 120
const TELEGRAPH_POP_COOLDOWN_MS: int = 90
const REAR_WARNING_COOLDOWN_MS: int = 350

var _clips: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _last_variant_idx: Dictionary = {}

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _priority_players: Array[AudioStreamPlayer] = []
var _next_priority_idx: int = 0
var _ui_players: Array[AudioStreamPlayer] = []
var _next_ui_idx: int = 0

var _music_players: Array[AudioStreamPlayer] = []
var _active_music_slot: int = 0
var _music_state: int = MusicState.NONE
var _music_fade_t: float = 1.0
var _music_crossfading: bool = false
var _music_lp: AudioEffectLowPassFilter = null
var _modal_muffled: bool = false
var _modal_muffle_t: float = 0.0
var _modal_music_trim_db: float = 0.0
var _swarm_intensity: bool = false
var _music_pitch_cur: float = 1.0

var _music_volume: float = 0.72
var _sfx_volume: float = 0.85
var _muted: bool = false
var _rng := RandomNumberGenerator.new()

var _now: float = 0.0
var _last_gold_time: float = -10.0
var _xp_combo: int = 0
var _baked: bool = false

var _wind_player: AudioStreamPlayer = null
var _slide_player: AudioStreamPlayer = null
var _bhop_player: AudioStreamPlayer = null
var _wind_lp: AudioEffectLowPassFilter = null
var _smooth_wt: float = 0.0
var _smooth_slide: float = 0.0

var _poly_hit_player: AudioStreamPlayer = null
var _poly_kill_player: AudioStreamPlayer = null
var _poly_xp_player: AudioStreamPlayer = null
var _poly_cast_player: AudioStreamPlayer = null
var _poly_pop_player: AudioStreamPlayer = null
var _poly_warn_player: AudioStreamPlayer = null
var _poly_weapon_fire_player: AudioStreamPlayer = null
var _poly_weapon_hit_player: AudioStreamPlayer = null
var _poly_ui_player: AudioStreamPlayer = null

var _last_bonk_ms: int = -1000
var _last_kill_ms: int = -1000
var _last_xp_ms: int = -1000
var _last_xp_combo_ms: int = -1000
var _last_cast_ms: int = -1000
var _last_pop_ms: int = -1000
var _last_rear_warn_ms: int = -1000
var _last_weapon_hit_ms: int = -1000
var _last_weapon_fire_ms: Dictionary = {}
var _last_big_bonk_ms: int = -1000
var _last_ui_click_ms: int = -1000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 314159
	_ensure_audio_buses()
	_ensure_baked()
	_load_external_sfx_clips()
	_preload_music_streams()
	_build_player_pools()
	_build_poly_players()
	_build_music_players()
	_build_speed_audio_players()
	_apply_bus_volumes()


func _process(delta: float) -> void:
	var dt: float = minf(maxf(delta, 0.0), 0.1)
	_now += dt
	_step_music_director(dt)


func _exit_tree() -> void:
	for arr: Array[AudioStreamPlayer] in [_players, _priority_players, _ui_players, _music_players]:
		for p: AudioStreamPlayer in arr:
			if p != null:
				p.stop()
				p.stream = null
	for pp: AudioStreamPlayer in [
		_poly_hit_player,
		_poly_kill_player,
		_poly_xp_player,
		_poly_cast_player,
		_poly_pop_player,
		_poly_warn_player,
		_poly_weapon_fire_player,
		_poly_weapon_hit_player,
		_poly_ui_player,
	]:
		if pp != null:
			pp.stop()
			pp.stream = null
	_poly_hit_player = null
	_poly_kill_player = null
	_poly_xp_player = null
	_poly_cast_player = null
	_poly_pop_player = null
	_poly_warn_player = null
	_poly_weapon_fire_player = null
	_poly_weapon_hit_player = null
	_poly_ui_player = null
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
	_music_lp = null
	_music_streams.clear()
	_sfx_streams.clear()
	_clips.clear()


func _ensure_audio_buses() -> void:
	_ensure_master_limiter()
	_ensure_bus(BUS_MUSIC, BUS_MASTER)
	_ensure_bus(BUS_SFX_COMBAT, BUS_MASTER)
	_ensure_bus(BUS_SFX_UI, BUS_MASTER)
	_ensure_bus(BUS_SFX_PRIORITY, BUS_MASTER)
	_ensure_music_lowpass()
	_ensure_wind_bus()


func _ensure_master_limiter() -> void:
	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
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


func _ensure_bus(bus_name: String, send_name: String) -> int:
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx == -1:
		bus_idx = AudioServer.bus_count
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, bus_name)
		AudioServer.set_bus_send(bus_idx, send_name)
	return bus_idx


func _ensure_music_lowpass() -> void:
	var bus_idx: int = _ensure_bus(BUS_MUSIC, BUS_MASTER)
	_music_lp = null
	for i: int in range(AudioServer.get_bus_effect_count(bus_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_music_lp = fx as AudioEffectLowPassFilter
			AudioServer.set_bus_effect_enabled(bus_idx, i, true)
			break
	if _music_lp == null:
		_music_lp = AudioEffectLowPassFilter.new()
		_music_lp.cutoff_hz = MUSIC_LP_OPEN_HZ
		_music_lp.resonance = 0.55
		AudioServer.add_bus_effect(bus_idx, _music_lp)
	_music_lp.cutoff_hz = MUSIC_LP_OPEN_HZ


func _ensure_wind_bus() -> void:
	var bus_idx: int = _ensure_bus(WIND_BUS_NAME, BUS_MASTER)
	AudioServer.set_bus_volume_db(bus_idx, WIND_BUS_OFFSET_DB)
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


func _load_external_sfx_clips() -> void:
	var all_names: Array[String] = [
		"slash_1", "slash_2",
		"bonk_1", "bonk_2", "bonk_3",
		"fire_blast_1", "fire_blast_2",
		"ballistic_1", "ballistic_2",
		"zap_frost_1", "zap_frost_2",
		"acid_pulse",
		"crit_chime", "overcrit_hit", "big_bonk_sub",
		"enemy_kill_1", "enemy_kill_2", "elite_kill",
		"xp_gem", "gold_coin", "player_hurt", "shield_break",
		"enemy_cast", "telegraph_pop", "rear_warn",
		"ui_click", "ui_confirm", "ui_refresh", "ui_banish",
		"rarity_common", "rarity_rare", "rarity_epic", "rarity_legendary",
		"chest_open", "shrine_complete", "level_up", "stage_clear", "game_over",
	]
	for clip_name: String in all_names:
		var path: String = SFX_DIR + clip_name + ".wav"
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				_sfx_streams[clip_name] = res


func _preload_music_streams() -> void:
	for state_key: Variant in MUSIC_PATHS.keys():
		var path: String = str(MUSIC_PATHS[state_key])
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStreamOggVorbis:
				var ogg: AudioStreamOggVorbis = res as AudioStreamOggVorbis
				ogg.loop = true
				_music_streams[int(state_key)] = ogg
			elif res is AudioStream:
				_music_streams[int(state_key)] = res


func _build_player_pools() -> void:
	if _players.is_empty():
		for i: int in range(PLAYER_POOL_SIZE):
			var p := AudioStreamPlayer.new()
			p.name = "SfxPlayer_%d" % i
			p.volume_db = VOLUME_DB
			p.bus = BUS_SFX_COMBAT
			add_child(p)
			_players.append(p)
	if _priority_players.is_empty():
		for i: int in range(PRIORITY_POOL_SIZE):
			var p := AudioStreamPlayer.new()
			p.name = "PrioritySfxPlayer_%d" % i
			p.volume_db = VOLUME_DB
			p.bus = BUS_SFX_PRIORITY
			add_child(p)
			_priority_players.append(p)
	if _ui_players.is_empty():
		for i: int in range(UI_POOL_SIZE):
			var p := AudioStreamPlayer.new()
			p.name = "UiSfxPlayer_%d" % i
			p.volume_db = VOLUME_DB
			p.bus = BUS_SFX_UI
			add_child(p)
			_ui_players.append(p)


func _build_poly_players() -> void:
	_poly_hit_player = _make_poly_player("PolyHitPlayer", 6, BUS_SFX_COMBAT)
	_poly_kill_player = _make_poly_player("PolyKillPlayer", 4, BUS_SFX_COMBAT)
	_poly_xp_player = _make_poly_player("PolyXpPlayer", 6, BUS_SFX_COMBAT)
	_poly_cast_player = _make_poly_player("PolyCastPlayer", 4, BUS_SFX_COMBAT)
	_poly_pop_player = _make_poly_player("PolyPopPlayer", 4, BUS_SFX_COMBAT)
	_poly_warn_player = _make_poly_player("PolyWarnPlayer", 2, BUS_SFX_COMBAT)
	_poly_weapon_fire_player = _make_poly_player("PolyWeaponFirePlayer", 8, BUS_SFX_COMBAT)
	_poly_weapon_hit_player = _make_poly_player("PolyWeaponHitPlayer", 8, BUS_SFX_COMBAT)
	_poly_ui_player = _make_poly_player("PolyUiPlayer", 4, BUS_SFX_UI)


func _make_poly_player(node_name: String, max_voices: int, bus_name: String = BUS_SFX_COMBAT) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.volume_db = VOLUME_DB
	p.bus = bus_name
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = max_voices
	p.stream = poly
	add_child(p)
	p.play()
	return p


func _build_music_players() -> void:
	if not _music_players.is_empty():
		return
	for i: int in range(2):
		var p := AudioStreamPlayer.new()
		p.name = "MusicPlayer_%d" % i
		p.bus = BUS_MUSIC
		p.volume_linear = 0.0
		p.pitch_scale = 1.0
		add_child(p)
		_music_players.append(p)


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
	_slide_player.bus = BUS_SFX_COMBAT
	_slide_player.stream = _clips.get("slide_loop", null)
	_slide_player.volume_linear = 0.0
	add_child(_slide_player)
	if _slide_player.stream != null and not _muted:
		_slide_player.play()

	_bhop_player = AudioStreamPlayer.new()
	_bhop_player.name = "BhopCuePlayer"
	_bhop_player.bus = BUS_SFX_COMBAT
	_bhop_player.max_polyphony = BHOP_MAX_POLYPHONY
	_bhop_player.stream = _clips.get("bhop_cue", null)
	_bhop_player.volume_linear = 0.40
	add_child(_bhop_player)


func _apply_bus_volumes() -> void:
	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if master_idx != -1:
		AudioServer.set_bus_mute(master_idx, _muted)

	_apply_music_bus_volume()

	var sfx_muted: bool = _muted or (_sfx_volume <= 0.001)
	var sfx_db: float = linear_to_db(maxf(_sfx_volume, 0.0001))
	for bus_name: String in [BUS_SFX_COMBAT, BUS_SFX_UI, BUS_SFX_PRIORITY]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx != -1:
			AudioServer.set_bus_mute(idx, sfx_muted)
			var bus_db: float = sfx_db - 2.5 if bus_name == BUS_SFX_COMBAT else sfx_db
			AudioServer.set_bus_volume_db(idx, bus_db)

	var wind_idx: int = AudioServer.get_bus_index(WIND_BUS_NAME)
	if wind_idx != -1:
		AudioServer.set_bus_mute(wind_idx, sfx_muted)
		AudioServer.set_bus_volume_db(wind_idx, sfx_db + WIND_BUS_OFFSET_DB)


func _apply_music_bus_volume() -> void:
	var music_idx: int = AudioServer.get_bus_index(BUS_MUSIC)
	if music_idx == -1:
		return
	var mus_muted: bool = _muted or (_music_volume <= 0.001)
	AudioServer.set_bus_mute(music_idx, mus_muted)
	var base_db: float = linear_to_db(maxf(_music_volume, 0.0001))
	AudioServer.set_bus_volume_db(music_idx, base_db + _modal_music_trim_db)


func set_music_volume(linear_01: float) -> void:
	_music_volume = clampf(linear_01, 0.0, 1.0)
	_apply_music_bus_volume()


func get_music_volume() -> float:
	return _music_volume


func set_sfx_volume(linear_01: float) -> void:
	_sfx_volume = clampf(linear_01, 0.0, 1.0)
	_apply_bus_volumes()


func get_sfx_volume() -> float:
	return _sfx_volume


func set_muted(muted: bool) -> void:
	_muted = muted
	_apply_bus_volumes()
	if _muted:
		for arr: Array[AudioStreamPlayer] in [_players, _priority_players, _ui_players]:
			for p: AudioStreamPlayer in arr:
				if p != null and p.playing:
					p.stop()
		for pp: AudioStreamPlayer in [
			_poly_hit_player,
			_poly_kill_player,
			_poly_xp_player,
			_poly_cast_player,
			_poly_pop_player,
			_poly_warn_player,
			_poly_weapon_fire_player,
			_poly_weapon_hit_player,
			_poly_ui_player,
		]:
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


func set_music_state(state: MusicState) -> void:
	if state == _music_state:
		return
	_music_state = state
	if _music_players.size() < 2:
		return

	var prev_slot: int = _active_music_slot
	var next_slot: int = 1 - prev_slot
	var next_player: AudioStreamPlayer = _music_players[next_slot]
	var prev_player: AudioStreamPlayer = _music_players[prev_slot]

	if state == MusicState.NONE:
		next_player.stop()
		next_player.stream = null
		next_player.volume_linear = 0.0
		_active_music_slot = next_slot
		_music_fade_t = 0.0 if prev_player.playing else 1.0
		_music_crossfading = prev_player.playing
		return

	var stream: AudioStream = _music_streams.get(int(state), null) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true

	next_player.stream = stream
	next_player.pitch_scale = _music_pitch_cur
	next_player.volume_linear = 0.0 if prev_player.playing else 1.0
	next_player.play()
	_active_music_slot = next_slot
	if prev_player.playing:
		_music_fade_t = 0.0
		_music_crossfading = true
	else:
		_music_fade_t = 1.0
		_music_crossfading = false


func set_swarm_intensity(active: bool) -> void:
	_swarm_intensity = active


func set_modal_muffled(muffled: bool) -> void:
	_modal_muffled = muffled


func _step_music_director(dt: float) -> void:
	if _music_players.size() >= 2:
		if _music_crossfading:
			_music_fade_t = minf(_music_fade_t + (dt / MUSIC_CROSSFADE_SEC), 1.0)
			var in_gain: float = sin(_music_fade_t * PI * 0.5)
			var out_gain: float = cos(_music_fade_t * PI * 0.5)
			var in_player: AudioStreamPlayer = _music_players[_active_music_slot]
			var out_player: AudioStreamPlayer = _music_players[1 - _active_music_slot]
			if in_player.stream != null:
				in_player.volume_linear = in_gain
			if out_player.playing:
				out_player.volume_linear = out_gain
			if _music_fade_t >= 1.0:
				_music_crossfading = false
				if out_player.playing:
					out_player.stop()
				out_player.volume_linear = 0.0

		var target_pitch: float = 1.0
		if _music_state == MusicState.OVERTIME:
			target_pitch = MUSIC_OVERTIME_PITCH
		elif _swarm_intensity:
			target_pitch = MUSIC_SWARM_PITCH
		_music_pitch_cur = lerpf(_music_pitch_cur, target_pitch, 1.0 - exp(-MUSIC_PITCH_RATE * dt))
		for mp: AudioStreamPlayer in _music_players:
			if mp != null and mp.playing:
				mp.pitch_scale = _music_pitch_cur

	var target_muffle: float = 1.0 if _modal_muffled else 0.0
	if absf(_modal_muffle_t - target_muffle) > 0.0005:
		_modal_muffle_t = lerpf(_modal_muffle_t, target_muffle, 1.0 - exp(-MUSIC_MUFFLE_RATE * dt))
		if absf(_modal_muffle_t - target_muffle) <= 0.002:
			_modal_muffle_t = target_muffle
		if _music_lp != null:
			_music_lp.cutoff_hz = MUSIC_LP_OPEN_HZ * pow(MUSIC_LP_MUFFLED_HZ / MUSIC_LP_OPEN_HZ, _modal_muffle_t)
		_modal_music_trim_db = lerpf(0.0, MUSIC_MODAL_TRIM_DB, _modal_muffle_t)
		_apply_music_bus_volume()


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


func _resolve_stream(sfx_name: String, fallback_key: String = "") -> AudioStream:
	if _sfx_streams.has(sfx_name):
		return _sfx_streams[sfx_name] as AudioStream
	_ensure_baked()
	if not fallback_key.is_empty() and _clips.has(fallback_key):
		return _clips[fallback_key] as AudioStream
	if _clips.has(sfx_name):
		return _clips[sfx_name] as AudioStream
	return null


func _pick_variant(key: String, candidates: Array) -> String:
	var count: int = candidates.size()
	if count <= 0:
		return ""
	if count == 1:
		return str(candidates[0])
	var prev_idx: int = int(_last_variant_idx.get(key, -1))
	var idx: int = _rng.randi_range(0, count - 1)
	if idx == prev_idx:
		idx = (idx + 1) % count
	_last_variant_idx[key] = idx
	return str(candidates[idx])


func get_clip(clip_name: String) -> AudioStreamWAV:
	if _sfx_streams.has(clip_name) and _sfx_streams[clip_name] is AudioStreamWAV:
		return _sfx_streams[clip_name] as AudioStreamWAV
	_ensure_baked()
	if _clips.has(clip_name):
		return _clips[clip_name] as AudioStreamWAV
	return null


func get_clip_names() -> Array[String]:
	return CLIP_NAMES.duplicate()


func _play_on_pool(pool: Array[AudioStreamPlayer], idx_is_priority_or_ui: int, stream: AudioStream, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	if _muted or pool.is_empty() or stream == null:
		return
	var idx: int = 0
	if idx_is_priority_or_ui == 1:
		idx = _next_priority_idx
		_next_priority_idx = (_next_priority_idx + 1) % pool.size()
	elif idx_is_priority_or_ui == 2:
		idx = _next_ui_idx
		_next_ui_idx = (_next_ui_idx + 1) % pool.size()
	else:
		idx = _next_player_idx
		_next_player_idx = (_next_player_idx + 1) % pool.size()
	var p: AudioStreamPlayer = pool[idx]
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = VOLUME_DB + vol_offset_db
	p.play()


func _play_clip(clip_name: String, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	var stream: AudioStream = _resolve_stream(clip_name, clip_name)
	_play_on_pool(_players, 0, stream, pitch, vol_offset_db)


func _play_priority_clip(sfx_name: String, fallback_key: String, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	var stream: AudioStream = _resolve_stream(sfx_name, fallback_key)
	_play_on_pool(_priority_players, 1, stream, pitch, vol_offset_db)


func _play_ui_clip(sfx_name: String, fallback_key: String, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	var stream: AudioStream = _resolve_stream(sfx_name, fallback_key)
	_play_on_pool(_ui_players, 2, stream, pitch, vol_offset_db)


func _play_poly_stream(player: AudioStreamPlayer, stream: AudioStream, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	if _muted or player == null or stream == null:
		return
	if not player.playing:
		player.play()
	var pb: AudioStreamPlaybackPolyphonic = player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if pb != null:
		pb.play_stream(stream, 0.0, vol_offset_db, pitch)


func _play_poly(player: AudioStreamPlayer, clip_name: String, pitch: float = 1.0, vol_offset_db: float = 0.0) -> void:
	var stream: AudioStream = _resolve_stream(clip_name, clip_name)
	_play_poly_stream(player, stream, pitch, vol_offset_db)


func play_weapon_fire(family: int) -> void:
	if _muted:
		return
	var fam: int = clampi(family, WeaponFamily.SLASH, WeaponFamily.AURA_ACID)
	var now_ms: int = Time.get_ticks_msec()
	var cooldown_ms: int = int(WEAPON_FIRE_COOLDOWN_MS.get(fam, 80))
	var last_ms: int = int(_last_weapon_fire_ms.get(fam, -1000))
	if (now_ms - last_ms) < cooldown_ms:
		return
	_last_weapon_fire_ms[fam] = now_ms

	var variants: Array = WEAPON_FAMILY_CLIPS.get(fam, ["bonk_1"])
	var clip_name: String = _pick_variant("fire_%d" % fam, variants)
	var vol_db: float = -9.0 if fam == WeaponFamily.AURA_ACID else -3.5
	var pitch_spread: float = 0.04 if fam == WeaponFamily.AURA_ACID else 0.06
	var pitch: float = _rng.randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	var stream: AudioStream = _resolve_stream(clip_name, "bonk_hit")
	_play_poly_stream(_poly_weapon_fire_player, stream, pitch, vol_db)


func play_weapon_hit(family: int, crit_tier: int = 0) -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	var hit_cd_ms: int = WEAPON_HIT_CRIT_COOLDOWN_MS if crit_tier >= 1 else WEAPON_HIT_COOLDOWN_MS
	if (now_ms - _last_weapon_hit_ms) < hit_cd_ms:
		return
	_last_weapon_hit_ms = now_ms

	var fam: int = clampi(family, WeaponFamily.SLASH, WeaponFamily.AURA_ACID)
	var variants: Array = WEAPON_FAMILY_CLIPS.get(fam, ["bonk_1"])
	var clip_name: String = _pick_variant("hit_%d" % fam, variants)
	var base_vol_db: float = -9.0 if fam == WeaponFamily.AURA_ACID else -4.0
	var base_pitch: float = _rng.randf_range(0.92, 1.08)
	var hit_stream: AudioStream = _resolve_stream(clip_name, "bonk_hit")
	_play_poly_stream(_poly_weapon_hit_player, hit_stream, base_pitch, base_vol_db)

	if crit_tier == 1:
		var crit_stream: AudioStream = _resolve_stream("crit_chime", "gold_pickup")
		_play_poly_stream(_poly_weapon_hit_player, crit_stream, _rng.randf_range(0.97, 1.05), -3.0)
	elif crit_tier >= 2:
		var over_stream: AudioStream = _resolve_stream("overcrit_hit", "shield_break")
		_play_poly_stream(_poly_weapon_hit_player, over_stream, _rng.randf_range(0.98, 1.06), -1.5)
		var chime_stream: AudioStream = _resolve_stream("crit_chime", "gold_pickup")
		_play_poly_stream(_poly_weapon_hit_player, chime_stream, 1.12, -4.0)


func play_big_bonk() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_big_bonk_ms) < BIG_BONK_COOLDOWN_MS:
		return
	_last_big_bonk_ms = now_ms
	_play_priority_clip("big_bonk_sub", "jump_slam", _rng.randf_range(0.94, 1.04), 1.5)


func play_elite_kill() -> void:
	if _muted:
		return
	_play_priority_clip("elite_kill", "enemy_kill", _rng.randf_range(0.95, 1.05), 1.5)


func play_stage_clear() -> void:
	if _muted:
		return
	_play_priority_clip("stage_clear", "shrine_complete", 1.0, 2.0)


func play_game_over() -> void:
	if _muted:
		return
	_play_priority_clip("game_over", "player_hurt", 1.0, 1.5)


func play_ui_click() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_ui_click_ms) < UI_CLICK_COOLDOWN_MS:
		return
	_last_ui_click_ms = now_ms
	var stream: AudioStream = _resolve_stream("ui_click", "xp_pickup")
	_play_poly_stream(_poly_ui_player, stream, _rng.randf_range(0.97, 1.03), -2.5)


func play_ui_action(kind: StringName) -> void:
	if _muted:
		return
	var clip_name: String = "ui_click"
	var vol_db: float = -1.5
	match kind:
		&"confirm":
			clip_name = "ui_confirm"
			vol_db = -1.0
		&"refresh":
			clip_name = "ui_refresh"
			vol_db = -1.5
		&"banish":
			clip_name = "ui_banish"
			vol_db = -1.0
	_play_ui_clip(clip_name, "gold_pickup", 1.0, vol_db)


func play_rarity_chime(rarity: int) -> void:
	if _muted:
		return
	var clip_name: String = "rarity_common"
	var vol_db: float = -2.0
	if rarity == 1:
		clip_name = "rarity_rare"
		vol_db = -1.5
	elif rarity == 2:
		clip_name = "rarity_epic"
		vol_db = -0.5
	elif rarity >= 3:
		clip_name = "rarity_legendary"
		vol_db = 0.5
	_play_ui_clip(clip_name, "chest_open", 1.0, vol_db)


func play_bonk_hit() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_bonk_ms) < HIT_COOLDOWN_MS:
		return
	_last_bonk_ms = now_ms
	var clip_name: String = _pick_variant("legacy_bonk", ["bonk_1", "bonk_2", "bonk_3"])
	var pitch: float = _rng.randf_range(0.92, 1.12)
	var stream: AudioStream = _resolve_stream(clip_name, "bonk_hit")
	_play_poly_stream(_poly_hit_player, stream, pitch, -2.5)


func play_enemy_kill() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_kill_ms) < KILL_COOLDOWN_MS:
		return
	_last_kill_ms = now_ms
	var clip_name: String = _pick_variant("enemy_kill", ["enemy_kill_1", "enemy_kill_2"])
	var pitch: float = _rng.randf_range(0.94, 1.08)
	var stream: AudioStream = _resolve_stream(clip_name, "enemy_kill")
	_play_poly_stream(_poly_kill_player, stream, pitch, -1.0)


func play_xp_pickup() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_xp_ms) < XP_COOLDOWN_MS:
		return
	if (now_ms - _last_xp_combo_ms) <= XP_COMBO_RESET_MS:
		_xp_combo = mini(_xp_combo + 1, XP_PENTATONIC_SEMITONES.size() - 1)
	else:
		_xp_combo = 0
	_last_xp_ms = now_ms
	_last_xp_combo_ms = now_ms
	var semitones: int = XP_PENTATONIC_SEMITONES[_xp_combo]
	var pitch: float = pow(2.0, float(semitones) / 12.0)
	var stream: AudioStream = _resolve_stream("xp_gem", "xp_pickup")
	_play_poly_stream(_poly_xp_player, stream, pitch, -2.5)


func play_enemy_cast() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_cast_ms) < ENEMY_CAST_COOLDOWN_MS:
		return
	_last_cast_ms = now_ms
	var pitch: float = _rng.randf_range(0.90, 1.12)
	var stream: AudioStream = _resolve_stream("enemy_cast", "enemy_cast")
	_play_poly_stream(_poly_cast_player, stream, pitch, -3.5)


func play_telegraph_pop() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_pop_ms) < TELEGRAPH_POP_COOLDOWN_MS:
		return
	_last_pop_ms = now_ms
	var pitch: float = _rng.randf_range(0.88, 1.08)
	var stream: AudioStream = _resolve_stream("telegraph_pop", "telegraph_pop")
	_play_poly_stream(_poly_pop_player, stream, pitch, -2.0)


func play_shield_break() -> void:
	if _muted:
		return
	var pitch: float = _rng.randf_range(0.95, 1.08)
	_play_priority_clip("shield_break", "shield_break", pitch, -0.5)


func play_rear_warning() -> void:
	if _muted:
		return
	var now_ms: int = Time.get_ticks_msec()
	if (now_ms - _last_rear_warn_ms) < REAR_WARNING_COOLDOWN_MS:
		return
	_last_rear_warn_ms = now_ms
	var pitch: float = _rng.randf_range(0.90, 1.12)
	var stream: AudioStream = _resolve_stream("rear_warn", "rear_warning")
	_play_poly_stream(_poly_warn_player, stream, pitch, -2.5)


func play_jump_slam() -> void:
	_play_priority_clip("big_bonk_sub", "jump_slam", _rng.randf_range(0.96, 1.04), 1.5)


func play_level_up() -> void:
	_play_priority_clip("level_up", "level_up", 1.0, 1.5)


func play_player_hurt() -> void:
	_play_priority_clip("player_hurt", "player_hurt", _rng.randf_range(0.95, 1.05), 0.5)


func play_gold_pickup() -> void:
	if (_now - _last_gold_time) < 0.04:
		return
	_last_gold_time = _now
	var stream: AudioStream = _resolve_stream("gold_coin", "gold_pickup")
	_play_on_pool(_players, 0, stream, _rng.randf_range(0.96, 1.12), -2.5)


func play_shrine_complete() -> void:
	_play_priority_clip("shrine_complete", "shrine_complete", 1.0, 2.0)


func play_chest_open() -> void:
	_play_priority_clip("chest_open", "chest_open", 1.0, 2.0)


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
	var notes: Array[float] = [523.25, 659.25, 783.99]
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
		var f: float = 1046.5 if t < 0.35 else 1567.98
		p1 += TAU * f / float(MIX_RATE)
		var atk: float = minf(t * 36.0, 1.0)
		var dec: float = pow(1.0 - t, 2.2)
		samples[i] = (sin(p1) * 0.70 + sin(p1 * 2.0) * 0.22) * atk * dec
	return _make_wav(samples)


func _bake_shrine_complete() -> AudioStreamWAV:
	var count: int = int(MIX_RATE * 0.52)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var notes: Array[float] = [392.0, 523.25, 659.25, 783.99]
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
	var notes: Array[float] = [587.33, 739.99, 880.0, 1174.66]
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
