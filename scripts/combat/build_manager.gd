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

var stats: PlayerStatsCache = PlayerStatsCache.new()
var weapon_order: Array[StringName] = []
var weapons: Dictionary = {} # StringName -> Dictionary (runtime state)
var tome_order: Array[StringName] = []
var tomes: Dictionary = {}   # StringName -> Dictionary {id, level, accum_value, stat_id, mod_type}

var _bonus_mods: Array[Dictionary] = [] # Shrine / Chest permanent stat mods
var _banished_ids: Dictionary = {}      # StringName -> true
var _current_offers: Array[Dictionary] = []
var _last_hand_ids: Dictionary = {}     # StringName -> true
var _last_hand_all_common: bool = false

var _refresh_uses: int = 0
var _banish_uses: int = 0
var _skip_uses: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	BuildCatalog.ensure_initialized()
	_rng.randomize()
	reset_run()


func set_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func reset_run() -> void:
	weapon_order.clear()
	weapons.clear()
	tome_order.clear()
	tomes.clear()
	_bonus_mods.clear()
	_banished_ids.clear()
	_current_offers.clear()
	_last_hand_ids.clear()
	_last_hand_all_common = false
	_refresh_uses = 0
	_banish_uses = 0
	_skip_uses = 0

	stats.reset_to_defaults()
	_equip_weapon(&"sword")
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


func get_refresh_cost() -> int:
	return BLP_COSTS[mini(_refresh_uses, BLP_COSTS.size() - 1)]


func get_banish_cost() -> int:
	return BLP_COSTS[mini(_banish_uses, BLP_COSTS.size() - 1)]


func get_skip_cost() -> int:
	return BLP_COSTS[mini(_skip_uses, BLP_COSTS.size() - 1)]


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


func sync_stats() -> void:
	stats.clear_modifiers()
	for tid: StringName in tome_order:
		var st: Dictionary = tomes[tid]
		stats.add_modifier(int(st["stat_id"]), int(st["mod_type"]), float(st["accum_value"]))
	for mod: Dictionary in _bonus_mods:
		stats.add_modifier(int(mod["stat_id"]), int(mod["mod_type"]), float(mod["value"]))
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
	stats.set_level(level)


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


func roll_shrine_offers() -> Array[Dictionary]:
	var is_golden: bool = _rng.randf() < GOLDEN_SHRINE_CHANCE
	var luck_pct: float = stats.get_luck_pct()
	var pool: Array[int] = SHRINE_STAT_POOL.duplicate()
	var out: Array[Dictionary] = []
	for _i: int in range(mini(3, pool.size())):
		var pick: int = _rng.randi_range(0, pool.size() - 1)
		var sid: int = pool[pick]
		pool.remove_at(pick)
		var rarity: int = BuildTypes.Rarity.LEGENDARY if is_golden else BuildCatalog.roll_rarity(luck_pct, false, _rng)
		var offer: Dictionary = _make_stat_offer(sid, rarity, "shrine")
		offer["is_golden_shrine"] = is_golden
		out.append(offer)
	return out


func roll_chest_reward() -> Dictionary:
	var luck_pct: float = stats.get_luck_pct()
	var rarity: int = BuildCatalog.roll_rarity(luck_pct, true, _rng)
	var sid: int = SHRINE_STAT_POOL[_rng.randi_range(0, SHRINE_STAT_POOL.size() - 1)]
	var offer: Dictionary = _make_stat_offer(sid, rarity, "chest")
	offer["value"] = _round2(float(offer["value"]) * 1.25)
	return offer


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
