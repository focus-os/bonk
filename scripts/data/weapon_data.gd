class_name WeaponData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var archetype: int = BuildTypes.Archetype.PROJECTILE
@export var base_damage: float = 10.0
@export var base_cooldown: float = 1.0
@export var proc_coeff: float = 1.0
@export var base_size: float = 1.0
@export var base_knockback: float = 1.0
@export var base_duration: float = 1.0
@export var base_proj_speed: float = 20.0
@export var base_bounces: int = 0
@export var max_range: float = 20.0
@export var needs_los: bool = true
@export var max_level: int = 40
@export var upgrade_stats: PackedInt32Array = PackedInt32Array()
@export var upgrade_common_values: PackedFloat32Array = PackedFloat32Array()
@export var color: Color = Color.WHITE

# Optional archetype-specific behavior metadata.
@export var stride_trigger_dist: float = 0.0
@export var base_proj_count: int = 1
@export var aoe_radius: float = 0.0
@export var slow_frac: float = 0.0
