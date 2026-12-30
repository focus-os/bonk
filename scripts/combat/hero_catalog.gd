class_name HeroCatalog
extends RefCounted

const DEFAULT_HERO_ID: StringName = &"sir_oofie"

const CALCIUM_SPEED_THRESHOLD: float = 11.0
const CALCIUM_DMG_PER_UNIT_SPEED: float = 0.015
const MEGACHAD_FLEX_COOLDOWN: float = 10.0
const MEGACHAD_FLEX_RADIUS: float = 7.0
const MEGACHAD_FLEX_STUN_DURATION: float = 2.0
const AMOG_PLAGUE_RADIUS: float = 5.5
const AMOG_PLAGUE_BASE_DMG_MULT: float = 1.5
const AMOG_PLAGUE_SPREAD_RATIO: float = 0.5

static var _initialized: bool = false
static var _heroes: Dictionary = {} # StringName -> Dictionary
static var _hero_order: Array[StringName] = []
static var _default_unlocked: Array[StringName] = []


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_register_heroes()


static func get_default_hero_id() -> StringName:
	return DEFAULT_HERO_ID


static func get_hero(id: StringName) -> Dictionary:
	ensure_initialized()
	if _heroes.has(id):
		return _heroes[id] as Dictionary
	return {}


static func has_hero(id: StringName) -> bool:
	ensure_initialized()
	return _heroes.has(id)


static func get_all_hero_ids() -> Array[StringName]:
	ensure_initialized()
	return _hero_order


static func get_hero_count() -> int:
	ensure_initialized()
	return _hero_order.size()


static func get_unlocked_by_default_ids() -> Array[StringName]:
	ensure_initialized()
	return _default_unlocked


static func get_unlock_condition(id: StringName) -> Dictionary:
	ensure_initialized()
	if not _heroes.has(id):
		return {}
	var hero: Dictionary = _heroes[id] as Dictionary
	return {
		"unlocked_by_default": bool(hero.get("unlocked_by_default", false)),
		"quest_id": hero.get("unlock_quest_id", &"") as StringName,
		"stat_key": hero.get("unlock_stat_key", &"") as StringName,
		"target": int(hero.get("unlock_target", 0)),
		"label": String(hero.get("unlock_label", "Unlocked")),
	}


static func _reg_hero(data: Dictionary) -> void:
	var id: StringName = data["id"] as StringName
	_heroes[id] = data
	_hero_order.append(id)
	if bool(data.get("unlocked_by_default", false)):
		_default_unlocked.append(id)


static func _register_heroes() -> void:
	_reg_hero({
		"id": &"sir_oofie",
		"display_name": "Sir Oofie",
		"hud_badge": "OOF",
		"accent_color": Color(0.36, 0.66, 1.00),
		"starter_weapon": &"sword",
		"base_hp": 150.0,
		"base_shield": 15.0,
		"base_luck": 0.0,
		"armor_per_level": 0.01,
		"luck_per_level": 0.0,
		"crit_per_level": 0.0,
		"passive_id": &"iron_clad",
		"passive_title": "Iron Clad",
		"passive_desc": "+1% raw Armor per level",
		"unlocked_by_default": true,
		"unlock_quest_id": &"",
		"unlock_stat_key": &"",
		"unlock_target": 0,
		"unlock_label": "Unlocked at start",
	})

	_reg_hero({
		"id": &"fox",
		"display_name": "Fox",
		"hud_badge": "FOX",
		"accent_color": Color(1.00, 0.56, 0.18),
		"starter_weapon": &"firestaff",
		"base_hp": 100.0,
		"base_shield": 15.0,
		"base_luck": 0.15,
		"armor_per_level": 0.0,
		"luck_per_level": 0.015,
		"crit_per_level": 0.0,
		"passive_id": &"fortune",
		"passive_title": "Fortune",
		"passive_desc": "+15% Base Luck + +1.5% Luck per level",
		"unlocked_by_default": true,
		"unlock_quest_id": &"",
		"unlock_stat_key": &"",
		"unlock_target": 0,
		"unlock_label": "Unlocked at start",
	})

	_reg_hero({
		"id": &"calcium",
		"display_name": "Calcium",
		"hud_badge": "CAL",
		"accent_color": Color(0.84, 0.94, 0.98),
		"starter_weapon": &"bone",
		"base_hp": 100.0,
		"base_shield": 15.0,
		"base_luck": 0.0,
		"armor_per_level": 0.0,
		"luck_per_level": 0.0,
		"crit_per_level": 0.0,
		"speed_dmg_threshold": CALCIUM_SPEED_THRESHOLD,
		"speed_dmg_per_unit": CALCIUM_DMG_PER_UNIT_SPEED,
		"passive_id": &"speed_demon",
		"passive_title": "Speed Demon",
		"passive_desc": "+1.5% Damage per u/s above 11.0 u/s live speed",
		"unlocked_by_default": false,
		"unlock_quest_id": &"unlock_calcium",
		"unlock_stat_key": &"skeleton_kills",
		"unlock_target": 1000,
		"unlock_label": "1,000 lifetime Skeleton kills",
	})

	_reg_hero({
		"id": &"cl4nk",
		"display_name": "CL4NK",
		"hud_badge": "CL4",
		"accent_color": Color(0.26, 0.88, 0.82),
		"starter_weapon": &"revolver",
		"base_hp": 40.0,
		"base_shield": 50.0,
		"base_luck": 0.0,
		"armor_per_level": 0.0,
		"luck_per_level": 0.0,
		"crit_per_level": 0.01,
		"passive_id": &"precision_core",
		"passive_title": "Precision Core",
		"passive_desc": "+1% Crit Chance per level",
		"unlocked_by_default": false,
		"unlock_quest_id": &"unlock_cl4nk",
		"unlock_stat_key": &"stage1_clears",
		"unlock_target": 1,
		"unlock_label": "Clear Forest Stage 1 once",
	})

	_reg_hero({
		"id": &"megachad",
		"display_name": "Megachad",
		"hud_badge": "MGC",
		"accent_color": Color(1.00, 0.78, 0.24),
		"starter_weapon": &"aura",
		"base_hp": 110.0,
		"base_shield": 15.0,
		"base_luck": 0.0,
		"armor_per_level": 0.0,
		"luck_per_level": 0.0,
		"crit_per_level": 0.0,
		"flex_cooldown": MEGACHAD_FLEX_COOLDOWN,
		"flex_radius": MEGACHAD_FLEX_RADIUS,
		"flex_stun_duration": MEGACHAD_FLEX_STUN_DURATION,
		"passive_id": &"flex",
		"passive_title": "Flex",
		"passive_desc": "Every 10s, next hit blocked + 7.0m radial 2.0s Stun",
		"unlocked_by_default": false,
		"unlock_quest_id": &"unlock_megachad",
		"unlock_stat_key": &"max_damage_tome_level",
		"unlock_target": 7,
		"unlock_label": "Reach Damage Tome Lv 7 in a run",
	})

	_reg_hero({
		"id": &"amog",
		"display_name": "Amog",
		"hud_badge": "AMG",
		"accent_color": Color(0.46, 0.96, 0.28),
		"starter_weapon": &"poison_flask",
		"base_hp": 100.0,
		"base_shield": 15.0,
		"base_luck": 0.0,
		"armor_per_level": 0.0,
		"luck_per_level": 0.0,
		"crit_per_level": 0.0,
		"plague_radius": AMOG_PLAGUE_RADIUS,
		"plague_base_dmg_mult": AMOG_PLAGUE_BASE_DMG_MULT,
		"plague_spread_ratio": AMOG_PLAGUE_SPREAD_RATIO,
		"passive_id": &"plague",
		"passive_title": "Plague",
		"passive_desc": "Poisoned deaths explode in 5.5m for 1.5x base dmg + spread half stacks",
		"unlocked_by_default": false,
		"unlock_quest_id": &"unlock_amog",
		"unlock_stat_key": &"poison_procs",
		"unlock_target": 10000,
		"unlock_label": "10,000 lifetime Poison procs",
	})
