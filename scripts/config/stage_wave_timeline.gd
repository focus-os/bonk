class_name StageWaveTimeline
extends Resource

const EVENT_NONE: int = 0
const EVENT_MINIBOSS: int = 1
const EVENT_SWARM: int = 2

@export var stage_name: String = "Forest"
@export var stage_duration_sec: float = 600.0
@export var event_times_sec: PackedFloat32Array = PackedFloat32Array([180.0, 240.0, 420.0, 480.0])
@export var event_types: PackedInt32Array = PackedInt32Array([1, 2, 2, 1])
@export var event_durations_sec: PackedFloat32Array = PackedFloat32Array([30.0, 30.0, 30.0, 30.0])
@export var event_cards: PackedStringArray = PackedStringArray(["", "goblin", "strong_goblin", ""])
@export var event_miniboss_base_hp: PackedFloat32Array = PackedFloat32Array([1000.0, 0.0, 0.0, 4500.0])
@export var event_banners: PackedStringArray = PackedStringArray([
	"MINIBOSS APPROACHING",
	"GOBLIN SWARM!",
	"STRONG GOBLIN SWARM!",
	"MINIBOSS APPROACHING",
])


static func build_forest_stage1() -> StageWaveTimeline:
	var tl := StageWaveTimeline.new()
	tl.stage_name = "Forest"
	tl.stage_duration_sec = 600.0
	tl.event_times_sec = PackedFloat32Array([180.0, 240.0, 420.0, 480.0])
	tl.event_types = PackedInt32Array([EVENT_MINIBOSS, EVENT_SWARM, EVENT_SWARM, EVENT_MINIBOSS])
	tl.event_durations_sec = PackedFloat32Array([30.0, 30.0, 30.0, 30.0])
	tl.event_cards = PackedStringArray(["", "goblin", "strong_goblin", ""])
	tl.event_miniboss_base_hp = PackedFloat32Array([1000.0, 0.0, 0.0, 4500.0])
	tl.event_banners = PackedStringArray([
		"MINIBOSS APPROACHING",
		"GOBLIN SWARM!",
		"STRONG GOBLIN SWARM!",
		"MINIBOSS APPROACHING",
	])
	return tl
