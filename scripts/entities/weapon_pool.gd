class_name WeaponPool
extends Node3D

signal weapon_hit(world_pos: Vector3, damage: float, crit_count: int, healed_hp: int)
signal weapon_fired(weapon_id: StringName)
signal aoe_blast_visual(world_pos: Vector3, radius: float, color: Color)

const MULTIMESH_CUSTOM_AABB := AABB(Vector3(-320.0, -40.0, -320.0), Vector3(640.0, 200.0, 640.0))

const MAX_PROJ: int = 256
const MAX_MELEE: int = 64
const MAX_ORBIT: int = 64
const MAX_AOE: int = 64
const MAX_BEAM: int = 64
const MAX_RICO: int = 64
const MAX_SPARKS: int = 64

const HIT_DEDUP_STRIDE: int = 8
const MELEE_DEDUP_STRIDE: int = 16
const ORBIT_HIT_COOLDOWN: float = 0.55
const RICO_BOUNCE_RANGE: float = 16.0
const CHAIN_JUMP_RANGE: float = 14.0
const GROUND_DISC_LIFT_Y: float = 0.08
const SKY_BOLT_HEIGHT: float = 20.0
const MAX_SLOW_TRACK: int = 128
const FROST_SLOW_DUR: float = 1.6
const FROST_FREEZE_DUR: float = 1.5
const FLASK_GRAVITY: float = 20.0
const POISON_POOL_TICK: float = 0.5
const BURN_DURATION_SEC: float = 3.0
const DB_TICK_INTERVAL: float = 0.20
const SINGULARITY_INTERVAL: float = 2.5
const SINGULARITY_ACTIVE_DUR: float = 0.75
const SINGULARITY_PULL_SPEED: float = 11.0
const EXEC_CHANCE_SWORD_ASC: float = 0.03
const SOLAR_SURF_SPEED_THRESH: float = 30.0
const SOLAR_SURF_WIDTH_MULT: float = 1.40

const PROJ_KIND_FIRESTAFF: int = 0
const PROJ_KIND_BOW: int = 1
const PROJ_KIND_SNIPER: int = 2
const PROJ_KIND_FLASK: int = 3
const PROJ_KIND_SOUL: int = 4
const PROJ_KIND_CACTUS_SPIKE: int = 5
const MELEE_KIND_SWORD: int = 0
const MELEE_KIND_KATANA: int = 1
const ORBIT_KIND_CHUNKER: int = 0
const ORBIT_KIND_AEGIS: int = 1
const ORBIT_KIND_DEAD_BOB: int = 2
const AOE_KIND_FLAME: int = 0
const AOE_KIND_FROST: int = 1
const AOE_KIND_POISON: int = 2
const AOE_KIND_PROC_RING: int = 3
const BEAM_KIND_LIGHTNING: int = 0
const BEAM_KIND_FLAME: int = 1
const RICO_KIND_BONE: int = 0
const RICO_KIND_REVOLVER: int = 1
const RICO_KIND_BANANARANG: int = 2

const SOUL_HOMING_RANGE: float = 50.0
const SOUL_SPEED: float = 28.0
const CACTUS_SPIKE_SPEED: float = 34.0
const DEAD_BOB_CHASE_RANGE: float = 18.0
const DEAD_BOB_SPEED: float = 14.0

var _targeter: VerticalTargeter = VerticalTargeter.new()
var _sim_time: float = 0.0
var _initialized: bool = false
var _last_player_pos: Vector3 = Vector3.ZERO
var _has_last_player_pos: bool = false
var _player_horiz_speed: float = 0.0
var _singularity_timer: float = SINGULARITY_INTERVAL
var _singularity_pull_left: float = 0.0
var _connected_bus_id: int = 0
var _blast_query_out: PackedInt32Array = PackedInt32Array()
var _blast_flush_active: bool = false
var last_hit_audio_family: int = SfxSynth.WeaponFamily.BONK
var last_fire_audio_family: int = SfxSynth.WeaponFamily.BONK
var _instant_hit_audio_family: int = -1


static func get_weapon_audio_family(weapon_id: StringName) -> int:
	match weapon_id:
		&"sword", &"katana":
			return SfxSynth.WeaponFamily.SLASH
		&"chunkers", &"bone", &"bananarang", &"aegis":
			return SfxSynth.WeaponFamily.BONK
		&"firestaff", &"flamewalker", &"dragons_breath":
			return SfxSynth.WeaponFamily.FIRE
		&"bow", &"revolver", &"sniper_rifle":
			return SfxSynth.WeaponFamily.BALLISTIC
		&"lightning_staff", &"frostwalker":
			return SfxSynth.WeaponFamily.ZAP_FROST
		&"aura", &"poison_flask":
			return SfxSynth.WeaponFamily.AURA_ACID
	return SfxSynth.WeaponFamily.BONK


func get_last_hit_audio_family() -> int:
	return last_hit_audio_family


func get_last_fire_audio_family() -> int:
	return last_fire_audio_family

# Continuous Dragon's Breath rotating beam state (rendered via _beam_mm).
var _db_active: bool = false
var _db_life: float = 0.0
var _db_max_life: float = 1.2
var _db_angle: float = 0.0
var _db_ang_spd: float = 2.4
var _db_range: float = 16.0
var _db_size: float = 1.0
var _db_proj_cnt: int = 1
var _db_dmg: float = 16.0
var _db_kb: float = 2.5
var _db_crit: float = 0.0
var _db_cdmg: float = 0.0
var _db_tick_cd: float = 0.0
var _db_proc_coeff: float = 0.70

# 6 archetype MultiMeshes + 1 hit-spark MultiMesh.
var _proj_mmi: MultiMeshInstance3D
var _proj_mm: MultiMesh
var _melee_mmi: MultiMeshInstance3D
var _melee_mm: MultiMesh
var _orbit_mmi: MultiMeshInstance3D
var _orbit_mm: MultiMesh
var _aoe_mmi: MultiMeshInstance3D
var _aoe_mm: MultiMesh
var _beam_mmi: MultiMeshInstance3D
var _beam_mm: MultiMesh
var _rico_mmi: MultiMeshInstance3D
var _rico_mm: MultiMesh
var _banana_mmi: MultiMeshInstance3D
var _banana_mm: MultiMesh
var _rico_vis_count: int = 0
var _banana_vis_count: int = 0
var _spark_mmi: MultiMeshInstance3D
var _spark_mm: MultiMesh

# KillAura visual (shown only when Aura weapon is equipped).
var _aura_root: Node3D
var _aura_quad: MeshInstance3D
var _aura_rim: MeshInstance3D
var _aura_rim_mat: ShaderMaterial
var _aura_radius: float = 4.8
var _aura_pulse: float = 0.0
var _aura_equipped: bool = false

# 1. Ballistic Projectile SoA (Firestaff, Bow, Sniper, Flask, Soul Harvester, Cactus Spike).
var _p_count: int = 0
var _p_kind: PackedByteArray = PackedByteArray()
var _p_pos_x: PackedFloat32Array = PackedFloat32Array()
var _p_pos_y: PackedFloat32Array = PackedFloat32Array()
var _p_pos_z: PackedFloat32Array = PackedFloat32Array()
var _p_vel_x: PackedFloat32Array = PackedFloat32Array()
var _p_vel_y: PackedFloat32Array = PackedFloat32Array()
var _p_vel_z: PackedFloat32Array = PackedFloat32Array()
var _p_life: PackedFloat32Array = PackedFloat32Array()
var _p_dmg: PackedFloat32Array = PackedFloat32Array()
var _p_size: PackedFloat32Array = PackedFloat32Array()
var _p_aoe: PackedFloat32Array = PackedFloat32Array()
var _p_kb: PackedFloat32Array = PackedFloat32Array()
var _p_crit: PackedFloat32Array = PackedFloat32Array()
var _p_cdmg: PackedFloat32Array = PackedFloat32Array()
var _p_proc_coeff: PackedFloat32Array = PackedFloat32Array()
var _p_proc_mask: PackedInt64Array = PackedInt64Array()
var _p_boss_mask: PackedInt32Array = PackedInt32Array()
var _p_hit_uids: PackedInt32Array = PackedInt32Array()
var _p_hit_head: PackedByteArray = PackedByteArray()

# 2. Melee Arc SoA (Sword, Katana).
var _m_count: int = 0
var _m_kind: PackedByteArray = PackedByteArray()
var _m_exec_chance: PackedFloat32Array = PackedFloat32Array()
var _m_pos_x: PackedFloat32Array = PackedFloat32Array()
var _m_pos_y: PackedFloat32Array = PackedFloat32Array()
var _m_pos_z: PackedFloat32Array = PackedFloat32Array()
var _m_yaw: PackedFloat32Array = PackedFloat32Array()
var _m_life: PackedFloat32Array = PackedFloat32Array()
var _m_max_life: PackedFloat32Array = PackedFloat32Array()
var _m_radius: PackedFloat32Array = PackedFloat32Array()
var _m_dmg: PackedFloat32Array = PackedFloat32Array()
var _m_kb: PackedFloat32Array = PackedFloat32Array()
var _m_crit: PackedFloat32Array = PackedFloat32Array()
var _m_cdmg: PackedFloat32Array = PackedFloat32Array()
var _m_proc_coeff: PackedFloat32Array = PackedFloat32Array()
var _m_swing_dir: PackedFloat32Array = PackedFloat32Array()
var _m_boss_mask: PackedInt32Array = PackedInt32Array()
var _m_hit_uids: PackedInt32Array = PackedInt32Array()
var _m_hit_head: PackedByteArray = PackedByteArray()

# 3. Orbital SoA (Chunkers, Aegis, Dead Bob ghosts).
var _o_count: int = 0
var _o_kind: PackedByteArray = PackedByteArray()
var _o_angle: PackedFloat32Array = PackedFloat32Array()
var _o_ang_spd: PackedFloat32Array = PackedFloat32Array()
var _o_orbit_r: PackedFloat32Array = PackedFloat32Array()
var _o_boulder_r: PackedFloat32Array = PackedFloat32Array()
var _o_pos_x: PackedFloat32Array = PackedFloat32Array()
var _o_pos_z: PackedFloat32Array = PackedFloat32Array()
var _o_life: PackedFloat32Array = PackedFloat32Array()
var _o_dmg: PackedFloat32Array = PackedFloat32Array()
var _o_kb: PackedFloat32Array = PackedFloat32Array()
var _o_crit: PackedFloat32Array = PackedFloat32Array()
var _o_cdmg: PackedFloat32Array = PackedFloat32Array()
var _o_proc_coeff: PackedFloat32Array = PackedFloat32Array()
var _o_boss_cd: PackedFloat32Array = PackedFloat32Array()
var _o_hit_uids: PackedInt32Array = PackedInt32Array()
var _o_hit_times: PackedFloat32Array = PackedFloat32Array()
var _o_hit_head: PackedByteArray = PackedByteArray()

# 4. Ground AoE & Trails SoA (Flamewalker, Frostwalker, Poison Flask, proc blast rings).
var _a_count: int = 0
var _a_kind: PackedByteArray = PackedByteArray()
var _a_pos_x: PackedFloat32Array = PackedFloat32Array()
var _a_pos_y: PackedFloat32Array = PackedFloat32Array()
var _a_pos_z: PackedFloat32Array = PackedFloat32Array()
var _a_nx: PackedFloat32Array = PackedFloat32Array()
var _a_ny: PackedFloat32Array = PackedFloat32Array()
var _a_nz: PackedFloat32Array = PackedFloat32Array()
var _a_radius: PackedFloat32Array = PackedFloat32Array()
var _a_life: PackedFloat32Array = PackedFloat32Array()
var _a_max_life: PackedFloat32Array = PackedFloat32Array()
var _a_tick_cd: PackedFloat32Array = PackedFloat32Array()
var _a_tick_interval: PackedFloat32Array = PackedFloat32Array()
var _a_dmg: PackedFloat32Array = PackedFloat32Array()
var _a_kb: PackedFloat32Array = PackedFloat32Array()
var _a_crit: PackedFloat32Array = PackedFloat32Array()
var _a_cdmg: PackedFloat32Array = PackedFloat32Array()
var _a_proc_coeff: PackedFloat32Array = PackedFloat32Array()
var _a_slow: PackedFloat32Array = PackedFloat32Array()
var _a_burn_dur: PackedFloat32Array = PackedFloat32Array()
var _a_poison_dur_mult: PackedFloat32Array = PackedFloat32Array()

# 5. Chain / Beam SoA (Lightning Staff, Dragon's Breath).
var _b_count: int = 0
var _b_kind: PackedByteArray = PackedByteArray()
var _b_ax: PackedFloat32Array = PackedFloat32Array()
var _b_ay: PackedFloat32Array = PackedFloat32Array()
var _b_az: PackedFloat32Array = PackedFloat32Array()
var _b_bx: PackedFloat32Array = PackedFloat32Array()
var _b_by: PackedFloat32Array = PackedFloat32Array()
var _b_bz: PackedFloat32Array = PackedFloat32Array()
var _b_life: PackedFloat32Array = PackedFloat32Array()
var _b_max_life: PackedFloat32Array = PackedFloat32Array()
var _b_width: PackedFloat32Array = PackedFloat32Array()

# 6. Ricochet SoA (Bone, Revolver, Bananarang).
var _r_count: int = 0
var _r_kind: PackedByteArray = PackedByteArray()
var _r_phase: PackedByteArray = PackedByteArray()
var _r_pierce: PackedByteArray = PackedByteArray()
var _r_max_life: PackedFloat32Array = PackedFloat32Array()
var _r_pos_x: PackedFloat32Array = PackedFloat32Array()
var _r_pos_y: PackedFloat32Array = PackedFloat32Array()
var _r_pos_z: PackedFloat32Array = PackedFloat32Array()
var _r_vel_x: PackedFloat32Array = PackedFloat32Array()
var _r_vel_y: PackedFloat32Array = PackedFloat32Array()
var _r_vel_z: PackedFloat32Array = PackedFloat32Array()
var _r_speed: PackedFloat32Array = PackedFloat32Array()
var _r_life: PackedFloat32Array = PackedFloat32Array()
var _r_bounces_left: PackedInt32Array = PackedInt32Array()
var _r_dmg: PackedFloat32Array = PackedFloat32Array()
var _r_size: PackedFloat32Array = PackedFloat32Array()
var _r_kb: PackedFloat32Array = PackedFloat32Array()
var _r_crit: PackedFloat32Array = PackedFloat32Array()
var _r_cdmg: PackedFloat32Array = PackedFloat32Array()
var _r_proc_coeff: PackedFloat32Array = PackedFloat32Array()
var _r_spin: PackedFloat32Array = PackedFloat32Array()
var _r_boss_mask: PackedInt32Array = PackedInt32Array()
var _r_hit_uids: PackedInt32Array = PackedInt32Array()
var _r_hit_head: PackedByteArray = PackedByteArray()

# Hit-spark SoA (MAX_SPARKS = 64).
var _s_count: int = 0
var _s_pos_x: PackedFloat32Array = PackedFloat32Array()
var _s_pos_y: PackedFloat32Array = PackedFloat32Array()
var _s_pos_z: PackedFloat32Array = PackedFloat32Array()
var _s_vel_x: PackedFloat32Array = PackedFloat32Array()
var _s_vel_y: PackedFloat32Array = PackedFloat32Array()
var _s_vel_z: PackedFloat32Array = PackedFloat32Array()
var _s_life: PackedFloat32Array = PackedFloat32Array()
var _s_max_life: PackedFloat32Array = PackedFloat32Array()
var _s_r: PackedFloat32Array = PackedFloat32Array()
var _s_g: PackedFloat32Array = PackedFloat32Array()
var _s_b: PackedFloat32Array = PackedFloat32Array()

# Scratch buffer for chain-beam dedup (zero heap alloc).
var _chain_visited: PackedInt32Array = PackedInt32Array()

# Lightweight non-invasive slow tracker for Frostwalker.
var _slow_count: int = 0
var _slow_uid: PackedInt32Array = PackedInt32Array()
var _slow_hint_idx: PackedInt32Array = PackedInt32Array()
var _slow_timer: PackedFloat32Array = PackedFloat32Array()
var _slow_orig_speed: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_allocate_buffers()
	_build_multimeshes()
	_build_aura_visual()


func _allocate_buffers() -> void:
	_p_kind.resize(MAX_PROJ)
	_p_pos_x.resize(MAX_PROJ); _p_pos_y.resize(MAX_PROJ); _p_pos_z.resize(MAX_PROJ)
	_p_vel_x.resize(MAX_PROJ); _p_vel_y.resize(MAX_PROJ); _p_vel_z.resize(MAX_PROJ)
	_p_life.resize(MAX_PROJ); _p_dmg.resize(MAX_PROJ); _p_size.resize(MAX_PROJ)
	_p_aoe.resize(MAX_PROJ); _p_kb.resize(MAX_PROJ)
	_p_crit.resize(MAX_PROJ); _p_cdmg.resize(MAX_PROJ)
	_p_proc_coeff.resize(MAX_PROJ); _p_proc_mask.resize(MAX_PROJ)
	_p_boss_mask.resize(MAX_PROJ)
	_p_hit_uids.resize(MAX_PROJ * HIT_DEDUP_STRIDE)
	_p_hit_head.resize(MAX_PROJ)

	_m_kind.resize(MAX_MELEE); _m_exec_chance.resize(MAX_MELEE)
	_m_pos_x.resize(MAX_MELEE); _m_pos_y.resize(MAX_MELEE); _m_pos_z.resize(MAX_MELEE)
	_m_yaw.resize(MAX_MELEE); _m_life.resize(MAX_MELEE); _m_max_life.resize(MAX_MELEE)
	_m_radius.resize(MAX_MELEE); _m_dmg.resize(MAX_MELEE); _m_kb.resize(MAX_MELEE)
	_m_crit.resize(MAX_MELEE); _m_cdmg.resize(MAX_MELEE); _m_proc_coeff.resize(MAX_MELEE); _m_swing_dir.resize(MAX_MELEE)
	_m_boss_mask.resize(MAX_MELEE)
	_m_hit_uids.resize(MAX_MELEE * MELEE_DEDUP_STRIDE)
	_m_hit_head.resize(MAX_MELEE)

	_o_kind.resize(MAX_ORBIT)
	_o_angle.resize(MAX_ORBIT); _o_ang_spd.resize(MAX_ORBIT)
	_o_orbit_r.resize(MAX_ORBIT); _o_boulder_r.resize(MAX_ORBIT)
	_o_pos_x.resize(MAX_ORBIT); _o_pos_z.resize(MAX_ORBIT)
	_o_life.resize(MAX_ORBIT); _o_dmg.resize(MAX_ORBIT); _o_kb.resize(MAX_ORBIT)
	_o_crit.resize(MAX_ORBIT); _o_cdmg.resize(MAX_ORBIT); _o_proc_coeff.resize(MAX_ORBIT); _o_boss_cd.resize(MAX_ORBIT)
	_o_hit_uids.resize(MAX_ORBIT * HIT_DEDUP_STRIDE)
	_o_hit_times.resize(MAX_ORBIT * HIT_DEDUP_STRIDE)
	_o_hit_head.resize(MAX_ORBIT)

	_a_kind.resize(MAX_AOE)
	_a_pos_x.resize(MAX_AOE); _a_pos_y.resize(MAX_AOE); _a_pos_z.resize(MAX_AOE)
	_a_nx.resize(MAX_AOE); _a_ny.resize(MAX_AOE); _a_nz.resize(MAX_AOE)
	_a_radius.resize(MAX_AOE); _a_life.resize(MAX_AOE); _a_max_life.resize(MAX_AOE)
	_a_tick_cd.resize(MAX_AOE); _a_tick_interval.resize(MAX_AOE)
	_a_dmg.resize(MAX_AOE); _a_kb.resize(MAX_AOE)
	_a_crit.resize(MAX_AOE); _a_cdmg.resize(MAX_AOE); _a_proc_coeff.resize(MAX_AOE); _a_slow.resize(MAX_AOE)
	_a_burn_dur.resize(MAX_AOE); _a_poison_dur_mult.resize(MAX_AOE)

	_b_kind.resize(MAX_BEAM)
	_b_ax.resize(MAX_BEAM); _b_ay.resize(MAX_BEAM); _b_az.resize(MAX_BEAM)
	_b_bx.resize(MAX_BEAM); _b_by.resize(MAX_BEAM); _b_bz.resize(MAX_BEAM)
	_b_life.resize(MAX_BEAM); _b_max_life.resize(MAX_BEAM); _b_width.resize(MAX_BEAM)

	_r_kind.resize(MAX_RICO)
	_r_phase.resize(MAX_RICO); _r_pierce.resize(MAX_RICO); _r_max_life.resize(MAX_RICO)
	_r_pos_x.resize(MAX_RICO); _r_pos_y.resize(MAX_RICO); _r_pos_z.resize(MAX_RICO)
	_r_vel_x.resize(MAX_RICO); _r_vel_y.resize(MAX_RICO); _r_vel_z.resize(MAX_RICO)
	_r_speed.resize(MAX_RICO); _r_life.resize(MAX_RICO); _r_bounces_left.resize(MAX_RICO)
	_r_dmg.resize(MAX_RICO); _r_size.resize(MAX_RICO); _r_kb.resize(MAX_RICO)
	_r_crit.resize(MAX_RICO); _r_cdmg.resize(MAX_RICO); _r_proc_coeff.resize(MAX_RICO); _r_spin.resize(MAX_RICO)
	_r_boss_mask.resize(MAX_RICO)
	_r_hit_uids.resize(MAX_RICO * HIT_DEDUP_STRIDE)
	_r_hit_head.resize(MAX_RICO)

	_s_pos_x.resize(MAX_SPARKS); _s_pos_y.resize(MAX_SPARKS); _s_pos_z.resize(MAX_SPARKS)
	_s_vel_x.resize(MAX_SPARKS); _s_vel_y.resize(MAX_SPARKS); _s_vel_z.resize(MAX_SPARKS)
	_s_life.resize(MAX_SPARKS); _s_max_life.resize(MAX_SPARKS)
	_s_r.resize(MAX_SPARKS); _s_g.resize(MAX_SPARKS); _s_b.resize(MAX_SPARKS)

	_chain_visited.resize(32)
	_blast_query_out.resize(EnemyPool.MAX_ENEMIES)
	_slow_uid.resize(MAX_SLOW_TRACK)
	_slow_hint_idx.resize(MAX_SLOW_TRACK)
	_slow_timer.resize(MAX_SLOW_TRACK)
	_slow_orig_speed.resize(MAX_SLOW_TRACK)


func _make_mmi(node_name: String, mesh: Mesh, max_count: int, mat: Material) -> Array:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = max_count
	mm.visible_instance_count = 0
	mm.custom_aabb = MULTIMESH_CUSTOM_AABB

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	return [mmi, mm]


func _make_unshaded_mat(alpha: bool = false, double_sided: bool = false, additive: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.22, 1.22, 1.22)
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mat


const MAX_DB_BEAMS: int = 6
const DB_MAX_VIS_WIDTH: float = 2.2
const DB_MAX_VIS_LENGTH: float = 14.0
const DB_BEAM_HOVER_Y: float = 0.35
const MAX_VIS_AOE: int = 10


func _make_weapon_glow_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/weapon_glow.gdshader")
	return mat


func _make_weapon_beam_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

varying float v_fade;

void vertex() {
	v_fade = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);
}

void fragment() {
	float c_alpha = clamp(v_fade * COLOR.a, 0.0, 1.0);
	float edge_dist = abs(UV.x * 2.0 - 1.0);
	float tip_fade = (1.0 - smoothstep(0.72, 1.0, UV.y)) * smoothstep(0.0, 0.08, UV.y);
	float flick = 0.88 + 0.12 * sin(TIME * 28.0 - UV.y * 14.0);
	float core_mask = (1.0 - smoothstep(0.08, 0.42, edge_dist)) * (1.0 - smoothstep(0.55, 0.95, UV.y));
	float shape_alpha = (1.0 - smoothstep(0.42, 1.0, edge_dist)) * tip_fade * flick;
	vec3 final_rgb = mix(COLOR.rgb * 1.18, vec3(1.0), core_mask);
	ALBEDO = final_rgb;
	ALPHA = clamp(shape_alpha * c_alpha, 0.0, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	return mat


func _make_glow_mmi(node_name: String, mesh: Mesh, max_count: int, mat: Material, default_mode: float) -> Array:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = max_count
	for i: int in range(max_count):
		mm.set_instance_custom_data(i, Color(default_mode, 1.0, 0.0, 0.0))
	mm.visible_instance_count = 0
	mm.custom_aabb = MULTIMESH_CUSTOM_AABB

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	return [mmi, mm]


func _build_crescent_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 14
	var half_arc: float = deg_to_rad(60.0)
	var r_inner: float = 0.36
	var r_outer: float = 1.0
	for i: int in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-half_arc, half_arc, t0)
		var a1: float = lerpf(-half_arc, half_arc, t1)
		var taper0: float = sin(t0 * PI)
		var taper1: float = sin(t1 * PI)
		var ri0: float = lerpf(r_outer * 0.90, r_inner, taper0)
		var ri1: float = lerpf(r_outer * 0.90, r_inner, taper1)
		var c0: float = sin(a0); var s0: float = -cos(a0)
		var c1: float = sin(a1); var s1: float = -cos(a1)

		var v_in0 := Vector3(c0 * ri0, 0.0, s0 * ri0)
		var v_out0 := Vector3(c0 * r_outer, 0.0, s0 * r_outer)
		var v_in1 := Vector3(c1 * ri1, 0.0, s1 * ri1)
		var v_out1 := Vector3(c1 * r_outer, 0.0, s1 * r_outer)

		var col_in := Color(1.0, 1.0, 1.0, 0.25)
		var col_out := Color(1.0, 1.0, 1.0, 1.0)
		var uv_in0 := Vector2(t0, 0.0)
		var uv_out0 := Vector2(t0, 1.0)
		var uv_in1 := Vector2(t1, 0.0)
		var uv_out1 := Vector2(t1, 1.0)
		st.set_uv(uv_in0); st.set_color(col_in); st.add_vertex(v_in0)
		st.set_uv(uv_out0); st.set_color(col_out); st.add_vertex(v_out0)
		st.set_uv(uv_out1); st.set_color(col_out); st.add_vertex(v_out1)

		st.set_uv(uv_in0); st.set_color(col_in); st.add_vertex(v_in0)
		st.set_uv(uv_out1); st.set_color(col_out); st.add_vertex(v_out1)
		st.set_uv(uv_in1); st.set_color(col_in); st.add_vertex(v_in1)
	return st.commit()


func _build_ground_ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 24
	var r_mid: float = 0.72
	var r_outer: float = 1.0
	var col_w := Color(1.0, 1.0, 1.0, 1.0)
	var center := Vector3(0.0, 0.0, 0.0)
	var uv_center := Vector2(0.5, 0.5)
	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var c0: float = cos(a0); var s0: float = sin(a0)
		var c1: float = cos(a1); var s1: float = sin(a1)
		var m0 := Vector3(c0 * r_mid, 0.0, s0 * r_mid)
		var m1 := Vector3(c1 * r_mid, 0.0, s1 * r_mid)
		var o0 := Vector3(c0 * r_outer, 0.0, s0 * r_outer)
		var o1 := Vector3(c1 * r_outer, 0.0, s1 * r_outer)
		var uv_m0 := Vector2(0.5 + c0 * r_mid * 0.5, 0.5 + s0 * r_mid * 0.5)
		var uv_m1 := Vector2(0.5 + c1 * r_mid * 0.5, 0.5 + s1 * r_mid * 0.5)
		var uv_o0 := Vector2(0.5 + c0 * 0.5, 0.5 + s0 * 0.5)
		var uv_o1 := Vector2(0.5 + c1 * 0.5, 0.5 + s1 * 0.5)
		# Inner disc
		st.set_uv(uv_center); st.set_color(col_w); st.add_vertex(center)
		st.set_uv(uv_m1); st.set_color(col_w); st.add_vertex(m1)
		st.set_uv(uv_m0); st.set_color(col_w); st.add_vertex(m0)
		# Outer rim
		st.set_uv(uv_m0); st.set_color(col_w); st.add_vertex(m0)
		st.set_uv(uv_m1); st.set_color(col_w); st.add_vertex(m1)
		st.set_uv(uv_o1); st.set_color(col_w); st.add_vertex(o1)
		st.set_uv(uv_m0); st.set_color(col_w); st.add_vertex(m0)
		st.set_uv(uv_o1); st.set_color(col_w); st.add_vertex(o1)
		st.set_uv(uv_o0); st.set_color(col_w); st.add_vertex(o0)
	return st.commit()


func _build_beam_prism_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_w := Color(1.0, 1.0, 1.0, 1.0)
	var n_up := Vector3.UP
	# Single-layer ground-aligned tapered flame ribbon/wedge along +Z (CW from +Y for cull_back).
	var z_stops := PackedFloat32Array([0.0, 0.45, 1.0])
	var hw_stops := PackedFloat32Array([0.18, 0.50, 0.10])
	for s: int in range(z_stops.size() - 1):
		var z0: float = z_stops[s]
		var z1: float = z_stops[s + 1]
		var hw0: float = hw_stops[s]
		var hw1: float = hw_stops[s + 1]
		var l0 := Vector3(-hw0, 0.0, z0)
		var r0 := Vector3(hw0, 0.0, z0)
		var r1 := Vector3(hw1, 0.0, z1)
		var l1 := Vector3(-hw1, 0.0, z1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, z0)); st.set_color(col_w); st.add_vertex(l0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, z0)); st.set_color(col_w); st.add_vertex(r0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, z1)); st.set_color(col_w); st.add_vertex(r1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, z0)); st.set_color(col_w); st.add_vertex(l0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, z1)); st.set_color(col_w); st.add_vertex(r1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, z1)); st.set_color(col_w); st.add_vertex(l1)
	return st.commit()


func _add_boulder_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n); st.set_color(col); st.add_vertex(a)
	st.set_normal(n); st.set_color(col); st.add_vertex(b)
	st.set_normal(n); st.set_color(col); st.add_vertex(c)


func _build_rune_boulder_mesh() -> ArrayMesh:
	# Faceted PS1 carved rune-boulder (24 tris) with sunlit top, dark underside, and cyan/gold rune facets.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = 0.56
	var top := Vector3(0.0, r * 0.96, 0.0)
	var bot := Vector3(0.0, -r * 0.88, 0.0)
	var segs: int = 6
	var hi: Array[Vector3] = []
	var lo: Array[Vector3] = []
	for i: int in range(segs):
		var a_hi: float = TAU * float(i) / float(segs)
		var a_lo: float = a_hi + TAU / float(segs * 2)
		var wob_hi: float = 0.92 + 0.16 * sin(float(i) * 2.3)
		var wob_lo: float = 0.94 + 0.14 * cos(float(i) * 1.9)
		hi.append(Vector3(cos(a_hi) * r * wob_hi, r * 0.34, sin(a_hi) * r * wob_hi))
		lo.append(Vector3(cos(a_lo) * r * wob_lo, -r * 0.30, sin(a_lo) * r * wob_lo))
	var col_top := Color(0.76, 0.82, 0.90)
	var col_mid := Color(0.50, 0.54, 0.62)
	var col_bot := Color(0.28, 0.31, 0.38)
	var col_rune_cyan := Color(0.36, 0.96, 1.0)
	var col_rune_gold := Color(1.0, 0.82, 0.34)
	for i: int in range(segs):
		var ni: int = (i + 1) % segs
		_add_boulder_tri(st, top, hi[ni], hi[i], col_top)
		var side_col: Color = col_mid
		if i == 0 or i == 3:
			side_col = col_rune_cyan
		elif i == 2 or i == 5:
			side_col = col_rune_gold
		_add_boulder_tri(st, hi[i], hi[ni], lo[i], side_col)
		_add_boulder_tri(st, lo[i], hi[ni], lo[ni], col_mid)
		_add_boulder_tri(st, bot, lo[i], lo[ni], col_bot)
	return st.commit()


func _build_multimeshes() -> void:
	var glow_mat: ShaderMaterial = _make_weapon_glow_mat()

	# 1. Ballistic Projectiles (Firestaff sphere & Bow/Sniper elongated bolts)
	var proj_mesh := SphereMesh.new()
	proj_mesh.radius = 0.32
	proj_mesh.height = 0.64
	proj_mesh.radial_segments = 8
	proj_mesh.rings = 5
	var p_pair: Array = _make_mmi("ProjMultiMesh", proj_mesh, MAX_PROJ, _make_unshaded_mat(false, false, false))
	_proj_mmi = p_pair[0]; _proj_mm = p_pair[1]

	# 2. Melee Arcs (Sword / Katana / Dexecutioner glowing crescent, mode 0)
	var m_pair: Array = _make_glow_mmi("MeleeArcMultiMesh", _build_crescent_mesh(), MAX_MELEE, glow_mat, 0.0)
	_melee_mmi = m_pair[0]; _melee_mm = m_pair[1]

	# 3. Orbitals (Chunkers faceted vertex-shaded rune boulders, Aegis, Dead Bob)
	var orbit_mat := StandardMaterial3D.new()
	orbit_mat.vertex_color_use_as_albedo = true
	orbit_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	orbit_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	orbit_mat.roughness = 0.92
	orbit_mat.metallic = 0.0
	var o_pair: Array = _make_mmi("OrbitalMultiMesh", _build_rune_boulder_mesh(), MAX_ORBIT, orbit_mat)
	_orbit_mmi = o_pair[0]; _orbit_mm = o_pair[1]

	# 4. Ground AoE & Trails (Flamewalker, Frostwalker, Poison Flask glowing rings, mode 1)
	var a_pair: Array = _make_glow_mmi("GroundAoEMultiMesh", _build_ground_ring_mesh(), MAX_AOE, glow_mat, 1.0)
	_aoe_mmi = a_pair[0]; _aoe_mm = a_pair[1]

	# 5. Chain & Beam (Lightning Staff, Dragon's Breath single-sided flame ribbons, mode 2)
	var b_pair: Array = _make_glow_mmi("ChainBeamMultiMesh", _build_beam_prism_mesh(), MAX_BEAM, _make_weapon_beam_mat(), 2.0)
	_beam_mmi = b_pair[0]; _beam_mm = b_pair[1]

	# 6. Ricochet (Bone, Revolver)
	var rico_mesh := BoxMesh.new()
	rico_mesh.size = Vector3(0.24, 0.16, 0.78)
	var r_pair: Array = _make_mmi("RicochetMultiMesh", rico_mesh, MAX_RICO, _make_unshaded_mat(false, false, false))
	_rico_mmi = r_pair[0]; _rico_mm = r_pair[1]

	# 6b. Bananarang (curved crescent boomerang)
	var banana_mat := StandardMaterial3D.new()
	banana_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	banana_mat.vertex_color_use_as_albedo = true
	var bn_pair: Array = _make_mmi("BananarangMultiMesh", _build_bananarang_mesh(), MAX_RICO, banana_mat)
	_banana_mmi = bn_pair[0]; _banana_mm = bn_pair[1]

	# Hit Sparks (MAX_SPARKS = 64)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.18
	spark_mesh.height = 0.36
	spark_mesh.radial_segments = 4
	spark_mesh.rings = 2
	var s_pair: Array = _make_mmi("HitSparkMultiMesh", spark_mesh, MAX_SPARKS, _make_unshaded_mat(true, false, true))
	_spark_mmi = s_pair[0]; _spark_mm = s_pair[1]


func _build_aura_visual() -> void:
	_aura_root = Node3D.new()
	_aura_root.name = "KillAuraVisual"
	_aura_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_aura_root.visible = false
	add_child(_aura_root)

	var quad_mat := StandardMaterial3D.new()
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quad_mat.albedo_texture = KillAura.build_pixel_ring_texture()
	quad_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.90)

	_aura_quad = MeshInstance3D.new()
	_aura_quad.mesh = KillAura.build_circle_quad_mesh()
	_aura_quad.material_override = quad_mat
	_aura_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_root.add_child(_aura_quad)

	_aura_rim_mat = KillAura.build_wispy_rim_material()
	_aura_rim = MeshInstance3D.new()
	_aura_rim.mesh = KillAura.build_wispy_rim_mesh()
	_aura_rim.material_override = _aura_rim_mat
	_aura_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_root.add_child(_aura_rim)


func prepare_warmup() -> void:
	_ensure_initialized()
	var tiny := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.05), Vector3(0.0, -25.0, 0.0))
	var mmis: Array[MultiMeshInstance3D] = [_proj_mmi, _melee_mmi, _orbit_mmi, _aoe_mmi, _beam_mmi, _rico_mmi, _banana_mmi, _spark_mmi]
	for mmi: MultiMeshInstance3D in mmis:
		mmi.multimesh.set_instance_transform(0, tiny)
		mmi.multimesh.set_instance_color(0, Color.WHITE)
		mmi.multimesh.visible_instance_count = 1
		mmi.visible = true
	_melee_mm.set_instance_custom_data(0, Color(0.0, 1.0, 0.0, 0.0))
	_aoe_mm.set_instance_custom_data(0, Color(1.0, 1.0, 0.0, 0.0))
	_beam_mm.set_instance_custom_data(0, Color(2.0, 1.0, 0.0, 0.0))
	_aura_root.visible = true
	_aura_root.position = Vector3(0.0, -25.0, 0.0)


func finish_warmup() -> void:
	reset_pool()


func reset_pool() -> void:
	_ensure_initialized()
	_p_count = 0
	_m_count = 0
	_o_count = 0
	_a_count = 0
	_b_count = 0
	_r_count = 0
	_s_count = 0
	_slow_count = 0
	_has_last_player_pos = false
	_aura_equipped = false
	_aura_pulse = 0.0
	_sync_all_visibility()
	if _aura_root != null:
		_aura_root.visible = false


func _sync_all_visibility() -> void:
	_proj_mm.visible_instance_count = _p_count; _proj_mmi.visible = _p_count > 0
	_melee_mm.visible_instance_count = _m_count; _melee_mmi.visible = _m_count > 0
	_orbit_mm.visible_instance_count = _o_count; _orbit_mmi.visible = _o_count > 0
	var vis_aoe: int = mini(_a_count, MAX_VIS_AOE)
	_aoe_mm.visible_instance_count = vis_aoe; _aoe_mmi.visible = vis_aoe > 0
	_beam_mm.visible_instance_count = _b_count; _beam_mmi.visible = _b_count > 0
	if _r_count == 0:
		_rico_vis_count = 0
		_banana_vis_count = 0
	_rico_mm.visible_instance_count = _rico_vis_count; _rico_mmi.visible = _rico_vis_count > 0
	_banana_mm.visible_instance_count = _banana_vis_count; _banana_mmi.visible = _banana_vis_count > 0
	_spark_mm.visible_instance_count = _s_count; _spark_mmi.visible = _s_count > 0


static func _basis_from_up(up: Vector3, yaw: float) -> Basis:
	var n: Vector3 = up.normalized()
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right: Vector3 = fwd.cross(n)
	if right.length_squared() < 0.0001:
		right = Vector3(1.0, 0.0, 0.0).cross(n)
	right = right.normalized()
	var aligned_fwd: Vector3 = n.cross(right).normalized()
	return Basis(right, n, aligned_fwd)


func sync_aura_visual(player_pos: Vector3, delta: float) -> void:
	if _aura_root == null:
		return
	_aura_root.visible = _aura_equipped
	if not _aura_equipped:
		return
	_aura_pulse = maxf(0.0, _aura_pulse - delta * 4.0)
	var gy: float = TerrainMath.get_height(player_pos.x, player_pos.z)
	var n: Vector3 = TerrainMath.get_normal(player_pos.x, player_pos.z)
	_aura_root.position = Vector3(player_pos.x, gy + GROUND_DISC_LIFT_Y, player_pos.z)
	var b: Basis = _basis_from_up(n, _sim_time * 0.35)
	_aura_root.basis = b.scaled(Vector3(_aura_radius, 1.0, _aura_radius))
	if _aura_rim_mat != null:
		_aura_rim_mat.set_shader_parameter("pulse_boost", _aura_pulse)


func _ensure_bus_connected(bus: ItemTriggerBus) -> void:
	if bus == null:
		return
	var bid: int = bus.get_instance_id()
	if _connected_bus_id == bid:
		return
	_connected_bus_id = bid
	if not bus.soul_harvester_spawn.is_connected(spawn_soul_harvester_souls):
		bus.soul_harvester_spawn.connect(spawn_soul_harvester_souls)
	if not bus.dead_bob_spawn.is_connected(spawn_dead_bob):
		bus.dead_bob_spawn.connect(spawn_dead_bob)
	if not bus.cactus_spikes_spawn.is_connected(spawn_cactus_spikes):
		bus.cactus_spikes_spawn.connect(spawn_cactus_spikes)


func spawn_soul_harvester_souls(world_pos: Vector3, count: int, damage: float) -> void:
	var n: int = maxi(count, 0)
	for k: int in range(n):
		var ang: float = _sim_time * 3.7 + float(k) * (TAU / float(maxi(n, 1)))
		var dir := Vector3(cos(ang), 0.35, sin(ang)).normalized()
		_spawn_projectile(
			PROJ_KIND_SOUL, world_pos + Vector3(0.0, 1.0, 0.0), dir,
			SOUL_SPEED, 2.2, damage, 0.85, 0.0, 2.0, 0.0, 0.0,
			0.0, (1 << ItemTriggerBus.ITEM_SOUL_HARVESTER)
		)


func spawn_dead_bob(world_pos: Vector3, duration_sec: float, damage: float) -> void:
	_spawn_orbital(
		_sim_time * 1.9, 2.1, 3.2, 0.65,
		maxf(duration_sec, 1.0), damage, 4.0, 0.0, 0.0,
		ORBIT_KIND_DEAD_BOB, 0.0, world_pos.x, world_pos.z
	)


func spawn_cactus_spikes(world_pos: Vector3, count: int, damage: float) -> void:
	var n: int = maxi(count, 0)
	if n <= 0:
		return
	var origin := world_pos + Vector3(0.0, 1.05, 0.0)
	for k: int in range(n):
		var ang: float = float(k) * (TAU / float(n)) + _sim_time * 0.5
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		_spawn_projectile(
			PROJ_KIND_CACTUS_SPIKE, origin, dir,
			CACTUS_SPIKE_SPEED, 0.75, damage, 0.75, 0.0, 4.5, 0.0, 0.0,
			0.0, (1 << ItemTriggerBus.ITEM_CACTUS)
		)


func step_weapons(
	delta: float,
	player_pos: Vector3,
	_player_vel: Vector3,
	cam: Camera3D,
	build_mgr: BuildManager,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss
) -> void:
	_ensure_initialized()
	if delta <= 0.0 or build_mgr == null:
		return
	_sim_time += delta

	var bus: ItemTriggerBus = build_mgr.get_item_bus()
	_ensure_bus_connected(bus)
	bus.reset_frame_budget()

	var cam_fwd := Vector3(0.0, 0.0, -1.0)
	if cam != null:
		var cf: Vector3 = -cam.global_transform.basis.z
		cf.y = 0.0
		if cf.length_squared() > 0.0001:
			cam_fwd = cf.normalized()

	var move_dist: float = 0.0
	if _has_last_player_pos:
		var dx: float = player_pos.x - _last_player_pos.x
		var dz: float = player_pos.z - _last_player_pos.z
		move_dist = sqrt(dx * dx + dz * dz)
	_last_player_pos = player_pos
	_has_last_player_pos = true
	var vel_h: float = sqrt(_player_vel.x * _player_vel.x + _player_vel.z * _player_vel.z)
	_player_horiz_speed = vel_h if vel_h > 0.01 else (move_dist / maxf(delta, 0.0001))

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	_step_slows(delta, enemy_pool)

	# Fire equipped weapons.
	_aura_equipped = build_mgr.has_weapon(&"aura")
	if _aura_equipped:
		_aura_radius = build_mgr.get_weapon_effective_size(&"aura")
		if build_mgr.is_weapon_ascended(&"aura") and enemy_pool != null:
			_singularity_timer -= delta
			if _singularity_timer <= 0.0:
				_singularity_timer = SINGULARITY_INTERVAL
				_singularity_pull_left = SINGULARITY_ACTIVE_DUR
			if _singularity_pull_left > 0.0:
				_singularity_pull_left = maxf(_singularity_pull_left - delta, 0.0)
				enemy_pool.apply_gravity_pull(player_pos, _aura_radius * 1.8, SINGULARITY_PULL_SPEED, delta)

	for wid: StringName in build_mgr.weapon_order:
		var wdata: WeaponData = BuildCatalog.get_weapon(wid)
		if wdata == null:
			continue
		var st: Dictionary = build_mgr.weapons[wid]
		if wdata.stride_trigger_dist > 0.0:
			var acc: float = float(st["stride_accum"]) + move_dist
			if acc >= wdata.stride_trigger_dist:
				acc = fmod(acc, wdata.stride_trigger_dist)
				_fire_weapon(wid, wdata, st, player_pos, cam_fwd, build_mgr, enemy_pool, boss_ctrl, space)
			st["stride_accum"] = acc
		else:
			var cd: float = float(st["cooldown_timer"]) - delta
			if cd <= 0.0:
				var fired: bool = _fire_weapon(wid, wdata, st, player_pos, cam_fwd, build_mgr, enemy_pool, boss_ctrl, space)
				var eff_cd: float = build_mgr.get_weapon_effective_cooldown(wid)
				st["cooldown_timer"] = eff_cd if fired else 0.10
			else:
				st["cooldown_timer"] = cd

	# Step all 6 pools + Dragon's Breath continuous beam + sparks.
	_step_projectiles(delta, build_mgr, enemy_pool, boss_ctrl)
	_step_melee_arcs(delta, player_pos, build_mgr, enemy_pool, boss_ctrl)
	_step_orbitals(delta, player_pos, build_mgr, enemy_pool, boss_ctrl)
	_step_ground_aoes(delta, build_mgr, enemy_pool, boss_ctrl)
	_step_dragons_breath(delta, player_pos, build_mgr, enemy_pool, boss_ctrl)
	_step_beams(delta)
	_step_ricochets(delta, player_pos, build_mgr, enemy_pool, boss_ctrl)

	# Step periodic items (Holy Book) and flush queued AoE item proc blasts.
	bus.step_periodic(delta, player_pos, build_mgr.stats.player_level, build_mgr.stats.get_stat(BuildTypes.StatId.SIZE))
	_flush_item_blasts(build_mgr, enemy_pool, boss_ctrl)

	_step_sparks(delta)

	# Step 2 Hz Status SoA (Poison, Burn, Freeze, Stun, Bloodmark, Plague Miasma).
	if enemy_pool != null:
		enemy_pool.tick_status_effects(
			delta,
			build_mgr.stats.get_stat(BuildTypes.StatId.DAMAGE),
			build_mgr.stats.player_base_damage,
			build_mgr.is_weapon_ascended(&"poison_flask")
		)

	sync_aura_visual(player_pos, delta)
	_sync_all_visibility()


func _has_any_target(enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> bool:
	if enemy_pool != null and enemy_pool.get_active_count() > 0:
		return true
	return boss_ctrl != null and boss_ctrl.is_any_alive()


func _fire_weapon(
	wid: StringName,
	wdata: WeaponData,
	st: Dictionary,
	player_pos: Vector3,
	cam_fwd: Vector3,
	build_mgr: BuildManager,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss,
	space: PhysicsDirectSpaceState3D
) -> bool:
	var dmg: float = build_mgr.get_weapon_effective_damage(wid)
	var size: float = build_mgr.get_weapon_effective_size(wid)
	var proj_cnt: int = build_mgr.get_weapon_effective_proj_count(wid)
	var bounces: int = build_mgr.get_weapon_effective_bounces(wid)
	var dur: float = build_mgr.get_weapon_effective_duration(wid)
	var spd: float = build_mgr.get_weapon_effective_proj_speed(wid)
	var kb: float = build_mgr.get_weapon_effective_knockback(wid)
	var extra_crit: float = float(st["extra_crit"])
	var extra_cdmg: float = float(st["extra_crit_dmg"])
	var pcoeff: float = wdata.proc_coeff
	var audio_fam: int = get_weapon_audio_family(wid)
	last_fire_audio_family = audio_fam

	match wid:
		&"sword":
			var target_dir: Vector3 = _pick_aim_dir(player_pos, cam_fwd, wdata.max_range * size, false, enemy_pool, boss_ctrl, space)
			var base_yaw: float = atan2(-target_dir.x, -target_dir.z)
			var swing_sign: float = 1.0 if float(st["swing_phase"]) >= 0.0 else -1.0
			st["swing_phase"] = -swing_sign
			var is_dexec: bool = build_mgr.is_weapon_ascended(&"sword")
			var arc_r: float = wdata.max_range * size * (1.35 if is_dexec else 1.0)
			var exec_ch: float = EXEC_CHANCE_SWORD_ASC if is_dexec else 0.0
			for k: int in range(proj_cnt):
				var yaw_off: float = 0.0 if proj_cnt == 1 else (float(k) * TAU / float(proj_cnt))
				_spawn_melee_arc(player_pos, base_yaw + yaw_off, arc_r, dur, dmg, kb, extra_crit, extra_cdmg, swing_sign, MELEE_KIND_SWORD, exec_ch, pcoeff)
			weapon_fired.emit(wid)
			return true

		&"katana":
			var k_dir: Vector3 = _pick_closest_dir(player_pos, cam_fwd, wdata.max_range * size * 1.6, enemy_pool, boss_ctrl)
			var k_yaw: float = atan2(-k_dir.x, -k_dir.z)
			var k_sign: float = 1.0 if float(st["swing_phase"]) >= 0.0 else -1.0
			st["swing_phase"] = -k_sign
			for k: int in range(proj_cnt):
				var k_off: float = 0.0 if proj_cnt == 1 else (float(k) - 0.5 * float(proj_cnt - 1)) * deg_to_rad(28.0)
				_spawn_melee_arc(player_pos, k_yaw + k_off, wdata.max_range * size, dur, dmg, kb, extra_crit, extra_cdmg, k_sign, MELEE_KIND_KATANA, 0.0, pcoeff)
			weapon_fired.emit(wid)
			return true

		&"firestaff", &"bow", &"sniper_rifle":
			if not _has_any_target(enemy_pool, boss_ctrl):
				return false
			var aim_dir: Vector3 = _pick_aim_dir(player_pos, cam_fwd, wdata.max_range, wdata.needs_los, enemy_pool, boss_ctrl, space)
			if aim_dir.length_squared() < 0.0001:
				return false
			var kind: int = PROJ_KIND_FIRESTAFF
			if wid == &"bow":
				kind = PROJ_KIND_BOW
			elif wid == &"sniper_rifle":
				kind = PROJ_KIND_SNIPER
			var aoe_r: float = (wdata.aoe_radius * size) if kind == PROJ_KIND_FIRESTAFF else 0.0
			var spread_rad: float = deg_to_rad(4.5 if kind == PROJ_KIND_SNIPER else 10.0)
			for k: int in range(proj_cnt):
				var off: float = 0.0 if proj_cnt == 1 else (float(k) - 0.5 * float(proj_cnt - 1)) * spread_rad
				var d: Vector3 = aim_dir.rotated(Vector3.UP, off)
				_spawn_projectile(kind, player_pos + Vector3(0.0, 1.15, 0.0), d, spd, dur, dmg, size, aoe_r, kb, extra_crit, extra_cdmg, pcoeff, 0)
			weapon_fired.emit(wid)
			return true

		&"chunkers":
			var base_ang: float = _sim_time * 0.7
			for k: int in range(proj_cnt):
				var ang: float = base_ang + float(k) * (TAU / float(maxi(proj_cnt, 1)))
				_spawn_orbital(ang, spd, 3.6 + 0.55 * size, 0.55 * size, dur, dmg, kb, extra_crit, extra_cdmg, ORBIT_KIND_CHUNKER, pcoeff)
			weapon_fired.emit(wid)
			return true

		&"aegis":
			# Megabonk rule: add PlayerStatsCache THORNS before multiplying by DAMAGE/crit.
			var thorns: float = maxf(build_mgr.stats.get_stat(BuildTypes.StatId.THORNS), 0.0)
			var aegis_dmg: float = dmg + thorns
			var active_aegis: int = 0
			for oi: int in range(_o_count):
				if _o_kind[oi] == ORBIT_KIND_AEGIS:
					_o_life[oi] = maxf(_o_life[oi], maxf(dur, 2.5))
					_o_dmg[oi] = aegis_dmg
					_o_kb[oi] = kb
					_o_crit[oi] = extra_crit
					_o_cdmg[oi] = extra_cdmg
					_o_proc_coeff[oi] = pcoeff
					_o_orbit_r[oi] = 2.6 + 0.30 * size
					_o_boulder_r[oi] = 0.55 * size
					active_aegis += 1
			var need: int = proj_cnt - active_aegis
			if need > 0:
				for k: int in range(need):
					var ang: float = _sim_time + float(active_aegis + k) * (TAU / float(maxi(proj_cnt, 1)))
					_spawn_orbital(ang, spd, 2.6 + 0.30 * size, 0.55 * size, maxf(dur, 2.5), aegis_dmg, kb, extra_crit, extra_cdmg, ORBIT_KIND_AEGIS, pcoeff)
			weapon_fired.emit(wid)
			return true

		&"aura":
			_aura_radius = size
			_instant_hit_audio_family = audio_fam
			var hits: int = _apply_sphere_aoe(player_pos, size, dmg, kb, extra_crit, extra_cdmg, 0.0, build_mgr, enemy_pool, boss_ctrl, KillAura.COLOR_ICY_BLUE, 0, 1.0, 0.0, 0.0, pcoeff)
			_instant_hit_audio_family = -1
			if hits > 0:
				_aura_pulse = 1.0
				weapon_fired.emit(wid)
			return true

		&"flamewalker":
			var is_solar: bool = build_mgr.is_weapon_ascended(&"flamewalker")
			var trail_r: float = size * (SOLAR_SURF_WIDTH_MULT if (is_solar and _player_horiz_speed > SOLAR_SURF_SPEED_THRESH) else 1.0)
			var burn_d: float = BURN_DURATION_SEC if is_solar else 0.0
			for k: int in range(proj_cnt):
				var ang: float = float(k) * (TAU / float(maxi(proj_cnt, 1))) + _sim_time
				var r_off: float = 0.0 if proj_cnt == 1 else 0.85 * trail_r
				var pos := Vector3(player_pos.x + cos(ang) * r_off, player_pos.y, player_pos.z + sin(ang) * r_off)
				_spawn_ground_aoe(AOE_KIND_FLAME, pos, trail_r, dur, 0.35, dmg, kb, extra_crit, extra_cdmg, 0.0, burn_d, 1.0, pcoeff)
			weapon_fired.emit(wid)
			return true

		&"frostwalker":
			_spawn_ground_aoe(AOE_KIND_FROST, player_pos, size, maxf(dur, 0.45), maxf(dur, 0.45), dmg, kb, extra_crit, extra_cdmg, wdata.slow_frac, 0.0, 1.0, pcoeff)
			_instant_hit_audio_family = audio_fam
			_apply_sphere_aoe(player_pos, size, dmg, kb, extra_crit, extra_cdmg, wdata.slow_frac, build_mgr, enemy_pool, boss_ctrl, wdata.color, 0, 1.0, 0.0, FROST_FREEZE_DUR, pcoeff)
			_instant_hit_audio_family = -1
			weapon_fired.emit(wid)
			return true

		&"poison_flask":
			var f_dir: Vector3 = _pick_aim_dir(player_pos, cam_fwd, wdata.max_range, false, enemy_pool, boss_ctrl, space)
			var lob_h_spd: float = clampf(spd, 8.0, 28.0)
			var f_spread: float = deg_to_rad(14.0)
			for k: int in range(proj_cnt):
				var f_off: float = 0.0 if proj_cnt == 1 else (float(k) - 0.5 * float(proj_cnt - 1)) * f_spread
				var fd: Vector3 = f_dir.rotated(Vector3.UP, f_off)
				var f_horiz := Vector3(fd.x, 0.0, fd.z)
				if f_horiz.length_squared() < 0.0001:
					f_horiz = Vector3.FORWARD
				else:
					f_horiz = f_horiz.normalized()
				var lob_dir: Vector3 = (f_horiz * lob_h_spd + Vector3(0.0, 7.2, 0.0))
				var eff_spd: float = lob_dir.length()
				_spawn_projectile(PROJ_KIND_FLASK, player_pos + Vector3(0.0, 1.35, 0.0), lob_dir / maxf(eff_spd, 0.001), eff_spd, dur, dmg, size, dur, kb, extra_crit, extra_cdmg, pcoeff, 0)
			weapon_fired.emit(wid)
			return true

		&"lightning_staff":
			if not _has_any_target(enemy_pool, boss_ctrl):
				return false
			_instant_hit_audio_family = audio_fam
			for _k: int in range(proj_cnt):
				_fire_lightning_chain(player_pos, wdata.max_range, bounces, size, dmg, kb, extra_crit, extra_cdmg, build_mgr, enemy_pool, boss_ctrl, pcoeff)
			_instant_hit_audio_family = -1
			weapon_fired.emit(wid)
			return true

		&"dragons_breath":
			_db_active = true
			_db_max_life = maxf(dur, 0.4)
			_db_life = _db_max_life
			_db_ang_spd = maxf(spd, 0.8)
			_db_range = wdata.max_range * (0.65 + 0.35 * size)
			_db_size = size
			var eff_count: int = maxi(proj_cnt, 1)
			if eff_count > MAX_DB_BEAMS:
				_db_proj_cnt = MAX_DB_BEAMS
				_db_dmg = dmg * (float(eff_count) / float(MAX_DB_BEAMS))
			else:
				_db_proj_cnt = eff_count
				_db_dmg = dmg
			_db_kb = kb
			_db_crit = extra_crit
			_db_cdmg = extra_cdmg
			_db_proc_coeff = pcoeff
			_db_tick_cd = 0.0
			weapon_fired.emit(wid)
			return true

		&"bone", &"revolver":
			if not _has_any_target(enemy_pool, boss_ctrl):
				return false
			var aim_dir_r: Vector3 = _pick_aim_dir(player_pos, cam_fwd, wdata.max_range, wdata.needs_los, enemy_pool, boss_ctrl, space)
			if aim_dir_r.length_squared() < 0.0001:
				return false
			var r_kind: int = RICO_KIND_BONE if wid == &"bone" else RICO_KIND_REVOLVER
			var storm_volley: bool = false
			if wid == &"revolver":
				var vc: int = int(st.get("volley_count", 0)) + 1
				st["volley_count"] = vc
				if build_mgr.is_weapon_ascended(&"revolver") and (vc % 4) == 0:
					storm_volley = true
			var fire_cnt: int = (proj_cnt + 2) if storm_volley else proj_cnt
			var r_bounces: int = maxi(bounces, 2) if storm_volley else bounces
			var r_pierce: int = 1 if storm_volley else 0
			var r_spread: float = deg_to_rad(11.0 if storm_volley else 8.0)
			for k: int in range(fire_cnt):
				var off_r: float = 0.0 if fire_cnt == 1 else (float(k) - 0.5 * float(fire_cnt - 1)) * r_spread
				var dr: Vector3 = aim_dir_r.rotated(Vector3.UP, off_r)
				_spawn_ricochet(r_kind, player_pos + Vector3(0.0, 1.15, 0.0), dr, spd, dur, r_bounces, dmg, size, kb, extra_crit, extra_cdmg, r_pierce, pcoeff)
			weapon_fired.emit(wid)
			return true

		&"bananarang":
			var b_dir: Vector3 = _pick_aim_dir(player_pos, cam_fwd, wdata.max_range, false, enemy_pool, boss_ctrl, space)
			var b_spread: float = deg_to_rad(14.0)
			for k: int in range(proj_cnt):
				var off_b: float = 0.0 if proj_cnt == 1 else (float(k) - 0.5 * float(proj_cnt - 1)) * b_spread
				var db: Vector3 = b_dir.rotated(Vector3.UP, off_b)
				_spawn_ricochet(RICO_KIND_BANANARANG, player_pos + Vector3(0.0, 1.15, 0.0), db, spd, dur, 0, dmg, size, kb, extra_crit, extra_cdmg, 1, pcoeff)
			weapon_fired.emit(wid)
			return true

	return false


func consume_aegis_block(
	player_pos: Vector3,
	build_mgr: BuildManager,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss
) -> Dictionary:
	var aegis_idx: int = -1
	for i: int in range(_o_count):
		if _o_kind[i] == ORBIT_KIND_AEGIS:
			aegis_idx = i
			break
	if aegis_idx < 0:
		return {"blocked": false, "shield_restore_frac": 0.0}

	_pop_orbital(aegis_idx)
	var ascended: bool = build_mgr != null and build_mgr.is_weapon_ascended(&"aegis")
	var thorns: float = maxf(build_mgr.stats.get_stat(BuildTypes.StatId.THORNS), 0.0) if build_mgr != null else 0.0
	var base_dmg: float = build_mgr.get_weapon_effective_damage(&"aegis") if (build_mgr != null and build_mgr.has_weapon(&"aegis")) else 10.0
	var size: float = build_mgr.get_weapon_effective_size(&"aegis") if (build_mgr != null and build_mgr.has_weapon(&"aegis")) else 1.0
	var kb: float = build_mgr.get_weapon_effective_knockback(&"aegis") if (build_mgr != null and build_mgr.has_weapon(&"aegis")) else 12.0
	var shock_dmg: float = base_dmg + (2.0 * thorns if ascended else thorns)
	var shock_r: float = (8.5 if ascended else 6.0) * size
	if build_mgr != null:
		# Thorns counter-shockwave is strictly locked to proc_coeff = 0.0.
		_apply_sphere_aoe(player_pos, shock_r, shock_dmg, kb, 0.0, 0.0, 0.0, build_mgr, enemy_pool, boss_ctrl, Color(0.38, 0.92, 1.0, 1.0), 0, 1.0, 0.0, 0.0, 0.0)
	weapon_fired.emit(&"aegis")
	return {
		"blocked": true,
		"shield_restore_frac": 0.15 if ascended else 0.0,
	}


func _pick_closest_dir(
	player_pos: Vector3,
	cam_fwd: Vector3,
	max_range: float,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss
) -> Vector3:
	var best_dsq: float = max_range * max_range
	var best_vec := Vector3.ZERO
	if enemy_pool != null:
		var cnt: int = enemy_pool.get_active_count()
		for e: int in range(cnt):
			var dx: float = enemy_pool.pos_x[e] - player_pos.x
			var dz: float = enemy_pool.pos_z[e] - player_pos.z
			var dsq: float = dx * dx + dz * dz
			if dsq < best_dsq and dsq > 0.0001 and absf(enemy_pool.pos_y[e] - player_pos.y) <= 4.0:
				best_dsq = dsq
				best_vec = Vector3(dx, 0.0, dz)
	if best_vec.length_squared() > 0.0001:
		return best_vec.normalized()
	if boss_ctrl != null and boss_ctrl.is_any_alive():
		for b: Dictionary in boss_ctrl._bosses:
			if not bool(b["alive"]):
				continue
			var bp: Vector3 = b["pos"]
			var v := Vector3(bp.x - player_pos.x, 0.0, bp.z - player_pos.z)
			var dsq_b: float = v.length_squared()
			if dsq_b < best_dsq and dsq_b > 0.0001:
				best_dsq = dsq_b
				best_vec = v
		if best_vec.length_squared() > 0.0001:
			return best_vec.normalized()
	return cam_fwd if cam_fwd.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)


func _pick_aim_dir(
	player_pos: Vector3,
	cam_fwd: Vector3,
	max_range: float,
	needs_los: bool,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss,
	space: PhysicsDirectSpaceState3D
) -> Vector3:
	var best_idx: int = -1
	if enemy_pool != null and enemy_pool.get_active_count() > 0:
		best_idx = _targeter.find_target(player_pos, cam_fwd, max_range, enemy_pool, space, needs_los)
	if best_idx >= 0:
		var tx: float = enemy_pool.pos_x[best_idx] - player_pos.x
		var ty: float = (enemy_pool.pos_y[best_idx] + 0.9) - (player_pos.y + 1.15)
		var tz: float = enemy_pool.pos_z[best_idx] - player_pos.z
		var d := Vector3(tx, ty, tz)
		if d.length_squared() > 0.0001:
			return d.normalized()

	# Check alive Elder Bark bosses if no regular enemy target found.
	if boss_ctrl != null and boss_ctrl.is_any_alive():
		var best_dsq: float = max_range * max_range
		var best_vec := Vector3.ZERO
		for b: Dictionary in boss_ctrl._bosses:
			if not bool(b["alive"]):
				continue
			var bp: Vector3 = b["pos"]
			var v := Vector3(bp.x - player_pos.x, (bp.y + 2.0) - (player_pos.y + 1.15), bp.z - player_pos.z)
			var dsq: float = v.x * v.x + v.z * v.z
			if dsq < best_dsq and dsq > 0.0001:
				best_dsq = dsq
				best_vec = v
		if best_vec.length_squared() > 0.0001:
			return best_vec.normalized()

	return cam_fwd if cam_fwd.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)


func _spawn_projectile(
	kind: int, pos: Vector3, dir: Vector3, speed: float, life: float,
	dmg: float, size: float, aoe_r: float, kb: float, crit: float, cdmg: float,
	proc_coeff: float = 1.0, proc_mask: int = 0
) -> void:
	if _p_count >= MAX_PROJ:
		return
	var i: int = _p_count
	_p_count += 1
	_p_kind[i] = kind
	_p_pos_x[i] = pos.x; _p_pos_y[i] = pos.y; _p_pos_z[i] = pos.z
	_p_vel_x[i] = dir.x * speed; _p_vel_y[i] = dir.y * speed; _p_vel_z[i] = dir.z * speed
	_p_life[i] = life
	_p_dmg[i] = dmg
	_p_size[i] = size
	_p_aoe[i] = aoe_r
	_p_kb[i] = kb
	_p_crit[i] = crit
	_p_cdmg[i] = cdmg
	_p_proc_coeff[i] = proc_coeff
	_p_proc_mask[i] = proc_mask
	_p_boss_mask[i] = 0
	_p_hit_head[i] = 0
	var base: int = i * HIT_DEDUP_STRIDE
	for k: int in range(HIT_DEDUP_STRIDE):
		_p_hit_uids[base + k] = 0


func _spawn_melee_arc(
	pos: Vector3, yaw: float, radius: float, life: float,
	dmg: float, kb: float, crit: float, cdmg: float, swing_dir: float,
	kind: int = MELEE_KIND_SWORD, exec_chance: float = 0.0,
	proc_coeff: float = 0.80
) -> void:
	if _m_count >= MAX_MELEE:
		return
	var i: int = _m_count
	_m_count += 1
	_m_kind[i] = kind
	_m_exec_chance[i] = exec_chance
	_m_pos_x[i] = pos.x; _m_pos_y[i] = pos.y + 1.05; _m_pos_z[i] = pos.z
	_m_yaw[i] = yaw
	_m_life[i] = life
	_m_max_life[i] = maxf(life, 0.05)
	_m_radius[i] = radius
	_m_dmg[i] = dmg
	_m_kb[i] = kb
	_m_crit[i] = crit
	_m_cdmg[i] = cdmg
	_m_proc_coeff[i] = proc_coeff
	_m_swing_dir[i] = swing_dir
	_m_boss_mask[i] = 0
	_m_hit_head[i] = 0
	var base: int = i * MELEE_DEDUP_STRIDE
	for k: int in range(MELEE_DEDUP_STRIDE):
		_m_hit_uids[base + k] = 0


func _spawn_orbital(
	angle: float, ang_spd: float, orbit_r: float, boulder_r: float,
	life: float, dmg: float, kb: float, crit: float, cdmg: float,
	kind: int = ORBIT_KIND_CHUNKER, proc_coeff: float = 0.80,
	start_x: float = 0.0, start_z: float = 0.0
) -> void:
	if _o_count >= MAX_ORBIT:
		return
	var i: int = _o_count
	_o_count += 1
	_o_kind[i] = kind
	_o_angle[i] = angle
	_o_ang_spd[i] = ang_spd
	_o_orbit_r[i] = orbit_r
	_o_boulder_r[i] = boulder_r
	_o_pos_x[i] = start_x
	_o_pos_z[i] = start_z
	_o_life[i] = life
	_o_dmg[i] = dmg
	_o_kb[i] = kb
	_o_crit[i] = crit
	_o_cdmg[i] = cdmg
	_o_proc_coeff[i] = proc_coeff
	_o_boss_cd[i] = 0.0
	_o_hit_head[i] = 0
	var base: int = i * HIT_DEDUP_STRIDE
	for k: int in range(HIT_DEDUP_STRIDE):
		_o_hit_uids[base + k] = 0
		_o_hit_times[base + k] = 0.0


func _spawn_ground_aoe(
	kind: int, pos: Vector3, radius: float, life: float, tick_interval: float,
	dmg: float, kb: float, crit: float, cdmg: float, slow: float,
	burn_dur: float = 0.0, poison_dur_mult: float = 1.0, proc_coeff: float = 0.80
) -> void:
	if _a_count >= MAX_AOE:
		return
	var i: int = _a_count
	_a_count += 1
	var gy: float = TerrainMath.get_height(pos.x, pos.z)
	var n: Vector3 = TerrainMath.get_normal(pos.x, pos.z)
	_a_kind[i] = kind
	_a_pos_x[i] = pos.x; _a_pos_y[i] = gy + GROUND_DISC_LIFT_Y; _a_pos_z[i] = pos.z
	_a_nx[i] = n.x; _a_ny[i] = n.y; _a_nz[i] = n.z
	_a_radius[i] = radius
	_a_life[i] = life
	_a_max_life[i] = maxf(life, 0.05)
	_a_tick_cd[i] = 0.05 if (kind == AOE_KIND_FLAME or kind == AOE_KIND_POISON) else 999.0
	_a_tick_interval[i] = maxf(tick_interval, 0.1)
	_a_dmg[i] = dmg
	_a_kb[i] = kb
	_a_crit[i] = crit
	_a_cdmg[i] = cdmg
	_a_proc_coeff[i] = proc_coeff
	_a_slow[i] = slow
	_a_burn_dur[i] = burn_dur
	_a_poison_dur_mult[i] = poison_dur_mult


func _spawn_beam(a: Vector3, b: Vector3, life: float, width: float, kind: int = BEAM_KIND_LIGHTNING) -> void:
	var beam_end: Vector3 = b
	var beam_w: float = width
	var target_idx: int = -1
	if kind == BEAM_KIND_FLAME:
		beam_w = minf(width, DB_MAX_VIS_WIDTH)
		var diff: Vector3 = b - a
		if diff.length_squared() > DB_MAX_VIS_LENGTH * DB_MAX_VIS_LENGTH:
			beam_end = a + diff.normalized() * DB_MAX_VIS_LENGTH
		var flame_cnt: int = 0
		var oldest_idx: int = -1
		var oldest_life: float = INF
		for j: int in range(_b_count):
			if _b_kind[j] == BEAM_KIND_FLAME:
				flame_cnt += 1
				if _b_life[j] < oldest_life:
					oldest_life = _b_life[j]
					oldest_idx = j
		if flame_cnt >= MAX_DB_BEAMS and oldest_idx >= 0:
			target_idx = oldest_idx
	if target_idx < 0:
		if _b_count >= MAX_BEAM:
			return
		target_idx = _b_count
		_b_count += 1
	_b_kind[target_idx] = kind
	_b_ax[target_idx] = a.x; _b_ay[target_idx] = a.y; _b_az[target_idx] = a.z
	_b_bx[target_idx] = beam_end.x; _b_by[target_idx] = beam_end.y; _b_bz[target_idx] = beam_end.z
	_b_life[target_idx] = life
	_b_max_life[target_idx] = maxf(life, 0.05)
	_b_width[target_idx] = beam_w


func _clear_flame_beams() -> void:
	for j: int in range(_b_count - 1, -1, -1):
		if _b_kind[j] == BEAM_KIND_FLAME:
			_b_count -= 1
			var last: int = _b_count
			if j < last:
				_b_kind[j] = _b_kind[last]
				_b_ax[j] = _b_ax[last]; _b_ay[j] = _b_ay[last]; _b_az[j] = _b_az[last]
				_b_bx[j] = _b_bx[last]; _b_by[j] = _b_by[last]; _b_bz[j] = _b_bz[last]
				_b_life[j] = _b_life[last]; _b_max_life[j] = _b_max_life[last]; _b_width[j] = _b_width[last]


func _spawn_ricochet(
	kind: int, pos: Vector3, dir: Vector3, speed: float, life: float,
	bounces: int, dmg: float, size: float, kb: float, crit: float, cdmg: float,
	pierce: int = 0, proc_coeff: float = 0.90
) -> void:
	if _r_count >= MAX_RICO:
		return
	var i: int = _r_count
	_r_count += 1
	_r_kind[i] = kind
	_r_phase[i] = 0
	_r_pierce[i] = pierce
	_r_max_life[i] = maxf(life, 0.1)
	_r_pos_x[i] = pos.x; _r_pos_y[i] = pos.y; _r_pos_z[i] = pos.z
	_r_vel_x[i] = dir.x * speed; _r_vel_y[i] = dir.y * speed; _r_vel_z[i] = dir.z * speed
	_r_speed[i] = speed
	_r_life[i] = life
	_r_bounces_left[i] = bounces
	_r_dmg[i] = dmg
	_r_size[i] = size
	_r_kb[i] = kb
	_r_crit[i] = crit
	_r_cdmg[i] = cdmg
	_r_proc_coeff[i] = proc_coeff
	_r_spin[i] = 0.0
	_r_boss_mask[i] = 0
	_r_hit_head[i] = 0
	var base: int = i * HIT_DEDUP_STRIDE
	for k: int in range(HIT_DEDUP_STRIDE):
		_r_hit_uids[base + k] = 0


func _spawn_sparks(pos: Vector3, col: Color, count: int) -> void:
	for k: int in range(count):
		if _s_count >= MAX_SPARKS:
			return
		var i: int = _s_count
		_s_count += 1
		var ang: float = randf() * TAU
		var spd: float = randf_range(3.5, 9.5)
		_s_pos_x[i] = pos.x; _s_pos_y[i] = pos.y; _s_pos_z[i] = pos.z
		_s_vel_x[i] = cos(ang) * spd
		_s_vel_y[i] = randf_range(2.5, 7.0)
		_s_vel_z[i] = sin(ang) * spd
		_s_life[i] = randf_range(0.14, 0.26)
		_s_max_life[i] = _s_life[i]
		_s_r[i] = col.r; _s_g[i] = col.g; _s_b[i] = col.b


func _has_uid(buf: PackedInt32Array, base: int, stride: int, uid: int) -> bool:
	for k: int in range(stride):
		if buf[base + k] == uid:
			return true
	return false


func _record_uid(buf: PackedInt32Array, head_buf: PackedByteArray, idx: int, stride: int, uid: int) -> void:
	var h: int = head_buf[idx]
	buf[idx * stride + h] = uid
	head_buf[idx] = (h + 1) % stride


func _eval_and_apply_enemy_hit(
	e_idx: int,
	base_dmg: float,
	extra_crit: float,
	extra_cdmg: float,
	dir_x: float,
	dir_z: float,
	kb: float,
	slow_frac: float,
	build_mgr: BuildManager,
	enemy_pool: EnemyPool,
	spark_col: Color,
	poison_stacks: int = 0,
	poison_dur_mult: float = 1.0,
	burn_dur: float = 0.0,
	freeze_dur: float = 0.0,
	exec_chance: float = 0.0,
	proc_coeff: float = 1.0,
	proc_mask: int = 0,
	proc_depth: int = 0
) -> void:
	var stats: PlayerStatsCache = build_mgr.stats
	var bus: ItemTriggerBus = build_mgr.get_item_bus()
	var is_elite: bool = enemy_pool.is_elite_or_miniboss(e_idx)
	var hp_pos := Vector3(enemy_pool.pos_x[e_idx], enemy_pool.pos_y[e_idx] + 1.0, enemy_pool.pos_z[e_idx])
	var dx_p: float = enemy_pool.pos_x[e_idx] - _last_player_pos.x
	var dz_p: float = enemy_pool.pos_z[e_idx] - _last_player_pos.z
	var dist_p: float = sqrt(dx_p * dx_p + dz_p * dz_p)
	var phantom_mult: float = build_mgr.consume_phantom_next_hit() if proc_depth == 0 else 1.0
	var cond: float = (1.0 + stats.get_stat(BuildTypes.StatId.ELITE_DMG)) if is_elite else 1.0
	cond *= bus.get_conditional_hit_mult(enemy_pool.e_hp[e_idx], enemy_pool.e_max_hp[e_idx], is_elite, dist_p, phantom_mult)

	var hit: Dictionary = stats.calc_hit_damage(base_dmg, extra_crit, extra_cdmg, cond)
	var dmg: float = float(hit["damage"])
	var crits: int = int(hit["crits"])
	if crits > 0:
		var mega: float = bus.roll_giant_fork_megacrit(proc_coeff, proc_mask, proc_depth)
		if mega > 1.0:
			dmg *= mega
			crits += 1

	var uid: int = enemy_pool.enemy_uid[e_idx]
	var killed: bool = enemy_pool.damage_enemy(e_idx, dmg, dir_x, dir_z, kb)
	if not killed:
		if slow_frac > 0.0:
			_apply_slow(uid, e_idx, slow_frac, FROST_SLOW_DUR, enemy_pool)
		if poison_stacks > 0:
			enemy_pool.apply_poison(e_idx, poison_stacks, poison_dur_mult)
		if burn_dur > 0.0:
			enemy_pool.apply_burn(e_idx, burn_dur)
		if freeze_dur > 0.0:
			enemy_pool.apply_freeze(e_idx, freeze_dur)
		if exec_chance > 0.0 and randf() < exec_chance:
			killed = enemy_pool.execute_enemy(e_idx)

	var heal: int = stats.roll_lifesteal_heal()
	var safe_idx: int = -1 if killed else e_idx
	if heal > 0 and safe_idx >= 0:
		bus.dispatch_lifesteal_proc(enemy_pool, safe_idx, stats.player_level, stats.get_stat(BuildTypes.StatId.DAMAGE))

	var dmg_stat: float = stats.get_stat(BuildTypes.StatId.DAMAGE)
	var size_stat: float = stats.get_stat(BuildTypes.StatId.SIZE)
	if proc_coeff > 0.0:
		bus.dispatch_on_hit(enemy_pool, safe_idx, hp_pos, dmg, proc_coeff, proc_mask, proc_depth, stats.player_level, dmg_stat, size_stat)
		if crits > 0:
			bus.dispatch_on_crit(enemy_pool, safe_idx, hp_pos, dmg, proc_coeff, proc_mask, proc_depth, size_stat)
	if killed:
		build_mgr.record_enemy_kill()
		bus.dispatch_on_kill(hp_pos, stats.get_stat(BuildTypes.StatId.MAX_HP), stats.player_level)

	_spawn_sparks(hp_pos, spark_col, 2)
	if _instant_hit_audio_family >= 0:
		last_hit_audio_family = _instant_hit_audio_family
	elif poison_stacks > 0:
		last_hit_audio_family = SfxSynth.WeaponFamily.AURA_ACID
	elif freeze_dur > 0.0:
		last_hit_audio_family = SfxSynth.WeaponFamily.ZAP_FROST
	elif burn_dur > 0.0:
		last_hit_audio_family = SfxSynth.WeaponFamily.FIRE
	elif exec_chance > 0.0:
		last_hit_audio_family = SfxSynth.WeaponFamily.SLASH
	else:
		last_hit_audio_family = last_fire_audio_family
	weapon_hit.emit(hp_pos, dmg, crits, heal)


func _eval_and_apply_boss_hit(
	boss_ctrl: ElderBarkBoss,
	boss_pos: Vector3,
	base_dmg: float,
	extra_crit: float,
	extra_cdmg: float,
	kb_dir: Vector3,
	kb: float,
	build_mgr: BuildManager,
	spark_col: Color,
	sphere_r: float = 0.05,
	is_execute: bool = false,
	proc_coeff: float = 1.0,
	proc_mask: int = 0,
	proc_depth: int = 0
) -> int:
	var stats: PlayerStatsCache = build_mgr.stats
	var bus: ItemTriggerBus = build_mgr.get_item_bus()
	var dx_p: float = boss_pos.x - _last_player_pos.x
	var dz_p: float = boss_pos.z - _last_player_pos.z
	var dist_p: float = sqrt(dx_p * dx_p + dz_p * dz_p)
	var phantom_mult: float = build_mgr.consume_phantom_next_hit() if proc_depth == 0 else 1.0
	var cond: float = 1.0 + stats.get_stat(BuildTypes.StatId.ELITE_DMG)
	cond *= bus.get_conditional_hit_mult(1.0, 1.0, true, dist_p, phantom_mult)

	var hit: Dictionary = stats.calc_hit_damage(base_dmg, extra_crit, extra_cdmg, cond)
	var dmg: float = float(hit["damage"])
	var crits: int = int(hit["crits"])
	if crits > 0:
		var mega: float = bus.roll_giant_fork_megacrit(proc_coeff, proc_mask, proc_depth)
		if mega > 1.0:
			dmg *= mega
			crits += 1

	var res: Dictionary = boss_ctrl.damage_boss_in_sphere(boss_pos, sphere_r, dmg, kb_dir, kb, is_execute)
	var hits: int = int(res.get("hits", 0))
	if hits > 0:
		var hpos: Vector3 = res.get("hit_pos", boss_pos + Vector3(0.0, 2.0, 0.0))
		var heal: int = stats.roll_lifesteal_heal()
		var size_stat: float = stats.get_stat(BuildTypes.StatId.SIZE)
		if proc_coeff > 0.0:
			bus.dispatch_on_hit(null, -1, hpos, dmg, proc_coeff, proc_mask, proc_depth, stats.player_level, stats.get_stat(BuildTypes.StatId.DAMAGE), size_stat)
			if crits > 0:
				bus.dispatch_on_crit(null, -1, hpos, dmg, proc_coeff, proc_mask, proc_depth, size_stat)
		_spawn_sparks(hpos, spark_col, 3)
		if _instant_hit_audio_family >= 0:
			last_hit_audio_family = _instant_hit_audio_family
		elif is_execute:
			last_hit_audio_family = SfxSynth.WeaponFamily.SLASH
		else:
			last_hit_audio_family = last_fire_audio_family
		weapon_hit.emit(hpos, dmg, crits, heal)
	return hits


func _apply_sphere_aoe(
	center: Vector3,
	radius: float,
	base_dmg: float,
	kb: float,
	extra_crit: float,
	extra_cdmg: float,
	slow_frac: float,
	build_mgr: BuildManager,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss,
	spark_col: Color,
	poison_stacks: int = 0,
	poison_dur_mult: float = 1.0,
	burn_dur: float = 0.0,
	freeze_dur: float = 0.0,
	proc_coeff: float = 1.0,
	proc_mask: int = 0,
	proc_depth: int = 0
) -> int:
	var hits: int = 0
	var r_sq: float = radius * radius
	if enemy_pool != null:
		var cnt: int = enemy_pool.get_active_count()
		for i: int in range(cnt - 1, -1, -1):
			var dx: float = enemy_pool.pos_x[i] - center.x
			var dz: float = enemy_pool.pos_z[i] - center.z
			var dsq: float = dx * dx + dz * dz
			if dsq > r_sq:
				continue
			if absf(enemy_pool.pos_y[i] - center.y) > maxf(radius, 3.0):
				continue
			_eval_and_apply_enemy_hit(
				i, base_dmg, extra_crit, extra_cdmg, dx, dz, kb, slow_frac,
				build_mgr, enemy_pool, spark_col, poison_stacks, poison_dur_mult, burn_dur, freeze_dur,
				0.0, proc_coeff, proc_mask, proc_depth
			)
			hits += 1
	if boss_ctrl != null and boss_ctrl.is_any_alive():
		hits += _eval_and_apply_boss_hit(boss_ctrl, center, base_dmg, extra_crit, extra_cdmg, Vector3.ZERO, kb, build_mgr, spark_col, radius, false, proc_coeff, proc_mask, proc_depth)
	return hits


func _flush_item_blasts(build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	if _blast_flush_active:
		return
	var bus: ItemTriggerBus = build_mgr.get_item_bus()
	var total_q: int = bus.get_queued_blast_count()
	if total_q <= 0:
		return
	_blast_flush_active = true
	var stats: PlayerStatsCache = build_mgr.stats
	var q_idx: int = 0
	var max_flush: int = ItemTriggerBus.MAX_QUEUED_BLASTS

	while q_idx < bus._bq_count and q_idx < max_flush:
		var kind: int = bus._bq_kind[q_idx]
		var center: Vector3 = bus._bq_pos[q_idx]
		var rad: float = bus._bq_radius[q_idx]
		var blast_dmg: float = bus._bq_damage[q_idx]
		var param: float = bus._bq_param[q_idx]
		var child_mask: int = bus._bq_mask[q_idx]
		var child_depth: int = bus._bq_depth[q_idx]
		var col: Color = bus._bq_color[q_idx]
		q_idx += 1

		var child_pcoeff: float = 0.0 if child_depth >= ItemTriggerBus.MAX_PROC_DEPTH else 0.5
		var max_targets: int = int(roundf(param)) if kind == ItemTriggerBus.BLAST_BIG_BONK else 999999

		# Visual-only blast ring inside existing GroundAoEMultiMesh (zero extra draw calls).
		_spawn_ground_aoe(AOE_KIND_PROC_RING, center, rad, 0.30, 999.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0)
		aoe_blast_visual.emit(center, rad, col)
		if kind == ItemTriggerBus.BLAST_DRAGONFIRE:
			_spawn_ground_aoe(AOE_KIND_FLAME, center, minf(rad, 5.5), maxf(param, 2.5), 0.45, blast_dmg * 0.4, 1.0, 0.0, 0.0, 0.0, param, 1.0, 0.0)

		if enemy_pool != null and enemy_pool.spatial_grid != null and enemy_pool.active_count > 0:
			var found: int = enemy_pool.spatial_grid.query_radius(center, rad, enemy_pool.e_pos, _blast_query_out)
			# Sort indices descending so swap_pop cannot invalidate remaining unvisited slots.
			var hit_lim: int = mini(found, max_targets)
			for a: int in range(hit_lim):
				var best_pos: int = a
				for b: int in range(a + 1, found):
					if _blast_query_out[b] > _blast_query_out[best_pos]:
						best_pos = b
				if best_pos != a:
					var tmp: int = _blast_query_out[a]
					_blast_query_out[a] = _blast_query_out[best_pos]
					_blast_query_out[best_pos] = tmp
				var ei: int = _blast_query_out[a]
				if ei < 0 or ei >= enemy_pool.active_count:
					continue
				if absf(enemy_pool.pos_y[ei] - center.y) > maxf(rad, 4.0):
					continue
				var dx: float = enemy_pool.pos_x[ei] - center.x
				var dz: float = enemy_pool.pos_z[ei] - center.z
				var hp_pos := Vector3(enemy_pool.pos_x[ei], enemy_pool.pos_y[ei] + 1.0, enemy_pool.pos_z[ei])
				var killed: bool = enemy_pool.damage_enemy(ei, blast_dmg, dx, dz, 4.0 if kind == ItemTriggerBus.BLAST_BIG_BONK else 1.5, kind == ItemTriggerBus.BLAST_BIG_BONK)
				if not killed:
					if kind == ItemTriggerBus.BLAST_LIGHTNING_ORB:
						enemy_pool.apply_stun(ei, param)
					elif kind == ItemTriggerBus.BLAST_DRAGONFIRE:
						enemy_pool.apply_burn(ei, param)
				if child_pcoeff > 0.0:
					bus.dispatch_on_hit(enemy_pool, -1 if killed else ei, hp_pos, blast_dmg, child_pcoeff, child_mask, child_depth, stats.player_level, stats.get_stat(BuildTypes.StatId.DAMAGE), stats.get_stat(BuildTypes.StatId.SIZE))
				if killed:
					build_mgr.record_enemy_kill()
					bus.dispatch_on_kill(hp_pos, stats.get_stat(BuildTypes.StatId.MAX_HP), stats.player_level)
				var blast_family: int = SfxSynth.WeaponFamily.BONK
				if kind == ItemTriggerBus.BLAST_DRAGONFIRE:
					blast_family = SfxSynth.WeaponFamily.FIRE
				elif kind == ItemTriggerBus.BLAST_LIGHTNING_ORB:
					blast_family = SfxSynth.WeaponFamily.ZAP_FROST
				last_hit_audio_family = blast_family
				weapon_hit.emit(hp_pos, blast_dmg, 2 if kind == ItemTriggerBus.BLAST_BIG_BONK else 0, 0)
			_spawn_sparks(center + Vector3(0.0, 0.8, 0.0), col, 4 if kind == ItemTriggerBus.BLAST_BIG_BONK else 2)

		if boss_ctrl != null and boss_ctrl.is_any_alive():
			var bres: Dictionary = boss_ctrl.damage_boss_in_sphere(center, rad, blast_dmg, Vector3.ZERO, 0.0, false)
			if int(bres.get("hits", 0)) > 0:
				var bhpos: Vector3 = bres.get("hit_pos", center + Vector3(0.0, 2.0, 0.0))
				var b_blast_family: int = SfxSynth.WeaponFamily.BONK
				if kind == ItemTriggerBus.BLAST_DRAGONFIRE:
					b_blast_family = SfxSynth.WeaponFamily.FIRE
				elif kind == ItemTriggerBus.BLAST_LIGHTNING_ORB:
					b_blast_family = SfxSynth.WeaponFamily.ZAP_FROST
				last_hit_audio_family = b_blast_family
				weapon_hit.emit(bhpos, blast_dmg, 2 if kind == ItemTriggerBus.BLAST_BIG_BONK else 0, 0)

	bus.clear_blasts()
	_blast_flush_active = false


func _apply_slow(uid: int, hint_idx: int, slow_frac: float, dur: float, enemy_pool: EnemyPool) -> void:
	for s: int in range(_slow_count):
		if _slow_uid[s] == uid:
			_slow_timer[s] = maxf(_slow_timer[s], dur)
			return
	if _slow_count >= MAX_SLOW_TRACK:
		return
	var s_idx: int = _slow_count
	_slow_count += 1
	var orig: float = enemy_pool.e_speed[hint_idx]
	_slow_uid[s_idx] = uid
	_slow_hint_idx[s_idx] = hint_idx
	_slow_timer[s_idx] = dur
	_slow_orig_speed[s_idx] = orig
	enemy_pool.e_speed[hint_idx] = orig * (1.0 - clampf(slow_frac, 0.0, 0.8))


func _step_slows(delta: float, enemy_pool: EnemyPool) -> void:
	if _slow_count <= 0 or enemy_pool == null:
		_slow_count = 0
		return
	var active: int = enemy_pool.get_active_count()
	for s: int in range(_slow_count - 1, -1, -1):
		_slow_timer[s] -= delta
		if _slow_timer[s] <= 0.0:
			var uid: int = _slow_uid[s]
			var hint: int = _slow_hint_idx[s]
			if hint >= 0 and hint < active and enemy_pool.enemy_uid[hint] == uid:
				enemy_pool.e_speed[hint] = _slow_orig_speed[s]
			else:
				for j: int in range(active):
					if enemy_pool.enemy_uid[j] == uid:
						enemy_pool.e_speed[j] = _slow_orig_speed[s]
						break
			_slow_count -= 1
			var last: int = _slow_count
			if s < last:
				_slow_uid[s] = _slow_uid[last]
				_slow_hint_idx[s] = _slow_hint_idx[last]
				_slow_timer[s] = _slow_timer[last]
				_slow_orig_speed[s] = _slow_orig_speed[last]


func _fire_lightning_chain(
	player_pos: Vector3,
	max_range: float,
	bounces: int,
	size: float,
	base_dmg: float,
	kb: float,
	extra_crit: float,
	extra_cdmg: float,
	build_mgr: BuildManager,
	enemy_pool: EnemyPool,
	boss_ctrl: ElderBarkBoss,
	proc_coeff: float = 1.0
) -> void:
	var visited_count: int = 0
	var max_hops: int = mini(1 + bounces, _chain_visited.size())
	var origin: Vector3 = player_pos
	var boss_mask: int = 0
	var beam_col := Color(0.56, 0.88, 1.0, 1.0)
	var width: float = 0.24 * size

	for hop: int in range(max_hops):
		var search_r: float = max_range if hop == 0 else CHAIN_JUMP_RANGE
		var r_sq: float = search_r * search_r
		var best_e: int = -1
		var best_dsq: float = r_sq
		var target_pos := Vector3.ZERO
		var found_boss: int = -1

		if enemy_pool != null:
			var cnt: int = enemy_pool.get_active_count()
			for i: int in range(cnt):
				var uid: int = enemy_pool.enemy_uid[i]
				var skip: bool = false
				for v: int in range(visited_count):
					if _chain_visited[v] == uid:
						skip = true
						break
				if skip:
					continue
				var dx: float = enemy_pool.pos_x[i] - origin.x
				var dz: float = enemy_pool.pos_z[i] - origin.z
				var dsq: float = dx * dx + dz * dz
				if dsq < best_dsq:
					best_dsq = dsq
					best_e = i

		if best_e < 0 and boss_ctrl != null and boss_ctrl.is_any_alive():
			var bi: int = 0
			for b: Dictionary in boss_ctrl._bosses:
				if bi < 31 and bool(b["alive"]) and (boss_mask & (1 << bi)) == 0:
					var bp: Vector3 = b["pos"]
					var dsq_b: float = (bp.x - origin.x) * (bp.x - origin.x) + (bp.z - origin.z) * (bp.z - origin.z)
					if dsq_b < best_dsq:
						best_dsq = dsq_b
						found_boss = bi
						target_pos = bp + Vector3(0.0, 2.0, 0.0)
				bi += 1

		if best_e >= 0:
			var uid_hit: int = enemy_pool.enemy_uid[best_e]
			if visited_count < _chain_visited.size():
				_chain_visited[visited_count] = uid_hit
				visited_count += 1
			target_pos = Vector3(enemy_pool.pos_x[best_e], enemy_pool.pos_y[best_e] + 1.0, enemy_pool.pos_z[best_e])
			if hop == 0:
				_spawn_beam(target_pos + Vector3(0.0, SKY_BOLT_HEIGHT, 0.0), target_pos, 0.22, width * 1.4)
			else:
				_spawn_beam(origin, target_pos, 0.20, width)
			_eval_and_apply_enemy_hit(best_e, base_dmg, extra_crit, extra_cdmg, target_pos.x - origin.x, target_pos.z - origin.z, kb, 0.0, build_mgr, enemy_pool, beam_col, 0, 1.0, 0.0, 0.0, 0.0, proc_coeff)
			origin = target_pos
		elif found_boss >= 0:
			boss_mask |= (1 << found_boss)
			if hop == 0:
				_spawn_beam(target_pos + Vector3(0.0, SKY_BOLT_HEIGHT, 0.0), target_pos, 0.22, width * 1.4)
			else:
				_spawn_beam(origin, target_pos, 0.20, width)
			var bp_raw: Vector3 = (boss_ctrl._bosses[found_boss] as Dictionary)["pos"]
			_eval_and_apply_boss_hit(boss_ctrl, bp_raw, base_dmg, extra_crit, extra_cdmg, target_pos - origin, kb, build_mgr, beam_col, 0.05, false, proc_coeff)
			origin = target_pos
		else:
			break


func _step_projectiles(delta: float, build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	for i: int in range(_p_count - 1, -1, -1):
		var kind: int = _p_kind[i]
		_p_life[i] -= delta
		if _p_life[i] <= 0.0:
			if kind == PROJ_KIND_FLASK:
				var fgy: float = TerrainMath.get_height(_p_pos_x[i], _p_pos_z[i])
				var p_dm: float = maxf(build_mgr.stats.get_stat(BuildTypes.StatId.DURATION), 0.1)
				_spawn_ground_aoe(AOE_KIND_POISON, Vector3(_p_pos_x[i], fgy, _p_pos_z[i]), _p_size[i], maxf(_p_aoe[i], 1.0), POISON_POOL_TICK, _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, 0.0, p_dm, _p_proc_coeff[i])
			_pop_proj(i)
			continue
		if kind == PROJ_KIND_FLASK:
			_p_vel_y[i] -= FLASK_GRAVITY * delta
		elif kind == PROJ_KIND_SOUL:
			# Soul Harvester homing steer within 50 m range.
			var sx: float = _p_pos_x[i]; var sy: float = _p_pos_y[i]; var sz_p: float = _p_pos_z[i]
			var best_dsq: float = SOUL_HOMING_RANGE * SOUL_HOMING_RANGE
			var tx: float = 0.0; var ty: float = 0.0; var tz: float = 0.0
			var found_t: bool = false
			if enemy_pool != null:
				var ecnt: int = enemy_pool.get_active_count()
				for e_s: int in range(ecnt):
					var dxs: float = enemy_pool.pos_x[e_s] - sx
					var dzs: float = enemy_pool.pos_z[e_s] - sz_p
					var dsqs: float = dxs * dxs + dzs * dzs
					if dsqs < best_dsq:
						best_dsq = dsqs
						tx = dxs
						ty = (enemy_pool.pos_y[e_s] + 1.0) - sy
						tz = dzs
						found_t = true
			if not found_t and boss_ctrl != null and boss_ctrl.is_any_alive():
				for b_s: Dictionary in boss_ctrl._bosses:
					if not bool(b_s["alive"]):
						continue
					var bps: Vector3 = b_s["pos"]
					var dxb: float = bps.x - sx; var dzb: float = bps.z - sz_p
					var dsqb: float = dxb * dxb + dzb * dzb
					if dsqb < best_dsq:
						best_dsq = dsqb
						tx = dxb; ty = (bps.y + 2.0) - sy; tz = dzb
						found_t = true
			if found_t:
				var inv_l: float = 1.0 / maxf(sqrt(tx * tx + ty * ty + tz * tz), 0.001)
				var steer: float = clampf(delta * 10.0, 0.0, 1.0)
				_p_vel_x[i] = lerpf(_p_vel_x[i], tx * inv_l * SOUL_SPEED, steer)
				_p_vel_y[i] = lerpf(_p_vel_y[i], ty * inv_l * SOUL_SPEED, steer)
				_p_vel_z[i] = lerpf(_p_vel_z[i], tz * inv_l * SOUL_SPEED, steer)

		_p_pos_x[i] += _p_vel_x[i] * delta
		_p_pos_y[i] += _p_vel_y[i] * delta
		_p_pos_z[i] += _p_vel_z[i] * delta

		var px: float = _p_pos_x[i]; var py: float = _p_pos_y[i]; var pz: float = _p_pos_z[i]
		var gy: float = TerrainMath.get_height(px, pz)
		var sz: float = _p_size[i]
		var hit_r: float = 0.85 + 0.35 * sz
		var hit_r_sq: float = hit_r * hit_r
		var destroyed: bool = false
		var pcoeff: float = _p_proc_coeff[i]
		var pmask: int = _p_proc_mask[i]

		if py <= gy + 0.15 and kind != PROJ_KIND_SOUL:
			if kind == PROJ_KIND_FIRESTAFF:
				_apply_sphere_aoe(Vector3(px, gy, pz), _p_aoe[i], _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, build_mgr, enemy_pool, boss_ctrl, Color(1.0, 0.48, 0.12), 0, 1.0, 0.0, 0.0, pcoeff, pmask, 0)
				_spawn_sparks(Vector3(px, gy + 0.35, pz), Color(1.0, 0.62, 0.16), 4)
				aoe_blast_visual.emit(Vector3(px, gy, pz), _p_aoe[i], Color(1.0, 0.50, 0.12))
			elif kind == PROJ_KIND_FLASK:
				var p_dm_g: float = maxf(build_mgr.stats.get_stat(BuildTypes.StatId.DURATION), 0.1)
				_spawn_ground_aoe(AOE_KIND_POISON, Vector3(px, gy, pz), sz, maxf(_p_aoe[i], 1.0), POISON_POOL_TICK, _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, 0.0, p_dm_g, pcoeff)
			destroyed = true

		if not destroyed and enemy_pool != null:
			var base: int = i * HIT_DEDUP_STRIDE
			var cnt: int = enemy_pool.get_active_count()
			for e: int in range(cnt - 1, -1, -1):
				var dx: float = enemy_pool.pos_x[e] - px
				var dz: float = enemy_pool.pos_z[e] - pz
				if dx * dx + dz * dz > hit_r_sq:
					continue
				if absf(enemy_pool.pos_y[e] + 0.9 - py) > 1.8:
					continue
				var uid: int = enemy_pool.enemy_uid[e]
				if (kind == PROJ_KIND_BOW or kind == PROJ_KIND_SNIPER) and _has_uid(_p_hit_uids, base, HIT_DEDUP_STRIDE, uid):
					continue
				if kind == PROJ_KIND_FIRESTAFF:
					_apply_sphere_aoe(Vector3(px, py, pz), _p_aoe[i], _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, build_mgr, enemy_pool, boss_ctrl, Color(1.0, 0.48, 0.12), 0, 1.0, 0.0, 0.0, pcoeff, pmask, 0)
					_spawn_sparks(Vector3(px, py, pz), Color(1.0, 0.62, 0.16), 4)
					aoe_blast_visual.emit(Vector3(px, gy, pz), _p_aoe[i], Color(1.0, 0.50, 0.12))
					destroyed = true
					break
				elif kind == PROJ_KIND_FLASK:
					var p_dm_e: float = maxf(build_mgr.stats.get_stat(BuildTypes.StatId.DURATION), 0.1)
					_spawn_ground_aoe(AOE_KIND_POISON, Vector3(px, gy, pz), sz, maxf(_p_aoe[i], 1.0), POISON_POOL_TICK, _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, 0.0, p_dm_e, pcoeff)
					destroyed = true
					break
				elif kind == PROJ_KIND_SOUL or kind == PROJ_KIND_CACTUS_SPIKE:
					var icol: Color = Color(0.28, 1.0, 0.88) if kind == PROJ_KIND_SOUL else Color(0.46, 0.96, 0.36)
					_eval_and_apply_enemy_hit(e, _p_dmg[i], _p_crit[i], _p_cdmg[i], _p_vel_x[i], _p_vel_z[i], _p_kb[i], 0.0, build_mgr, enemy_pool, icol, 0, 1.0, 0.0, 0.0, 0.0, pcoeff, pmask, 1)
					destroyed = true
					break
				else:
					_record_uid(_p_hit_uids, _p_hit_head, i, HIT_DEDUP_STRIDE, uid)
					var scol: Color = Color(0.62, 0.96, 1.0) if kind == PROJ_KIND_SNIPER else Color(0.64, 1.0, 0.36)
					_eval_and_apply_enemy_hit(e, _p_dmg[i], _p_crit[i], _p_cdmg[i], _p_vel_x[i], _p_vel_z[i], _p_kb[i], 0.0, build_mgr, enemy_pool, scol, 0, 1.0, 0.0, 0.0, 0.0, pcoeff, pmask, 0)

		if not destroyed and boss_ctrl != null and boss_ctrl.is_any_alive():
			var b_idx: int = 0
			for b: Dictionary in boss_ctrl._bosses:
				if b_idx < 31 and bool(b["alive"]) and (_p_boss_mask[i] & (1 << b_idx)) == 0:
					var bp: Vector3 = b["pos"]
					var br: float = ElderBarkBoss.HIT_RADIUS + hit_r
					var dx_b: float = bp.x - px; var dz_b: float = bp.z - pz
					if dx_b * dx_b + dz_b * dz_b <= br * br and py >= bp.y - 1.0 and py <= bp.y + ElderBarkBoss.HEIGHT_TOP + 1.0:
						if kind == PROJ_KIND_FIRESTAFF:
							_apply_sphere_aoe(Vector3(px, py, pz), _p_aoe[i], _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, build_mgr, enemy_pool, boss_ctrl, Color(1.0, 0.48, 0.12), 0, 1.0, 0.0, 0.0, pcoeff, pmask, 0)
							_spawn_sparks(Vector3(px, py, pz), Color(1.0, 0.62, 0.16), 4)
							aoe_blast_visual.emit(Vector3(px, gy, pz), _p_aoe[i], Color(1.0, 0.50, 0.12))
							destroyed = true
							break
						elif kind == PROJ_KIND_FLASK:
							var p_dm_b: float = maxf(build_mgr.stats.get_stat(BuildTypes.StatId.DURATION), 0.1)
							_spawn_ground_aoe(AOE_KIND_POISON, Vector3(px, gy, pz), sz, maxf(_p_aoe[i], 1.0), POISON_POOL_TICK, _p_dmg[i], _p_kb[i], _p_crit[i], _p_cdmg[i], 0.0, 0.0, p_dm_b, pcoeff)
							destroyed = true
							break
						elif kind == PROJ_KIND_SOUL or kind == PROJ_KIND_CACTUS_SPIKE:
							var ibcol: Color = Color(0.28, 1.0, 0.88) if kind == PROJ_KIND_SOUL else Color(0.46, 0.96, 0.36)
							_eval_and_apply_boss_hit(boss_ctrl, bp, _p_dmg[i], _p_crit[i], _p_cdmg[i], Vector3(_p_vel_x[i], 0.0, _p_vel_z[i]), _p_kb[i], build_mgr, ibcol, 0.05, false, pcoeff, pmask, 1)
							destroyed = true
							break
						else:
							_p_boss_mask[i] |= (1 << b_idx)
							var bcol: Color = Color(0.62, 0.96, 1.0) if kind == PROJ_KIND_SNIPER else Color(0.64, 1.0, 0.36)
							_eval_and_apply_boss_hit(boss_ctrl, bp, _p_dmg[i], _p_crit[i], _p_cdmg[i], Vector3(_p_vel_x[i], 0.0, _p_vel_z[i]), _p_kb[i], build_mgr, bcol, 0.05, false, pcoeff, pmask, 0)
				b_idx += 1

		if destroyed:
			_pop_proj(i)

	for i: int in range(_p_count):
		var kind: int = _p_kind[i]
		var sz: float = _p_size[i]
		var pos := Vector3(_p_pos_x[i], _p_pos_y[i], _p_pos_z[i])
		var vel := Vector3(_p_vel_x[i], _p_vel_y[i], _p_vel_z[i])
		var dir: Vector3 = vel.normalized() if vel.length_squared() > 0.001 else Vector3.FORWARD
		if kind == PROJ_KIND_FIRESTAFF:
			var f_pulse: float = 0.96 + 0.14 * sin(_sim_time * 18.0 + float(i))
			var f_b: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3(sz * f_pulse, sz * f_pulse, sz * 1.55 * f_pulse))
			_proj_mm.set_instance_transform(i, Transform3D(f_b, pos))
			_proj_mm.set_instance_color(i, Color(1.0, 0.56, 0.12, 1.0))
		elif kind == PROJ_KIND_FLASK:
			var f_spin := Basis(Vector3.UP, _sim_time * 11.0 + float(i)).rotated(Vector3.RIGHT, _sim_time * 8.5).scaled(Vector3.ONE * (0.50 + 0.09 * sz))
			_proj_mm.set_instance_transform(i, Transform3D(f_spin, pos))
			_proj_mm.set_instance_color(i, Color(0.24, 1.0, 0.22, 1.0))
		elif kind == PROJ_KIND_SOUL:
			var pulse: float = 0.78 + 0.20 * sin(_sim_time * 14.0 + float(i))
			var s_orb: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3(sz * pulse, sz * pulse, sz * 1.55 * pulse))
			_proj_mm.set_instance_transform(i, Transform3D(s_orb, pos))
			_proj_mm.set_instance_color(i, Color(0.28, 1.0, 0.88, 0.96))
		elif kind == PROJ_KIND_CACTUS_SPIKE:
			var c_b: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3(0.28 * sz, 0.28 * sz, 2.8 * sz))
			_proj_mm.set_instance_transform(i, Transform3D(c_b, pos))
			_proj_mm.set_instance_color(i, Color(0.46, 1.0, 0.34, 1.0))
		elif kind == PROJ_KIND_SNIPER:
			var s_b: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3(0.28 * sz, 0.28 * sz, 4.6 * sz))
			_proj_mm.set_instance_transform(i, Transform3D(s_b, pos))
			_proj_mm.set_instance_color(i, Color(0.68, 0.97, 1.0, 1.0))
		else:
			var b: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3(0.40 * sz, 0.40 * sz, 2.65 * sz))
			_proj_mm.set_instance_transform(i, Transform3D(b, pos))
			_proj_mm.set_instance_color(i, Color(0.64, 1.0, 0.36, 1.0))


func _pop_proj(i: int) -> void:
	_p_count -= 1
	var last: int = _p_count
	if i >= last:
		return
	_p_kind[i] = _p_kind[last]
	_p_pos_x[i] = _p_pos_x[last]; _p_pos_y[i] = _p_pos_y[last]; _p_pos_z[i] = _p_pos_z[last]
	_p_vel_x[i] = _p_vel_x[last]; _p_vel_y[i] = _p_vel_y[last]; _p_vel_z[i] = _p_vel_z[last]
	_p_life[i] = _p_life[last]; _p_dmg[i] = _p_dmg[last]; _p_size[i] = _p_size[last]
	_p_aoe[i] = _p_aoe[last]; _p_kb[i] = _p_kb[last]
	_p_crit[i] = _p_crit[last]; _p_cdmg[i] = _p_cdmg[last]
	_p_proc_coeff[i] = _p_proc_coeff[last]; _p_proc_mask[i] = _p_proc_mask[last]
	_p_boss_mask[i] = _p_boss_mask[last]
	_p_hit_head[i] = _p_hit_head[last]
	var dst_b: int = i * HIT_DEDUP_STRIDE
	var src_b: int = last * HIT_DEDUP_STRIDE
	for k: int in range(HIT_DEDUP_STRIDE):
		_p_hit_uids[dst_b + k] = _p_hit_uids[src_b + k]


func _step_melee_arcs(delta: float, player_pos: Vector3, build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	const CONE_COS: float = 0.25 # ~75° half-angle wide cleave
	for i: int in range(_m_count - 1, -1, -1):
		_m_life[i] -= delta
		if _m_life[i] <= 0.0:
			_pop_melee(i)
			continue
		_m_pos_x[i] = player_pos.x
		_m_pos_y[i] = player_pos.y + 1.05
		_m_pos_z[i] = player_pos.z

		var r: float = _m_radius[i]
		var r_sq: float = r * r
		var yaw: float = _m_yaw[i]
		var fx: float = -sin(yaw); var fz: float = -cos(yaw)
		var base: int = i * MELEE_DEDUP_STRIDE
		var exec_ch: float = _m_exec_chance[i]
		var m_col: Color = Color(1.0, 0.36, 0.50) if _m_kind[i] == MELEE_KIND_KATANA else (Color(1.0, 0.86, 0.30) if exec_ch > 0.0 else Color(0.92, 0.96, 1.0))

		if enemy_pool != null:
			var cnt: int = enemy_pool.get_active_count()
			for e: int in range(cnt - 1, -1, -1):
				var dx: float = enemy_pool.pos_x[e] - player_pos.x
				var dz: float = enemy_pool.pos_z[e] - player_pos.z
				var dsq: float = dx * dx + dz * dz
				if dsq > r_sq or absf(enemy_pool.pos_y[e] - player_pos.y) > 3.0:
					continue
				if dsq > 2.25:
					var inv: float = 1.0 / sqrt(dsq)
					if (dx * inv * fx + dz * inv * fz) < CONE_COS:
						continue
				var uid: int = enemy_pool.enemy_uid[e]
				if _has_uid(_m_hit_uids, base, MELEE_DEDUP_STRIDE, uid):
					continue
				_record_uid(_m_hit_uids, _m_hit_head, i, MELEE_DEDUP_STRIDE, uid)
				_eval_and_apply_enemy_hit(e, _m_dmg[i], _m_crit[i], _m_cdmg[i], dx, dz, _m_kb[i], 0.0, build_mgr, enemy_pool, m_col, 0, 1.0, 0.0, 0.0, exec_ch, _m_proc_coeff[i])

		if boss_ctrl != null and boss_ctrl.is_any_alive():
			var b_idx: int = 0
			for b: Dictionary in boss_ctrl._bosses:
				if b_idx < 31 and bool(b["alive"]) and (_m_boss_mask[i] & (1 << b_idx)) == 0:
					var bp: Vector3 = b["pos"]
					var dx_b: float = bp.x - player_pos.x; var dz_b: float = bp.z - player_pos.z
					var br: float = r + ElderBarkBoss.HIT_RADIUS
					if dx_b * dx_b + dz_b * dz_b <= br * br and absf(bp.y - player_pos.y) <= 4.5:
						_m_boss_mask[i] |= (1 << b_idx)
						var boss_exec: bool = exec_ch > 0.0 and randf() < exec_ch
						_eval_and_apply_boss_hit(boss_ctrl, bp, _m_dmg[i], _m_crit[i], _m_cdmg[i], Vector3(dx_b, 0.0, dz_b), _m_kb[i], build_mgr, m_col, 0.05, boss_exec, _m_proc_coeff[i])
				b_idx += 1

	for i: int in range(_m_count):
		var prog: float = 1.0 - (_m_life[i] / _m_max_life[i])
		var ease_out: float = 1.0 - pow(1.0 - prog, 2.2)
		var sweep_yaw: float = _m_yaw[i] + (ease_out - 0.5) * 1.15 * _m_swing_dir[i]
		var r: float = _m_radius[i] * lerpf(0.76, 1.12, ease_out)
		var alpha: float = clampf(1.0 - prog * prog, 0.0, 1.0)
		var b: Basis = Basis(Vector3.UP, sweep_yaw).scaled(Vector3(r, 1.0, r))
		_melee_mm.set_instance_transform(i, Transform3D(b, Vector3(_m_pos_x[i], _m_pos_y[i], _m_pos_z[i])))
		_melee_mm.set_instance_custom_data(i, Color(0.0, clampf(alpha * 1.15, 0.0, 1.0), 0.0, 0.0))
		if _m_kind[i] == MELEE_KIND_KATANA:
			_melee_mm.set_instance_color(i, Color(0.96, 0.34, 1.0, 0.98))
		elif _m_exec_chance[i] > 0.0:
			_melee_mm.set_instance_color(i, Color(1.0, 0.58, 0.16, 1.0))
		else:
			_melee_mm.set_instance_color(i, Color(0.46, 0.92, 1.0, 0.96))


func _pop_melee(i: int) -> void:
	_m_count -= 1
	var last: int = _m_count
	if i >= last:
		return
	_m_kind[i] = _m_kind[last]; _m_exec_chance[i] = _m_exec_chance[last]
	_m_pos_x[i] = _m_pos_x[last]; _m_pos_y[i] = _m_pos_y[last]; _m_pos_z[i] = _m_pos_z[last]
	_m_yaw[i] = _m_yaw[last]; _m_life[i] = _m_life[last]; _m_max_life[i] = _m_max_life[last]
	_m_radius[i] = _m_radius[last]; _m_dmg[i] = _m_dmg[last]; _m_kb[i] = _m_kb[last]
	_m_crit[i] = _m_crit[last]; _m_cdmg[i] = _m_cdmg[last]; _m_proc_coeff[i] = _m_proc_coeff[last]; _m_swing_dir[i] = _m_swing_dir[last]
	_m_boss_mask[i] = _m_boss_mask[last]; _m_hit_head[i] = _m_hit_head[last]
	var dst_b: int = i * MELEE_DEDUP_STRIDE
	var src_b: int = last * MELEE_DEDUP_STRIDE
	for k: int in range(MELEE_DEDUP_STRIDE):
		_m_hit_uids[dst_b + k] = _m_hit_uids[src_b + k]


func _step_orbitals(delta: float, player_pos: Vector3, build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	for i: int in range(_o_count - 1, -1, -1):
		_o_life[i] -= delta
		if _o_life[i] <= 0.0:
			_pop_orbital(i)
			continue
		_o_angle[i] += _o_ang_spd[i] * delta
		_o_boss_cd[i] = maxf(0.0, _o_boss_cd[i] - delta)
		var kind_o: int = _o_kind[i]
		var ox: float
		var oz: float
		if kind_o == ORBIT_KIND_DEAD_BOB:
			var gx: float = _o_pos_x[i]
			var gz: float = _o_pos_z[i]
			var target_x: float = player_pos.x + cos(_o_angle[i]) * _o_orbit_r[i]
			var target_z: float = player_pos.z + sin(_o_angle[i]) * _o_orbit_r[i]
			var best_dsq: float = DEAD_BOB_CHASE_RANGE * DEAD_BOB_CHASE_RANGE
			if enemy_pool != null:
				var ecnt: int = enemy_pool.get_active_count()
				for e_b: int in range(ecnt):
					var dxb: float = enemy_pool.pos_x[e_b] - player_pos.x
					var dzb: float = enemy_pool.pos_z[e_b] - player_pos.z
					var dsqb: float = dxb * dxb + dzb * dzb
					if dsqb < best_dsq:
						best_dsq = dsqb
						target_x = enemy_pool.pos_x[e_b]
						target_z = enemy_pool.pos_z[e_b]
			var mx: float = target_x - gx
			var mz: float = target_z - gz
			var md: float = sqrt(mx * mx + mz * mz)
			if md > 0.15:
				var step: float = minf(md, DEAD_BOB_SPEED * delta)
				gx += (mx / md) * step
				gz += (mz / md) * step
			_o_pos_x[i] = gx
			_o_pos_z[i] = gz
			ox = gx
			oz = gz
		else:
			ox = player_pos.x + cos(_o_angle[i]) * _o_orbit_r[i]
			oz = player_pos.z + sin(_o_angle[i]) * _o_orbit_r[i]
			_o_pos_x[i] = ox
			_o_pos_z[i] = oz
		var oy: float = TerrainMath.get_height(ox, oz) + 1.05
		var br: float = _o_boulder_r[i] + 0.75
		var br_sq: float = br * br
		var base: int = i * HIT_DEDUP_STRIDE
		var o_col: Color = Color(0.38, 0.90, 1.0) if kind_o == ORBIT_KIND_AEGIS else (Color(0.76, 0.96, 1.0) if kind_o == ORBIT_KIND_DEAD_BOB else Color(0.76, 0.64, 0.50))
		var o_pmask: int = (1 << ItemTriggerBus.ITEM_DEAD_BOB) if kind_o == ORBIT_KIND_DEAD_BOB else 0

		if enemy_pool != null:
			var cnt: int = enemy_pool.get_active_count()
			for e: int in range(cnt - 1, -1, -1):
				var dx: float = enemy_pool.pos_x[e] - ox
				var dz: float = enemy_pool.pos_z[e] - oz
				if dx * dx + dz * dz > br_sq or absf(enemy_pool.pos_y[e] + 0.9 - oy) > 2.2:
					continue
				var uid: int = enemy_pool.enemy_uid[e]
				var blocked: bool = false
				for k: int in range(HIT_DEDUP_STRIDE):
					if _o_hit_uids[base + k] == uid and _sim_time < _o_hit_times[base + k]:
						blocked = true
						break
				if blocked:
					continue
				var h: int = _o_hit_head[i]
				_o_hit_uids[base + h] = uid
				_o_hit_times[base + h] = _sim_time + ORBIT_HIT_COOLDOWN
				_o_hit_head[i] = (h + 1) % HIT_DEDUP_STRIDE
				_eval_and_apply_enemy_hit(e, _o_dmg[i], _o_crit[i], _o_cdmg[i], ox - player_pos.x, oz - player_pos.z, _o_kb[i], 0.0, build_mgr, enemy_pool, o_col, 0, 1.0, 0.0, 0.0, 0.0, _o_proc_coeff[i], o_pmask, 1 if o_pmask != 0 else 0)

		if _o_boss_cd[i] <= 0.0 and boss_ctrl != null and boss_ctrl.is_any_alive():
			var hits: int = _eval_and_apply_boss_hit(boss_ctrl, Vector3(ox, oy, oz), _o_dmg[i], _o_crit[i], _o_cdmg[i], Vector3(ox - player_pos.x, 0.0, oz - player_pos.z), _o_kb[i], build_mgr, o_col, _o_boulder_r[i], false, _o_proc_coeff[i], o_pmask, 1 if o_pmask != 0 else 0)
			if hits > 0:
				_o_boss_cd[i] = ORBIT_HIT_COOLDOWN

	var chunker_count: int = 0
	for i: int in range(_o_count):
		if _o_kind[i] == ORBIT_KIND_CHUNKER:
			chunker_count += 1
	var chunker_scale_damp: float = 1.0
	var chunker_y_offset: float = 1.05
	if chunker_count > 8:
		var t_damp: float = clampf(float(chunker_count - 8) / 12.0, 0.0, 1.0)
		chunker_scale_damp = lerpf(1.0, 0.62, t_damp)
		chunker_y_offset = lerpf(1.05, 0.85, t_damp)

	for i: int in range(_o_count):
		var kind_v: int = _o_kind[i]
		var ox: float = _o_pos_x[i]
		var oz: float = _o_pos_z[i]
		var oy_ground: float = TerrainMath.get_height(ox, oz)
		var oy: float = oy_ground + 1.05
		var s: float = _o_boulder_r[i] / 0.55
		if kind_v == ORBIT_KIND_AEGIS:
			var b_sh: Basis = Basis(Vector3.UP, -_o_angle[i]).scaled(Vector3(0.32 * s, 1.45 * s, 1.05 * s))
			_orbit_mm.set_instance_transform(i, Transform3D(b_sh, Vector3(ox, oy, oz)))
			_orbit_mm.set_instance_color(i, Color(0.28, 1.0, 1.0, 0.96))
		elif kind_v == ORBIT_KIND_DEAD_BOB:
			var bob_y: float = 0.25 * sin(_sim_time * 6.0 + float(i))
			var b_bob: Basis = Basis(Vector3.UP, _sim_time * 2.5 + float(i)).scaled(Vector3(0.75 * s, 1.55 * s, 0.75 * s))
			_orbit_mm.set_instance_transform(i, Transform3D(b_bob, Vector3(ox, oy + bob_y, oz)))
			_orbit_mm.set_instance_color(i, Color(0.38, 1.0, 0.72, 0.92))
		else:
			var sc: float = s * chunker_scale_damp
			var b: Basis = Basis(Vector3.UP, _o_angle[i] * 2.0).rotated(Vector3.RIGHT, _sim_time * 3.0).scaled(Vector3.ONE * sc)
			_orbit_mm.set_instance_transform(i, Transform3D(b, Vector3(ox, oy_ground + chunker_y_offset, oz)))
			_orbit_mm.set_instance_color(i, Color(1.0, 0.96, 0.90, 1.0))


func _pop_orbital(i: int) -> void:
	_o_count -= 1
	var last: int = _o_count
	if i >= last:
		return
	_o_kind[i] = _o_kind[last]
	_o_angle[i] = _o_angle[last]; _o_ang_spd[i] = _o_ang_spd[last]
	_o_orbit_r[i] = _o_orbit_r[last]; _o_boulder_r[i] = _o_boulder_r[last]
	_o_pos_x[i] = _o_pos_x[last]; _o_pos_z[i] = _o_pos_z[last]
	_o_life[i] = _o_life[last]; _o_dmg[i] = _o_dmg[last]; _o_kb[i] = _o_kb[last]
	_o_crit[i] = _o_crit[last]; _o_cdmg[i] = _o_cdmg[last]; _o_proc_coeff[i] = _o_proc_coeff[last]; _o_boss_cd[i] = _o_boss_cd[last]
	_o_hit_head[i] = _o_hit_head[last]
	var dst_b: int = i * HIT_DEDUP_STRIDE
	var src_b: int = last * HIT_DEDUP_STRIDE
	for k: int in range(HIT_DEDUP_STRIDE):
		_o_hit_uids[dst_b + k] = _o_hit_uids[src_b + k]
		_o_hit_times[dst_b + k] = _o_hit_times[src_b + k]


func _step_ground_aoes(delta: float, build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	for i: int in range(_a_count - 1, -1, -1):
		_a_life[i] -= delta
		if _a_life[i] <= 0.0:
			_pop_aoe(i)
			continue
		var kind_t: int = _a_kind[i]
		if kind_t == AOE_KIND_FLAME:
			_a_tick_cd[i] -= delta
			if _a_tick_cd[i] <= 0.0:
				_a_tick_cd[i] = _a_tick_interval[i]
				_apply_sphere_aoe(
					Vector3(_a_pos_x[i], _a_pos_y[i], _a_pos_z[i]),
					_a_radius[i], _a_dmg[i], _a_kb[i], _a_crit[i], _a_cdmg[i], _a_slow[i],
					build_mgr, enemy_pool, boss_ctrl, Color(1.0, 0.42, 0.12),
					0, 1.0, _a_burn_dur[i], 0.0, _a_proc_coeff[i]
				)
		elif kind_t == AOE_KIND_POISON:
			_a_tick_cd[i] -= delta
			if _a_tick_cd[i] <= 0.0:
				_a_tick_cd[i] = _a_tick_interval[i]
				_apply_sphere_aoe(
					Vector3(_a_pos_x[i], _a_pos_y[i], _a_pos_z[i]),
					_a_radius[i], _a_dmg[i], _a_kb[i], _a_crit[i], _a_cdmg[i], _a_slow[i],
					build_mgr, enemy_pool, boss_ctrl, Color(0.32, 0.94, 0.24),
					1, _a_poison_dur_mult[i], 0.0, 0.0, _a_proc_coeff[i]
				)

	var vis_aoe: int = mini(_a_count, MAX_VIS_AOE)
	var aoe_alpha_scale: float = clampf(float(MAX_VIS_AOE) / float(maxi(_a_count, 1)), 0.55, 1.0)
	for i: int in range(vis_aoe):
		var src: int = _a_count - vis_aoe + i
		var prog: float = 1.0 - (_a_life[src] / _a_max_life[src])
		var kind: int = _a_kind[src]
		var r: float = minf(_a_radius[src], 7.5)
		var alpha: float = clampf(1.0 - prog, 0.0, 1.0)
		var col: Color
		if kind == AOE_KIND_FLAME:
			col = Color(1.0, 0.44 + 0.18 * sin(_sim_time * 12.0 + float(src)), 0.08, 0.90)
		elif kind == AOE_KIND_POISON:
			col = Color(0.24, 1.0, 0.22, clampf(alpha * 1.5, 0.0, 0.88))
		elif kind == AOE_KIND_PROC_RING:
			r *= lerpf(0.35, 1.05, prog)
			col = Color(1.0, 0.86, 0.28, 0.95)
		else:
			r *= lerpf(0.25, 1.0, prog)
			col = Color(0.28, 0.92, 1.0, 0.92)
		var n := Vector3(_a_nx[src], _a_ny[src], _a_nz[src])
		var b: Basis = _basis_from_up(n, 0.0).scaled(Vector3(r, 1.0, r))
		_aoe_mm.set_instance_transform(i, Transform3D(b, Vector3(_a_pos_x[src], _a_pos_y[src], _a_pos_z[src])))
		_aoe_mm.set_instance_color(i, col)
		_aoe_mm.set_instance_custom_data(i, Color(1.0, clampf(alpha * 1.1 * aoe_alpha_scale, 0.0, 1.0), 0.0, 0.0))
	_aoe_mm.visible_instance_count = vis_aoe
	_aoe_mmi.visible = vis_aoe > 0


func _pop_aoe(i: int) -> void:
	_a_count -= 1
	var last: int = _a_count
	if i >= last:
		return
	_a_kind[i] = _a_kind[last]
	_a_pos_x[i] = _a_pos_x[last]; _a_pos_y[i] = _a_pos_y[last]; _a_pos_z[i] = _a_pos_z[last]
	_a_nx[i] = _a_nx[last]; _a_ny[i] = _a_ny[last]; _a_nz[i] = _a_nz[last]
	_a_radius[i] = _a_radius[last]; _a_life[i] = _a_life[last]; _a_max_life[i] = _a_max_life[last]
	_a_tick_cd[i] = _a_tick_cd[last]; _a_tick_interval[i] = _a_tick_interval[last]
	_a_dmg[i] = _a_dmg[last]; _a_kb[i] = _a_kb[last]
	_a_crit[i] = _a_crit[last]; _a_cdmg[i] = _a_cdmg[last]; _a_proc_coeff[i] = _a_proc_coeff[last]; _a_slow[i] = _a_slow[last]
	_a_burn_dur[i] = _a_burn_dur[last]; _a_poison_dur_mult[i] = _a_poison_dur_mult[last]


func _step_dragons_breath(delta: float, player_pos: Vector3, build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	if not _db_active:
		if _b_count > 0:
			_clear_flame_beams()
		if _b_count == 0 and _beam_mm != null:
			_beam_mm.visible_instance_count = 0
			_beam_mmi.visible = false
		return
	_db_life -= delta
	if _db_life <= 0.0:
		_db_active = false
		_clear_flame_beams()
		_beam_mm.visible_instance_count = _b_count
		_beam_mmi.visible = _b_count > 0
		return
	_db_angle += _db_ang_spd * delta
	var beam_origin := player_pos + Vector3(0.0, DB_BEAM_HOVER_Y, 0.0)
	var vis_range: float = minf(_db_range, DB_MAX_VIS_LENGTH)
	var vis_width: float = minf(0.65 * _db_size, DB_MAX_VIS_WIDTH)
	var hit_w: float = 1.35 * _db_size + 0.75
	var hit_w_sq: float = hit_w * hit_w
	var do_tick: bool = false
	_db_tick_cd -= delta
	if _db_tick_cd <= 0.0:
		_db_tick_cd = DB_TICK_INTERVAL
		do_tick = true

	# Refresh flame beams in place so frame overlaps never stack past MAX_DB_BEAMS.
	_clear_flame_beams()
	var raw_cnt_b: int = maxi(_db_proj_cnt, 1)
	var cnt_b: int = mini(raw_cnt_b, MAX_DB_BEAMS)
	var beam_dmg: float = _db_dmg
	if raw_cnt_b > MAX_DB_BEAMS:
		beam_dmg *= float(raw_cnt_b) / float(MAX_DB_BEAMS)
	for k: int in range(cnt_b):
		var ang: float = _db_angle + float(k) * (TAU / float(cnt_b))
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var beam_end: Vector3 = beam_origin + dir * vis_range
		_spawn_beam(beam_origin, beam_end, 0.09, vis_width, BEAM_KIND_FLAME)

		if not do_tick:
			continue
		if enemy_pool != null:
			var e_cnt: int = enemy_pool.get_active_count()
			for e: int in range(e_cnt - 1, -1, -1):
				var ex: float = enemy_pool.pos_x[e] - beam_origin.x
				var ey: float = enemy_pool.pos_y[e] - player_pos.y
				var ez: float = enemy_pool.pos_z[e] - beam_origin.z
				if absf(ey) > 3.8:
					continue
				var t: float = clampf(ex * dir.x + ez * dir.z, 0.0, _db_range)
				var px_c: float = dir.x * t - ex
				var pz_c: float = dir.z * t - ez
				if px_c * px_c + pz_c * pz_c <= hit_w_sq:
					_eval_and_apply_enemy_hit(
						e, beam_dmg, _db_crit, _db_cdmg, dir.x, dir.z, _db_kb, 0.0,
						build_mgr, enemy_pool, Color(1.0, 0.44, 0.12),
						0, 1.0, BURN_DURATION_SEC, 0.0, 0.0, _db_proc_coeff
					)
		if boss_ctrl != null and boss_ctrl.is_any_alive():
			for b: Dictionary in boss_ctrl._bosses:
				if not bool(b["alive"]):
					continue
				var bp: Vector3 = b["pos"]
				var bx: float = bp.x - beam_origin.x
				var bz: float = bp.z - beam_origin.z
				var t_b: float = clampf(bx * dir.x + bz * dir.z, 0.0, _db_range)
				var bpx: float = dir.x * t_b - bx
				var bpz: float = dir.z * t_b - bz
				var br: float = hit_w + ElderBarkBoss.HIT_RADIUS
				if bpx * bpx + bpz * bpz <= br * br and absf(bp.y - player_pos.y) <= 5.0:
					_eval_and_apply_boss_hit(boss_ctrl, bp, beam_dmg, _db_crit, _db_cdmg, dir, _db_kb, build_mgr, Color(1.0, 0.44, 0.12), 0.05, false, _db_proc_coeff)


func _step_beams(delta: float) -> void:
	for i: int in range(_b_count - 1, -1, -1):
		_b_life[i] -= delta
		if _b_life[i] <= 0.0:
			_b_count -= 1
			var last: int = _b_count
			if i < last:
				_b_kind[i] = _b_kind[last]
				_b_ax[i] = _b_ax[last]; _b_ay[i] = _b_ay[last]; _b_az[i] = _b_az[last]
				_b_bx[i] = _b_bx[last]; _b_by[i] = _b_by[last]; _b_bz[i] = _b_bz[last]
				_b_life[i] = _b_life[last]; _b_max_life[i] = _b_max_life[last]; _b_width[i] = _b_width[last]

	var vis_count: int = 0
	var flame_vis: int = 0
	for i: int in range(_b_count):
		var is_flame: bool = (_b_kind[i] == BEAM_KIND_FLAME)
		if is_flame:
			if flame_vis >= MAX_DB_BEAMS:
				continue
			flame_vis += 1
		var a := Vector3(_b_ax[i], _b_ay[i], _b_az[i])
		var b := Vector3(_b_bx[i], _b_by[i], _b_bz[i])
		var diff: Vector3 = b - a
		var dist: float = diff.length()
		if dist < 0.01:
			continue
		var z_axis: Vector3 = diff / dist
		var ref_up: Vector3 = Vector3.UP if absf(z_axis.y) < 0.98 else Vector3.RIGHT
		var x_axis: Vector3 = ref_up.cross(z_axis).normalized()
		var y_axis: Vector3 = z_axis.cross(x_axis).normalized()
		var alpha: float = clampf(_b_life[i] / _b_max_life[i], 0.0, 1.0)
		var base_w: float = minf(_b_width[i], DB_MAX_VIS_WIDTH) if is_flame else _b_width[i]
		var vis_dist: float = minf(dist, DB_MAX_VIS_LENGTH) if is_flame else dist
		var w: float = base_w * (1.0 if is_flame else lerpf(0.35, 1.0, alpha))
		var basis := Basis(x_axis * w, y_axis, z_axis * vis_dist)
		_beam_mm.set_instance_transform(vis_count, Transform3D(basis, a))
		_beam_mm.set_instance_custom_data(vis_count, Color(2.0, clampf(alpha * 1.15, 0.0, 1.0), 0.0, 0.0))
		if is_flame:
			_beam_mm.set_instance_color(vis_count, Color(1.0, 0.42 + 0.18 * sin(_sim_time * 18.0 + float(i)), 0.08, 0.98))
		else:
			_beam_mm.set_instance_color(vis_count, Color(0.42, 0.96, 1.0, 1.0))
		vis_count += 1
	_beam_mm.visible_instance_count = vis_count
	_beam_mmi.visible = vis_count > 0


func _step_ricochets(delta: float, player_pos: Vector3, build_mgr: BuildManager, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> void:
	for i: int in range(_r_count - 1, -1, -1):
		_r_life[i] -= delta
		if _r_life[i] <= 0.0:
			_pop_ricochet(i)
			continue
		var kind: int = _r_kind[i]
		var base: int = i * HIT_DEDUP_STRIDE

		# Bananarang return curve: switches phase at 50% life and resets hit dedup to double-hit!
		if kind == RICO_KIND_BANANARANG:
			if _r_phase[i] == 0 and _r_life[i] <= _r_max_life[i] * 0.5:
				_r_phase[i] = 1
				_r_boss_mask[i] = 0
				for k: int in range(HIT_DEDUP_STRIDE):
					_r_hit_uids[base + k] = 0
			if _r_phase[i] == 1:
				var to_p := Vector3(player_pos.x - _r_pos_x[i], (player_pos.y + 1.15) - _r_pos_y[i], player_pos.z - _r_pos_z[i])
				var dist_p_sq: float = to_p.length_squared()
				if dist_p_sq <= 2.56:
					_pop_ricochet(i)
					continue
				var ret_dir: Vector3 = to_p / sqrt(dist_p_sq)
				var ret_spd: float = _r_speed[i] * 1.15
				_r_vel_x[i] = lerpf(_r_vel_x[i], ret_dir.x * ret_spd, clampf(delta * 9.0, 0.0, 1.0))
				_r_vel_y[i] = lerpf(_r_vel_y[i], ret_dir.y * ret_spd, clampf(delta * 9.0, 0.0, 1.0))
				_r_vel_z[i] = lerpf(_r_vel_z[i], ret_dir.z * ret_spd, clampf(delta * 9.0, 0.0, 1.0))

		_r_pos_x[i] += _r_vel_x[i] * delta
		_r_pos_y[i] += _r_vel_y[i] * delta
		_r_pos_z[i] += _r_vel_z[i] * delta
		_r_spin[i] += delta * 18.0

		var px: float = _r_pos_x[i]; var py: float = _r_pos_y[i]; var pz: float = _r_pos_z[i]
		var hit_r: float = 0.85 + 0.25 * _r_size[i]
		var hit_r_sq: float = hit_r * hit_r
		var hit_pos := Vector3(px, py, pz)
		var did_hit: bool = false
		var is_pierce: bool = _r_pierce[i] != 0
		var col: Color = Color(1.0, 0.98, 0.90)
		if kind == RICO_KIND_REVOLVER:
			col = Color(1.0, 0.94, 0.56)
		elif kind == RICO_KIND_BANANARANG:
			col = Color(1.0, 0.94, 0.16)

		if enemy_pool != null:
			var cnt: int = enemy_pool.get_active_count()
			for e: int in range(cnt - 1, -1, -1):
				var dx: float = enemy_pool.pos_x[e] - px
				var dz: float = enemy_pool.pos_z[e] - pz
				if dx * dx + dz * dz > hit_r_sq or absf(enemy_pool.pos_y[e] + 0.9 - py) > 1.8:
					continue
				var uid: int = enemy_pool.enemy_uid[e]
				if _has_uid(_r_hit_uids, base, HIT_DEDUP_STRIDE, uid):
					continue
				_record_uid(_r_hit_uids, _r_hit_head, i, HIT_DEDUP_STRIDE, uid)
				hit_pos = Vector3(enemy_pool.pos_x[e], enemy_pool.pos_y[e] + 1.0, enemy_pool.pos_z[e])
				_eval_and_apply_enemy_hit(e, _r_dmg[i], _r_crit[i], _r_cdmg[i], _r_vel_x[i], _r_vel_z[i], _r_kb[i], 0.0, build_mgr, enemy_pool, col, 0, 1.0, 0.0, 0.0, 0.0, _r_proc_coeff[i])
				did_hit = true
				if not is_pierce:
					break

		if ((not did_hit) or is_pierce) and boss_ctrl != null and boss_ctrl.is_any_alive():
			var b_idx: int = 0
			for b: Dictionary in boss_ctrl._bosses:
				if b_idx < 31 and bool(b["alive"]) and (_r_boss_mask[i] & (1 << b_idx)) == 0:
					var bp: Vector3 = b["pos"]
					var br: float = ElderBarkBoss.HIT_RADIUS + hit_r
					if (bp.x - px) * (bp.x - px) + (bp.z - pz) * (bp.z - pz) <= br * br and py >= bp.y - 1.0 and py <= bp.y + ElderBarkBoss.HEIGHT_TOP + 1.0:
						_r_boss_mask[i] |= (1 << b_idx)
						hit_pos = bp + Vector3(0.0, 2.0, 0.0)
						_eval_and_apply_boss_hit(boss_ctrl, bp, _r_dmg[i], _r_crit[i], _r_cdmg[i], Vector3(_r_vel_x[i], 0.0, _r_vel_z[i]), _r_kb[i], build_mgr, col, 0.05, false, _r_proc_coeff[i])
						did_hit = true
						if not is_pierce:
							break
				b_idx += 1

		if kind == RICO_KIND_BANANARANG:
			# Boomerang flies through enemies and returns to player without popping on hit/terrain.
			continue

		if did_hit:
			if _r_bounces_left[i] > 0:
				_r_bounces_left[i] -= 1
				var next_dir: Vector3 = _find_ricochet_target_dir(hit_pos, base, _r_boss_mask[i], enemy_pool, boss_ctrl)
				if next_dir.length_squared() > 0.0001:
					_r_vel_x[i] = next_dir.x * _r_speed[i]
					_r_vel_y[i] = next_dir.y * _r_speed[i]
					_r_vel_z[i] = next_dir.z * _r_speed[i]
					_r_life[i] = maxf(_r_life[i], 0.85)
				elif not is_pierce:
					_pop_ricochet(i)
			elif not is_pierce:
				_pop_ricochet(i)
		elif py <= TerrainMath.get_height(px, pz) + 0.12:
			_pop_ricochet(i)

	var rico_vis: int = 0
	var banana_vis: int = 0
	for i: int in range(_r_count):
		var pos := Vector3(_r_pos_x[i], _r_pos_y[i], _r_pos_z[i])
		var sz: float = _r_size[i]
		if _r_kind[i] == RICO_KIND_BONE:
			var b: Basis = Basis(Vector3.UP, _r_spin[i] * 1.15).rotated(Vector3.RIGHT, _r_spin[i] * 0.65).scaled(Vector3.ONE * sz)
			_rico_mm.set_instance_transform(rico_vis, Transform3D(b, pos))
			_rico_mm.set_instance_color(rico_vis, Color(1.0, 0.98, 0.90, 1.0))
			rico_vis += 1
		elif _r_kind[i] == RICO_KIND_BANANARANG:
			var bb: Basis = Basis(Vector3.UP, _r_spin[i] * 1.8).scaled(Vector3.ONE * sz)
			_banana_mm.set_instance_transform(banana_vis, Transform3D(bb, pos))
			_banana_mm.set_instance_color(banana_vis, Color.WHITE)
			banana_vis += 1
		else:
			var vel := Vector3(_r_vel_x[i], _r_vel_y[i], _r_vel_z[i])
			var dir: Vector3 = vel.normalized() if vel.length_squared() > 0.001 else Vector3.FORWARD
			var b2: Basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3(0.46 * sz, 0.46 * sz, 1.95 * sz))
			_rico_mm.set_instance_transform(rico_vis, Transform3D(b2, pos))
			_rico_mm.set_instance_color(rico_vis, Color(1.0, 0.94, 0.56, 1.0))
			rico_vis += 1
	_rico_vis_count = rico_vis
	_banana_vis_count = banana_vis
	_rico_mm.visible_instance_count = rico_vis
	_rico_mmi.visible = rico_vis > 0
	_banana_mm.visible_instance_count = banana_vis
	_banana_mmi.visible = banana_vis > 0


static func _build_bananarang_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 12
	var radius: float = 0.72
	var half_span: float = 1.15
	var center_z_offset: float = 0.58 * radius
	var rings: Array[Array] = []
	var ring_cols: Array[Color] = []

	for s: int in range(segs + 1):
		var t: float = float(s) / float(segs)
		var u: float = t * 2.0 - 1.0
		var ang: float = u * half_span
		var spine := Vector3(sin(ang) * radius, 0.0, cos(ang) * radius - center_z_offset)
		var radial := Vector3(sin(ang), 0.0, cos(ang))
		var taper: float = 0.24 + 0.76 * sin(t * PI)
		var w: float = 0.17 * taper
		var h: float = 0.085 * (0.35 + 0.65 * sin(t * PI))
		rings.append([
			spine + radial * w,
			spine + Vector3(0.0, h, 0.0),
			spine - radial * w,
			spine - Vector3(0.0, h, 0.0),
		])
		var col: Color
		if absf(u) > 0.84:
			col = Color(0.32, 0.20, 0.06, 1.0)
		elif absf(u) > 0.66:
			col = Color(0.95, 0.76, 0.08, 1.0)
		else:
			col = Color(1.0, 0.92, 0.16, 1.0)
		ring_cols.append(col)

	var shade: Array[float] = [1.0, 1.06, 0.90, 0.78]
	for s: int in range(segs):
		var r0: Array = rings[s]
		var r1: Array = rings[s + 1]
		var c0: Color = ring_cols[s]
		var c1: Color = ring_cols[s + 1]
		for k: int in range(4):
			var nk: int = (k + 1) % 4
			var a: Vector3 = r0[k] as Vector3
			var b: Vector3 = r0[nk] as Vector3
			var c: Vector3 = r1[nk] as Vector3
			var d: Vector3 = r1[k] as Vector3
			var ca := Color(c0.r * shade[k], c0.g * shade[k], c0.b * shade[k], 1.0)
			var cb := Color(c0.r * shade[nk], c0.g * shade[nk], c0.b * shade[nk], 1.0)
			var cc := Color(c1.r * shade[nk], c1.g * shade[nk], c1.b * shade[nk], 1.0)
			var cd := Color(c1.r * shade[k], c1.g * shade[k], c1.b * shade[k], 1.0)
			st.set_color(ca); st.add_vertex(a)
			st.set_color(cd); st.add_vertex(d)
			st.set_color(cb); st.add_vertex(b)
			st.set_color(cb); st.add_vertex(b)
			st.set_color(cd); st.add_vertex(d)
			st.set_color(cc); st.add_vertex(c)

	# Cap both tapered tips.
	var tip0: Vector3 = ((rings[0][0] as Vector3) + (rings[0][2] as Vector3)) * 0.5
	var tip1: Vector3 = ((rings[segs][0] as Vector3) + (rings[segs][2] as Vector3)) * 0.5
	var tcol0: Color = ring_cols[0]
	var tcol1: Color = ring_cols[segs]
	for k: int in range(4):
		var nk: int = (k + 1) % 4
		st.set_color(tcol0); st.add_vertex(tip0)
		st.set_color(tcol0); st.add_vertex(rings[0][k] as Vector3)
		st.set_color(tcol0); st.add_vertex(rings[0][nk] as Vector3)
		st.set_color(tcol1); st.add_vertex(tip1)
		st.set_color(tcol1); st.add_vertex(rings[segs][nk] as Vector3)
		st.set_color(tcol1); st.add_vertex(rings[segs][k] as Vector3)

	st.generate_normals()
	return st.commit()


func _find_ricochet_target_dir(origin: Vector3, base: int, boss_mask: int, enemy_pool: EnemyPool, boss_ctrl: ElderBarkBoss) -> Vector3:
	var best_dsq: float = RICO_BOUNCE_RANGE * RICO_BOUNCE_RANGE
	var best_vec := Vector3.ZERO
	if enemy_pool != null:
		var cnt: int = enemy_pool.get_active_count()
		for e: int in range(cnt):
			var uid: int = enemy_pool.enemy_uid[e]
			if _has_uid(_r_hit_uids, base, HIT_DEDUP_STRIDE, uid):
				continue
			var v := Vector3(enemy_pool.pos_x[e] - origin.x, (enemy_pool.pos_y[e] + 1.0) - origin.y, enemy_pool.pos_z[e] - origin.z)
			var dsq: float = v.x * v.x + v.z * v.z
			if dsq < best_dsq and dsq > 0.0001:
				best_dsq = dsq
				best_vec = v
	if best_vec.length_squared() < 0.0001 and boss_ctrl != null and boss_ctrl.is_any_alive():
		var bi: int = 0
		for b: Dictionary in boss_ctrl._bosses:
			if bi < 31 and bool(b["alive"]) and (boss_mask & (1 << bi)) == 0:
				var bp: Vector3 = b["pos"]
				var v2 := Vector3(bp.x - origin.x, (bp.y + 2.0) - origin.y, bp.z - origin.z)
				var dsq2: float = v2.x * v2.x + v2.z * v2.z
				if dsq2 < best_dsq and dsq2 > 0.0001:
					best_dsq = dsq2
					best_vec = v2
			bi += 1
	return best_vec.normalized() if best_vec.length_squared() > 0.0001 else Vector3.ZERO


func _pop_ricochet(i: int) -> void:
	_r_count -= 1
	var last: int = _r_count
	if i >= last:
		return
	_r_kind[i] = _r_kind[last]
	_r_phase[i] = _r_phase[last]; _r_pierce[i] = _r_pierce[last]; _r_max_life[i] = _r_max_life[last]
	_r_pos_x[i] = _r_pos_x[last]; _r_pos_y[i] = _r_pos_y[last]; _r_pos_z[i] = _r_pos_z[last]
	_r_vel_x[i] = _r_vel_x[last]; _r_vel_y[i] = _r_vel_y[last]; _r_vel_z[i] = _r_vel_z[last]
	_r_speed[i] = _r_speed[last]; _r_life[i] = _r_life[last]; _r_bounces_left[i] = _r_bounces_left[last]
	_r_dmg[i] = _r_dmg[last]; _r_size[i] = _r_size[last]; _r_kb[i] = _r_kb[last]
	_r_crit[i] = _r_crit[last]; _r_cdmg[i] = _r_cdmg[last]; _r_proc_coeff[i] = _r_proc_coeff[last]; _r_spin[i] = _r_spin[last]
	_r_boss_mask[i] = _r_boss_mask[last]; _r_hit_head[i] = _r_hit_head[last]
	var dst_b: int = i * HIT_DEDUP_STRIDE
	var src_b: int = last * HIT_DEDUP_STRIDE
	for k: int in range(HIT_DEDUP_STRIDE):
		_r_hit_uids[dst_b + k] = _r_hit_uids[src_b + k]


func _step_sparks(delta: float) -> void:
	for i: int in range(_s_count - 1, -1, -1):
		_s_life[i] -= delta
		if _s_life[i] <= 0.0:
			_s_count -= 1
			var last: int = _s_count
			if i < last:
				_s_pos_x[i] = _s_pos_x[last]; _s_pos_y[i] = _s_pos_y[last]; _s_pos_z[i] = _s_pos_z[last]
				_s_vel_x[i] = _s_vel_x[last]; _s_vel_y[i] = _s_vel_y[last]; _s_vel_z[i] = _s_vel_z[last]
				_s_life[i] = _s_life[last]; _s_max_life[i] = _s_max_life[last]
				_s_r[i] = _s_r[last]; _s_g[i] = _s_g[last]; _s_b[i] = _s_b[last]
			continue
		_s_vel_y[i] -= 18.0 * delta
		_s_pos_x[i] += _s_vel_x[i] * delta
		_s_pos_y[i] += _s_vel_y[i] * delta
		_s_pos_z[i] += _s_vel_z[i] * delta

	for i: int in range(_s_count):
		var a: float = clampf(_s_life[i] / _s_max_life[i], 0.0, 1.0)
		var b: Basis = Basis.IDENTITY.scaled(Vector3.ONE * lerpf(0.2, 1.0, a))
		_spark_mm.set_instance_transform(i, Transform3D(b, Vector3(_s_pos_x[i], _s_pos_y[i], _s_pos_z[i])))
		_spark_mm.set_instance_color(i, Color(_s_r[i], _s_g[i], _s_b[i], a))
