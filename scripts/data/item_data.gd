class_name ItemData
extends Resource

@export var id: int = 0
@export var item_key: StringName = &""
@export var display_name: StringName = &""
@export var short_tag: String = ""
@export var description: String = ""
@export var rarity: BuildTypes.Rarity = BuildTypes.Rarity.COMMON
@export var hook: BuildTypes.TriggerHook = BuildTypes.TriggerHook.PASSIVE
@export var stack_cap: int = 0
@export var stat_id: BuildTypes.StatId = BuildTypes.StatId.DAMAGE
@export var mod_type: BuildTypes.ModType = BuildTypes.ModType.FLAT
@export var param_a: float = 0.0
@export var param_b: float = 0.0
