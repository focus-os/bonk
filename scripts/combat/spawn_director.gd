class_name SpawnDirector
extends RefCounted

const EVENT_NONE: int = StageWaveTimeline.EVENT_NONE
const EVENT_MINIBOSS: int = StageWaveTimeline.EVENT_MINIBOSS
const EVENT_SWARM: int = StageWaveTimeline.EVENT_SWARM

const TIER_HP_MULT: Array[float] = [0.80, 0.95, 1.05]
const TIER_DMG_MULT: Array[float] = [0.75, 0.95, 1.10]

const MAX_NORMAL_CAP: int = 550
const SWARM_CAP_EARLY: int = 400
const SWARM_CAP_LATE: int = 300
const SWARM_CAP_SWITCH_SEC: float = 120.0
const SWARM_HP_MULT: float = 1.3
const ELITE_HP_MULT: float = 10.0
const ELITE_DMG_MULT: float = 1.5
const BOSS_CURSE_HP_PER_STACK: float = 0.16
const MINIBOSS_NORMAL_RATE_MULT: float = 0.25

var timeline: StageWaveTimeline = null

# 3 independent Megabonk clocks.
var run_sec: float = 0.0
var stage_sec: float = 0.0
var swarm_sec: float = 0.0

var stage_idx: int = 0
var tier_idx: int = 0
var difficulty: float = 0.0
var boss_curses: int = 0
var in_final_swarm: bool = false
var final_swarm_grace: float = 0.0

# Active timeline event state.
var active_event_type: int = EVENT_NONE
var active_event_idx: int = -1
var active_event_timer: float = 0.0
var active_swarm_card: StringName = &""

var _fired_events: PackedByteArray = PackedByteArray()


func _init(p_timeline: StageWaveTimeline = null) -> void:
	set_timeline(p_timeline if p_timeline != null else StageWaveTimeline.build_forest_stage1())


func set_timeline(p_timeline: StageWaveTimeline) -> void:
	timeline = p_timeline if p_timeline != null else StageWaveTimeline.build_forest_stage1()
	_reset_event_flags()


func _reset_event_flags() -> void:
	var n: int = timeline.event_times_sec.size() if timeline != null else 0
	_fired_events.resize(n)
	_fired_events.fill(0)


func reset_for_stage(next_stage_idx: int, is_retry: bool) -> void:
	stage_idx = maxi(next_stage_idx, 0)
	stage_sec = 0.0
	swarm_sec = 0.0
	in_final_swarm = false
	final_swarm_grace = 0.0
	active_event_type = EVENT_NONE
	active_event_idx = -1
	active_event_timer = 0.0
	active_swarm_card = &""
	_reset_event_flags()
	if is_retry or next_stage_idx == 0:
		run_sec = 0.0
		difficulty = 0.0
		boss_curses = 0


func add_difficulty(delta_diff: float) -> void:
	difficulty = maxf(0.0, difficulty + delta_diff)


func add_boss_curse(amount: int = 1) -> void:
	boss_curses = maxi(0, boss_curses + amount)


func start_final_swarm_grace(seconds: float = 10.0) -> void:
	if in_final_swarm:
		return
	final_swarm_grace = maxf(seconds, 0.0)


func is_swarm_event_active() -> bool:
	return (not in_final_swarm) and active_event_type == EVENT_SWARM and active_event_timer > 0.0


func get_active_swarm_card() -> StringName:
	if is_swarm_event_active():
		return active_swarm_card
	return &""


func get_normal_spawn_rate_mult() -> float:
	if in_final_swarm or active_event_type == EVENT_SWARM:
		return 0.0
	if active_event_type == EVENT_MINIBOSS:
		return MINIBOSS_NORMAL_RATE_MULT
	return 1.0


func get_ghost_tier_index() -> int:
	if swarm_sec >= 720.0:
		return 3 # 12:00 Red Ghost
	if swarm_sec >= 360.0:
		return 2 # 6:00 Purple Ghost
	if swarm_sec >= 60.0:
		return 1 # 1:00 Black Ghost
	return 0 # 0:00 Ghost


func get_target_and_cap(enemy_amt: float = 1.0) -> Vector2i:
	var mult: float = 1.0 + 0.7 * difficulty + 0.4 * float(stage_idx)
	if in_final_swarm:
		var cap: int = SWARM_CAP_EARLY if swarm_sec < SWARM_CAP_SWITCH_SEC else SWARM_CAP_LATE
		var want_sw: int = mini(cap, int(2.5 * swarm_sec * mult))
		return Vector2i(want_sw, cap)
	var dur: float = maxf(timeline.stage_duration_sec, 1.0) if timeline != null else 600.0
	var prog: float = clampf(stage_sec / dur, 0.0, 1.0)
	var want: int = mini(MAX_NORMAL_CAP, int((5.0 + 200.0 * prog) * mult * maxf(enemy_amt, 0.0)))
	return Vector2i(want, MAX_NORMAL_CAP)


func calc_enemy_hp(
	base_hp: float,
	is_elite: bool = false,
	is_boss: bool = false,
	is_swarm_unit: bool = false
) -> float:
	var t_idx: int = clampi(tier_idx, 0, TIER_HP_MULT.size() - 1)
	var run_min: float = maxf(run_sec, 0.0) / 60.0
	var run_add: float = 0.10 * run_min
	var sw_hp: float = 0.0
	if in_final_swarm:
		sw_hp = pow(4.0, floorf(maxf(swarm_sec, 0.0) / 60.0)) - 1.0
	var hp_val: float = base_hp * TIER_HP_MULT[t_idx] * (1.0 + run_add + 1.1 * difficulty + sw_hp)
	if is_elite:
		hp_val *= ELITE_HP_MULT
	if is_swarm_unit or (in_final_swarm and not is_boss and not is_elite):
		hp_val *= SWARM_HP_MULT
	if is_boss:
		hp_val *= (1.0 + BOSS_CURSE_HP_PER_STACK * float(boss_curses))
	return maxf(hp_val, 1.0)


func calc_enemy_damage(base_dmg: float, is_elite: bool = false) -> float:
	var t_idx: int = clampi(tier_idx, 0, TIER_DMG_MULT.size() - 1)
	var run_min: float = maxf(run_sec, 0.0) / 60.0
	var dmg_run_add: float = 0.028 * run_min
	var sw_dmg: float = 0.0
	if in_final_swarm:
		sw_dmg = pow(2.0, floorf(maxf(swarm_sec, 0.0) / 60.0)) - 1.0
	var dmg_val: float = base_dmg * TIER_DMG_MULT[t_idx] * (1.0 + dmg_run_add + difficulty + sw_dmg)
	if is_elite:
		dmg_val *= ELITE_DMG_MULT
	return maxf(dmg_val, 1.0)


func step_director(delta: float) -> Dictionary:
	var dt: float = maxf(delta, 0.0)
	var out := {
		"event_banner": "",
		"spawn_miniboss_count": 0,
		"miniboss_base_hp": 0.0,
		"swarm_card": &"",
		"final_swarm_started": false,
	}

	run_sec += dt

	if in_final_swarm:
		swarm_sec += dt
		return out

	stage_sec += dt

	if active_event_timer > 0.0:
		active_event_timer = maxf(active_event_timer - dt, 0.0)
		if active_event_timer <= 0.0:
			active_event_type = EVENT_NONE
			active_event_idx = -1
			active_swarm_card = &""

	if timeline != null:
		var ev_count: int = timeline.event_times_sec.size()
		if _fired_events.size() != ev_count:
			_reset_event_flags()
		for i: int in range(ev_count):
			if _fired_events[i] != 0:
				continue
			if stage_sec >= timeline.event_times_sec[i]:
				_fired_events[i] = 1
				var ev_type: int = timeline.event_types[i] if i < timeline.event_types.size() else EVENT_NONE
				var ev_dur: float = timeline.event_durations_sec[i] if i < timeline.event_durations_sec.size() else 30.0
				active_event_type = ev_type
				active_event_idx = i
				active_event_timer = ev_dur
				if i < timeline.event_banners.size():
					out["event_banner"] = timeline.event_banners[i]
				if ev_type == EVENT_MINIBOSS:
					active_swarm_card = &""
					out["spawn_miniboss_count"] = 1 + boss_curses
					var mb_hp: float = 4500.0 if timeline.event_times_sec[i] >= 360.0 else 1000.0
					if i < timeline.event_miniboss_base_hp.size() and timeline.event_miniboss_base_hp[i] > 0.0:
						mb_hp = timeline.event_miniboss_base_hp[i]
					out["miniboss_base_hp"] = mb_hp
					if String(out["event_banner"]) == "":
						out["event_banner"] = "MINIBOSS APPROACHING"
				elif ev_type == EVENT_SWARM:
					var card_str: String = timeline.event_cards[i] if i < timeline.event_cards.size() else "goblin"
					if card_str == "":
						card_str = "strong_goblin" if timeline.event_times_sec[i] >= 360.0 else "goblin"
					active_swarm_card = StringName(card_str)
					out["swarm_card"] = active_swarm_card
					if String(out["event_banner"]) == "":
						out["event_banner"] = "SWARM!"

	var trigger_swarm: bool = false
	if final_swarm_grace > 0.0:
		final_swarm_grace = maxf(final_swarm_grace - dt, 0.0)
		if final_swarm_grace <= 0.0:
			trigger_swarm = true
	elif timeline != null and stage_sec >= timeline.stage_duration_sec:
		trigger_swarm = true

	if trigger_swarm:
		in_final_swarm = true
		swarm_sec = 0.0
		final_swarm_grace = 0.0
		active_event_type = EVENT_NONE
		active_event_idx = -1
		active_event_timer = 0.0
		active_swarm_card = &""
		out["final_swarm_started"] = true
		out["event_banner"] = "FINAL SWARM!"

	return out
