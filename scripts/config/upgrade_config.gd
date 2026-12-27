class_name UpgradeConfig
extends RefCounted

const MAX_WEAPON_LEVEL: int = 5
const MAX_PASSIVE_LEVEL: int = 5

const BASE_XP_PER_KILL: int = 3
const BASE_PICKUP_RADIUS: float = 4.6

const BONK_BOLT_STATS: Array[Dictionary] = [
	{"count": 1, "interval": 0.42, "damage": 18.0, "knockback": 12.0, "spread_deg": 0.0},
	{"count": 2, "interval": 0.38, "damage": 22.0, "knockback": 13.0, "spread_deg": 9.0},
	{"count": 2, "interval": 0.33, "damage": 27.0, "knockback": 14.5, "spread_deg": 10.0},
	{"count": 3, "interval": 0.29, "damage": 33.0, "knockback": 16.0, "spread_deg": 11.0},
	{"count": 4, "interval": 0.25, "damage": 40.0, "knockback": 18.0, "spread_deg": 10.5},
]

const ORBIT_CLUB_STATS: Array[Dictionary] = [
	{"count": 2, "radius": 3.4, "rot_speed": 3.4, "damage": 14.0, "knockback": 14.0},
	{"count": 3, "radius": 3.7, "rot_speed": 3.9, "damage": 18.0, "knockback": 16.0},
	{"count": 4, "radius": 4.0, "rot_speed": 4.4, "damage": 22.0, "knockback": 18.0},
	{"count": 5, "radius": 4.3, "rot_speed": 4.9, "damage": 27.0, "knockback": 20.0},
	{"count": 6, "radius": 4.7, "rot_speed": 5.5, "damage": 33.0, "knockback": 23.0},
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
	"orbit_clubs",
	"jump_slam",
	"swift_boots",
	"big_magnet",
	"heavy_hitter",
	"vitality_heart",
]

const DEFINITIONS: Dictionary = {
	"bonk_bolt": {
		"id": "bonk_bolt",
		"title": "Bonk Bolt",
		"category": "weapon",
		"accent_color": Color(1.0, 0.84, 0.22),
		"max_level": MAX_WEAPON_LEVEL,
		"descriptions": [
			"Auto-fires a golden bolt at the nearest foe.",
			"Fires 2-bolt spread. +Damage, faster fire & knockback.",
			"Tighter 2-bolt volley. +23% damage & faster rate.",
			"Fires 3-bolt fan. +22% damage & heavier knockback.",
			"Max 4-bolt barrage. Massive damage, rate & bonk!",
		],
	},
	"orbit_clubs": {
		"id": "orbit_clubs",
		"title": "Orbiting Clubs",
		"category": "weapon",
		"accent_color": Color(0.98, 0.52, 0.20),
		"max_level": MAX_WEAPON_LEVEL,
		"descriptions": [
			"Spawns 2 chunky clubs spinning around you.",
			"3 clubs, wider orbit, faster spin & +Damage.",
			"4 clubs, wider orbit, faster spin & +Knockback.",
			"5 clubs, fierce spin & heavy crowd knockback.",
			"Max 6 clubs! Huge spinning ring of mayhem.",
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
	var lv: int = maxi(level, 1)
	var prev: float = float(lv - 1)
	return int(35.0 + prev * 30.0 + pow(prev, 1.75) * 10.0)


static func xp_per_kill(elapsed_time: float) -> int:
	if elapsed_time >= 240.0:
		return 5
	if elapsed_time >= 120.0:
		return 4
	return BASE_XP_PER_KILL


static func default_levels() -> Dictionary:
	return {
		"bonk_bolt": 1,
		"orbit_clubs": 0,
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
	return BONK_BOLT_STATS[idx]


static func get_orbit_club_stats(level: int) -> Dictionary:
	var idx: int = clampi(level - 1, 0, ORBIT_CLUB_STATS.size() - 1)
	return ORBIT_CLUB_STATS[idx]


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
