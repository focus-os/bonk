class_name BuildTypes
extends RefCounted

enum StatId {
	MAX_HP,
	HP_REGEN,
	OVERHEAL,
	SHIELD,
	ARMOR,
	EVASION,
	LIFESTEAL,
	THORNS,
	DAMAGE,
	CRIT_CHANCE,
	CRIT_DMG,
	ATTACK_SPEED,
	PROJ_COUNT,
	PROJ_BOUNCE,
	SIZE,
	PROJ_SPEED,
	DURATION,
	ELITE_DMG,
	KNOCKBACK,
	MOVE_SPEED,
	EXTRA_JUMPS,
	JUMP_HEIGHT,
	LUCK,
	DIFFICULTY,
	PICKUP_RANGE,
	XP_GAIN,
	GOLD_GAIN,
	COUNT,
}

enum ModType {
	FLAT,
	ADDITION,
	DAMAGE_TOME_MULT,
	MULTIPLICATION,
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
}

enum Archetype {
	PROJECTILE,
	MELEE_ARC,
	ORBITAL,
	GROUND_AOE,
	CHAIN_BEAM,
	RICOCHET,
}

enum TriggerHook {
	PASSIVE,
	ON_HIT,
	ON_CRIT,
	ON_KILL,
	ON_SLIDE_JUMP,
	ON_DAMAGE_TAKEN,
	PERIODIC,
	COUNT,
}

const RARITY_MULTS: Array[float] = [1.0, 1.2, 1.4, 1.6, 2.0]
const RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const RARITY_COLORS: Array[Color] = [
	Color(0.70, 0.74, 0.78, 1.0), # Common Gray
	Color(0.32, 0.86, 0.44, 1.0), # Uncommon Green
	Color(0.28, 0.62, 1.00, 1.0), # Rare Blue
	Color(0.74, 0.36, 0.96, 1.0), # Epic Purple
	Color(1.00, 0.80, 0.22, 1.0), # Legendary Gold
]

const STAT_NAMES: Array[String] = [
	"Max HP",
	"HP Regen",
	"Overheal",
	"Shield",
	"Armor",
	"Evasion",
	"Lifesteal",
	"Thorns",
	"Damage",
	"Crit Chance",
	"Crit Damage",
	"Attack Speed",
	"Projectiles",
	"Bounces",
	"Size",
	"Proj Speed",
	"Duration",
	"Elite Damage",
	"Knockback",
	"Move Speed",
	"Extra Jumps",
	"Jump Height",
	"Luck",
	"Difficulty",
	"Pickup Range",
	"XP Gain",
	"Gold Gain",
]


static func get_rarity_mult(rarity: int) -> float:
	var r: int = clampi(rarity, 0, RARITY_MULTS.size() - 1)
	return RARITY_MULTS[r]


static func get_rarity_name(rarity: int) -> String:
	var r: int = clampi(rarity, 0, RARITY_NAMES.size() - 1)
	return RARITY_NAMES[r]


static func get_rarity_color(rarity: int) -> Color:
	var r: int = clampi(rarity, 0, RARITY_COLORS.size() - 1)
	return RARITY_COLORS[r]


static func get_stat_name(stat_id: int) -> String:
	if stat_id >= 0 and stat_id < STAT_NAMES.size():
		return STAT_NAMES[stat_id]
	return "Stat"


static func is_integer_stat(stat_id: int) -> bool:
	return stat_id == StatId.PROJ_COUNT or stat_id == StatId.PROJ_BOUNCE or stat_id == StatId.EXTRA_JUMPS
