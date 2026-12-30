class_name PlayerStatsCache
extends RefCounted

const STAT_COUNT: int = BuildTypes.StatId.COUNT
const XP_GAIN_CAP: float = 10.0
const ARMOR_K: float = 0.75
const EVASION_K: float = 1.0
const MITIGATION_CAP: float = 0.999

var player_level: int = 1
var player_base_damage: float = 9.0
var damage_tome_bonus: float = 0.0
var armor_dr: float = 0.0
var evasion_chance: float = 0.0

var _base: PackedFloat32Array = PackedFloat32Array()
var _flat: PackedFloat32Array = PackedFloat32Array()
var _add: PackedFloat32Array = PackedFloat32Array()
var _mult: PackedFloat32Array = PackedFloat32Array()
var _final: PackedFloat32Array = PackedFloat32Array()
var _dirty: bool = true


func _init() -> void:
	_base.resize(STAT_COUNT)
	_flat.resize(STAT_COUNT)
	_add.resize(STAT_COUNT)
	_mult.resize(STAT_COUNT)
	_final.resize(STAT_COUNT)
	reset_to_defaults()


func reset_to_defaults() -> void:
	for i: int in range(STAT_COUNT):
		_base[i] = 0.0
		_flat[i] = 0.0
		_add[i] = 0.0
		_mult[i] = 1.0
		_final[i] = 0.0

	_base[BuildTypes.StatId.MAX_HP] = 100.0
	_base[BuildTypes.StatId.HP_REGEN] = 24.0
	_base[BuildTypes.StatId.SHIELD] = 15.0
	_base[BuildTypes.StatId.DAMAGE] = 1.0
	_base[BuildTypes.StatId.CRIT_DMG] = 1.0
	_base[BuildTypes.StatId.ATTACK_SPEED] = 1.0
	_base[BuildTypes.StatId.SIZE] = 1.0
	_base[BuildTypes.StatId.DURATION] = 1.0
	_base[BuildTypes.StatId.KNOCKBACK] = 1.0
	_base[BuildTypes.StatId.MOVE_SPEED] = 1.0
	_base[BuildTypes.StatId.PICKUP_RANGE] = 1.0
	_base[BuildTypes.StatId.XP_GAIN] = 1.0
	_base[BuildTypes.StatId.GOLD_GAIN] = 1.0

	player_level = 1
	player_base_damage = 8.0 + float(player_level)
	damage_tome_bonus = 0.0
	_dirty = true
	recompute_if_dirty()


func clear_modifiers() -> void:
	for i: int in range(STAT_COUNT):
		_flat[i] = 0.0
		_add[i] = 0.0
		_mult[i] = 1.0
	damage_tome_bonus = 0.0
	_dirty = true


func set_level(level: int) -> void:
	player_level = maxi(level, 1)
	player_base_damage = 8.0 + float(player_level)


func set_base(stat_id: int, value: float) -> void:
	if stat_id < 0 or stat_id >= STAT_COUNT:
		return
	_base[stat_id] = value
	_dirty = true


func apply_hero_base_stats(base_hp: float, base_shield: float, base_luck: float = 0.0) -> void:
	_base[BuildTypes.StatId.MAX_HP] = base_hp
	_base[BuildTypes.StatId.SHIELD] = base_shield
	_base[BuildTypes.StatId.LUCK] = base_luck
	_dirty = true


func add_modifier(stat_id: int, mod_type: int, value: float) -> void:
	if stat_id < 0 or stat_id >= STAT_COUNT:
		return
	match mod_type:
		BuildTypes.ModType.FLAT:
			_flat[stat_id] += value
		BuildTypes.ModType.ADDITION:
			_add[stat_id] += value
		BuildTypes.ModType.DAMAGE_TOME_MULT:
			damage_tome_bonus += value
		BuildTypes.ModType.MULTIPLICATION:
			_mult[stat_id] *= value
	_dirty = true


func recompute_if_dirty() -> void:
	if not _dirty:
		return
	for i: int in range(STAT_COUNT):
		var v: float = (_base[i] + _flat[i]) * (1.0 + _add[i]) * _mult[i]
		if i == BuildTypes.StatId.DAMAGE:
			v *= (1.0 + damage_tome_bonus)
		elif i == BuildTypes.StatId.XP_GAIN:
			v = minf(v, XP_GAIN_CAP)
		_final[i] = v

	var raw_a: float = maxf(_final[BuildTypes.StatId.ARMOR], 0.0)
	armor_dr = (raw_a / (raw_a + ARMOR_K)) * MITIGATION_CAP

	var raw_e: float = maxf(_final[BuildTypes.StatId.EVASION], 0.0)
	evasion_chance = (raw_e / (raw_e + EVASION_K)) * MITIGATION_CAP

	_dirty = false


func get_stat(stat_id: int) -> float:
	if _dirty:
		recompute_if_dirty()
	if stat_id < 0 or stat_id >= STAT_COUNT:
		return 0.0
	return _final[stat_id]


func get_luck_pct() -> float:
	return maxf(get_stat(BuildTypes.StatId.LUCK), 0.0) * 100.0


func get_final_buffer() -> PackedFloat32Array:
	if _dirty:
		recompute_if_dirty()
	return _final


func roll_overcrit(extra_crit_chance: float = 0.0) -> Dictionary:
	var c: float = maxf(get_stat(BuildTypes.StatId.CRIT_CHANCE) + extra_crit_chance, 0.0)
	var base_crits: int = int(floor(c))
	var frac: float = c - float(base_crits)
	var n: int = base_crits + (1 if randf() < frac else 0)
	var mult: float = 1.0
	if n == 1:
		mult = 2.0
	elif n >= 2:
		mult = pow(1.0 + 0.5 * float(n), 2.0)
	return {"crits": n, "mult": mult}


func calc_hit_damage(
	weapon_dmg: float,
	extra_crit_chance: float = 0.0,
	extra_crit_dmg: float = 0.0,
	cond_mult: float = 1.0
) -> Dictionary:
	if _dirty:
		recompute_if_dirty()
	var oc: Dictionary = roll_overcrit(extra_crit_chance)
	var crits: int = int(oc["crits"])
	var crit_mult: float = 1.0
	if crits > 0:
		var cd_stat: float = maxf(get_stat(BuildTypes.StatId.CRIT_DMG) + extra_crit_dmg, 0.0)
		crit_mult = float(oc["mult"]) * cd_stat
	var dmg: float = maxf(weapon_dmg, 0.0) * _final[BuildTypes.StatId.DAMAGE] * crit_mult * maxf(cond_mult, 0.0)
	return {
		"damage": dmg,
		"crits": crits,
		"mult": crit_mult,
		"is_crit": crits > 0,
	}


func roll_lifesteal_heal() -> int:
	var ls: float = maxf(get_stat(BuildTypes.StatId.LIFESTEAL), 0.0)
	if ls <= 0.0:
		return 0
	var base_heal: int = int(floor(ls))
	var frac: float = ls - float(base_heal)
	return base_heal + (1 if randf() < frac else 0)


func mitigate_incoming_damage(raw_damage: float) -> float:
	if _dirty:
		recompute_if_dirty()
	return maxf(raw_damage, 0.0) * (1.0 - armor_dr)


func roll_evasion() -> bool:
	if _dirty:
		recompute_if_dirty()
	return evasion_chance > 0.0 and randf() < evasion_chance
