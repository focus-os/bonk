class_name EnemyPool
extends Node3D

signal enemy_cast()
signal miniboss_spawned(boss_name: String)
signal miniboss_killed(boss_name: String, world_pos: Vector3)

const MAX_ENEMIES: int = 550

# Archetype pool indices (matches EnemyVatBaker).
const ARCH_SWARMER: int = EnemyVatBaker.ARCH_SWARMER
const ARCH_MAGE: int = EnemyVatBaker.ARCH_MAGE
const ARCH_BRUTE: int = EnemyVatBaker.ARCH_BRUTE
const ARCH_ELITE: int = EnemyVatBaker.ARCH_ELITE
const ARCH_GHOST: int = EnemyVatBaker.ARCH_GHOST
const ARCH_COUNT: int = EnemyVatBaker.ARCH_COUNT
const ARCH_CAPS: Array[int] = [240, 80, 60, 20, 400]

# Miniboss subtypes (Pool 3).
const SUBTYPE_NORMAL: int = 0
const SUBTYPE_STONE_GOLEM: int = 1
const SUBTYPE_CHUNKHAM: int = 2

# Elite modifiers (matches EnemyVatBaker.get_elite_rim_lut).
const ELITE_NONE: int = 0
const ELITE_OVERSHIELD: int = 1 # Cyan
const ELITE_HASTE: int = 2 # Lime
const ELITE_EXPLODER: int = 3 # Orange
const ELITE_CURSED: int = 4 # Crimson (Cursed / Miniboss)
const ELITE_UNLOCK_SEC: float = 45.0
const ELITE_CHANCE: float = 0.006
const ELITE_MAX_ACTIVE: int = 12
const MAGE_UNLOCK_SEC: float = 30.0
const BRUTE_UNLOCK_SEC: float = 60.0
const CARD_UNLOCK_INTERVAL_SEC: float = 60.0
const MINIBOSS_3M_SEC: float = 180.0
const MINIBOSS_8M_SEC: float = 480.0
const MINIBOSS_3M_BASE_HP: float = 1000.0
const MINIBOSS_8M_BASE_HP: float = 4500.0
const OVERSHIELD_DELAY_SEC: float = 5.0
const OVERSHIELD_REGEN_FRAC: float = 0.12

# Forest Stage 1 card IDs (zero string allocation during combat/steering).
const CARD_GOBLIN: int = 0
const CARD_SLIME: int = 1
const CARD_GHOUL: int = 2
const CARD_BEE: int = 3
const CARD_STRONG_GOBLIN: int = 4
const CARD_BOOMER_SPIDER: int = 5
const CARD_SKELETON: int = 6
const CARD_GOLEM: int = 7
const CARD_ARMORED_SKELETON: int = 8
const CARD_GOBLIN_TANK: int = 9
const CARD_MAGE: int = 10
const CARD_MINIBOSS: int = 11
const CARD_GHOST: int = 12

# 3D Behind-the-Shoulder Fairness Director constants.
const FAIRNESS_INTERVAL: float = 0.10
const TOKEN_CAP_EARLY: int = 4
const TOKEN_CAP_LATE: int = 6
const TOKEN_LATE_TIME_SEC: float = 360.0
const TOKEN_CAND_RADIUS: float = 10.0
const TOKEN_CAND_TOP_K: int = 8
const ORBIT_MIN_DIST: float = 2.6
const ORBIT_MAX_DIST: float = 3.4
const REAR_CONE_COS: float = 0.57
const REAR_DAMP_DIST: float = 14.0
const REAR_SPEED_MULT: float = 0.82
const REAR_ATTACK_COOLDOWN: float = 0.55
const REAR_THREAT_MAX_DIST: float = 12.0
const REAR_THREAT_AMBER_DIST: float = 10.0
const REAR_THREAT_URGENT_SEC: float = 0.35
const REAR_THREAT_MAX_EXPORT: int = 4
const HARD_SEP_FODDER: float = 1.15
const HARD_SEP_HEAVY: float = 2.2
const HIT_FREEZE_DURATION: float = 0.033
const KB_EASE_DURATION: float = 0.14

# Analytical 3-state vertical brain.
const STATE_CHASE: int = 0
const STATE_CLIMB: int = 1
const STATE_DROP: int = 2
const STATE_ATTACK: int = 3

# Distance-staggered physics & rendering thresholds.
const NEAR_DIST_SQ: float = 45.0 * 45.0 # 2025.0 (stride 1, 60 Hz)
const MID_DIST_SQ: float = 110.0 * 110.0 # 12100.0 (stride 2, 30 Hz)
const FAR_DIST_SQ: float = 140.0 * 140.0 # 19600.0 (stride 4, 15 Hz; >140m silent forward-flank teleport)
const CULL_DIST_SQ: float = 195.0 * 195.0 # 38025.0
const SHADOW_DIST_SQ: float = 130.0 * 130.0 # 16900.0
const TELEPORT_MIN_DIST: float = 45.0
const TELEPORT_MAX_DIST: float = 85.0
const TELEPORT_MAX_DY: float = 22.0
const TELEPORT_CLIFF_MARGIN: float = 2.2

var _palette_lut_cache: PackedColorArray = EnemyVatBaker.get_palette_lut()
var _last_killed_color: Color = Color(1.0, 0.96, 0.88, 1.0)
var e_hit_pop: PackedFloat32Array = PackedFloat32Array()

# Vertical physics constants (zero Jolt ground raycasts).
const CLIMB_TRIGGER_DY: float = 0.85
const DROP_TRIGGER_DY: float = 1.50
const MANTLE_MARGIN_Y: float = 0.15
const MANTLE_STEP_FORWARD: float = 0.60
const CLIMB_SPEED_MULT: float = 0.92
const CLIMB_HORIZ_MULT: float = 0.25
const DROP_GRAVITY: float = 28.0
const GHOST_HOVER_OFFSET: float = 1.20
const FLANK_OFFSET_MAX_RAD: float = deg_to_rad(22.0)

# Separation / pile-up hop tuning.
const SEP_MAX_NEIGHBORS: int = 8
const SEP_VERTICAL_TOL: float = 1.2
const SEP_RADIUS_RATIO: float = 0.72
const PILEUP_NEIGHBOR_COUNT: int = 4
const PILEUP_HOP_VY: float = 4.5

# Paced local enemy budget (Stage 1 wave pacing).
const BUDGET_MIN1_START: float = 22.0
const BUDGET_MIN1_END: float = 28.0
const BUDGET_MIN2_TARGET: float = 38.0
const BUDGET_MIN3_END: float = 46.0
const BUDGET_LATE_5MIN: float = 66.0

var run_skeleton_kills: int = 0
var run_poison_procs: int = 0
const BUDGET_MAX_CAP: float = 105.0
const MAX_REGULAR_SPAWNS_PER_SEC: int = 8
const MAX_SPAWNS_PER_TICK: int = 8

# Forward/flank spawn director tuning.
const TETHER_SCAN_INTERVAL: float = 0.35
const TETHER_MAX_DIST: float = 60.0
const TETHER_RELOCATE_PER_TICK: int = 3
const FORWARD_SPAWN_CHANCE: float = 0.78
const FORWARD_SPAWN_MIN_DIST: float = 30.0
const FORWARD_SPAWN_MAX_DIST: float = 52.0
const FORWARD_SPAWN_HALF_ARC_DEG: float = 82.0
const FLANK_SPAWN_MIN_DIST: float = 30.0
const FLANK_SPAWN_MAX_DIST: float = 52.0
const MAX_SPAWN_SLOPE_DEG: float = 32.0
const SPAWN_MIN_CLEAR_DIST: float = 24.0
const PLAYER_MOVING_SPEED_THRESH: float = 1.2

const HIT_FLASH_DURATION: float = 0.06
const PLAYER_CONTACT_RADIUS: float = 0.55
const VERTICAL_HIT_TOLERANCE: float = 2.4
const FLOOR_MAX_ANGLE_DEG: float = 48.0

# Milestone 1.50f-3a 2 Hz Status Effects constants.
const DEBUFF_TICK_INTERVAL: float = 0.5
const POISON_BASE_TICKS: int = 10 # 5.0 s at 2 Hz
const FREEZE_STUN_MAX_PROCS: int = 15
const PLAGUE_MIASMA_RADIUS: float = 6.5
const EXECUTE_IMMUNE_HP_FRAC: float = 0.02
const MIASMA_QUEUE_CAP: int = 32

const VAT_SHADER_PATH: String = "res://shaders/enemy_vat_ps1.gdshader"
const MULTIMESH_CUSTOM_AABB := AABB(Vector3(-320.0, -40.0, -320.0), Vector3(640.0, 200.0, 640.0))

# Canonical 550-enemy zero-node SoA buffers.
var e_pos: PackedVector3Array = PackedVector3Array()
var e_prev_pos: PackedVector3Array = PackedVector3Array()
var e_vel: PackedVector3Array = PackedVector3Array()
var e_hp: PackedFloat32Array = PackedFloat32Array()
var e_max_hp: PackedFloat32Array = PackedFloat32Array()
var e_speed: PackedFloat32Array = PackedFloat32Array()
var e_kb_res: PackedFloat32Array = PackedFloat32Array()
var e_hit_flash: PackedFloat32Array = PackedFloat32Array()
var e_anim_t: PackedFloat32Array = PackedFloat32Array()
var e_yaw: PackedFloat32Array = PackedFloat32Array()
var e_scale: PackedFloat32Array = PackedFloat32Array()
var e_rim_pulse: PackedFloat32Array = PackedFloat32Array()
var e_arch: PackedByteArray = PackedByteArray()
var e_state: PackedByteArray = PackedByteArray()
var e_flags: PackedByteArray = PackedByteArray() # bits 0..3 = tint_id, bits 4..6 = elite_mod
var e_last_tick: PackedInt32Array = PackedInt32Array()
var e_tick_stride: PackedInt32Array = PackedInt32Array()

# Milestone 1.50e-2 archetype / elite / miniboss SoA buffers.
var e_shield: PackedFloat32Array = PackedFloat32Array()
var e_max_shield: PackedFloat32Array = PackedFloat32Array()
var e_shield_delay: PackedFloat32Array = PackedFloat32Array()
var e_atk_cd: PackedFloat32Array = PackedFloat32Array()
var e_atk2_cd: PackedFloat32Array = PackedFloat32Array()
var e_windup: PackedFloat32Array = PackedFloat32Array()
var e_subtype: PackedByteArray = PackedByteArray()
var e_elite_mod: PackedByteArray = PackedByteArray()
var e_damage: PackedFloat32Array = PackedFloat32Array()

# Milestone 1.50f-1a Fairness Director / Hit-Freeze / Cubic KB / Flying SoA buffers.
var e_hit_freeze: PackedFloat32Array = PackedFloat32Array()
var e_kb_timer: PackedFloat32Array = PackedFloat32Array()
var e_kb_vx: PackedFloat32Array = PackedFloat32Array()
var e_kb_vz: PackedFloat32Array = PackedFloat32Array()
var e_has_token: PackedByteArray = PackedByteArray()
var e_is_flying: PackedByteArray = PackedByteArray()
var e_card_id: PackedByteArray = PackedByteArray()
var e_stun_timer: PackedFloat32Array = PackedFloat32Array()

# Milestone 1.50f-3a 2 Hz Status Effects SoA buffers.
var e_poison_stacks: PackedInt32Array = PackedInt32Array()
var e_poison_ticks: PackedInt32Array = PackedInt32Array()
var e_burn_ticks: PackedInt32Array = PackedInt32Array()
var e_freeze_ticks: PackedInt32Array = PackedInt32Array()
var e_freeze_procs: PackedInt32Array = PackedInt32Array()
var e_stun_ticks: PackedInt32Array = PackedInt32Array()
var e_stun_procs: PackedInt32Array = PackedInt32Array()
var e_bloodmark_dmg: PackedFloat32Array = PackedFloat32Array()
var _debuff_accum: float = 0.0
var _plague_miasma_active: bool = false
var _in_miasma_spread: bool = false
var _miasma_q_count: int = 0
var _miasma_q_pos: PackedVector3Array = PackedVector3Array()
var _miasma_q_stacks: PackedInt32Array = PackedInt32Array()

# Preserved public SoA fields consumed by projectile_pool.gd and legacy helpers.
var pos_x: PackedFloat32Array = PackedFloat32Array()
var pos_y: PackedFloat32Array = PackedFloat32Array()
var pos_z: PackedFloat32Array = PackedFloat32Array()
var vel_x: PackedFloat32Array = PackedFloat32Array()
var vel_z: PackedFloat32Array = PackedFloat32Array()
var kb_x: PackedFloat32Array = PackedFloat32Array()
var kb_z: PackedFloat32Array = PackedFloat32Array()
var hp: PackedFloat32Array = PackedFloat32Array()
var flash_timer: PackedFloat32Array = PackedFloat32Array()
var hop_phase: PackedFloat32Array = PackedFloat32Array()
var aura_hit_cd: PackedFloat32Array = PackedFloat32Array()
var stuck_timer: PackedFloat32Array = PackedFloat32Array()
var scramble_timer: PackedFloat32Array = PackedFloat32Array()
var scramble_vy: PackedFloat32Array = PackedFloat32Array()
var enemy_uid: PackedInt32Array = PackedInt32Array()

var active_count: int = 0
var elapsed_time: float = 0.0
var sim_tick: int = 0
var _next_uid: int = 1
var stage_difficulty: float = 0.0
var _synced_stage_difficulty: float = 0.0

# Last killed metadata read synchronously by main._on_enemy_killed().
var last_killed_is_elite: bool = false
var last_killed_is_miniboss: bool = false
var last_killed_name: String = ""
var first_elite_bonus_pending: bool = false
var _first_elite_killed: bool = false

# Director telemetry.
var last_relocate_count: int = 0
var total_relocated_count: int = 0
var total_forward_placements: int = 0
var total_flank_placements: int = 0
var total_scramble_triggers: int = 0
var last_director_event: Dictionary = {}

var spatial_grid: SpatialGrid
var hazard_pool: EnemyHazardPool = null
var _spawn_director: SpawnDirector = SpawnDirector.new()
var _presets: Dictionary = EnemyArchetypeData.build_forest_stage1_presets()
var _miniboss_order: Array[int] = [SUBTYPE_STONE_GOLEM, SUBTYPE_CHUNKHAM]
var _miniboss_spawn_events_fired: int = 0
var _miniboss_3m_spawned: bool = false
var _miniboss_8m_spawned: bool = false

# Authentic Forest Stage 1 card unlock progression (Pool 1 Mages shelved for Stage 2).
var _unlocked_cards: Array[String] = ["goblin"]
var _next_card_unlock_sec: float = CARD_UNLOCK_INTERVAL_SEC

# Fairness Director state & zero-alloc scratch buffers.
var _fairness_timer: float = 0.0
var _active_tokens_used: int = 0
var _rear_attack_cd: float = 0.0
var _token_cand_idx: PackedInt32Array = PackedInt32Array()
var _token_cand_score: PackedFloat32Array = PackedFloat32Array()
var _rear_dist_buf: PackedFloat32Array = PackedFloat32Array()
var _rear_ang_buf: PackedFloat32Array = PackedFloat32Array()
var _rear_urg_buf: PackedFloat32Array = PackedFloat32Array()

var _arch_mmis: Array[MultiMeshInstance3D] = []
var _arch_mms: Array[MultiMesh] = []
var _arch_mats: Array[ShaderMaterial] = []
var _arch_meshes: Array[ArrayMesh] = []
var _mm_bufs: Array[PackedFloat32Array] = []
var _vis_counts: PackedInt32Array = PackedInt32Array()
var _vat_bytes_total: int = 0
var _warmup_bufs: Array[PackedFloat32Array] = []
var _swarmer_far_buf: PackedInt32Array = PackedInt32Array()

var _sep_buf: PackedInt32Array = PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _spawn_timer: float = 0.0
var _tether_timer: float = TETHER_SCAN_INTERVAL
var _regular_spawn_window_timer: float = 0.0
var _regular_spawns_this_window: int = 0
var _has_prev_player_pos: bool = false
var _prev_player_pos: Vector3 = Vector3.ZERO
var _smoothed_player_vel_xz: Vector2 = Vector2.ZERO
var _last_player_fwd: Vector2 = Vector2(0.0, -1.0)
var _last_player_moving: bool = false

var _enemy_radius: float = float(CombatConfig.ENEMY_DEFAULTS["radius"])
var _enemy_speed: float = float(CombatConfig.ENEMY_DEFAULTS["speed"])
var _enemy_max_hp: float = float(CombatConfig.ENEMY_DEFAULTS["hp"])
var _contact_damage: float = float(CombatConfig.ENEMY_DEFAULTS["contact_damage"])
var _knockback_decay: float = float(CombatConfig.ENEMY_DEFAULTS["knockback_decay"])


func _init() -> void:
	_allocate()


func _ready() -> void:
	_rng.seed = 918273
	_shuffle_miniboss_order()
	_build_multimeshes()
	_sync_multimesh_counts()


func set_hazard_pool(pool: EnemyHazardPool) -> void:
	hazard_pool = pool


func get_spawn_director() -> SpawnDirector:
	if _spawn_director == null:
		_spawn_director = SpawnDirector.new()
	return _spawn_director


func set_spawn_director(director: SpawnDirector) -> void:
	_spawn_director = director if director != null else SpawnDirector.new()
	stage_difficulty = _spawn_director.difficulty
	_synced_stage_difficulty = stage_difficulty


func _shuffle_miniboss_order() -> void:
	_miniboss_order = [SUBTYPE_STONE_GOLEM, SUBTYPE_CHUNKHAM]
	if _rng.randf() < 0.5:
		_miniboss_order = [SUBTYPE_CHUNKHAM, SUBTYPE_STONE_GOLEM]


func _allocate() -> void:
	var cap: int = MAX_ENEMIES
	e_pos.resize(cap)
	e_prev_pos.resize(cap)
	e_vel.resize(cap)
	e_hp.resize(cap)
	e_max_hp.resize(cap)
	e_speed.resize(cap)
	e_kb_res.resize(cap)
	e_hit_flash.resize(cap)
	e_anim_t.resize(cap)
	e_yaw.resize(cap)
	e_scale.resize(cap)
	e_rim_pulse.resize(cap)
	e_arch.resize(cap)
	e_state.resize(cap)
	e_flags.resize(cap)
	e_last_tick.resize(cap)
	e_tick_stride.resize(cap)

	e_shield.resize(cap)
	e_max_shield.resize(cap)
	e_shield_delay.resize(cap)
	e_atk_cd.resize(cap)
	e_atk2_cd.resize(cap)
	e_windup.resize(cap)
	e_subtype.resize(cap)
	e_elite_mod.resize(cap)
	e_damage.resize(cap)

	e_hit_freeze.resize(cap)
	e_hit_pop.resize(cap)
	e_kb_timer.resize(cap)
	e_kb_vx.resize(cap)
	e_kb_vz.resize(cap)
	e_has_token.resize(cap)
	e_is_flying.resize(cap)
	e_card_id.resize(cap)
	e_stun_timer.resize(cap)

	e_poison_stacks.resize(cap)
	e_poison_ticks.resize(cap)
	e_burn_ticks.resize(cap)
	e_freeze_ticks.resize(cap)
	e_freeze_procs.resize(cap)
	e_stun_ticks.resize(cap)
	e_stun_procs.resize(cap)
	e_bloodmark_dmg.resize(cap)
	_miasma_q_pos.resize(MIASMA_QUEUE_CAP)
	_miasma_q_stacks.resize(MIASMA_QUEUE_CAP)

	pos_x.resize(cap)
	pos_y.resize(cap)
	pos_z.resize(cap)
	vel_x.resize(cap)
	vel_z.resize(cap)
	kb_x.resize(cap)
	kb_z.resize(cap)
	hp.resize(cap)
	flash_timer.resize(cap)
	hop_phase.resize(cap)
	aura_hit_cd.resize(cap)
	stuck_timer.resize(cap)
	scramble_timer.resize(cap)
	scramble_vy.resize(cap)
	enemy_uid.resize(cap)

	_token_cand_idx.resize(TOKEN_CAND_TOP_K)
	_token_cand_score.resize(TOKEN_CAND_TOP_K)
	_rear_dist_buf.resize(REAR_THREAT_MAX_EXPORT)
	_rear_ang_buf.resize(REAR_THREAT_MAX_EXPORT)
	_rear_urg_buf.resize(REAR_THREAT_MAX_EXPORT)
	_sep_buf.resize(32)
	_swarmer_far_buf.resize(cap)
	_vis_counts.resize(ARCH_COUNT)
	_vis_counts.fill(0)
	active_count = 0
	spatial_grid = SpatialGrid.new(cap)


func get_active_count() -> int:
	return active_count


func get_active_positions_ref() -> PackedVector3Array:
	return e_pos


func get_vat_bytes_total() -> int:
	return _vat_bytes_total


func _build_multimeshes() -> void:
	var baked: Dictionary = EnemyVatBaker.bake_all()
	var albedo_tex: ImageTexture = baked["albedo_tex"] as ImageTexture
	var archetypes: Array = baked["archetypes"] as Array
	_vat_bytes_total = int(baked["total_vat_bytes"])

	var shader: Shader = load(VAT_SHADER_PATH) as Shader
	var palette_lut: PackedColorArray = EnemyVatBaker.get_palette_lut()
	var rim_lut: PackedColorArray = EnemyVatBaker.get_elite_rim_lut()

	_arch_mmis.clear()
	_arch_mms.clear()
	_arch_mats.clear()
	_arch_meshes.clear()
	_mm_bufs.clear()
	_warmup_bufs.clear()

	for arch: int in range(ARCH_COUNT):
		var data: Dictionary = archetypes[arch] as Dictionary
		var mesh: ArrayMesh = data["mesh"] as ArrayMesh
		var vat_tex: Texture2D = data["vat_tex"] as Texture2D
		var arch_albedo: Texture2D = data.get("albedo_tex", albedo_tex) as Texture2D
		var cap: int = ARCH_CAPS[arch]

		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("vat_tex", vat_tex)
		mat.set_shader_parameter("albedo_tex", arch_albedo)
		mat.set_shader_parameter("bbox_min", data["bbox_min"] as Vector3)
		mat.set_shader_parameter("bbox_size", data["bbox_size"] as Vector3)
		mat.set_shader_parameter("palette_lut", palette_lut)
		mat.set_shader_parameter("elite_rim_lut", rim_lut)

		# 16-float stride: 12 row-major Transform3D + 4 INSTANCE_CUSTOM floats.
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = cap
		mm.visible_instance_count = 0
		mm.custom_aabb = MULTIMESH_CUSTOM_AABB

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "EnemyVatMM_%d" % arch
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

		var buf := PackedFloat32Array()
		buf.resize(cap * 16)
		var warm := PackedFloat32Array()
		warm.resize(cap * 16)

		_arch_meshes.append(mesh)
		_arch_mats.append(mat)
		_arch_mms.append(mm)
		_arch_mmis.append(mmi)
		_mm_bufs.append(buf)
		_warmup_bufs.append(warm)


func get_skeleton_mesh() -> ArrayMesh:
	return _arch_meshes[0] if not _arch_meshes.is_empty() else null


func get_skeleton_material() -> ShaderMaterial:
	return _arch_mats[0] if not _arch_mats.is_empty() else null


func prepare_warmup(front_pos: Vector3) -> void:
	for arch: int in range(_arch_mms.size()):
		var mm: MultiMesh = _arch_mms[arch]
		if mm == null:
			continue
		var wb: PackedFloat32Array = _warmup_bufs[arch]
		wb[0] = 0.002; wb[1] = 0.0; wb[2] = 0.0; wb[3] = front_pos.x
		wb[4] = 0.0; wb[5] = 0.002; wb[6] = 0.0; wb[7] = front_pos.y
		wb[8] = 0.0; wb[9] = 0.0; wb[10] = 0.002; wb[11] = front_pos.z
		wb[12] = 0.0; wb[13] = 0.0; wb[14] = float(arch & 15); wb[15] = 0.0
		RenderingServer.multimesh_set_buffer(mm.get_rid(), wb)
		mm.visible_instance_count = 1


func finish_warmup() -> void:
	_sync_multimesh_counts()


func get_scaled_enemy_hp() -> float:
	var dir: SpawnDirector = get_spawn_director()
	if absf(stage_difficulty - _synced_stage_difficulty) > 0.00001:
		dir.add_difficulty(stage_difficulty - _synced_stage_difficulty)
		_synced_stage_difficulty = stage_difficulty
	return dir.calc_enemy_hp(7.0, false, false, false)


func get_scaled_enemy_speed() -> float:
	var per_min: float = float(CombatConfig.ENEMY_DEFAULTS["speed_scale_per_min"])
	var max_mult: float = float(CombatConfig.ENEMY_DEFAULTS["speed_scale_max_mult"])
	var mult: float = minf(1.0 + per_min * (maxf(elapsed_time, 0.0) / 60.0), max_mult)
	return _enemy_speed * mult


func _sync_multimesh_counts() -> void:
	for arch: int in range(_arch_mms.size()):
		if _arch_mms[arch] != null:
			_arch_mms[arch].visible_instance_count = _vis_counts[arch]


func get_desired_enemy_budget(t_sec: float = -1.0) -> int:
	if t_sec < 0.0:
		return get_spawn_director().get_target_and_cap().x
	var t: float = maxf(t_sec, 0.0)
	if t <= 60.0:
		return int(round(lerpf(BUDGET_MIN1_START, BUDGET_MIN1_END, t / 60.0)))
	if t <= 120.0:
		return int(round(lerpf(BUDGET_MIN1_END, BUDGET_MIN2_TARGET, (t - 60.0) / 60.0)))
	if t <= 180.0:
		return int(round(lerpf(BUDGET_MIN2_TARGET, BUDGET_MIN3_END, (t - 120.0) / 60.0)))
	if t <= 300.0:
		return int(round(lerpf(BUDGET_MIN3_END, BUDGET_LATE_5MIN, (t - 180.0) / 120.0)))
	return int(round(lerpf(BUDGET_LATE_5MIN, BUDGET_MAX_CAP, clampf((t - 300.0) / 120.0, 0.0, 1.0))))


func get_player_velocity_xz() -> Vector2:
	return _smoothed_player_vel_xz


func get_floor_max_angle_deg() -> float:
	return FLOOR_MAX_ANGLE_DEG


func is_execute_immune(idx: int) -> bool:
	if idx < 0 or idx >= active_count:
		return false
	var arch: int = e_arch[idx]
	if arch == ARCH_ELITE:
		return true
	if arch == ARCH_GHOST and (e_flags[idx] & 15) >= 12:
		return true
	return false


func reset_pool(is_retry: bool = true) -> void:
	active_count = 0
	elapsed_time = 0.0
	sim_tick = 0
	_next_uid = 1
	_spawn_timer = 0.25
	_tether_timer = TETHER_SCAN_INTERVAL
	_regular_spawn_window_timer = 0.0
	_regular_spawns_this_window = 0
	_has_prev_player_pos = false
	_prev_player_pos = Vector3.ZERO
	_smoothed_player_vel_xz = Vector2.ZERO
	_last_player_fwd = Vector2(0.0, -1.0)
	_last_player_moving = false
	_miniboss_spawn_events_fired = 0
	_miniboss_3m_spawned = false
	_miniboss_8m_spawned = false
	last_director_event = {}
	var dir: SpawnDirector = get_spawn_director()
	dir.reset_for_stage(0 if is_retry else dir.stage_idx, is_retry)
	stage_difficulty = dir.difficulty
	_synced_stage_difficulty = stage_difficulty
	_shuffle_miniboss_order()
	_unlocked_cards.clear()
	_unlocked_cards.append("goblin")
	_next_card_unlock_sec = CARD_UNLOCK_INTERVAL_SEC
	_fairness_timer = 0.0
	_active_tokens_used = 0
	_rear_attack_cd = 0.0
	e_hit_freeze.fill(0.0)
	e_hit_pop.fill(0.0)
	e_kb_timer.fill(0.0)
	e_kb_vx.fill(0.0)
	e_kb_vz.fill(0.0)
	e_has_token.fill(0)
	e_is_flying.fill(0)
	e_card_id.fill(0)
	e_stun_timer.fill(0.0)
	e_poison_stacks.fill(0)
	e_poison_ticks.fill(0)
	e_burn_ticks.fill(0)
	e_freeze_ticks.fill(0)
	e_freeze_procs.fill(0)
	e_stun_ticks.fill(0)
	e_stun_procs.fill(0)
	e_bloodmark_dmg.fill(0.0)
	_debuff_accum = 0.0
	_plague_miasma_active = false
	_in_miasma_spread = false
	_miasma_q_count = 0
	last_killed_is_elite = false
	last_killed_is_miniboss = false
	last_killed_name = ""
	first_elite_bonus_pending = false
	_first_elite_killed = false
	last_relocate_count = 0
	total_relocated_count = 0
	total_forward_placements = 0
	total_flank_placements = 0
	total_scramble_triggers = 0
	run_skeleton_kills = 0
	run_poison_procs = 0
	_vis_counts.fill(0)
	spatial_grid.clear()
	_sync_multimesh_counts()


func on_resume_from_pause() -> void:
	_spawn_timer = maxf(_spawn_timer, 0.55)
	_tether_timer = TETHER_SCAN_INTERVAL
	_regular_spawn_window_timer = 0.0
	_regular_spawns_this_window = 0
	_has_prev_player_pos = false
	_smoothed_player_vel_xz = Vector2.ZERO


func rebuild_grid() -> void:
	spatial_grid.rebuild(e_pos, active_count)


static func _arch_radius(arch: int) -> float:
	match arch:
		ARCH_MAGE: return 0.62
		ARCH_BRUTE: return 1.10
		ARCH_ELITE: return 1.38
		ARCH_GHOST: return 0.56
		_: return 0.84


static func _arch_shadow_radius(arch: int) -> float:
	match arch:
		ARCH_MAGE: return 0.72
		ARCH_BRUTE: return 1.32
		ARCH_ELITE: return 1.65
		ARCH_GHOST: return 0.68
		_: return 1.14


static func _arch_scale_default(arch: int) -> float:
	match arch:
		ARCH_MAGE: return 1.05
		ARCH_BRUTE: return 1.14
		ARCH_ELITE: return 1.45
		ARCH_GHOST: return 1.00
		_: return 1.82 # ~1.75m skeleton * 1.82 = ~3.19m (1.5x Gladius 2.125m)


static func _compute_vat_row(arch: int, state: int, anim_t: float) -> int:
	var frame_f: float = floor(anim_t * EnemyVatBaker.FPS)
	match arch:
		ARCH_SWARMER:
			var fi: int = int(frame_f) % 12
			if state == STATE_CLIMB: return 12 + fi
			if state == STATE_ATTACK: return 24 + fi
			return fi
		ARCH_MAGE:
			var fi: int = int(frame_f) % 16
			if state == STATE_ATTACK: return 32 + fi
			if state == STATE_CLIMB: return 16 + fi
			return fi
		ARCH_BRUTE:
			var fi: int = int(frame_f) % 16
			if state == STATE_CLIMB: return 16 + fi
			if state == STATE_ATTACK: return 32 + fi
			return fi
		ARCH_ELITE:
			var fi: int = int(frame_f) % 20
			if state == STATE_CLIMB: return 20 + fi
			if state == STATE_ATTACK: return 40 + fi
			return fi
		ARCH_GHOST:
			var fi: int = int(frame_f) % 12
			if state == STATE_ATTACK: return 12 + fi
			return fi
	return 0


func _miniboss_name_for_subtype(subtype: int) -> String:
	if subtype == SUBTYPE_STONE_GOLEM:
		var p: EnemyArchetypeData = _presets.get("stone_golem") as EnemyArchetypeData
		return p.display_name if p != null else "Stone Golem"
	if subtype == SUBTYPE_CHUNKHAM:
		var p: EnemyArchetypeData = _presets.get("chunkham") as EnemyArchetypeData
		return p.display_name if p != null else "Chunkham the Terrible"
	return "Miniboss"


func _count_active_elites() -> int:
	var count: int = 0
	for i: int in range(active_count):
		if e_elite_mod[i] > 0 and e_subtype[i] == SUBTYPE_NORMAL:
			count += 1
	return count


func is_elite_or_miniboss(idx: int) -> bool:
	if idx < 0 or idx >= active_count:
		return false
	return e_elite_mod[idx] > 0 or (e_arch[idx] == ARCH_ELITE and e_subtype[idx] > 0)


func get_active_miniboss_info() -> Dictionary:
	for i: int in range(active_count):
		if e_arch[i] == ARCH_ELITE and e_subtype[i] > 0:
			return {
				"active": true,
				"name": _miniboss_name_for_subtype(e_subtype[i]),
				"hp": e_hp[i],
				"max_hp": e_max_hp[i],
				"shield": e_shield[i],
				"max_shield": e_max_shield[i],
				"pos": e_pos[i],
			}
	return {"active": false}


static func _card_key_to_id(card_key: String) -> int:
	match card_key:
		"goblin": return CARD_GOBLIN
		"slime": return CARD_SLIME
		"ghoul": return CARD_GHOUL
		"bee": return CARD_BEE
		"strong_goblin": return CARD_STRONG_GOBLIN
		"boomer_spider": return CARD_BOOMER_SPIDER
		"skeleton": return CARD_SKELETON
		"golem": return CARD_GOLEM
		"armored_skeleton": return CARD_ARMORED_SKELETON
		"goblin_tank": return CARD_GOBLIN_TANK
		"mage": return CARD_MAGE
		"stone_golem", "chunkham": return CARD_MINIBOSS
		_: return CARD_GOBLIN


func _hard_sep_radius(idx: int) -> float:
	var arch: int = e_arch[idx]
	var cid: int = e_card_id[idx]
	if arch == ARCH_BRUTE or arch == ARCH_ELITE or cid == CARD_GOLEM or cid == CARD_GOBLIN_TANK:
		return HARD_SEP_HEAVY
	return HARD_SEP_FODDER


func _release_token(idx: int) -> void:
	if idx < 0 or idx >= active_count:
		return
	var held: int = int(e_has_token[idx])
	if held > 0:
		_active_tokens_used = maxi(_active_tokens_used - held, 0)
		e_has_token[idx] = 0


func _unlock_next_forest_card() -> void:
	const POOL_ORDER: Array[String] = [
		"slime", "ghoul", "bee", "strong_goblin", "boomer_spider", "skeleton",
		"golem", "armored_skeleton", "goblin_tank"
	]
	var eligible: Array[String] = []
	for key: String in POOL_ORDER:
		if _unlocked_cards.has(key):
			continue
		var p: EnemyArchetypeData = _presets.get(key) as EnemyArchetypeData
		if p != null and elapsed_time >= p.unlock_minute * 60.0:
			eligible.append(key)
	if eligible.is_empty():
		return
	var pick: String = eligible[_rng.randi_range(0, eligible.size() - 1)]
	_unlocked_cards.append(pick)


func _pick_spawn_card() -> String:
	if _unlocked_cards.is_empty():
		return "goblin"
	return _unlocked_cards[_rng.randi_range(0, _unlocked_cards.size() - 1)]


func _pick_spawn_arch() -> int:
	# Pool 1 Ranged Mages are shelved for Stage 2; Forest Stage 1 uses melee Pool 0/2 only.
	var key: String = _pick_spawn_card()
	var p: EnemyArchetypeData = _presets.get(key) as EnemyArchetypeData
	if p != null:
		return p.pool_index
	return ARCH_SWARMER


func spawn_at(
	x: float,
	z: float,
	arch: int = ARCH_SWARMER,
	subtype: int = SUBTYPE_NORMAL,
	elite_mod_override: int = -1,
	card_key: String = "",
	miniboss_hp_override: float = -1.0,
	is_swarm_unit: bool = false
) -> int:
	if active_count >= MAX_ENEMIES:
		return -1
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.0
	var dist_sq: float = x * x + z * z
	if dist_sq > max_r * max_r:
		var sc_clamp: float = max_r / sqrt(dist_sq)
		x *= sc_clamp
		z *= sc_clamp

	var clamped_arch: int = clampi(arch, 0, ARCH_COUNT - 1)
	var resolved_key: String = card_key
	if resolved_key == "":
		match clamped_arch:
			ARCH_MAGE: resolved_key = "mage"
			ARCH_BRUTE: resolved_key = "golem"
			ARCH_ELITE: resolved_key = "chunkham" if subtype == SUBTYPE_CHUNKHAM else "stone_golem"
			ARCH_GHOST: resolved_key = "ghost"
			_: resolved_key = "goblin"

	var preset: EnemyArchetypeData = _presets.get(resolved_key) as EnemyArchetypeData
	if preset != null and clamped_arch != ARCH_ELITE and clamped_arch != ARCH_GHOST and card_key != "":
		clamped_arch = clampi(preset.pool_index, 0, ARCH_COUNT - 1)

	var is_flying: bool = (clamped_arch == ARCH_GHOST) or (preset != null and preset.is_flying)
	var gy: float = TerrainMath.get_height(x, z)
	if is_flying:
		gy += 1.6 if clamped_arch == ARCH_GHOST else GHOST_HOVER_OFFSET

	var idx: int = active_count
	active_count += 1
	var uid: int = _next_uid
	_next_uid += 1

	var dir: SpawnDirector = get_spawn_director()
	if absf(stage_difficulty - _synced_stage_difficulty) > 0.00001:
		dir.add_difficulty(stage_difficulty - _synced_stage_difficulty)
		_synced_stage_difficulty = stage_difficulty
	var base_hp: float = dir.calc_enemy_hp(preset.base_hp if preset != null else 7.0, false, false, is_swarm_unit)
	var base_spd: float = preset.base_speed if preset != null else 5.0
	var base_dmg: float = dir.calc_enemy_damage(preset.base_damage if preset != null else 15.0, false)
	var kb_res: float = preset.kb_resistance if preset != null else 0.0
	var sc: float = _arch_scale_default(clamped_arch)
	var tint_id: int = preset.tint_id if preset != null else (uid % 4)
	var elite_mod: int = ELITE_NONE
	var vis_rim_mod: int = ELITE_NONE
	var rim_pulse: float = 0.0
	var shield_max: float = 0.0
	var atk_cd: float = 0.0
	var atk2_cd: float = 0.0
	var resolved_subtype: int = subtype
	var card_id: int = CARD_GHOST if clamped_arch == ARCH_GHOST else _card_key_to_id(resolved_key)

	match clamped_arch:
		ARCH_SWARMER:
			if preset == null:
				tint_id = uid % 4
		ARCH_MAGE:
			var mp: EnemyArchetypeData = _presets.get("mage") as EnemyArchetypeData
			base_hp = dir.calc_enemy_hp(mp.base_hp if mp != null else 15.0, false, false, is_swarm_unit)
			base_dmg = dir.calc_enemy_damage(mp.base_damage if mp != null else 24.0, false)
			base_spd = mp.base_speed if mp != null else 5.0
			kb_res = mp.kb_resistance if mp != null else 0.0
			tint_id = 4 + (uid % 2)
			atk_cd = _rng.randf_range(0.9, 1.9)
			atk2_cd = 0.0 # Alternates orb (0) vs blast ring (1).
			card_id = CARD_MAGE
		ARCH_BRUTE:
			var bp: EnemyArchetypeData = preset if preset != null else (_presets.get("golem") as EnemyArchetypeData)
			base_hp = dir.calc_enemy_hp(bp.base_hp if bp != null else 20.0, false, false, is_swarm_unit)
			base_dmg = dir.calc_enemy_damage(bp.base_damage if bp != null else 20.0, false)
			base_spd = bp.base_speed if bp != null else 5.0
			kb_res = bp.kb_resistance if bp != null else 1.0
			tint_id = bp.tint_id if bp != null else (6 + (uid % 2))
			atk_cd = 1.0
		ARCH_ELITE:
			if resolved_subtype == SUBTYPE_NORMAL:
				resolved_subtype = SUBTYPE_STONE_GOLEM
			var preset_key: String = "chunkham" if resolved_subtype == SUBTYPE_CHUNKHAM else "stone_golem"
			var mbp: EnemyArchetypeData = _presets.get(preset_key) as EnemyArchetypeData
			var mb_base_hp: float = miniboss_hp_override if miniboss_hp_override > 0.0 else (MINIBOSS_8M_BASE_HP if dir.stage_sec >= MINIBOSS_8M_SEC else MINIBOSS_3M_BASE_HP)
			base_hp = dir.calc_enemy_hp(mb_base_hp, false, false, false)
			base_dmg = dir.calc_enemy_damage(mbp.base_damage if mbp != null else 40.0, false)
			base_spd = mbp.base_speed if mbp != null else 5.5
			kb_res = mbp.kb_resistance if mbp != null else 3.5
			sc = 1.45
			tint_id = mbp.tint_id if mbp != null else (12 if resolved_subtype == SUBTYPE_CHUNKHAM else 6)
			elite_mod = ELITE_CURSED
			vis_rim_mod = ELITE_CURSED
			rim_pulse = 0.9
			atk_cd = 2.8 if resolved_subtype == SUBTYPE_STONE_GOLEM else 2.5
			atk2_cd = 5.5 if resolved_subtype == SUBTYPE_STONE_GOLEM else 4.0
			card_id = CARD_MINIBOSS
		ARCH_GHOST:
			var g_tier: int = dir.get_ghost_tier_index()
			var g_hp: float = 10.0
			var g_dmg: float = 10.0
			var g_spd: float = 7.2
			var g_kb: float = 0.0
			var g_tint: int = 10
			var g_rim: int = ELITE_OVERSHIELD
			if g_tier == 1:
				g_hp = 20.0
				g_dmg = 13.0
				g_spd = 8.4
				g_kb = 1.0
				g_tint = 11
				g_rim = ELITE_OVERSHIELD
			elif g_tier == 2:
				g_hp = 40.0
				g_dmg = 20.0
				g_spd = 9.6
				g_kb = 5.0
				g_tint = 12
				g_rim = ELITE_HASTE
			elif g_tier >= 3:
				g_hp = 100.0
				g_dmg = 30.0
				g_spd = 12.0
				g_kb = 50.0
				g_tint = 13
				g_rim = ELITE_CURSED
			base_hp = dir.calc_enemy_hp(g_hp, false, false, true)
			base_dmg = dir.calc_enemy_damage(g_dmg, false)
			base_spd = g_spd
			kb_res = g_kb
			tint_id = g_tint
			elite_mod = ELITE_NONE # Keep Ghosts out of regular elite drop/cap logic.
			vis_rim_mod = g_rim
			rim_pulse = 0.65 + 0.10 * float(g_tier)
			is_flying = true
			card_id = CARD_GHOST

	# Roll Timed Elite modifier for regular spawns starting at 0:45 (0.6% base, cap <= 12 active).
	if clamped_arch != ARCH_ELITE and clamped_arch != ARCH_GHOST:
		var apply_mod: int = ELITE_NONE
		if elite_mod_override >= ELITE_OVERSHIELD and elite_mod_override <= ELITE_EXPLODER:
			apply_mod = elite_mod_override
		elif elite_mod_override < 0 and (not is_swarm_unit) and elapsed_time >= ELITE_UNLOCK_SEC and _count_active_elites() < ELITE_MAX_ACTIVE and _rng.randf() < ELITE_CHANCE:
			apply_mod = _rng.randi_range(ELITE_OVERSHIELD, ELITE_EXPLODER)
		if apply_mod != ELITE_NONE:
			elite_mod = apply_mod
			vis_rim_mod = apply_mod
			base_hp *= 10.0
			base_dmg *= 1.5
			sc *= 1.35
			if apply_mod == ELITE_OVERSHIELD:
				shield_max = base_hp * 0.40
				rim_pulse = 0.9
			elif apply_mod == ELITE_HASTE:
				base_spd *= 1.35
				rim_pulse = 0.9
			elif apply_mod == ELITE_EXPLODER:
				rim_pulse = 0.8

	var p := Vector3(x, gy, z)
	e_pos[idx] = p
	e_prev_pos[idx] = p
	e_vel[idx] = Vector3.ZERO
	e_hp[idx] = base_hp
	e_max_hp[idx] = base_hp
	e_speed[idx] = base_spd
	e_kb_res[idx] = kb_res
	e_hit_flash[idx] = 0.0
	e_anim_t[idx] = _rng.randf_range(0.0, 1.0)
	e_yaw[idx] = 0.0
	e_scale[idx] = sc
	e_rim_pulse[idx] = rim_pulse
	e_arch[idx] = clamped_arch
	e_state[idx] = STATE_CHASE
	e_flags[idx] = (tint_id & 15) | ((vis_rim_mod & 7) << 4)
	e_last_tick[idx] = sim_tick
	e_tick_stride[idx] = 1

	e_shield[idx] = shield_max
	e_max_shield[idx] = shield_max
	e_shield_delay[idx] = 0.0
	e_atk_cd[idx] = atk_cd
	e_atk2_cd[idx] = atk2_cd
	e_windup[idx] = 0.0
	e_subtype[idx] = resolved_subtype
	e_elite_mod[idx] = elite_mod
	e_damage[idx] = base_dmg

	e_hit_freeze[idx] = 0.0
	e_kb_timer[idx] = 0.0
	e_kb_vx[idx] = 0.0
	e_kb_vz[idx] = 0.0
	e_has_token[idx] = 0
	e_is_flying[idx] = 1 if is_flying else 0
	e_card_id[idx] = card_id
	e_stun_timer[idx] = 0.0

	pos_x[idx] = x
	pos_y[idx] = gy
	pos_z[idx] = z
	vel_x[idx] = 0.0
	vel_z[idx] = 0.0
	kb_x[idx] = 0.0
	kb_z[idx] = 0.0
	hp[idx] = base_hp
	flash_timer[idx] = 0.0
	hop_phase[idx] = e_anim_t[idx] * TAU
	aura_hit_cd[idx] = 0.0
	stuck_timer[idx] = 0.0
	scramble_timer[idx] = 0.0
	scramble_vy[idx] = 0.0
	enemy_uid[idx] = uid
	spatial_grid.insert(idx, x, z)
	return idx


func spawn_boss_adds(center: Vector3, count: int) -> int:
	var spawned: int = 0
	var total: int = maxi(count, 0)
	for i: int in range(total):
		if active_count >= MAX_ENEMIES:
			break
		var ang: float = float(i) * (TAU / maxf(float(total), 1.0)) + _rng.randf_range(-0.22, 0.22)
		var dist: float = _rng.randf_range(3.6, 6.2)
		var sx: float = center.x + cos(ang) * dist
		var sz: float = center.z + sin(ang) * dist
		if spawn_at(sx, sz, ARCH_SWARMER, SUBTYPE_NORMAL, 0, "goblin", -1.0, false) != -1:
			spawned += 1
	return spawned


func _pick_director_spawn_pos(player_pos: Vector3, fwd_dir: Vector2, is_moving: bool, min_dist: float = -1.0, max_dist: float = -1.0) -> Vector2:
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.0
	var max_r_sq: float = max_r * max_r
	var use_min: float = FLANK_SPAWN_MIN_DIST if min_dist < 0.0 else min_dist
	var use_max: float = FORWARD_SPAWN_MAX_DIST if max_dist < 0.0 else max_dist
	var min_clear_sq: float = minf(SPAWN_MIN_CLEAR_DIST, use_min) * minf(SPAWN_MIN_CLEAR_DIST, use_min)
	var base_angle: float = atan2(fwd_dir.y, fwd_dir.x)
	var half_arc_rad: float = deg_to_rad(FORWARD_SPAWN_HALF_ARC_DEG)

	var use_forward: bool = is_moving and (_rng.randf() < FORWARD_SPAWN_CHANCE)
	var best_pos := Vector2(player_pos.x, player_pos.z)
	var best_score: float = 999999.0
	var max_dy: float = TELEPORT_MAX_DY if min_dist >= 0.0 else TerrainMath.STEP_HEIGHT * 1.15

	for attempt: int in range(20):
		var angle: float
		var ring_dist: float
		if attempt < 12 and use_forward:
			angle = base_angle + _rng.randf_range(-half_arc_rad, half_arc_rad)
			ring_dist = _rng.randf_range(maxf(use_min, FORWARD_SPAWN_MIN_DIST), use_max)
		elif attempt < 12 and is_moving:
			var side_off: float = _rng.randf_range(half_arc_rad, PI)
			if _rng.randf() < 0.5:
				side_off = -side_off
			angle = base_angle + side_off
			ring_dist = _rng.randf_range(use_min, use_max)
		else:
			angle = _rng.randf_range(0.0, TAU)
			ring_dist = _rng.randf_range(use_min, use_max)

		var sx: float = player_pos.x + cos(angle) * ring_dist
		var sz: float = player_pos.z + sin(angle) * ring_dist
		if (sx * sx + sz * sz) > max_r_sq:
			if attempt < 12:
				continue
			var clamp_ang: float = atan2(sz, sx) + _rng.randf_range(-0.18, 0.18)
			var clamp_r: float = max_r - _rng.randf_range(4.0, 22.0)
			sx = cos(clamp_ang) * clamp_r
			sz = sin(clamp_ang) * clamp_r

		var pdx: float = sx - player_pos.x
		var pdz: float = sz - player_pos.z
		if (pdx * pdx + pdz * pdz) < min_clear_sq and attempt < 12:
			continue

		var slope_deg: float = TerrainMath.get_slope_degrees(sx, sz)
		var cand_y: float = TerrainMath.get_height(sx, sz)
		var dy: float = absf(cand_y - player_pos.y)
		var near_seam: bool = TerrainMath.is_near_cliff_seam(sx, sz, TELEPORT_CLIFF_MARGIN)
		var score: float = slope_deg + dy * 1.5 + (60.0 if near_seam else 0.0)
		if score < best_score:
			best_score = score
			best_pos = Vector2(sx, sz)

		if (not near_seam) and slope_deg <= MAX_SPAWN_SLOPE_DEG and dy <= max_dy:
			if is_moving:
				if use_forward and attempt < 12:
					total_forward_placements += 1
				else:
					total_flank_placements += 1
			return Vector2(sx, sz)

	if (best_pos.x * best_pos.x + best_pos.y * best_pos.y) > max_r_sq:
		var clamp_ang_b: float = atan2(best_pos.y, best_pos.x) + _rng.randf_range(-0.18, 0.18)
		var clamp_r_b: float = max_r - _rng.randf_range(4.0, 22.0)
		best_pos = Vector2(cos(clamp_ang_b) * clamp_r_b, sin(clamp_ang_b) * clamp_r_b)
	if is_moving:
		if use_forward:
			total_forward_placements += 1
		else:
			total_flank_placements += 1
	return best_pos


func _relocate_enemy(idx: int, new_pos: Vector2) -> void:
	var gy: float = TerrainMath.get_height(new_pos.x, new_pos.y)
	if e_arch[idx] == ARCH_GHOST:
		gy += GHOST_HOVER_OFFSET
	var p := Vector3(new_pos.x, gy, new_pos.y)
	e_pos[idx] = p
	e_prev_pos[idx] = p # Prevent cross-map interpolation streaks.
	e_vel[idx] = Vector3.ZERO
	e_hit_flash[idx] = 0.0
	e_state[idx] = STATE_CHASE
	e_last_tick[idx] = sim_tick
	e_tick_stride[idx] = 1

	pos_x[idx] = new_pos.x
	pos_y[idx] = gy
	pos_z[idx] = new_pos.y
	vel_x[idx] = 0.0
	vel_z[idx] = 0.0
	kb_x[idx] = 0.0
	kb_z[idx] = 0.0
	flash_timer[idx] = 0.0
	aura_hit_cd[idx] = 0.0
	stuck_timer[idx] = 0.0
	scramble_timer[idx] = 0.0
	scramble_vy[idx] = 0.0
	e_windup[idx] = 0.0


func _run_tether_recycle(player_pos: Vector3, fwd_dir: Vector2, is_moving: bool) -> void:
	last_relocate_count = 0
	if active_count <= 0:
		return

	var max_dist_sq: float = TETHER_MAX_DIST * TETHER_MAX_DIST
	var pick_idx: Array[int] = []
	var pick_dist_sq: Array[float] = []

	for i: int in range(active_count):
		# Never tether-recycle active timed Minibosses.
		if e_arch[i] == ARCH_ELITE and e_subtype[i] > 0:
			continue
		var p: Vector3 = e_pos[i]
		var dx: float = p.x - player_pos.x
		var dz: float = p.z - player_pos.z
		var d_sq: float = dx * dx + dz * dz
		if d_sq <= max_dist_sq:
			continue
		if pick_idx.size() < TETHER_RELOCATE_PER_TICK:
			pick_idx.append(i)
			pick_dist_sq.append(d_sq)
		else:
			var min_slot: int = 0
			var min_val: float = pick_dist_sq[0]
			for k: int in range(1, pick_dist_sq.size()):
				if pick_dist_sq[k] < min_val:
					min_val = pick_dist_sq[k]
					min_slot = k
			if d_sq > min_val:
				pick_idx[min_slot] = i
				pick_dist_sq[min_slot] = d_sq

	for slot_idx: int in pick_idx:
		var new_pos: Vector2 = _pick_director_spawn_pos(player_pos, fwd_dir, is_moving)
		_relocate_enemy(slot_idx, new_pos)
		last_relocate_count += 1
		total_relocated_count += 1


func spawn_burst(count: int, player_pos: Vector3) -> void:
	var to_spawn: int = mini(count, MAX_ENEMIES - active_count)
	for _i: int in range(to_spawn):
		var pos: Vector2 = _pick_director_spawn_pos(player_pos, _last_player_fwd, _last_player_moving)
		spawn_at(pos.x, pos.y, ARCH_SWARMER)
	_sync_multimesh_counts()


func damage_enemy(idx: int, dmg: float, dir_x: float, dir_z: float, knockback: float, apply_hit_feel: bool = true) -> bool:
	if idx < 0 or idx >= active_count:
		return false

	# Absorb into Overshield first and reset 5.0 s shield regen delay.
	var rem_dmg: float = dmg
	if e_max_shield[idx] > 0.0:
		e_shield_delay[idx] = OVERSHIELD_DELAY_SEC
		if e_shield[idx] > 0.0:
			var absorbed: float = minf(e_shield[idx], rem_dmg)
			e_shield[idx] -= absorbed
			rem_dmg -= absorbed

	var new_hp: float = e_hp[idx] - rem_dmg
	e_hp[idx] = new_hp
	hp[idx] = new_hp
	e_hit_flash[idx] = HIT_FLASH_DURATION
	flash_timer[idx] = HIT_FLASH_DURATION
	e_hit_pop[idx] = 1.0
	if apply_hit_feel:
		e_hit_freeze[idx] = HIT_FREEZE_DURATION
		_release_token(idx)

	var eff_kb: float = knockback / (1.0 + maxf(e_kb_res[idx], 0.0))
	var dir_len_sq: float = dir_x * dir_x + dir_z * dir_z
	if dir_len_sq > 0.0001 and eff_kb > 0.0:
		var inv_len: float = 1.0 / sqrt(dir_len_sq)
		kb_x[idx] += dir_x * inv_len * eff_kb
		kb_z[idx] += dir_z * inv_len * eff_kb
		e_kb_vx[idx] = kb_x[idx]
		e_kb_vz[idx] = kb_z[idx]
		e_kb_timer[idx] = KB_EASE_DURATION

	if new_hp <= 0.0:
		var killed_pos: Vector3 = e_pos[idx]
		var killed_mod: int = e_elite_mod[idx]
		var killed_card: int = e_card_id[idx]
		var killed_arch: int = e_arch[idx]
		var killed_tint: int = _resolve_palette_tint(killed_card, killed_arch, e_flags[idx] & 15)
		_last_killed_color = _palette_lut_cache[killed_tint]
		var killed_is_miniboss: bool = e_arch[idx] == ARCH_ELITE and e_subtype[idx] > 0
		var killed_name: String = _miniboss_name_for_subtype(e_subtype[idx]) if killed_is_miniboss else ""
		var killed_dmg: float = e_damage[idx]
		var killed_poison_stacks: int = e_poison_stacks[idx]
		var killed_poison_ticks: int = e_poison_ticks[idx]
		if killed_card == CARD_SKELETON or killed_card == CARD_ARMORED_SKELETON:
			run_skeleton_kills += 1
		last_killed_is_elite = killed_mod > 0 and not killed_is_miniboss and e_arch[idx] != ARCH_GHOST
		last_killed_is_miniboss = killed_is_miniboss
		last_killed_name = killed_name
		if last_killed_is_elite and not _first_elite_killed:
			_first_elite_killed = true
			first_elite_bonus_pending = true
		if (killed_mod == ELITE_EXPLODER or killed_card == CARD_BOOMER_SPIDER) and hazard_pool != null:
			hazard_pool.spawn_telegraph(
				Vector2(killed_pos.x, killed_pos.z),
				3.6,
				0.85,
				killed_dmg * 1.25,
				Color(1.0, 0.48, 0.14, 0.92),
				false
			)
			enemy_cast.emit()
		if _plague_miasma_active and (not _in_miasma_spread) and killed_poison_stacks > 0 and killed_poison_ticks > 0:
			_enqueue_miasma(killed_pos, maxi(1, killed_poison_stacks >> 1))
		_swap_pop(idx)
		if killed_is_miniboss:
			miniboss_killed.emit(killed_name, killed_pos)
		return true
	return false


func get_last_killed_color() -> Color:
	return _last_killed_color


static func _resolve_palette_tint(card_id: int, arch: int, base_tint: int) -> int:
	if arch == ARCH_GHOST:
		return clampi(base_tint, 10, 12)
	if arch == ARCH_MAGE:
		return 13 if (base_tint & 1) == 0 else 14
	match card_id:
		CARD_SKELETON:
			return 0
		CARD_GOBLIN:
			return 1
		CARD_SLIME:
			return 2
		CARD_GHOUL:
			return 3
		CARD_BEE:
			return 4
		CARD_STRONG_GOBLIN:
			return 5
		CARD_GOLEM:
			return 6
		CARD_ARMORED_SKELETON:
			return 7
		CARD_BOOMER_SPIDER:
			return 8
		CARD_GOBLIN_TANK:
			return 9
		_:
			return clampi(base_tint, 0, 15)


func _enqueue_miasma(pos: Vector3, spread_stacks: int) -> void:
	if _miasma_q_count >= MIASMA_QUEUE_CAP:
		return
	var q: int = _miasma_q_count
	_miasma_q_count += 1
	_miasma_q_pos[q] = pos
	_miasma_q_stacks[q] = maxi(1, spread_stacks)


func apply_poison(idx: int, stacks: int, duration_mult: float = 1.0) -> void:
	if idx < 0 or idx >= active_count or stacks <= 0:
		return
	run_poison_procs += 1
	e_poison_stacks[idx] += stacks
	var new_ticks: int = maxi(1, int(roundf(float(POISON_BASE_TICKS) * maxf(duration_mult, 0.1))))
	e_poison_ticks[idx] = maxi(e_poison_ticks[idx], new_ticks)


func apply_burn(idx: int, duration_sec: float) -> void:
	if idx < 0 or idx >= active_count or duration_sec <= 0.0:
		return
	var new_ticks: int = maxi(1, int(roundf(duration_sec * 2.0)))
	e_burn_ticks[idx] = maxi(e_burn_ticks[idx], new_ticks)


func apply_freeze(idx: int, duration_sec: float) -> void:
	if idx < 0 or idx >= active_count or duration_sec <= 0.0:
		return
	if e_freeze_procs[idx] >= FREEZE_STUN_MAX_PROCS:
		return
	e_freeze_procs[idx] += 1
	var new_ticks: int = maxi(1, int(roundf(duration_sec * 2.0)))
	e_freeze_ticks[idx] = maxi(e_freeze_ticks[idx], new_ticks)
	_release_token(idx)


func apply_stun(idx: int, duration_sec: float) -> void:
	if idx < 0 or idx >= active_count or duration_sec <= 0.0:
		return
	if e_stun_procs[idx] >= FREEZE_STUN_MAX_PROCS:
		return
	e_stun_procs[idx] += 1
	var new_ticks: int = maxi(1, int(roundf(duration_sec * 2.0)))
	e_stun_ticks[idx] = maxi(e_stun_ticks[idx], new_ticks)
	_release_token(idx)


func apply_radial_stun(center: Vector3, radius: float, duration_sec: float) -> int:
	if active_count <= 0 or radius <= 0.0 or duration_sec <= 0.0:
		return 0
	var hit_n: int = spatial_grid.query_radius(center, radius, e_pos, _sep_buf)
	var stunned: int = 0
	for i: int in range(hit_n):
		var idx: int = _sep_buf[i]
		if idx >= 0 and idx < active_count:
			apply_stun(idx, duration_sec)
			stunned += 1
	return stunned


func apply_bloodmark(idx: int, pop_threshold_add: float) -> void:
	if idx < 0 or idx >= active_count or pop_threshold_add <= 0.0:
		return
	e_bloodmark_dmg[idx] += pop_threshold_add


func execute_enemy(idx: int) -> bool:
	if idx < 0 or idx >= active_count:
		return false
	var dmg: float = (e_max_hp[idx] * EXECUTE_IMMUNE_HP_FRAC) if is_execute_immune(idx) else maxf(e_hp[idx] + e_shield[idx] + 1.0, 1.0)
	return damage_enemy(idx, dmg, 0.0, 0.0, 0.0, false)


func get_poisoned_enemy_count() -> int:
	var c: int = 0
	for i: int in range(active_count):
		if e_poison_ticks[i] > 0 and e_poison_stacks[i] > 0:
			c += 1
	return c


func apply_gravity_pull(center: Vector3, radius: float, pull_speed: float, delta: float) -> void:
	if active_count <= 0 or radius <= 0.0 or pull_speed <= 0.0 or delta <= 0.0:
		return
	var r_sq: float = radius * radius
	var max_arena_r: float = TerrainMath.ARENA_RADIUS - _enemy_radius
	var max_arena_r_sq: float = max_arena_r * max_arena_r
	var step_dist: float = pull_speed * delta
	for i: int in range(active_count):
		var is_miniboss: bool = e_arch[i] == ARCH_ELITE and e_subtype[i] > 0
		if is_miniboss:
			continue
		var p: Vector3 = e_pos[i]
		var dx: float = center.x - p.x
		var dz: float = center.z - p.z
		var d_sq: float = dx * dx + dz * dz
		if d_sq > r_sq or d_sq <= 0.25:
			continue
		if absf(p.y - center.y) > maxf(radius, 4.0):
			continue
		var dist: float = sqrt(d_sq)
		var eff_step: float = minf(step_dist / (1.0 + maxf(e_kb_res[i], 0.0) * 0.5), dist - 0.5)
		if eff_step <= 0.0:
			continue
		var nx: float = p.x + (dx / dist) * eff_step
		var nz: float = p.z + (dz / dist) * eff_step
		var nr_sq: float = nx * nx + nz * nz
		if nr_sq > max_arena_r_sq:
			var sc: float = max_arena_r / sqrt(nr_sq)
			nx *= sc
			nz *= sc
		var ny: float = p.y if (e_is_flying[i] != 0 or e_arch[i] == ARCH_GHOST) else TerrainMath.get_height(nx, nz)
		e_pos[i] = Vector3(nx, ny, nz)
		pos_x[i] = nx
		pos_y[i] = ny
		pos_z[i] = nz


func tick_status_effects(delta: float, stats_damage_mult: float, player_base_dmg: float, plague_miasma_active: bool = false) -> int:
	_plague_miasma_active = plague_miasma_active
	_debuff_accum += maxf(delta, 0.0)
	if _debuff_accum < DEBUFF_TICK_INTERVAL:
		return 0
	var kills: int = 0
	var safe_dmg_mult: float = maxf(stats_damage_mult, 0.0)
	var safe_base_dmg: float = maxf(player_base_dmg, 0.0)
	while _debuff_accum >= DEBUFF_TICK_INTERVAL:
		_debuff_accum -= DEBUFF_TICK_INTERVAL
		for i: int in range(active_count - 1, -1, -1):
			# Bloodmark pop check.
			var bm: float = e_bloodmark_dmg[i]
			if bm > 0.0 and bm >= e_hp[i]:
				e_bloodmark_dmg[i] = 0.0
				if execute_enemy(i):
					kills += 1
					continue

			var total_dot: float = 0.0
			# Poison (proc_coeff = 0): max(stacks, stacks * stats_damage_mult) per 0.5 s tick.
			if e_poison_ticks[i] > 0:
				var stacks: int = e_poison_stacks[i]
				if stacks > 0:
					total_dot += maxf(float(stacks), float(stacks) * safe_dmg_mult)
				var pt: int = e_poison_ticks[i] - 1
				e_poison_ticks[i] = pt
				if pt <= 0:
					e_poison_stacks[i] = 0
			elif e_poison_stacks[i] != 0:
				e_poison_stacks[i] = 0

			# Burn (proc_coeff = 0): fires once per second ((e_burn_ticks[i] & 1) == 0).
			if e_burn_ticks[i] > 0:
				if (e_burn_ticks[i] & 1) == 0:
					total_dot += safe_base_dmg * safe_dmg_mult * 0.85
				e_burn_ticks[i] -= 1

			# Freeze / Stun tick down; release attack token while active.
			if e_freeze_ticks[i] > 0:
				e_freeze_ticks[i] -= 1
				_release_token(i)
			if e_stun_ticks[i] > 0:
				e_stun_ticks[i] -= 1
				_release_token(i)

			if total_dot > 0.0:
				if damage_enemy(i, total_dot, 0.0, 0.0, 0.0, false):
					kills += 1
		kills += _flush_miasma_queue(safe_base_dmg, safe_dmg_mult)
	return kills


func _flush_miasma_queue(player_base_dmg: float, stats_damage_mult: float) -> int:
	if _miasma_q_count <= 0:
		return 0
	var count: int = _miasma_q_count
	_miasma_q_count = 0
	var kills: int = 0
	var splash_dmg: float = 2.0 * player_base_dmg * stats_damage_mult
	var r_sq: float = PLAGUE_MIASMA_RADIUS * PLAGUE_MIASMA_RADIUS
	_in_miasma_spread = true
	for q: int in range(count):
		var cpos: Vector3 = _miasma_q_pos[q]
		var sp_stacks: int = _miasma_q_stacks[q]
		for j: int in range(active_count - 1, -1, -1):
			if (e_pos[j] - cpos).length_squared() <= r_sq:
				apply_poison(j, sp_stacks, 1.0)
				if splash_dmg > 0.0 and damage_enemy(j, splash_dmg, 0.0, 0.0, 0.0, false):
					kills += 1
	_in_miasma_spread = false
	return kills


func _swap_pop(idx: int) -> void:
	_release_token(idx)
	active_count -= 1
	var last: int = active_count
	if idx < last:
		e_pos[idx] = e_pos[last]
		e_prev_pos[idx] = e_prev_pos[last]
		e_vel[idx] = e_vel[last]
		e_hp[idx] = e_hp[last]
		e_max_hp[idx] = e_max_hp[last]
		e_speed[idx] = e_speed[last]
		e_kb_res[idx] = e_kb_res[last]
		e_hit_flash[idx] = e_hit_flash[last]
		e_anim_t[idx] = e_anim_t[last]
		e_yaw[idx] = e_yaw[last]
		e_scale[idx] = e_scale[last]
		e_rim_pulse[idx] = e_rim_pulse[last]
		e_arch[idx] = e_arch[last]
		e_state[idx] = e_state[last]
		e_flags[idx] = e_flags[last]
		e_last_tick[idx] = e_last_tick[last]
		e_tick_stride[idx] = e_tick_stride[last]

		e_shield[idx] = e_shield[last]
		e_max_shield[idx] = e_max_shield[last]
		e_shield_delay[idx] = e_shield_delay[last]
		e_atk_cd[idx] = e_atk_cd[last]
		e_atk2_cd[idx] = e_atk2_cd[last]
		e_windup[idx] = e_windup[last]
		e_subtype[idx] = e_subtype[last]
		e_elite_mod[idx] = e_elite_mod[last]
		e_damage[idx] = e_damage[last]

		e_hit_freeze[idx] = e_hit_freeze[last]
		e_hit_pop[idx] = e_hit_pop[last]
		e_kb_timer[idx] = e_kb_timer[last]
		e_kb_vx[idx] = e_kb_vx[last]
		e_kb_vz[idx] = e_kb_vz[last]
		e_has_token[idx] = e_has_token[last]
		e_has_token[last] = 0
		e_is_flying[idx] = e_is_flying[last]
		e_card_id[idx] = e_card_id[last]
		e_stun_timer[idx] = e_stun_timer[last]

		e_poison_stacks[idx] = e_poison_stacks[last]
		e_poison_ticks[idx] = e_poison_ticks[last]
		e_burn_ticks[idx] = e_burn_ticks[last]
		e_freeze_ticks[idx] = e_freeze_ticks[last]
		e_freeze_procs[idx] = e_freeze_procs[last]
		e_stun_ticks[idx] = e_stun_ticks[last]
		e_stun_procs[idx] = e_stun_procs[last]
		e_bloodmark_dmg[idx] = e_bloodmark_dmg[last]

		pos_x[idx] = pos_x[last]
		pos_y[idx] = pos_y[last]
		pos_z[idx] = pos_z[last]
		vel_x[idx] = vel_x[last]
		vel_z[idx] = vel_z[last]
		kb_x[idx] = kb_x[last]
		kb_z[idx] = kb_z[last]
		hp[idx] = hp[last]
		flash_timer[idx] = flash_timer[last]
		hop_phase[idx] = hop_phase[last]
		aura_hit_cd[idx] = aura_hit_cd[last]
		stuck_timer[idx] = stuck_timer[last]
		scramble_timer[idx] = scramble_timer[last]
		scramble_vy[idx] = scramble_vy[last]
		enemy_uid[idx] = enemy_uid[last]
	e_hit_pop[last] = 0.0
	e_poison_stacks[last] = 0
	e_poison_ticks[last] = 0
	e_burn_ticks[last] = 0
	e_freeze_ticks[last] = 0
	e_freeze_procs[last] = 0
	e_stun_ticks[last] = 0
	e_stun_procs[last] = 0
	e_bloodmark_dmg[last] = 0.0


func _run_fairness_director(player_pos: Vector3, cam_fwd_xz: Vector2) -> void:
	var token_cap: int = TOKEN_CAP_LATE if elapsed_time >= TOKEN_LATE_TIME_SEC else TOKEN_CAP_EARLY
	var cand_r_sq: float = TOKEN_CAND_RADIUS * TOKEN_CAND_RADIUS

	var fwd_x: float = cam_fwd_xz.x
	var fwd_z: float = cam_fwd_xz.y
	var fwd_len_sq: float = fwd_x * fwd_x + fwd_z * fwd_z
	if fwd_len_sq > 0.0001:
		var inv_fl: float = 1.0 / sqrt(fwd_len_sq)
		fwd_x *= inv_fl
		fwd_z *= inv_fl
	else:
		fwd_x = 0.0
		fwd_z = -1.0

	var k_cap: int = _token_cand_idx.size()
	var cand_count: int = 0
	for k: int in range(k_cap):
		_token_cand_idx[k] = -1
		_token_cand_score[k] = INF

	# Clear and recompute weighted tokens so Elites/Minibosses (cost 2, -3.0 rank) cleanly preempt fodder (cost 1).
	for i: int in range(active_count):
		e_has_token[i] = 0
		if e_hit_freeze[i] > 0.0 or e_kb_timer[i] > 0.0 or e_stun_timer[i] > 0.0:
			continue
		var dx: float = e_pos[i].x - player_pos.x
		var dz: float = e_pos[i].z - player_pos.z
		var d_sq: float = dx * dx + dz * dz
		if d_sq > cand_r_sq:
			continue
		var dist: float = sqrt(d_sq) if d_sq > 0.000001 else 0.0
		var on_screen: bool = true
		if dist > 0.01:
			var dot_cam: float = (dx * fwd_x + dz * fwd_z) / dist
			on_screen = dot_cam >= REAR_CONE_COS
		var is_elite: bool = is_elite_or_miniboss(i)
		var action_rank: float = dist + (0.0 if on_screen else 6.0) - (3.0 if is_elite else 0.0)

		if cand_count < k_cap or action_rank < _token_cand_score[k_cap - 1]:
			var ins: int = mini(cand_count, k_cap - 1)
			while ins > 0 and action_rank < _token_cand_score[ins - 1]:
				_token_cand_score[ins] = _token_cand_score[ins - 1]
				_token_cand_idx[ins] = _token_cand_idx[ins - 1]
				ins -= 1
			_token_cand_score[ins] = action_rank
			_token_cand_idx[ins] = i
			if cand_count < k_cap:
				cand_count += 1

	var used: int = 0
	for c: int in range(cand_count):
		var c_idx: int = _token_cand_idx[c]
		if c_idx < 0 or c_idx >= active_count:
			continue
		var cost: int = 2 if is_elite_or_miniboss(c_idx) else 1
		if used + cost <= token_cap:
			e_has_token[c_idx] = cost
			used += cost
			if used >= token_cap:
				break
	_active_tokens_used = used


func get_rear_threats(
	cam_pos: Vector3,
	cam_fwd_xz: Vector3,
	cam_right_xz: Vector3,
	out_angles: PackedFloat32Array,
	out_urgencies: PackedFloat32Array
) -> int:
	var max_out: int = mini(REAR_THREAT_MAX_EXPORT, mini(out_angles.size(), out_urgencies.size()))
	if max_out <= 0 or active_count <= 0:
		return 0

	var fx: float = cam_fwd_xz.x
	var fz: float = cam_fwd_xz.z
	var fl_sq: float = fx * fx + fz * fz
	if fl_sq > 0.0001:
		var inv_f: float = 1.0 / sqrt(fl_sq)
		fx *= inv_f
		fz *= inv_f
	else:
		fx = 0.0
		fz = -1.0

	var rx: float = cam_right_xz.x
	var rz: float = cam_right_xz.z
	var rl_sq: float = rx * rx + rz * rz
	if rl_sq > 0.0001:
		var inv_r: float = 1.0 / sqrt(rl_sq)
		rx *= inv_r
		rz *= inv_r
	else:
		rx = -fz
		rz = fx

	var max_d_sq: float = REAR_THREAT_MAX_DIST * REAR_THREAT_MAX_DIST
	var found: int = 0
	for k: int in range(max_out):
		_rear_dist_buf[k] = INF
		_rear_ang_buf[k] = 0.0
		_rear_urg_buf[k] = 0.0

	for i: int in range(active_count):
		var dx: float = e_pos[i].x - cam_pos.x
		var dz: float = e_pos[i].z - cam_pos.z
		var d_sq: float = dx * dx + dz * dz
		if d_sq > max_d_sq or d_sq < 0.0001:
			continue
		var dist: float = sqrt(d_sq)
		var inv_d: float = 1.0 / dist
		var nx: float = dx * inv_d
		var nz: float = dz * inv_d
		var dot_f: float = nx * fx + nz * fz
		if dot_f >= REAR_CONE_COS:
			continue
		if found >= max_out and dist >= _rear_dist_buf[max_out - 1]:
			continue

		var dot_r: float = nx * rx + nz * rz
		var ang: float = atan2(dot_r, dot_f)
		var urgency: float = 0.5 if dist <= REAR_THREAT_AMBER_DIST else 0.25
		var is_boomer: bool = e_card_id[i] == CARD_BOOMER_SPIDER
		var contact_eta_dist: float = e_speed[i] * REAR_THREAT_URGENT_SEC + _arch_radius(e_arch[i]) + PLAYER_CONTACT_RADIUS
		if is_boomer or (e_has_token[i] > 0 and dist <= contact_eta_dist):
			urgency = 1.0

		var ins: int = mini(found, max_out - 1)
		while ins > 0 and dist < _rear_dist_buf[ins - 1]:
			_rear_dist_buf[ins] = _rear_dist_buf[ins - 1]
			_rear_ang_buf[ins] = _rear_ang_buf[ins - 1]
			_rear_urg_buf[ins] = _rear_urg_buf[ins - 1]
			ins -= 1
		_rear_dist_buf[ins] = dist
		_rear_ang_buf[ins] = ang
		_rear_urg_buf[ins] = urgency
		if found < max_out:
			found += 1

	for k: int in range(found):
		out_angles[k] = _rear_ang_buf[k]
		out_urgencies[k] = _rear_urg_buf[k]
	return found


func step_enemies(raw_dt: float, player: PlayerController) -> void:
	if player == null:
		return
	var dt: float = minf(maxf(raw_dt, 0.0), 0.05)
	var player_pos: Vector3 = player.global_position
	sim_tick += 1

	if _has_prev_player_pos and dt > 0.0001:
		var dp_x: float = player_pos.x - _prev_player_pos.x
		var dp_z: float = player_pos.z - _prev_player_pos.z
		var inst_vel := Vector2(dp_x / dt, dp_z / dt)
		_smoothed_player_vel_xz = _smoothed_player_vel_xz.lerp(inst_vel, clampf(dt * 14.0, 0.0, 1.0))
	_prev_player_pos = player_pos
	_has_prev_player_pos = true

	var vel_len: float = _smoothed_player_vel_xz.length()
	var is_moving: bool = vel_len >= PLAYER_MOVING_SPEED_THRESH
	var fwd_dir: Vector2 = (_smoothed_player_vel_xz / vel_len) if is_moving else _last_player_fwd
	_last_player_fwd = fwd_dir
	_last_player_moving = is_moving
	var player_vel_3d := Vector3(_smoothed_player_vel_xz.x, 0.0, _smoothed_player_vel_xz.y)

	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var cam_fwd_xz := fwd_dir
	if cam != null:
		var cf: Vector3 = -cam.global_transform.basis.z
		var cfl_sq: float = cf.x * cf.x + cf.z * cf.z
		if cfl_sq > 0.0001:
			var inv_cfl: float = 1.0 / sqrt(cfl_sq)
			cam_fwd_xz = Vector2(cf.x * inv_cfl, cf.z * inv_cfl)

	elapsed_time += dt
	if _rear_attack_cd > 0.0:
		_rear_attack_cd = maxf(_rear_attack_cd - dt, 0.0)

	var dir: SpawnDirector = get_spawn_director()
	if absf(stage_difficulty - _synced_stage_difficulty) > 0.00001:
		dir.add_difficulty(stage_difficulty - _synced_stage_difficulty)
		_synced_stage_difficulty = stage_difficulty
	var dir_ev: Dictionary = dir.step_director(dt)
	last_director_event = dir_ev

	# Unlock 1 additional authentic Forest Stage 1 melee card every 60 s.
	while elapsed_time >= _next_card_unlock_sec:
		_unlock_next_forest_card()
		_next_card_unlock_sec += CARD_UNLOCK_INTERVAL_SEC

	_regular_spawn_window_timer += dt
	if _regular_spawn_window_timer >= 1.0:
		_regular_spawn_window_timer = fmod(_regular_spawn_window_timer, 1.0)
		_regular_spawns_this_window = 0

	# Timed Forest Minibosses from SpawnDirector (1 + boss_curses count, deterministic HP).
	var mb_count: int = int(dir_ev.get("spawn_miniboss_count", 0))
	if mb_count > 0:
		var mb_hp: float = float(dir_ev.get("miniboss_base_hp", MINIBOSS_3M_BASE_HP))
		var event_slot: int = _miniboss_spawn_events_fired
		_miniboss_spawn_events_fired += 1
		if event_slot == 0:
			_miniboss_3m_spawned = true
		elif event_slot == 1:
			_miniboss_8m_spawned = true
		for mb_i: int in range(mb_count):
			var sub: int = _miniboss_order[(event_slot + mb_i) % _miniboss_order.size()]
			var mp: Vector2 = _pick_director_spawn_pos(player_pos, fwd_dir, is_moving, 35.0, 55.0)
			if spawn_at(mp.x, mp.y, ARCH_ELITE, sub, -1, "", mb_hp, false) != -1:
				miniboss_spawned.emit(_miniboss_name_for_subtype(sub))

	var tc: Vector2i = dir.get_target_and_cap()
	var wave_target: int = tc.x
	var wave_cap: int = tc.y
	var late_t: float = clampf(dir.stage_sec / 180.0, 0.0, 1.0)
	var spawns_this_tick: int = 0

	if dir.in_final_swarm:
		var ghost_count: int = 0
		for gi: int in range(active_count):
			if e_arch[gi] == ARCH_GHOST:
				ghost_count += 1
		_spawn_timer -= dt
		if _spawn_timer <= 0.0:
			_spawn_timer = 0.25
			var missing_g: int = mini(wave_target, wave_cap) - ghost_count
			var batch_g: int = mini(mini(maxi(missing_g, 0), MAX_SPAWNS_PER_TICK), MAX_ENEMIES - active_count)
			for _gb: int in range(batch_g):
				var gang: float = _rng.randf_range(0.0, TAU)
				var gdist: float = _rng.randf_range(30.0, 52.0)
				var gx: float = player_pos.x + cos(gang) * gdist
				var gz: float = player_pos.z + sin(gang) * gdist
				if spawn_at(gx, gz, ARCH_GHOST, SUBTYPE_NORMAL, -1, "ghost", -1.0, true) != -1:
					spawns_this_tick += 1
	elif dir.is_swarm_event_active():
		_spawn_timer -= dt
		if _spawn_timer <= 0.0:
			_spawn_timer = 0.22
			var swarm_key: String = String(dir.get_active_swarm_card())
			if swarm_key == "":
				swarm_key = "goblin"
			var sp_sw: EnemyArchetypeData = _presets.get(swarm_key) as EnemyArchetypeData
			var sarch_sw: int = sp_sw.pool_index if sp_sw != null else ARCH_SWARMER
			var missing_sw: int = mini(wave_target, wave_cap) - active_count
			var batch_sw: int = mini(maxi(missing_sw, 0), MAX_SPAWNS_PER_TICK)
			for _sb: int in range(batch_sw):
				var sw_pos: Vector2 = _pick_director_spawn_pos(player_pos, fwd_dir, is_moving)
				if spawn_at(sw_pos.x, sw_pos.y, sarch_sw, SUBTYPE_NORMAL, 0, swarm_key, -1.0, true) != -1:
					spawns_this_tick += 1
	else:
		var rate_mult: float = dir.get_normal_spawn_rate_mult()
		_spawn_timer -= dt * rate_mult
		if _spawn_timer <= 0.0 and rate_mult > 0.0:
			_spawn_timer = lerpf(0.62, 0.40, late_t)
			var missing: int = mini(wave_target, wave_cap) - active_count
			var batch_cap: int = mini(MAX_SPAWNS_PER_TICK, 3 if dir.stage_sec < 120.0 else 4)
			var batch: int = mini(maxi(missing, 0), batch_cap)
			for _b: int in range(batch):
				var spos: Vector2 = _pick_director_spawn_pos(player_pos, fwd_dir, is_moving)
				var skey: String = _pick_spawn_card()
				var sp: EnemyArchetypeData = _presets.get(skey) as EnemyArchetypeData
				var sarch: int = sp.pool_index if sp != null else ARCH_SWARMER
				if spawn_at(spos.x, spos.y, sarch, SUBTYPE_NORMAL, -1, skey) != -1:
					_regular_spawns_this_window += 1
					spawns_this_tick += 1

	_tether_timer -= dt
	if _tether_timer <= 0.0:
		_tether_timer = TETHER_SCAN_INTERVAL
		_run_tether_recycle(player_pos, fwd_dir, is_moving)

	rebuild_grid()

	_fairness_timer -= dt
	if _fairness_timer <= 0.0:
		_fairness_timer = FAIRNESS_INTERVAL
		_run_fairness_director(player_pos, cam_fwd_xz)

	var max_arena_r: float = TerrainMath.ARENA_RADIUS - _enemy_radius
	var max_arena_r_sq: float = max_arena_r * max_arena_r
	var sep_query_r: float = maxf(_enemy_radius * 2.8, HARD_SEP_HEAVY)
	var cam_fwd_x: float = cam_fwd_xz.x
	var cam_fwd_z: float = cam_fwd_xz.y

	for i: int in range(active_count):
		var cur_pos: Vector3 = e_pos[i]
		var to_px: float = player_pos.x - cur_pos.x
		var to_pz: float = player_pos.z - cur_pos.z
		var dist_p_sq: float = to_px * to_px + to_pz * to_pz
		var arch: int = e_arch[i]
		var subtype: int = e_subtype[i]
		var is_miniboss: bool = arch == ARCH_ELITE and subtype > 0

		# > 140 m: silent forward-flank teleport to a validated 45-85 m tile (zero streaks).
		if (not is_miniboss) and dist_p_sq > FAR_DIST_SQ:
			_release_token(i)
			var tp_pos: Vector2 = _pick_director_spawn_pos(player_pos, fwd_dir, is_moving, TELEPORT_MIN_DIST, TELEPORT_MAX_DIST)
			_relocate_enemy(i, tp_pos)
			total_relocated_count += 1
			continue

		# Distance-staggered physics bucket selection (Minibosses pinned to 60 Hz stride = 1).
		var stride: int = 1
		if not is_miniboss:
			if dist_p_sq >= MID_DIST_SQ:
				stride = 4
			elif dist_p_sq >= NEAR_DIST_SQ:
				stride = 2

		if stride > 1 and ((sim_tick + i) % stride) != 0:
			continue

		var eff_dt: float = dt * float(stride)
		e_prev_pos[i] = cur_pos
		e_last_tick[i] = sim_tick
		e_tick_stride[i] = stride

		var px: float = cur_pos.x
		var py: float = cur_pos.y
		var pz: float = cur_pos.z
		var vel: Vector3 = e_vel[i]
		var base_spd: float = e_speed[i]
		var r_a: float = _arch_radius(arch)
		var elite_mod: int = e_elite_mod[i]

		if e_hit_flash[i] > 0.0:
			var nf: float = maxf(e_hit_flash[i] - eff_dt, 0.0)
			e_hit_flash[i] = nf
			flash_timer[i] = nf
		if e_hit_pop[i] > 0.0:
			e_hit_pop[i] = maxf(0.0, e_hit_pop[i] - eff_dt * 10.0)

		# Overshield regeneration (12%/s after 5.0 s without taking damage).
		if e_max_shield[i] > 0.0:
			if e_shield_delay[i] > 0.0:
				e_shield_delay[i] = maxf(e_shield_delay[i] - eff_dt, 0.0)
			elif e_shield[i] < e_max_shield[i]:
				e_shield[i] = minf(e_shield[i] + e_max_shield[i] * OVERSHIELD_REGEN_FRAC * eff_dt, e_max_shield[i])
			if elite_mod == ELITE_OVERSHIELD:
				e_rim_pulse[i] = 0.9 if e_shield[i] > 0.0 else 0.15
		elif elite_mod == ELITE_EXPLODER:
			e_rim_pulse[i] = 0.45 + 0.55 * (0.5 + 0.5 * sin(elapsed_time * 9.0 + float(i)))
		elif elite_mod == ELITE_HASTE or elite_mod == ELITE_CURSED:
			e_rim_pulse[i] = 0.9

		if e_atk_cd[i] > 0.0:
			e_atk_cd[i] = maxf(e_atk_cd[i] - eff_dt, 0.0)
		if is_miniboss and e_atk2_cd[i] > 0.0:
			e_atk2_cd[i] = maxf(e_atk2_cd[i] - eff_dt, 0.0)
		if e_windup[i] > 0.0:
			e_windup[i] = maxf(e_windup[i] - eff_dt, 0.0)

		var hit_frozen: bool = false
		if e_hit_freeze[i] > 0.0:
			hit_frozen = true
			e_hit_freeze[i] = maxf(e_hit_freeze[i] - eff_dt, 0.0)
			_release_token(i)
		if e_stun_timer[i] > 0.0:
			e_stun_timer[i] = maxf(e_stun_timer[i] - eff_dt, 0.0)
			_release_token(i)
		var status_locked: bool = e_freeze_ticks[i] > 0 or e_stun_ticks[i] > 0
		if status_locked:
			_release_token(i)
		if not hit_frozen and not status_locked:
			e_anim_t[i] += eff_dt * (0.85 + base_spd * 0.05)

		var dist_p: float = sqrt(dist_p_sq) if dist_p_sq > 0.0001 else 0.0
		var dir_x: float = 0.0
		var dir_z: float = 0.0
		if dist_p > 0.01:
			var inv_dp: float = 1.0 / dist_p
			dir_x = to_px * inv_dp
			dir_z = to_pz * inv_dp
		var cam_dot: float = (-dir_x * cam_fwd_x - dir_z * cam_fwd_z) if dist_p > 0.01 else 1.0
		var is_rear: bool = cam_dot < REAR_CONE_COS

		# Archetype attacks & desired steering.
		var steer_x: float = dir_x
		var steer_z: float = dir_z
		var pause_move: bool = false
		var arch_climb_mult: float = 1.0

		if arch == ARCH_MAGE:
			arch_climb_mult = 0.0 # Perched at plateau edges.
			if dist_p > 26.0:
				steer_x = dir_x
				steer_z = dir_z
			elif dist_p < 18.0:
				steer_x = -dir_x * 0.85
				steer_z = -dir_z * 0.85
			else:
				var strafe_sign: float = 1.0 if (i % 2) == 0 else -1.0
				steer_x = -dir_z * 0.55 * strafe_sign
				steer_z = dir_x * 0.55 * strafe_sign
			# Pulsing Fresnel rim during cast wind-up.
			if elite_mod == ELITE_NONE:
				if e_atk_cd[i] <= 0.55 and dist_p <= 38.0:
					e_rim_pulse[i] = 0.45 + 0.55 * (0.5 + 0.5 * sin(elapsed_time * 12.0 + float(i)))
				else:
					e_rim_pulse[i] = 0.0
			if hazard_pool != null and e_atk_cd[i] <= 0.0 and dist_p <= 38.0 and absf(py - player_pos.y) <= 22.0:
				e_atk_cd[i] = 2.4
				e_state[i] = STATE_ATTACK
				if e_atk2_cd[i] < 0.5:
					e_atk2_cd[i] = 1.0
					var lead_t: float = clampf(dist_p / 22.0, 0.0, 1.35) * 0.88
					var aim: Vector3 = player_pos + Vector3(0.0, 1.0, 0.0) + player_vel_3d * lead_t
					var origin := Vector3(px, py + 1.35, pz)
					var orb_dir: Vector3 = (aim - origin).normalized()
					hazard_pool.spawn_orb(origin, orb_dir * 22.0, 0.42, e_damage[i], 3.2, Color(0.95, 0.28, 1.0, 1.0), false)
				else:
					e_atk2_cd[i] = 0.0
					var pred: Vector3 = player_pos + player_vel_3d * 0.55
					hazard_pool.spawn_telegraph(Vector2(pred.x, pred.z), 3.2, 0.95, e_damage[i], Color(0.95, 0.28, 1.0, 0.92), false)
				enemy_cast.emit()
		elif arch == ARCH_BRUTE:
			arch_climb_mult = 0.45
			if e_windup[i] > 0.0:
				pause_move = true
				e_state[i] = STATE_ATTACK
			elif hazard_pool != null and dist_p <= 5.0 and e_atk_cd[i] <= 0.0:
				e_windup[i] = 1.1
				e_atk_cd[i] = 3.8
				pause_move = true
				e_state[i] = STATE_ATTACK
				hazard_pool.spawn_telegraph(Vector2(px + dir_x * 1.1, pz + dir_z * 1.1), 4.5, 1.1, e_damage[i], Color(1.0, 0.34, 0.14, 0.92), false)
				enemy_cast.emit()
		elif is_miniboss:
			arch_climb_mult = 0.75
			if e_windup[i] > 0.0:
				pause_move = true
				e_state[i] = STATE_ATTACK
			if hazard_pool != null:
				if subtype == SUBTYPE_STONE_GOLEM:
					if dist_p <= 17.0 and e_atk_cd[i] <= 0.0:
						e_atk_cd[i] = 8.0
						e_state[i] = STATE_ATTACK
						for r_i: int in range(3):
							var t_line: float = 0.35 + float(r_i) * 0.32
							var rx: float = lerpf(px, player_pos.x, t_line) + _rng.randf_range(-1.8, 1.8)
							var rz: float = lerpf(pz, player_pos.z, t_line) + _rng.randf_range(-1.8, 1.8)
							hazard_pool.spawn_telegraph(Vector2(rx, rz), 3.0, 0.95 + float(r_i) * 0.18, e_damage[i], Color(0.95, 0.52, 0.18, 0.92), true)
						enemy_cast.emit()
					elif dist_p <= 42.0 and e_atk2_cd[i] <= 0.0:
						e_atk2_cd[i] = 16.0
						e_state[i] = STATE_ATTACK
						var lead_s: float = clampf(dist_p / 20.0, 0.0, 1.5) * 0.85
						var aim_s: Vector3 = player_pos + Vector3(0.0, 1.0, 0.0) + player_vel_3d * lead_s
						var orig_s := Vector3(px, py + 1.8, pz)
						var base_dir: Vector3 = (aim_s - orig_s).normalized()
						for s_i: int in range(5):
							var yaw_off: float = deg_to_rad(float(s_i - 2) * 12.0)
							var v_dir: Vector3 = base_dir.rotated(Vector3.UP, yaw_off)
							hazard_pool.spawn_orb(orig_s, v_dir * 20.0, 0.55, e_damage[i], 3.4, Color(0.95, 0.72, 0.35, 1.0), true)
						enemy_cast.emit()
				elif subtype == SUBTYPE_CHUNKHAM:
					if dist_p <= 15.0 and e_atk_cd[i] <= 0.0:
						e_atk_cd[i] = 5.0
						e_windup[i] = 1.15
						pause_move = true
						e_state[i] = STATE_ATTACK
						hazard_pool.spawn_telegraph(Vector2(px, pz), 14.0, 1.15, e_damage[i], Color(0.92, 0.18, 0.18, 0.90), true)
						enemy_cast.emit()
					elif dist_p <= 38.0 and e_atk2_cd[i] <= 0.0:
						e_atk2_cd[i] = 5.0
						var use_radial: bool = (int(floor(elapsed_time / 5.0)) % 2) == 0
						if use_radial:
							for m_i: int in range(3):
								var mang: float = float(m_i) * (TAU / 3.0) + elapsed_time * 0.7
								var mx: float = player_pos.x + cos(mang) * 4.2
								var mz: float = player_pos.z + sin(mang) * 4.2
								hazard_pool.spawn_telegraph(Vector2(mx, mz), 3.5, 0.95, e_damage[i] * 0.85, Color(0.62, 0.42, 0.18, 0.90), true)
						else:
							var m_pred: Vector3 = player_pos + player_vel_3d * 0.65
							hazard_pool.spawn_telegraph(Vector2(m_pred.x, m_pred.z), 3.8, 0.95, e_damage[i] * 0.9, Color(0.62, 0.42, 0.18, 0.90), true)
						enemy_cast.emit()

		# 22-deg flanking wave that fades cleanly as enemy converges onto player.
		if hit_frozen or e_stun_timer[i] > 0.0 or status_locked:
			pause_move = true
		elif arch != ARCH_MAGE and e_has_token[i] == 0 and dist_p <= ORBIT_MAX_DIST and (not pause_move):
			# Non-token holders orbit cleanly in a 2.6-3.4 m ring instead of crowding the player.
			var orbit_sign: float = 1.0 if (enemy_uid[i] % 2) == 0 else -1.0
			var tang_x: float = -dir_z * orbit_sign
			var tang_z: float = dir_x * orbit_sign
			if dist_p < ORBIT_MIN_DIST:
				steer_x = tang_x * 0.65 - dir_x * 0.75
				steer_z = tang_z * 0.65 - dir_z * 0.75
			else:
				steer_x = tang_x * 0.85 + dir_x * 0.25
				steer_z = tang_z * 0.85 + dir_z * 0.25
		elif arch != ARCH_MAGE and dist_p > 4.5 and (not pause_move):
			var flank_fade: float = clampf((dist_p - 4.5) / 10.0, 0.0, 1.0)
			var flank_ang: float = sin(float(i) * 1.7 + elapsed_time) * FLANK_OFFSET_MAX_RAD * flank_fade
			var ca: float = cos(flank_ang)
			var sa: float = sin(flank_ang)
			steer_x = dir_x * ca - dir_z * sa
			steer_z = dir_x * sa + dir_z * ca

		# Hard separation (1.15 m fodder, 2.2 m Golems/Brutes/Minibosses) + Swarmer pile-up hop.
		var sep_x: float = 0.0
		var sep_z: float = 0.0
		var near_compress_count: int = 0
		var my_sep_r: float = _hard_sep_radius(i)
		if stride == 1 and (not pause_move):
			var hit_n: int = spatial_grid.query_radius(cur_pos, sep_query_r, e_pos, _sep_buf)
			var checked: int = 0
			for s: int in range(hit_n):
				var n_idx: int = _sep_buf[s]
				if n_idx == i or n_idx >= active_count:
					continue
				var np: Vector3 = e_pos[n_idx]
				if absf(np.y - py) >= SEP_VERTICAL_TOL:
					continue
				var dx: float = px - np.x
				var dz: float = pz - np.z
				var d_sq: float = dx * dx + dz * dz
				var min_d: float = maxf(my_sep_r, _hard_sep_radius(n_idx))
				if d_sq < min_d * min_d:
					near_compress_count += 1
					if d_sq > 0.0001:
						var d: float = sqrt(d_sq)
						var push: float = (min_d - d) / min_d
						sep_x += (dx / d) * push * 3.2
						sep_z += (dz / d) * push * 3.2
					else:
						var angle: float = float((i * 13 + n_idx * 7) % 16) * (TAU / 16.0)
						sep_x += cos(angle) * 1.6
						sep_z += sin(angle) * 1.6
				checked += 1
				if checked >= SEP_MAX_NEIGHBORS:
					break

		var eff_speed: float = base_spd
		if is_rear and dist_p <= REAR_DAMP_DIST:
			eff_speed *= REAR_SPEED_MULT

		if pause_move:
			vel.x = 0.0
			vel.z = 0.0
		else:
			var des_x: float = steer_x + sep_x
			var des_z: float = steer_z + sep_z
			var des_sq: float = des_x * des_x + des_z * des_z
			if des_sq > 0.0001:
				var inv_l: float = eff_speed / sqrt(des_sq)
				vel.x = des_x * inv_l
				vel.z = des_z * inv_l
			else:
				vel.x = 0.0
				vel.z = 0.0

		var ckb_x: float = 0.0
		var ckb_z: float = 0.0
		if e_kb_timer[i] > 0.0:
			var rem_kb: float = maxf(e_kb_timer[i] - eff_dt, 0.0)
			e_kb_timer[i] = rem_kb
			var rem_frac: float = clampf(rem_kb / KB_EASE_DURATION, 0.0, 1.0)
			var ease_w: float = rem_frac * rem_frac * rem_frac
			ckb_x = e_kb_vx[i] * ease_w
			ckb_z = e_kb_vz[i] * ease_w
			kb_x[i] = ckb_x
			kb_z[i] = ckb_z
			if rem_kb <= 0.0:
				e_kb_vx[i] = 0.0
				e_kb_vz[i] = 0.0
				kb_x[i] = 0.0
				kb_z[i] = 0.0
		elif kb_x[i] != 0.0 or kb_z[i] != 0.0:
			kb_x[i] = 0.0
			kb_z[i] = 0.0

		if e_is_flying[i] != 0 or arch == ARCH_GHOST:
			# Flying hover glide (cliff-bypass steering for Bees & Final Swarm Ghosts).
			var nx_g: float = px + (vel.x + ckb_x) * eff_dt
			var nz_g: float = pz + (vel.z + ckb_z) * eff_dt
			var r_sq_g: float = nx_g * nx_g + nz_g * nz_g
			if r_sq_g > max_arena_r_sq:
				var cg: float = max_arena_r / sqrt(r_sq_g)
				nx_g *= cg
				nz_g *= cg
			var g_ground_off: float = 1.6 if arch == ARCH_GHOST else GHOST_HOVER_OFFSET
			var g_player_off: float = 1.2 if arch == ARCH_GHOST else 1.1
			var target_y_g: float = maxf(TerrainMath.get_height(nx_g, nz_g) + g_ground_off, player_pos.y + g_player_off) \
				+ sin(e_anim_t[i] * 3.0) * 0.25
			px = nx_g
			py = lerpf(py, target_y_g, clampf(eff_dt * 4.0, 0.0, 1.0))
			pz = nz_g
			vel.y = 0.0
			e_state[i] = STATE_CHASE
		else:
			# 3-state analytical vertical brain (zero Jolt ground raycasts).
			var step_vx: float = vel.x + ckb_x
			var step_vz: float = vel.z + ckb_z
			var nx: float = px + step_vx * eff_dt
			var nz: float = pz + step_vz * eff_dt
			var nr_sq: float = nx * nx + nz * nz
			if nr_sq > max_arena_r_sq:
				var sc_ar: float = max_arena_r / sqrt(nr_sq)
				nx *= sc_ar
				nz *= sc_ar

			var move_len_sq: float = step_vx * step_vx + step_vz * step_vz
			var probe_dx: float = dir_x
			var probe_dz: float = dir_z
			if move_len_sq > 0.01:
				var inv_ml: float = 1.0 / sqrt(move_len_sq)
				probe_dx = step_vx * inv_ml
				probe_dz = step_vz * inv_ml

			var ahead_x: float = nx + probe_dx * (r_a * 0.75)
			var ahead_z: float = nz + probe_dz * (r_a * 0.75)
			var ahead_y: float = TerrainMath.get_height(ahead_x, ahead_z)
			var ground_y: float = TerrainMath.get_height(nx, nz)
			var state: int = e_state[i]

			if arch == ARCH_MAGE and ((py - ahead_y) > DROP_TRIGGER_DY or (ahead_y - py) > CLIMB_TRIGGER_DY):
				# Keep Mage perched on its plateau edge instead of leaping off cliffs or climbing.
				nx = px
				nz = pz
				ground_y = TerrainMath.get_height(px, pz)
				ahead_y = ground_y
				vel.x = 0.0
				vel.z = 0.0

			if state == STATE_CLIMB and arch_climb_mult > 0.0:
				var cx: float = px + (vel.x * CLIMB_HORIZ_MULT + ckb_x * 0.20) * eff_dt
				var cz: float = pz + (vel.z * CLIMB_HORIZ_MULT + ckb_z * 0.20) * eff_dt
				var cr_sq: float = cx * cx + cz * cz
				if cr_sq > max_arena_r_sq:
					var cc: float = max_arena_r / sqrt(cr_sq)
					cx *= cc
					cz *= cc
				px = cx
				pz = cz
				vel.y = base_spd * CLIMB_SPEED_MULT * arch_climb_mult
				py += vel.y * eff_dt
				var climb_top: float = maxf(ahead_y, TerrainMath.get_height(px + dir_x * MANTLE_STEP_FORWARD, pz + dir_z * MANTLE_STEP_FORWARD))
				if py >= climb_top - MANTLE_MARGIN_Y:
					px += dir_x * MANTLE_STEP_FORWARD
					pz += dir_z * MANTLE_STEP_FORWARD
					var mr_sq: float = px * px + pz * pz
					if mr_sq > max_arena_r_sq:
						var mc: float = max_arena_r / sqrt(mr_sq)
						px *= mc
						pz *= mc
					py = TerrainMath.get_height(px, pz)
					vel.y = 0.0
					e_state[i] = STATE_CHASE
				elif (ahead_y - py) <= 0.35 and (py - ground_y) <= 0.35:
					py = ground_y
					vel.y = 0.0
					e_state[i] = STATE_CHASE
			elif arch_climb_mult > 0.0 and (ahead_y - py) > CLIMB_TRIGGER_DY and (not pause_move):
				e_state[i] = STATE_CLIMB
				vel.y = base_spd * CLIMB_SPEED_MULT * arch_climb_mult
				py += vel.y * eff_dt
				total_scramble_triggers += 1
			elif (py - ahead_y) > DROP_TRIGGER_DY or py > (ground_y + 0.25) or vel.y > 0.1:
				e_state[i] = STATE_DROP
				px = nx
				pz = nz
				vel.y -= DROP_GRAVITY * eff_dt
				py += vel.y * eff_dt
				if py <= ground_y:
					py = ground_y
					vel.y = 0.0
					e_state[i] = STATE_CHASE
			else:
				if e_windup[i] <= 0.0:
					e_state[i] = STATE_CHASE
				px = nx
				pz = nz
				py = ground_y
				vel.y = 0.0

			# Pile-up hop when >= 4 neighbors compress a Swarmer.
			if arch == ARCH_SWARMER and near_compress_count >= PILEUP_NEIGHBOR_COUNT and e_state[i] == STATE_CHASE:
				vel.y = maxf(vel.y, PILEUP_HOP_VY)
				e_state[i] = STATE_DROP

		var new_p := Vector3(px, py, pz)
		e_pos[i] = new_p
		e_vel[i] = vel
		e_yaw[i] = atan2(dir_x, dir_z)
		pos_x[i] = px
		pos_y[i] = py
		pos_z[i] = pz
		vel_x[i] = vel.x
		vel_z[i] = vel.z

		# Contact check against player (token-gated, rear cooldown, vertical proximity gate).
		var contact_dist: float = r_a + PLAYER_CONTACT_RADIUS
		var cdx: float = player_pos.x - px
		var cdz: float = player_pos.z - pz
		if (not status_locked) and e_has_token[i] > 0 and (cdx * cdx + cdz * cdz) <= (contact_dist * contact_dist) and absf(py - player_pos.y) < VERTICAL_HIT_TOLERANCE:
			if (not is_rear) or _rear_attack_cd <= 0.0:
				if player.take_damage(e_damage[i], is_miniboss):
					if is_rear:
						_rear_attack_cd = REAR_ATTACK_COOLDOWN
					var push_len: float = maxf(sqrt(cdx * cdx + cdz * cdz), 0.001)
					var push_kb: float = 8.0 / (1.0 + maxf(e_kb_res[i], 0.0))
					kb_x[i] -= (cdx / push_len) * push_kb
					kb_z[i] -= (cdz / push_len) * push_kb
					e_kb_vx[i] = kb_x[i]
					e_kb_vz[i] = kb_z[i]
					e_kb_timer[i] = KB_EASE_DURATION


func pack_visible_multimeshes(cam: Camera3D, shadow_layer: BlobShadowLayer) -> void:
	var alpha: float = Engine.get_physics_interpolation_fraction()
	var has_cam: bool = cam != null
	var cam_pos: Vector3 = cam.global_position if has_cam else Vector3.ZERO
	var cam_fwd: Vector3 = (-cam.global_transform.basis.z) if has_cam else Vector3.FORWARD

	_vis_counts.fill(0)
	var swarmer_cap: int = ARCH_CAPS[ARCH_SWARMER]
	var far_count: int = 0
	if shadow_layer != null:
		shadow_layer.set_enemy_shadows_begin()

	for i: int in range(active_count):
		var stride_f: float = float(maxi(e_tick_stride[i], 1))
		var t: float = clampf((float(sim_tick - e_last_tick[i]) + alpha) / stride_f, 0.0, 1.0)
		var rp: Vector3 = e_prev_pos[i].lerp(e_pos[i], t)

		var to_e: Vector3 = rp - cam_pos
		var d_sq: float = to_e.length_squared()
		if d_sq > CULL_DIST_SQ:
			continue
		if has_cam and d_sq > 36.0 and to_e.dot(cam_fwd) < -3.0:
			continue

		var arch: int = e_arch[i]
		if arch == ARCH_SWARMER and d_sq >= NEAR_DIST_SQ:
			_swarmer_far_buf[far_count] = i
			far_count += 1
			continue

		var k: int = _vis_counts[arch]
		if k >= ARCH_CAPS[arch]:
			continue
		_vis_counts[arch] = k + 1
		var buf: PackedFloat32Array = _mm_bufs[arch]

		var sc: float = e_scale[i]
		var sx: float = sc
		var sy_sc: float = sc
		var hp_pop: float = e_hit_pop[i]
		if hp_pop > 0.001:
			var pop: float = sin(hp_pop * PI)
			sx = sc * (1.0 + 0.18 * pop)
			sy_sc = sc * (1.0 - 0.16 * pop)
		var yaw: float = e_yaw[i]
		var cy: float = cos(yaw) * sx
		var sy: float = sin(yaw) * sx
		var row: int = _compute_vat_row(arch, e_state[i], e_anim_t[i])
		var flash_f: float = clampf(e_hit_flash[i] / HIT_FLASH_DURATION, 0.0, 1.0)
		var flags: int = e_flags[i]
		var tint_id: int = _resolve_palette_tint(e_card_id[i], arch, flags & 15)
		var elite_mod: int = (flags >> 4) & 7
		var rim_amt: float = e_rim_pulse[i]
		if arch == ARCH_MAGE and elite_mod == ELITE_NONE and rim_amt > 0.05:
			elite_mod = 5 # Arcane magenta cast wind-up rim.
		var status_vis: int = 0
		if e_freeze_ticks[i] > 0:
			status_vis = 3
		elif e_stun_ticks[i] > 0:
			status_vis = 4
		elif e_bloodmark_dmg[i] > 0.0:
			status_vis = 5
		elif e_burn_ticks[i] > 0:
			status_vis = 2
		elif e_poison_ticks[i] > 0:
			status_vis = 1
		# Exact FP16-safe integer pack (max 767 <= 2048).
		var packed_id: float = float(status_vis * 128 + elite_mod * 16 + tint_id)

		var base: int = k * 16
		buf[base] = cy
		buf[base + 1] = 0.0
		buf[base + 2] = sy
		buf[base + 3] = rp.x
		buf[base + 4] = 0.0
		buf[base + 5] = sy_sc
		buf[base + 6] = 0.0
		buf[base + 7] = rp.y
		buf[base + 8] = -sy
		buf[base + 9] = 0.0
		buf[base + 10] = cy
		buf[base + 11] = rp.z
		buf[base + 12] = float(row)
		buf[base + 13] = flash_f
		buf[base + 14] = packed_id
		buf[base + 15] = rim_amt

		if shadow_layer != null and d_sq <= SHADOW_DIST_SQ:
			var g_y: float = TerrainMath.get_height(rp.x, rp.z)
			var g_n: Vector3 = TerrainMath.get_normal(rp.x, rp.z)
			shadow_layer.push_enemy_shadow(rp, g_y, g_n, _arch_shadow_radius(arch) * sc)

	var swarmer_k: int = _vis_counts[ARCH_SWARMER]
	if swarmer_k < swarmer_cap and far_count > 0:
		var swarmer_buf: PackedFloat32Array = _mm_bufs[ARCH_SWARMER]
		var swarmer_shadow_rad: float = _arch_shadow_radius(ARCH_SWARMER)
		var fi: int = 0
		while swarmer_k < swarmer_cap and fi < far_count:
			var idx: int = _swarmer_far_buf[fi]
			fi += 1
			var stride_f: float = float(maxi(e_tick_stride[idx], 1))
			var t: float = clampf((float(sim_tick - e_last_tick[idx]) + alpha) / stride_f, 0.0, 1.0)
			var rp: Vector3 = e_prev_pos[idx].lerp(e_pos[idx], t)
			var d_sq: float = (rp - cam_pos).length_squared()

			var sc: float = e_scale[idx]
			var sx: float = sc
			var sy_sc: float = sc
			var hp_pop: float = e_hit_pop[idx]
			if hp_pop > 0.001:
				var pop: float = sin(hp_pop * PI)
				sx = sc * (1.0 + 0.18 * pop)
				sy_sc = sc * (1.0 - 0.16 * pop)
			var yaw: float = e_yaw[idx]
			var cy: float = cos(yaw) * sx
			var sy: float = sin(yaw) * sx
			var row: int = _compute_vat_row(ARCH_SWARMER, e_state[idx], e_anim_t[idx])
			var flash_f: float = clampf(e_hit_flash[idx] / HIT_FLASH_DURATION, 0.0, 1.0)
			var flags: int = e_flags[idx]
			var tint_id: int = _resolve_palette_tint(e_card_id[idx], ARCH_SWARMER, flags & 15)
			var elite_mod: int = (flags >> 4) & 7
			var status_vis: int = 0
			if e_freeze_ticks[idx] > 0:
				status_vis = 3
			elif e_stun_ticks[idx] > 0:
				status_vis = 4
			elif e_bloodmark_dmg[idx] > 0.0:
				status_vis = 5
			elif e_burn_ticks[idx] > 0:
				status_vis = 2
			elif e_poison_ticks[idx] > 0:
				status_vis = 1
			var packed_id: float = float(status_vis * 128 + elite_mod * 16 + tint_id)

			var base: int = swarmer_k * 16
			swarmer_buf[base] = cy
			swarmer_buf[base + 1] = 0.0
			swarmer_buf[base + 2] = sy
			swarmer_buf[base + 3] = rp.x
			swarmer_buf[base + 4] = 0.0
			swarmer_buf[base + 5] = sy_sc
			swarmer_buf[base + 6] = 0.0
			swarmer_buf[base + 7] = rp.y
			swarmer_buf[base + 8] = -sy
			swarmer_buf[base + 9] = 0.0
			swarmer_buf[base + 10] = cy
			swarmer_buf[base + 11] = rp.z
			swarmer_buf[base + 12] = float(row)
			swarmer_buf[base + 13] = flash_f
			swarmer_buf[base + 14] = packed_id
			swarmer_buf[base + 15] = e_rim_pulse[idx]
			swarmer_k += 1

			if shadow_layer != null and d_sq <= SHADOW_DIST_SQ:
				var g_y: float = TerrainMath.get_height(rp.x, rp.z)
				var g_n: Vector3 = TerrainMath.get_normal(rp.x, rp.z)
				shadow_layer.push_enemy_shadow(rp, g_y, g_n, swarmer_shadow_rad * sc)
		_vis_counts[ARCH_SWARMER] = swarmer_k

	for arch: int in range(_arch_mms.size()):
		var mm: MultiMesh = _arch_mms[arch]
		if mm == null:
			continue
		var count: int = _vis_counts[arch]
		if count > 0:
			RenderingServer.multimesh_set_buffer(mm.get_rid(), _mm_bufs[arch])
		mm.visible_instance_count = count

	if shadow_layer != null:
		shadow_layer.commit_enemy_shadows()
