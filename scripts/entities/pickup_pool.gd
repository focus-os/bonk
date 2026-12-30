class_name PickupPool
extends Node3D

signal xp_collected(amount: int)
signal gold_collected(amount: int)
signal heart_collected(heal_fraction: float)

const MAX_GEMS: int = 300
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
const GOLD_VALUE_THRESHOLD: int = 25

# High-speed slidehop looting & trailing slipstream constants.
const SLIPSTREAM_BASE_RADIUS: float = 7.0
const SLIPSTREAM_SPEED_THRESH: float = 11.0
const SLIPSTREAM_SPEED_SCALE: float = 0.30
const SLIPSTREAM_TAIL_LEN: float = 14.0
const HOMING_MIN_SPEED: float = 24.0
const HOMING_SPEED_MULT: float = 1.45
const HOMING_SPEED_BONUS: float = 8.0

# 5-tier spatial gem merge constants (50x50 grid of 12x12 m cells over 600x600 m).
const MERGE_GRID_DIM: int = 50
const MERGE_CELL_SIZE: float = 12.0
const MERGE_HALF_EXTENT: float = 300.0
const MERGE_CELL_COUNT: int = MERGE_GRID_DIM * MERGE_GRID_DIM
const MERGE_BUCKETS_PER_CELL: int = 4
const MERGE_TRIGGER_COUNT: int = 4
const SAFETY_VALVE_COUNT: int = 270
const SUPER_GEM_XP_THRESHOLD: int = 50

# Gold-spark arc & pity heart constants.
const GOLD_ARC_DURATION: float = 0.35
const HEART_COLLECT_RADIUS: float = 5.0
const HEART_COLLECT_RADIUS_SQ: float = HEART_COLLECT_RADIUS * HEART_COLLECT_RADIUS
const HEART_HEAL_FRACTION: float = 0.33

const GEM_COLOR_T0 := Color(0.24, 0.70, 1.0)
const GEM_COLOR_T1 := Color(0.28, 0.96, 0.46)
const GEM_COLOR_T2 := Color(1.0, 0.84, 0.24)
const GEM_COLOR_T3 := Color(1.0, 0.24, 0.28)
const GEM_COLOR_T4 := Color(0.76, 0.34, 1.0)
const GEM_COLOR_CYAN := Color(0.20, 0.94, 1.0)
const GEM_COLOR_GOLD := Color(1.0, 0.835, 0.29)
const COIN_COLOR := Color(1.0, 0.86, 0.24)
const HEART_COLOR := Color(1.0, 0.20, 0.36)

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
var gem_tier: PackedByteArray = PackedByteArray()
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
var coin_arc_sx: PackedFloat32Array = PackedFloat32Array()
var coin_arc_sy: PackedFloat32Array = PackedFloat32Array()
var coin_arc_sz: PackedFloat32Array = PackedFloat32Array()
var coin_arc_t: PackedFloat32Array = PackedFloat32Array()
var gold_active_count: int = 0

# Preallocated spatial merge buffers (zero per-frame heap allocations).
var _merge_head: PackedInt32Array = PackedInt32Array()
var _merge_counts: PackedInt32Array = PackedInt32Array()
var _merge_dirty_flag: PackedByteArray = PackedByteArray()
var _merge_dirty_buckets: PackedInt32Array = PackedInt32Array()
var _merge_next: PackedInt32Array = PackedInt32Array()
var _merge_pick: PackedInt32Array = PackedInt32Array()

# One-time pity Heart drop state (reuses single hidden-by-default unshaded mesh).
var _heart_active: bool = false
var _heart_pos: Vector3 = Vector3.ZERO
var _heart_phase: float = 0.0
var _heart_mesh: MeshInstance3D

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
	gem_tier.resize(MAX_GEMS)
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
	coin_arc_sx.resize(MAX_COINS)
	coin_arc_sy.resize(MAX_COINS)
	coin_arc_sz.resize(MAX_COINS)
	coin_arc_t.resize(MAX_COINS)
	gold_active_count = 0

	var bucket_total: int = MERGE_CELL_COUNT * MERGE_BUCKETS_PER_CELL
	_merge_head.resize(bucket_total)
	_merge_head.fill(-1)
	_merge_counts.resize(bucket_total)
	_merge_counts.fill(0)
	_merge_dirty_flag.resize(bucket_total)
	_merge_dirty_flag.fill(0)
	_merge_dirty_buckets.resize(bucket_total)
	_merge_next.resize(MAX_GEMS)
	_merge_pick.resize(MERGE_TRIGGER_COUNT)


func _build_multimesh() -> void:
	var arena_aabb := AABB(Vector3(-265.0, -25.0, -265.0), Vector3(530.0, 165.0, 530.0))

	var gem_mat := StandardMaterial3D.new()
	gem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gem_mat.vertex_color_use_as_albedo = true
	# Slightly above 1.0 gives crisp emissive-style pop for all 5 gem tiers without cross-tinting.
	gem_mat.albedo_color = Color(1.38, 1.38, 1.38)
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

	var heart_mat := StandardMaterial3D.new()
	heart_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	heart_mat.albedo_color = HEART_COLOR
	heart_mat.roughness = 1.0
	heart_mat.metallic = 0.0

	_heart_mesh = MeshInstance3D.new()
	_heart_mesh.name = "PityHeartPickup"
	_heart_mesh.mesh = _build_heart_mesh()
	_heart_mesh.material_override = heart_mat
	_heart_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart_mesh.visible = false
	add_child(_heart_mesh)


func _build_heart_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 0.56, 0.0)
	var bot := Vector3(0.0, -0.58, 0.0)
	var ring: Array[Vector3] = [
		Vector3(0.0, 0.28, 0.24),
		Vector3(0.46, 0.22, 0.0),
		Vector3(0.0, 0.28, -0.24),
		Vector3(-0.46, 0.22, 0.0),
	]
	for k: int in range(4):
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 4]
		st.add_vertex(top)
		st.add_vertex(b)
		st.add_vertex(a)
		st.add_vertex(bot)
		st.add_vertex(a)
		st.add_vertex(b)
	st.generate_normals()
	return st.commit()


func _tier_for_xp(val: int) -> int:
	if val >= 500:
		return 4
	if val >= 100:
		return 3
	if val >= 25:
		return 2
	if val >= 5:
		return 1
	return 0


func _color_for_tier(tier: int) -> Color:
	match tier:
		0:
			return Color(0.20, 0.88, 1.0) # Electric Sky-Cyan
		1:
			return Color(0.22, 1.0, 0.44) # Vivid Emerald
		2:
			return Color(1.0, 0.88, 0.14) # Radiant Gold
		3:
			return Color(1.0, 0.24, 0.18) # Blazing Ruby
		_:
			return Color(0.86, 0.28, 1.0) # Neon Violet


func _scale_for_tier(tier: int) -> float:
	match tier:
		0:
			return 0.98
		1:
			return 1.12
		2:
			return 1.30
		3:
			return 1.52
		_:
			return 1.80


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
	_heart_active = false
	if _heart_mesh != null:
		_heart_mesh.visible = false
	_merge_head.fill(-1)
	_merge_counts.fill(0)
	_merge_dirty_flag.fill(0)
	_sync_multimesh_count()


func spawn_gold(x: float, z: float, value: int) -> int:
	if value <= 0:
		return -1

	if gold_active_count >= MAX_COINS:
		var best_idx: int = -1
		var best_d2: float = INF
		for i: int in range(gold_active_count):
			if coin_mag[i] == 2:
				continue
			var dx: float = coin_x[i] - x
			var dz: float = coin_z[i] - z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
		if best_idx >= 0:
			coin_val[best_idx] += value
			coin_pop_vy[best_idx] = maxf(coin_pop_vy[best_idx], 2.4)
			return best_idx
		return -1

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
	coin_arc_sx[idx] = x
	coin_arc_sy[idx] = 0.42
	coin_arc_sz[idx] = z
	coin_arc_t[idx] = 0.0
	_sync_multimesh_count()
	return idx


func spawn_gold_arc(from_pos: Vector3, _player_pos: Vector3 = Vector3.ZERO) -> int:
	var idx: int = -1
	if gold_active_count < MAX_COINS:
		idx = gold_active_count
		gold_active_count += 1
	else:
		# Reuse oldest visual arc slot if full so real coins are never overwritten.
		var oldest_t: float = -1.0
		for i: int in range(gold_active_count):
			if coin_mag[i] == 2 and coin_arc_t[i] > oldest_t:
				oldest_t = coin_arc_t[i]
				idx = i
		if idx < 0:
			return -1

	coin_x[idx] = from_pos.x
	coin_z[idx] = from_pos.z
	coin_vx[idx] = _rng.randf_range(-1.4, 1.4)
	coin_vz[idx] = _rng.randf_range(-1.4, 1.4)
	coin_pop_y[idx] = from_pos.y + 0.65
	coin_pop_vy[idx] = 0.0
	coin_val[idx] = 0
	coin_phase[idx] = _rng.randf_range(0.0, TAU)
	coin_mag[idx] = 2
	coin_mag_speed[idx] = _rng.randf_range(1.6, 2.8)
	coin_arc_sx[idx] = from_pos.x
	coin_arc_sy[idx] = from_pos.y + 0.65
	coin_arc_sz[idx] = from_pos.z
	coin_arc_t[idx] = 0.0
	_sync_multimesh_count()
	return idx


func spawn_heart(pos: Vector3) -> void:
	var hx: float = pos.x
	var hz: float = pos.z
	var max_r: float = TerrainMath.ARENA_RADIUS - 2.0
	var r_sq: float = hx * hx + hz * hz
	if r_sq > max_r * max_r:
		var s: float = max_r / sqrt(r_sq)
		hx *= s
		hz *= s
	_heart_pos = Vector3(hx, TerrainMath.get_height(hx, hz) + 0.85, hz)
	_heart_phase = 0.0
	_heart_active = true
	if _heart_mesh != null:
		_heart_mesh.position = _heart_pos
		_heart_mesh.scale = Vector3.ONE
		_heart_mesh.visible = true


func get_super_gem_positions(out_pos: PackedVector3Array) -> int:
	var max_out: int = out_pos.size()
	if max_out <= 0 or active_count <= 0:
		return 0
	var count: int = 0
	for i: int in range(active_count):
		if gem_val[i] >= SUPER_GEM_XP_THRESHOLD:
			var gx: float = gem_x[i]
			var gz: float = gem_z[i]
			out_pos[count] = Vector3(gx, TerrainMath.get_height(gx, gz), gz)
			count += 1
			if count >= max_out:
				break
	return count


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
		coin_arc_sx[idx] = coin_arc_sx[last]
		coin_arc_sy[idx] = coin_arc_sy[last]
		coin_arc_sz[idx] = coin_arc_sz[last]
		coin_arc_t[idx] = coin_arc_t[last]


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
		var merged_val: int = gem_val[best_idx] + value
		var merged_tier: int = _tier_for_xp(merged_val)
		gem_val[best_idx] = merged_val
		gem_tier[best_idx] = merged_tier
		gem_is_gold[best_idx] = 1 if merged_tier >= 2 else 0
		gem_pop_vy[best_idx] = maxf(gem_pop_vy[best_idx], 2.6)
		return best_idx

	var idx: int = active_count
	active_count += 1
	var angle: float = _rng.randf_range(0.0, TAU)
	var pop_spd: float = _rng.randf_range(2.2, 4.4)
	var tier: int = _tier_for_xp(value)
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
	gem_tier[idx] = tier
	gem_is_gold[idx] = 1 if tier >= 2 else 0
	_sync_multimesh_count()
	return idx


func magnet_all_gems() -> int:
	var latched: int = 0
	for i: int in range(active_count):
		if gem_mag[i] == 0:
			gem_mag[i] = 1
			gem_mag_speed[i] = maxf(gem_mag_speed[i], HOMING_MIN_SPEED)
			latched += 1
	return latched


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
		gem_tier[idx] = gem_tier[last]


func _run_spatial_gem_merge(player_pos: Vector3) -> void:
	if active_count < MERGE_TRIGGER_COUNT:
		return

	var dirty_count: int = 0
	var tombstones: bool = false

	# Insert non-homing Tier 0..3 gems into 50x50 (12x12 m) buckets; cascade 4-to-1 merges immediately.
	for i: int in range(active_count):
		if gem_mag[i] != 0 or gem_val[i] <= 0:
			continue
		var cur_idx: int = i
		var cur_tier: int = int(gem_tier[cur_idx])
		while cur_tier < MERGE_BUCKETS_PER_CELL:
			var cx_i: int = clampi(int((gem_x[cur_idx] + MERGE_HALF_EXTENT) / MERGE_CELL_SIZE), 0, MERGE_GRID_DIM - 1)
			var cz_i: int = clampi(int((gem_z[cur_idx] + MERGE_HALF_EXTENT) / MERGE_CELL_SIZE), 0, MERGE_GRID_DIM - 1)
			var bucket: int = (cz_i * MERGE_GRID_DIM + cx_i) * MERGE_BUCKETS_PER_CELL + cur_tier

			if _merge_dirty_flag[bucket] == 0:
				_merge_dirty_flag[bucket] = 1
				_merge_dirty_buckets[dirty_count] = bucket
				dirty_count += 1

			_merge_next[cur_idx] = _merge_head[bucket]
			_merge_head[bucket] = cur_idx
			var cnt: int = _merge_counts[bucket] + 1
			_merge_counts[bucket] = cnt

			if cnt < MERGE_TRIGGER_COUNT:
				break

			# Pop 4 gems from bucket and merge into 1 Tier k+1 gem at centroid with summed XP.
			var head_idx: int = _merge_head[bucket]
			var sum_x: float = 0.0
			var sum_z: float = 0.0
			var sum_py: float = 0.0
			var sum_xp: int = 0
			for p: int in range(MERGE_TRIGGER_COUNT):
				_merge_pick[p] = head_idx
				head_idx = _merge_next[head_idx]
				var gidx: int = _merge_pick[p]
				sum_x += gem_x[gidx]
				sum_z += gem_z[gidx]
				sum_py += gem_pop_y[gidx]
				sum_xp += gem_val[gidx]
			_merge_head[bucket] = head_idx
			_merge_counts[bucket] = cnt - MERGE_TRIGGER_COUNT

			var keep: int = _merge_pick[0]
			for p: int in range(1, MERGE_TRIGGER_COUNT):
				gem_val[_merge_pick[p]] = 0
			tombstones = true

			var new_tier: int = mini(maxi(cur_tier + 1, _tier_for_xp(sum_xp)), MERGE_BUCKETS_PER_CELL)
			gem_x[keep] = sum_x * 0.25
			gem_z[keep] = sum_z * 0.25
			gem_vx[keep] = 0.0
			gem_vz[keep] = 0.0
			gem_pop_y[keep] = minf(sum_py * 0.25, 0.35)
			gem_pop_vy[keep] = 2.8
			gem_val[keep] = sum_xp
			gem_tier[keep] = new_tier
			gem_is_gold[keep] = 1 if new_tier >= 2 else 0

			cur_idx = keep
			cur_tier = new_tier

	for d: int in range(dirty_count):
		var b: int = _merge_dirty_buckets[d]
		_merge_head[b] = -1
		_merge_counts[b] = 0
		_merge_dirty_flag[b] = 0

	if tombstones:
		var ri: int = active_count - 1
		while ri >= 0:
			if gem_val[ri] <= 0:
				_swap_pop(ri)
			ri -= 1

	# Global safety valve: fold farthest non-homing Tier 0-2 gem into nearest Tier 3/4 gem (0% XP loss).
	while active_count >= SAFETY_VALVE_COUNT:
		var far_idx: int = -1
		var far_d2: float = -1.0
		for i: int in range(active_count):
			if gem_mag[i] != 0 or gem_tier[i] >= 3:
				continue
			var dx: float = gem_x[i] - player_pos.x
			var dz: float = gem_z[i] - player_pos.z
			var d2: float = dx * dx + dz * dz
			if d2 > far_d2:
				far_d2 = d2
				far_idx = i
		if far_idx < 0:
			break

		var fx: float = gem_x[far_idx]
		var fz: float = gem_z[far_idx]
		var target_idx: int = -1
		var target_d2: float = INF
		for j: int in range(active_count):
			if j == far_idx or gem_tier[j] < 3:
				continue
			var tdx: float = gem_x[j] - fx
			var tdz: float = gem_z[j] - fz
			var td2: float = tdx * tdx + tdz * tdz
			if td2 < target_d2:
				target_d2 = td2
				target_idx = j
		if target_idx < 0:
			# Fallback if no Tier 3/4 gem exists yet: fold into nearest other non-homing gem.
			for j: int in range(active_count):
				if j == far_idx or gem_mag[j] != 0:
					continue
				var tdx: float = gem_x[j] - fx
				var tdz: float = gem_z[j] - fz
				var td2: float = tdx * tdx + tdz * tdz
				if td2 < target_d2:
					target_d2 = td2
					target_idx = j
		if target_idx < 0:
			break

		var combined_xp: int = gem_val[target_idx] + gem_val[far_idx]
		var combined_tier: int = _tier_for_xp(combined_xp)
		gem_val[target_idx] = combined_xp
		gem_tier[target_idx] = combined_tier
		gem_is_gold[target_idx] = 1 if combined_tier >= 2 else 0
		_swap_pop(far_idx)


func step_pickups(
	delta: float,
	player_pos: Vector3,
	pickup_radius: float,
	horiz_speed: float = 0.0,
	vel_xz: Vector2 = Vector2.ZERO
) -> void:
	if _heart_active:
		_heart_phase += delta * 4.0
		var hdx: float = player_pos.x - _heart_pos.x
		var hdz: float = player_pos.z - _heart_pos.z
		if (hdx * hdx + hdz * hdz) <= HEART_COLLECT_RADIUS_SQ:
			_heart_active = false
			if _heart_mesh != null:
				_heart_mesh.visible = false
			heart_collected.emit(HEART_HEAL_FRACTION)
		elif _heart_mesh != null:
			var pulse: float = 1.0 + sin(_heart_phase * 1.8) * 0.12
			_heart_mesh.position = Vector3(_heart_pos.x, _heart_pos.y + sin(_heart_phase) * 0.16, _heart_pos.z)
			_heart_mesh.rotation.y += delta * 2.4
			_heart_mesh.scale = Vector3(pulse, pulse, pulse)

	if active_count == 0 and gold_active_count == 0:
		return

	var pickup_range_mult: float = maxf(pickup_radius / maxf(UpgradeConfig.BASE_PICKUP_RADIUS, 0.1), 0.25)
	var r_eff: float = (SLIPSTREAM_BASE_RADIUS + SLIPSTREAM_SPEED_SCALE * maxf(0.0, horiz_speed - SLIPSTREAM_SPEED_THRESH)) * pickup_range_mult
	var r_eff_sq: float = r_eff * r_eff
	var v_home: float = maxf(HOMING_MIN_SPEED, HOMING_SPEED_MULT * horiz_speed + HOMING_SPEED_BONUS)

	var vel_sq: float = vel_xz.x * vel_xz.x + vel_xz.y * vel_xz.y
	var has_tail: bool = vel_sq > 0.01
	var seg_x: float = 0.0
	var seg_z: float = 0.0
	var seg_len_sq: float = 0.0
	if has_tail:
		var inv_vel: float = 1.0 / sqrt(vel_sq)
		seg_x = -vel_xz.x * inv_vel * SLIPSTREAM_TAIL_LEN
		seg_z = -vel_xz.y * inv_vel * SLIPSTREAM_TAIL_LEN
		seg_len_sq = seg_x * seg_x + seg_z * seg_z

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

		if gem_mag[i] == 0:
			var cp_dist_sq: float = dist_sq
			if has_tail:
				var ap_x: float = gx - player_pos.x
				var ap_z: float = gz - player_pos.z
				var t_seg: float = clampf((ap_x * seg_x + ap_z * seg_z) / seg_len_sq, 0.0, 1.0)
				var qx: float = player_pos.x + seg_x * t_seg - gx
				var qz: float = player_pos.z + seg_z * t_seg - gz
				cp_dist_sq = qx * qx + qz * qz
			if cp_dist_sq <= r_eff_sq:
				# Permanently latch sticky homing (never un-latches over cliffs).
				gem_mag[i] = 1
				gem_mag_speed[i] = v_home

		if gem_mag[i] == 1:
			var speed: float = v_home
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
			var target_py: float = maxf(0.45, player_pos.y - TerrainMath.get_height(gx, gz) + 0.45)
			gem_pop_y[i] = lerpf(gem_pop_y[i], target_py, 1.0 - exp(-10.0 * delta))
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

	_run_spatial_gem_merge(player_pos)

	if _gem_mm != null:
		for gi: int in range(active_count):
			var px: float = gem_x[gi]
			var pz: float = gem_z[gi]
			var ph: float = gem_phase[gi]
			var tier: int = int(gem_tier[gi])
			var ground_y: float = TerrainMath.get_height(px, pz)
			var bob: float = sin(ph) * 0.14
			var scale_val: float = _scale_for_tier(tier)
			var basis := Basis.from_euler(Vector3(0.0, ph * 0.95, 0.16)).scaled(Vector3(scale_val, scale_val, scale_val))
			_gem_mm.set_instance_transform(gi, Transform3D(basis, Vector3(px, ground_y + GEM_BASE_HEIGHT + gem_pop_y[gi] + bob, pz)))
			_gem_mm.set_instance_color(gi, _color_for_tier(tier))

	var ci: int = gold_active_count - 1
	while ci >= 0:
		var cmode: int = int(coin_mag[ci])
		if cmode == 2:
			var t_next: float = coin_arc_t[ci] + delta
			if t_next >= GOLD_ARC_DURATION:
				_swap_pop_coin(ci)
				ci -= 1
				continue
			coin_arc_t[ci] = t_next
			var u: float = t_next / GOLD_ARC_DURATION
			var inv_u: float = 1.0 - u
			var arc_h: float = coin_mag_speed[ci] * 4.0 * u * inv_u
			coin_x[ci] = lerpf(coin_arc_sx[ci], player_pos.x, u) + coin_vx[ci] * u * inv_u
			coin_z[ci] = lerpf(coin_arc_sz[ci], player_pos.z, u) + coin_vz[ci] * u * inv_u
			coin_pop_y[ci] = lerpf(coin_arc_sy[ci], player_pos.y + 1.1, u) + arc_h
			coin_phase[ci] += delta * 14.0
			ci -= 1
			continue

		var cx: float = coin_x[ci]
		var cz: float = coin_z[ci]
		var cdx: float = player_pos.x - cx
		var cdz: float = player_pos.z - cz
		var cdist_sq: float = cdx * cdx + cdz * cdz

		if cmode == 0:
			var ccp_dist_sq: float = cdist_sq
			if has_tail:
				var cap_x: float = cx - player_pos.x
				var cap_z: float = cz - player_pos.z
				var ct_seg: float = clampf((cap_x * seg_x + cap_z * seg_z) / seg_len_sq, 0.0, 1.0)
				var cqx: float = player_pos.x + seg_x * ct_seg - cx
				var cqz: float = player_pos.z + seg_z * ct_seg - cz
				ccp_dist_sq = cqx * cqx + cqz * cqz
			if ccp_dist_sq <= r_eff_sq:
				coin_mag[ci] = 1
				cmode = 1
				coin_mag_speed[ci] = v_home

		if cmode == 1:
			var cspeed: float = v_home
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
			var c_target_py: float = maxf(0.45, player_pos.y - TerrainMath.get_height(cx, cz) + 0.45)
			coin_pop_y[ci] = lerpf(coin_pop_y[ci], c_target_py, 1.0 - exp(-10.0 * delta))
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
		coin_phase[ci] += delta * (8.5 if cmode == 1 else 4.2)
		ci -= 1

	if _coin_mm != null:
		for gci: int in range(gold_active_count):
			var cpx: float = coin_x[gci]
			var cpz: float = coin_z[gci]
			var cph: float = coin_phase[gci]
			var cbasis := Basis.from_euler(Vector3(0.0, cph * 1.15, 0.0))
			if coin_mag[gci] == 2:
				var arc_s: float = 0.78
				cbasis = cbasis.scaled(Vector3(arc_s, arc_s, arc_s))
				_coin_mm.set_instance_transform(gci, Transform3D(cbasis, Vector3(cpx, coin_pop_y[gci], cpz)))
			else:
				var cground_y: float = TerrainMath.get_height(cpx, cpz)
				var cbob: float = sin(cph) * 0.12
				_coin_mm.set_instance_transform(gci, Transform3D(cbasis, Vector3(cpx, cground_y + COIN_BASE_HEIGHT + coin_pop_y[gci] + cbob, cpz)))

	_sync_multimesh_count()
