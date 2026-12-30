class_name UpgradeConfig
extends RefCounted

const MAX_WEAPON_LEVEL: int = 5
const MAX_PASSIVE_LEVEL: int = 5

const BASE_XP_PER_KILL: int = 3
const BASE_PICKUP_RADIUS: float = 4.6

const BONK_BOLT_STATS: Array[Dictionary] = [
	{"count": 1, "interval": 0.75, "damage": 11.0, "knockback": 17.0, "spread_deg": 0.0, "pierce": 3, "arc_scale": 1.0},
	{"count": 2, "interval": 0.64, "damage": 15.0, "knockback": 18.5, "spread_deg": 11.0, "pierce": 4, "arc_scale": 1.14},
	{"count": 2, "interval": 0.54, "damage": 20.0, "knockback": 20.0, "spread_deg": 12.0, "pierce": 5, "arc_scale": 1.28},
	{"count": 3, "interval": 0.44, "damage": 27.0, "knockback": 21.5, "spread_deg": 13.0, "pierce": 6, "arc_scale": 1.42},
	{"count": 4, "interval": 0.35, "damage": 35.0, "knockback": 23.5, "spread_deg": 12.5, "pierce": 7, "arc_scale": 1.56},
]

const KILL_AURA_STATS: Array[Dictionary] = [
	{"radius": 3.8, "pulse_interval": 0.45, "damage": 3.0, "knockback": 7.5},
	{"radius": 4.4, "pulse_interval": 0.40, "damage": 7.5, "knockback": 8.5},
	{"radius": 5.0, "pulse_interval": 0.36, "damage": 13.5, "knockback": 9.5},
	{"radius": 5.7, "pulse_interval": 0.32, "damage": 21.0, "knockback": 10.5},
	{"radius": 6.5, "pulse_interval": 0.28, "damage": 31.0, "knockback": 12.0},
]

const JUMP_SLAM_STATS: Array[Dictionary] = [
	{"radius": 5.2, "cooldown": 4.2, "damage": 24.0, "knockback": 18.0},
	{"radius": 6.1, "cooldown": 3.6, "damage": 32.0, "knockback": 21.0},
	{"radius": 7.0, "cooldown": 3.1, "damage": 42.0, "knockback": 24.0},
	{"radius": 8.0, "cooldown": 2.6, "damage": 54.0, "knockback": 27.0},
	{"radius": 9.2, "cooldown": 2.1, "damage": 68.0, "knockback": 31.0},
]

const JUMP_SLAM_LAND_COOLDOWN: float = 1.1
const JUMP_SLAM_LAND_RADIUS_MULT: float = 1.25
const JUMP_SLAM_LAND_DAMAGE_MULT: float = 1.20

const SWIFT_BOOTS_PER_LEVEL: float = 0.12
const BIG_MAGNET_PER_LEVEL: float = 0.35
const HEAVY_HITTER_PER_LEVEL: float = 0.20
const VITALITY_HEART_HP_BONUS: float = 25.0

const UPGRADE_IDS: Array[String] = [
	"bonk_bolt",
	"kill_aura",
	"jump_slam",
	"swift_boots",
	"big_magnet",
	"heavy_hitter",
	"vitality_heart",
]

const DEFINITIONS: Dictionary = {
	"bonk_bolt": {
		"id": "bonk_bolt",
		"title": "Bonk Slash",
		"category": "weapon",
		"accent_color": Color(0.37, 0.96, 1.0),
		"max_level": MAX_WEAPON_LEVEL,
		"descriptions": [
			"Sweeping cyan crescent wave that cleaves up to 3 foes.",
			"Fires 2-wave fan, 4 pierce, wider arc & +Knockback.",
			"Wider dual waves, 5 pierce & +33% slash damage.",
			"Fires 3-wave fan, 6 pierce & heavy knockback.",
			"Max 4-wave storm! 7 pierce, huge arc & damage.",
		],
	},
	"kill_aura": {
		"id": "kill_aura",
		"title": "Kill Aura",
		"category": "weapon",
		"accent_color": Color(0.3686, 0.7098, 1.0),
		"max_level": MAX_WEAPON_LEVEL,
		"descriptions": [
			"Surrounds you in a pulsing icy aura ring that damages nearby enemies.",
			"Wider aura ring (4.4m), faster pulse (0.40s) & +Damage.",
			"Expanded icy aura ring (5.0m), 0.36s pulse & stronger knockback.",
			"Grand icy aura ring (5.7m), 0.32s pulse & heavy damage.",
			"Max Kill Aura (6.5m)! Rapid 0.28s icy-blue pulses.",
		],
	},
	"jump_slam": {
		"id": "jump_slam",
		"title": "Jump-Slam Ring",
		"category": "weapon",
		"accent_color": Color(0.32, 0.86, 1.0),
		"max_level": MAX_WEAPON_LEVEL,
		"descriptions": [
			"Periodic shockwave + bonus wider slam on jump landing.",
			"Bigger radius, +33% damage & shorter cooldown.",
			"Wider blast (7.0m), +31% damage & stronger knockback.",
			"Huge blast (8.0m), +29% damage & 2.6s cooldown.",
			"Max quake (9.2m)! Massive damage & 2.1s cooldown.",
		],
	},
	"swift_boots": {
		"id": "swift_boots",
		"title": "Swift Boots",
		"category": "passive",
		"accent_color": Color(0.36, 0.94, 0.54),
		"max_level": MAX_PASSIVE_LEVEL,
		"descriptions": [
			"+12% move speed to outrun the horde.",
			"+12% move speed (+24% total).",
			"+12% move speed (+36% total).",
			"+12% move speed (+48% total).",
			"+12% move speed (+60% total max!).",
		],
	},
	"big_magnet": {
		"id": "big_magnet",
		"title": "Big Magnet",
		"category": "passive",
		"accent_color": Color(0.30, 0.72, 1.0),
		"max_level": MAX_PASSIVE_LEVEL,
		"descriptions": [
			"+35% XP pickup magnet radius.",
			"+35% XP pickup radius (+70% total).",
			"+35% XP pickup radius (+105% total).",
			"+35% XP pickup radius (+140% total).",
			"+35% XP pickup radius (+175% total max!).",
		],
	},
	"heavy_hitter": {
		"id": "heavy_hitter",
		"title": "Heavy Hitter",
		"category": "passive",
		"accent_color": Color(1.0, 0.36, 0.32),
		"max_level": MAX_PASSIVE_LEVEL,
		"descriptions": [
			"+20% global weapon damage.",
			"+20% global weapon damage (+40% total).",
			"+20% global weapon damage (+60% total).",
			"+20% global weapon damage (+80% total).",
			"+20% global weapon damage (+100% total max!).",
		],
	},
	"vitality_heart": {
		"id": "vitality_heart",
		"title": "Vitality Heart",
		"category": "passive",
		"accent_color": Color(1.0, 0.42, 0.68),
		"max_level": MAX_PASSIVE_LEVEL,
		"descriptions": [
			"+25 Max HP and heals 25 HP right now.",
			"+25 Max HP and heals 25 HP right now.",
			"+25 Max HP and heals 25 HP right now.",
			"+25 Max HP and heals 25 HP right now.",
			"+25 Max HP and heals 25 HP right now.",
		],
	},
}


static func xp_for_level(level: int) -> int:
	if level <= 1:
		return 7
	var base: float = 5.0 + 5.325 * pow(float(level), 1.065)
	var late_excess: float = maxf(0.0, float(level - 30))
	return roundi(base + 0.45 * late_excess * late_excess)


static func xp_per_kill(_elapsed_time: float = 0.0, is_elite_or_miniboss: bool = false) -> int:
	return 10 if is_elite_or_miniboss else 1


static func default_levels() -> Dictionary:
	return {
		"bonk_bolt": 1,
		"kill_aura": 0,
		"jump_slam": 0,
		"swift_boots": 0,
		"big_magnet": 0,
		"heavy_hitter": 0,
		"vitality_heart": 0,
	}


static func get_definition(upgrade_id: String) -> Dictionary:
	if DEFINITIONS.has(upgrade_id):
		return DEFINITIONS[upgrade_id]
	return {}


static func get_level_description(upgrade_id: String, target_level: int) -> String:
	var def: Dictionary = get_definition(upgrade_id)
	if def.is_empty():
		return ""
	var descs: Array = def["descriptions"]
	var idx: int = clampi(target_level - 1, 0, descs.size() - 1)
	return str(descs[idx])


static func get_bonk_bolt_stats(level: int) -> Dictionary:
	var idx: int = clampi(level - 1, 0, BONK_BOLT_STATS.size() - 1)
	var stats: Dictionary = BONK_BOLT_STATS[idx]
	if idx == 0 and float(stats.get("damage", 0.0)) < 11.0:
		stats = stats.duplicate()
		stats["damage"] = 11.0
	return stats


static func get_kill_aura_stats(level: int) -> Dictionary:
	var idx: int = clampi(level - 1, 0, KILL_AURA_STATS.size() - 1)
	return KILL_AURA_STATS[idx]


static func get_jump_slam_stats(level: int) -> Dictionary:
	var idx: int = clampi(level - 1, 0, JUMP_SLAM_STATS.size() - 1)
	return JUMP_SLAM_STATS[idx]


static func get_move_speed_mult(levels: Dictionary) -> float:
	var lv: int = int(levels.get("swift_boots", 0))
	return 1.0 + float(maxi(lv, 0)) * SWIFT_BOOTS_PER_LEVEL


static func get_pickup_radius(levels: Dictionary) -> float:
	var lv: int = int(levels.get("big_magnet", 0))
	return BASE_PICKUP_RADIUS * (1.0 + float(maxi(lv, 0)) * BIG_MAGNET_PER_LEVEL)


static func get_global_damage_mult(levels: Dictionary) -> float:
	var lv: int = int(levels.get("heavy_hitter", 0))
	return 1.0 + float(maxi(lv, 0)) * HEAVY_HITTER_PER_LEVEL


static func roll_choices(levels: Dictionary, count: int = 3, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var pool_ids: Array[String] = []
	var weights: Array[float] = []
	var unlocked_weapon_count: int = 0

	for uid: String in UPGRADE_IDS:
		var def: Dictionary = DEFINITIONS[uid]
		var cur_lv: int = int(levels.get(uid, 0))
		if str(def["category"]) == "weapon" and cur_lv > 0:
			unlocked_weapon_count += 1

	for uid: String in UPGRADE_IDS:
		var def: Dictionary = DEFINITIONS[uid]
		var cur_lv: int = int(levels.get(uid, 0))
		var max_lv: int = int(def["max_level"])
		if cur_lv >= max_lv:
			continue

		var weight: float = 1.0
		if str(def["category"]) == "weapon" and cur_lv == 0:
			# Slight bias toward unlocking a new weapon early so runs diversify quickly.
			weight = 2.6 if unlocked_weapon_count < 3 else 1.5
		pool_ids.append(uid)
		weights.append(weight)

	var results: Array[Dictionary] = []
	var target_count: int = mini(maxi(count, 0), pool_ids.size())

	for _pick: int in range(target_count):
		var total_weight: float = 0.0
		for w: float in weights:
			total_weight += w

		var roll: float = (rng.randf() if rng != null else randf()) * total_weight
		var chosen_idx: int = pool_ids.size() - 1
		var accum: float = 0.0
		for i: int in range(pool_ids.size()):
			accum += weights[i]
			if roll <= accum:
				chosen_idx = i
				break

		var picked_id: String = pool_ids[chosen_idx]
		var def: Dictionary = DEFINITIONS[picked_id]
		var cur_lv: int = int(levels.get(picked_id, 0))
		var next_lv: int = cur_lv + 1

		results.append({
			"id": picked_id,
			"title": str(def["title"]),
			"category": str(def["category"]),
			"accent_color": def["accent_color"],
			"max_level": int(def["max_level"]),
			"current_level": cur_lv,
			"next_level": next_lv,
			"description": get_level_description(picked_id, next_lv),
		})

		pool_ids.remove_at(chosen_idx)
		weights.remove_at(chosen_idx)

	return results
