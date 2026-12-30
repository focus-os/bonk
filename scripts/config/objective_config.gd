class_name ObjectiveConfig
extends RefCounted

const CHARGE_SHRINE_COUNT: int = 10
const GOLD_CHEST_COUNT: int = 18
const BOSS_PORTAL_COUNT: int = 1

const SHRINE_RADIUS: float = 3.2
const SHRINE_CHARGE_TIME: float = 3.0
const SHRINE_DECAY_RATE: float = 0.16

const CHEST_BASE_COST: int = 30
const CHEST_COST_STEP: int = 42
const CHEST_COSTS: Array[int] = [30, 72, 115, 159, 206, 256, 309, 366, 427, 495, 569, 952]
const CHEST_LATE_GROWTH: float = 1.2102
const CHEST_INTERACT_RADIUS: float = 2.4
const CHEST_LOCK_IN_TIME: float = 0.30
const CHEST_LABEL_RANGE: float = 15.0

const GOLD_DROP_MIN: int = 1
const GOLD_DROP_MAX: int = 2
const GOLD_DROP_ELITE: int = 12
const GOLD_DROP_MINIBOSS: int = 40

# Procedural placement constraints (zero hardcoded map coordinates).
const MIN_DIST_FROM_SPAWN: float = 46.0
const MIN_DIST_BETWEEN_OBJECTIVES: float = 54.0
const MAX_SLOPE_DEG: float = 10.0
const FOOTPRINT_MAX_DY: float = 0.90
const SHRINE_FOOTPRINT_RADIUS: float = 3.0
const CHEST_FOOTPRINT_RADIUS: float = 1.6
const PORTAL_FOOTPRINT_RADIUS: float = 3.6
const SHRINE_CLEARANCE_RADIUS: float = 11.0
const CHEST_CLEARANCE_RADIUS: float = 5.0
const PORTAL_CLEARANCE_RADIUS: float = 11.0
const PORTAL_MIN_DIST_FROM_SPAWN: float = 155.0

const GROUND_COLLISION_LAYER_BIT: int = 1 << 7
const OBSTACLE_COLLISION_LAYER_BIT: int = 1 << 8

const SHRINE_BUFF_IDS: Array[String] = [
	"shrine_move_speed",
	"shrine_max_hp",
	"shrine_attack_speed",
	"shrine_damage",
	"shrine_pickup_range",
	"shrine_jump_power",
]

const SHRINE_BUFFS: Dictionary = {
	"shrine_move_speed": {
		"id": "shrine_move_speed",
		"title": "Wind Stride",
		"category": "shrine",
		"badge_text": "SHRINE BUFF",
		"short_label": "+12% Move Speed",
		"description": "Permanent +12% Move Speed for this run.",
		"accent_color": Color(0.36, 0.94, 0.58),
		"amount": 0.12,
	},
	"shrine_max_hp": {
		"id": "shrine_max_hp",
		"title": "Vital Surge",
		"category": "shrine",
		"badge_text": "SHRINE BUFF",
		"short_label": "+20 Max HP & Heal",
		"description": "Permanent +20 Max HP and immediately heals 20 HP.",
		"accent_color": Color(1.0, 0.44, 0.68),
		"amount": 20.0,
	},
	"shrine_attack_speed": {
		"id": "shrine_attack_speed",
		"title": "Rapid Steel",
		"category": "shrine",
		"badge_text": "SHRINE BUFF",
		"short_label": "+15% Attack Speed",
		"description": "Permanent +15% Attack Speed for slashes, auras & slams.",
		"accent_color": Color(0.36, 0.94, 1.0),
		"amount": 0.15,
	},
	"shrine_damage": {
		"id": "shrine_damage",
		"title": "Power Crest",
		"category": "shrine",
		"badge_text": "SHRINE BUFF",
		"short_label": "+15% Damage",
		"description": "Permanent +15% Damage across all weapons.",
		"accent_color": Color(1.0, 0.40, 0.30),
		"amount": 0.15,
	},
	"shrine_pickup_range": {
		"id": "shrine_pickup_range",
		"title": "Wide Vacuum",
		"category": "shrine",
		"badge_text": "SHRINE BUFF",
		"short_label": "+25% Pickup Range",
		"description": "Permanent +25% XP & Gold pickup magnet radius.",
		"accent_color": Color(0.38, 0.72, 1.0),
		"amount": 0.25,
	},
	"shrine_jump_power": {
		"id": "shrine_jump_power",
		"title": "Sky Leap",
		"category": "shrine",
		"badge_text": "SHRINE BUFF",
		"short_label": "+10% Jump Power",
		"description": "Permanent +10% Jump & Double-Jump height.",
		"accent_color": Color(1.0, 0.84, 0.30),
		"amount": 0.10,
	},
}


static func get_chest_cost(chests_opened: int) -> int:
	var n: int = maxi(chests_opened, 0)
	if n < CHEST_COSTS.size():
		return CHEST_COSTS[n]
	return roundi(float(CHEST_COSTS[CHEST_COSTS.size() - 1]) * pow(CHEST_LATE_GROWTH, float(n - (CHEST_COSTS.size() - 1))))


static func gold_per_kill(
	_elapsed_time: float,
	rng: RandomNumberGenerator = null,
	is_elite: bool = false,
	is_miniboss: bool = false
) -> int:
	if is_miniboss:
		return GOLD_DROP_MINIBOSS
	if is_elite:
		return GOLD_DROP_ELITE
	if rng != null:
		return rng.randi_range(GOLD_DROP_MIN, GOLD_DROP_MAX)
	return randi_range(GOLD_DROP_MIN, GOLD_DROP_MAX)


static func get_shrine_buff(buff_id: String) -> Dictionary:
	if SHRINE_BUFFS.has(buff_id):
		return SHRINE_BUFFS[buff_id]
	return {}


static func roll_shrine_choices(count: int = 3, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var pool: Array[String] = SHRINE_BUFF_IDS.duplicate()
	var results: Array[Dictionary] = []
	var target: int = mini(maxi(count, 0), pool.size())
	for _i: int in range(target):
		var idx: int = rng.randi_range(0, pool.size() - 1) if rng != null else randi_range(0, pool.size() - 1)
		var bid: String = pool[idx]
		pool.remove_at(idx)
		results.append(SHRINE_BUFFS[bid].duplicate())
	return results


static func roll_chest_buff(rng: RandomNumberGenerator = null) -> Dictionary:
	var idx: int = rng.randi_range(0, SHRINE_BUFF_IDS.size() - 1) if rng != null else randi_range(0, SHRINE_BUFF_IDS.size() - 1)
	var bid: String = SHRINE_BUFF_IDS[idx]
	return SHRINE_BUFFS[bid].duplicate()
