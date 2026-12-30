class_name EnemyHazardPool
extends Node3D

signal telegraph_detonated(world_pos: Vector3)

const MAX_PROJ: int = 200
const MAX_RINGS: int = 64
const RING_LIFT_Y: float = 0.08
const RING_VERT_DODGE: float = 2.4
const TERRAIN_HIT_PAD: float = 0.15

const RING_SHADER_PATH: String = "res://shaders/telegraph_ring_mm.gdshader"
const MULTIMESH_CUSTOM_AABB := AABB(Vector3(-320.0, -40.0, -320.0), Vector3(640.0, 200.0, 640.0))

# Enemy Projectile SoA buffers (1 MultiMesh DC, 16-float stride: 12 xf + 4 color).
var p_pos := PackedVector3Array()
var p_prev_pos := PackedVector3Array()
var p_vel := PackedVector3Array()
var p_radius := PackedFloat32Array()
var p_damage := PackedFloat32Array()
var p_life := PackedFloat32Array()
var p_max_life := PackedFloat32Array()
var p_color := PackedColorArray()
var p_is_boss_hit := PackedByteArray()
var p_turn_rate := PackedFloat32Array()
var proj_count: int = 0

# Telegraph Ring SoA buffers (1 MultiMesh DC, 20-float stride: 12 xf + 4 color + 4 custom).
var r_pos := PackedVector3Array()
var r_normal := PackedVector3Array()
var r_radius := PackedFloat32Array()
var r_elapsed := PackedFloat32Array()
var r_duration := PackedFloat32Array()
var r_damage := PackedFloat32Array()
var r_color := PackedColorArray()
var r_is_boss_hit := PackedByteArray()
var ring_count: int = 0

var _proj_mmi: MultiMeshInstance3D = null
var _proj_mm: MultiMesh = null
var _proj_buf := PackedFloat32Array()
var _proj_warm_buf := PackedFloat32Array()

var _ring_mmi: MultiMeshInstance3D = null
var _ring_mm: MultiMesh = null
var _ring_buf := PackedFloat32Array()
var _ring_warm_buf := PackedFloat32Array()

var _sim_time: float = 0.0


func _init() -> void:
	_allocate()


func _ready() -> void:
	_build_multimeshes()
	_sync_counts()


func _allocate() -> void:
	p_pos.resize(MAX_PROJ)
	p_prev_pos.resize(MAX_PROJ)
	p_vel.resize(MAX_PROJ)
	p_radius.resize(MAX_PROJ)
	p_damage.resize(MAX_PROJ)
	p_life.resize(MAX_PROJ)
	p_max_life.resize(MAX_PROJ)
	p_color.resize(MAX_PROJ)
	p_is_boss_hit.resize(MAX_PROJ)
	p_turn_rate.resize(MAX_PROJ)

	r_pos.resize(MAX_RINGS)
	r_normal.resize(MAX_RINGS)
	r_radius.resize(MAX_RINGS)
	r_elapsed.resize(MAX_RINGS)
	r_duration.resize(MAX_RINGS)
	r_damage.resize(MAX_RINGS)
	r_color.resize(MAX_RINGS)
	r_is_boss_hit.resize(MAX_RINGS)

	_proj_buf.resize(MAX_PROJ * 16)
	_proj_warm_buf.resize(MAX_PROJ * 16)
	_ring_buf.resize(MAX_RINGS * 20)
	_ring_warm_buf.resize(MAX_RINGS * 20)

	proj_count = 0
	ring_count = 0
	_sim_time = 0.0


func _build_multimeshes() -> void:
	# Pool 1: Glowing low-poly octahedron enemy projectiles (1 DC).
	var proj_mesh: ArrayMesh = _build_octahedron_mesh()
	var proj_mat := StandardMaterial3D.new()
	proj_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	proj_mat.vertex_color_use_as_albedo = true
	proj_mat.cull_mode = BaseMaterial3D.CULL_BACK

	_proj_mm = MultiMesh.new()
	_proj_mm.transform_format = MultiMesh.TRANSFORM_3D
	_proj_mm.use_colors = true
	_proj_mm.use_custom_data = false
	_proj_mm.mesh = proj_mesh
	_proj_mm.instance_count = MAX_PROJ
	_proj_mm.visible_instance_count = 0
	_proj_mm.custom_aabb = MULTIMESH_CUSTOM_AABB

	_proj_mmi = MultiMeshInstance3D.new()
	_proj_mmi.name = "EnemyProjMM"
	_proj_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_proj_mmi.multimesh = _proj_mm
	_proj_mmi.material_override = proj_mat
	_proj_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_proj_mmi)

	# Pool 2: Ramp-safe slope-aligned AoE telegraph rings (1 DC).
	var ring_mesh := PlaneMesh.new()
	ring_mesh.size = Vector2(2.0, 2.0)
	ring_mesh.subdivide_width = 0
	ring_mesh.subdivide_depth = 0

	var ring_shader: Shader = load(RING_SHADER_PATH) as Shader
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = ring_shader

	_ring_mm = MultiMesh.new()
	_ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ring_mm.use_colors = true
	_ring_mm.use_custom_data = true
	_ring_mm.mesh = ring_mesh
	_ring_mm.instance_count = MAX_RINGS
	_ring_mm.visible_instance_count = 0
	_ring_mm.custom_aabb = MULTIMESH_CUSTOM_AABB

	_ring_mmi = MultiMeshInstance3D.new()
	_ring_mmi.name = "EnemyTelegraphRingMM"
	_ring_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ring_mmi.multimesh = _ring_mm
	_ring_mmi.material_override = ring_mat
	_ring_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_mmi)


static func _build_octahedron_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()

	var top := Vector3(0.0, 1.0, 0.0)
	var bot := Vector3(0.0, -1.0, 0.0)
	var px := Vector3(1.0, 0.0, 0.0)
	var nx := Vector3(-1.0, 0.0, 0.0)
	var pz := Vector3(0.0, 0.0, 1.0)
	var nz := Vector3(0.0, 0.0, -1.0)

	var tris: Array[Vector3] = [
		top, pz, px,
		top, px, nz,
		top, nz, nx,
		top, nx, pz,
		bot, px, pz,
		bot, nz, px,
		bot, nx, nz,
		bot, pz, nx,
	]
	for i: int in range(0, tris.size(), 3):
		var a: Vector3 = tris[i]
		var b: Vector3 = tris[i + 1]
		var c: Vector3 = tris[i + 2]
		var n: Vector3 = (b - a).cross(c - a).normalized()
		var shade: float = 1.0 if a.y > 0.0 else 0.78
		var col := Color(shade, shade, shade, 1.0)
		verts.append(a)
		verts.append(b)
		verts.append(c)
		norms.append(n)
		norms.append(n)
		norms.append(n)
		cols.append(col)
		cols.append(col)
		cols.append(col)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _build_slope_basis(norm: Vector3, scale_r: float) -> Basis:
	var up: Vector3 = norm.normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.92 else Vector3.FORWARD
	var fwd: Vector3 = ref.cross(up).normalized()
	var right: Vector3 = up.cross(fwd).normalized()
	return Basis(right * scale_r, up, fwd * scale_r)


func _sync_counts() -> void:
	if _proj_mm != null:
		_proj_mm.visible_instance_count = proj_count
	if _ring_mm != null:
		_ring_mm.visible_instance_count = ring_count


func prepare_warmup(front_pos: Vector3) -> void:
	if _proj_mm != null:
		_proj_warm_buf[0] = 0.002; _proj_warm_buf[1] = 0.0; _proj_warm_buf[2] = 0.0; _proj_warm_buf[3] = front_pos.x
		_proj_warm_buf[4] = 0.0; _proj_warm_buf[5] = 0.002; _proj_warm_buf[6] = 0.0; _proj_warm_buf[7] = front_pos.y
		_proj_warm_buf[8] = 0.0; _proj_warm_buf[9] = 0.0; _proj_warm_buf[10] = 0.002; _proj_warm_buf[11] = front_pos.z
		_proj_warm_buf[12] = 1.0; _proj_warm_buf[13] = 0.4; _proj_warm_buf[14] = 1.0; _proj_warm_buf[15] = 1.0
		RenderingServer.multimesh_set_buffer(_proj_mm.get_rid(), _proj_warm_buf)
		_proj_mm.visible_instance_count = 1
	if _ring_mm != null:
		_ring_warm_buf[0] = 0.002; _ring_warm_buf[1] = 0.0; _ring_warm_buf[2] = 0.0; _ring_warm_buf[3] = front_pos.x
		_ring_warm_buf[4] = 0.0; _ring_warm_buf[5] = 0.002; _ring_warm_buf[6] = 0.0; _ring_warm_buf[7] = front_pos.y
		_ring_warm_buf[8] = 0.0; _ring_warm_buf[9] = 0.0; _ring_warm_buf[10] = 0.002; _ring_warm_buf[11] = front_pos.z
		_ring_warm_buf[12] = 1.0; _ring_warm_buf[13] = 0.35; _ring_warm_buf[14] = 0.15; _ring_warm_buf[15] = 1.0
		_ring_warm_buf[16] = 0.5; _ring_warm_buf[17] = 0.0; _ring_warm_buf[18] = 0.0; _ring_warm_buf[19] = 0.0
		RenderingServer.multimesh_set_buffer(_ring_mm.get_rid(), _ring_warm_buf)
		_ring_mm.visible_instance_count = 1


func finish_warmup() -> void:
	_sync_counts()


func reset_pool() -> void:
	proj_count = 0
	ring_count = 0
	_sim_time = 0.0
	_sync_counts()


func spawn_orb(
	origin: Vector3,
	vel: Vector3,
	radius: float,
	damage: float,
	lifetime: float,
	color: Color,
	is_boss_hit: bool = false,
	turn_rate_rad: float = 0.0
) -> int:
	if proj_count >= MAX_PROJ:
		return -1
	var idx: int = proj_count
	proj_count += 1
	p_pos[idx] = origin
	p_prev_pos[idx] = origin
	p_vel[idx] = vel
	p_radius[idx] = maxf(radius, 0.15)
	p_damage[idx] = damage
	p_life[idx] = lifetime
	p_max_life[idx] = maxf(lifetime, 0.05)
	p_color[idx] = color
	p_is_boss_hit[idx] = 1 if is_boss_hit else 0
	p_turn_rate[idx] = maxf(turn_rate_rad, 0.0)
	return idx


func spawn_telegraph(
	world_xz: Vector2,
	radius: float,
	duration: float,
	damage: float,
	color: Color,
	is_boss_hit: bool = false
) -> int:
	if ring_count >= MAX_RINGS:
		return -1
	var max_r: float = TerrainMath.ARENA_RADIUS - 1.5
	var cx: float = world_xz.x
	var cz: float = world_xz.y
	var r_sq: float = cx * cx + cz * cz
	if r_sq > max_r * max_r:
		var sc: float = max_r / sqrt(r_sq)
		cx *= sc
		cz *= sc

	# Slightly clamp center inward if near a flat-to-ramp seam to reduce overhang clipping.
	var seam_margin: float = clampf(radius * 0.65, 1.4, 2.8)
	if TerrainMath.is_near_cliff_seam(cx, cz, seam_margin):
		var gx: int = TerrainMath.world_to_tile_x(cx)
		var gz: int = TerrainMath.world_to_tile_z(cz)
		var tc: Vector2 = TerrainMath.tile_center(gx, gz)
		var to_c := tc - Vector2(cx, cz)
		var dist_c: float = to_c.length()
		if dist_c > 0.05:
			var shift: float = minf(dist_c, minf(radius * 0.45, 2.0))
			cx += (to_c.x / dist_c) * shift
			cz += (to_c.y / dist_c) * shift

	var ground_y: float = TerrainMath.get_height(cx, cz)
	var norm: Vector3 = TerrainMath.get_normal(cx, cz)

	var idx: int = ring_count
	ring_count += 1
	r_pos[idx] = Vector3(cx, ground_y, cz) + norm * RING_LIFT_Y
	r_normal[idx] = norm
	r_radius[idx] = maxf(radius, 0.5)
	r_elapsed[idx] = 0.0
	r_duration[idx] = maxf(duration, 0.1)
	r_damage[idx] = damage
	r_color[idx] = color
	r_is_boss_hit[idx] = 1 if is_boss_hit else 0
	return idx


func _swap_pop_proj(idx: int) -> void:
	proj_count -= 1
	var last: int = proj_count
	if idx < last:
		p_pos[idx] = p_pos[last]
		p_prev_pos[idx] = p_prev_pos[last]
		p_vel[idx] = p_vel[last]
		p_radius[idx] = p_radius[last]
		p_damage[idx] = p_damage[last]
		p_life[idx] = p_life[last]
		p_max_life[idx] = p_max_life[last]
		p_color[idx] = p_color[last]
		p_is_boss_hit[idx] = p_is_boss_hit[last]
		p_turn_rate[idx] = p_turn_rate[last]


func _swap_pop_ring(idx: int) -> void:
	ring_count -= 1
	var last: int = ring_count
	if idx < last:
		r_pos[idx] = r_pos[last]
		r_normal[idx] = r_normal[last]
		r_radius[idx] = r_radius[last]
		r_elapsed[idx] = r_elapsed[last]
		r_duration[idx] = r_duration[last]
		r_damage[idx] = r_damage[last]
		r_color[idx] = r_color[last]
		r_is_boss_hit[idx] = r_is_boss_hit[last]


func step_hazards(
	raw_dt: float,
	player_pos: Vector3,
	player_radius: float,
	player_height: float,
	on_player_hit: Callable
) -> void:
	var dt: float = minf(maxf(raw_dt, 0.0), 0.05)
	_sim_time += dt

	var max_arena_r: float = TerrainMath.ARENA_RADIUS + 4.0
	var max_arena_r_sq: float = max_arena_r * max_arena_r
	var cap_y0: float = player_pos.y + minf(player_radius, player_height * 0.5)
	var cap_y1: float = player_pos.y + maxf(player_height - player_radius, player_radius)

	# 1. Step enemy projectiles (swept segment vs player capsule + analytical terrain impact).
	var pi: int = proj_count - 1
	while pi >= 0:
		var life: float = p_life[pi] - dt
		var prev_p: Vector3 = p_pos[pi]
		var vel: Vector3 = p_vel[pi]
		var turn_rate: float = p_turn_rate[pi]
		if turn_rate > 0.0:
			var target_p: Vector3 = player_pos + Vector3(0.0, 1.0, 0.0)
			var to_tx: float = target_p.x - prev_p.x
			var to_tz: float = target_p.z - prev_p.z
			var hlen_sq: float = vel.x * vel.x + vel.z * vel.z
			var tlen_sq: float = to_tx * to_tx + to_tz * to_tz
			if hlen_sq > 0.0001 and tlen_sq > 0.0001:
				var cur_yaw: float = atan2(vel.x, vel.z)
				var tgt_yaw: float = atan2(to_tx, to_tz)
				var yaw_diff: float = wrapf(tgt_yaw - cur_yaw, -PI, PI)
				var max_turn: float = turn_rate * dt
				var new_yaw: float = cur_yaw + clampf(yaw_diff, -max_turn, max_turn)
				var hspd: float = sqrt(hlen_sq)
				vel.x = sin(new_yaw) * hspd
				vel.z = cos(new_yaw) * hspd
				p_vel[pi] = vel
		var cur_p: Vector3 = prev_p + vel * dt
		p_prev_pos[pi] = prev_p
		p_pos[pi] = cur_p
		p_life[pi] = life

		if life <= 0.0 or (cur_p.x * cur_p.x + cur_p.z * cur_p.z) > max_arena_r_sq:
			_swap_pop_proj(pi)
			pi -= 1
			continue

		# Swept segment vs player capsule hit check.
		var seg: Vector3 = cur_p - prev_p
		var seg_len_sq: float = seg.length_squared()
		var hit_r: float = p_radius[pi] + player_radius
		var hit_r_sq: float = hit_r * hit_r
		var closest_p: Vector3 = cur_p
		if seg_len_sq > 0.00001:
			var ref_y: float = clampf((prev_p.y + cur_p.y) * 0.5, cap_y0, cap_y1)
			var t: float = clampf((Vector3(player_pos.x, ref_y, player_pos.z) - prev_p).dot(seg) / seg_len_sq, 0.0, 1.0)
			closest_p = prev_p + seg * t
		var cap_cy: float = clampf(closest_p.y, cap_y0, cap_y1)
		var dx: float = closest_p.x - player_pos.x
		var dy: float = closest_p.y - cap_cy
		var dz: float = closest_p.z - player_pos.z
		if (dx * dx + dy * dy + dz * dz) <= hit_r_sq:
			if on_player_hit.is_valid():
				on_player_hit.call(p_damage[pi], closest_p, p_is_boss_hit[pi] != 0)
			_swap_pop_proj(pi)
			pi -= 1
			continue

		# Analytical terrain impact.
		if cur_p.y <= TerrainMath.get_height(cur_p.x, cur_p.z) + TERRAIN_HIT_PAD:
			_swap_pop_proj(pi)
			pi -= 1
			continue

		pi -= 1

	# 2. Step AoE telegraph rings.
	var ri: int = ring_count - 1
	while ri >= 0:
		var elapsed: float = r_elapsed[ri] + dt
		r_elapsed[ri] = elapsed
		if elapsed >= r_duration[ri]:
			var center: Vector3 = r_pos[ri]
			var ring_y: float = center.y - RING_LIFT_Y
			var rad: float = r_radius[ri]
			var rdx: float = player_pos.x - center.x
			var rdz: float = player_pos.z - center.z
			var hit_player: bool = (rdx * rdx + rdz * rdz) <= (rad * rad) and absf(player_pos.y - ring_y) <= RING_VERT_DODGE
			telegraph_detonated.emit(center)
			if hit_player and on_player_hit.is_valid():
				on_player_hit.call(r_damage[ri], center, r_is_boss_hit[ri] != 0)
			_swap_pop_ring(ri)
		ri -= 1


func pack_multimeshes() -> void:
	if _proj_mm != null:
		for i: int in range(proj_count):
			var p: Vector3 = p_pos[i]
			var rad: float = p_radius[i]
			var spin: float = _sim_time * 7.0 + float(i) * 0.9
			var cs: float = cos(spin) * rad
			var sn: float = sin(spin) * rad
			var col: Color = p_color[i]
			var base: int = i * 16
			_proj_buf[base] = cs
			_proj_buf[base + 1] = 0.0
			_proj_buf[base + 2] = sn
			_proj_buf[base + 3] = p.x
			_proj_buf[base + 4] = 0.0
			_proj_buf[base + 5] = rad
			_proj_buf[base + 6] = 0.0
			_proj_buf[base + 7] = p.y
			_proj_buf[base + 8] = -sn
			_proj_buf[base + 9] = 0.0
			_proj_buf[base + 10] = cs
			_proj_buf[base + 11] = p.z
			_proj_buf[base + 12] = col.r
			_proj_buf[base + 13] = col.g
			_proj_buf[base + 14] = col.b
			_proj_buf[base + 15] = col.a
		if proj_count > 0:
			RenderingServer.multimesh_set_buffer(_proj_mm.get_rid(), _proj_buf)
		_proj_mm.visible_instance_count = proj_count

	if _ring_mm != null:
		for i: int in range(ring_count):
			var center: Vector3 = r_pos[i]
			var b: Basis = _build_slope_basis(r_normal[i], r_radius[i])
			var fill_t: float = clampf(r_elapsed[i] / maxf(r_duration[i], 0.01), 0.0, 1.0)
			var pulse: float = 0.0
			if fill_t >= 0.80:
				pulse = 0.5 + 0.5 * sin(_sim_time * 42.0)
			var col: Color = r_color[i]
			var base: int = i * 20
			_ring_buf[base] = b.x.x
			_ring_buf[base + 1] = b.y.x
			_ring_buf[base + 2] = b.z.x
			_ring_buf[base + 3] = center.x
			_ring_buf[base + 4] = b.x.y
			_ring_buf[base + 5] = b.y.y
			_ring_buf[base + 6] = b.z.y
			_ring_buf[base + 7] = center.y
			_ring_buf[base + 8] = b.x.z
			_ring_buf[base + 9] = b.y.z
			_ring_buf[base + 10] = b.z.z
			_ring_buf[base + 11] = center.z
			_ring_buf[base + 12] = col.r
			_ring_buf[base + 13] = col.g
			_ring_buf[base + 14] = col.b
			_ring_buf[base + 15] = col.a
			_ring_buf[base + 16] = fill_t
			_ring_buf[base + 17] = pulse
			_ring_buf[base + 18] = 0.0
			_ring_buf[base + 19] = 0.0
		if ring_count > 0:
			RenderingServer.multimesh_set_buffer(_ring_mm.get_rid(), _ring_buf)
		_ring_mm.visible_instance_count = ring_count
