class_name VfxPool
extends Node3D

const MAX_PUFFS: int = 96
const PUFF_DURATION: float = 0.42
const PUFF_DRAG: float = 4.2
const PUFF_RISE_GRAVITY: float = 1.4

const COLOR_PUFF_LIGHT := Color(0.73, 0.75, 0.78) # #BABFC7 pale cobblestone dust
const COLOR_PUFF_MID := Color(0.56, 0.58, 0.62)   # #8F949E mid weathered stone grey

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

var _puff_mmi: MultiMeshInstance3D
var _puff_mm: MultiMesh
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


func _build_multimesh() -> void:
	var arena_aabb := AABB(Vector3(-145.0, -25.0, -145.0), Vector3(290.0, 95.0, 290.0))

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


func _sync_multimesh_count() -> void:
	if _puff_mm != null:
		_puff_mm.visible_instance_count = active_count


func prepare_warmup(front_pos: Vector3) -> void:
	if _puff_mm == null:
		return
	var tiny := Basis.IDENTITY.scaled(Vector3.ONE * 0.002)
	_puff_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
	_puff_mm.set_instance_color(0, COLOR_PUFF_LIGHT)
	_puff_mm.visible_instance_count = maxi(active_count, 1)


func finish_warmup() -> void:
	_sync_multimesh_count()


func reset_pool() -> void:
	active_count = 0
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


func step_vfx(dt: float) -> void:
	if active_count == 0:
		return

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

	_sync_multimesh_count()
