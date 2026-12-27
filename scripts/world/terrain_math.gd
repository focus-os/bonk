class_name TerrainMath
extends RefCounted

const GRID_SIZE: int = 18
const TILE_SIZE: float = 20.0
const HALF_WORLD: float = float(GRID_SIZE) * TILE_SIZE * 0.5 # 180.0m (360m x 360m arena)
const ARENA_RADIUS: float = HALF_WORLD # 180.0m (inscribed inside 360x360m square grid)
const STEP_HEIGHT: float = 6.0 # atan(6.0 / 20.0) = 16.70 deg long surfable slope
const MIN_TIER: int = 0
const MAX_TIER: int = 4 # 5 elevation tiers (0..4) -> 24.0m total valley depth
const SKIRT_DEPTH: float = 12.0
const DEFAULT_SEED: int = 141041
const UNDULATION_AMP: float = 0.9 # +/- 0.9m gentle low-frequency world noise

# Ramp ascent direction constants:
# 0 = flat, 1 = Ramp-N (-Z), 2 = Ramp-S (+Z), 3 = Ramp-E (+X), 4 = Ramp-W (-X).
const RAMP_FLAT: int = 0
const RAMP_N: int = 1
const RAMP_S: int = 2
const RAMP_E: int = 3
const RAMP_W: int = 4

# Compatibility aliases for existing call sites.
const RAMP_NEG_Z: int = RAMP_N
const RAMP_POS_Z: int = RAMP_S
const RAMP_POS_X: int = RAMP_E
const RAMP_NEG_X: int = RAMP_W

# Cardinal neighbor offsets matching ramp direction indices 1..4 (N=-Z, S=+Z, E=+X, W=-X).
const _DIR_DX: Array[int] = [0, 0, 0, 1, -1]
const _DIR_DZ: Array[int] = [0, -1, 1, 0, 0]
const _DIR_OPP: Array[int] = [0, 2, 1, 4, 3]

# Central 2x2 flat spawn meadow covering tiles [8..9, 8..9]; world (0, 0) is its exact center.
const SPAWN_GX_MIN: int = 8
const SPAWN_GX_MAX: int = 9
const SPAWN_GZ_MIN: int = 8
const SPAWN_GZ_MAX: int = 9
const SPAWN_TIER: int = 2

static var _initialized: bool = false
static var _seed: int = DEFAULT_SEED
static var _tiers: PackedInt32Array = PackedInt32Array()
static var _ramp_dir: PackedInt32Array = PackedInt32Array()
static var _path_mask: PackedByteArray = PackedByteArray()
static var _valley_mask: PackedByteArray = PackedByteArray()
static var _protected_mask: PackedByteArray = PackedByteArray()
static var _clearing_mask: PackedByteArray = PackedByteArray()
static var _h_nw: PackedFloat32Array = PackedFloat32Array()
static var _h_ne: PackedFloat32Array = PackedFloat32Array()
static var _h_sw: PackedFloat32Array = PackedFloat32Array()
static var _h_se: PackedFloat32Array = PackedFloat32Array()
static var _ramp_count: int = 0
static var _path_tile_count: int = 0
static var _branch_count: int = 0
static var _multi_tile_chain_count: int = 0
static var _clearing_centers: Array[Vector2] = []
static var _lowest_y: float = 0.0
static var _highest_y: float = 0.0
static var _spawn_pos: Vector3 = Vector3.ZERO
static var _phase_a: float = 0.0
static var _phase_b: float = 0.0
static var _phase_c: float = 0.0
static var _phase_d: float = 0.0


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_generate_grid(_seed)


static func set_seed(new_seed: int, force_regenerate: bool = true) -> void:
	_seed = new_seed if new_seed != 0 else DEFAULT_SEED
	if force_regenerate or not _initialized:
		_initialized = true
		_generate_grid(_seed)


static func regenerate(new_seed: int) -> void:
	set_seed(new_seed, true)


static func get_seed() -> int:
	ensure_initialized()
	return _seed


static func get_lowest_y() -> float:
	ensure_initialized()
	return _lowest_y


static func get_highest_y() -> float:
	ensure_initialized()
	return _highest_y


static func get_skirt_y() -> float:
	return get_lowest_y() - SKIRT_DEPTH


static func get_spawn_position() -> Vector3:
	ensure_initialized()
	return _spawn_pos


static func get_path_tile_count() -> int:
	ensure_initialized()
	return _path_tile_count


static func get_branch_count() -> int:
	ensure_initialized()
	return _branch_count


static func get_multi_tile_chain_count() -> int:
	ensure_initialized()
	return _multi_tile_chain_count


static func is_path_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	return _path_mask[_idx(gx, gz)] == 1


static func is_valley_bowl_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	return _valley_mask[_idx(gx, gz)] == 1


static func is_clearing_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	return _clearing_mask[_idx(gx, gz)] == 1


static func get_clearing_centers() -> Array[Vector2]:
	ensure_initialized()
	return _clearing_centers.duplicate()


static func is_spawn_tile(gx: int, gz: int) -> bool:
	return (
		gx >= SPAWN_GX_MIN and gx <= SPAWN_GX_MAX
		and gz >= SPAWN_GZ_MIN and gz <= SPAWN_GZ_MAX
	)


static func _idx(gx: int, gz: int) -> int:
	return gz * GRID_SIZE + gx


static func _in_bounds(gx: int, gz: int) -> bool:
	return gx >= 0 and gx < GRID_SIZE and gz >= 0 and gz < GRID_SIZE


static func world_to_tile_x(x: float) -> int:
	return clampi(int(floor((x + HALF_WORLD) / TILE_SIZE)), 0, GRID_SIZE - 1)


static func world_to_tile_z(z: float) -> int:
	return clampi(int(floor((z + HALF_WORLD) / TILE_SIZE)), 0, GRID_SIZE - 1)


static func tile_min_x(gx: int) -> float:
	return -HALF_WORLD + float(gx) * TILE_SIZE


static func tile_min_z(gz: int) -> float:
	return -HALF_WORLD + float(gz) * TILE_SIZE


static func tile_center(gx: int, gz: int) -> Vector2:
	return Vector2(tile_min_x(gx) + TILE_SIZE * 0.5, tile_min_z(gz) + TILE_SIZE * 0.5)


static func get_tile_tier(gx: int, gz: int) -> int:
	ensure_initialized()
	return _tiers[_idx(clampi(gx, 0, GRID_SIZE - 1), clampi(gz, 0, GRID_SIZE - 1))]


static func get_ramp_dir(gx: int, gz: int) -> int:
	ensure_initialized()
	return _ramp_dir[_idx(clampi(gx, 0, GRID_SIZE - 1), clampi(gz, 0, GRID_SIZE - 1))]


static func get_ramp_count() -> int:
	ensure_initialized()
	return _ramp_count


static func get_tile_base_height(gx: int, gz: int) -> float:
	return float(get_tile_tier(gx, gz)) * STEP_HEIGHT


# Returns Vector4(h_nw, h_ne, h_sw, h_se).
static func get_tile_corners(gx: int, gz: int) -> Vector4:
	ensure_initialized()
	var i: int = _idx(clampi(gx, 0, GRID_SIZE - 1), clampi(gz, 0, GRID_SIZE - 1))
	return Vector4(_h_nw[i], _h_ne[i], _h_sw[i], _h_se[i])


static func get_tile_corner_height(gx: int, gz: int, u: float, v: float) -> float:
	ensure_initialized()
	var i: int = _idx(clampi(gx, 0, GRID_SIZE - 1), clampi(gz, 0, GRID_SIZE - 1))
	var uc: float = clampf(u, 0.0, 1.0)
	var vc: float = clampf(v, 0.0, 1.0)
	var nw: float = _h_nw[i]
	var ne: float = _h_ne[i]
	var sw: float = _h_sw[i]
	var se: float = _h_se[i]
	# Exact NW->SE diagonal matching ArenaBuilder._add_uv_quad and 2-prism colliders:
	# Triangle 0 (u >= v): (NW, NE, SE)
	# Triangle 1 (v >  u): (NW, SE, SW)
	if uc >= vc:
		return nw + (ne - nw) * uc + (se - ne) * vc
	return nw + (sw - nw) * vc + (se - sw) * uc


static func get_height(x: float, z: float) -> float:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var u: float = clampf((x - tile_min_x(gx)) / TILE_SIZE, 0.0, 1.0)
	var v: float = clampf((z - tile_min_z(gz)) / TILE_SIZE, 0.0, 1.0)
	return get_tile_corner_height(gx, gz, u, v)


static func get_height_at(x: float, z: float) -> float:
	return get_height(x, z)


static func get_normal(x: float, z: float) -> Vector3:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var i: int = _idx(gx, gz)
	var u: float = clampf((x - tile_min_x(gx)) / TILE_SIZE, 0.0, 1.0)
	var v: float = clampf((z - tile_min_z(gz)) / TILE_SIZE, 0.0, 1.0)
	var nw: float = _h_nw[i]
	var ne: float = _h_ne[i]
	var sw: float = _h_sw[i]
	var se: float = _h_se[i]
	if u >= v:
		# Normal of triangle (NW, NE, SE)
		return Vector3(-(ne - nw), TILE_SIZE, -(se - ne)).normalized()
	# Normal of triangle (NW, SE, SW)
	return Vector3(-(se - sw), TILE_SIZE, -(sw - nw)).normalized()


static func is_flat_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	return _ramp_dir[_idx(gx, gz)] == RAMP_FLAT


static func is_flat_prop_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	var i: int = _idx(gx, gz)
	if _ramp_dir[i] != RAMP_FLAT:
		return false
	if is_spawn_tile(gx, gz):
		return false
	return true


# Returns true if (gx, gz) is a ramp, inside a surfable valley bowl lane, or directly at a ramp mouth.
static func is_near_ramp_lane(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return true
	var gi: int = _idx(gx, gz)
	if _ramp_dir[gi] != RAMP_FLAT or _valley_mask[gi] == 1:
		return true
	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if not _in_bounds(nx, nz):
			continue
		var nr: int = _ramp_dir[_idx(nx, nz)]
		if nr == d or nr == _DIR_OPP[d]:
			return true
	return false


static func _max_footprint_height(cx: float, cz: float, radius: float) -> float:
	var max_h: float = get_height(cx, cz)
	var diag: float = radius * 0.70710678
	var h: float = get_height(cx + radius, cz)
	if h > max_h:
		max_h = h
	h = get_height(cx - radius, cz)
	if h > max_h:
		max_h = h
	h = get_height(cx, cz + radius)
	if h > max_h:
		max_h = h
	h = get_height(cx, cz - radius)
	if h > max_h:
		max_h = h
	h = get_height(cx + diag, cz + diag)
	if h > max_h:
		max_h = h
	h = get_height(cx - diag, cz + diag)
	if h > max_h:
		max_h = h
	h = get_height(cx + diag, cz - diag)
	if h > max_h:
		max_h = h
	h = get_height(cx - diag, cz - diag)
	if h > max_h:
		max_h = h
	return max_h


static func resolve_horizontal_move(
	from_x: float,
	from_z: float,
	to_x: float,
	to_z: float,
	current_y: float,
	radius: float,
	max_step_up: float = 0.85
) -> Vector2:
	ensure_initialized()
	var limit_y: float = current_y + max_step_up
	var bound: float = HALF_WORLD - maxf(radius, 0.25)
	var clamped_to_x: float = clampf(to_x, -bound, bound)
	var clamped_to_z: float = clampf(to_z, -bound, bound)
	var res_x: float = clampf(from_x, -bound, bound)
	var res_z: float = clampf(from_z, -bound, bound)

	# Resolve X axis independently for smooth wall sliding.
	if absf(clamped_to_x - res_x) > 0.00001:
		var cand_hx: float = _max_footprint_height(clamped_to_x, res_z, radius)
		if cand_hx <= limit_y:
			res_x = clamped_to_x
		else:
			var from_hx: float = _max_footprint_height(res_x, res_z, radius)
			var from_cx: float = get_height(res_x, res_z)
			var cand_cx: float = get_height(clamped_to_x, res_z)
			if cand_hx < from_hx and (cand_cx <= limit_y or cand_cx < from_cx):
				res_x = clamped_to_x
			elif from_hx <= limit_y:
				var lo: float = res_x
				var hi: float = clamped_to_x
				for _step: int in range(4):
					var mid: float = (lo + hi) * 0.5
					if _max_footprint_height(mid, res_z, radius) <= limit_y:
						lo = mid
					else:
						hi = mid
				res_x = lo

	# Resolve Z axis independently against updated res_x.
	if absf(clamped_to_z - res_z) > 0.00001:
		var cand_hz: float = _max_footprint_height(res_x, clamped_to_z, radius)
		if cand_hz <= limit_y:
			res_z = clamped_to_z
		else:
			var from_hz: float = _max_footprint_height(res_x, res_z, radius)
			var from_cz: float = get_height(res_x, res_z)
			var cand_cz: float = get_height(res_x, clamped_to_z)
			if cand_hz < from_hz and (cand_cz <= limit_y or cand_cz < from_cz):
				res_z = clamped_to_z
			elif from_hz <= limit_y:
				var lo: float = res_z
				var hi: float = clamped_to_z
				for _step: int in range(4):
					var mid: float = (lo + hi) * 0.5
					if _max_footprint_height(res_x, mid, radius) <= limit_y:
						lo = mid
					else:
						hi = mid
				res_z = lo

	return Vector2(clampf(res_x, -bound, bound), clampf(res_z, -bound, bound))


# ==============================================================================
# Topology Diagnostics (for headless validation)
# ==============================================================================

static func count_isolated_features() -> Dictionary:
	ensure_initialized()
	var pits: int = 0
	var pillars: int = 0
	var trenches: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var gi: int = _idx(gx, gz)
			if _ramp_dir[gi] != RAMP_FLAT:
				continue
			var t: int = _tiers[gi]
			var higher: int = 0
			var lower: int = 0
			var same: int = 0
			var in_b: int = 0
			for d: int in range(1, 5):
				var nx: int = gx + _DIR_DX[d]
				var nz: int = gz + _DIR_DZ[d]
				if not _in_bounds(nx, nz):
					continue
				in_b += 1
				var nh: float = _neighbor_edge_height(nx, nz, _DIR_OPP[d])
				if nh > float(t) + 0.05:
					higher += 1
				elif nh < float(t) - 0.05:
					lower += 1
				else:
					same += 1
			if higher >= 3:
				pits += 1
			elif lower >= 3:
				pillars += 1
			elif in_b >= 3 and same == 0:
				trenches += 1
	return {
		"pits": pits,
		"pillars": pillars,
		"trenches": trenches,
	}


static func _neighbor_edge_height(gx: int, gz: int, edge_dir: int) -> float:
	var gi: int = _idx(gx, gz)
	var t: float = float(_tiers[gi])
	var r: int = _ramp_dir[gi]
	if r == RAMP_FLAT:
		return t
	if r == edge_dir:
		return t + 1.0
	if r == _DIR_OPP[edge_dir]:
		return t
	# Perpendicular ramp side slopes from t to t+1; midpoint height is t + 0.5.
	return t + 0.5


# ==============================================================================
# Seeded Macro-Region Valley Carving & 2-Tile-Wide Ski-Runs (360m x 360m)
# ==============================================================================

static func _transform_cell(gx: int, gz: int, rot: int, flip_x: bool, flip_z: bool) -> Vector2i:
	var x: int = (GRID_SIZE - 1 - gx) if flip_x else gx
	var z: int = (GRID_SIZE - 1 - gz) if flip_z else gz
	for _r: int in range(rot & 3):
		var nx: int = GRID_SIZE - 1 - z
		var nz: int = x
		x = nx
		z = nz
	return Vector2i(x, z)


static func _transform_dir(dir: int, rot: int, flip_x: bool, flip_z: bool) -> int:
	var dx: int = _DIR_DX[dir]
	var dz: int = _DIR_DZ[dir]
	if flip_x:
		dx = -dx
	if flip_z:
		dz = -dz
	for _r: int in range(rot & 3):
		var ndx: int = -dz
		var ndz: int = dx
		dx = ndx
		dz = ndz
	for d: int in range(1, 5):
		if _DIR_DX[d] == dx and _DIR_DZ[d] == dz:
			return d
	return dir


static func _generate_grid(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Seeded low-frequency wave phases for gentle +/- 0.9m corner undulation.
	_phase_a = rng.randf_range(0.0, TAU)
	_phase_b = rng.randf_range(0.0, TAU)
	_phase_c = rng.randf_range(0.0, TAU)
	_phase_d = rng.randf_range(0.0, TAU)

	var total: int = GRID_SIZE * GRID_SIZE
	_tiers.resize(total)
	_tiers.fill(SPAWN_TIER)
	_ramp_dir.resize(total)
	_ramp_dir.fill(RAMP_FLAT)
	_path_mask.resize(total)
	_path_mask.fill(0)
	_valley_mask.resize(total)
	_valley_mask.fill(0)
	_protected_mask.resize(total)
	_protected_mask.fill(0)
	_clearing_mask.resize(total)
	_clearing_mask.fill(0)
	_clearing_centers.clear()
	_h_nw.resize(total)
	_h_ne.resize(total)
	_h_sw.resize(total)
	_h_se.resize(total)
	_ramp_count = 0
	_path_tile_count = 0
	_branch_count = 0
	_multi_tile_chain_count = 0

	# Randomize macro-arena orientation per seed (rotations + flips) for fresh layouts.
	var rot: int = rng.randi_range(0, 3)
	var flip_x: bool = rng.randf() < 0.5
	var flip_z: bool = rng.randf() < 0.5

	# Define 5 spacious, non-overlapping 2-tile-wide (40m wide) ski-run valley specs in canonical grid space.
	# Each spec runs downhill from launch_pad (2x2 flat at top_tier) across length ramp rows
	# down into landing_pad (2x2 flat at bot_tier = top_tier - length).
	var run_specs: Array[Dictionary] = [
		# Run A: Grand 3-tile NE ski-run (60m uninterrupted slope, T4 -> T1)
		{
			"origin": Vector2i(12, 1),
			"down_dir": RAMP_S,
			"width": 2,
			"length": 3,
			"top_tier": 4,
			"launch_rows": 2,
			"land_rows": 2,
			"is_summit": true,
		},
		# Run B: Grand 3-tile SW ski-run (60m uninterrupted slope, T3 -> T0)
		{
			"origin": Vector2i(4, 16),
			"down_dir": RAMP_N,
			"width": 2,
			"length": 3,
			"top_tier": 3,
			"launch_rows": 2,
			"land_rows": 2,
			"is_summit": false,
		},
		# Run C: Grand 3-tile West Ridge ski-run (60m uninterrupted slope, T4 -> T1)
		{
			"origin": Vector2i(1, 3),
			"down_dir": RAMP_E,
			"width": 2,
			"length": 3,
			"top_tier": 4,
			"launch_rows": 2,
			"land_rows": 2,
			"is_summit": false,
		},
		# Run D: Wide 2-tile East Ridge surf bowl (40m slope, T3 -> T1)
		{
			"origin": Vector2i(16, 12),
			"down_dir": RAMP_W,
			"width": 2,
			"length": 2,
			"top_tier": 3,
			"launch_rows": 2,
			"land_rows": 2,
			"is_summit": false,
		},
		# Run E: Wide 2-tile Spawn South surf bowl launching straight off central meadow (T2 -> T0)
		{
			"origin": Vector2i(8, 8),
			"down_dir": RAMP_S,
			"width": 2,
			"length": 2,
			"top_tier": SPAWN_TIER,
			"launch_rows": 2,
			"land_rows": 2,
			"is_summit": false,
		},
	]

	# Apply subtle seeded jitter to Run A/B/C/D origins while keeping zero overlap and staying inside bounds.
	var j_a: int = rng.randi_range(0, 1)
	run_specs[0]["origin"] = Vector2i(12 + j_a, 1)
	var j_b: int = rng.randi_range(0, 1)
	run_specs[1]["origin"] = Vector2i(3 + j_b, 16)
	var j_c: int = rng.randi_range(0, 1)
	run_specs[2]["origin"] = Vector2i(1, 2 + j_c)
	var j_d: int = rng.randi_range(0, 1)
	run_specs[3]["origin"] = Vector2i(16, 12 + j_d)

	# Randomly alternate summit ridge between Run A and Run C for Boss Portal variety.
	if rng.randf() < 0.5:
		run_specs[0]["is_summit"] = false
		run_specs[2]["is_summit"] = true

	# Transform all run specs into final world grid orientation.
	var world_runs: Array[Dictionary] = []
	var lobes: Array[Dictionary] = []
	for spec: Dictionary in run_specs:
		var raw_orig: Vector2i = spec["origin"]
		var raw_down: int = int(spec["down_dir"])
		var width: int = int(spec["width"])
		var length: int = int(spec["length"])
		var top_t: int = int(spec["top_tier"])
		var launch_rows: int = int(spec["launch_rows"])
		var land_rows: int = int(spec["land_rows"])
		var bot_t: int = clampi(top_t - length, MIN_TIER, MAX_TIER)

		var down_dx: int = _DIR_DX[raw_down]
		var down_dz: int = _DIR_DZ[raw_down]
		# Width axis is perpendicular to down_dir in positive screen space.
		var side_dx: int = 1 if down_dz != 0 else 0
		var side_dz: int = 1 if down_dx != 0 else 0

		var launch_cells: Array[Vector2i] = []
		var ramp_cells: Array[Vector2i] = []
		var land_cells: Array[Vector2i] = []
		var launch_sum := Vector2.ZERO
		var land_sum := Vector2.ZERO

		for r: int in range(launch_rows):
			for w: int in range(width):
				var rc := Vector2i(raw_orig.x + down_dx * r + side_dx * w, raw_orig.y + down_dz * r + side_dz * w)
				var wc: Vector2i = _transform_cell(rc.x, rc.y, rot, flip_x, flip_z)
				launch_cells.append(wc)
				launch_sum += Vector2(float(wc.x), float(wc.y))

		for r: int in range(length):
			var row_idx: int = launch_rows + r
			var row_tier: int = top_t - 1 - r
			for w: int in range(width):
				var rc := Vector2i(raw_orig.x + down_dx * row_idx + side_dx * w, raw_orig.y + down_dz * row_idx + side_dz * w)
				var wc: Vector2i = _transform_cell(rc.x, rc.y, rot, flip_x, flip_z)
				ramp_cells.append(wc)
				world_runs.append({"cell": wc, "tier": row_tier, "dir": _transform_dir(_DIR_OPP[raw_down], rot, flip_x, flip_z)})

		for r: int in range(land_rows):
			var row_idx: int = launch_rows + length + r
			for w: int in range(width):
				var rc := Vector2i(raw_orig.x + down_dx * row_idx + side_dx * w, raw_orig.y + down_dz * row_idx + side_dz * w)
				var wc: Vector2i = _transform_cell(rc.x, rc.y, rot, flip_x, flip_z)
				land_cells.append(wc)
				land_sum += Vector2(float(wc.x), float(wc.y))

		# Feed broad macro Gaussian lobes so surrounding mountains & valleys naturally blend into each ski-run.
		var launch_c: Vector2 = launch_sum / maxf(float(launch_cells.size()), 1.0)
		var land_c: Vector2 = land_sum / maxf(float(land_cells.size()), 1.0)
		lobes.append({"center": launch_c, "tier": float(top_t), "radius": 3.8, "weight": 2.4})
		lobes.append({"center": land_c, "tier": float(bot_t), "radius": 3.8, "weight": 2.4})

		# Store metadata for stamping flat pads & valley mask.
		spec["launch_cells"] = launch_cells
		spec["ramp_cells"] = ramp_cells
		spec["land_cells"] = land_cells
		spec["bot_tier"] = bot_t
		spec["launch_center"] = launch_c
		spec["land_center"] = land_c
		spec["w_ascent_dir"] = _transform_dir(_DIR_OPP[raw_down], rot, flip_x, flip_z)

	# 1) Build broad, smooth macro-region heightfield (NO chaotic per-tile noise!).
	_build_macro_heightfield(lobes, rng)

	# 2) Lock central 2x2 spawn meadow at SPAWN_TIER.
	for gz: int in range(SPAWN_GZ_MIN, SPAWN_GZ_MAX + 1):
		for gx: int in range(SPAWN_GX_MIN, SPAWN_GX_MAX + 1):
			var si: int = _idx(gx, gz)
			_tiers[si] = SPAWN_TIER
			_path_mask[si] = 1
			_protected_mask[si] = 1
			_clearing_mask[si] = 1
	_clearing_centers.append(Vector2.ZERO)

	# 3) Stamp the 2-tile-wide continuous downhill ski-runs (launch pad + chained ramps + landing basin).
	for spec: Dictionary in run_specs:
		var top_t: int = int(spec["top_tier"])
		var bot_t: int = int(spec["bot_tier"])
		var ascent_dir: int = int(spec["w_ascent_dir"])
		var launch_cells: Array[Vector2i] = spec["launch_cells"]
		var ramp_cells: Array[Vector2i] = spec["ramp_cells"]
		var land_cells: Array[Vector2i] = spec["land_cells"]
		var length: int = int(spec["length"])
		var width: int = int(spec["width"])
		var is_summit: bool = bool(spec["is_summit"])

		for lc: Vector2i in launch_cells:
			if not _in_bounds(lc.x, lc.y):
				continue
			var li: int = _idx(lc.x, lc.y)
			_tiers[li] = top_t
			_ramp_dir[li] = RAMP_FLAT
			_protected_mask[li] = 1
			_path_mask[li] = 1
			_valley_mask[li] = 1
			if is_summit:
				_clearing_mask[li] = 1

		if is_summit:
			var sc: Vector2 = spec["launch_center"]
			var sum_w := Vector2.ZERO
			var cnt: int = 0
			for lc: Vector2i in launch_cells:
				if _in_bounds(lc.x, lc.y):
					sum_w += tile_center(lc.x, lc.y)
					cnt += 1
			if cnt > 0:
				_clearing_centers.append(sum_w / float(cnt))
			# Also widen the summit ridge shoulder outward into adjacent border cells if in bounds.
			for lc: Vector2i in launch_cells:
				for d: int in range(1, 5):
					var nx: int = lc.x + _DIR_DX[d]
					var nz: int = lc.y + _DIR_DZ[d]
					if _in_bounds(nx, nz) and _protected_mask[_idx(nx, nz)] == 0:
						if _tiers[_idx(nx, nz)] < top_t - 1:
							_tiers[_idx(nx, nz)] = top_t - 1
			_branch_count += 0 # Keep variable used cleanly.
			var _unused: Vector2 = sc

		for r_idx: int in range(length):
			var row_tier: int = top_t - 1 - r_idx
			for w_idx: int in range(width):
				var rc: Vector2i = ramp_cells[r_idx * width + w_idx]
				if not _in_bounds(rc.x, rc.y):
					continue
				var ri: int = _idx(rc.x, rc.y)
				_tiers[ri] = row_tier
				_ramp_dir[ri] = ascent_dir
				_protected_mask[ri] = 1
				_path_mask[ri] = 1
				_valley_mask[ri] = 1

		var land_sum_w := Vector2.ZERO
		var land_cnt: int = 0
		for bc: Vector2i in land_cells:
			if not _in_bounds(bc.x, bc.y):
				continue
			var bi: int = _idx(bc.x, bc.y)
			_tiers[bi] = bot_t
			_ramp_dir[bi] = RAMP_FLAT
			_protected_mask[bi] = 1
			_path_mask[bi] = 1
			_valley_mask[bi] = 1
			if bot_t == 0 and length == 3:
				_clearing_mask[bi] = 1
				land_sum_w += tile_center(bc.x, bc.y)
				land_cnt += 1
		if land_cnt > 0:
			_clearing_centers.append(land_sum_w / float(land_cnt))

	_branch_count = run_specs.size()

	# 4) Broaden any steep cliff shoulders touching ski-run sides so they never form narrow trenches.
	_expand_macro_shoulders()

	# 5) Morphological cleanup passes: eliminate ALL isolated 1-tile pits, pillars, & 3-walled trenches.
	_cleanup_isolated_features(24)

	# 6) Validate multi-tile ramps, fix any side-neighbor 1-tile notches, ensure all 5 tiers reachable.
	_enforce_ramp_consistency()
	_cleanup_isolated_features(24)
	_enforce_ramp_consistency()
	_ensure_all_tiers_reachable()
	_cleanup_isolated_features(16)
	_enforce_ramp_consistency()
	_count_multi_tile_chains()

	# 7) Bake smooth shared-corner undulating heights (+/- 0.9m).
	_bake_corner_heights()


static func _build_macro_heightfield(lobes: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	# Combine a gentle raised outer amphitheater rim with the broad ski-run ridge/basin lobes
	# and 2 subtle low-frequency sinusoidal waves so regions are naturally >= 2x2..6x6 broad!
	var wa: float = rng.randf_range(0.0, TAU)
	var wb: float = rng.randf_range(0.0, TAU)
	var center := Vector2(float(GRID_SIZE - 1) * 0.5, float(GRID_SIZE - 1) * 0.5)

	# Add 2 broad extra seeded corner ridge/basin lobes for strong cross-seed variety.
	var extra_corners: Array[Vector2] = [Vector2(2.5, 2.5), Vector2(14.5, 2.5), Vector2(14.5, 14.5), Vector2(2.5, 14.5)]
	for ec: Vector2 in extra_corners:
		lobes.append({
			"center": ec + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)),
			"tier": float(rng.randi_range(2, 4)),
			"radius": rng.randf_range(4.2, 5.5),
			"weight": 0.9,
		})

	var raw_h := PackedFloat32Array()
	raw_h.resize(GRID_SIZE * GRID_SIZE)
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var p := Vector2(float(gx), float(gz))
			var radial: float = clampf(p.distance_to(center) / 8.8, 0.0, 1.2)
			# Subtle amphitheater bowl: low-mid center rising softly toward outer ridges.
			var base_val: float = 1.65 + pow(radial, 1.65) * 1.45
			var wave_val: float = (
				sin(float(gx) * 0.36 + wa) * cos(float(gz) * 0.34 + wb) * 0.55
				+ sin((float(gx) - float(gz)) * 0.24 + wa * 0.5) * 0.30
			)
			var w_sum: float = 1.15
			var h_sum: float = (base_val + wave_val) * w_sum
			for lobe: Dictionary in lobes:
				var lc: Vector2 = lobe["center"]
				var rad: float = float(lobe["radius"])
				var d2: float = p.distance_squared_to(lc)
				var falloff: float = exp(-d2 / (2.0 * rad * rad))
				var lw: float = float(lobe["weight"]) * falloff
				h_sum += float(lobe["tier"]) * lw
				w_sum += lw
			raw_h[_idx(gx, gz)] = h_sum / w_sum

	# Box-blur once so regions are guaranteed cohesive before quantizing to tiers 0..4.
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var acc: float = 0.0
			var cnt: float = 0.0
			for dz: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var nx: int = gx + dx
					var nz: int = gz + dz
					if _in_bounds(nx, nz):
						var kw: float = 2.0 if (dx == 0 and dz == 0) else 1.0
						acc += raw_h[_idx(nx, nz)] * kw
						cnt += kw
			var smoothed: float = acc / cnt
			_tiers[_idx(gx, gz)] = clampi(int(round(smoothed)), MIN_TIER, MAX_TIER)


static func _expand_macro_shoulders() -> void:
	# Smooth any sharp +/-3..4 tier drops directly bordering flat outer edges of protected pads
	# so side walls feel like bold organic canyon cliffs instead of jagged spikes.
	for _pass: int in range(2):
		var next_tiers: PackedInt32Array = _tiers.duplicate()
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var gi: int = _idx(gx, gz)
				if _protected_mask[gi] == 1 or _ramp_dir[gi] != RAMP_FLAT:
					continue
				var t: int = _tiers[gi]
				var max_diff: int = 0
				var target_t: int = t
				for d: int in range(1, 5):
					var nx: int = gx + _DIR_DX[d]
					var nz: int = gz + _DIR_DZ[d]
					if not _in_bounds(nx, nz):
						continue
					var ni: int = _idx(nx, nz)
					if _ramp_dir[ni] != RAMP_FLAT:
						continue
					var nt: int = _tiers[ni]
					var diff: int = absi(nt - t)
					if diff >= 3 and diff > max_diff:
						max_diff = diff
						target_t = nt - signi(nt - t) * 2
				if max_diff >= 3:
					next_tiers[gi] = clampi(target_t, MIN_TIER, MAX_TIER)
		_tiers = next_tiers


static func _cleanup_isolated_features(max_passes: int) -> void:
	# Morphological cleanup enforcing ZERO isolated 1-tile pits, ZERO isolated 1-tile pillars,
	# and ZERO narrow 3-walled dead-end trenches.
	for _p: int in range(max_passes):
		var changed: bool = false
		var next_tiers: PackedInt32Array = _tiers.duplicate()
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var gi: int = _idx(gx, gz)
				if _ramp_dir[gi] != RAMP_FLAT or _protected_mask[gi] == 1:
					continue
				var t: int = _tiers[gi]
				var higher_count: int = 0
				var lower_count: int = 0
				var same_count: int = 0
				var in_b: int = 0
				var min_higher: int = MAX_TIER + 1
				var max_lower: int = MIN_TIER - 1
				var tier_votes: Array[int] = [0, 0, 0, 0, 0]

				for d: int in range(1, 5):
					var nx: int = gx + _DIR_DX[d]
					var nz: int = gz + _DIR_DZ[d]
					if not _in_bounds(nx, nz):
						continue
					in_b += 1
					var nh: float = _neighbor_edge_height(nx, nz, _DIR_OPP[d])
					var nt: int = _tiers[_idx(nx, nz)]
					tier_votes[clampi(nt, MIN_TIER, MAX_TIER)] += 1
					if nh > float(t) + 0.05:
						higher_count += 1
						var h_snap: int = int(ceil(nh))
						if h_snap < min_higher:
							min_higher = h_snap
					elif nh < float(t) - 0.05:
						lower_count += 1
						var l_snap: int = int(floor(nh))
						if l_snap > max_lower:
							max_lower = l_snap
					else:
						same_count += 1

				var new_t: int = t
				if higher_count >= 3:
					# Isolated 1-tile pit or 3-walled sunken trench -> snap up to surrounding tier.
					new_t = clampi(min_higher, MIN_TIER, MAX_TIER)
				elif lower_count >= 3:
					# Isolated 1-tile pillar or protruding finger -> snap down to surrounding tier.
					new_t = clampi(max_lower, MIN_TIER, MAX_TIER)
				elif in_b >= 3 and same_count == 0:
					# Isolated single-tile island/notch on any tier -> merge with majority orthogonal neighbor.
					if higher_count > lower_count:
						new_t = clampi(min_higher, MIN_TIER, MAX_TIER)
					elif lower_count > higher_count:
						new_t = clampi(max_lower, MIN_TIER, MAX_TIER)
					else:
						var best_v: int = -1
						var best_t: int = t
						for tv: int in range(MIN_TIER, MAX_TIER + 1):
							if tier_votes[tv] > best_v:
								best_v = tier_votes[tv]
								best_t = tv
						new_t = best_t
				elif in_b == 2 and same_count == 0:
					# Corner cell stranded from both orthogonal neighbors.
					if higher_count == 2:
						new_t = clampi(min_higher, MIN_TIER, MAX_TIER)
					elif lower_count == 2:
						new_t = clampi(max_lower, MIN_TIER, MAX_TIER)

				if new_t != t:
					next_tiers[gi] = new_t
					changed = true

		_tiers = next_tiers
		if not changed:
			break


static func _enforce_ramp_consistency() -> void:
	# Support both single-tile ramps AND chained multi-tile continuous ski-runs!
	# For a ramp at tier t ascending in direction d:
	# - High side neighbor (d): flat at t+1 OR same-dir ramp at t+1
	# - Low side neighbor (opp(d)): flat at t OR same-dir ramp at t-1
	_ramp_count = 0
	_path_tile_count = 0
	var changed: bool = true
	var guard: int = 0
	while changed and guard < 8:
		guard += 1
		changed = false
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var gi: int = _idx(gx, gz)
				var rdir: int = _ramp_dir[gi]
				if rdir == RAMP_FLAT:
					continue
				var hx: int = gx + _DIR_DX[rdir]
				var hz: int = gz + _DIR_DZ[rdir]
				var lx: int = gx + _DIR_DX[_DIR_OPP[rdir]]
				var lz: int = gz + _DIR_DZ[_DIR_OPP[rdir]]
				if not _in_bounds(hx, hz) or not _in_bounds(lx, lz):
					_ramp_dir[gi] = RAMP_FLAT
					changed = true
					continue
				var hi: int = _idx(hx, hz)
				var li: int = _idx(lx, lz)
				var t: int = _tiers[gi]
				var hr: int = _ramp_dir[hi]
				var ht: int = _tiers[hi]
				var lr: int = _ramp_dir[li]
				var lt: int = _tiers[li]

				var hi_ok: bool = (hr == RAMP_FLAT and ht == t + 1) or (hr == rdir and ht == t + 1)
				var lo_ok: bool = (lr == RAMP_FLAT and lt == t) or (lr == rdir and lt == t - 1)
				if not hi_ok or not lo_ok:
					_ramp_dir[gi] = RAMP_FLAT
					changed = true

	for gi: int in range(GRID_SIZE * GRID_SIZE):
		if _path_mask[gi] == 1:
			_path_tile_count += 1
		if _ramp_dir[gi] != RAMP_FLAT:
			_ramp_count += 1


static func _count_multi_tile_chains() -> void:
	# Count distinct multi-tile-wide (>= 2 wide) continuous ramp chains of length >= 2.
	var visited := PackedByteArray()
	visited.resize(GRID_SIZE * GRID_SIZE)
	visited.fill(0)
	_multi_tile_chain_count = 0

	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var gi: int = _idx(gx, gz)
			var rdir: int = _ramp_dir[gi]
			if rdir == RAMP_FLAT or visited[gi] == 1:
				continue
			# Flood-fill connected same-direction ramp tiles.
			var queue: Array[Vector2i] = [Vector2i(gx, gz)]
			visited[gi] = 1
			var min_along: int = 999
			var max_along: int = -999
			var min_across: int = 999
			var max_across: int = -999
			var along_is_x: bool = (rdir == RAMP_E or rdir == RAMP_W)
			var head: int = 0
			while head < queue.size():
				var p: Vector2i = queue[head]
				head += 1
				var along: int = p.x if along_is_x else p.y
				var across: int = p.y if along_is_x else p.x
				min_along = mini(min_along, along)
				max_along = maxi(max_along, along)
				min_across = mini(min_across, across)
				max_across = maxi(max_across, across)
				for d: int in range(1, 5):
					var nx: int = p.x + _DIR_DX[d]
					var nz: int = p.y + _DIR_DZ[d]
					if not _in_bounds(nx, nz):
						continue
					var ni: int = _idx(nx, nz)
					if visited[ni] == 1 or _ramp_dir[ni] != rdir:
						continue
					visited[ni] = 1
					queue.append(Vector2i(nx, nz))
			var chain_len: int = max_along - min_along + 1
			var chain_wid: int = max_across - min_across + 1
			if chain_len >= 2 and chain_wid >= 2:
				_multi_tile_chain_count += 1


static func _edge_matches(ax: int, az: int, bx: int, bz: int, dir_ab: int) -> bool:
	var ai: int = _idx(ax, az)
	var bi: int = _idx(bx, bz)
	var at: int = _tiers[ai]
	var ar: int = _ramp_dir[ai]
	var bt: int = _tiers[bi]
	var br: int = _ramp_dir[bi]
	var opp: int = _DIR_OPP[dir_ab]

	# Two parallel side-by-side identical ramp lanes share the exact same sloped edge.
	if ar != RAMP_FLAT and ar == br and at == bt and dir_ab != ar and dir_ab != _DIR_OPP[ar]:
		return true

	# Otherwise require matching constant edge tier height (flat-to-flat or ramp-end-to-neighbor).
	var a_is_side: bool = (ar != RAMP_FLAT and dir_ab != ar and dir_ab != _DIR_OPP[ar])
	var b_is_side: bool = (br != RAMP_FLAT and opp != br and opp != _DIR_OPP[br])
	if a_is_side or b_is_side:
		return false

	var ha: int = at + (1 if ar == dir_ab else 0)
	var hb: int = bt + (1 if br == opp else 0)
	return ha == hb


static func _compute_reachable() -> PackedByteArray:
	var total: int = GRID_SIZE * GRID_SIZE
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)

	var start: int = _idx(SPAWN_GX_MIN, SPAWN_GZ_MIN)
	visited[start] = 1
	var queue: Array[int] = [start]
	var head: int = 0

	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % GRID_SIZE
		var cz: int = cur / GRID_SIZE
		for d: int in range(1, 5):
			var nx: int = cx + _DIR_DX[d]
			var nz: int = cz + _DIR_DZ[d]
			if not _in_bounds(nx, nz):
				continue
			var ni: int = _idx(nx, nz)
			if visited[ni] == 1:
				continue
			if _edge_matches(cx, cz, nx, nz, d):
				visited[ni] = 1
				queue.append(ni)

	return visited


static func _ensure_all_tiers_reachable() -> void:
	var tier_count: int = MAX_TIER - MIN_TIER + 1
	for _attempt: int in range(24):
		var visited: PackedByteArray = _compute_reachable()
		var tier_ok: Array[bool] = []
		tier_ok.resize(tier_count)
		tier_ok.fill(false)
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var gi: int = _idx(gx, gz)
				if visited[gi] == 1 and tile_center(gx, gz).length() <= ARENA_RADIUS - 12.0:
					tier_ok[_tiers[gi] - MIN_TIER] = true
		var all_ok: bool = true
		for ok: bool in tier_ok:
			if not ok:
				all_ok = false
				break
		if all_ok:
			return

		var base_iso: Dictionary = count_isolated_features()
		var base_bad: int = int(base_iso["pits"]) + int(base_iso["pillars"]) + int(base_iso["trenches"])

		var bridged: bool = false
		for allow_relaxed: int in range(2):
			if bridged:
				break
			for gz: int in range(1, GRID_SIZE - 1):
				if bridged:
					break
				for gx: int in range(1, GRID_SIZE - 1):
					if bridged:
						break
					if is_spawn_tile(gx, gz):
						continue
					var gi: int = _idx(gx, gz)
					if _ramp_dir[gi] != RAMP_FLAT:
						continue
					if allow_relaxed == 0 and (_protected_mask[gi] == 1 or _valley_mask[gi] == 1):
						continue
					for d: int in range(1, 5):
						var hx: int = gx + _DIR_DX[d]
						var hz: int = gz + _DIR_DZ[d]
						var lx: int = gx + _DIR_DX[_DIR_OPP[d]]
						var lz: int = gz + _DIR_DZ[_DIR_OPP[d]]
						if not _in_bounds(hx, hz) or not _in_bounds(lx, lz):
							continue
						var hi: int = _idx(hx, hz)
						var li: int = _idx(lx, lz)
						if _ramp_dir[hi] != RAMP_FLAT or _ramp_dir[li] != RAMP_FLAT:
							continue
						var t: int = _tiers[gi]
						if _tiers[hi] != t + 1 or _tiers[li] != t:
							continue
						if visited[hi] == visited[li]:
							continue
						# Test candidate ramp and ensure it introduces zero new isolated pits/pillars/trenches.
						_ramp_dir[gi] = d
						var cand_iso: Dictionary = count_isolated_features()
						var cand_bad: int = int(cand_iso["pits"]) + int(cand_iso["pillars"]) + int(cand_iso["trenches"])
						if cand_bad > base_bad:
							_ramp_dir[gi] = RAMP_FLAT
							continue
						_path_mask[gi] = 1
						_valley_mask[gi] = 1
						_ramp_count += 1
						bridged = true
						break
		if not bridged:
			return


static func _corner_world_x(cx: int) -> float:
	return -HALF_WORLD + float(cx) * TILE_SIZE


static func _corner_world_z(cz: int) -> float:
	return -HALF_WORLD + float(cz) * TILE_SIZE


static func _undulation_at(wx: float, wz: float) -> float:
	# Gentle continuous low-frequency rolling height variation in [-0.9m, +0.9m] scaled for 360m map.
	var w1: float = sin(wx * 0.030 + _phase_a) * cos(wz * 0.028 + _phase_b)
	var w2: float = sin((wx * 0.72 - wz * 0.69) * 0.038 + _phase_c)
	var w3: float = cos((wx * 0.55 + wz * 0.83) * 0.024 + _phase_d)
	return (w1 * 0.48 + w2 * 0.30 + w3 * 0.22) * UNDULATION_AMP


static func get_undulation_at(wx: float, wz: float) -> float:
	ensure_initialized()
	return _undulation_at(wx, wz)


static func _bake_corner_heights() -> void:
	_lowest_y = INF
	_highest_y = -INF
	for gz: int in range(GRID_SIZE):
		var z0: float = _corner_world_z(gz)
		var z1: float = _corner_world_z(gz + 1)
		for gx: int in range(GRID_SIZE):
			var x0: float = _corner_world_x(gx)
			var x1: float = _corner_world_x(gx + 1)
			var i: int = _idx(gx, gz)
			var base: float = float(_tiers[i]) * STEP_HEIGHT
			var hi: float = base + STEP_HEIGHT
			var nw: float = base
			var ne: float = base
			var sw: float = base
			var se: float = base
			match _ramp_dir[i]:
				RAMP_N:
					nw = hi
					ne = hi
				RAMP_S:
					sw = hi
					se = hi
				RAMP_E:
					ne = hi
					se = hi
				RAMP_W:
					nw = hi
					sw = hi
			# Add identical shared-corner undulation so same-tier tiles & chained ramps stitch seamlessly.
			nw += _undulation_at(x0, z0)
			ne += _undulation_at(x1, z0)
			sw += _undulation_at(x0, z1)
			se += _undulation_at(x1, z1)
			_h_nw[i] = nw
			_h_ne[i] = ne
			_h_sw[i] = sw
			_h_se[i] = se
			_lowest_y = minf(_lowest_y, minf(minf(nw, ne), minf(sw, se)))
			_highest_y = maxf(_highest_y, maxf(maxf(nw, ne), maxf(sw, se)))

	if not is_finite(_lowest_y):
		_lowest_y = 0.0
	if not is_finite(_highest_y):
		_highest_y = float(MAX_TIER) * STEP_HEIGHT

	# World (0,0) sits right in the center of the 2x2 spawn meadow; sample exact undulating height.
	_spawn_pos = Vector3(0.0, get_height(0.0, 0.0), 0.0)
