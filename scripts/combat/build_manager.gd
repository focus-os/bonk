class_name BuildManager
extends RefCounted

signal build_changed()

const BLP_COSTS: Array[int] = [0, 5, 25, 50, 85, 140, 235]
const GOLDEN_SHRINE_CHANCE: float = 0.05
const SUSTAIN_HP_LOSS_THRESHOLD: float = 0.35

const ASCENSION_WEAPON_LVL_REQ: int = 15
const ASCENSION_TOME_LVL_REQ: int = 5
const WEAPON_ASCENSIONS: Dictionary = {
	&"sword": {
		"tome": &"precision",
		"title": "Dexecutioner Ascended",
		"desc": "Wide piercing slash + 3% Execute (2% Max HP vs Bosses)",
	},
	&"aura": {
		"tome": &"size",
		"title": "Singularity",
		"desc": "Periodic 2.5s gravity vortex pulls enemies inward",
	},
	&"flamewalker": {
		"tome": &"agility",
		"title": "Solar Surf",
		"desc": "+40% trail width at >30 u/s + 3s Burn ignition",
	},
	&"poison_flask": {
		"tome": &"duration",
		"title": "Plague Miasma",
		"desc": "Poisoned deaths detonate & spread Poison stacks",
	},
	&"aegis": {
		"tome": &"thorns",
		"title": "Bulwark Nova",
		"desc": "Aegis blocks emit 360° 2x-Thorns shockwave & restore 15% Max Shield",
	},
	&"revolver": {
		"tome": &"quantity",
		"title": "Ricochet Storm",
		"desc": "Every 4th volley fires a piercing double-bounce fan",
	},
}

const SHRINE_STAT_POOL: Array[int] = [
	BuildTypes.StatId.MAX_HP,
	BuildTypes.StatId.HP_REGEN,
	BuildTypes.StatId.SHIELD,
	BuildTypes.StatId.ARMOR,
	BuildTypes.StatId.EVASION,
	BuildTypes.StatId.LIFESTEAL,
	BuildTypes.StatId.DAMAGE,
	BuildTypes.StatId.CRIT_CHANCE,
	BuildTypes.StatId.CRIT_DMG,
	BuildTypes.StatId.ATTACK_SPEED,
	BuildTypes.StatId.SIZE,
	BuildTypes.StatId.DURATION,
	BuildTypes.StatId.KNOCKBACK,
	BuildTypes.StatId.MOVE_SPEED,
	BuildTypes.StatId.LUCK,
	BuildTypes.StatId.PICKUP_RANGE,
	BuildTypes.StatId.XP_GAIN,
	BuildTypes.StatId.GOLD_GAIN,
	BuildTypes.StatId.ELITE_DMG,
	BuildTypes.StatId.THORNS,
]

var max_weapon_slots: int = 4
var max_tome_slots: int = 4

var _meta: MetaProgression = null
var _selected_hero_id: StringName = HeroCatalog.DEFAULT_HERO_ID
var _free_refreshes: int = 0
var _free_skips: int = 0
var _free_banishes: int = 0

var stats: PlayerStatsCache = PlayerStatsCache.new()
var _item_bus: ItemTriggerBus = ItemTriggerBus.new()
var _item_counts: PackedInt32Array = PackedInt32Array()
var weapon_order: Array[StringName] = []
var weapons: Dictionary = {} # StringName -> Dictionary (runtime state)
var tome_order: Array[StringName] = []
var tomes: Dictionary = {}   # StringName -> Dictionary {id, level, accum_value, stat_id, mod_type}

var _bonus_mods: Array[Dictionary] = [] # Shrine / Chest permanent stat mods
var _banished_ids: Dictionary = {}      # StringName -> true
var _current_offers: Array[Dictionary] = []
var _last_hand_ids: Dictionary = {}     # StringName -> true
var _last_hand_all_common: bool = false

var _chests_opened: int = 0
var _enemies_killed: int = 0
var _dyn_speed_bucket: int = 0
var _dyn_calcium_speed_bucket: int = 0
var _dyn_airborne: bool = false
var _dyn_poisoned_count: int = 0
var _dyn_wax_rail_active: bool = false
var _dyn_phantom_active: bool = false
var _phantom_next_hit_mult: float = 1.0

var _refresh_uses: int = 0
var _banish_uses: int = 0
var _skip_uses: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

const GOLDEN_MOAI_CHANCE: float = 0.08
const TURBO_SKATES_BASE_SPEED: float = 10.5
const TURBO_SKATES_FULL_SPAN: float = 18.0
const DEMONIC_SOUL_STACK_CAP_PER_COPY: int = 1000


func _init() -> void:
	BuildCatalog.ensure_initialized()
	HeroCatalog.ensure_initialized()
	_item_counts.resize(ItemTriggerBus.ITEM_COUNT)
	_item_counts.fill(0)
	_rng.randomize()
	reset_run()


func configure_meta(meta: MetaProgression) -> void:
	_meta = meta
	_apply_meta_config()


func _apply_meta_config() -> void:
	if _meta != null:
		max_weapon_slots = _meta.get_max_weapon_slots()
		max_tome_slots = _meta.get_max_tome_slots()
		_free_refreshes = _meta.get_free_refresh_count()
		_free_skips = _meta.get_free_skip_count()
		_free_banishes = _meta.get_free_banish_count()
		if HeroCatalog.has_hero(_meta.selected_hero) and _meta.is_hero_unlocked(_meta.selected_hero):
			_selected_hero_id = _meta.selected_hero
		else:
			_selected_hero_id = HeroCatalog.DEFAULT_HERO_ID
	else:
		max_weapon_slots = 4
		max_tome_slots = 4
		_free_refreshes = 0
		_free_skips = 0
		_free_banishes = 0
		if not HeroCatalog.has_hero(_selected_hero_id):
			_selected_hero_id = HeroCatalog.DEFAULT_HERO_ID


func get_meta_progression() -> MetaProgression:
	return _meta


func set_selected_hero(hero_id: StringName) -> bool:
	if not HeroCatalog.has_hero(hero_id):
		return false
	if _meta != null and not _meta.is_hero_unlocked(hero_id):
		return false
	_selected_hero_id = hero_id
	if _meta != null:
		_meta.select_hero(hero_id)
	return true


func get_selected_hero_id() -> StringName:
	return _selected_hero_id


func get_selected_hero() -> Dictionary:
	return HeroCatalog.get_hero(_selected_hero_id)


func get_free_refreshes_remaining() -> int:
	return maxi(_free_refreshes - _refresh_uses, 0)


func get_free_skips_remaining() -> int:
	return maxi(_free_skips - _skip_uses, 0)


func get_free_banishes_remaining() -> int:
	return maxi(_free_banishes - _banish_uses, 0)


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value
	_item_bus.set_seed(seed_value)


func get_item_bus() -> ItemTriggerBus:
	return _item_bus


func reset_run() -> void:
	if _meta != null:
		_apply_meta_config()
	weapon_order.clear()
	weapons.clear()
	tome_order.clear()
	tomes.clear()
	_bonus_mods.clear()
	_banished_ids.clear()
	_current_offers.clear()
	_last_hand_ids.clear()
	_last_hand_all_common = false
	_item_counts.fill(0)
	_item_bus.reset()
	_chests_opened = 0
	_enemies_killed = 0
	_dyn_speed_bucket = 0
	_dyn_calcium_speed_bucket = 0
	_dyn_airborne = false
	_dyn_poisoned_count = 0
	_dyn_wax_rail_active = false
	_dyn_phantom_active = false
	_phantom_next_hit_mult = 1.0
	_refresh_uses = 0
	_banish_uses = 0
	_skip_uses = 0

	stats.reset_to_defaults()
	var hero: Dictionary = HeroCatalog.get_hero(_selected_hero_id)
	var starter_weapon: StringName = &"sword"
	if not hero.is_empty():
		stats.apply_hero_base_stats(
			float(hero.get("base_hp", 100.0)),
			float(hero.get("base_shield", 15.0)),
			float(hero.get("base_luck", 0.0))
		)
		starter_weapon = hero.get("starter_weapon", &"sword") as StringName
	_equip_weapon(starter_weapon)
	sync_stats()
	build_changed.emit()


func has_weapon(id: StringName) -> bool:
	return weapons.has(id)


func has_tome(id: StringName) -> bool:
	return tomes.has(id)


func get_weapon_state(id: StringName) -> Dictionary:
	return weapons.get(id, {})


func get_tome_level(id: StringName) -> int:
	if not tomes.has(id):
		return 0
	return int((tomes[id] as Dictionary)["level"])


func is_weapon_ascended(weapon_id: StringName) -> bool:
	if not weapons.has(weapon_id):
		return false
	return bool((weapons[weapon_id] as Dictionary).get("ascended", false))


func get_eligible_ascension_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for wid: StringName in weapon_order:
		if not WEAPON_ASCENSIONS.has(wid):
			continue
		var st: Dictionary = weapons[wid]
		if bool(st.get("ascended", false)):
			continue
		if int(st["level"]) < ASCENSION_WEAPON_LVL_REQ:
			continue
		var cfg: Dictionary = WEAPON_ASCENSIONS[wid]
		var req_tome: StringName = cfg["tome"]
		if get_tome_level(req_tome) < ASCENSION_TOME_LVL_REQ:
			continue
		out.append(wid)
	return out


func _get_blp_cost(uses: int, free_count: int) -> int:
	if uses < free_count:
		return 0
	var paid_idx: int = (uses - free_count + 1) if free_count > 0 else uses
	return BLP_COSTS[mini(maxi(paid_idx, 0), BLP_COSTS.size() - 1)]


func get_refresh_cost() -> int:
	return _get_blp_cost(_refresh_uses, _free_refreshes)


func get_banish_cost() -> int:
	return _get_blp_cost(_banish_uses, _free_banishes)


func get_skip_cost() -> int:
	return _get_blp_cost(_skip_uses, _free_skips)


func get_current_offers() -> Array[Dictionary]:
	return _current_offers


func is_banished(id: StringName) -> bool:
	return _banished_ids.has(id)


func _equip_weapon(id: StringName) -> Dictionary:
	if weapons.has(id):
		return weapons[id]
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null:
		return {}
	var state := {
		"id": id,
		"level": 1,
		"bonus_damage": 0.0,
		"size_mult": 1.0,
		"extra_proj": 0,
		"extra_bounces": 0,
		"extra_crit": 0.0,
		"extra_crit_dmg": 0.0,
		"speed_mult": 1.0,
		"dur_mult": 1.0,
		"dur_bonus_sec": 0.0,
		"kb_mult": 1.0,
		"cooldown_timer": 0.0,
		"stride_accum": 0.0,
		"swing_phase": 0.0,
		"ascended": false,
		"volley_count": 0,
	}
	weapons[id] = state
	weapon_order.append(id)
	return state


func _equip_tome(id: StringName, initial_value: float) -> Dictionary:
	var tdata: TomeData = BuildCatalog.get_tome(id)
	if tdata == null:
		return {}
	if tomes.has(id):
		var st: Dictionary = tomes[id]
		st["level"] = mini(int(st["level"]) + 1, tdata.max_level)
		st["accum_value"] = float(st["accum_value"]) + initial_value
		return st
	var state := {
		"id": id,
		"level": 1,
		"accum_value": initial_value,
		"stat_id": tdata.stat_id,
		"mod_type": tdata.mod_type,
	}
	tomes[id] = state
	tome_order.append(id)
	return state


func add_item(item_id: int, count: int = 1) -> int:
	if item_id < 0 or item_id >= ItemTriggerBus.ITEM_COUNT or count <= 0:
		return 0
	var data: ItemData = BuildCatalog.get_item(item_id)
	var prev: int = _item_counts[item_id]
	var next: int = prev + count
	if data != null and data.stack_cap > 0:
		next = mini(next, data.stack_cap)
	if next == prev:
		return prev
	_item_counts[item_id] = next
	_item_bus.set_item_count(item_id, next)
	sync_stats()
	build_changed.emit()
	return next


func remove_item(item_id: int, count: int = 1) -> int:
	if item_id < 0 or item_id >= ItemTriggerBus.ITEM_COUNT or count <= 0:
		return 0
	var prev: int = _item_counts[item_id]
	var next: int = maxi(prev - count, 0)
	if next == prev:
		return prev
	_item_counts[item_id] = next
	_item_bus.set_item_count(item_id, next)
	sync_stats()
	build_changed.emit()
	return next


func get_item_count(item_id: int) -> int:
	if item_id < 0 or item_id >= ItemTriggerBus.ITEM_COUNT:
		return 0
	return _item_counts[item_id]


func get_owned_items_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in range(ItemTriggerBus.ITEM_COUNT):
		var c: int = _item_counts[id]
		if c <= 0:
			continue
		var data: ItemData = BuildCatalog.get_item(id)
		if data == null:
			continue
		out.append({
			"id": data.id,
			"item_key": data.item_key,
			"display_name": String(data.display_name),
			"short_tag": data.short_tag,
			"description": data.description,
			"rarity": int(data.rarity),
			"rarity_name": BuildTypes.get_rarity_name(int(data.rarity)),
			"rarity_color": BuildTypes.get_rarity_color(int(data.rarity)),
			"hook": int(data.hook),
			"count": c,
		})
	return out


func get_key_free_chest_chance() -> float:
	var n: int = _item_counts[ItemTriggerBus.ITEM_KEY]
	if n <= 0:
		return 0.0
	var fn: float = float(n)
	return (0.10 * fn) / (0.10 * fn + 1.0)


func get_wrench_multipliers() -> Dictionary:
	var n: int = _item_counts[ItemTriggerBus.ITEM_WRENCH]
	var fn: float = float(n)
	return {
		"charge_speed_mult": 1.0 + 0.04 * fn,
		"reward_mult": 1.0 + 0.075 * fn,
	}


func record_chest_opened() -> void:
	_chests_opened += 1
	if _item_counts[ItemTriggerBus.ITEM_CREDIT_CARD_RED] > 0:
		sync_stats()
		build_changed.emit()


func record_enemy_kill() -> void:
	_enemies_killed += 1
	var ds_n: int = _item_counts[ItemTriggerBus.ITEM_DEMONIC_SOUL]
	if ds_n > 0 and _enemies_killed <= DEMONIC_SOUL_STACK_CAP_PER_COPY * ds_n:
		sync_stats()


func activate_phantom_shroud(dmg_mult: float) -> void:
	_phantom_next_hit_mult = maxf(_phantom_next_hit_mult, dmg_mult)
	if not _dyn_phantom_active:
		_dyn_phantom_active = true
		sync_stats()


func get_phantom_next_hit_mult() -> float:
	return _phantom_next_hit_mult


func consume_phantom_next_hit() -> float:
	var m: float = _phantom_next_hit_mult
	_phantom_next_hit_mult = 1.0
	return m


func update_dynamic_combat_state(
	horiz_speed: float,
	is_airborne: bool,
	poisoned_count: int,
	wax_rail_timer: float,
	phantom_buff_timer: float
) -> void:
	var dirty: bool = false

	if _item_counts[ItemTriggerBus.ITEM_TURBO_SKATES] > 0:
		var t_spd: float = clampf((horiz_speed - TURBO_SKATES_BASE_SPEED) / TURBO_SKATES_FULL_SPAN, 0.0, 1.0)
		var bucket: int = int(roundf(t_spd * 20.0))
		if bucket != _dyn_speed_bucket:
			_dyn_speed_bucket = bucket
			dirty = true
	elif _dyn_speed_bucket != 0:
		_dyn_speed_bucket = 0
		dirty = true

	if _selected_hero_id == &"calcium":
		var cal_excess: float = maxf(horiz_speed - HeroCatalog.CALCIUM_SPEED_THRESHOLD, 0.0)
		var cal_bucket: int = int(floorf(cal_excess * 10.0))
		if cal_bucket != _dyn_calcium_speed_bucket:
			_dyn_calcium_speed_bucket = cal_bucket
			dirty = true
	elif _dyn_calcium_speed_bucket != 0:
		_dyn_calcium_speed_bucket = 0
		dirty = true

	var air_state: bool = is_airborne if _item_counts[ItemTriggerBus.ITEM_SCARF] > 0 else false
	if air_state != _dyn_airborne:
		_dyn_airborne = air_state
		dirty = true

	var psn_state: int = maxi(poisoned_count, 0) if _item_counts[ItemTriggerBus.ITEM_GAS_MASK] > 0 else 0
	if psn_state != _dyn_poisoned_count:
		_dyn_poisoned_count = psn_state
		dirty = true

	var wax_state: bool = (wax_rail_timer > 0.0) if _item_counts[ItemTriggerBus.ITEM_WAX_RAIL] > 0 else false
	if wax_state != _dyn_wax_rail_active:
		_dyn_wax_rail_active = wax_state
		dirty = true

	var ph_state: bool = (phantom_buff_timer > 0.0) if _item_counts[ItemTriggerBus.ITEM_PHANTOM_SHROUD] > 0 else false
	if ph_state != _dyn_phantom_active:
		_dyn_phantom_active = ph_state
		if not ph_state:
			_phantom_next_hit_mult = 1.0
		dirty = true

	if dirty:
		sync_stats()


func _apply_item_static_and_dynamic_mods() -> void:
	var s := BuildTypes.StatId
	var m := BuildTypes.ModType
	var c: PackedInt32Array = _item_counts

	if c[0] > 0: stats.add_modifier(s.DAMAGE, m.FLAT, 0.10 * float(c[0]))             # Gym Sauce
	if c[1] > 0: stats.add_modifier(s.ATTACK_SPEED, m.ADDITION, 0.08 * float(c[1]))   # Battery
	if c[2] > 0: stats.add_modifier(s.CRIT_CHANCE, m.FLAT, 0.10 * float(c[2]))        # Forbidden Juice
	if c[3] > 0: stats.add_modifier(s.MAX_HP, m.FLAT, 25.0 * float(c[3]))             # Oats
	if c[4] > 0: stats.add_modifier(s.HP_REGEN, m.FLAT, 45.0 * float(c[4]))           # Medkit
	if c[5] > 0: stats.add_modifier(s.EVASION, m.FLAT, 0.15 * float(c[5]))            # Slippery Ring
	if c[6] > 0: stats.add_modifier(s.MOVE_SPEED, m.ADDITION, 0.15 * float(c[6]))     # Turbo Socks
	if c[7] > 0: stats.add_modifier(s.LUCK, m.FLAT, 0.10 * float(c[7]))               # Clover
	if c[8] > 0: stats.add_modifier(s.XP_GAIN, m.ADDITION, 0.08 * float(c[8]))        # Time Bracelet
	if c[11] > 0: stats.add_modifier(s.PROJ_COUNT, m.FLAT, 1.0 * float(c[11]))        # Backpack
	if c[12] > 0 and _chests_opened > 0:
		stats.add_modifier(s.DAMAGE, m.ADDITION, 0.025 * float(_chests_opened) * float(c[12])) # Credit Card (Red)
	if c[13] > 0: stats.add_modifier(s.ARMOR, m.FLAT, 0.10 * float(c[13]))            # Spiky Shield (armor part)
	if c[14] > 0: stats.add_modifier(s.MAX_HP, m.FLAT, 10.0 * float(c[14]))           # Beefy Ring (HP part)

	# Secondary passive stat bonuses on hooked items
	if c[27] > 0: stats.add_modifier(s.CRIT_CHANCE, m.FLAT, 0.01 * float(c[27]))      # Demon Blade
	if c[28] > 0: stats.add_modifier(s.CRIT_CHANCE, m.FLAT, 0.02 * float(c[28]))      # Grandma's Secret Tonic
	if c[29] > 0: stats.add_modifier(s.CRIT_CHANCE, m.FLAT, 0.15 * float(c[29]))      # Giant Fork
	if c[32] > 0 and _enemies_killed > 0:
		var ds_stacks: int = mini(_enemies_killed, DEMONIC_SOUL_STACK_CAP_PER_COPY * c[32])
		stats.add_modifier(s.DAMAGE, m.ADDITION, 0.001 * float(ds_stacks))            # Demonic Soul
	if c[34] > 0:
		stats.add_modifier(s.EXTRA_JUMPS, m.FLAT, 1.0 * float(c[34]))                 # Feathers
		stats.add_modifier(s.JUMP_HEIGHT, m.ADDITION, 0.15 * float(c[34]))
	if c[36] > 0 and _dyn_wax_rail_active:
		stats.add_modifier(s.ARMOR, m.FLAT, 0.25 * float(c[36]))                      # Wax Rail
		stats.add_modifier(s.CRIT_CHANCE, m.FLAT, 0.12 * float(c[36]))
	if c[37] > 0 and _dyn_speed_bucket > 0:
		var spd_frac: float = float(_dyn_speed_bucket) * 0.05
		stats.add_modifier(s.ATTACK_SPEED, m.ADDITION, 0.40 * spd_frac * float(c[37])) # Turbo Skates
	if c[38] > 0 and _dyn_airborne:
		stats.add_modifier(s.DAMAGE, m.ADDITION, 0.50 * float(c[38]))                 # Scarf
	if c[41] > 0:
		stats.add_modifier(s.EVASION, m.FLAT, 0.05 * float(c[41]))                    # Phantom Shroud
		if _dyn_phantom_active:
			stats.add_modifier(s.MOVE_SPEED, m.ADDITION, 0.35)
	if c[42] > 0: stats.add_modifier(s.THORNS, m.FLAT, 20.0 * float(c[42]))           # Quin's Mask
	if c[43] > 0 and _dyn_poisoned_count > 0:
		var gm_n: float = float(c[43])
		var raw_bonus: float = 0.005 * float(_dyn_poisoned_count)
		stats.add_modifier(s.ARMOR, m.FLAT, minf(0.40 * gm_n, raw_bonus))             # Gas Mask
		stats.add_modifier(s.OVERHEAL, m.FLAT, minf(0.25 * gm_n, raw_bonus))
	if c[44] > 0:
		var hb_n: float = float(c[44])
		stats.add_modifier(s.MAX_HP, m.FLAT, 100.0 * hb_n)                            # Holy Book
		stats.add_modifier(s.HP_REGEN, m.FLAT, 50.0 * hb_n)
		stats.add_modifier(s.OVERHEAL, m.FLAT, 0.25 * hb_n)


func sync_stats() -> void:
	stats.clear_modifiers()
	for tid: StringName in tome_order:
		var st: Dictionary = tomes[tid]
		stats.add_modifier(int(st["stat_id"]), int(st["mod_type"]), float(st["accum_value"]))
	for mod: Dictionary in _bonus_mods:
		stats.add_modifier(int(mod["stat_id"]), int(mod["mod_type"]), float(mod["value"]))
	if _meta != null:
		var diff_bonus: float = _meta.get_challenge_difficulty_bonus()
		if diff_bonus > 0.0:
			stats.add_modifier(BuildTypes.StatId.DIFFICULTY, BuildTypes.ModType.FLAT, diff_bonus)
	var hero: Dictionary = HeroCatalog.get_hero(_selected_hero_id)
	if not hero.is_empty():
		var lvl: float = float(stats.player_level)
		var armor_per_lvl: float = float(hero.get("armor_per_level", 0.0))
		if armor_per_lvl > 0.0:
			stats.add_modifier(BuildTypes.StatId.ARMOR, BuildTypes.ModType.FLAT, armor_per_lvl * lvl)
		var luck_per_lvl: float = float(hero.get("luck_per_level", 0.0))
		if luck_per_lvl > 0.0:
			stats.add_modifier(BuildTypes.StatId.LUCK, BuildTypes.ModType.FLAT, luck_per_lvl * lvl)
		var crit_per_lvl: float = float(hero.get("crit_per_level", 0.0))
		if crit_per_lvl > 0.0:
			stats.add_modifier(BuildTypes.StatId.CRIT_CHANCE, BuildTypes.ModType.FLAT, crit_per_lvl * lvl)
		if _selected_hero_id == &"calcium" and _dyn_calcium_speed_bucket > 0:
			var spd_excess: float = float(_dyn_calcium_speed_bucket) * 0.1
			var dmg_per_spd: float = float(hero.get("speed_dmg_per_unit", HeroCatalog.CALCIUM_DMG_PER_UNIT_SPEED))
			stats.add_modifier(BuildTypes.StatId.DAMAGE, BuildTypes.ModType.ADDITION, dmg_per_spd * spd_excess)
	_apply_item_static_and_dynamic_mods()
	stats.recompute_if_dirty()

	# Pass 2: derived cross-stat items (Spiky Shield Thorns & Beefy Ring Damage).
	var pass2_dirty: bool = false
	var spiky_n: int = _item_counts[ItemTriggerBus.ITEM_SPIKY_SHIELD]
	if spiky_n > 0:
		var raw_a: float = maxf(stats.get_stat(BuildTypes.StatId.ARMOR), 0.0)
		if raw_a > 0.0:
			stats.add_modifier(BuildTypes.StatId.THORNS, BuildTypes.ModType.FLAT, 200.0 * raw_a * float(spiky_n))
			pass2_dirty = true
	var beefy_n: int = _item_counts[ItemTriggerBus.ITEM_BEEFY_RING]
	if beefy_n > 0:
		var pool_hp: float = maxf(stats.get_stat(BuildTypes.StatId.MAX_HP) + stats.get_stat(BuildTypes.StatId.SHIELD), 0.0)
		if pool_hp > 0.0:
			stats.add_modifier(BuildTypes.StatId.DAMAGE, BuildTypes.ModType.ADDITION, 0.002 * pool_hp * float(beefy_n))
			pass2_dirty = true
	if pass2_dirty:
		stats.recompute_if_dirty()


func add_permanent_stat_mod(stat_id: int, mod_type: int, value: float) -> void:
	_bonus_mods.append({
		"stat_id": stat_id,
		"mod_type": mod_type,
		"value": value,
	})
	sync_stats()
	build_changed.emit()


func set_player_level(level: int) -> void:
	var prev_level: int = stats.player_level
	stats.set_level(level)
	if stats.player_level != prev_level:
		sync_stats()


func get_weapon_effective_damage(id: StringName) -> float:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 0.0
	var st: Dictionary = weapons[id]
	return wdata.base_damage + float(st["bonus_damage"])


func get_weapon_effective_cooldown(id: StringName) -> float:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null:
		return 1.0
	var atk_spd: float = maxf(stats.get_stat(BuildTypes.StatId.ATTACK_SPEED), 0.1)
	return maxf(wdata.base_cooldown / atk_spd, 0.05)


func get_weapon_effective_size(id: StringName) -> float:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 1.0
	var st: Dictionary = weapons[id]
	return wdata.base_size * float(st["size_mult"]) * maxf(stats.get_stat(BuildTypes.StatId.SIZE), 0.1)


func get_weapon_effective_proj_count(id: StringName) -> int:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 1
	var st: Dictionary = weapons[id]
	var global_proj: int = int(floor(maxf(stats.get_stat(BuildTypes.StatId.PROJ_COUNT), 0.0)))
	return maxi(1, wdata.base_proj_count + int(st["extra_proj"]) + global_proj)


func get_weapon_effective_bounces(id: StringName) -> int:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 0
	var st: Dictionary = weapons[id]
	var global_bounces: int = int(floor(maxf(stats.get_stat(BuildTypes.StatId.PROJ_BOUNCE), 0.0)))
	return maxi(0, wdata.base_bounces + int(st["extra_bounces"]) + global_bounces)


func get_weapon_effective_duration(id: StringName) -> float:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 1.0
	var st: Dictionary = weapons[id]
	return (wdata.base_duration + float(st["dur_bonus_sec"])) * float(st["dur_mult"]) * maxf(stats.get_stat(BuildTypes.StatId.DURATION), 0.1)


func get_weapon_effective_proj_speed(id: StringName) -> float:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 1.0
	var st: Dictionary = weapons[id]
	return wdata.base_proj_speed * float(st["speed_mult"]) * maxf(1.0 + stats.get_stat(BuildTypes.StatId.PROJ_SPEED), 0.1)


func get_weapon_effective_knockback(id: StringName) -> float:
	var wdata: WeaponData = BuildCatalog.get_weapon(id)
	if wdata == null or not weapons.has(id):
		return 0.0
	var st: Dictionary = weapons[id]
	return wdata.base_knockback * float(st["kb_mult"]) * maxf(stats.get_stat(BuildTypes.StatId.KNOCKBACK), 0.0)


func _collect_eligible_candidates(exclude_ids: Dictionary, sustain_only: bool = false) -> Array[Dictionary]:
	var cands: Array[Dictionary] = []
	var can_add_weapon: bool = weapon_order.size() < max_weapon_slots
	var can_add_tome: bool = tome_order.size() < max_tome_slots

	for wid: StringName in BuildCatalog.get_all_weapon_ids():
		if _banished_ids.has(wid) or exclude_ids.has(wid):
			continue
		if sustain_only and not BuildCatalog.SUSTAIN_WEAPON_IDS.has(wid):
			continue
		var is_owned: bool = weapons.has(wid)
		if (not is_owned) and (not can_add_weapon):
			continue
		if _meta != null and (not is_owned) and (not _meta.is_weapon_enabled(wid)):
			continue
		var wdata: WeaponData = BuildCatalog.get_weapon(wid)
		if is_owned and int((weapons[wid] as Dictionary)["level"]) >= wdata.max_level:
			continue
		cands.append({"kind": "weapon", "id": wid, "is_new": not is_owned})

	for tid: StringName in BuildCatalog.get_all_tome_ids():
		if _banished_ids.has(tid) or exclude_ids.has(tid):
			continue
		if sustain_only and not BuildCatalog.SUSTAIN_TOME_IDS.has(tid):
			continue
		var is_owned: bool = tomes.has(tid)
		if (not is_owned) and (not can_add_tome):
			continue
		if _meta != null:
			if not _meta.is_tome_unlocked(tid):
				continue
			if (not is_owned) and (not _meta.is_tome_enabled(tid)):
				continue
		var tdata: TomeData = BuildCatalog.get_tome(tid)
		if is_owned and int((tomes[tid] as Dictionary)["level"]) >= tdata.max_level:
			continue
		cands.append({"kind": "tome", "id": tid, "is_new": not is_owned})

	return cands


func _round2(v: float) -> float:
	return round(v * 100.0) * 0.01


func _build_weapon_offer(wid: StringName, rarity: int, is_new: bool) -> Dictionary:
	var wdata: WeaponData = BuildCatalog.get_weapon(wid)
	var cur_lvl: int = int((weapons[wid] as Dictionary)["level"]) if weapons.has(wid) else 0
	var rmult: float = BuildTypes.get_rarity_mult(rarity)
	var stat_rolls: Array[Dictionary] = []

	if not is_new:
		var pool_len: int = wdata.upgrade_stats.size()
		var roll_count: int = 2
		if rarity == BuildTypes.Rarity.COMMON:
			roll_count = 1 if _rng.randf() < 0.5 else 2
		roll_count = mini(roll_count, pool_len)

		var indices: Array[int] = []
		for i: int in range(pool_len):
			indices.append(i)
		for _k: int in range(roll_count):
			var pick: int = _rng.randi_range(0, indices.size() - 1)
			var si: int = indices[pick]
			indices.remove_at(pick)
			var stat_id: int = wdata.upgrade_stats[si]
			var base_val: float = wdata.upgrade_common_values[si]
			var val: float = base_val * rmult
			if BuildTypes.is_integer_stat(stat_id):
				val = float(maxi(1, roundi(val)))
			else:
				val = _round2(val)
			stat_rolls.append({
				"stat_id": stat_id,
				"value": val,
				"is_flat_sec": (stat_id == BuildTypes.StatId.DURATION and (wid == &"frostwalker" or wid == &"poison_flask" or wid == &"dragons_breath")),
			})

	return {
		"kind": "weapon",
		"id": wid,
		"title": wdata.display_name,
		"is_new": is_new,
		"next_level": cur_lvl + 1,
		"rarity": rarity,
		"rarity_name": BuildTypes.get_rarity_name(rarity),
		"rarity_color": BuildTypes.get_rarity_color(rarity),
		"accent_color": wdata.color,
		"rolls": stat_rolls,
		"archetype": wdata.archetype,
	}


func _build_tome_offer(tid: StringName, rarity: int, is_new: bool) -> Dictionary:
	var tdata: TomeData = BuildCatalog.get_tome(tid)
	var cur_lvl: int = int((tomes[tid] as Dictionary)["level"]) if tomes.has(tid) else 0
	var rmult: float = BuildTypes.get_rarity_mult(rarity)
	var val: float = tdata.per_level_common * rmult
	if BuildTypes.is_integer_stat(tdata.stat_id):
		val = float(maxi(1, roundi(val)))
	else:
		val = _round2(val)
	return {
		"kind": "tome",
		"id": tid,
		"title": "%s Tome" % tdata.display_name,
		"is_new": is_new,
		"next_level": cur_lvl + 1,
		"rarity": rarity,
		"rarity_name": BuildTypes.get_rarity_name(rarity),
		"rarity_color": BuildTypes.get_rarity_color(rarity),
		"accent_color": tdata.color,
		"stat_id": tdata.stat_id,
		"mod_type": tdata.mod_type,
		"value": val,
	}


func _build_offer_from_cand(cand: Dictionary, forced_rarity: int = -1) -> Dictionary:
	var luck_pct: float = stats.get_luck_pct()
	var rarity: int = forced_rarity if forced_rarity >= 0 else BuildCatalog.roll_rarity(luck_pct, false, _rng)
	var kind: String = str(cand["kind"])
	var id: StringName = cand["id"]
	var is_new: bool = bool(cand["is_new"])
	if kind == "weapon":
		return _build_weapon_offer(id, rarity, is_new)
	return _build_tome_offer(id, rarity, is_new)


func _build_ascension_offer(wid: StringName) -> Dictionary:
	var wdata: WeaponData = BuildCatalog.get_weapon(wid)
	var cfg: Dictionary = WEAPON_ASCENSIONS[wid]
	var cur_lvl: int = int((weapons[wid] as Dictionary)["level"])
	return {
		"kind": "weapon",
		"id": wid,
		"title": "★ %s" % str(cfg["title"]),
		"is_new": false,
		"is_ascension": true,
		"ascension_title": str(cfg["title"]),
		"ascension_desc": str(cfg["desc"]),
		"paired_tome": cfg["tome"],
		"next_level": cur_lvl + 1,
		"rarity": BuildTypes.Rarity.LEGENDARY,
		"rarity_name": BuildTypes.get_rarity_name(BuildTypes.Rarity.LEGENDARY),
		"rarity_color": BuildTypes.get_rarity_color(BuildTypes.Rarity.LEGENDARY),
		"accent_color": Color(1.0, 0.84, 0.22, 1.0),
		"rolls": [],
		"archetype": wdata.archetype if wdata != null else BuildTypes.Archetype.MELEE_ARC,
	}


func _deal_hand(recent_hp_loss_frac: float, exclude_ids: Dictionary) -> Array[Dictionary]:
	var hand: Array[Dictionary] = []
	var picked: Dictionary = exclude_ids.duplicate()
	var need_sustain: bool = recent_hp_loss_frac > SUSTAIN_HP_LOSS_THRESHOLD

	var asc_ids: Array[StringName] = get_eligible_ascension_ids()
	if not asc_ids.is_empty():
		var asc_wid: StringName = asc_ids[0]
		hand.append(_build_ascension_offer(asc_wid))
		picked[asc_wid] = true

	var start_slot: int = hand.size()
	for slot: int in range(start_slot, 3):
		var cands: Array[Dictionary] = []
		if slot == start_slot and need_sustain:
			cands = _collect_eligible_candidates(picked, true)
		if cands.is_empty():
			cands = _collect_eligible_candidates(picked, false)
		if cands.is_empty() and not exclude_ids.is_empty():
			# Fallback if strict exclusion exhausted pool (e.g., all slots maxed/banished).
			var soft_picked: Dictionary = {}
			for existing: Dictionary in hand:
				soft_picked[existing["id"]] = true
			cands = _collect_eligible_candidates(soft_picked, false)
		if cands.is_empty():
			break
		var cand: Dictionary = cands[_rng.randi_range(0, cands.size() - 1)]
		var offer: Dictionary = _build_offer_from_cand(cand)
		hand.append(offer)
		picked[cand["id"]] = true

	# Anti-frustration: before Lv 6, block two consecutive all-Common hands.
	var all_common: bool = not hand.is_empty()
	for o: Dictionary in hand:
		if int(o["rarity"]) > BuildTypes.Rarity.COMMON:
			all_common = false
			break
	if all_common and _last_hand_all_common and stats.player_level < 6 and not hand.is_empty():
		var upgrade_idx: int = _rng.randi_range(0, hand.size() - 1)
		var old_o: Dictionary = hand[upgrade_idx]
		hand[upgrade_idx] = _build_offer_from_cand(
			{"kind": old_o["kind"], "id": old_o["id"], "is_new": old_o["is_new"]},
			BuildTypes.Rarity.UNCOMMON
		)
		all_common = false

	_last_hand_all_common = all_common
	_current_offers = hand
	_last_hand_ids.clear()
	for o: Dictionary in hand:
		_last_hand_ids[o["id"]] = true
	return hand


func roll_level_up_offers(recent_hp_loss_frac: float = 0.0) -> Array[Dictionary]:
	return _deal_hand(recent_hp_loss_frac, {})


func refresh_offers(gold: int, recent_hp_loss_frac: float = 0.0) -> Dictionary:
	var cost: int = get_refresh_cost()
	if gold < cost:
		return {"ok": false, "cost": cost, "offers": _current_offers}
	_refresh_uses += 1
	var prev_ids: Dictionary = _last_hand_ids.duplicate()
	var new_hand: Array[Dictionary] = _deal_hand(recent_hp_loss_frac, prev_ids)
	return {"ok": true, "cost": cost, "offers": new_hand}


func banish_offer_at(card_idx: int, gold: int) -> Dictionary:
	var cost: int = get_banish_cost()
	if card_idx < 0 or card_idx >= _current_offers.size() or gold < cost:
		return {"ok": false, "cost": cost, "banished_id": &"", "replacement": {}, "offers": _current_offers}
	_banish_uses += 1
	var removed: Dictionary = _current_offers[card_idx]
	var bid: StringName = removed["id"]
	_banished_ids[bid] = true

	var exclude: Dictionary = _last_hand_ids.duplicate()
	for o: Dictionary in _current_offers:
		exclude[o["id"]] = true
	var cands: Array[Dictionary] = _collect_eligible_candidates(exclude, false)
	if cands.is_empty():
		var soft_exclude: Dictionary = {}
		for i: int in range(_current_offers.size()):
			if i != card_idx:
				soft_exclude[_current_offers[i]["id"]] = true
		cands = _collect_eligible_candidates(soft_exclude, false)

	var replacement: Dictionary = {}
	if not cands.is_empty():
		var cand: Dictionary = cands[_rng.randi_range(0, cands.size() - 1)]
		replacement = _build_offer_from_cand(cand)
		_current_offers[card_idx] = replacement
		_last_hand_ids[cand["id"]] = true
	else:
		# Fallback reward so the player never forfeits the level.
		replacement = _make_stat_offer(BuildTypes.StatId.DAMAGE, BuildTypes.Rarity.COMMON, "shrine")
		_current_offers[card_idx] = replacement

	return {
		"ok": true,
		"cost": cost,
		"banished_id": bid,
		"replacement": replacement,
		"offers": _current_offers,
	}


func skip_level_up(gold: int) -> Dictionary:
	var cost: int = get_skip_cost()
	if gold < cost:
		return {"ok": false, "cost": cost, "heal_frac": 0.0, "bonus_gold": 0}
	_skip_uses += 1
	_current_offers.clear()
	var bonus_gold: int = roundi(30.0 * (1.0 + 0.15 * float(stats.player_level)))
	return {
		"ok": true,
		"cost": cost,
		"heal_frac": 0.12,
		"bonus_gold": bonus_gold,
	}


func apply_offer(offer: Dictionary) -> void:
	if offer.is_empty():
		return
	var kind: String = str(offer.get("kind", ""))
	if kind == "weapon":
		var wid: StringName = offer["id"]
		if bool(offer.get("is_new", false)) or not weapons.has(wid):
			_equip_weapon(wid)
		else:
			var st: Dictionary = weapons[wid]
			var wdata: WeaponData = BuildCatalog.get_weapon(wid)
			if bool(offer.get("is_ascension", false)):
				st["ascended"] = true
			st["level"] = mini(int(st["level"]) + 1, wdata.max_level)
			var rolls: Array = offer.get("rolls", [])
			for r_var: Variant in rolls:
				var r: Dictionary = r_var
				var stat_id: int = int(r["stat_id"])
				var val: float = float(r["value"])
				match stat_id:
					BuildTypes.StatId.DAMAGE:
						st["bonus_damage"] = float(st["bonus_damage"]) + val
					BuildTypes.StatId.SIZE:
						st["size_mult"] = float(st["size_mult"]) + val
					BuildTypes.StatId.PROJ_COUNT:
						st["extra_proj"] = int(st["extra_proj"]) + int(roundi(val))
					BuildTypes.StatId.PROJ_BOUNCE:
						st["extra_bounces"] = int(st["extra_bounces"]) + int(roundi(val))
					BuildTypes.StatId.CRIT_CHANCE:
						st["extra_crit"] = float(st["extra_crit"]) + val
					BuildTypes.StatId.CRIT_DMG:
						st["extra_crit_dmg"] = float(st["extra_crit_dmg"]) + val
					BuildTypes.StatId.PROJ_SPEED:
						st["speed_mult"] = float(st["speed_mult"]) + val
					BuildTypes.StatId.DURATION:
						if bool(r.get("is_flat_sec", false)):
							st["dur_bonus_sec"] = float(st["dur_bonus_sec"]) + val
						else:
							st["dur_mult"] = float(st["dur_mult"]) + val
					BuildTypes.StatId.KNOCKBACK:
						st["kb_mult"] = float(st["kb_mult"]) + val
	elif kind == "tome":
		var tid: StringName = offer["id"]
		_equip_tome(tid, float(offer.get("value", 0.0)))
		sync_stats()
	elif kind == "item":
		var iid: int = int(offer.get("item_id", -1))
		if iid < 0:
			var item_key: StringName = StringName(str(offer.get("item_key", offer.get("id", ""))))
			var idata: ItemData = BuildCatalog.get_item_by_key(item_key)
			if idata != null:
				iid = idata.id
		if iid >= 0:
			add_item(iid, 1)
		return
	elif kind == "stat" or kind == "shrine" or kind == "chest":
		add_permanent_stat_mod(
			int(offer["stat_id"]),
			int(offer["mod_type"]),
			float(offer["value"])
		)
		return
	build_changed.emit()


func _shrine_base_for_stat(stat_id: int) -> Dictionary:
	var m := BuildTypes.ModType
	match stat_id:
		BuildTypes.StatId.MAX_HP:       return {"mod_type": m.FLAT, "val": 20.0}
		BuildTypes.StatId.HP_REGEN:     return {"mod_type": m.FLAT, "val": 25.0}
		BuildTypes.StatId.SHIELD:       return {"mod_type": m.FLAT, "val": 15.0}
		BuildTypes.StatId.ARMOR:        return {"mod_type": m.FLAT, "val": 0.08}
		BuildTypes.StatId.EVASION:      return {"mod_type": m.FLAT, "val": 0.07}
		BuildTypes.StatId.LIFESTEAL:    return {"mod_type": m.FLAT, "val": 0.06}
		BuildTypes.StatId.THORNS:       return {"mod_type": m.FLAT, "val": 12.0}
		BuildTypes.StatId.DAMAGE:       return {"mod_type": m.ADDITION, "val": 0.08}
		BuildTypes.StatId.CRIT_CHANCE:  return {"mod_type": m.FLAT, "val": 0.06}
		BuildTypes.StatId.CRIT_DMG:     return {"mod_type": m.ADDITION, "val": 0.15}
		BuildTypes.StatId.ATTACK_SPEED: return {"mod_type": m.ADDITION, "val": 0.08}
		BuildTypes.StatId.SIZE:         return {"mod_type": m.ADDITION, "val": 0.08}
		BuildTypes.StatId.DURATION:     return {"mod_type": m.ADDITION, "val": 0.12}
		BuildTypes.StatId.ELITE_DMG:    return {"mod_type": m.FLAT, "val": 0.15}
		BuildTypes.StatId.KNOCKBACK:    return {"mod_type": m.ADDITION, "val": 0.15}
		BuildTypes.StatId.MOVE_SPEED:   return {"mod_type": m.ADDITION, "val": 0.10}
		BuildTypes.StatId.LUCK:         return {"mod_type": m.FLAT, "val": 0.07}
		BuildTypes.StatId.PICKUP_RANGE: return {"mod_type": m.ADDITION, "val": 0.20}
		BuildTypes.StatId.XP_GAIN:      return {"mod_type": m.ADDITION, "val": 0.07}
		BuildTypes.StatId.GOLD_GAIN:    return {"mod_type": m.ADDITION, "val": 0.12}
	return {"mod_type": m.ADDITION, "val": 0.08}


func _make_stat_offer(stat_id: int, rarity: int, kind: String) -> Dictionary:
	var cfg: Dictionary = _shrine_base_for_stat(stat_id)
	var rmult: float = BuildTypes.get_rarity_mult(rarity)
	var val: float = _round2(float(cfg["val"]) * rmult)
	return {
		"kind": kind,
		"id": StringName("%s_%d" % [kind, stat_id]),
		"title": BuildTypes.get_stat_name(stat_id),
		"stat_id": stat_id,
		"mod_type": int(cfg["mod_type"]),
		"value": val,
		"rarity": rarity,
		"rarity_name": BuildTypes.get_rarity_name(rarity),
		"rarity_color": BuildTypes.get_rarity_color(rarity),
		"accent_color": BuildTypes.get_rarity_color(rarity),
	}


func _make_item_offer(item: ItemData) -> Dictionary:
	var rar: int = int(item.rarity)
	var rcol: Color = BuildTypes.get_rarity_color(rar)
	var owned: int = _item_counts[item.id]
	return {
		"kind": "item",
		"id": item.item_key,
		"item_key": item.item_key,
		"item_id": item.id,
		"title": String(item.display_name),
		"display_name": String(item.display_name),
		"short_tag": item.short_tag,
		"description": item.description,
		"rarity": rar,
		"rarity_name": BuildTypes.get_rarity_name(rar),
		"rarity_color": rcol,
		"accent_color": rcol,
		"is_new": owned == 0,
		"next_count": owned + 1,
		"hook": int(item.hook),
		"value": 1.0,
	}


func _pick_available_item_for_rarity(target_rarity: int, exclude_ids: Dictionary) -> ItemData:
	var r_start: int = clampi(target_rarity, 0, 4)
	# Try exact tier first, then adjacent lower, then higher tiers if capped/excluded.
	var order: Array[int] = [r_start]
	for d: int in range(1, 5):
		if r_start - d >= 0:
			order.append(r_start - d)
		if r_start + d <= 4:
			order.append(r_start + d)

	for rar: int in order:
		var bucket: Array[ItemData] = BuildCatalog.get_items_by_rarity(rar)
		var avail: Array[ItemData] = []
		for item: ItemData in bucket:
			if exclude_ids.has(item.id):
				continue
			if _meta != null and not _meta.is_item_enabled(item.id):
				continue
			if item.stack_cap > 0 and _item_counts[item.id] >= item.stack_cap:
				continue
			avail.append(item)
		if not avail.is_empty():
			return avail[_rng.randi_range(0, avail.size() - 1)]
	if _meta != null and not _meta.is_item_enabled(0):
		for iid: int in BuildCatalog.get_all_item_ids():
			if _meta.is_item_enabled(iid):
				return BuildCatalog.get_item(iid)
	return BuildCatalog.get_item(0)


func roll_shrine_offers() -> Array[Dictionary]:
	var is_golden: bool = _rng.randf() < GOLDEN_SHRINE_CHANCE
	var luck_pct: float = stats.get_luck_pct()
	var wrench: Dictionary = get_wrench_multipliers()
	var reward_mult: float = float(wrench["reward_mult"])
	var pool: Array[int] = SHRINE_STAT_POOL.duplicate()
	var out: Array[Dictionary] = []
	for _i: int in range(mini(3, pool.size())):
		var pick: int = _rng.randi_range(0, pool.size() - 1)
		var sid: int = pool[pick]
		pool.remove_at(pick)
		var rarity: int = BuildTypes.Rarity.LEGENDARY if is_golden else BuildCatalog.roll_rarity(luck_pct, false, _rng)
		var offer: Dictionary = _make_stat_offer(sid, rarity, "shrine")
		if reward_mult > 1.0:
			offer["value"] = _round2(float(offer["value"]) * reward_mult)
		offer["is_golden_shrine"] = is_golden
		out.append(offer)
	return out


func roll_chest_reward() -> Dictionary:
	var luck_pct: float = stats.get_luck_pct()
	var rarity: int = BuildCatalog.roll_rarity(luck_pct, true, _rng)
	var item: ItemData = _pick_available_item_for_rarity(rarity, {})
	if item != null:
		return _make_item_offer(item)
	var sid: int = SHRINE_STAT_POOL[_rng.randi_range(0, SHRINE_STAT_POOL.size() - 1)]
	var offer: Dictionary = _make_stat_offer(sid, rarity, "chest")
	offer["value"] = _round2(float(offer["value"]) * 1.25)
	return offer


func roll_moai_offers() -> Array[Dictionary]:
	var is_golden: bool = _rng.randf() < GOLDEN_MOAI_CHANCE
	var luck_pct: float = stats.get_luck_pct()
	var exclude: Dictionary = {}
	var out: Array[Dictionary] = []
	for _i: int in range(3):
		var rar: int = BuildTypes.Rarity.LEGENDARY if is_golden else BuildCatalog.roll_rarity(luck_pct, true, _rng)
		var item: ItemData = _pick_available_item_for_rarity(rar, exclude)
		if item == null:
			continue
		exclude[item.id] = true
		var offer: Dictionary = _make_item_offer(item)
		offer["is_golden_moai"] = is_golden
		out.append(offer)
	return out


func roll_shady_guy_offers(vendor_rarity: int) -> Array[Dictionary]:
	var half_luck: float = stats.get_luck_pct() * 0.5
	var clamped_vendor: int = clampi(vendor_rarity, 0, 4)
	var exclude: Dictionary = {}
	var out: Array[Dictionary] = []
	for _i: int in range(3):
		var rolled: int = BuildCatalog.roll_rarity(half_luck, true, _rng)
		var final_rar: int = maxi(rolled, clamped_vendor)
		var item: ItemData = _pick_available_item_for_rarity(final_rar, exclude)
		if item == null:
			continue
		exclude[item.id] = true
		out.append(_make_item_offer(item))
	return out


func get_hud_slots_snapshot() -> Dictionary:
	var w_slots: Array[Dictionary] = []
	for wid: StringName in weapon_order:
		var st: Dictionary = weapons[wid]
		var wdata: WeaponData = BuildCatalog.get_weapon(wid)
		var is_asc: bool = bool(st.get("ascended", false))
		w_slots.append({
			"id": wid,
			"name": ("★ %s" % wdata.display_name) if is_asc else wdata.display_name,
			"level": int(st["level"]),
			"color": Color(1.0, 0.84, 0.22, 1.0) if is_asc else wdata.color,
			"archetype": wdata.archetype,
			"ascended": is_asc,
		})
	var t_slots: Array[Dictionary] = []
	for tid: StringName in tome_order:
		var st: Dictionary = tomes[tid]
		var tdata: TomeData = BuildCatalog.get_tome(tid)
		t_slots.append({
			"id": tid,
			"name": tdata.display_name,
			"level": int(st["level"]),
			"color": tdata.color,
		})
	return {
		"weapons": w_slots,
		"tomes": t_slots,
		"max_weapons": max_weapon_slots,
		"max_tomes": max_tome_slots,
	}
