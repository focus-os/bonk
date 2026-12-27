class_name CombatConfig
extends RefCounted

const MAX_ENEMIES: int = 300
const MAX_PROJECTILES: int = 120
const MAX_SPARKS: int = 160

const ENEMY_DEFAULTS: Dictionary = {
	"radius": 0.75,
	"speed": 6.2,
	"hp": 30.0,
	"contact_damage": 12.0,
	"knockback_decay": 9.0,
}

const BONK_BOLT: Dictionary = {
	"fire_interval": 0.42,
	"range": 26.0,
	"projectile_speed": 32.0,
	"damage": 18.0,
	"knockback": 12.0,
	"projectile_radius": 0.45,
}
