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

const SKELETON_MODEL_PATH: String = "res://assets/kaykit/Skeleton_Minion.glb"
const SKELETON_TEX_PATH: String = "res://assets/kaykit/Skeleton_Minion_skeleton_texture.png"
const SKELETON_SHADER_PATH: String = "res://scripts/shaders/skeleton_horde.gdshader"
const SKELETON_SCALE: float = 0.78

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
var elapsed_time: float = 0.0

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

	var build_info: Dictionary = _build_skeleton_mesh_and_bounds()
	var skel_mesh: ArrayMesh = build_info["mesh"]
	var hip_y: float = float(build_info["hip_y"])
	var shoulder_x: float = float(build_info["shoulder_x"])
	var albedo_tex: Texture2D = build_info["texture"]
	if albedo_tex == null:
		albedo_tex = load(SKELETON_TEX_PATH)

	var shader: Shader = load(SKELETON_SHADER_PATH)
	_enemy_mat = ShaderMaterial.new()
	_enemy_mat.shader = shader
	if albedo_tex != null:
		_enemy_mat.set_shader_parameter("albedo_tex", albedo_tex)
	_enemy_mat.set_shader_parameter("hip_y", hip_y)
	_enemy_mat.set_shader_parameter("shoulder_x", shoulder_x)
	_enemy_mat.set_shader_parameter("arm_top_y", 1.02)

	_enemy_mm = MultiMesh.new()
	_enemy_mm.transform_format = MultiMesh.TRANSFORM_3D
	_enemy_mm.use_colors = false
	_enemy_mm.use_custom_data = true
	_enemy_mm.mesh = skel_mesh
	_enemy_mm.instance_count = CombatConfig.MAX_ENEMIES
	_enemy_mm.visible_instance_count = 0

	_enemy_mmi = MultiMeshInstance3D.new()
	_enemy_mmi.name = "EnemiesMultiMesh"
	_enemy_mmi.multimesh = _enemy_mm
	_enemy_mmi.material_override = _enemy_mat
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


func _build_skeleton_mesh_and_bounds() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var albedo_tex: Texture2D = null
	var leg_top_y: float = 0.42
	var shoulder_x: float = 0.30

	var skel_scene: PackedScene = load(SKELETON_MODEL_PATH)
	if skel_scene != null:
		var root: Node = skel_scene.instantiate()
		var mesh_nodes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)

		for node: Node in mesh_nodes:
			var mi: MeshInstance3D = node
			if mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue

			var is_eye: bool = mi.name == "Skeleton_Minion_Eyes"
			var is_left_arm: bool = mi.name == "Skeleton_Minion_ArmLeft"
			var is_right_arm: bool = mi.name == "Skeleton_Minion_ArmRight"
			var is_leg: bool = mi.name == "Skeleton_Minion_LegLeft" or mi.name == "Skeleton_Minion_LegRight"

			if is_leg:
				var leg_aabb: AABB = mi.mesh.get_aabb()
				leg_top_y = maxf(leg_top_y, leg_aabb.end.y * SKELETON_SCALE)

			if albedo_tex == null and not is_eye:
				var mat: Material = mi.mesh.surface_get_material(0)
				if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
					albedo_tex = (mat as StandardMaterial3D).albedo_texture

			var arm_pivot := Vector3.ZERO
			var arm_basis := Basis.IDENTITY
			if is_left_arm:
				arm_pivot = Vector3(0.14, 1.10, 0.0)
				arm_basis = Basis.from_euler(Vector3(0.0, 0.38, -0.49))
			elif is_right_arm:
				arm_pivot = Vector3(-0.14, 1.10, 0.0)
				arm_basis = Basis.from_euler(Vector3(0.0, -0.38, 0.49))

			var vcolor := Color(0.0, 1.0, 1.0, 1.0) if is_eye else Color(1.0, 1.0, 1.0, 1.0)

			for surf_idx: int in range(mi.mesh.get_surface_count()):
				var arrays: Array = mi.mesh.surface_get_arrays(surf_idx)
				if arrays.is_empty():
					continue
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				var has_norms: bool = norms.size() == verts.size()
				var has_uvs: bool = uvs.size() == verts.size()
				var count: int = indices.size() if not indices.is_empty() else verts.size()

				for k: int in range(count):
					var vi: int = indices[k] if not indices.is_empty() else k
					var v: Vector3 = verts[vi]
					var n: Vector3 = norms[vi] if has_norms else Vector3.UP
					if is_left_arm or is_right_arm:
						v = arm_pivot + arm_basis * (v - arm_pivot)
						n = (arm_basis * n).normalized()
					v *= SKELETON_SCALE

					st.set_normal(n)
					st.set_color(vcolor)
					if has_uvs:
						st.set_uv(uvs[vi])
					else:
						st.set_uv(Vector2.ZERO)
					st.add_vertex(v)

		root.free()
	else:
		push_error("Failed to load skeleton model: " + SKELETON_MODEL_PATH)

	st.index()
	var merged_mesh: ArrayMesh = st.commit()
	return {
		"mesh": merged_mesh,
		"hip_y": clampf(leg_top_y, 0.36, 0.50),
		"shoulder_x": shoulder_x,
		"texture": albedo_tex,
	}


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
	hp[idx] = get_scaled_enemy_hp()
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
		var phase: float = hop_phase[i]
		# KayKit Skeleton_Minion faces +Z, so atan2(steer_x, steer_z) aims its front at the player.
		var yaw: float = atan2(steer_x, steer_z)

		if _enemy_mm != null:
			var e_basis := Basis(Vector3.UP, yaw)
			_enemy_mm.set_instance_transform(i, Transform3D(e_basis, Vector3(px, ground_y, pz)))
			var flash_amount: float = clampf(flash_timer[i] / HIT_FLASH_DURATION, 0.0, 1.0)
			_enemy_mm.set_instance_custom_data(i, Color(flash_amount, phase, 1.0, 0.0))

		if _shadow_mm != null:
			_shadow_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(px, ground_y + 0.05, pz)))

	_sync_multimesh_counts()
