class_name EnemyArchetypeData
extends Resource

enum Role { SWARMER, RANGED_MAGE, BRUTE, MINIBOSS, GHOST, STAGE_BOSS }

@export var enemy_id: String = ""
@export var role: Role = Role.SWARMER
@export var pool_index: int = 0
@export var tint_id: int = 0
@export var base_hp: float = 12.0
@export var base_damage: float = 12.0
@export var base_speed: float = 5.2
@export var credit_cost: int = 1
@export var kb_resistance: float = 0.0
@export var radius: float = 0.84
@export var climb_speed_mult: float = 1.0
@export var is_flying: bool = false
@export var execute_immune: bool = false
@export var unlock_minute: float = 0.0
@export var vat_clip_rows: Vector3i = Vector3i(0, 12, 24)
@export var display_name: String = ""


static func _make(
	id: String,
	p_role: Role,
	p_pool_index: int,
	p_tint_id: int,
	p_base_hp: float,
	p_base_damage: float,
	p_base_speed: float,
	p_credit_cost: int,
	p_kb_res: float,
	p_radius: float,
	p_climb_mult: float,
	p_is_flying: bool,
	p_execute_immune: bool,
	p_unlock_min: float,
	p_clip_rows: Vector3i,
	p_display_name: String
) -> EnemyArchetypeData:
	var d := EnemyArchetypeData.new()
	d.enemy_id = id
	d.role = p_role
	d.pool_index = p_pool_index
	d.tint_id = p_tint_id
	d.base_hp = p_base_hp
	d.base_damage = p_base_damage
	d.base_speed = p_base_speed
	d.credit_cost = p_credit_cost
	d.kb_resistance = p_kb_res
	d.radius = p_radius
	d.climb_speed_mult = p_climb_mult
	d.is_flying = p_is_flying
	d.execute_immune = p_execute_immune
	d.unlock_minute = p_unlock_min
	d.vat_clip_rows = p_clip_rows
	d.display_name = p_display_name
	return d


static func build_forest_stage1_presets() -> Dictionary:
	return {
		"skeleton": _make(
			"skeleton", Role.SWARMER, 0, 0,
			12.0, 12.0, 5.6, 1, 0.0, 0.84, 1.0, false, false, 0.0,
			Vector3i(0, 12, 24), "Skeleton"
		),
		"mage": _make(
			"mage", Role.RANGED_MAGE, 1, 4,
			15.0, 24.0, 5.0, 2, 0.0, 0.62, 0.0, false, false, 0.5,
			Vector3i(0, 16, 32), "Arcane Mage"
		),
		"brute": _make(
			"brute", Role.BRUTE, 2, 6,
			32.0, 26.0, 4.4, 3, 1.8, 1.1, 0.45, false, false, 1.0,
			Vector3i(0, 16, 32), "Basalt Brute"
		),
		"stone_golem": _make(
			"stone_golem", Role.MINIBOSS, 3, 6,
			250.0, 40.0, 5.5, 0, 3.5, 1.35, 0.75, false, true, 3.0,
			Vector3i(0, 20, 40), "Stone Golem"
		),
		"chunkham": _make(
			"chunkham", Role.MINIBOSS, 3, 12,
			280.0, 40.0, 6.0, 0, 3.5, 1.4, 0.75, false, true, 8.0,
			Vector3i(0, 20, 40), "Chunkham the Terrible"
		),
	}
