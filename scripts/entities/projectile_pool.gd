class_name ProjectilePool
extends Node3D

signal enemy_hit(world_pos: Vector3)
signal enemy_killed(world_pos: Vector3)

const BOLT_HEIGHT_OFFSET: float = 0.9
const SPARK_MAX_LIFE: float = 0.25
const SPARK_GRAVITY: float = -18.0

const HIT_SPARK_COLOR := Color(0.45, 0.96, 1.0)
const KILL_SPARK_COLOR := Color(1.0, 0.80, 0.22)
const KILL_SPARK_ALT_COLOR := Color(1.0, 0.44, 0.18)

# Pre-allocated packed arrays for Bonk Bolts.
var proj_x: PackedFloat32Array = PackedFloat32Array()
var proj_z: PackedFloat32Array = PackedFloat32Array()
var proj_vx: PackedFloat32Array = PackedFloat32Array()
var proj_vz: PackedFloat32Array = PackedFloat32Array()
var proj_life: PackedFloat32Array = PackedFloat32Array()
var proj_active_count: int = 0

# Pre-allocated packed arrays for hit/kill sparks.
var spark_x: PackedFloat32Array = PackedFloat32Array()
var spark_y: PackedFloat32Array = PackedFloat32Array()
var spark_z: PackedFloat32Array = PackedFloat32Array()
var spark_vx: PackedFloat32Array = PackedFloat32Array()
var spark_vy: PackedFloat32Array = PackedFloat32Array()
var spark_vz: PackedFloat32Array = PackedFloat32Array()
var spark_life: PackedFloat32Array = PackedFloat32Array()
var spark_is_kill: PackedByteArray = PackedByteArray()
var spark_active_count: int = 0

var fire_cooldown: float = 0.0

var _bolt_mmi: MultiMeshInstance3D
var _bolt_mm: MultiMesh
var _spark_mmi: MultiMeshInstance3D
var _spark_mm: MultiMesh

var _neighbor_buf: Array[int] = []
var _rng := RandomNumberGenerator.new()

var _fire_interval: float = float(CombatConfig.BONK_BOLT["fire_interval"])
var _bolt_range: float = float(CombatConfig.BONK_BOLT["range"])
var _bolt_speed: float = float(CombatConfig.BONK_BOLT["projectile_speed"])
var _bolt_damage: float = float(CombatConfig.BONK_BOLT["damage"])
var _bolt_knockback: float = float(CombatConfig.BONK_BOLT["knockback"])
var _bolt_radius: float = float(CombatConfig.BONK_BOLT["projectile_radius"])
var _enemy_radius: float = float(CombatConfig.ENEMY_DEFAULTS["radius"])


func _init() -> void:
	_allocate()


func _ready() -> void:
	_rng.seed = 445566
	_build_multimeshes()
	_sync_multimesh_counts()


func _allocate() -> void:
	var p_cap: int = CombatConfig.MAX_PROJECTILES
	proj_x.resize(p_cap)
	proj_z.resize(p_cap)
	proj_vx.resize(p_cap)
	proj_vz.resize(p_cap)
	proj_life.resize(p_cap)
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
	spark_active_count = 0


func _build_multimeshes() -> void:
	var arena_aabb := AABB(Vector3(-125.0, -20.0, -125.0), Vector3(250.0, 60.0, 250.0))

	var bolt_mesh := BoxMesh.new()
	bolt_mesh.size = Vector3(0.42, 0.34, 1.05)

	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt_mat.albedo_color = Color(1.0, 0.88, 0.24)
	bolt_mat.roughness = 1.0
	bolt_mat.metallic = 0.0

	_bolt_mm = MultiMesh.new()
	_bolt_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bolt_mm.mesh = bolt_mesh
	_bolt_mm.instance_count = CombatConfig.MAX_PROJECTILES
	_bolt_mm.visible_instance_count = 0

	_bolt_mmi = MultiMeshInstance3D.new()
	_bolt_mmi.name = "BoltsMultiMesh"
	_bolt_mmi.multimesh = _bolt_mm
	_bolt_mmi.material_override = bolt_mat
	_bolt_mmi.custom_aabb = arena_aabb
	_bolt_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bolt_mmi)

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


func _sync_multimesh_counts() -> void:
	if _bolt_mm != null:
		_bolt_mm.visible_instance_count = proj_active_count
	if _spark_mm != null:
		_spark_mm.visible_instance_count = spark_active_count


func reset_pool() -> void:
	proj_active_count = 0
	spark_active_count = 0
	fire_cooldown = 0.0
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
	proj_x[idx] = start_x
	proj_z[idx] = start_z
	proj_vx[idx] = dir_x * inv_len * _bolt_speed
	proj_vz[idx] = dir_z * inv_len * _bolt_speed
	proj_life[idx] = (_bolt_range / _bolt_speed) * 1.15
	return idx


func _spawn_sparks(wx: float, wy: float, wz: float, count: int, is_kill: bool) -> void:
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


func _swap_pop_bolt(idx: int) -> void:
	proj_active_count -= 1
	var last: int = proj_active_count
	if idx < last:
		proj_x[idx] = proj_x[last]
		proj_z[idx] = proj_z[last]
		proj_vx[idx] = proj_vx[last]
		proj_vz[idx] = proj_vz[last]
		proj_life[idx] = proj_life[last]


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


func step_combat(dt: float, player_pos: Vector3, enemy_pool: EnemyPool) -> void:
	if enemy_pool == null:
		return

	# Auto-fire Bonk Bolt toward the nearest enemy inside weapon range.
	fire_cooldown = maxf(fire_cooldown - dt, 0.0)
	if fire_cooldown <= 0.0 and enemy_pool.active_count > 0:
		var target_idx: int = enemy_pool.spatial_grid.find_nearest(player_pos.x, player_pos.z, _bolt_range)
		if target_idx >= 0 and target_idx < enemy_pool.active_count:
			var dx: float = enemy_pool.pos_x[target_idx] - player_pos.x
			var dz: float = enemy_pool.pos_z[target_idx] - player_pos.z
			if spawn_bolt(player_pos.x, player_pos.z, dx, dz) != -1:
				fire_cooldown = _fire_interval

	var hit_radius: float = _bolt_radius + _enemy_radius
	var hit_radius_sq: float = hit_radius * hit_radius
	var max_r: float = TerrainMath.ARENA_RADIUS + 4.0
	var max_r_sq: float = max_r * max_r

	# Advance projectiles backward so swap-and-pop removals never skip an element.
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

		enemy_pool.spatial_grid.query_neighbors(px, pz, hit_radius, _neighbor_buf)
		var best_enemy: int = -1
		var best_d2: float = hit_radius_sq
		for e_idx: int in _neighbor_buf:
			if e_idx < 0 or e_idx >= enemy_pool.active_count:
				continue
			var edx: float = enemy_pool.pos_x[e_idx] - px
			var edz: float = enemy_pool.pos_z[e_idx] - pz
			var d2: float = edx * edx + edz * edz
			if d2 <= best_d2:
				best_d2 = d2
				best_enemy = e_idx

		if best_enemy != -1:
			var hit_y: float = TerrainMath.get_height(px, pz) + BOLT_HEIGHT_OFFSET
			var killed: bool = enemy_pool.damage_enemy(
				best_enemy,
				_bolt_damage,
				proj_vx[i],
				proj_vz[i],
				_bolt_knockback
			)
			var spark_count: int = _rng.randi_range(8, 10) if killed else _rng.randi_range(4, 6)
			_spawn_sparks(px, hit_y, pz, spark_count, killed)
			var hit_pos := Vector3(px, hit_y, pz)
			if killed:
				enemy_killed.emit(hit_pos)
			else:
				enemy_hit.emit(hit_pos)
			_swap_pop_bolt(i)

		i -= 1

	if _bolt_mm != null:
		for bi: int in range(proj_active_count):
			var bpx: float = proj_x[bi]
			var bpz: float = proj_z[bi]
			var bpy: float = TerrainMath.get_height(bpx, bpz) + BOLT_HEIGHT_OFFSET
			var yaw: float = atan2(-proj_vx[bi], -proj_vz[bi])
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
			_bolt_mm.set_instance_transform(bi, Transform3D(basis, Vector3(bpx, bpy, bpz)))

	# Advance hit/kill spark cubes and shrink smoothly to zero over 0.25s.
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
			else:
				_spark_mm.set_instance_color(si, HIT_SPARK_COLOR)

	_sync_multimesh_counts()
