class_name EnemyPool
extends Node3D

const SPAWN_RING_MIN: float = 22.0
const SPAWN_RING_MAX: float = 34.0
const WAVE_START_CAP: float = 14.0
const WAVE_MAX_CAP: float = 80.0
const WAVE_RAMP_SECONDS: float = 75.0
const HIT_FLASH_DURATION: float = 0.08
const PLAYER_CONTACT_RADIUS: float = 0.55
const VERTICAL_HIT_TOLERANCE: float = 2.4
const CLIMB_STEP_UP: float = 0.75
const CLIMB_SPEED: float = 5.6
const CLIMB_HORIZ_MULT: float = 0.28
const FALL_SPEED: float = 18.0
const FALL_SNAP_THRESHOLD: float = 0.15

const SKELETON_MESH_PATH: String = "res://assets/kaykit/skeleton_horde_mesh.res"
const SKELETON_SHADER_PATH: String = "res://scripts/shaders/skeleton_horde.gdshader"
# Raw baked skeleton_horde_mesh.res height is 1.735m -> scale Y = 1.33 gives ~2.31m (~108.6% of Gladius's 2.125m).
# Slightly leaner XZ ratio (~0.93x of Y) keeps the classic towering, lanky PS1 skeleton silhouette.
const SKELETON_SCALE_Y: float = 1.33
const SKELETON_SCALE_XZ: float = 1.24
const SKELETON_SHADOW_RADIUS: float = 0.84
const SKELETON_SHADOW_HOVER_Y: float = 0.04
const SKELETON_HIP_Y: float = 0.56
const SKELETON_SHOULDER_X: float = 0.24
const SKELETON_ARM_TOP_Y: float = 1.24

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
var club_hit_cd: PackedFloat32Array = PackedFloat32Array()
var enemy_uid: PackedInt32Array = PackedInt32Array()
var active_count: int = 0
var elapsed_time: float = 0.0
var _next_uid: int = 1

var spatial_grid: SpatialGrid

var _enemy_mmi: MultiMeshInstance3D
var _enemy_mm: MultiMesh
var _enemy_mat: ShaderMaterial
var _shadow_mmi: MultiMeshInstance3D
var _shadow_mm: MultiMesh

var _neighbor_buf: Array[int] = []
var _rng := RandomNumberGenerator.new()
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
	pos_y.resize(cap)
	pos_z.resize(cap)
	vel_x.resize(cap)
	vel_z.resize(cap)
	kb_x.resize(cap)
	kb_z.resize(cap)
	hp.resize(cap)
	flash_timer.resize(cap)
	hop_phase.resize(cap)
	club_hit_cd.resize(cap)
	enemy_uid.resize(cap)
	active_count = 0
	spatial_grid = SpatialGrid.new(cap)


func _build_multimeshes() -> void:
	var arena_aabb := AABB(Vector3(-145.0, -25.0, -145.0), Vector3(290.0, 95.0, 290.0))

	var skel_mesh: ArrayMesh = load(SKELETON_MESH_PATH)
	if skel_mesh == null:
		push_error("Failed to load baked skeleton mesh: " + SKELETON_MESH_PATH)
	else:
		skel_mesh = _recolor_skeleton_mesh(skel_mesh)

	var shader: Shader = load(SKELETON_SHADER_PATH)
	_enemy_mat = ShaderMaterial.new()
	_enemy_mat.shader = shader
	_enemy_mat.set_shader_parameter("hip_y", SKELETON_HIP_Y)
	_enemy_mat.set_shader_parameter("shoulder_x", SKELETON_SHOULDER_X)
	_enemy_mat.set_shader_parameter("arm_top_y", SKELETON_ARM_TOP_Y)

	# Godot gl_compatibility bug #125906 workaround:
	# use_custom_data=true with use_colors=false forces vertex COLOR.rgb to black (0,0,0) on GLES3.
	# Both flags must be enabled BEFORE assigning instance_count, and every slot initialized to WHITE.
	_enemy_mm = MultiMesh.new()
	_enemy_mm.transform_format = MultiMesh.TRANSFORM_3D
	_enemy_mm.use_colors = true
	_enemy_mm.use_custom_data = true
	_enemy_mm.mesh = skel_mesh
	_enemy_mm.instance_count = CombatConfig.MAX_ENEMIES
	for i: int in range(CombatConfig.MAX_ENEMIES):
		_enemy_mm.set_instance_color(i, Color.WHITE)
	_enemy_mm.visible_instance_count = 0

	_enemy_mmi = MultiMeshInstance3D.new()
	_enemy_mmi.name = "EnemiesMultiMesh"
	_enemy_mmi.multimesh = _enemy_mm
	_enemy_mmi.material_override = _enemy_mat
	_enemy_mmi.custom_aabb = arena_aabb
	_enemy_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_enemy_mmi)

	var shadow_disc := CylinderMesh.new()
	shadow_disc.top_radius = SKELETON_SHADOW_RADIUS
	shadow_disc.bottom_radius = SKELETON_SHADOW_RADIUS
	shadow_disc.height = 0.02
	shadow_disc.radial_segments = 10
	shadow_disc.rings = 1

	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_color = Color(0.08, 0.06, 0.04, 0.34)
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


func _recolor_skeleton_mesh(src_mesh: ArrayMesh) -> ArrayMesh:
	if src_mesh == null or src_mesh.get_surface_count() == 0:
		return src_mesh
	var arrays: Array = src_mesh.surface_get_arrays(0)
	if arrays.is_empty():
		return src_mesh
	var verts_v = arrays[Mesh.ARRAY_VERTEX]
	var cols_v = arrays[Mesh.ARRAY_COLOR]
	if verts_v == null or cols_v == null:
		return src_mesh

	var verts: PackedVector3Array = verts_v
	var cols: PackedColorArray = cols_v
	var out_cols := PackedColorArray()
	out_cols.resize(cols.size())

	var bone_ivory := Color.html("#F2EBD9")
	var charcoal := Color.html("#1F1A17")
	var weathered_iron := Color.html("#7A8591")
	var leather := Color.html("#5C4332")

	for i: int in range(cols.size()):
		var c: Color = cols[i]
		var v: Vector3 = verts[i]
		var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		var out_c: Color

		# Recessed eye sockets & deepest crevices.
		if lum < 0.18:
			out_c = charcoal
		# Leather belt and sword hilt.
		elif c.r > c.b + 0.10 and c.r < 0.55:
			var leather_shade: float = clampf(0.88 + (lum - 0.25) * 0.65, 0.85, 1.08)
			out_c = Color(
				clampf(leather.r * leather_shade, 0.0, 1.0),
				clampf(leather.g * leather_shade, 0.0, 1.0),
				clampf(leather.b * leather_shade, 0.0, 1.0),
				1.0
			)
		# Cool slate armor, pauldrons, joints, and boots.
		elif c.b > c.r + 0.02 and lum < 0.55:
			if v.y < 0.34 or lum < 0.26:
				out_c = charcoal.lerp(weathered_iron, 0.38)
			else:
				var iron_shade: float = clampf(0.84 + (lum - 0.26) * 0.90, 0.82, 1.08)
				out_c = Color(
					clampf(weathered_iron.r * iron_shade, 0.0, 1.0),
					clampf(weathered_iron.g * iron_shade, 0.0, 1.0),
					clampf(weathered_iron.b * iron_shade, 0.0, 1.0),
					1.0
				)
		# Weathered iron sword blade.
		elif c.b > c.r + 0.04 and lum >= 0.55:
			var blade_t: float = clampf((lum - 0.55) / 0.32, 0.0, 1.0)
			out_c = weathered_iron.lerp(bone_ivory, lerpf(0.18, 0.38, blade_t))
		# Skull, ribcage, and limbs -> high-contrast warm bone-ivory with facet shading kept crisp.
		else:
			var bone_t: float = clampf((lum - 0.52) / 0.38, 0.0, 1.0)
			var shade: float = lerpf(0.82, 1.0, bone_t)
			out_c = Color(
				clampf(bone_ivory.r * shade, 0.0, 1.0),
				clampf(bone_ivory.g * shade, 0.0, 1.0),
				clampf(bone_ivory.b * shade, 0.0, 1.0),
				1.0
			)
		out_c.a = 1.0
		out_cols[i] = out_c

	arrays[Mesh.ARRAY_COLOR] = out_cols
	var rebuilt := ArrayMesh.new()
	rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return rebuilt


func get_skeleton_mesh() -> ArrayMesh:
	if _enemy_mm != null and _enemy_mm.mesh is ArrayMesh:
		return _enemy_mm.mesh as ArrayMesh
	return load(SKELETON_MESH_PATH) as ArrayMesh


func get_skeleton_material() -> ShaderMaterial:
	return _enemy_mat


func prepare_warmup(front_pos: Vector3) -> void:
	if _enemy_mm == null or _shadow_mm == null:
		return
	var tiny := Basis.IDENTITY.scaled(Vector3.ONE * 0.002)
	_enemy_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
	_enemy_mm.set_instance_color(0, Color.WHITE)
	_enemy_mm.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, 0.0))
	_enemy_mm.visible_instance_count = maxi(active_count, 1)
	_shadow_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
	_shadow_mm.visible_instance_count = maxi(active_count, 1)


func finish_warmup() -> void:
	_sync_multimesh_counts()


func get_scaled_enemy_hp() -> float:
	var tier: float = floor(maxf(elapsed_time, 0.0) / 30.0)
	var per_tier: float = float(CombatConfig.ENEMY_DEFAULTS["hp_scale_per_30s"])
	return _enemy_max_hp * (1.0 + per_tier * tier)


func get_scaled_enemy_speed() -> float:
	var per_min: float = float(CombatConfig.ENEMY_DEFAULTS["speed_scale_per_min"])
	var max_mult: float = float(CombatConfig.ENEMY_DEFAULTS["speed_scale_max_mult"])
	var mult: float = minf(1.0 + per_min * (maxf(elapsed_time, 0.0) / 60.0), max_mult)
	return _enemy_speed * mult


func _sync_multimesh_counts() -> void:
	if _enemy_mm != null:
		_enemy_mm.visible_instance_count = active_count
	if _shadow_mm != null:
		_shadow_mm.visible_instance_count = active_count


func reset_pool() -> void:
	active_count = 0
	elapsed_time = 0.0
	_next_uid = 1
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
	pos_y[idx] = TerrainMath.get_height(x, z)
	pos_z[idx] = z
	vel_x[idx] = 0.0
	vel_z[idx] = 0.0
	kb_x[idx] = 0.0
	kb_z[idx] = 0.0
	hp[idx] = get_scaled_enemy_hp()
	flash_timer[idx] = 0.0
	hop_phase[idx] = _rng.randf_range(0.0, TAU)
	club_hit_cd[idx] = 0.0
	enemy_uid[idx] = _next_uid
	_next_uid += 1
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
		pos_y[idx] = pos_y[last]
		pos_z[idx] = pos_z[last]
		vel_x[idx] = vel_x[last]
		vel_z[idx] = vel_z[last]
		kb_x[idx] = kb_x[last]
		kb_z[idx] = kb_z[last]
		hp[idx] = hp[last]
		flash_timer[idx] = flash_timer[last]
		hop_phase[idx] = hop_phase[last]
		club_hit_cd[idx] = club_hit_cd[last]
		enemy_uid[idx] = enemy_uid[last]


func step_enemies(dt: float, player: PlayerController) -> void:
	if player == null:
		return
	var player_pos: Vector3 = player.global_position

	# Automatic wave spawner ramping smoothly from a gentle pack up to ~80 active enemies.
	elapsed_time += dt
	var ramp_t: float = clampf(elapsed_time / WAVE_RAMP_SECONDS, 0.0, 1.0)
	var cur_speed: float = get_scaled_enemy_speed()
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

	for i: int in range(active_count):
		var px: float = pos_x[i]
		var py: float = pos_y[i]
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
			var inv_len: float = cur_speed / sqrt(desired_len_sq)
			vel_x[i] = desired_x * inv_len
			vel_z[i] = desired_z * inv_len
		else:
			vel_x[i] = 0.0
			vel_z[i] = 0.0

		var cur_kb_x: float = kb_x[i] * kb_damp
		var cur_kb_z: float = kb_z[i] * kb_damp
		kb_x[i] = cur_kb_x
		kb_z[i] = cur_kb_z

		var step_vx: float = vel_x[i] + cur_kb_x
		var step_vz: float = vel_z[i] + cur_kb_z
		var nx: float = px + step_vx * dt
		var nz: float = pz + step_vz * dt

		# Clamp candidate inside circular arena boundary before sampling terrain height.
		var nr_sq: float = nx * nx + nz * nz
		if nr_sq > max_arena_r_sq:
			var clamp_scale: float = max_arena_r / sqrt(nr_sq)
			nx *= clamp_scale
			nz *= clamp_scale

		var here_ground_y: float = TerrainMath.get_height(px, pz)
		var target_ground_y: float = TerrainMath.get_height(nx, nz)
		var ahead_ground_y: float = TerrainMath.get_height(nx + steer_x * (_enemy_radius * 0.65), nz + steer_z * (_enemy_radius * 0.65))
		var climb_target_y: float = maxf(maxf(target_ground_y, ahead_ground_y), here_ground_y)

		if climb_target_y > py + CLIMB_STEP_UP:
			# Megabonk-style wall climbing: creep into the vertical wall while scaling straight up!
			var c_nx: float = px + (vel_x[i] * CLIMB_HORIZ_MULT + cur_kb_x * 0.25) * dt
			var c_nz: float = pz + (vel_z[i] * CLIMB_HORIZ_MULT + cur_kb_z * 0.25) * dt
			var cr_sq: float = c_nx * c_nx + c_nz * c_nz
			if cr_sq > max_arena_r_sq:
				var c_scale: float = max_arena_r / sqrt(cr_sq)
				c_nx *= c_scale
				c_nz *= c_scale

			var resolved_c: Vector2 = TerrainMath.resolve_horizontal_move(
				px, pz, c_nx, c_nz, py, _enemy_radius * 0.55, CLIMB_STEP_UP
			)
			px = resolved_c.x
			pz = resolved_c.y
			py = minf(climb_target_y, py + CLIMB_SPEED * dt)
		else:
			px = nx
			pz = nz
			if target_ground_y < py - FALL_SNAP_THRESHOLD:
				py = maxf(target_ground_y, py - FALL_SPEED * dt)
			else:
				py = target_ground_y

		pos_x[i] = px
		pos_y[i] = py
		pos_z[i] = pz

		# Contact check against player: require vertical proximity so wall-climbing skeletons
		# far below a plateau rim cannot hit a player standing safely up top.
		var cdx: float = player_pos.x - px
		var cdz: float = player_pos.z - pz
		if (cdx * cdx + cdz * cdz) <= contact_dist_sq and absf(py - player_pos.y) < VERTICAL_HIT_TOLERANCE:
			if player.take_damage(_contact_damage):
				# Gentle recoil nudge away from player on contact hit.
				var push_len: float = maxf(sqrt(cdx * cdx + cdz * cdz), 0.001)
				kb_x[i] -= (cdx / push_len) * 8.0
				kb_z[i] -= (cdz / push_len) * 8.0

		var ground_y: float = TerrainMath.get_height(px, pz)
		var shadow_y: float = minf(py, ground_y) + SKELETON_SHADOW_HOVER_Y
		var phase: float = hop_phase[i]
		# KayKit Skeleton_Minion faces +Z, so atan2(steer_x, steer_z) aims its front at the player.
		var yaw: float = atan2(steer_x, steer_z)

		if _enemy_mm != null:
			var e_basis := Basis(Vector3.UP, yaw) * Basis.from_scale(
				Vector3(SKELETON_SCALE_XZ, SKELETON_SCALE_Y, SKELETON_SCALE_XZ)
			)
			_enemy_mm.set_instance_transform(i, Transform3D(e_basis, Vector3(px, py, pz)))
			var flash_amount: float = clampf(flash_timer[i] / HIT_FLASH_DURATION, 0.0, 1.0)
			_enemy_mm.set_instance_custom_data(i, Color(flash_amount, phase, 1.0, 0.0))

		if _shadow_mm != null:
			var s_normal: Vector3 = TerrainMath.get_normal(px, pz)
			var s_z: Vector3 = Vector3.RIGHT.cross(s_normal).normalized()
			if s_z.length_squared() < 0.001:
				s_z = Vector3.BACK
			var s_x: Vector3 = s_normal.cross(s_z).normalized()
			var s_basis := Basis(s_x, s_normal, s_z)
			_shadow_mm.set_instance_transform(i, Transform3D(s_basis, Vector3(px, shadow_y, pz)))

	_sync_multimesh_counts()
