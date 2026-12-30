class_name MetaProgression
extends RefCounted

const SAVE_PATH: String = "user://bonk_meta.cfg"
const SAVE_VERSION: int = 1

const CHALLENGE_NORMAL: int = 0
const CHALLENGE_CHALLENGE: int = 1
const CHALLENGE_BRUTAL: int = 2
const CHALLENGE_DIFF_BONUS: Array[float] = [0.0, 0.25, 0.50]
const CHALLENGE_SILVER_MULT: Array[float] = [1.0, 1.5, 2.0]
const CHALLENGE_LABELS: Array[String] = ["Normal", "Challenge", "Brutal"]

const BASE_WEAPON_SLOTS: int = 3
const BASE_TOME_SLOTS: int = 3
const BASE_FREE_REFRESH: int = 1
const BASE_FREE_SKIP: int = 1
const BASE_FREE_BANISH: int = 1

const WEAPON_SLOT_4_QUEST_REQ: int = 8
const WEAPON_SLOT_4_COST: int = 35
const TOME_SLOT_4_QUEST_REQ: int = 12
const TOME_SLOT_4_COST: int = 50
const TOGGLER_RANK_REQ: int = 15
const TOGGLER_COST: int = 25

const MAX_SHOP_RANK: int = 6
const SHOP_RANK_COSTS: Array[int] = [8, 14, 22, 32, 43, 55]

const MIN_ENABLED_WEAPONS: int = 4
const MIN_ENABLED_TOMES: int = 4

const QUEST_TOME_UNLOCKS: Dictionary = {
	&"cursed": &"speed_clear_s1",
	&"attraction": &"magnet_shrines_8",
}

const SPEED_CLEAR_S1_LIMIT_SEC: float = 300.0

var save_path: String = SAVE_PATH

var silver: int = 0
var selected_hero: StringName = HeroCatalog.DEFAULT_HERO_ID
var challenge_mode: int = CHALLENGE_NORMAL

# Softened Mobile Silver Shop state
var weapon_slot_4: bool = false
var tome_slot_4: bool = false
var refresh_rank: int = 0
var skip_rank: int = 0
var banish_rank: int = 0
var toggler_unlocked: bool = false

# Toggler disabled pools
var disabled_weapons: Dictionary = {} # StringName -> true
var disabled_tomes: Dictionary = {}   # StringName -> true
var disabled_items: Dictionary = {}   # int -> true

# Quest & lifetime stat tracking
var completed_quests: Dictionary = {} # StringName -> true
var lifetime_stats: Dictionary = {}

var _quests: Array[Dictionary] = []
var _quests_by_id: Dictionary = {} # StringName -> Dictionary


func _init(custom_save_path: String = SAVE_PATH, auto_load: bool = true) -> void:
	save_path = custom_save_path
	HeroCatalog.ensure_initialized()
	BuildCatalog.ensure_initialized()
	_init_quests()
	_reset_lifetime_stats()
	if auto_load:
		load_from_disk()


func _init_quests() -> void:
	_quests = [
		{
			"id": &"speed_clear_s1",
			"title": "Swift Forest",
			"desc": "Clear Forest Stage 1 under 5:00",
			"stat_key": &"best_stage1_clear_time",
			"mode": &"lte_positive",
			"target": 300.0,
			"reward_silver": 15,
			"unlocks_kind": &"tome",
			"unlocks_id": &"cursed",
		},
		{
			"id": &"magnet_shrines_8",
			"title": "Magnetic Pull",
			"desc": "Trigger 8 Magnet Shrines",
			"stat_key": &"magnet_shrines_triggered",
			"mode": &"gte",
			"target": 8.0,
			"reward_silver": 12,
			"unlocks_kind": &"tome",
			"unlocks_id": &"attraction",
		},
		{
			"id": &"unlock_calcium",
			"title": "Bone Collector",
			"desc": "Defeat 1,000 Skeletons (lifetime)",
			"stat_key": &"skeleton_kills",
			"mode": &"gte",
			"target": 1000.0,
			"reward_silver": 20,
			"unlocks_kind": &"hero",
			"unlocks_id": &"calcium",
		},
		{
			"id": &"unlock_cl4nk",
			"title": "Forest Cleared",
			"desc": "Clear Forest Stage 1 once",
			"stat_key": &"stage1_clears",
			"mode": &"gte",
			"target": 1.0,
			"reward_silver": 15,
			"unlocks_kind": &"hero",
			"unlocks_id": &"cl4nk",
		},
		{
			"id": &"unlock_megachad",
			"title": "Pure Gains",
			"desc": "Reach Damage Tome Lv 7 in a run",
			"stat_key": &"max_damage_tome_level",
			"mode": &"gte",
			"target": 7.0,
			"reward_silver": 18,
			"unlocks_kind": &"hero",
			"unlocks_id": &"megachad",
		},
		{
			"id": &"unlock_amog",
			"title": "Toxic Mastery",
			"desc": "Trigger 10,000 Poison procs (lifetime)",
			"stat_key": &"poison_procs",
			"mode": &"gte",
			"target": 10000.0,
			"reward_silver": 25,
			"unlocks_kind": &"hero",
			"unlocks_id": &"amog",
		},
		{
			"id": &"first_blood",
			"title": "Warmup",
			"desc": "Defeat 100 enemies (lifetime)",
			"stat_key": &"total_kills",
			"mode": &"gte",
			"target": 100.0,
			"reward_silver": 5,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"slayer_1000",
			"title": "Crowd Control",
			"desc": "Defeat 1,000 enemies (lifetime)",
			"stat_key": &"total_kills",
			"mode": &"gte",
			"target": 1000.0,
			"reward_silver": 10,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"slayer_5000",
			"title": "Reaper",
			"desc": "Defeat 5,000 enemies (lifetime)",
			"stat_key": &"total_kills",
			"mode": &"gte",
			"target": 5000.0,
			"reward_silver": 20,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"shrine_pilgrim",
			"title": "Shrine Pilgrim",
			"desc": "Activate 15 Shrines (lifetime)",
			"stat_key": &"shrines_activated",
			"mode": &"gte",
			"target": 15.0,
			"reward_silver": 8,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"chest_hunter",
			"title": "Chest Hunter",
			"desc": "Open 20 Chests (lifetime)",
			"stat_key": &"chests_opened",
			"mode": &"gte",
			"target": 20.0,
			"reward_silver": 10,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"boss_breaker",
			"title": "Boss Breaker",
			"desc": "Defeat 3 Bosses (lifetime)",
			"stat_key": &"bosses_killed",
			"mode": &"gte",
			"target": 3.0,
			"reward_silver": 15,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"level_20",
			"title": "High Roller",
			"desc": "Reach player Lv 20 in a run",
			"stat_key": &"max_player_level",
			"mode": &"gte",
			"target": 20.0,
			"reward_silver": 10,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"first_ascension",
			"title": "Ascended",
			"desc": "Ascend a weapon once",
			"stat_key": &"ascensions_triggered",
			"mode": &"gte",
			"target": 1.0,
			"reward_silver": 15,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"survivor_10m",
			"title": "Endurance",
			"desc": "Survive 10:00 in a single run",
			"stat_key": &"longest_survival_sec",
			"mode": &"gte",
			"target": 600.0,
			"reward_silver": 12,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
		{
			"id": &"challenge_clear",
			"title": "Tempered Steel",
			"desc": "Clear Stage 1 on Challenge or Brutal mode",
			"stat_key": &"challenge_stage1_clears",
			"mode": &"gte",
			"target": 1.0,
			"reward_silver": 25,
			"unlocks_kind": &"",
			"unlocks_id": &"",
		},
	]
	_quests_by_id.clear()
	for q: Dictionary in _quests:
		_quests_by_id[q["id"]] = q


func _reset_lifetime_stats() -> void:
	lifetime_stats = {
		"runs_played": 0,
		"runs_completed": 0,
		"stage1_clears": 0,
		"challenge_stage1_clears": 0,
		"best_stage1_clear_time": 0.0,
		"total_kills": 0,
		"skeleton_kills": 0,
		"poison_procs": 0,
		"magnet_shrines_triggered": 0,
		"shrines_activated": 0,
		"chests_opened": 0,
		"bosses_killed": 0,
		"max_player_level": 0,
		"max_damage_tome_level": 0,
		"max_weapon_level": 0,
		"ascensions_triggered": 0,
		"total_gold_earned": 0,
		"total_silver_earned": 0,
		"longest_survival_sec": 0.0,
		"max_speed_reached": 0.0,
	}


func get_all_quests() -> Array[Dictionary]:
	return _quests


func get_quest_count() -> int:
	return _quests.size()


func get_quest(quest_id: StringName) -> Dictionary:
	if _quests_by_id.has(quest_id):
		return _quests_by_id[quest_id] as Dictionary
	return {}


func is_quest_completed(quest_id: StringName) -> bool:
	return completed_quests.has(quest_id)


func get_completed_quest_count() -> int:
	return completed_quests.size()


func get_quest_progress(quest_id: StringName) -> Dictionary:
	var q: Dictionary = get_quest(quest_id)
	if q.is_empty():
		return {}
	var stat_key: String = String(q["stat_key"])
	var current: float = float(lifetime_stats.get(stat_key, 0.0))
	var target: float = float(q["target"])
	return {
		"id": q["id"],
		"title": q["title"],
		"desc": q["desc"],
		"current": current,
		"target": target,
		"completed": completed_quests.has(quest_id),
		"reward_silver": int(q["reward_silver"]),
		"unlocks_kind": q["unlocks_kind"],
		"unlocks_id": q["unlocks_id"],
	}


func get_challenge_difficulty_bonus() -> float:
	var idx: int = clampi(challenge_mode, 0, CHALLENGE_DIFF_BONUS.size() - 1)
	return CHALLENGE_DIFF_BONUS[idx]


func get_challenge_silver_multiplier() -> float:
	var idx: int = clampi(challenge_mode, 0, CHALLENGE_SILVER_MULT.size() - 1)
	return CHALLENGE_SILVER_MULT[idx]


func get_challenge_label(mode: int = -1) -> String:
	var idx: int = clampi(challenge_mode if mode < 0 else mode, 0, CHALLENGE_LABELS.size() - 1)
	return CHALLENGE_LABELS[idx]


func set_challenge_mode(mode: int, auto_save: bool = true) -> void:
	challenge_mode = clampi(mode, CHALLENGE_NORMAL, CHALLENGE_BRUTAL)
	if auto_save:
		save_to_disk()


func is_hero_unlocked(hero_id: StringName) -> bool:
	var hero: Dictionary = HeroCatalog.get_hero(hero_id)
	if hero.is_empty():
		return false
	if bool(hero.get("unlocked_by_default", false)):
		return true
	var qid: StringName = hero.get("unlock_quest_id", &"") as StringName
	if qid == &"":
		return true
	return completed_quests.has(qid)


func select_hero(hero_id: StringName, auto_save: bool = true) -> bool:
	if not HeroCatalog.has_hero(hero_id) or not is_hero_unlocked(hero_id):
		return false
	selected_hero = hero_id
	if auto_save:
		save_to_disk()
	return true


func is_tome_unlocked(tome_id: StringName) -> bool:
	if not QUEST_TOME_UNLOCKS.has(tome_id):
		return true
	var qid: StringName = QUEST_TOME_UNLOCKS[tome_id] as StringName
	return completed_quests.has(qid)


func get_max_weapon_slots() -> int:
	return 4 if weapon_slot_4 else BASE_WEAPON_SLOTS


func get_max_tome_slots() -> int:
	return 4 if tome_slot_4 else BASE_TOME_SLOTS


func get_free_refresh_count() -> int:
	return BASE_FREE_REFRESH + refresh_rank


func get_free_skip_count() -> int:
	return BASE_FREE_SKIP + skip_rank


func get_free_banish_count() -> int:
	return BASE_FREE_BANISH + banish_rank


func get_purchased_unlock_count() -> int:
	var count: int = refresh_rank + skip_rank + banish_rank
	if weapon_slot_4:
		count += 1
	if tome_slot_4:
		count += 1
	if toggler_unlocked:
		count += 1
	return count


func get_rank_cost(current_rank: int) -> int:
	if current_rank < 0 or current_rank >= MAX_SHOP_RANK:
		return -1
	return SHOP_RANK_COSTS[current_rank]


func _get_rank_value(key: StringName) -> int:
	match key:
		&"refresh_rank", &"refresh":
			return refresh_rank
		&"skip_rank", &"skip":
			return skip_rank
		&"banish_rank", &"banish":
			return banish_rank
	return -1


func _set_rank_value(key: StringName, val: int) -> void:
	var clamped: int = clampi(val, 0, MAX_SHOP_RANK)
	match key:
		&"refresh_rank", &"refresh":
			refresh_rank = clamped
		&"skip_rank", &"skip":
			skip_rank = clamped
		&"banish_rank", &"banish":
			banish_rank = clamped


func can_buy_weapon_slot_4() -> bool:
	return (not weapon_slot_4) and completed_quests.size() >= WEAPON_SLOT_4_QUEST_REQ and silver >= WEAPON_SLOT_4_COST


func buy_weapon_slot_4(auto_save: bool = true) -> bool:
	if not can_buy_weapon_slot_4():
		return false
	silver -= WEAPON_SLOT_4_COST
	weapon_slot_4 = true
	if auto_save:
		save_to_disk()
	return true


func can_buy_tome_slot_4() -> bool:
	return (not tome_slot_4) and completed_quests.size() >= TOME_SLOT_4_QUEST_REQ and silver >= TOME_SLOT_4_COST


func buy_tome_slot_4(auto_save: bool = true) -> bool:
	if not can_buy_tome_slot_4():
		return false
	silver -= TOME_SLOT_4_COST
	tome_slot_4 = true
	if auto_save:
		save_to_disk()
	return true


func can_buy_rank(key: StringName) -> bool:
	var cur: int = _get_rank_value(key)
	if cur < 0 or cur >= MAX_SHOP_RANK:
		return false
	return silver >= SHOP_RANK_COSTS[cur]


func buy_rank(key: StringName, auto_save: bool = true) -> bool:
	if not can_buy_rank(key):
		return false
	var cur: int = _get_rank_value(key)
	silver -= SHOP_RANK_COSTS[cur]
	_set_rank_value(key, cur + 1)
	if auto_save:
		save_to_disk()
	return true


func refund_rank(key: StringName, auto_save: bool = true) -> int:
	var cur: int = _get_rank_value(key)
	if cur <= 0:
		return 0
	var refund: int = SHOP_RANK_COSTS[cur - 1]
	_set_rank_value(key, cur - 1)
	silver += refund
	if auto_save:
		save_to_disk()
	return refund


func refund_all_ranks(auto_save: bool = true) -> int:
	var total: int = 0
	while refresh_rank > 0:
		total += refund_rank(&"refresh_rank", false)
	while skip_rank > 0:
		total += refund_rank(&"skip_rank", false)
	while banish_rank > 0:
		total += refund_rank(&"banish_rank", false)
	if total > 0 and auto_save:
		save_to_disk()
	return total


func can_buy_toggler() -> bool:
	return (not toggler_unlocked) and get_purchased_unlock_count() >= TOGGLER_RANK_REQ and silver >= TOGGLER_COST


func buy_toggler(auto_save: bool = true) -> bool:
	if not can_buy_toggler():
		return false
	silver -= TOGGLER_COST
	toggler_unlocked = true
	if auto_save:
		save_to_disk()
	return true


func get_shop_state() -> Dictionary:
	return {
		"silver": silver,
		"weapon_slot_4": weapon_slot_4,
		"weapon_slot_4_cost": WEAPON_SLOT_4_COST,
		"weapon_slot_4_quest_req": WEAPON_SLOT_4_QUEST_REQ,
		"tome_slot_4": tome_slot_4,
		"tome_slot_4_cost": TOME_SLOT_4_COST,
		"tome_slot_4_quest_req": TOME_SLOT_4_QUEST_REQ,
		"refresh_rank": refresh_rank,
		"refresh_next_cost": get_rank_cost(refresh_rank),
		"skip_rank": skip_rank,
		"skip_next_cost": get_rank_cost(skip_rank),
		"banish_rank": banish_rank,
		"banish_next_cost": get_rank_cost(banish_rank),
		"toggler_unlocked": toggler_unlocked,
		"toggler_cost": TOGGLER_COST,
		"toggler_rank_req": TOGGLER_RANK_REQ,
		"purchased_count": get_purchased_unlock_count(),
	}


func is_weapon_enabled(id: StringName) -> bool:
	if not toggler_unlocked:
		return true
	return not disabled_weapons.has(id)


func is_tome_enabled(id: StringName) -> bool:
	if not toggler_unlocked:
		return true
	return not disabled_tomes.has(id)


func is_item_enabled(id: int) -> bool:
	if not toggler_unlocked:
		return true
	return not disabled_items.has(id)


func get_enabled_weapon_count() -> int:
	var count: int = 0
	for wid: StringName in BuildCatalog.get_all_weapon_ids():
		if is_weapon_enabled(wid):
			count += 1
	return count


func get_enabled_tome_count() -> int:
	var count: int = 0
	for tid: StringName in BuildCatalog.get_all_tome_ids():
		if not is_tome_unlocked(tid):
			continue
		if is_tome_enabled(tid):
			count += 1
	return count


func set_weapon_enabled(id: StringName, enabled: bool, auto_save: bool = true) -> bool:
	if not toggler_unlocked or BuildCatalog.get_weapon(id) == null:
		return false
	if enabled:
		disabled_weapons.erase(id)
	else:
		if disabled_weapons.has(id):
			return true
		if get_enabled_weapon_count() <= MIN_ENABLED_WEAPONS:
			return false
		disabled_weapons[id] = true
	if auto_save:
		save_to_disk()
	return true


func set_tome_enabled(id: StringName, enabled: bool, auto_save: bool = true) -> bool:
	if not toggler_unlocked or BuildCatalog.get_tome(id) == null:
		return false
	if enabled:
		disabled_tomes.erase(id)
	else:
		if disabled_tomes.has(id):
			return true
		if is_tome_unlocked(id) and get_enabled_tome_count() <= MIN_ENABLED_TOMES:
			return false
		disabled_tomes[id] = true
	if auto_save:
		save_to_disk()
	return true


func set_item_enabled(id: int, enabled: bool, auto_save: bool = true) -> bool:
	if not toggler_unlocked or BuildCatalog.get_item(id) == null:
		return false
	if enabled:
		disabled_items.erase(id)
	else:
		disabled_items[id] = true
	if auto_save:
		save_to_disk()
	return true


func reset_toggler(auto_save: bool = true) -> void:
	disabled_weapons.clear()
	disabled_tomes.clear()
	disabled_items.clear()
	if auto_save:
		save_to_disk()


func _evaluate_quest(q: Dictionary) -> bool:
	var stat_key: String = String(q["stat_key"])
	var current: float = float(lifetime_stats.get(stat_key, 0.0))
	var target: float = float(q["target"])
	var mode: StringName = q["mode"] as StringName
	if mode == &"lte_positive":
		return current > 0.0 and current <= target
	return current >= target


func record_run_summary(summary: Dictionary, auto_save: bool = true) -> Dictionary:
	var prev_unlocked_heroes: Dictionary = {}
	for hid: StringName in HeroCatalog.get_all_hero_ids():
		if is_hero_unlocked(hid):
			prev_unlocked_heroes[hid] = true

	var prev_unlocked_tomes: Dictionary = {}
	for tid: StringName in QUEST_TOME_UNLOCKS.keys():
		if is_tome_unlocked(tid):
			prev_unlocked_tomes[tid] = true

	var stage1_cleared: bool = bool(summary.get("stage1_cleared", false))
	var clear_time: float = float(summary.get("stage1_clear_time", summary.get("clear_time_sec", 0.0)))
	var survival_sec: float = maxf(float(summary.get("survival_sec", 0.0)), 0.0)
	var kills: int = maxi(int(summary.get("kills", summary.get("enemies_killed", 0))), 0)
	var skeleton_kills: int = maxi(int(summary.get("skeleton_kills", 0)), 0)
	var poison_procs: int = maxi(int(summary.get("poison_procs", 0)), 0)
	var magnet_shrines: int = maxi(int(summary.get("magnet_shrines", summary.get("magnet_shrines_triggered", 0))), 0)
	var shrines: int = maxi(int(summary.get("shrines_activated", 0)), 0)
	var chests: int = maxi(int(summary.get("chests_opened", 0)), 0)
	var bosses: int = maxi(int(summary.get("bosses_killed", 0)), 0)
	var player_lvl: int = maxi(int(summary.get("player_level", 1)), 1)
	var dmg_tome_lvl: int = maxi(int(summary.get("damage_tome_level", 0)), 0)
	var max_wpn_lvl: int = maxi(int(summary.get("max_weapon_level", 1)), 1)
	var ascensions: int = maxi(int(summary.get("ascensions", summary.get("ascensions_triggered", 0))), 0)
	var gold_earned: int = maxi(int(summary.get("gold_earned", 0)), 0)
	var max_speed: float = maxf(float(summary.get("max_speed_reached", 0.0)), 0.0)
	var run_mode: int = clampi(int(summary.get("challenge_mode", challenge_mode)), CHALLENGE_NORMAL, CHALLENGE_BRUTAL)

	lifetime_stats["runs_played"] = int(lifetime_stats["runs_played"]) + 1
	if stage1_cleared:
		lifetime_stats["runs_completed"] = int(lifetime_stats["runs_completed"]) + 1
		lifetime_stats["stage1_clears"] = int(lifetime_stats["stage1_clears"]) + 1
		if run_mode >= CHALLENGE_CHALLENGE:
			lifetime_stats["challenge_stage1_clears"] = int(lifetime_stats["challenge_stage1_clears"]) + 1
		var prev_best: float = float(lifetime_stats["best_stage1_clear_time"])
		if clear_time > 0.0 and (prev_best <= 0.0 or clear_time < prev_best):
			lifetime_stats["best_stage1_clear_time"] = clear_time

	lifetime_stats["total_kills"] = int(lifetime_stats["total_kills"]) + kills
	lifetime_stats["skeleton_kills"] = int(lifetime_stats["skeleton_kills"]) + skeleton_kills
	lifetime_stats["poison_procs"] = int(lifetime_stats["poison_procs"]) + poison_procs
	lifetime_stats["magnet_shrines_triggered"] = int(lifetime_stats["magnet_shrines_triggered"]) + magnet_shrines
	lifetime_stats["shrines_activated"] = int(lifetime_stats["shrines_activated"]) + shrines
	lifetime_stats["chests_opened"] = int(lifetime_stats["chests_opened"]) + chests
	lifetime_stats["bosses_killed"] = int(lifetime_stats["bosses_killed"]) + bosses
	lifetime_stats["max_player_level"] = maxi(int(lifetime_stats["max_player_level"]), player_lvl)
	lifetime_stats["max_damage_tome_level"] = maxi(int(lifetime_stats["max_damage_tome_level"]), dmg_tome_lvl)
	lifetime_stats["max_weapon_level"] = maxi(int(lifetime_stats["max_weapon_level"]), max_wpn_lvl)
	lifetime_stats["ascensions_triggered"] = int(lifetime_stats["ascensions_triggered"]) + ascensions
	lifetime_stats["total_gold_earned"] = int(lifetime_stats["total_gold_earned"]) + gold_earned
	lifetime_stats["longest_survival_sec"] = maxf(float(lifetime_stats["longest_survival_sec"]), survival_sec)
	lifetime_stats["max_speed_reached"] = maxf(float(lifetime_stats["max_speed_reached"]), max_speed)

	var new_quests: Array[StringName] = []
	var quest_silver: int = 0
	for q: Dictionary in _quests:
		var qid: StringName = q["id"] as StringName
		if completed_quests.has(qid):
			continue
		if _evaluate_quest(q):
			completed_quests[qid] = true
			new_quests.append(qid)
			quest_silver += int(q["reward_silver"])

	var new_heroes: Array[StringName] = []
	for hid: StringName in HeroCatalog.get_all_hero_ids():
		if not prev_unlocked_heroes.has(hid) and is_hero_unlocked(hid):
			new_heroes.append(hid)

	var new_tomes: Array[StringName] = []
	for tid: StringName in QUEST_TOME_UNLOCKS.keys():
		if not prev_unlocked_tomes.has(tid) and is_tome_unlocked(tid):
			new_tomes.append(tid)

	var base_silver: int
	if summary.has("base_silver"):
		base_silver = maxi(int(summary["base_silver"]), 0)
	else:
		var computed: float = (
			float(kills) * 0.04
			+ float(bosses) * 6.0
			+ float(chests) * 1.5
			+ float(shrines) * 1.0
			+ (12.0 if stage1_cleared else 0.0)
			+ survival_sec / 60.0
		)
		base_silver = maxi(int(roundf(computed)), 2)

	var silver_bonus: int = maxi(int(summary.get("silver_bonus", 0)), 0)
	var chal_mult: float = CHALLENGE_SILVER_MULT[run_mode]
	var run_silver: int = int(roundf(float(base_silver + silver_bonus) * chal_mult))
	var total_silver_earned: int = run_silver + quest_silver

	silver += total_silver_earned
	lifetime_stats["total_silver_earned"] = int(lifetime_stats["total_silver_earned"]) + total_silver_earned

	if auto_save:
		save_to_disk()

	return {
		"silver_earned": total_silver_earned,
		"run_silver": run_silver,
		"quest_silver": quest_silver,
		"challenge_mult": chal_mult,
		"new_quests": new_quests,
		"new_heroes": new_heroes,
		"new_tomes": new_tomes,
		"total_silver": silver,
		"completed_quest_count": completed_quests.size(),
	}


func save_to_disk() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("meta", "silver", silver)
	cfg.set_value("meta", "selected_hero", String(selected_hero))
	cfg.set_value("meta", "challenge_mode", challenge_mode)

	cfg.set_value("shop", "weapon_slot_4", weapon_slot_4)
	cfg.set_value("shop", "tome_slot_4", tome_slot_4)
	cfg.set_value("shop", "refresh_rank", refresh_rank)
	cfg.set_value("shop", "skip_rank", skip_rank)
	cfg.set_value("shop", "banish_rank", banish_rank)
	cfg.set_value("shop", "toggler_unlocked", toggler_unlocked)

	var dw: Array[String] = []
	for wid: StringName in disabled_weapons.keys():
		dw.append(String(wid))
	var dt: Array[String] = []
	for tid: StringName in disabled_tomes.keys():
		dt.append(String(tid))
	var di: Array[int] = []
	for iid: int in disabled_items.keys():
		di.append(iid)
	cfg.set_value("toggler", "disabled_weapons", dw)
	cfg.set_value("toggler", "disabled_tomes", dt)
	cfg.set_value("toggler", "disabled_items", di)

	var q_done: Array[String] = []
	for qid: StringName in completed_quests.keys():
		q_done.append(String(qid))
	cfg.set_value("quests", "completed", q_done)

	for key: String in lifetime_stats.keys():
		cfg.set_value("stats", key, lifetime_stats[key])

	var tmp_path: String = save_path + ".tmp"
	var global_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var global_dst: String = ProjectSettings.globalize_path(save_path)
	var dir_path: String = global_dst.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(dir_path)

	var err: int = cfg.save(tmp_path)
	if err != OK:
		return false

	var rename_err: int = DirAccess.rename_absolute(global_tmp, global_dst)
	if rename_err != OK:
		# Fallback if destination blocks rename on some filesystems
		DirAccess.remove_absolute(global_dst)
		rename_err = DirAccess.rename_absolute(global_tmp, global_dst)
	return rename_err == OK


func load_from_disk() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var cfg := ConfigFile.new()
	var err: int = cfg.load(save_path)
	if err != OK:
		return false

	silver = maxi(int(cfg.get_value("meta", "silver", 0)), 0)
	var loaded_hero: StringName = StringName(String(cfg.get_value("meta", "selected_hero", String(HeroCatalog.DEFAULT_HERO_ID))))
	challenge_mode = clampi(int(cfg.get_value("meta", "challenge_mode", CHALLENGE_NORMAL)), CHALLENGE_NORMAL, CHALLENGE_BRUTAL)

	weapon_slot_4 = bool(cfg.get_value("shop", "weapon_slot_4", false))
	tome_slot_4 = bool(cfg.get_value("shop", "tome_slot_4", false))
	refresh_rank = clampi(int(cfg.get_value("shop", "refresh_rank", 0)), 0, MAX_SHOP_RANK)
	skip_rank = clampi(int(cfg.get_value("shop", "skip_rank", 0)), 0, MAX_SHOP_RANK)
	banish_rank = clampi(int(cfg.get_value("shop", "banish_rank", 0)), 0, MAX_SHOP_RANK)
	toggler_unlocked = bool(cfg.get_value("shop", "toggler_unlocked", false))

	disabled_weapons.clear()
	var dw_raw: Variant = cfg.get_value("toggler", "disabled_weapons", [])
	if dw_raw is Array:
		for v: Variant in dw_raw:
			var wid := StringName(String(v))
			if BuildCatalog.get_weapon(wid) != null:
				disabled_weapons[wid] = true

	disabled_tomes.clear()
	var dt_raw: Variant = cfg.get_value("toggler", "disabled_tomes", [])
	if dt_raw is Array:
		for v: Variant in dt_raw:
			var tid := StringName(String(v))
			if BuildCatalog.get_tome(tid) != null:
				disabled_tomes[tid] = true

	disabled_items.clear()
	var di_raw: Variant = cfg.get_value("toggler", "disabled_items", [])
	if di_raw is Array:
		for v: Variant in di_raw:
			var iid: int = int(v)
			if BuildCatalog.get_item(iid) != null:
				disabled_items[iid] = true

	completed_quests.clear()
	var q_raw: Variant = cfg.get_value("quests", "completed", [])
	if q_raw is Array:
		for v: Variant in q_raw:
			var qid := StringName(String(v))
			if _quests_by_id.has(qid):
				completed_quests[qid] = true

	_reset_lifetime_stats()
	for key: String in lifetime_stats.keys():
		var default_val: Variant = lifetime_stats[key]
		var loaded_val: Variant = cfg.get_value("stats", key, default_val)
		if default_val is float:
			lifetime_stats[key] = float(loaded_val)
		else:
			lifetime_stats[key] = int(loaded_val)

	if HeroCatalog.has_hero(loaded_hero) and is_hero_unlocked(loaded_hero):
		selected_hero = loaded_hero
	else:
		selected_hero = HeroCatalog.DEFAULT_HERO_ID

	return true
