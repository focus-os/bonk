class_name PickupPool
extends Node3D

signal xp_collected(amount: int)
signal gold_collected(amount: int)

const MAX_GEMS: int = 400
const MAX_COINS: int = 240
const GEM_BASE_HEIGHT: float = 0.52
const COIN_BASE_HEIGHT: float = 0.44
const COLLECT_RADIUS: float = 1.25
const COLLECT_RADIUS_SQ: float = COLLECT_RADIUS * COLLECT_RADIUS
const POP_GRAVITY: float = -18.0
const POP_DRAG: float = 5.5
const MAGNET_ACCEL: float = 54.0
const MAGNET_MIN_SPEED: float = 11.0
const MAGNET_MAX_SPEED: float = 34.0
const GOLD_VALUE_THRESHOLD: int = 10

const GEM_COLOR_CYAN := Color(0.20, 0.94, 1.0)
const GEM_COLOR_GOLD := Color(1.0, 0.835, 0.29)
const COIN_COLOR := Color(1.0, 0.86, 0.24)

var gem_x: PackedFloat32Array = PackedFloat32Array()
var gem_z: PackedFloat32Array = PackedFloat32Array()
var gem_vx: PackedFloat32Array = PackedFloat32Array()
var gem_vz: PackedFloat32Array = PackedFloat32Array()
var gem_pop_y: PackedFloat32Array = PackedFloat32Array()
var gem_pop_vy: PackedFloat32Array = PackedFloat32Array()
var gem_val: PackedInt32Array = PackedInt32Array()
var gem_phase: PackedFloat32Array = PackedFloat32Array()
var gem_mag: PackedByteArray = PackedByteArray()
var gem_mag_speed: PackedFloat32Array = PackedFloat32Array()
var gem_is_gold: PackedByteArray = PackedByteArray()
var active_count: int = 0

var coin_x: PackedFloat32Array = PackedFloat32Array()
var coin_z: PackedFloat32Array = PackedFloat32Array()
var coin_vx: PackedFloat32Array = PackedFloat32Array()
var coin_vz: PackedFloat32Array = PackedFloat32Array()
var coin_pop_y: PackedFloat32Array = PackedFloat32Array()
var coin_pop_vy: PackedFloat32Array = PackedFloat32Array()
var coin_val: PackedInt32Array = PackedInt32Array()
var coin_phase: PackedFloat32Array = PackedFloat32Array()
var coin_mag: PackedByteArray = PackedByteArray()
var coin_mag_speed: PackedFloat32Array = PackedFloat32Array()
var gold_active_count: int = 0

var _gem_mmi: MultiMeshInstance3D
var _gem_mm: MultiMesh
var _coin_mmi: MultiMeshInstance3D
var _coin_mm: MultiMesh
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_allocate()


func _ready() -> void:
	_rng.seed = 202613
	_build_multimesh()
	_sync_multimesh_count()


func _allocate() -> void:
	gem_x.resize(MAX_GEMS)
	gem_z.resize(MAX_GEMS)
	gem_vx.resize(MAX_GEMS)
	gem_vz.resize(MAX_GEMS)
	gem_pop_y.resize(MAX_GEMS)
	gem_pop_vy.resize(MAX_GEMS)
	gem_val.resize(MAX_GEMS)
	gem_phase.resize(MAX_GEMS)
	gem_mag.resize(MAX_GEMS)
	gem_mag_speed.resize(MAX_GEMS)
	gem_is_gold.resize(MAX_GEMS)
	active_count = 0

	coin_x.resize(MAX_COINS)
	coin_z.resize(MAX_COINS)
	coin_vx.resize(MAX_COINS)
	coin_vz.resize(MAX_COINS)
	coin_pop_y.resize(MAX_COINS)
	coin_pop_vy.resize(MAX_COINS)
	coin_val.resize(MAX_COINS)
	coin_phase.resize(MAX_COINS)
	coin_mag.resize(MAX_COINS)
	coin_mag_speed.resize(MAX_COINS)
	gold_active_count = 0


func _build_multimesh() -> void:
	var arena_aabb := AABB(Vector3(-265.0, -25.0, -265.0), Vector3(530.0, 165.0, 530.0))

	var gem_mat := StandardMaterial3D.new()
	gem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gem_mat.vertex_color_use_as_albedo = true
	# Slightly above 1.0 gives crisp emissive-style pop for both cyan and gold crystals without cross-tinting.
	gem_mat.albedo_color = Color(1.22, 1.22, 1.22)
	gem_mat.roughness = 1.0
	gem_mat.metallic = 0.0

	_gem_mm = MultiMesh.new()
	_gem_mm.transform_format = MultiMesh.TRANSFORM_3D
	_gem_mm.use_colors = true
	_gem_mm.mesh = _build_gem_mesh()
	_gem_mm.instance_count = MAX_GEMS
	_gem_mm.visible_instance_count = 0

	_gem_mmi = MultiMeshInstance3D.new()
	_gem_mmi.name = "XpGemsMultiMesh"
	_gem_mmi.multimesh = _gem_mm
	_gem_mmi.material_override = gem_mat
	_gem_mmi.custom_aabb = arena_aabb
	_gem_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gem_mmi)

	var coin_mat := StandardMaterial3D.new()
	coin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coin_mat.vertex_color_use_as_albedo = true
	coin_mat.albedo_color = Color(1.18, 1.12, 0.90)
	coin_mat.roughness = 1.0
	coin_mat.metallic = 0.0

	_coin_mm = MultiMesh.new()
	_coin_mm.transform_format = MultiMesh.TRANSFORM_3D
	_coin_mm.mesh = _build_coin_mesh()
	_coin_mm.instance_count = MAX_COINS
	_coin_mm.visible_instance_count = 0

	_coin_mmi = MultiMeshInstance3D.new()
	_coin_mmi.name = "GoldCoinsMultiMesh"
	_coin_mmi.multimesh = _coin_mm
	_coin_mmi.material_override = coin_mat
	_coin_mmi.custom_aabb = arena_aabb
	_coin_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coin_mmi)


func _build_gem_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var top := Vector3(0.0, 0.44, 0.0)
	var bot := Vector3(0.0, -0.44, 0.0)
	var r: float = 0.29
	var p0 := Vector3(r, 0.0, 0.0)
	var p1 := Vector3(0.0, 0.0, r)
	var p2 := Vector3(-r, 0.0, 0.0)
	var p3 := Vector3(0.0, 0.0, -r)

	# Crisp facet shading baked into neutral grayscale vertex colors so cyan/gold glow sharply.
	_add_gem_tri(st, top, p1, p0, Color(1.0, 1.0, 1.0))
	_add_gem_tri(st, top, p2, p1, Color(0.84, 0.84, 0.84))
	_add_gem_tri(st, top, p3, p2, Color(0.96, 0.96, 0.96))
	_add_gem_tri(st, top, p0, p3, Color(0.76, 0.76, 0.76))

	_add_gem_tri(st, bot, p0, p1, Color(0.72, 0.72, 0.72))
	_add_gem_tri(st, bot, p1, p2, Color(0.60, 0.60, 0.60))
	_add_gem_tri(st, bot, p2, p3, Color(0.70, 0.70, 0.70))
	_add_gem_tri(st, bot, p3, p0, Color(0.56, 0.56, 0.56))

	return st.commit()


func _add_gem_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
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


func _build_coin_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs: int = 8
	var r: float = 0.28
	var half_t: float = 0.06
	var f_center := Vector3(0.0, 0.0, half_t)
	var b_center := Vector3(0.0, 0.0, -half_t)
	var col_face := Color(1.0, 0.86, 0.20)
	var col_rim := Color(0.86, 0.62, 0.08)
	var col_hi := Color(1.0, 0.96, 0.56)

	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var f0 := Vector3(cos(a0) * r, sin(a0) * r, half_t)
		var f1 := Vector3(cos(a1) * r, sin(a1) * r, half_t)
		var b0 := Vector3(cos(a0) * r, sin(a0) * r, -half_t)
		var b1 := Vector3(cos(a1) * r, sin(a1) * r, -half_t)
		var fc: Color = col_hi if (i % 4 == 0) else col_face
		_add_gem_tri(st, f_center, f0, f1, fc)
		_add_gem_tri(st, b_center, b1, b0, col_face)
		_add_gem_tri(st, f0, b0, b1, col_rim)
		_add_gem_tri(st, f0, b1, f1, col_rim)

	return st.commit()


func _sync_multimesh_count() -> void:
	if _gem_mm != null:
		_gem_mm.visible_instance_count = active_count
	if _coin_mm != null:
		_coin_mm.visible_instance_count = gold_active_count


func prepare_warmup(front_pos: Vector3) -> void:
	var tiny := Basis.IDENTITY.scaled(Vector3.ONE * 0.002)
	if _gem_mm != null:
		_gem_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
		_gem_mm.set_instance_color(0, GEM_COLOR_CYAN)
		_gem_mm.visible_instance_count = maxi(active_count, 1)
	if _coin_mm != null:
		_coin_mm.set_instance_transform(0, Transform3D(tiny, front_pos))
		_coin_mm.visible_instance_count = maxi(gold_active_count, 1)


func finish_warmup() -> void:
	_sync_multimesh_count()


func reset_pool() -> void:
	active_count = 0
	gold_active_count = 0
	_sync_multimesh_count()


func spawn_gold(x: float, z: float, value: int) -> int:
	if value <= 0:
		return -1

	if gold_active_count >= MAX_COINS:
		var best_idx: int = 0
		var best_d2: float = INF
		for i: int in range(gold_active_count):
			var dx: float = coin_x[i] - x
			var dz: float = coin_z[i] - z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
		coin_val[best_idx] += value
		coin_pop_vy[best_idx] = maxf(coin_pop_vy[best_idx], 2.4)
		return best_idx

	var idx: int = gold_active_count
	gold_active_count += 1
	var angle: float = _rng.randf_range(0.0, TAU)
	var pop_spd: float = _rng.randf_range(2.6, 5.0)
	coin_x[idx] = x
	coin_z[idx] = z
	coin_vx[idx] = cos(angle) * pop_spd
	coin_vz[idx] = sin(angle) * pop_spd
	coin_pop_y[idx] = 0.42
	coin_pop_vy[idx] = _rng.randf_range(4.8, 6.8)
	coin_val[idx] = value
	coin_phase[idx] = _rng.randf_range(0.0, TAU)
	coin_mag[idx] = 0
	coin_mag_speed[idx] = 0.0
	_sync_multimesh_count()
	return idx


func _swap_pop_coin(idx: int) -> void:
	gold_active_count -= 1
	var last: int = gold_active_count
	if idx < last:
		coin_x[idx] = coin_x[last]
		coin_z[idx] = coin_z[last]
		coin_vx[idx] = coin_vx[last]
		coin_vz[idx] = coin_vz[last]
		coin_pop_y[idx] = coin_pop_y[last]
		coin_pop_vy[idx] = coin_pop_vy[last]
		coin_val[idx] = coin_val[last]
		coin_phase[idx] = coin_phase[last]
		coin_mag[idx] = coin_mag[last]
		coin_mag_speed[idx] = coin_mag_speed[last]


func spawn_xp(x: float, z: float, value: int) -> int:
	if value <= 0:
		return -1

	# If pool is full, merge value into the closest existing gem so XP is never lost.
	if active_count >= MAX_GEMS:
		var best_idx: int = 0
		var best_d2: float = INF
		for i: int in range(active_count):
			var dx: float = gem_x[i] - x
			var dz: float = gem_z[i] - z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
		gem_val[best_idx] += value
		gem_is_gold[best_idx] = 1
		gem_pop_vy[best_idx] = maxf(gem_pop_vy[best_idx], 2.6)
		return best_idx

	var idx: int = active_count
	active_count += 1
	var angle: float = _rng.randf_range(0.0, TAU)
	var pop_spd: float = _rng.randf_range(2.2, 4.4)
	gem_x[idx] = x
	gem_z[idx] = z
	gem_vx[idx] = cos(angle) * pop_spd
	gem_vz[idx] = sin(angle) * pop_spd
	gem_pop_y[idx] = 0.35
	gem_pop_vy[idx] = _rng.randf_range(4.2, 6.2)
	gem_val[idx] = value
	gem_phase[idx] = _rng.randf_range(0.0, TAU)
	gem_mag[idx] = 0
	gem_mag_speed[idx] = 0.0
	gem_is_gold[idx] = 1 if value >= GOLD_VALUE_THRESHOLD else 0
	_sync_multimesh_count()
	return idx


func _swap_pop(idx: int) -> void:
	active_count -= 1
	var last: int = active_count
	if idx < last:
		gem_x[idx] = gem_x[last]
		gem_z[idx] = gem_z[last]
		gem_vx[idx] = gem_vx[last]
		gem_vz[idx] = gem_vz[last]
		gem_pop_y[idx] = gem_pop_y[last]
		gem_pop_vy[idx] = gem_pop_vy[last]
		gem_val[idx] = gem_val[last]
		gem_phase[idx] = gem_phase[last]
		gem_mag[idx] = gem_mag[last]
		gem_mag_speed[idx] = gem_mag_speed[last]
		gem_is_gold[idx] = gem_is_gold[last]


func step_pickups(delta: float, player_pos: Vector3, pickup_radius: float) -> void:
	if active_count == 0 and gold_active_count == 0:
		return

	var pickup_r_sq: float = pickup_radius * pickup_radius
	var drag_factor: float = exp(-POP_DRAG * delta)
	var max_arena_r: float = TerrainMath.ARENA_RADIUS - 1.5
	var max_arena_r_sq: float = max_arena_r * max_arena_r

	var i: int = active_count - 1
	while i >= 0:
		var gx: float = gem_x[i]
		var gz: float = gem_z[i]
		var dx: float = player_pos.x - gx
		var dz: float = player_pos.z - gz
		var dist_sq: float = dx * dx + dz * dz

		if gem_mag[i] == 0 and dist_sq <= pickup_r_sq:
			gem_mag[i] = 1
			gem_mag_speed[i] = MAGNET_MIN_SPEED

		if gem_mag[i] == 1:
			var speed: float = minf(gem_mag_speed[i] + MAGNET_ACCEL * delta, MAGNET_MAX_SPEED)
			gem_mag_speed[i] = speed
			var dist: float = sqrt(maxf(dist_sq, 0.0001))
			var step_dist: float = speed * delta
			if dist_sq <= COLLECT_RADIUS_SQ or step_dist >= dist:
				var gained: int = gem_val[i]
				_swap_pop(i)
				xp_collected.emit(gained)
				i -= 1
				continue
			gx += (dx / dist) * step_dist
			gz += (dz / dist) * step_dist
			gem_pop_y[i] = lerpf(gem_pop_y[i], 0.45, 1.0 - exp(-10.0 * delta))
			gem_pop_vy[i] = 0.0
		else:
			var vx: float = gem_vx[i] * drag_factor
			var vz: float = gem_vz[i] * drag_factor
			gx += vx * delta
			gz += vz * delta
			gem_vx[i] = vx
			gem_vz[i] = vz

			var py: float = gem_pop_y[i]
			var pvy: float = gem_pop_vy[i]
			if py > 0.0 or pvy > 0.0:
				pvy += POP_GRAVITY * delta
				py += pvy * delta
				if py <= 0.0:
					py = 0.0
					pvy = 0.0
				gem_pop_y[i] = py
				gem_pop_vy[i] = pvy

			var r_sq: float = gx * gx + gz * gz
			if r_sq > max_arena_r_sq:
				var clamp_s: float = max_arena_r / sqrt(r_sq)
				gx *= clamp_s
				gz *= clamp_s

		gem_x[i] = gx
		gem_z[i] = gz
		gem_phase[i] += delta * (7.0 if gem_mag[i] == 1 else 3.4)
		i -= 1

	if _gem_mm != null:
		for gi: int in range(active_count):
			var px: float = gem_x[gi]
			var pz: float = gem_z[gi]
			var ph: float = gem_phase[gi]
			var is_gold: bool = gem_is_gold[gi] == 1
			var ground_y: float = TerrainMath.get_height(px, pz)
			var bob: float = sin(ph) * 0.14
			var scale_val: float = 1.28 if is_gold else 0.94
			var basis := Basis.from_euler(Vector3(0.0, ph * 0.95, 0.16)).scaled(Vector3(scale_val, scale_val, scale_val))
			_gem_mm.set_instance_transform(gi, Transform3D(basis, Vector3(px, ground_y + GEM_BASE_HEIGHT + gem_pop_y[gi] + bob, pz)))
			_gem_mm.set_instance_color(gi, GEM_COLOR_GOLD if is_gold else GEM_COLOR_CYAN)

	var ci: int = gold_active_count - 1
	while ci >= 0:
		var cx: float = coin_x[ci]
		var cz: float = coin_z[ci]
		var cdx: float = player_pos.x - cx
		var cdz: float = player_pos.z - cz
		var cdist_sq: float = cdx * cdx + cdz * cdz

		if coin_mag[ci] == 0 and cdist_sq <= pickup_r_sq:
			coin_mag[ci] = 1
			coin_mag_speed[ci] = MAGNET_MIN_SPEED

		if coin_mag[ci] == 1:
			var cspeed: float = minf(coin_mag_speed[ci] + MAGNET_ACCEL * delta, MAGNET_MAX_SPEED)
			coin_mag_speed[ci] = cspeed
			var cdist: float = sqrt(maxf(cdist_sq, 0.0001))
			var cstep: float = cspeed * delta
			if cdist_sq <= COLLECT_RADIUS_SQ or cstep >= cdist:
				var cgained: int = coin_val[ci]
				_swap_pop_coin(ci)
				gold_collected.emit(cgained)
				ci -= 1
				continue
			cx += (cdx / cdist) * cstep
			cz += (cdz / cdist) * cstep
			coin_pop_y[ci] = lerpf(coin_pop_y[ci], 0.45, 1.0 - exp(-10.0 * delta))
			coin_pop_vy[ci] = 0.0
		else:
			var cvx: float = coin_vx[ci] * drag_factor
			var cvz: float = coin_vz[ci] * drag_factor
			cx += cvx * delta
			cz += cvz * delta
			coin_vx[ci] = cvx
			coin_vz[ci] = cvz

			var cpy: float = coin_pop_y[ci]
			var cpvy: float = coin_pop_vy[ci]
			if cpy > 0.0 or cpvy > 0.0:
				cpvy += POP_GRAVITY * delta
				cpy += cpvy * delta
				if cpy <= 0.0:
					cpy = 0.0
					cpvy = 0.0
				coin_pop_y[ci] = cpy
				coin_pop_vy[ci] = cpvy

			var cr_sq: float = cx * cx + cz * cz
			if cr_sq > max_arena_r_sq:
				var cclamp: float = max_arena_r / sqrt(cr_sq)
				cx *= cclamp
				cz *= cclamp

		coin_x[ci] = cx
		coin_z[ci] = cz
		coin_phase[ci] += delta * (8.5 if coin_mag[ci] == 1 else 4.2)
		ci -= 1

	if _coin_mm != null:
		for gci: int in range(gold_active_count):
			var cpx: float = coin_x[gci]
			var cpz: float = coin_z[gci]
			var cph: float = coin_phase[gci]
			var cground_y: float = TerrainMath.get_height(cpx, cpz)
			var cbob: float = sin(cph) * 0.12
			var cbasis := Basis.from_euler(Vector3(0.0, cph * 1.15, 0.0))
			_coin_mm.set_instance_transform(gci, Transform3D(cbasis, Vector3(cpx, cground_y + COIN_BASE_HEIGHT + coin_pop_y[gci] + cbob, cpz)))

	_sync_multimesh_count()
