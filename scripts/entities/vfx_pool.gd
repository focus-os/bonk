class_name VfxPool
extends Node3D

const MAX_PUFFS: int = 96
const PUFF_DURATION: float = 0.42
const PUFF_DRAG: float = 4.2
const PUFF_RISE_GRAVITY: float = 1.4

const MAX_STREAKS: int = 40
const STREAK_DURATION: float = 0.24

const COLOR_PUFF_LIGHT := Color(0.73, 0.75, 0.78) # #BABFC7 pale cobblestone dust
const COLOR_PUFF_MID := Color(0.56, 0.58, 0.62)   # #8F949E mid weathered stone grey
const COLOR_STREAK_CYAN := Color(0.32, 0.94, 1.0, 0.72)
const COLOR_STREAK_WHITE := Color(0.78, 0.98, 1.0, 0.60)

var puff_x: PackedFloat32Array = PackedFloat32Array()
var puff_y: PackedFloat32Array = PackedFloat32Array()
var puff_z: PackedFloat32Array = PackedFloat32Array()
var puff_vx: PackedFloat32Array = PackedFloat32Array()
var puff_vy: PackedFloat32Array = PackedFloat32Array()
var puff_vz: PackedFloat32Array = PackedFloat32Array()
var puff_age: PackedFloat32Array = PackedFloat32Array()
var puff_scale: PackedFloat32Array = PackedFloat32Array()
var puff_rot: PackedFloat32Array = PackedFloat32Array()
var puff_is_alt: PackedByteArray = PackedByteArray()
var active_count: int = 0

var streak_x: PackedFloat32Array = PackedFloat32Array()
var streak_y: PackedFloat32Array = PackedFloat32Array()
var streak_z: PackedFloat32Array = PackedFloat32Array()
var streak_vx: PackedFloat32Array = PackedFloat32Array()
var streak_vy: PackedFloat32Array = PackedFloat32Array()
var streak_vz: PackedFloat32Array = PackedFloat32Array()
var streak_dx: PackedFloat32Array = PackedFloat32Array()
var streak_dz: PackedFloat32Array = PackedFloat32Array()
var streak_age: PackedFloat32Array = PackedFloat32Array()
var streak_len: PackedFloat32Array = PackedFloat32Array()
var streak_is_alt: PackedByteArray = PackedByteArray()
var streak_active_count: int = 0

var _puff_mmi: MultiMeshInstance3D
var _puff_mm: MultiMesh
var _streak_mmi: MultiMeshInstance3D
var _streak_mm: MultiMesh
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_allocate()


func _ready() -> void:
	_rng.seed = 390139
	_build_multimesh()
	_sync_multimesh_count()


func _allocate() -> void:
	puff_x.resize(MAX_PUFFS)
	puff_y.resize(MAX_PUFFS)
	puff_z.resize(MAX_PUFFS)
	puff_vx.resize(MAX_PUFFS)
	puff_vy.resize(MAX_PUFFS)
	puff_vz.resize(MAX_PUFFS)
	puff_age.resize(MAX_PUFFS)
	puff_scale.resize(MAX_PUFFS)
	puff_rot.resize(MAX_PUFFS)
	puff_is_alt.resize(MAX_PUFFS)
	active_count = 0

	streak_x.resize(MAX_STREAKS)
	streak_y.resize(MAX_STREAKS)
	streak_z.resize(MAX_STREAKS)
	streak_vx.resize(MAX_STREAKS)
	streak_vy.resize(MAX_STREAKS)
	streak_vz.resize(MAX_STREAKS)
	streak_dx.resize(MAX_STREAKS)
	streak_dz.resize(MAX_STREAKS)
	streak_age.resize(MAX_STREAKS)
	streak_len.resize(MAX_STREAKS)
	streak_is_alt.resize(MAX_STREAKS)
	streak_active_count = 0


func _build_multimesh() -> void:
	var arena_aabb := AABB(Vector3(-265.0, -25.0, -265.0), Vector3(530.0, 165.0, 530.0))

	var puff_mat := StandardMaterial3D.new()
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.albedo_color = Color.WHITE
	puff_mat.roughness = 1.0
	puff_mat.metallic = 0.0
	puff_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_puff_mm = MultiMesh.new()
	_puff_mm.transform_format = MultiMesh.TRANSFORM_3D
	_puff_mm.use_colors = true
	_puff_mm.mesh = _build_puff_sphere_mesh()
	_puff_mm.instance_count = MAX_PUFFS
	for i: int in range(MAX_PUFFS):
		_puff_mm.set_instance_color(i, COLOR_PUFF_LIGHT)
	_puff_mm.visible_instance_count = 0

	_puff_mmi = MultiMeshInstance3D.new()
	_puff_mmi.name = "DustPuffsMultiMesh"
	_puff_mmi.multimesh = _puff_mm
	_puff_mmi.material_override = puff_mat
	_puff_mmi.custom_aabb = arena_aabb
	_puff_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puff_mmi)

	var streak_mat := StandardMaterial3D.new()
	streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	streak_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	streak_mat.vertex_color_use_as_albedo = true
	streak_mat.albedo_color = Color.WHITE
	streak_mat.roughness = 1.0
	streak_mat.metallic = 0.0
	streak_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_streak_mm = MultiMesh.new()
	_streak_mm.transform_format = MultiMesh.TRANSFORM_3D
	_streak_mm.use_colors = true
	_streak_mm.mesh = _build_streak_mesh()
	_streak_mm.instance_count = MAX_STREAKS
	for i: int in range(MAX_STREAKS):
		_streak_mm.set_instance_color(i, COLOR_STREAK_CYAN)
	_streak_mm.visible_instance_count = 0

	_streak_mmi = MultiMeshInstance3D.new()
	_streak_mmi.name = "SpeedStreaksMultiMesh"
	_streak_mmi.multimesh = _streak_mm
	_streak_mmi.material_override = streak_mat
	_streak_mmi.custom_aabb = arena_aabb
	_streak_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streak_mmi)


func _build_puff_sphere_mesh() -> ArrayMesh:
	# Chunky low-poly flat-shaded icosphere-like puff (24 tris) for crisp retro cobblestone dust silhouettes.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r: float = 0.36
	var top := Vector3(0.0, r * 0.88, 0.0)
	var bot := Vector3(0.0, -r * 0.68, 0.0)
	var segs: int = 6
	var ring_y_hi: float = r * 0.34
	var ring_y_lo: float = -r * 0.26
	var ring_r_hi: float = r * 0.90
	var ring_r_lo: float = r * 0.98

	var hi_pts: Array[Vector3] = []
	var lo_pts: Array[Vector3] = []
	for i: int in range(segs):
		var a_hi: float = TAU * float(i) / float(segs)
		var a_lo: float = a_hi + TAU / float(segs * 2)
		var wob: float = 1.0 + 0.09 * sin(float(i) * 2.1)
		hi_pts.append(Vector3(cos(a_hi) * ring_r_hi * wob, ring_y_hi, sin(a_hi) * ring_r_hi * wob))
		lo_pts.append(Vector3(cos(a_lo) * ring_r_lo * wob, ring_y_lo, sin(a_lo) * ring_r_lo * wob))

	var col_top := Color(0.96, 0.97, 0.98)
	var col_mid := Color(0.84, 0.86, 0.88)
	var col_bot := Color(0.68, 0.70, 0.74)

	for i: int in range(segs):
		var ni: int = (i + 1) % segs
		_add_flat_tri(st, top, hi_pts[ni], hi_pts[i], col_top)
		_add_flat_tri(st, hi_pts[i], hi_pts[ni], lo_pts[i], col_mid)
		_add_flat_tri(st, lo_pts[i], hi_pts[ni], lo_pts[ni], col_mid)
		_add_flat_tri(st, bot, lo_pts[i], lo_pts[ni], col_bot)

	return st.commit()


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


func _build_streak_mesh() -> ArrayMesh:
	# Lightweight crossed-ribbon diamond needle along +Z (8 tris) for crisp mobile cyan speed streaks.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_l: float = 0.90
	var w: float = 0.048
	var tip_f := Vector3(0.0, 0.0, half_l)
	var tip_b := Vector3(0.0, 0.0, -half_l)
	var col_core := Color(0.88, 1.0, 1.0, 1.0)
	var col_tail := Color(0.28, 0.92, 1.0, 0.22)
	# Horizontal ribbon
	st.set_color(col_core); st.add_vertex(tip_f)
	st.set_color(col_core); st.add_vertex(Vector3(w, 0.0, 0.0))
	st.set_color(col_core); st.add_vertex(Vector3(-w, 0.0, 0.0))
	st.set_color(col_tail); st.add_vertex(tip_b)
	st.set_color(col_core); st.add_vertex(Vector3(-w, 0.0, 0.0))
	st.set_color(col_core); st.add_vertex(Vector3(w, 0.0, 0.0))
	# Vertical ribbon
	st.set_color(col_core); st.add_vertex(tip_f)
	st.set_color(col_core); st.add_vertex(Vector3(0.0, w, 0.0))
	st.set_color(col_core); st.add_vertex(Vector3(0.0, -w, 0.0))
	st.set_color(col_tail); st.add_vertex(tip_b)
	st.set_color(col_core); st.add_vertex(Vector3(0.0, -w, 0.0))
	st.set_color(col_core); st.add_vertex(Vector3(0.0, w, 0.0))
	return st.commit()


func _sync_multimesh_count() -> void:
	if _puff_mm != null:
		_puff_mm.visible_instance_count = active_count
	if _streak_mm != null:
		_streak_mm.visible_instance_count = streak_active_count


func prepare_warmup(front_pos: Vector3) -> void:
	var tiny := Basis.IDENTITY.scaled(Vector3.ONE * 0.002)
	if _puff_mm != null:
		_puff_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
		_puff_mm.set_instance_color(0, COLOR_PUFF_LIGHT)
		_puff_mm.visible_instance_count = maxi(active_count, 1)
	if _streak_mm != null:
		_streak_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
		_streak_mm.set_instance_color(0, COLOR_STREAK_CYAN)
		_streak_mm.visible_instance_count = maxi(streak_active_count, 1)


func finish_warmup() -> void:
	_sync_multimesh_count()


func reset_pool() -> void:
	active_count = 0
	streak_active_count = 0
	_sync_multimesh_count()


func _alloc_slot() -> int:
	if active_count < MAX_PUFFS:
		var idx: int = active_count
		active_count += 1
		return idx
	# Recycle the oldest puff cleanly so bursts always feel responsive with zero allocations.
	var oldest_idx: int = 0
	var oldest_age: float = puff_age[0]
	for i: int in range(1, MAX_PUFFS):
		if puff_age[i] > oldest_age:
			oldest_age = puff_age[i]
			oldest_idx = i
	return oldest_idx


func spawn_puff(
	pos: Vector3,
	vel: Vector3,
	base_scale: float = 1.0,
	is_alt: bool = false
) -> void:
	var idx: int = _alloc_slot()
	puff_x[idx] = pos.x
	puff_y[idx] = pos.y
	puff_z[idx] = pos.z
	puff_vx[idx] = vel.x
	puff_vy[idx] = vel.y
	puff_vz[idx] = vel.z
	puff_age[idx] = 0.0
	puff_scale[idx] = base_scale
	puff_rot[idx] = _rng.randf_range(0.0, TAU)
	puff_is_alt[idx] = 1 if is_alt else 0
	# Immediately write transform & color so newly exposed slots never flash stale positions.
	if _puff_mm != null:
		var init_s: float = maxf(base_scale * 0.42, 0.001)
		var init_ang: float = puff_rot[idx]
		var init_basis := Basis.from_euler(Vector3(init_ang * 0.4, init_ang, 0.0)).scaled(Vector3(init_s, init_s * 0.84, init_s))
		_puff_mm.set_instance_transform(idx, Transform3D(init_basis, pos))
		_puff_mm.set_instance_color(idx, COLOR_PUFF_MID if is_alt else COLOR_PUFF_LIGHT)
	_sync_multimesh_count()


func spawn_ring(world_pos: Vector3, count: int = 8, ring_radius: float = 0.44, speed: float = 3.2, scale_mult: float = 1.0) -> void:
	var n: int = clampi(count, 1, 16)
	var base_ang: float = _rng.randf_range(0.0, TAU)
	for i: int in range(n):
		var ang: float = base_ang + (float(i) / float(n)) * TAU + _rng.randf_range(-0.20, 0.20)
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		var spd: float = speed * _rng.randf_range(0.75, 1.25)
		var p := Vector3(
			world_pos.x + ca * ring_radius,
			world_pos.y + 0.14 + _rng.randf_range(0.0, 0.10),
			world_pos.z + sa * ring_radius
		)
		var v := Vector3(ca * spd, _rng.randf_range(0.55, 1.45), sa * spd)
		spawn_puff(p, v, scale_mult * _rng.randf_range(0.78, 1.18), (i & 1) == 1)


func spawn_run_puff(world_pos: Vector3, move_dir: Vector3) -> void:
	var back_x: float = -move_dir.x
	var back_z: float = -move_dir.z
	var side_x: float = -back_z
	var side_z: float = back_x
	var side_sign: float = -1.0 if (_rng.randi_range(0, 1) == 0) else 1.0
	var p := Vector3(
		world_pos.x + back_x * 0.24 + side_x * side_sign * _rng.randf_range(0.10, 0.24),
		world_pos.y + 0.10,
		world_pos.z + back_z * 0.24 + side_z * side_sign * _rng.randf_range(0.10, 0.24)
	)
	var v := Vector3(
		back_x * _rng.randf_range(0.8, 1.9) + side_x * side_sign * _rng.randf_range(0.25, 0.75),
		_rng.randf_range(0.55, 1.15),
		back_z * _rng.randf_range(0.8, 1.9) + side_z * side_sign * _rng.randf_range(0.25, 0.75)
	)
	spawn_puff(p, v, _rng.randf_range(0.52, 0.78), _rng.randi_range(0, 1) == 1)


func spawn_slide_puff(world_pos: Vector3, move_dir: Vector3) -> void:
	var back_x: float = -move_dir.x
	var back_z: float = -move_dir.z
	var side_x: float = -back_z
	var side_z: float = back_x
	var jitter: float = _rng.randf_range(-0.30, 0.30)
	var p := Vector3(
		world_pos.x + back_x * 0.38 + side_x * jitter,
		world_pos.y + 0.13,
		world_pos.z + back_z * 0.38 + side_z * jitter
	)
	var v := Vector3(
		back_x * _rng.randf_range(1.1, 2.5) + side_x * _rng.randf_range(-0.85, 0.85),
		_rng.randf_range(0.65, 1.45),
		back_z * _rng.randf_range(1.1, 2.5) + side_z * _rng.randf_range(-0.85, 0.85)
	)
	spawn_puff(p, v, _rng.randf_range(0.64, 0.96), _rng.randi_range(0, 1) == 1)


func spawn_bhop_landing_dust(world_pos: Vector3, move_dir: Vector3, speed_ratio: float) -> void:
	var dir_xz := Vector2(move_dir.x, move_dir.z)
	if dir_xz.length_squared() < 0.001:
		dir_xz = Vector2(0.0, -1.0)
	else:
		dir_xz = dir_xz.normalized()
	var back_x: float = -dir_xz.x
	var back_z: float = -dir_xz.y
	var side_x: float = -back_z
	var side_z: float = back_x
	var power: float = clampf(speed_ratio / 1.8, 0.85, 1.55)
	var count: int = 6
	for i: int in range(count):
		var spread: float = lerpf(-1.0, 1.0, float(i) / float(maxi(count - 1, 1))) + _rng.randf_range(-0.18, 0.18)
		var p := Vector3(
			world_pos.x + back_x * 0.28 + side_x * spread * 0.55,
			world_pos.y + 0.12 + _rng.randf_range(0.0, 0.08),
			world_pos.z + back_z * 0.28 + side_z * spread * 0.55
		)
		var kick: float = _rng.randf_range(2.2, 4.4) * power
		var v := Vector3(
			back_x * kick + side_x * spread * _rng.randf_range(1.2, 2.6),
			_rng.randf_range(0.55, 1.35) * power,
			back_z * kick + side_z * spread * _rng.randf_range(1.2, 2.6)
		)
		spawn_puff(p, v, _rng.randf_range(0.68, 1.05) * minf(power, 1.25), (i & 1) == 1)


func _alloc_streak_slot() -> int:
	if streak_active_count < MAX_STREAKS:
		var idx: int = streak_active_count
		streak_active_count += 1
		return idx
	var oldest_idx: int = 0
	var oldest_age: float = streak_age[0]
	for i: int in range(1, MAX_STREAKS):
		if streak_age[i] > oldest_age:
			oldest_age = streak_age[i]
			oldest_idx = i
	return oldest_idx


func spawn_speed_streak(world_pos: Vector3, move_dir: Vector3, speed_ratio: float) -> void:
	var dir_xz := Vector2(move_dir.x, move_dir.z)
	if dir_xz.length_squared() < 0.001:
		dir_xz = Vector2(0.0, -1.0)
	else:
		dir_xz = dir_xz.normalized()
	var side_x: float = -dir_xz.y
	var side_z: float = dir_xz.x
	var side_off: float = _rng.randf_range(-1.95, 1.95)
	if absf(side_off) < 0.58:
		side_off = 0.58 if side_off >= 0.0 else -0.58
	var fwd_off: float = _rng.randf_range(0.35, 2.0)
	var px: float = world_pos.x + dir_xz.x * fwd_off + side_x * side_off
	var pz: float = world_pos.z + dir_xz.y * fwd_off + side_z * side_off
	var ground_y: float = TerrainMath.get_height_at(px, pz)
	var py: float = maxf(world_pos.y + _rng.randf_range(0.16, 1.35), ground_y + 0.14)
	var p := Vector3(px, py, pz)
	var streak_spd: float = _rng.randf_range(10.0, 18.0) * clampf(speed_ratio * 0.65, 0.85, 1.8)
	var idx: int = _alloc_streak_slot()
	streak_x[idx] = p.x
	streak_y[idx] = p.y
	streak_z[idx] = p.z
	streak_vx[idx] = -dir_xz.x * streak_spd
	streak_vy[idx] = _rng.randf_range(0.05, 0.42)
	streak_vz[idx] = -dir_xz.y * streak_spd
	streak_dx[idx] = dir_xz.x
	streak_dz[idx] = dir_xz.y
	streak_age[idx] = 0.0
	streak_len[idx] = _rng.randf_range(0.85, 1.55) * clampf(speed_ratio * 0.62, 0.85, 1.65)
	streak_is_alt[idx] = 1 if (_rng.randi_range(0, 2) == 0) else 0
	if _streak_mm != null:
		var z_axis := Vector3(dir_xz.x, 0.0, dir_xz.y)
		var x_axis := Vector3(side_x, 0.0, side_z)
		var basis := Basis(x_axis, Vector3.UP, z_axis).scaled(Vector3(1.0, 1.0, streak_len[idx]))
		_streak_mm.set_instance_transform(idx, Transform3D(basis, p))
		_streak_mm.set_instance_color(idx, COLOR_STREAK_WHITE if streak_is_alt[idx] == 1 else COLOR_STREAK_CYAN)
	_sync_multimesh_count()


func _swap_pop(idx: int) -> void:
	active_count -= 1
	var last: int = active_count
	if idx < last:
		puff_x[idx] = puff_x[last]
		puff_y[idx] = puff_y[last]
		puff_z[idx] = puff_z[last]
		puff_vx[idx] = puff_vx[last]
		puff_vy[idx] = puff_vy[last]
		puff_vz[idx] = puff_vz[last]
		puff_age[idx] = puff_age[last]
		puff_scale[idx] = puff_scale[last]
		puff_rot[idx] = puff_rot[last]
		puff_is_alt[idx] = puff_is_alt[last]


func _swap_pop_streak(idx: int) -> void:
	streak_active_count -= 1
	var last: int = streak_active_count
	if idx < last:
		streak_x[idx] = streak_x[last]
		streak_y[idx] = streak_y[last]
		streak_z[idx] = streak_z[last]
		streak_vx[idx] = streak_vx[last]
		streak_vy[idx] = streak_vy[last]
		streak_vz[idx] = streak_vz[last]
		streak_dx[idx] = streak_dx[last]
		streak_dz[idx] = streak_dz[last]
		streak_age[idx] = streak_age[last]
		streak_len[idx] = streak_len[last]
		streak_is_alt[idx] = streak_is_alt[last]


func step_vfx(dt: float) -> void:
	if active_count == 0 and streak_active_count == 0:
		return

	if active_count > 0:
		var drag: float = exp(-PUFF_DRAG * dt)
		var i: int = active_count - 1
		while i >= 0:
			var next_age: float = puff_age[i] + dt
			if next_age >= PUFF_DURATION:
				_swap_pop(i)
				i -= 1
				continue

			var vx: float = puff_vx[i] * drag
			var vz: float = puff_vz[i] * drag
			# Soft initial upward lift damped smoothly so cobblestone dust hangs & settles rather than soaring.
			var vy: float = (puff_vy[i] - PUFF_RISE_GRAVITY * dt * 0.65) * exp(-2.2 * dt)
			puff_x[i] += vx * dt
			puff_y[i] += vy * dt
			puff_z[i] += vz * dt
			puff_vx[i] = vx
			puff_vy[i] = vy
			puff_vz[i] = vz
			puff_age[i] = next_age
			puff_rot[i] += dt * 1.6
			i -= 1

		if _puff_mm != null:
			for pi: int in range(active_count):
				var t: float = clampf(puff_age[pi] / PUFF_DURATION, 0.0, 1.0)
				# Expand briskly over first 22%, then taper smoothly to zero by 0.42s.
				var env: float
				if t < 0.22:
					env = lerpf(0.42, 1.15, t / 0.22)
				else:
					var fall_t: float = (t - 0.22) / 0.78
					env = 1.15 * (1.0 - fall_t * fall_t)
				var s: float = maxf(puff_scale[pi] * env, 0.001)
				var ang: float = puff_rot[pi]
				var basis := Basis.from_euler(Vector3(ang * 0.4, ang, 0.0)).scaled(Vector3(s, s * 0.84, s))
				_puff_mm.set_instance_transform(pi, Transform3D(basis, Vector3(puff_x[pi], puff_y[pi], puff_z[pi])))
				_puff_mm.set_instance_color(pi, COLOR_PUFF_MID if puff_is_alt[pi] == 1 else COLOR_PUFF_LIGHT)

	if streak_active_count > 0:
		var si: int = streak_active_count - 1
		while si >= 0:
			var s_age: float = streak_age[si] + dt
			if s_age >= STREAK_DURATION:
				_swap_pop_streak(si)
				si -= 1
				continue
			streak_x[si] += streak_vx[si] * dt
			streak_y[si] += streak_vy[si] * dt
			streak_z[si] += streak_vz[si] * dt
			streak_age[si] = s_age
			si -= 1

		if _streak_mm != null:
			for k: int in range(streak_active_count):
				var st_t: float = clampf(streak_age[k] / STREAK_DURATION, 0.0, 1.0)
				var fade: float = 1.0 - st_t * st_t
				var w_scale: float = maxf(fade, 0.05)
				var l_scale: float = maxf(streak_len[k] * lerpf(1.15, 0.55, st_t), 0.1)
				var z_axis := Vector3(streak_dx[k], 0.0, streak_dz[k])
				var x_axis := Vector3(-streak_dz[k], 0.0, streak_dx[k])
				var basis := Basis(x_axis, Vector3.UP, z_axis).scaled(Vector3(w_scale, w_scale, l_scale))
				_streak_mm.set_instance_transform(k, Transform3D(basis, Vector3(streak_x[k], streak_y[k], streak_z[k])))
				var base_col: Color = COLOR_STREAK_WHITE if streak_is_alt[k] == 1 else COLOR_STREAK_CYAN
				_streak_mm.set_instance_color(k, Color(base_col.r * fade, base_col.g * fade, base_col.b * fade, base_col.a * fade))

	_sync_multimesh_count()
