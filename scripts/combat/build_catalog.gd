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


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_register_weapons()
	_register_tomes()


static func get_weapon(id: StringName) -> WeaponData:
	ensure_initialized()
	return _weapons.get(id, null) as WeaponData


static func get_tome(id: StringName) -> TomeData:
	ensure_initialized()
	return _tomes.get(id, null) as TomeData


static func get_all_weapon_ids() -> Array[StringName]:
	ensure_initialized()
	return _weapon_order


static func get_all_tome_ids() -> Array[StringName]:
	ensure_initialized()
	return _tome_order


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
