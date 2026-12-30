class_name BuildCatalog
extends RefCounted

const LEVEL_UP_BASE_WEIGHTS: Array[float] = [1.5, 0.3, 0.15, 0.04, 0.0085]
const CHEST_BASE_WEIGHTS: Array[float] = [65.0, 20.0, 10.0, 4.0, 1.5]

const SUSTAIN_TOME_IDS: Array[StringName] = [
	&"shield",
	&"regen",
	&"health",
	&"armor",
	&"bloody",
]
const SUSTAIN_WEAPON_IDS: Array[StringName] = [
	&"aura",
]

static var _initialized: bool = false
static var _weapons: Dictionary = {}
static var _weapon_order: Array[StringName] = []
static var _tomes: Dictionary = {}
static var _tome_order: Array[StringName] = []
static var _items: Array[ItemData] = []
static var _items_by_key: Dictionary = {}
static var _item_ids: Array[int] = []
static var _items_by_rarity: Array = []


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_register_weapons()
	_register_tomes()
	_register_items()


static func get_weapon(id: StringName) -> WeaponData:
	ensure_initialized()
	return _weapons.get(id, null) as WeaponData


static func get_tome(id: StringName) -> TomeData:
	ensure_initialized()
	return _tomes.get(id, null) as TomeData


static func get_item(id: int) -> ItemData:
	ensure_initialized()
	if id < 0 or id >= _items.size():
		return null
	return _items[id]


static func get_item_by_key(item_key: StringName) -> ItemData:
	ensure_initialized()
	return _items_by_key.get(item_key, null) as ItemData


static func get_all_weapon_ids() -> Array[StringName]:
	ensure_initialized()
	return _weapon_order


static func get_all_tome_ids() -> Array[StringName]:
	ensure_initialized()
	return _tome_order


static func get_all_item_ids() -> Array[int]:
	ensure_initialized()
	return _item_ids


static func get_items_by_rarity(rarity: int) -> Array[ItemData]:
	ensure_initialized()
	var r: int = clampi(rarity, 0, _items_by_rarity.size() - 1)
	return _items_by_rarity[r] as Array[ItemData]


static func get_rarity_weights(luck_pct: float, is_chest: bool) -> PackedFloat32Array:
	var base: Array[float] = CHEST_BASE_WEIGHTS if is_chest else LEVEL_UP_BASE_WEIGHTS
	var s: float = log(maxf(0.0, luck_pct) / 100.0 + 1.0) * 1.5
	var out := PackedFloat32Array()
	out.resize(5)
	for i: int in range(5):
		out[i] = base[i] * pow(1.5, -float(4 - i) * s)
	return out


static func get_rarity_probs(luck_pct: float, is_chest: bool) -> PackedFloat32Array:
	var w: PackedFloat32Array = get_rarity_weights(luck_pct, is_chest)
	var total: float = 0.0
	for i: int in range(5):
		total += w[i]
	var inv: float = 1.0 / maxf(total, 0.000001)
	var out := PackedFloat32Array()
	out.resize(5)
	for i: int in range(5):
		out[i] = w[i] * inv
	return out


static func roll_rarity(luck_pct: float, is_chest: bool, rng: RandomNumberGenerator = null) -> int:
	var w: PackedFloat32Array = get_rarity_weights(luck_pct, is_chest)
	var total: float = 0.0
	for i: int in range(5):
		total += w[i]
	var u: float = (rng.randf() if rng != null else randf()) * total
	var acc: float = 0.0
	for i: int in range(5):
		acc += w[i]
		if u <= acc:
			return i
	return BuildTypes.Rarity.LEGENDARY


static func _make_weapon(
	id: StringName,
	display_name: String,
	archetype: int,
	base_damage: float,
	base_cooldown: float,
	proc_coeff: float,
	base_size: float,
	base_knockback: float,
	base_duration: float,
	base_proj_speed: float,
	base_bounces: int,
	max_range: float,
	needs_los: bool,
	upgrade_stats: Array[int],
	upgrade_vals: Array[float],
	color: Color,
	stride_trigger_dist: float = 0.0,
	base_proj_count: int = 1,
	aoe_radius: float = 0.0,
	slow_frac: float = 0.0
) -> WeaponData:
	var w := WeaponData.new()
	w.id = id
	w.display_name = display_name
	w.archetype = archetype
	w.base_damage = base_damage
	w.base_cooldown = base_cooldown
	w.proc_coeff = proc_coeff
	w.base_size = base_size
	w.base_knockback = base_knockback
	w.base_duration = base_duration
	w.base_proj_speed = base_proj_speed
	w.base_bounces = base_bounces
	w.max_range = max_range
	w.needs_los = needs_los
	w.max_level = 40
	var stats := PackedInt32Array()
	stats.resize(upgrade_stats.size())
	var vals := PackedFloat32Array()
	vals.resize(upgrade_vals.size())
	for i: int in range(upgrade_stats.size()):
		stats[i] = upgrade_stats[i]
		vals[i] = upgrade_vals[i]
	w.upgrade_stats = stats
	w.upgrade_common_values = vals
	w.color = color
	w.stride_trigger_dist = stride_trigger_dist
	w.base_proj_count = base_proj_count
	w.aoe_radius = aoe_radius
	w.slow_frac = slow_frac
	return w


static func _reg_weapon(w: WeaponData) -> void:
	_weapons[w.id] = w
	_weapon_order.append(w.id)


static func _register_weapons() -> void:
	var s := BuildTypes.StatId
	var a := BuildTypes.Archetype

	# 1. Sword (Melee Arc, default starter)
	_reg_weapon(_make_weapon(
		&"sword", "Sword", a.MELEE_ARC,
		11.0, 0.75, 0.80, 1.0, 12.0, 0.22, 0.0, 0, 7.5, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.KNOCKBACK],
		[2.0, 0.20, 1.0, 0.25],
		Color(0.86, 0.90, 0.98, 1.0)
	))

	# 2. Firestaff (Projectile + AoE blast)
	_reg_weapon(_make_weapon(
		&"firestaff", "Firestaff", a.PROJECTILE,
		10.0, 0.50, 1.00, 1.0, 6.0, 2.2, 24.0, 0, 26.0, true,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.PROJ_SPEED],
		[2.5, 0.16, 1.0, 0.20],
		Color(1.00, 0.44, 0.14, 1.0),
		0.0, 1, 2.8
	))

	# 3. Bow (Projectile, piercing line)
	_reg_weapon(_make_weapon(
		&"bow", "Bow", a.PROJECTILE,
		9.0, 0.92, 1.00, 1.0, 4.5, 1.6, 36.0, 0, 32.0, true,
		[s.DAMAGE, s.PROJ_COUNT, s.SIZE, s.CRIT_CHANCE, s.CRIT_DMG, s.PROJ_SPEED],
		[1.75, 1.0, 0.15, 0.08, 0.18, 0.20],
		Color(0.76, 0.94, 0.42, 1.0)
	))

	# 4. Chunkers (Orbital knockback boulders)
	_reg_weapon(_make_weapon(
		&"chunkers", "Chunkers", a.ORBITAL,
		12.0, 1.50, 0.80, 1.0, 14.0, 3.2, 3.4, 0, 7.0, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.DURATION, s.KNOCKBACK],
		[2.5, 0.15, 1.0, 0.15, 0.20],
		Color(0.68, 0.58, 0.46, 1.0),
		0.0, 2
	))

	# 5. Aura (Ground AoE 360 ring)
	_reg_weapon(_make_weapon(
		&"aura", "Aura", a.GROUND_AOE,
		6.0, 0.30, 0.70, 4.8, 3.5, 0.30, 0.0, 0, 4.8, false,
		[s.DAMAGE, s.SIZE],
		[1.4, 0.14],
		KillAura.COLOR_ICY_BLUE
	))

	# 6. Flamewalker (Ground AoE stride-triggered every 2.6m)
	_reg_weapon(_make_weapon(
		&"flamewalker", "Flamewalker", a.GROUND_AOE,
		5.0, 0.35, 0.80, 1.65, 1.0, 3.0, 0.0, 0, 1.65, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.DURATION],
		[2.0, 0.15, 1.0, 0.12],
		Color(1.00, 0.36, 0.10, 1.0),
		2.6
	))

	# 7. Frostwalker (Ground AoE cold pulse ring, 35% slow)
	_reg_weapon(_make_weapon(
		&"frostwalker", "Frostwalker", a.GROUND_AOE,
		9.0, 1.25, 0.90, 4.6, 2.0, 0.95, 0.0, 0, 4.6, false,
		[s.DAMAGE, s.SIZE, s.DURATION],
		[2.0, 0.10, 0.12],
		Color(0.42, 0.86, 1.00, 1.0),
		0.0, 1, 0.0, 0.35
	))

	# 8. Lightning Staff (Chain/Beam cliff-bypassing sky-strike + bounces)
	_reg_weapon(_make_weapon(
		&"lightning_staff", "Lightning Staff", a.CHAIN_BEAM,
		7.0, 1.10, 1.00, 1.0, 2.0, 0.24, 0.0, 2, 24.0, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.PROJ_BOUNCE],
		[2.0, 0.20, 1.0, 1.0],
		Color(0.56, 0.88, 1.00, 1.0)
	))

	# 9. Bone (Ricochet bouncing bone)
	_reg_weapon(_make_weapon(
		&"bone", "Bone", a.RICOCHET,
		11.0, 0.40, 1.00, 1.0, 5.5, 2.4, 24.0, 2, 24.0, true,
		[s.DAMAGE, s.PROJ_COUNT, s.PROJ_BOUNCE, s.CRIT_CHANCE, s.CRIT_DMG, s.PROJ_SPEED],
		[2.5, 1.0, 1.0, 0.12, 0.25, 0.20],
		Color(0.95, 0.92, 0.82, 1.0)
	))

	# 10. Revolver (Ricochet fast crit-ricochet)
	_reg_weapon(_make_weapon(
		&"revolver", "Revolver", a.RICOCHET,
		5.0, 1.40, 0.90, 1.0, 4.0, 1.8, 42.0, 1, 30.0, true,
		[s.DAMAGE, s.PROJ_COUNT, s.CRIT_CHANCE, s.CRIT_DMG, s.PROJ_BOUNCE, s.PROJ_SPEED],
		[2.5, 1.0, 0.10, 0.20, 1.0, 0.20],
		Color(1.00, 0.82, 0.34, 1.0)
	))

	# 11. Sniper Rifle (Projectile piercing high-velocity boss/Overcrit nuke)
	_reg_weapon(_make_weapon(
		&"sniper_rifle", "Sniper Rifle", a.PROJECTILE,
		22.0, 1.00, 1.50, 1.0, 9.0, 1.4, 64.0, 0, 48.0, true,
		[s.DAMAGE, s.PROJ_COUNT, s.SIZE],
		[4.0, 1.0, 0.13],
		Color(1.00, 0.72, 0.28, 1.0)
	))

	# 12. Katana (Melee Arc fast closest-target crit slash)
	_reg_weapon(_make_weapon(
		&"katana", "Katana", a.MELEE_ARC,
		11.0, 0.40, 0.95, 1.0, 7.0, 0.18, 0.0, 0, 7.2, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.CRIT_CHANCE, s.CRIT_DMG],
		[2.2, 0.20, 1.0, 0.08, 0.20],
		Color(0.95, 0.36, 0.48, 1.0)
	))

	# 13. Aegis (Orbital shield charges + Thorns counter-shockwave)
	_reg_weapon(_make_weapon(
		&"aegis", "Aegis", a.ORBITAL,
		10.0, 1.50, 1.00, 1.0, 12.0, 3.0, 2.8, 0, 6.5, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.KNOCKBACK],
		[2.0, 0.15, 1.0, 0.25],
		Color(0.38, 0.88, 0.96, 1.0)
	))

	# 14. Poison Flask (Ground AoE lobbed acid flask + persistent poison pool)
	_reg_weapon(_make_weapon(
		&"poison_flask", "Poison Flask", a.GROUND_AOE,
		1.0, 0.80, 0.90, 2.4, 1.5, 4.0, 16.0, 0, 24.0, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.DURATION, s.PROJ_SPEED],
		[0.5, 0.15, 1.0, 1.0, 2.0],
		Color(0.36, 0.92, 0.24, 1.0),
		0.0, 1, 2.4
	))

	# 15. Dragon's Breath (Chain/Beam auto-rotating continuous flame beam + 3s Burn)
	_reg_weapon(_make_weapon(
		&"dragons_breath", "Dragon's Breath", a.CHAIN_BEAM,
		16.0, 2.00, 0.70, 1.0, 2.5, 1.2, 2.4, 0, 16.0, false,
		[s.DAMAGE, s.SIZE, s.DURATION],
		[4.0, 0.15, 0.2],
		Color(1.00, 0.42, 0.12, 1.0)
	))

	# 16. Bananarang (Ricochet piercing boomerang returning to Gladius)
	_reg_weapon(_make_weapon(
		&"bananarang", "Bananarang", a.RICOCHET,
		9.0, 0.80, 1.00, 1.0, 6.0, 2.4, 26.0, 0, 24.0, false,
		[s.DAMAGE, s.SIZE, s.PROJ_COUNT, s.PROJ_SPEED],
		[2.0, 0.14, 1.0, 0.10],
		Color(1.00, 0.90, 0.22, 1.0)
	))


static func _reg_tome(
	id: StringName,
	display_name: String,
	stat_id: int,
	mod_type: int,
	per_level_common: float,
	color: Color
) -> void:
	var t := TomeData.new()
	t.id = id
	t.display_name = display_name
	t.stat_id = stat_id
	t.mod_type = mod_type
	t.per_level_common = per_level_common
	t.max_level = 99
	t.color = color
	_tomes[id] = t
	_tome_order.append(id)


static func _register_tomes() -> void:
	var s := BuildTypes.StatId
	var m := BuildTypes.ModType

	_reg_tome(&"damage", "Damage", s.DAMAGE, m.DAMAGE_TOME_MULT, 0.08, Color(1.00, 0.38, 0.28))
	_reg_tome(&"cooldown", "Cooldown", s.ATTACK_SPEED, m.ADDITION, 0.075, Color(0.36, 0.94, 1.00))
	_reg_tome(&"quantity", "Quantity", s.PROJ_COUNT, m.FLAT, 1.0, Color(1.00, 0.72, 0.26))
	_reg_tome(&"size", "Size", s.SIZE, m.ADDITION, 0.10, Color(0.76, 0.56, 1.00))
	_reg_tome(&"precision", "Precision", s.CRIT_CHANCE, m.FLAT, 0.07, Color(1.00, 0.86, 0.24))
	_reg_tome(&"health", "Health", s.MAX_HP, m.FLAT, 25.0, Color(1.00, 0.42, 0.62))
	_reg_tome(&"regen", "Regen", s.HP_REGEN, m.FLAT, 40.0, Color(0.42, 0.96, 0.56))
	_reg_tome(&"shield", "Shield", s.SHIELD, m.FLAT, 25.0, Color(0.42, 0.78, 1.00))
	_reg_tome(&"armor", "Armor", s.ARMOR, m.FLAT, 0.12, Color(0.74, 0.78, 0.86))
	_reg_tome(&"evasion", "Evasion", s.EVASION, m.FLAT, 0.10, Color(0.56, 0.96, 0.88))
	_reg_tome(&"bloody", "Bloody", s.LIFESTEAL, m.FLAT, 0.10, Color(0.88, 0.18, 0.28))
	_reg_tome(&"agility", "Agility", s.MOVE_SPEED, m.ADDITION, 0.15, Color(0.38, 0.94, 0.62))
	_reg_tome(&"xp", "XP", s.XP_GAIN, m.ADDITION, 0.07, Color(0.48, 0.68, 1.00))
	_reg_tome(&"luck", "Luck", s.LUCK, m.FLAT, 0.08, Color(0.44, 1.00, 0.48))
	_reg_tome(&"golden", "Golden", s.GOLD_GAIN, m.ADDITION, 0.12, Color(1.00, 0.82, 0.22))
	_reg_tome(&"knockback", "Knockback", s.KNOCKBACK, m.ADDITION, 0.20, Color(0.94, 0.62, 0.34))
	_reg_tome(&"duration", "Duration", s.DURATION, m.ADDITION, 0.15, Color(0.68, 0.74, 1.00))
	_reg_tome(&"thorns", "Thorns", s.THORNS, m.FLAT, 15.0, Color(0.74, 0.88, 0.34))

	# Veteran mastery tomes (unlocked via MetaProgression quests)
	_reg_tome(&"cursed", "Cursed", s.DIFFICULTY, m.FLAT, 0.04, Color(0.76, 0.16, 0.54))
	_reg_tome(&"attraction", "Attraction", s.PICKUP_RANGE, m.ADDITION, 0.75, Color(0.32, 0.88, 1.00))


static func _reg_item(
	id: int,
	item_key: StringName,
	display_name: StringName,
	short_tag: String,
	description: String,
	rarity: BuildTypes.Rarity,
	hook: BuildTypes.TriggerHook,
	stat_id: BuildTypes.StatId,
	mod_type: BuildTypes.ModType,
	param_a: float,
	param_b: float = 0.0,
	stack_cap: int = 0
) -> void:
	var item := ItemData.new()
	item.id = id
	item.item_key = item_key
	item.display_name = display_name
	item.short_tag = short_tag
	item.description = description
	item.rarity = rarity
	item.hook = hook
	item.stack_cap = stack_cap
	item.stat_id = stat_id
	item.mod_type = mod_type
	item.param_a = param_a
	item.param_b = param_b
	_items[id] = item
	_items_by_key[item_key] = item
	_item_ids.append(id)
	(_items_by_rarity[int(rarity)] as Array[ItemData]).append(item)


static func _register_items() -> void:
	_items.clear()
	_items.resize(ItemTriggerBus.ITEM_COUNT)
	_items_by_key.clear()
	_item_ids.clear()
	_items_by_rarity.clear()
	for _r: int in range(5):
		var bucket: Array[ItemData] = []
		_items_by_rarity.append(bucket)

	var r := BuildTypes.Rarity
	var h := BuildTypes.TriggerHook
	var s := BuildTypes.StatId
	var m := BuildTypes.ModType

	# PASSIVE (15, IDs 0..14)
	_reg_item(0, &"gym_sauce", &"Gym Sauce", "DMG+", "+10% Flat Damage", r.COMMON, h.PASSIVE, s.DAMAGE, m.FLAT, 0.10)
	_reg_item(1, &"battery", &"Battery", "ASPD", "+8% Attack Speed", r.COMMON, h.PASSIVE, s.ATTACK_SPEED, m.ADDITION, 0.08)
	_reg_item(2, &"forbidden_juice", &"Forbidden Juice", "CRIT", "+10% Crit Chance", r.COMMON, h.PASSIVE, s.CRIT_CHANCE, m.FLAT, 0.10)
	_reg_item(3, &"oats", &"Oats", "HP+", "+25 Max HP", r.COMMON, h.PASSIVE, s.MAX_HP, m.FLAT, 25.0)
	_reg_item(4, &"medkit", &"Medkit", "REGN", "+45/min HP Regen", r.COMMON, h.PASSIVE, s.HP_REGEN, m.FLAT, 45.0)
	_reg_item(5, &"slippery_ring", &"Slippery Ring", "EVAS", "+15% raw Evasion", r.COMMON, h.PASSIVE, s.EVASION, m.FLAT, 0.15)
	_reg_item(6, &"turbo_socks", &"Turbo Socks", "MSPD", "+15% Move Speed", r.COMMON, h.PASSIVE, s.MOVE_SPEED, m.ADDITION, 0.15)
	_reg_item(7, &"clover", &"Clover", "LUCK", "+10% Luck", r.COMMON, h.PASSIVE, s.LUCK, m.FLAT, 0.10)
	_reg_item(8, &"time_bracelet", &"Time Bracelet", "XP+", "+8% XP Gain", r.COMMON, h.PASSIVE, s.XP_GAIN, m.ADDITION, 0.08)
	_reg_item(9, &"key", &"Key", "KEY", "Free chest chance 0.1*n/(0.1*n+1)", r.UNCOMMON, h.PASSIVE, s.GOLD_GAIN, m.FLAT, 0.10)
	_reg_item(10, &"wrench", &"Wrench", "WRCH", "Shrines +4% faster & +7.5% reward/copy", r.UNCOMMON, h.PASSIVE, s.GOLD_GAIN, m.FLAT, 0.04, 0.075)
	_reg_item(11, &"backpack", &"Backpack", "PROJ", "+1 Projectile Count", r.RARE, h.PASSIVE, s.PROJ_COUNT, m.FLAT, 1.0)
	_reg_item(12, &"credit_card_red", &"Credit Card (Red)", "CARD", "+2.5% Damage per chest opened/copy", r.RARE, h.PASSIVE, s.DAMAGE, m.ADDITION, 0.025)
	_reg_item(13, &"spiky_shield", &"Spiky Shield", "SPKY", "+10% Armor & +200*rawArmor Thorns/copy", r.EPIC, h.PASSIVE, s.ARMOR, m.FLAT, 0.10, 200.0)
	_reg_item(14, &"beefy_ring", &"Beefy Ring", "BEEF", "+10 Max HP & +0.2% Dmg/(MaxHP+Shield)/copy", r.EPIC, h.PASSIVE, s.MAX_HP, m.FLAT, 10.0, 0.002)

	# ON_HIT (12, IDs 15..26)
	_reg_item(15, &"tactical_glasses", &"Tactical Glasses", "GLAS", "+20% Dmg/copy vs enemies >90% HP", r.COMMON, h.ON_HIT, s.DAMAGE, m.ADDITION, 0.20, 0.90)
	_reg_item(16, &"moldy_cheese", &"Moldy Cheese", "PSN", "+40%*n Poison chance (5s)", r.COMMON, h.ON_HIT, s.DAMAGE, m.FLAT, 0.40, 5.0)
	_reg_item(17, &"boss_buster", &"Boss Buster", "BOSS", "+15% Dmg/copy vs Elites & Bosses", r.UNCOMMON, h.ON_HIT, s.ELITE_DMG, m.FLAT, 0.15)
	_reg_item(18, &"ice_crystal", &"Ice Crystal", "ICE", "Chance to Freeze up to 6s on hit", r.UNCOMMON, h.ON_HIT, s.DAMAGE, m.FLAT, 0.075, 0.75)
	_reg_item(19, &"brass_knuckles", &"Brass Knuckles", "KNUK", "+25% Dmg/copy within 8+2n m", r.RARE, h.ON_HIT, s.DAMAGE, m.FLAT, 0.25, 2.0)
	_reg_item(20, &"unstable_transfusion", &"Unstable Transfusion", "BLDM", "35%*n Bloodmark on hit", r.RARE, h.ON_HIT, s.DAMAGE, m.FLAT, 0.35, 0.75)
	_reg_item(21, &"spicy_meatball", &"Spicy Meatball", "MEAT", "25% proc blast for 65% hit dmg", r.LEGENDARY, h.ON_HIT, s.DAMAGE, m.FLAT, 0.25, 0.65)
	_reg_item(22, &"lightning_orb", &"Lightning Orb", "LORB", "3s Stun + 40%*n hit dmg in 8*Size", r.LEGENDARY, h.ON_HIT, s.DAMAGE, m.FLAT, 0.25, 0.40)
	_reg_item(23, &"dragonfire", &"Dragonfire", "DRGN", "Chance for 3s Burn + fire field", r.LEGENDARY, h.ON_HIT, s.DAMAGE, m.FLAT, 0.15, 0.50)
	_reg_item(24, &"bloody_cleaver", &"Bloody Cleaver", "CLVR", "50%*n Bloodmark; Lifesteal adds 1 Bloodmark", r.LEGENDARY, h.ON_HIT, s.LIFESTEAL, m.FLAT, 0.50, 0.75)
	_reg_item(25, &"big_bonk", &"Big Bonk", "BONK", "Rare (20+10(n-1))x nuke up to 5 mobs", r.LEGENDARY, h.ON_HIT, s.DAMAGE, m.FLAT, 0.02, 20.0)
	_reg_item(26, &"overpowered_lamp", &"Overpowered Lamp", "LAMP", "+1 extra on_hit item roll pass (cap 2)", r.LEGENDARY, h.ON_HIT, s.LUCK, m.FLAT, 1.0, 0.0, 2)

	# ON_CRIT (3, IDs 27..29)
	_reg_item(27, &"demon_blade", &"Demon Blade", "DBLD", "+1% Crit; 25%*n on_crit heal +2 HP", r.RARE, h.ON_CRIT, s.CRIT_CHANCE, m.FLAT, 0.01, 0.25)
	_reg_item(28, &"grandmas_secret_tonic", &"Grandma's Secret Tonic", "TONC", "+2% Crit; 50% crit blast 50% hit dmg", r.EPIC, h.ON_CRIT, s.CRIT_CHANCE, m.FLAT, 0.02, 0.50)
	_reg_item(29, &"giant_fork", &"Giant Fork", "FORK", "+15% Crit; 14%*n Megacrit (4+0.15n)x", r.LEGENDARY, h.ON_CRIT, s.CRIT_CHANCE, m.FLAT, 0.15, 0.14)

	# ON_KILL (4, IDs 30..33)
	_reg_item(30, &"borgar", &"Borgar", "BRGR", "(2+n)% kill heal drop 8% MaxHP + 10", r.UNCOMMON, h.ON_KILL, s.MAX_HP, m.FLAT, 0.02, 0.01)
	_reg_item(31, &"echo_shard", &"Echo Shard", "ECHO", "12%*n bonus XP shard on kill", r.RARE, h.ON_KILL, s.XP_GAIN, m.ADDITION, 0.12)
	_reg_item(32, &"demonic_soul", &"Demonic Soul", "SOUL", "+0.1% Dmg per kill (1000 cap/copy)", r.EPIC, h.ON_KILL, s.DAMAGE, m.ADDITION, 0.001, 1000.0)
	_reg_item(33, &"soul_harvester", &"Soul Harvester", "HRVT", "Fires 2 homing souls on kill (50m)", r.LEGENDARY, h.ON_KILL, s.DAMAGE, m.FLAT, 2.0, 1.75)

	# ON_SLIDE_JUMP (6, IDs 34..39)
	_reg_item(34, &"feathers", &"Feathers", "FTHR", "+1 jump, +15% height, +2.2 jump spd/copy", r.UNCOMMON, h.ON_SLIDE_JUMP, s.EXTRA_JUMPS, m.FLAT, 1.0, 2.2)
	_reg_item(35, &"golden_sneakers", &"Golden Sneakers", "SNKR", "0.1+0.05*(n-1) gold per meter moved", r.UNCOMMON, h.ON_SLIDE_JUMP, s.GOLD_GAIN, m.ADDITION, 0.10, 0.05)
	_reg_item(36, &"wax_rail", &"Wax Rail", "WAX", "Ramp slidehop >24 u/s: +25% Armor & +12% Crit (2.5s)", r.UNCOMMON, h.ON_SLIDE_JUMP, s.ARMOR, m.FLAT, 0.25, 0.12)
	_reg_item(37, &"turbo_skates", &"Turbo Skates", "SKTE", "Atk Spd scales with speed up to +40%/copy", r.EPIC, h.ON_SLIDE_JUMP, s.ATTACK_SPEED, m.ADDITION, 0.40)
	_reg_item(38, &"scarf", &"Scarf", "SCRF", "+50% Damage/copy while airborne", r.EPIC, h.ON_SLIDE_JUMP, s.DAMAGE, m.ADDITION, 0.50)
	_reg_item(39, &"dead_bob", &"Dead Bob", "BOB", "Every 14m moved summons ghost ally", r.EPIC, h.ON_SLIDE_JUMP, s.DURATION, m.ADDITION, 14.0, 10.0)

	# ON_DAMAGE_TAKEN (3, IDs 40..42)
	_reg_item(40, &"cactus", &"Cactus", "CACT", "Fires 2*n spikes dealing 5*n + Thorns", r.UNCOMMON, h.ON_DAMAGE_TAKEN, s.THORNS, m.FLAT, 2.0, 5.0)
	_reg_item(41, &"phantom_shroud", &"Phantom Shroud", "SHRD", "+5% Evasion; evade empowers next hit & speed", r.RARE, h.ON_DAMAGE_TAKEN, s.EVASION, m.FLAT, 0.05, 0.50)
	_reg_item(42, &"quins_mask", &"Quin's Mask", "QUIN", "+20 Thorns; 50% Thorns blast 50% dmg", r.EPIC, h.ON_DAMAGE_TAKEN, s.THORNS, m.FLAT, 20.0, 0.50)

	# PERIODIC (2, IDs 43..44)
	_reg_item(43, &"gas_mask", &"Gas Mask", "MASK", "+0.5% Armor & Overheal per poisoned foe", r.EPIC, h.PERIODIC, s.ARMOR, m.FLAT, 0.005, 0.005)
	_reg_item(44, &"holy_book", &"Holy Book", "BOOK", "+100 HP, +50 Regen, +25% Overheal; 1.5s heal blast", r.LEGENDARY, h.PERIODIC, s.MAX_HP, m.FLAT, 100.0, 1.5)
