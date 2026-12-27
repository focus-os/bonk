class_name EnemyPool
extends Node3D

const SPAWN_RING_MIN: float = 22.0
const SPAWN_RING_MAX: float = 34.0
const WAVE_START_CAP: float = 14.0
const WAVE_MAX_CAP: float = 80.0
const WAVE_RAMP_SECONDS: float = 75.0
const HIT_FLASH_DURATION: float = 0.08
const PLAYER_CONTACT_RADIUS: float = 0.55
const PLAYER_DODGE_HEIGHT: float = 1.6

const ENEMY_COLOR_A := Color(0.95, 0.24, 0.14)
const ENEMY_COLOR_B := Color(0.98, 0.36, 0.16)
const FLASH_COLOR := Color(1.0, 1.0, 1.0)

var pos_x: PackedFloat32Array = PackedFloat32Array()
var pos_z: PackedFloat32Array = PackedFloat32Array()
var vel_x: PackedFloat32Array = PackedFloat32Array()
var vel_z: PackedFloat32Array = PackedFloat32Array()
var kb_x: PackedFloat32Array = PackedFloat32Array()
var kb_z: PackedFloat32Array = PackedFloat32Array()
var hp: PackedFloat32Array = PackedFloat32Array()
var flash_timer: PackedFloat32Array = PackedFloat32Array()
var hop_phase: PackedFloat32Array = PackedFloat32Array()
var club_hit_cd: PackedFloat32Array = PackedFloat32Array()
var active_count: int = 0

var spatial_grid: SpatialGrid

var _enemy_mmi: MultiMeshInstance3D
var _enemy_mm: MultiMesh
var _shadow_mmi: MultiMeshInstance3D
var _shadow_mm: MultiMesh

var _neighbor_buf: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _elapsed_time: float = 0.0
var _spawn_timer: float = 0.0

var _enemy_radius: float = float(CombatConfig.ENEMY_DEFAULTS["radius"])
var _enemy_speed: float = float(CombatConfig.ENEMY_DEFAULTS["speed"])
var _enemy_max_hp: float = float(CombatConfig.ENEMY_DEFAULTS["hp"])
var _contact_damage: float = float(CombatConfig.ENEMY_DEFAULTS["contact_damage"])
var _knockback_decay: float = float(CombatConfig.ENEMY_DEFAULTS["knockback_decay"])


func _init() -> void:
	_allocate()


func _ready() -> void:
	_rng.seed = 918273
	_build_multimeshes()
	_sync_multimesh_counts()


func _allocate() -> void:
	var cap: int = CombatConfig.MAX_ENEMIES
	pos_x.resize(cap)
	pos_z.resize(cap)
	vel_x.resize(cap)
	vel_z.resize(cap)
	kb_x.resize(cap)
	kb_z.resize(cap)
	hp.resize(cap)
	flash_timer.resize(cap)
	hop_phase.resize(cap)
	club_hit_cd.resize(cap)
	active_count = 0
	spatial_grid = SpatialGrid.new(cap)


func _build_multimeshes() -> void:
	var arena_aabb := AABB(Vector3(-125.0, -20.0, -125.0), Vector3(250.0, 60.0, 250.0))

	var enemy_mat := StandardMaterial3D.new()
	enemy_mat.albedo_color = Color.WHITE
	enemy_mat.vertex_color_use_as_albedo = true
	enemy_mat.roughness = 1.0
	enemy_mat.metallic = 0.0

	_enemy_mm = MultiMesh.new()
	_enemy_mm.transform_format = MultiMesh.TRANSFORM_3D
	_enemy_mm.use_colors = true
	_enemy_mm.mesh = _build_enemy_mesh()
	_enemy_mm.instance_count = CombatConfig.MAX_ENEMIES
	_enemy_mm.visible_instance_count = 0

	_enemy_mmi = MultiMeshInstance3D.new()
	_enemy_mmi.name = "EnemiesMultiMesh"
	_enemy_mmi.multimesh = _enemy_mm
	_enemy_mmi.material_override = enemy_mat
	_enemy_mmi.custom_aabb = arena_aabb
	_enemy_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_enemy_mmi)

	var shadow_disc := CylinderMesh.new()
	shadow_disc.top_radius = 0.68
	shadow_disc.bottom_radius = 0.68
	shadow_disc.height = 0.02
	shadow_disc.radial_segments = 10
	shadow_disc.rings = 1

	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.04, 0.08, 0.12, 0.34)
	shadow_mat.roughness = 1.0
	shadow_mat.metallic = 0.0

	_shadow_mm = MultiMesh.new()
	_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_shadow_mm.mesh = shadow_disc
	_shadow_mm.instance_count = CombatConfig.MAX_ENEMIES
	_shadow_mm.visible_instance_count = 0

	_shadow_mmi = MultiMeshInstance3D.new()
	_shadow_mmi.name = "EnemyShadowsMultiMesh"
	_shadow_mmi.multimesh = _shadow_mm
	_shadow_mmi.material_override = shadow_mat
	_shadow_mmi.custom_aabb = arena_aabb
	_shadow_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mmi)


func _build_enemy_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Neutral white vertex color so MultiMesh instance color drives base tint and pure-white hit flash.
	var white := Color.WHITE

	# Chunky main body cube (slightly wider at shoulders for a bold hostile silhouette).
	_add_tapered_box(st, 0.0, 1.08, 0.44, 0.42, 0.56, 0.48, white)
	# Stubby head block.
	_add_tapered_box(st, 1.02, 1.46, 0.38, 0.34, 0.32, 0.30, white)
	# Pair of chunky low-poly horns sweeping slightly outward.
	_add_horn(st, -0.26, 1.38, 0.0, -0.14, 0.36, 0.12, white)
	_add_horn(st, 0.26, 1.38, 0.0, 0.14, 0.36, 0.12, white)

	return st.commit()


func _add_tapered_box(
	st: SurfaceTool,
	y_bot: float,
	y_top: float,
	bx: float,
	bz: float,
	tx: float,
	tz: float,
	color: Color
) -> void:
	var b0 := Vector3(-bx, y_bot, -bz)
	var b1 := Vector3(bx, y_bot, -bz)
	var b2 := Vector3(bx, y_bot, bz)
	var b3 := Vector3(-bx, y_bot, bz)

	var t0 := Vector3(-tx, y_top, -tz)
	var t1 := Vector3(tx, y_top, -tz)
	var t2 := Vector3(tx, y_top, tz)
	var t3 := Vector3(-tx, y_top, tz)

	# Front, right, back, left, top, bottom.
	_add_flat_quad(st, t0, b0, b1, t1, color)
	_add_flat_quad(st, t1, b1, b2, t2, color)
	_add_flat_quad(st, t2, b2, b3, t3, color)
	_add_flat_quad(st, t3, b3, b0, t0, color)
	_add_flat_quad(st, t3, t0, t1, t2, color)
	_add_flat_quad(st, b0, b3, b2, b1, color)


func _add_horn(
	st: SurfaceTool,
	cx: float,
	cy: float,
	cz: float,
	lean_x: float,
	height: float,
	radius: float,
	color: Color
) -> void:
	var apex := Vector3(cx + lean_x, cy + height, cz - 0.06)
	var p0 := Vector3(cx - radius, cy, cz - radius)
	var p1 := Vector3(cx + radius, cy, cz - radius)
	var p2 := Vector3(cx + radius, cy, cz + radius)
	var p3 := Vector3(cx - radius, cy, cz + radius)
	_add_flat_tri(st, apex, p0, p1, color)
	_add_flat_tri(st, apex, p1, p2, color)
	_add_flat_tri(st, apex, p2, p3, color)
	_add_flat_tri(st, apex, p3, p0, color)


func _add_flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_add_flat_tri(st, a, b, c, color)
	_add_flat_tri(st, a, c, d, color)


func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(b)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(c)


func _sync_multimesh_counts() -> void:
	if _enemy_mm != null:
		_enemy_mm.visible_instance_count = active_count
	if _shadow_mm != null:
		_shadow_mm.visible_instance_count = active_count


func reset_pool() -> void:
	active_count = 0
	_elapsed_time = 0.0
	_spawn_timer = 0.25
	spatial_grid.clear()
	_sync_multimesh_counts()


func rebuild_grid() -> void:
	spatial_grid.clear()
	for i: int in range(active_count):
		spatial_grid.insert(i, pos_x[i], pos_z[i])


func spawn_at(x: float, z: float) -> int:
	if active_count >= CombatConfig.MAX_ENEMIES:
		return -1
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.0
	var dist_sq: float = x * x + z * z
	if dist_sq > max_r * max_r:
		var scale: float = max_r / sqrt(dist_sq)
		x *= scale
		z *= scale

	var idx: int = active_count
	active_count += 1
	pos_x[idx] = x
	pos_z[idx] = z
	vel_x[idx] = 0.0
	vel_z[idx] = 0.0
	kb_x[idx] = 0.0
	kb_z[idx] = 0.0
	hp[idx] = _enemy_max_hp
	flash_timer[idx] = 0.0
	hop_phase[idx] = _rng.randf_range(0.0, TAU)
	club_hit_cd[idx] = 0.0
	spatial_grid.insert(idx, x, z)
	return idx


func spawn_burst(count: int, player_pos: Vector3) -> void:
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.0
	var to_spawn: int = mini(count, CombatConfig.MAX_ENEMIES - active_count)
	for i: int in range(to_spawn):
		var angle: float = _rng.randf_range(0.0, TAU)
		var ring_dist: float = _rng.randf_range(SPAWN_RING_MIN, SPAWN_RING_MAX)
		var sx: float = player_pos.x + cos(angle) * ring_dist
		var sz: float = player_pos.z + sin(angle) * ring_dist
		var r_sq: float = sx * sx + sz * sz
		if r_sq > max_r * max_r:
			var inv: float = max_r / sqrt(r_sq)
			sx *= inv
			sz *= inv
		spawn_at(sx, sz)
	_sync_multimesh_counts()


func damage_enemy(idx: int, dmg: float, dir_x: float, dir_z: float, knockback: float) -> bool:
	if idx < 0 or idx >= active_count:
		return false

	hp[idx] -= dmg
	flash_timer[idx] = HIT_FLASH_DURATION

	var dir_len_sq: float = dir_x * dir_x + dir_z * dir_z
	if dir_len_sq > 0.0001:
		var inv_len: float = 1.0 / sqrt(dir_len_sq)
		kb_x[idx] += dir_x * inv_len * knockback
		kb_z[idx] += dir_z * inv_len * knockback

	if hp[idx] <= 0.0:
		_swap_pop(idx)
		return true
	return false


func _swap_pop(idx: int) -> void:
	active_count -= 1
	var last: int = active_count
	if idx < last:
		pos_x[idx] = pos_x[last]
		pos_z[idx] = pos_z[last]
		vel_x[idx] = vel_x[last]
		vel_z[idx] = vel_z[last]
		kb_x[idx] = kb_x[last]
		kb_z[idx] = kb_z[last]
		hp[idx] = hp[last]
		flash_timer[idx] = flash_timer[last]
		hop_phase[idx] = hop_phase[last]
		club_hit_cd[idx] = club_hit_cd[last]


func step_enemies(dt: float, player: PlayerController) -> void:
	if player == null:
		return
	var player_pos: Vector3 = player.global_position

	# Automatic wave spawner ramping smoothly from a gentle pack up to ~80 active enemies.
	_elapsed_time += dt
	var ramp_t: float = clampf(_elapsed_time / WAVE_RAMP_SECONDS, 0.0, 1.0)
	var wave_target: int = int(round(lerpf(WAVE_START_CAP, WAVE_MAX_CAP, ramp_t)))
	_spawn_timer -= dt
	if _spawn_timer <= 0.0:
		var interval: float = lerpf(0.95, 0.38, ramp_t)
		_spawn_timer = interval
		if active_count < wave_target:
			var missing: int = wave_target - active_count
			var batch: int = mini(missing, int(lerpf(2.0, 5.0, ramp_t)))
			spawn_burst(batch, player_pos)

	# Rebuild spatial grid for O(N) neighbor separation and projectile queries.
	rebuild_grid()

	var max_arena_r: float = TerrainMath.ARENA_RADIUS - _enemy_radius
	var max_arena_r_sq: float = max_arena_r * max_arena_r
	var min_sep: float = _enemy_radius * 1.95
	var min_sep_sq: float = min_sep * min_sep
	var sep_query_r: float = _enemy_radius * 2.15
	var contact_dist: float = _enemy_radius + PLAYER_CONTACT_RADIUS
	var contact_dist_sq: float = contact_dist * contact_dist
	var kb_damp: float = exp(-_knockback_decay * dt)

	var player_ground_y: float = TerrainMath.get_height(player_pos.x, player_pos.z)
	var player_air_height: float = player_pos.y - player_ground_y

	for i: int in range(active_count):
		var px: float = pos_x[i]
		var pz: float = pos_z[i]

		if flash_timer[i] > 0.0:
			flash_timer[i] = maxf(flash_timer[i] - dt, 0.0)

		var to_px: float = player_pos.x - px
		var to_pz: float = player_pos.z - pz
		var dist_p_sq: float = to_px * to_px + to_pz * to_pz
		var steer_x: float = 0.0
		var steer_z: float = 0.0
		if dist_p_sq > 0.0001:
			var inv_dp: float = 1.0 / sqrt(dist_p_sq)
			steer_x = to_px * inv_dp
			steer_z = to_pz * inv_dp

		# Soft crowd separation from neighboring spatial grid cells.
		spatial_grid.query_neighbors(px, pz, sep_query_r, _neighbor_buf)
		var sep_x: float = 0.0
		var sep_z: float = 0.0
		for n_idx: int in _neighbor_buf:
			if n_idx == i or n_idx >= active_count:
				continue
			var dx: float = px - pos_x[n_idx]
			var dz: float = pz - pos_z[n_idx]
			var d_sq: float = dx * dx + dz * dz
			if d_sq < min_sep_sq:
				if d_sq > 0.0001:
					var d: float = sqrt(d_sq)
					var push: float = (min_sep - d) / min_sep
					sep_x += (dx / d) * push * 1.85
					sep_z += (dz / d) * push * 1.85
				else:
					# Deterministic tie-break when two spawns share identical coordinates.
					var angle: float = float((i * 13 + n_idx * 7) % 16) * (TAU / 16.0)
					sep_x += cos(angle) * 0.8
					sep_z += sin(angle) * 0.8

		var desired_x: float = steer_x + sep_x
		var desired_z: float = steer_z + sep_z
		var desired_len_sq: float = desired_x * desired_x + desired_z * desired_z
		if desired_len_sq > 0.0001:
			var inv_len: float = _enemy_speed / sqrt(desired_len_sq)
			vel_x[i] = desired_x * inv_len
			vel_z[i] = desired_z * inv_len
		else:
			vel_x[i] = 0.0
			vel_z[i] = 0.0

		var cur_kb_x: float = kb_x[i] * kb_damp
		var cur_kb_z: float = kb_z[i] * kb_damp
		kb_x[i] = cur_kb_x
		kb_z[i] = cur_kb_z

		px += (vel_x[i] + cur_kb_x) * dt
		pz += (vel_z[i] + cur_kb_z) * dt

		# Clamp cleanly inside circular arena boundary.
		var r_sq: float = px * px + pz * pz
		if r_sq > max_arena_r_sq:
			var clamp_scale: float = max_arena_r / sqrt(r_sq)
			px *= clamp_scale
			pz *= clamp_scale

		pos_x[i] = px
		pos_z[i] = pz

		# Contact check against player (jump lets player clear ground enemies).
		var cdx: float = player_pos.x - px
		var cdz: float = player_pos.z - pz
		if (cdx * cdx + cdz * cdz) <= contact_dist_sq and absf(player_air_height) <= PLAYER_DODGE_HEIGHT:
			if player.take_damage(_contact_damage):
				# Gentle recoil nudge away from player on contact hit.
				var push_len: float = maxf(sqrt(cdx * cdx + cdz * cdz), 0.001)
				kb_x[i] -= (cdx / push_len) * 8.0
				kb_z[i] -= (cdz / push_len) * 8.0

		var ground_y: float = TerrainMath.get_height(px, pz)
		var phase: float = hop_phase[i] + dt * 9.5
		hop_phase[i] = phase
		var hop_y: float = absf(sin(phase)) * 0.24
		var wobble_z: float = sin(phase) * 0.13
		var squash_y: float = 0.94 + absf(sin(phase)) * 0.12
		var squash_xz: float = 1.04 - absf(sin(phase)) * 0.06
		var yaw: float = atan2(-steer_x, -steer_z)

		if _enemy_mm != null:
			var e_basis := Basis.from_euler(Vector3(0.0, yaw, wobble_z)).scaled(Vector3(squash_xz, squash_y, squash_xz))
			_enemy_mm.set_instance_transform(i, Transform3D(e_basis, Vector3(px, ground_y + hop_y, pz)))
			if flash_timer[i] > 0.0:
				_enemy_mm.set_instance_color(i, FLASH_COLOR)
			else:
				_enemy_mm.set_instance_color(i, ENEMY_COLOR_A if (i & 1) == 0 else ENEMY_COLOR_B)

		if _shadow_mm != null:
			var s_scale: float = clampf(1.0 - hop_y * 0.55, 0.72, 1.0)
			var s_basis := Basis.IDENTITY.scaled(Vector3(s_scale, 1.0, s_scale))
			_shadow_mm.set_instance_transform(i, Transform3D(s_basis, Vector3(px, ground_y + 0.05, pz)))

	_sync_multimesh_counts()
