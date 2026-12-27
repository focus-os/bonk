class_name CombatConfig
extends RefCounted

const MAX_ENEMIES: int = 300
const MAX_PROJECTILES: int = 120
const MAX_SPARKS: int = 160

const ENEMY_DEFAULTS: Dictionary = {
	"radius": 0.92,
	"speed": 6.2,
	"hp": 30.0,
	"contact_damage": 12.0,
	"knockback_decay": 9.0,
	"hp_scale_per_30s": 0.18,
	"speed_scale_per_min": 0.03,
	"speed_scale_max_mult": 1.25,
}

const BONK_BOLT: Dictionary = {
	"fire_interval": 0.44,
	"range": 24.0,
	"projectile_speed": 30.0,
	"damage": 20.0,
	"knockback": 17.0,
	"projectile_radius": 1.15,
	"pierce": 3,
}
