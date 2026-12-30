class_name ProjectilePool
extends Node3D

signal enemy_hit(world_pos: Vector3, damage: int, is_heavy: bool)
signal enemy_killed(world_pos: Vector3)
signal jump_slam_triggered(world_pos: Vector3, is_landing_bonus: bool)
signal attack_fired()

const BOLT_HEIGHT_OFFSET: float = 0.92
const MAX_PIERCE_TRACK: int = 8

const KILL_AURA_HEIGHT_OFFSET: float = 0.22
const KILL_AURA_GROUND_SNAP_DIST: float = 0.45
const KILL_AURA_VERTICAL_TOLERANCE: float = 2.8
const KILL_AURA_ROT_SPEED: float = 0.55
const KILL_AURA_PULSE_FLASH_TIME: float = 0.22
const KILL_AURA_NORMAL_LERP_SPEED: float = 20.0

const SLAM_RING_DURATION: float = 0.34
const SLAM_RING_HEIGHT_OFFSET: float = 0.18

const SPARK_MAX_LIFE: float = 0.25
const SPARK_GRAVITY: float = -18.0

const SLASH_CORE_COLOR := Color(0.3686, 0.9647, 1.0) # #5EF6FF
const SLASH_EDGE_COLOR := Color(1.0, 1.0, 1.0)
const HIT_SPARK_COLOR := Color(0.75, 0.98, 1.0)
const KILL_SPARK_COLOR := Color(1.0, 0.84, 0.26)
const KILL_SPARK_ALT_COLOR := Color(1.0, 0.97, 0.90)
const AURA_ICY_COLOR := Color(0.3686, 0.7098, 1.0)       # #5EB5FF
const AURA_WISPY_COLOR := Color(0.3686, 0.7098, 1.0)     # #5EB5FF
const AURA_HIGHLIGHT_COLOR := Color(0.8392, 0.9490, 1.0) # #D6F2FF
const SLAM_COLOR := Color(0.3686, 0.9647, 1.0) # #5EF6FF
const SLAM_LAND_COLOR := Color(1.0, 0.88, 0.28)

# Pre-allocated packed arrays for Bonk Slash crescent waves.
var proj_x: PackedFloat32Array = PackedFloat32Array()
var proj_z: PackedFloat32Array = PackedFloat32Array()
var proj_vx: PackedFloat32Array = PackedFloat32Array()
var proj_vz: PackedFloat32Array = PackedFloat32Array()
var proj_life: PackedFloat32Array = PackedFloat32Array()
var proj_max_life: PackedFloat32Array = PackedFloat32Array()
var proj_pierce_left: PackedInt32Array = PackedInt32Array()
var proj_hit_count: PackedInt32Array = PackedInt32Array()
var proj_hit_ids: PackedInt32Array = PackedInt32Array()
var proj_active_count: int = 0

# Pre-allocated packed arrays for hit/kill sparks (style: 0=cyan, 1=gold kill, 2=icy-blue aura).
var spark_x: PackedFloat32Array = PackedFloat32Array()
var spark_y: PackedFloat32Array = PackedFloat32Array()
var spark_z: PackedFloat32Array = PackedFloat32Array()
var spark_vx: PackedFloat32Array = PackedFloat32Array()
var spark_vy: PackedFloat32Array = PackedFloat32Array()
var spark_vz: PackedFloat32Array = PackedFloat32Array()
var spark_life: PackedFloat32Array = PackedFloat32Array()
var spark_is_kill: PackedByteArray = PackedByteArray()
var spark_style: PackedByteArray = PackedByteArray()
var spark_active_count: int = 0

var fire_cooldown: float = 0.0

# Weapon levels & global multiplier.
var bonk_bolt_level: int = 1
var kill_aura_level: int = 0
var jump_slam_level: int = 0
var global_damage_mult: float = 1.0
var shrine_attack_speed_mult: float = 1.0
var shrine_damage_mult: float = 1.0
var _cached_upgrade_levels: Dictionary = UpgradeConfig.default_levels()

# Bonk Slash live stats.
var _bolt_count: int = 1
var _bolt_spread_rad: float = 0.0
var _bolt_pierce: int = int(CombatConfig.BONK_BOLT["pierce"])
var _bolt_arc_scale: float = 1.0
var _fire_interval: float = float(CombatConfig.BONK_BOLT["fire_interval"])
var _bolt_range: float = float(CombatConfig.BONK_BOLT["range"])
var _bolt_speed: float = float(CombatConfig.BONK_BOLT["projectile_speed"])
var _bolt_damage: float = float(CombatConfig.BONK_BOLT["damage"])
var _bolt_knockback: float = float(CombatConfig.BONK_BOLT["knockback"])
var _bolt_radius: float = float(CombatConfig.BONK_BOLT["projectile_radius"])
var _enemy_radius: float = float(CombatConfig.ENEMY_DEFAULTS["radius"])

# Kill Aura live state.
var _aura_radius: float = 3.8
var _aura_pulse_interval: float = 0.42
var _aura_damage: float = 12.0
var _aura_knockback: float = 7.5
var _aura_pulse_timer: float = 0.0
var _aura_angle: float = 0.0
var _aura_pulse_flash: float = 0.0
var _aura_smoothed_normal: Vector3 = Vector3.UP

# Jump-Slam live state.
var _slam_radius: float = 5.2
var _slam_interval: float = 4.2
var _slam_damage: float = 24.0
var _slam_knockback: float = 18.0
var _slam_timer: float = 0.0
var _slam_land_cooldown: float = 0.0
var _slam_ring_timer: float = 0.0
var _slam_ring_max_radius: float = 5.2
var _slam_ring_origin: Vector3 = Vector3.ZERO
var _slam_ring_is_landing: bool = false
var _slam_ring_pending: bool = false
var _slam_pending_pos: Vector3 = Vector3.ZERO
var _slam_pending_is_landing: bool = false

var _bolt_mmi: MultiMeshInstance3D
var _bolt_mm: MultiMesh
var _spark_mmi: MultiMeshInstance3D
var _spark_mm: MultiMesh
var _aura_tex: ImageTexture
var _aura_mat: StandardMaterial3D
var _aura_mesh: MeshInstance3D
var _aura_rim_mesh: MeshInstance3D
var _aura_rim_mat: ShaderMaterial
var _slam_ring_mesh: MeshInstance3D
var _slam_ring_mat: StandardMaterial3D

var _neighbor_buf: Array[int] = []
var _hit_idx_buf: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _vertical_targeter: VerticalTargeter = null


func _init() -> void:
	_allocate()
	_vertical_targeter = VerticalTargeter.new()
	apply_upgrades(UpgradeConfig.default_levels())


func _ready() -> void:
	_rng.seed = 445566
	_build_multimeshes()
	_build_kill_aura()
	_build_slam_ring()
	_sync_multimesh_counts()


func _allocate() -> void:
	var p_cap: int = CombatConfig.MAX_PROJECTILES
	proj_x.resize(p_cap)
	proj_z.resize(p_cap)
	proj_vx.resize(p_cap)
	proj_vz.resize(p_cap)
	proj_life.resize(p_cap)
	proj_max_life.resize(p_cap)
	proj_pierce_left.resize(p_cap)
	proj_hit_count.resize(p_cap)
	proj_hit_ids.resize(p_cap * MAX_PIERCE_TRACK)
	proj_active_count = 0

	var s_cap: int = CombatConfig.MAX_SPARKS
	spark_x.resize(s_cap)
	spark_y.resize(s_cap)
	spark_z.resize(s_cap)
	spark_vx.resize(s_cap)
	spark_vy.resize(s_cap)
	spark_vz.resize(s_cap)
	spark_life.resize(s_cap)
	spark_is_kill.resize(s_cap)
	spark_style.resize(s_cap)
	spark_active_count = 0


func apply_shrine_bonuses(attack_speed_mult: float, damage_mult: float) -> void:
	shrine_attack_speed_mult = maxf(attack_speed_mult, 0.25)
	shrine_damage_mult = maxf(damage_mult, 0.1)
	apply_upgrades(_cached_upgrade_levels)


func apply_upgrades(levels: Dictionary) -> void:
	_cached_upgrade_levels = levels.duplicate()
	var prev_aura_lv: int = kill_aura_level
	var prev_slam_lv: int = jump_slam_level
	bonk_bolt_level = maxi(int(levels.get("bonk_bolt", 1)), 1)
	kill_aura_level = maxi(int(levels.get("kill_aura", 0)), 0)
	jump_slam_level = maxi(int(levels.get("jump_slam", 0)), 0)
	global_damage_mult = UpgradeConfig.get_global_damage_mult(levels) * shrine_damage_mult

	var bolt_stats: Dictionary = UpgradeConfig.get_bonk_bolt_stats(bonk_bolt_level)
	_bolt_count = int(bolt_stats["count"])
	_fire_interval = float(bolt_stats["interval"]) / maxf(shrine_attack_speed_mult, 0.25)
	_bolt_damage = float(bolt_stats["damage"]) * global_damage_mult
	_bolt_knockback = float(bolt_stats["knockback"])
	_bolt_spread_rad = deg_to_rad(float(bolt_stats["spread_deg"]))
	_bolt_pierce = int(bolt_stats.get("pierce", 3))
	_bolt_arc_scale = float(bolt_stats.get("arc_scale", 1.0))

	if kill_aura_level > 0:
		var aura_stats: Dictionary = UpgradeConfig.get_kill_aura_stats(kill_aura_level)
		_aura_radius = float(aura_stats["radius"])
		_aura_pulse_interval = float(aura_stats["pulse_interval"]) / maxf(shrine_attack_speed_mult, 0.25)
		_aura_damage = float(aura_stats["damage"]) * global_damage_mult
		_aura_knockback = float(aura_stats["knockback"])
		if prev_aura_lv == 0:
			# Trigger first pulse promptly when Kill Aura is first equipped.
			_aura_pulse_timer = minf(_aura_pulse_interval, 0.12)
		else:
			_aura_pulse_timer = minf(_aura_pulse_timer, _aura_pulse_interval)
	else:
		_aura_pulse_timer = 0.0
		_aura_pulse_flash = 0.0

	if jump_slam_level > 0:
		var slam_stats: Dictionary = UpgradeConfig.get_jump_slam_stats(jump_slam_level)
		_slam_radius = float(slam_stats["radius"])
		_slam_interval = float(slam_stats["cooldown"]) / maxf(shrine_attack_speed_mult, 0.25)
		_slam_damage = float(slam_stats["damage"]) * global_damage_mult
		_slam_knockback = float(slam_stats["knockback"])
		if prev_slam_lv == 0:
			# Fire quickly once first unlocked so the player immediately feels the new weapon.
			_slam_timer = minf(_slam_interval, 0.35)
		else:
			_slam_timer = minf(_slam_timer, _slam_interval)
	else:
		_slam_timer = 0.0

	_sync_multimesh_counts()


func trigger_jump_slam(player_pos: Vector3) -> bool:
	if jump_slam_level <= 0:
		return false
	if _slam_land_cooldown > 0.0:
		return false
	_slam_land_cooldown = UpgradeConfig.JUMP_SLAM_LAND_COOLDOWN
	_slam_ring_pending = true
	_slam_pending_pos = player_pos
	_slam_pending_is_landing = true
	return true


func _build_multimeshes() -> void:
	var arena_aabb := AABB(Vector3(-265.0, -25.0, -265.0), Vector3(530.0, 165.0, 530.0))

	# 1) Bonk Slash — glowing cyan-white crescent energy arcs in 1 MultiMeshInstance3D.
	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt_mat.vertex_color_use_as_albedo = true
	bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt_mat.albedo_color = Color(1.25, 1.25, 1.25)
	bolt_mat.roughness = 1.0
	bolt_mat.metallic = 0.0

	_bolt_mm = MultiMesh.new()
	_bolt_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bolt_mm.mesh = _build_crescent_slash_mesh()
	_bolt_mm.instance_count = CombatConfig.MAX_PROJECTILES
	_bolt_mm.visible_instance_count = 0

	_bolt_mmi = MultiMeshInstance3D.new()
	_bolt_mmi.name = "BoltsMultiMesh"
	_bolt_mmi.multimesh = _bolt_mm
	_bolt_mmi.material_override = bolt_mat
	_bolt_mmi.custom_aabb = arena_aabb
	_bolt_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bolt_mmi)

	# 2) Sparks — crisp cyan-white and gold bursts.
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.28, 0.28, 0.28)

	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.albedo_color = Color.WHITE
	spark_mat.roughness = 1.0
	spark_mat.metallic = 0.0

	_spark_mm = MultiMesh.new()
	_spark_mm.transform_format = MultiMesh.TRANSFORM_3D
	_spark_mm.use_colors = true
	_spark_mm.mesh = spark_mesh
	_spark_mm.instance_count = CombatConfig.MAX_SPARKS
	_spark_mm.visible_instance_count = 0

	_spark_mmi = MultiMeshInstance3D.new()
	_spark_mmi.name = "SparksMultiMesh"
	_spark_mmi.multimesh = _spark_mm
	_spark_mmi.material_override = spark_mat
	_spark_mmi.custom_aabb = arena_aabb
	_spark_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark_mmi)


func _build_crescent_slash_mesh() -> ArrayMesh:
	# Curved horizontal crescent energy arc oriented forward toward -Z.
	# Outer leading blade edge glows crisp pure white, inner trail fades into #5EF6FF cyan.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs: int = 12
	var half_arc: float = deg_to_rad(68.0)
	var outer_r: float = 1.90
	var max_thickness: float = 0.80
	var tip_drop: float = 0.18
	var up := Vector3.UP

	var outer_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var inner_pts: Array[Vector3] = []
	var mid_cols: Array[Color] = []
	var inner_cols: Array[Color] = []

	for s: int in range(segs + 1):
		var u: float = float(s) / float(segs)
		var ang: float = lerpf(-half_arc, half_arc, u)
		var taper: float = sin(u * PI)
		var thick: float = max_thickness * (0.14 + 0.86 * pow(taper, 0.72))
		var r_out: float = outer_r
		var r_mid: float = outer_r - thick * 0.42
		var r_in: float = outer_r - thick

		var sx: float = sin(ang)
		var sz: float = -cos(ang) + 0.58
		var y_off: float = (1.0 - taper) * tip_drop

		outer_pts.append(Vector3(sx * r_out, y_off, sz * r_out - 0.15))
		mid_pts.append(Vector3(sx * r_mid, y_off + 0.04 * taper, sz * r_mid - 0.12))
		inner_pts.append(Vector3(sx * r_in, y_off, sz * r_in - 0.05))
		mid_cols.append(SLASH_CORE_COLOR.lerp(SLASH_EDGE_COLOR, 0.58 * taper))
		inner_cols.append(SLASH_CORE_COLOR.darkened(0.18 * (1.0 - taper)))

	for s: int in range(segs):
		# Leading bright white crescent edge band.
		st.set_normal(up)
		st.set_color(SLASH_EDGE_COLOR)
		st.add_vertex(outer_pts[s])
		st.set_normal(up)
		st.set_color(SLASH_EDGE_COLOR)
		st.add_vertex(outer_pts[s + 1])
		st.set_normal(up)
		st.set_color(mid_cols[s + 1])
		st.add_vertex(mid_pts[s + 1])

		st.set_normal(up)
		st.set_color(SLASH_EDGE_COLOR)
		st.add_vertex(outer_pts[s])
		st.set_normal(up)
		st.set_color(mid_cols[s + 1])
		st.add_vertex(mid_pts[s + 1])
		st.set_normal(up)
		st.set_color(mid_cols[s])
		st.add_vertex(mid_pts[s])

		# Trailing cyan energy core band.
		st.set_normal(up)
		st.set_color(mid_cols[s])
		st.add_vertex(mid_pts[s])
		st.set_normal(up)
		st.set_color(mid_cols[s + 1])
		st.add_vertex(mid_pts[s + 1])
		st.set_normal(up)
		st.set_color(inner_cols[s + 1])
		st.add_vertex(inner_pts[s + 1])

		st.set_normal(up)
		st.set_color(mid_cols[s])
		st.add_vertex(mid_pts[s])
		st.set_normal(up)
		st.set_color(inner_cols[s + 1])
		st.add_vertex(inner_pts[s + 1])
		st.set_normal(up)
		st.set_color(inner_cols[s])
		st.add_vertex(inner_pts[s])

	# Subtle crossed vertical ribbon spine so the slash reads brightly from low camera angles too.
	for s: int in range(segs):
		var a_top: Vector3 = outer_pts[s] + Vector3(0.0, 0.22, 0.0)
		var b_top: Vector3 = outer_pts[s + 1] + Vector3(0.0, 0.22, 0.0)
		var a_bot: Vector3 = outer_pts[s] - Vector3(0.0, 0.10, 0.0)
		var b_bot: Vector3 = outer_pts[s + 1] - Vector3(0.0, 0.10, 0.0)
		var edge_n: Vector3 = (outer_pts[s + 1] - outer_pts[s]).cross(Vector3.UP).normalized()
		st.set_normal(edge_n)
		st.set_color(SLASH_EDGE_COLOR)
		st.add_vertex(a_top)
		st.set_normal(edge_n)
		st.set_color(SLASH_EDGE_COLOR)
		st.add_vertex(b_top)
		st.set_normal(edge_n)
		st.set_color(SLASH_CORE_COLOR)
		st.add_vertex(b_bot)

		st.set_normal(edge_n)
		st.set_color(SLASH_EDGE_COLOR)
		st.add_vertex(a_top)
		st.set_normal(edge_n)
		st.set_color(SLASH_CORE_COLOR)
		st.add_vertex(b_bot)
		st.set_normal(edge_n)
		st.set_color(SLASH_CORE_COLOR)
		st.add_vertex(a_bot)

	return st.commit()


func _build_kill_aura() -> void:
	# Draw call 1: Unshaded 128x128 nearest-neighbor pixelated icy-blue double ring quad (clear center).
	_aura_tex = KillAura.build_pixel_ring_texture()

	_aura_mat = StandardMaterial3D.new()
	_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_aura_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_aura_mat.albedo_texture = _aura_tex
	_aura_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	_aura_mat.roughness = 1.0
	_aura_mat.metallic = 0.0

	_aura_mesh = MeshInstance3D.new()
	_aura_mesh.name = "KillAuraCircle"
	_aura_mesh.mesh = KillAura.build_circle_quad_mesh()
	_aura_mesh.material_override = _aura_mat
	_aura_mesh.top_level = true
	_aura_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_aura_mesh.visible = kill_aura_level > 0
	_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura_mesh)

	# Draw call 2: Lightweight short flared wispy icy-blue energy rim along the outer perimeter (~0.35m).
	_aura_rim_mat = KillAura.build_wispy_rim_material()
	_aura_rim_mesh = MeshInstance3D.new()
	_aura_rim_mesh.name = "KillAuraWispyRim"
	_aura_rim_mesh.mesh = KillAura.build_wispy_rim_mesh()
	_aura_rim_mesh.material_override = _aura_rim_mat
	_aura_rim_mesh.top_level = true
	_aura_rim_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_aura_rim_mesh.visible = kill_aura_level > 0
	_aura_rim_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura_rim_mesh)


func get_kill_aura_texture() -> ImageTexture:
	return _aura_tex


func get_kill_aura_material() -> StandardMaterial3D:
	return _aura_mat


func get_kill_aura_rim_material() -> ShaderMaterial:
	return _aura_rim_mat


func get_kill_aura_mesh() -> MeshInstance3D:
	return _aura_mesh


func get_kill_aura_rim_mesh() -> MeshInstance3D:
	return _aura_rim_mesh


func get_kill_aura_smoothed_normal() -> Vector3:
	return _aura_smoothed_normal


func get_kill_aura_radius() -> float:
	return _aura_radius


func get_kill_aura_damage() -> float:
	return _aura_damage


func get_kill_aura_pulse_interval() -> float:
	return _aura_pulse_interval


func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(a)

	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(b)

	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(c)


func _build_slam_ring() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Unit outer-radius (1.0) flat glowing annulus ring in XZ plane.
	var segments: int = 32
	var inner_r: float = 0.72
	var outer_r: float = 1.0
	var up := Vector3.UP

	for i: int in range(segments):
		var a0: float = (float(i) / float(segments)) * TAU
		var a1: float = (float(i + 1) / float(segments)) * TAU
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)

		var i0 := Vector3(c0 * inner_r, 0.0, s0 * inner_r)
		var o0 := Vector3(c0 * outer_r, 0.0, s0 * outer_r)
		var o1 := Vector3(c1 * outer_r, 0.0, s1 * outer_r)
		var i1 := Vector3(c1 * inner_r, 0.0, s1 * inner_r)

		st.set_normal(up)
		st.add_vertex(i0)
		st.set_normal(up)
		st.add_vertex(o0)
		st.set_normal(up)
		st.add_vertex(o1)

		st.set_normal(up)
		st.add_vertex(i0)
		st.set_normal(up)
		st.add_vertex(o1)
		st.set_normal(up)
		st.add_vertex(i1)

	_slam_ring_mat = StandardMaterial3D.new()
	_slam_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_slam_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slam_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_slam_ring_mat.albedo_color = Color(SLAM_COLOR.r, SLAM_COLOR.g, SLAM_COLOR.b, 0.85)
	_slam_ring_mat.roughness = 1.0
	_slam_ring_mat.metallic = 0.0

	_slam_ring_mesh = MeshInstance3D.new()
	_slam_ring_mesh.name = "JumpSlamRing"
	_slam_ring_mesh.mesh = st.commit()
	_slam_ring_mesh.material_override = _slam_ring_mat
	_slam_ring_mesh.top_level = true
	_slam_ring_mesh.visible = false
	_slam_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slam_ring_mesh)


func _sync_multimesh_counts() -> void:
	if _bolt_mm != null:
		_bolt_mm.visible_instance_count = proj_active_count
	if _spark_mm != null:
		_spark_mm.visible_instance_count = spark_active_count
	if _aura_mesh != null:
		_aura_mesh.visible = kill_aura_level > 0
	if _aura_rim_mesh != null:
		_aura_rim_mesh.visible = kill_aura_level > 0


func prepare_warmup(front_pos: Vector3) -> void:
	var tiny := Basis.IDENTITY.scaled(Vector3.ONE * 0.002)
	var xf := Transform3D(tiny, front_pos)
	if _bolt_mm != null:
		_bolt_mm.set_instance_transform(0, xf)
		_bolt_mm.visible_instance_count = maxi(proj_active_count, 1)
	if _spark_mm != null:
		_spark_mm.set_instance_transform(0, xf)
		_spark_mm.set_instance_color(0, HIT_SPARK_COLOR)
		_spark_mm.visible_instance_count = maxi(spark_active_count, 1)
	if _aura_mesh != null:
		_aura_mesh.global_transform = xf
		_aura_mesh.visible = true
	if _aura_rim_mesh != null:
		_aura_rim_mesh.global_transform = xf
		_aura_rim_mesh.visible = true
	if _slam_ring_mesh != null:
		_slam_ring_mesh.global_transform = xf
		_slam_ring_mesh.visible = true


func finish_warmup() -> void:
	_sync_multimesh_counts()
	if _slam_ring_mesh != null and _slam_ring_timer <= 0.0:
		_slam_ring_mesh.visible = false


func reset_pool() -> void:
	proj_active_count = 0
	spark_active_count = 0
	fire_cooldown = 0.0
	_aura_angle = 0.0
	_aura_pulse_timer = 0.0
	_aura_pulse_flash = 0.0
	_aura_smoothed_normal = Vector3.UP
	_slam_timer = 0.0
	_slam_land_cooldown = 0.0
	_slam_ring_timer = 0.0
	_slam_ring_pending = false
	shrine_attack_speed_mult = 1.0
	shrine_damage_mult = 1.0
	if _aura_mesh != null:
		_aura_mesh.visible = false
	if _aura_rim_mesh != null:
		_aura_rim_mesh.visible = false
	if _slam_ring_mesh != null:
		_slam_ring_mesh.visible = false
	apply_upgrades(UpgradeConfig.default_levels())
	_sync_multimesh_counts()


func spawn_bolt(start_x: float, start_z: float, dir_x: float, dir_z: float) -> int:
	if proj_active_count >= CombatConfig.MAX_PROJECTILES:
		return -1
	var len_sq: float = dir_x * dir_x + dir_z * dir_z
	if len_sq < 0.0001:
		return -1
	var inv_len: float = 1.0 / sqrt(len_sq)
	var idx: int = proj_active_count
	proj_active_count += 1
	var max_l: float = (_bolt_range / _bolt_speed) * 1.08
	proj_x[idx] = start_x
	proj_z[idx] = start_z
	proj_vx[idx] = dir_x * inv_len * _bolt_speed
	proj_vz[idx] = dir_z * inv_len * _bolt_speed
	proj_life[idx] = max_l
	proj_max_life[idx] = max_l
	proj_pierce_left[idx] = clampi(_bolt_pierce, 1, MAX_PIERCE_TRACK)
	proj_hit_count[idx] = 0
	return idx


func _spawn_sparks(wx: float, wy: float, wz: float, count: int, is_kill: bool, style: int = 0) -> void:
	var can_spawn: int = mini(count, CombatConfig.MAX_SPARKS - spark_active_count)
	for i: int in range(can_spawn):
		var idx: int = spark_active_count
		spark_active_count += 1
		var angle: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(4.5, 10.5) if is_kill else _rng.randf_range(3.0, 7.0)
		spark_x[idx] = wx
		spark_y[idx] = wy
		spark_z[idx] = wz
		spark_vx[idx] = cos(angle) * spd
		spark_vy[idx] = _rng.randf_range(4.0, 9.0) if is_kill else _rng.randf_range(2.5, 6.0)
		spark_vz[idx] = sin(angle) * spd
		spark_life[idx] = SPARK_MAX_LIFE
		spark_is_kill[idx] = 1 if is_kill else 0
		spark_style[idx] = 1 if is_kill else style


func _swap_pop_bolt(idx: int) -> void:
	proj_active_count -= 1
	var last: int = proj_active_count
	if idx < last:
		proj_x[idx] = proj_x[last]
		proj_z[idx] = proj_z[last]
		proj_vx[idx] = proj_vx[last]
		proj_vz[idx] = proj_vz[last]
		proj_life[idx] = proj_life[last]
		proj_max_life[idx] = proj_max_life[last]
		proj_pierce_left[idx] = proj_pierce_left[last]
		var last_hc: int = proj_hit_count[last]
		proj_hit_count[idx] = last_hc
		var dst_base: int = idx * MAX_PIERCE_TRACK
		var src_base: int = last * MAX_PIERCE_TRACK
		for k: int in range(last_hc):
			proj_hit_ids[dst_base + k] = proj_hit_ids[src_base + k]


func _bolt_has_hit_uid(bolt_idx: int, uid: int) -> bool:
	var count: int = proj_hit_count[bolt_idx]
	var base: int = bolt_idx * MAX_PIERCE_TRACK
	for k: int in range(count):
		if proj_hit_ids[base + k] == uid:
			return true
	return false


func _bolt_record_hit_uid(bolt_idx: int, uid: int) -> void:
	var count: int = proj_hit_count[bolt_idx]
	if count >= MAX_PIERCE_TRACK:
		return
	proj_hit_ids[bolt_idx * MAX_PIERCE_TRACK + count] = uid
	proj_hit_count[bolt_idx] = count + 1


func _swap_pop_spark(idx: int) -> void:
	spark_active_count -= 1
	var last: int = spark_active_count
	if idx < last:
		spark_x[idx] = spark_x[last]
		spark_y[idx] = spark_y[last]
		spark_z[idx] = spark_z[last]
		spark_vx[idx] = spark_vx[last]
		spark_vy[idx] = spark_vy[last]
		spark_vz[idx] = spark_vz[last]
		spark_life[idx] = spark_life[last]
		spark_is_kill[idx] = spark_is_kill[last]
		spark_style[idx] = spark_style[last]


func _sort_indices_desc(arr: Array[int]) -> void:
	# Insertion sort descending (tiny arrays, zero allocations).
	for i: int in range(1, arr.size()):
		var key: int = arr[i]
		var j: int = i - 1
		while j >= 0 and arr[j] < key:
			arr[j + 1] = arr[j]
			j -= 1
		arr[j + 1] = key


func step_combat(
	dt: float,
	player_pos: Vector3,
	enemy_pool: EnemyPool,
	fallback_dir: Vector3 = Vector3.FORWARD,
	is_grounded: bool = true,
	floor_normal: Vector3 = Vector3.UP,
	sync_aura_visual: bool = true,
	boss_controller: ElderBarkBoss = null
) -> void:
	if enemy_pool == null:
		return

	_step_bonk_bolts(dt, player_pos, enemy_pool, fallback_dir, boss_controller)
	_step_kill_aura(dt, player_pos, enemy_pool, is_grounded, floor_normal, sync_aura_visual, boss_controller)
	_step_jump_slam(dt, player_pos, enemy_pool, boss_controller)
	_step_sparks(dt)
	_sync_multimesh_counts()


func _step_bonk_bolts(
	dt: float,
	player_pos: Vector3,
	enemy_pool: EnemyPool,
	fallback_dir: Vector3,
	boss_controller: ElderBarkBoss = null
) -> void:
	var has_boss: bool = boss_controller != null and boss_controller.is_any_alive()
	var boss_info: Dictionary = boss_controller.get_hud_info() if has_boss else {}
	var boss_pos: Vector3 = boss_info.get("pos", Vector3.ZERO) as Vector3 if has_boss else Vector3.ZERO

	fire_cooldown = maxf(fire_cooldown - dt, 0.0)
	if fire_cooldown <= 0.0:
		var fire_dir_x: float = fallback_dir.x
		var fire_dir_z: float = fallback_dir.z
		var best_dist_sq: float = INF
		var has_target: bool = false
		if enemy_pool.active_count > 0:
			var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
			var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
			var cam_fwd_xz := Vector3(fallback_dir.x, 0.0, fallback_dir.z)
			if cam != null:
				var cf: Vector3 = -cam.global_transform.basis.z
				cam_fwd_xz = Vector3(cf.x, 0.0, cf.z)
			var target_idx: int = -1
			if _vertical_targeter != null:
				target_idx = _vertical_targeter.find_target(player_pos, cam_fwd_xz, _bolt_range, enemy_pool, space, true)
			else:
				target_idx = enemy_pool.spatial_grid.find_nearest(player_pos.x, player_pos.z, _bolt_range)
			if target_idx >= 0 and target_idx < enemy_pool.active_count:
				fire_dir_x = enemy_pool.pos_x[target_idx] - player_pos.x
				fire_dir_z = enemy_pool.pos_z[target_idx] - player_pos.z
				best_dist_sq = fire_dir_x * fire_dir_x + fire_dir_z * fire_dir_z
				has_target = true
		if has_boss:
			var bdx: float = boss_pos.x - player_pos.x
			var bdz: float = boss_pos.z - player_pos.z
			var b_dsq: float = bdx * bdx + bdz * bdz
			var b_range: float = _bolt_range + ElderBarkBoss.HIT_RADIUS
			if b_dsq <= (b_range * b_range) and ((not has_target) or b_dsq < best_dist_sq):
				fire_dir_x = bdx
				fire_dir_z = bdz
		if (fire_dir_x * fire_dir_x + fire_dir_z * fire_dir_z) < 0.0001:
			fire_dir_x = 0.0
			fire_dir_z = -1.0

		var base_angle: float = atan2(fire_dir_z, fire_dir_x)
		var spawned_any: bool = false
		var half_span: float = float(_bolt_count - 1) * 0.5
		for b: int in range(_bolt_count):
			var offset_ang: float = (float(b) - half_span) * _bolt_spread_rad
			var ang: float = base_angle + offset_ang
			if spawn_bolt(player_pos.x, player_pos.z, cos(ang), sin(ang)) != -1:
				spawned_any = true
		if spawned_any:
			fire_cooldown = _fire_interval
			attack_fired.emit()

	var hit_radius: float = _bolt_radius * _bolt_arc_scale + _enemy_radius
	var max_r: float = TerrainMath.ARENA_RADIUS + 4.0
	var max_r_sq: float = max_r * max_r
	var dmg_int: int = int(round(_bolt_damage))
	var bolt_r: float = _bolt_radius * _bolt_arc_scale
	const BOSS_BOLT_HIT_UID: int = -999

	var i: int = proj_active_count - 1
	while i >= 0:
		var px: float = proj_x[i] + proj_vx[i] * dt
		var pz: float = proj_z[i] + proj_vz[i] * dt
		var life: float = proj_life[i] - dt

		if life <= 0.0 or (px * px + pz * pz) > max_r_sq:
			_swap_pop_bolt(i)
			i -= 1
			continue

		proj_x[i] = px
		proj_z[i] = pz
		proj_life[i] = life

		var consumed: bool = false
		if enemy_pool.active_count > 0 and proj_pierce_left[i] > 0:
			enemy_pool.spatial_grid.query_neighbors(px, pz, maxf(hit_radius, bolt_r + 1.45), _neighbor_buf)
			_hit_idx_buf.clear()
			for e_idx: int in _neighbor_buf:
				if e_idx < 0 or e_idx >= enemy_pool.active_count:
					continue
				var uid: int = enemy_pool.enemy_uid[e_idx]
				if _bolt_has_hit_uid(i, uid):
					continue
				var edx: float = enemy_pool.pos_x[e_idx] - px
				var edz: float = enemy_pool.pos_z[e_idx] - pz
				var eff_r: float = bolt_r + maxf(_enemy_radius, EnemyPool._arch_radius(enemy_pool.e_arch[e_idx]))
				if (edx * edx + edz * edz) <= (eff_r * eff_r):
					_hit_idx_buf.append(e_idx)

			if not _hit_idx_buf.is_empty():
				# Sort descending so swap-and-pop removals never invalidate earlier indices.
				_sort_indices_desc(_hit_idx_buf)
				for hit_idx: int in _hit_idx_buf:
					if proj_pierce_left[i] <= 0:
						consumed = true
						break
					if hit_idx >= enemy_pool.active_count:
						continue
					var uid: int = enemy_pool.enemy_uid[hit_idx]
					if _bolt_has_hit_uid(i, uid):
						continue
					_bolt_record_hit_uid(i, uid)
					proj_pierce_left[i] -= 1
					var ex: float = enemy_pool.pos_x[hit_idx]
					var ez: float = enemy_pool.pos_z[hit_idx]
					var hit_y: float = TerrainMath.get_height(ex, ez) + BOLT_HEIGHT_OFFSET
					var killed: bool = enemy_pool.damage_enemy(
						hit_idx,
						_bolt_damage,
						proj_vx[i],
						proj_vz[i],
						_bolt_knockback
					)
					var spark_count: int = _rng.randi_range(7, 9) if killed else _rng.randi_range(3, 5)
					_spawn_sparks(ex, hit_y, ez, spark_count, killed)
					var hit_pos := Vector3(ex, hit_y, ez)
					enemy_hit.emit(hit_pos, dmg_int, killed or bonk_bolt_level >= 4)
					if killed:
						enemy_killed.emit(hit_pos)
					if proj_pierce_left[i] <= 0:
						consumed = true
						break

		if (not consumed) and has_boss and proj_pierce_left[i] > 0 and not _bolt_has_hit_uid(i, BOSS_BOLT_HIT_UID):
			var bpy_hit: float = TerrainMath.get_height(px, pz) + BOLT_HEIGHT_OFFSET
			var b_res: Dictionary = boss_controller.damage_boss_in_sphere(
				Vector3(px, bpy_hit, pz),
				bolt_r,
				_bolt_damage,
				Vector3(proj_vx[i], 0.0, proj_vz[i]),
				_bolt_knockback,
				false
			)
			var b_hits: int = int(b_res.get("hits", 0))
			if b_hits > 0:
				_bolt_record_hit_uid(i, BOSS_BOLT_HIT_UID)
				proj_pierce_left[i] -= 1
				var b_hit_pos: Vector3 = b_res.get("hit_pos", Vector3(px, bpy_hit, pz)) as Vector3
				var b_killed: bool = int(b_res.get("kills", 0)) > 0
				_spawn_sparks(b_hit_pos.x, b_hit_pos.y, b_hit_pos.z, 8 if b_killed else 4, b_killed)
				enemy_hit.emit(b_hit_pos, dmg_int, b_killed or bonk_bolt_level >= 4)
				has_boss = boss_controller.is_any_alive()
				if proj_pierce_left[i] <= 0:
					consumed = true

		if consumed:
			_swap_pop_bolt(i)

		i -= 1

	if _bolt_mm != null:
		for bi: int in range(proj_active_count):
			var bpx: float = proj_x[bi]
			var bpz: float = proj_z[bi]
			var bpy: float = TerrainMath.get_height(bpx, bpz) + BOLT_HEIGHT_OFFSET
			var age_t: float = 1.0 - clampf(proj_life[bi] / maxf(proj_max_life[bi], 0.01), 0.0, 1.0)
			# Sweeping crescent expands slightly outward then tapers cleanly at the tail of its travel.
			var expand: float = lerpf(0.86, 1.28, age_t) * _bolt_arc_scale
			var taper: float = 1.0 if age_t < 0.78 else lerpf(1.0, 0.25, (age_t - 0.78) / 0.22)
			var sx: float = expand * taper
			var sy: float = _bolt_arc_scale * lerpf(1.05, 0.65, age_t)
			var sz: float = _bolt_arc_scale * taper
			var yaw: float = atan2(-proj_vx[bi], -proj_vz[bi])
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sx, sy, sz))
			_bolt_mm.set_instance_transform(bi, Transform3D(basis, Vector3(bpx, bpy, bpz)))


func _build_normal_basis(normal: Vector3) -> Basis:
	var up_n: Vector3 = normal.normalized()
	if up_n.length_squared() < 0.001:
		up_n = Vector3.UP
	var x_axis: Vector3 = up_n.cross(Vector3.BACK)
	if x_axis.length_squared() < 0.001:
		x_axis = Vector3.RIGHT
	else:
		x_axis = x_axis.normalized()
	var z_axis: Vector3 = x_axis.cross(up_n).normalized()
	return Basis(x_axis, up_n, z_axis)


func sync_kill_aura_visual(
	player_pos: Vector3,
	is_grounded: bool,
	delta: float,
	floor_normal_override: Vector3 = Vector3.ZERO
) -> void:
	if kill_aura_level <= 0:
		if _aura_mesh != null:
			_aura_mesh.visible = false
		if _aura_rim_mesh != null:
			_aura_rim_mesh.visible = false
		return

	var ground_y: float = TerrainMath.get_height(player_pos.x, player_pos.z)
	var near_ground: bool = is_grounded or (player_pos.y - ground_y) <= KILL_AURA_GROUND_SNAP_DIST
	var target_up: Vector3 = Vector3.UP
	if near_ground:
		if floor_normal_override.length_squared() > 0.01:
			target_up = floor_normal_override.normalized()
		else:
			target_up = TerrainMath.get_normal(player_pos.x, player_pos.z)
		if target_up.y < 0.25 or target_up.length_squared() < 0.01:
			target_up = Vector3.UP
		else:
			target_up = target_up.normalized()

	var n_weight: float = 1.0 - exp(-KILL_AURA_NORMAL_LERP_SPEED * maxf(delta, 0.0))
	_aura_smoothed_normal = _aura_smoothed_normal.slerp(target_up, n_weight).normalized()

	var center_pos := Vector3(player_pos.x, player_pos.y + KILL_AURA_HEIGHT_OFFSET, player_pos.z)
	var pulse_t: float = clampf(_aura_pulse_flash / KILL_AURA_PULSE_FLASH_TIME, 0.0, 1.0)
	var pulse_scale: float = 1.0 + 0.06 * sin(pulse_t * PI)
	var cur_radius: float = _aura_radius * pulse_scale

	var align_basis: Basis = _build_normal_basis(_aura_smoothed_normal)
	# Negative angle around local +Y rotates clockwise when viewed from above.
	var circle_basis: Basis = (align_basis * Basis(Vector3.UP, -_aura_angle)).scaled_local(
		Vector3(cur_radius, 1.0, cur_radius)
	)
	var rim_basis: Basis = (align_basis * Basis(Vector3.UP, _aura_angle * 0.45)).scaled_local(
		Vector3(cur_radius, 1.0 + 0.08 * pulse_t, cur_radius)
	)

	if _aura_mesh != null:
		_aura_mesh.visible = true
		_aura_mesh.global_transform = Transform3D(circle_basis, center_pos)
	if _aura_mat != null:
		# Clean alpha blending without over-1.0 RGB blowout so #5EB5FF stays distinctly icy-blue.
		var alpha: float = lerpf(0.88, 1.0, pulse_t)
		_aura_mat.albedo_color = Color(lerpf(0.96, 1.0, pulse_t), lerpf(0.98, 1.0, pulse_t), 1.0, alpha)

	if _aura_rim_mesh != null:
		_aura_rim_mesh.visible = true
		_aura_rim_mesh.global_transform = Transform3D(rim_basis, center_pos)
	if _aura_rim_mat != null:
		_aura_rim_mat.set_shader_parameter("pulse_boost", pulse_t)


func _step_kill_aura(
	dt: float,
	player_pos: Vector3,
	enemy_pool: EnemyPool,
	_is_grounded: bool = true,
	_floor_normal: Vector3 = Vector3.UP,
	_sync_visual: bool = false,
	boss_controller: ElderBarkBoss = null
) -> void:
	if kill_aura_level <= 0:
		return

	# Advance smooth rotation of the pixelated double ring (and its 3-gap dashed inner ring).
	_aura_angle = fmod(_aura_angle + KILL_AURA_ROT_SPEED * dt, TAU)
	if _aura_pulse_flash > 0.0:
		_aura_pulse_flash = maxf(_aura_pulse_flash - dt, 0.0)

	# Pulse damage tick. Visual transforms are synced exclusively in _process().
	_aura_pulse_timer -= dt
	if _aura_pulse_timer <= 0.0:
		_aura_pulse_timer += _aura_pulse_interval
		if _aura_pulse_timer < 0.0:
			_aura_pulse_timer = _aura_pulse_interval
		_aura_pulse_flash = KILL_AURA_PULSE_FLASH_TIME
		_execute_kill_aura_pulse(player_pos, enemy_pool, boss_controller)


func _execute_kill_aura_pulse(
	player_pos: Vector3,
	enemy_pool: EnemyPool,
	boss_controller: ElderBarkBoss = null
) -> void:
	var has_boss: bool = boss_controller != null and boss_controller.is_any_alive()
	var dmg_int: int = int(round(_aura_damage))

	if enemy_pool != null and enemy_pool.active_count > 0:
		var hit_r: float = _aura_radius + _enemy_radius
		enemy_pool.spatial_grid.query_neighbors(player_pos.x, player_pos.z, maxf(hit_r, _aura_radius + 1.45), _neighbor_buf)
		_hit_idx_buf.clear()
		for e_idx: int in _neighbor_buf:
			if e_idx < 0 or e_idx >= enemy_pool.active_count:
				continue
			var edx: float = enemy_pool.pos_x[e_idx] - player_pos.x
			var edz: float = enemy_pool.pos_z[e_idx] - player_pos.z
			var eff_r: float = _aura_radius + maxf(_enemy_radius, EnemyPool._arch_radius(enemy_pool.e_arch[e_idx]))
			if (edx * edx + edz * edz) > (eff_r * eff_r):
				continue
			# Generous vertical tolerance so Kill Aura hits enemies reliably on sloped rolling hills.
			if absf(enemy_pool.pos_y[e_idx] - player_pos.y) > KILL_AURA_VERTICAL_TOLERANCE:
				continue
			_hit_idx_buf.append(e_idx)

		if not _hit_idx_buf.is_empty():
			# Sort descending so swap-and-pop removals never invalidate earlier indices.
			_sort_indices_desc(_hit_idx_buf)
			for hit_idx: int in _hit_idx_buf:
				if hit_idx >= enemy_pool.active_count:
					continue
				var ex: float = enemy_pool.pos_x[hit_idx]
				var ez: float = enemy_pool.pos_z[hit_idx]
				var ey: float = enemy_pool.pos_y[hit_idx] + BOLT_HEIGHT_OFFSET
				var kb_dx: float = ex - player_pos.x
				var kb_dz: float = ez - player_pos.z
				if kb_dx * kb_dx + kb_dz * kb_dz < 0.0001:
					kb_dx = 1.0
				var killed: bool = enemy_pool.damage_enemy(hit_idx, _aura_damage, kb_dx, kb_dz, _aura_knockback)
				_spawn_sparks(ex, ey, ez, 6 if killed else 3, killed, 2)
				var hit_pos := Vector3(ex, ey, ez)
				enemy_hit.emit(hit_pos, dmg_int, killed)
				if killed:
					enemy_killed.emit(hit_pos)

	if has_boss:
		var b_info: Dictionary = boss_controller.get_hud_info()
		var b_pos: Vector3 = b_info.get("pos", player_pos) as Vector3
		var kb_dir := Vector3(b_pos.x - player_pos.x, 0.0, b_pos.z - player_pos.z)
		var b_res: Dictionary = boss_controller.damage_boss_in_sphere(
			player_pos,
			_aura_radius,
			_aura_damage,
			kb_dir,
			_aura_knockback,
			false
		)
		if int(b_res.get("hits", 0)) > 0:
			var b_hit_pos: Vector3 = b_res.get("hit_pos", b_pos) as Vector3
			var b_killed: bool = int(b_res.get("kills", 0)) > 0
			_spawn_sparks(b_hit_pos.x, b_hit_pos.y, b_hit_pos.z, 6 if b_killed else 3, b_killed, 2)
			enemy_hit.emit(b_hit_pos, dmg_int, b_killed)


func _step_jump_slam(
	dt: float,
	player_pos: Vector3,
	enemy_pool: EnemyPool,
	boss_controller: ElderBarkBoss = null
) -> void:
	if _slam_land_cooldown > 0.0:
		_slam_land_cooldown = maxf(_slam_land_cooldown - dt, 0.0)

	if _slam_ring_pending:
		_slam_ring_pending = false
		_execute_slam(_slam_pending_pos, _slam_pending_is_landing, enemy_pool, boss_controller)

	if jump_slam_level > 0:
		_slam_timer -= dt
		if _slam_timer <= 0.0:
			_slam_timer = _slam_interval
			_execute_slam(player_pos, false, enemy_pool, boss_controller)

	if _slam_ring_timer > 0.0 and _slam_ring_mesh != null:
		_slam_ring_timer = maxf(_slam_ring_timer - dt, 0.0)
		var progress: float = 1.0 - (_slam_ring_timer / SLAM_RING_DURATION)
		var eased: float = 1.0 - pow(1.0 - progress, 2.2)
		var cur_r: float = lerpf(0.8, _slam_ring_max_radius, eased)
		var alpha: float = (1.0 - progress) * 0.96
		var flash_boost: float = lerpf(1.38, 1.0, minf(progress * 2.5, 1.0))
		var base_col: Color = SLAM_LAND_COLOR if _slam_ring_is_landing else SLAM_COLOR
		_slam_ring_mat.albedo_color = Color(base_col.r * flash_boost, base_col.g * flash_boost, base_col.b * flash_boost, alpha)

		var ground_y: float = TerrainMath.get_height(_slam_ring_origin.x, _slam_ring_origin.z)
		var normal: Vector3 = TerrainMath.get_normal(_slam_ring_origin.x, _slam_ring_origin.z)
		var z_axis: Vector3 = Vector3.RIGHT.cross(normal).normalized()
		if z_axis.length_squared() < 0.001:
			z_axis = Vector3.BACK
		var x_axis: Vector3 = normal.cross(z_axis).normalized()
		var basis := Basis(x_axis, normal, z_axis).scaled(Vector3(cur_r, 1.0, cur_r))
		_slam_ring_mesh.global_transform = Transform3D(basis, Vector3(_slam_ring_origin.x, ground_y + SLAM_RING_HEIGHT_OFFSET, _slam_ring_origin.z))
		_slam_ring_mesh.visible = _slam_ring_timer > 0.0


func _execute_slam(
	origin: Vector3,
	is_landing_bonus: bool,
	enemy_pool: EnemyPool,
	boss_controller: ElderBarkBoss = null
) -> void:
	var radius: float = _slam_radius * (UpgradeConfig.JUMP_SLAM_LAND_RADIUS_MULT if is_landing_bonus else 1.0)
	var dmg: float = _slam_damage * (UpgradeConfig.JUMP_SLAM_LAND_DAMAGE_MULT if is_landing_bonus else 1.0)
	var kb: float = _slam_knockback * (1.2 if is_landing_bonus else 1.0)
	var dmg_int: int = int(round(dmg))

	_slam_ring_origin = origin
	_slam_ring_max_radius = radius
	_slam_ring_is_landing = is_landing_bonus
	_slam_ring_timer = SLAM_RING_DURATION
	if _slam_ring_mesh != null:
		_slam_ring_mesh.visible = true

	var ground_y: float = TerrainMath.get_height(origin.x, origin.z)
	jump_slam_triggered.emit(Vector3(origin.x, ground_y, origin.z), is_landing_bonus)

	if enemy_pool.active_count > 0:
		var query_r: float = radius + _enemy_radius
		enemy_pool.spatial_grid.query_neighbors(origin.x, origin.z, maxf(query_r, radius + 1.45), _neighbor_buf)
		_hit_idx_buf.clear()
		for e_idx: int in _neighbor_buf:
			if e_idx < 0 or e_idx >= enemy_pool.active_count:
				continue
			var dx: float = enemy_pool.pos_x[e_idx] - origin.x
			var dz: float = enemy_pool.pos_z[e_idx] - origin.z
			var eff_r: float = radius + maxf(_enemy_radius, EnemyPool._arch_radius(enemy_pool.e_arch[e_idx]))
			if (dx * dx + dz * dz) <= (eff_r * eff_r):
				_hit_idx_buf.append(e_idx)

		if not _hit_idx_buf.is_empty():
			_sort_indices_desc(_hit_idx_buf)
			for hit_idx: int in _hit_idx_buf:
				if hit_idx >= enemy_pool.active_count:
					continue
				var ex: float = enemy_pool.pos_x[hit_idx]
				var ez: float = enemy_pool.pos_z[hit_idx]
				var ey: float = TerrainMath.get_height(ex, ez) + BOLT_HEIGHT_OFFSET
				var dx: float = ex - origin.x
				var dz: float = ez - origin.z
				if dx * dx + dz * dz < 0.0001:
					dx = 1.0
				var killed: bool = enemy_pool.damage_enemy(hit_idx, dmg, dx, dz, kb)
				_spawn_sparks(ex, ey, ez, 7 if killed else 3, killed)
				var hit_pos := Vector3(ex, ey, ez)
				enemy_hit.emit(hit_pos, dmg_int, true)
				if killed:
					enemy_killed.emit(hit_pos)

	if boss_controller != null and boss_controller.is_any_alive():
		var b_info: Dictionary = boss_controller.get_hud_info()
		var b_pos: Vector3 = b_info.get("pos", origin) as Vector3
		var kb_dir := Vector3(b_pos.x - origin.x, 0.0, b_pos.z - origin.z)
		var b_res: Dictionary = boss_controller.damage_boss_in_sphere(
			Vector3(origin.x, ground_y, origin.z),
			radius,
			dmg,
			kb_dir,
			kb,
			false
		)
		if int(b_res.get("hits", 0)) > 0:
			var b_hit_pos: Vector3 = b_res.get("hit_pos", b_pos) as Vector3
			var b_killed: bool = int(b_res.get("kills", 0)) > 0
			_spawn_sparks(b_hit_pos.x, b_hit_pos.y, b_hit_pos.z, 7 if b_killed else 4, b_killed)
			enemy_hit.emit(b_hit_pos, dmg_int, true)


func _step_sparks(dt: float) -> void:
	var s: int = spark_active_count - 1
	while s >= 0:
		var s_life: float = spark_life[s] - dt
		if s_life <= 0.0:
			_swap_pop_spark(s)
			s -= 1
			continue

		var svy: float = spark_vy[s] + SPARK_GRAVITY * dt
		spark_x[s] += spark_vx[s] * dt
		spark_y[s] += svy * dt
		spark_z[s] += spark_vz[s] * dt
		spark_vy[s] = svy
		spark_life[s] = s_life
		s -= 1

	if _spark_mm != null:
		for si: int in range(spark_active_count):
			var t: float = clampf(spark_life[si] / SPARK_MAX_LIFE, 0.0, 1.0)
			var scale_val: float = t * (1.25 if spark_is_kill[si] == 1 else 0.9)
			var rot_angle: float = (1.0 - t) * 5.0
			var s_basis := Basis.from_euler(Vector3(rot_angle, rot_angle * 1.3, 0.0)).scaled(
				Vector3(scale_val, scale_val, scale_val)
			)
			_spark_mm.set_instance_transform(si, Transform3D(s_basis, Vector3(spark_x[si], spark_y[si], spark_z[si])))
			if spark_is_kill[si] == 1:
				_spark_mm.set_instance_color(si, KILL_SPARK_COLOR if (si & 1) == 0 else KILL_SPARK_ALT_COLOR)
			elif spark_style[si] == 2:
				var mod3: int = si % 3
				if mod3 == 0:
					_spark_mm.set_instance_color(si, AURA_ICY_COLOR)
				elif mod3 == 1:
					_spark_mm.set_instance_color(si, AURA_WISPY_COLOR)
				else:
					_spark_mm.set_instance_color(si, AURA_HIGHLIGHT_COLOR)
			else:
				_spark_mm.set_instance_color(si, HIT_SPARK_COLOR)
