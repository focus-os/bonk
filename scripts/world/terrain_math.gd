class_name TerrainMath
extends RefCounted

# Packed 18x18 discrete Megabonk terraced cliff + ramp grid:
#   TILE_SIZE = 15.0m -> 270m x 270m playable world, HALF_WORLD = ARENA_RADIUS = 135.0m
#   5 crisp elevation tiers (0..4), STEP_HEIGHT = 5.0m -> 20.0m vertical cliff span
#   Ramp slope: atan(5.0 / 15.0) = 18.43 deg (clean slide-friendly angle)
const GRID_SIZE: int = 18
const TILE_SIZE: float = 15.0
const HALF_WORLD: float = float(GRID_SIZE) * TILE_SIZE * 0.5 # 135.0m
const ARENA_RADIUS: float = HALF_WORLD # 135.0m
const STEP_HEIGHT: float = 5.0
const MIN_TIER: int = 0
const MAX_TIER: int = 4
const TIER_COUNT: int = MAX_TIER - MIN_TIER + 1 # 5 tiers (0..4)
const SKIRT_DEPTH: float = 12.0
const DEFAULT_SEED: int = 141041

# Compatibility constants used by legacy helpers.
const PLAYABLE_CELLS: int = GRID_SIZE
const CELL_SIZE: float = TILE_SIZE
const RIM_START_RADIUS: float = HALF_WORLD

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

# Central 2x2 flat spawn plaza covering tiles [8..9, 8..9]; world (0, 0) is its exact center.
const SPAWN_GX_MIN: int = 8
const SPAWN_GX_MAX: int = 9
const SPAWN_GZ_MIN: int = 8
const SPAWN_GZ_MAX: int = 9
const SPAWN_TIER: int = 2

static var _initialized: bool = false
static var _seed: int = DEFAULT_SEED
static var _tiers: PackedInt32Array = PackedInt32Array()
static var _ramp_dir: PackedInt32Array = PackedInt32Array()
static var _h_nw: PackedFloat32Array = PackedFloat32Array()
static var _h_ne: PackedFloat32Array = PackedFloat32Array()
static var _h_sw: PackedFloat32Array = PackedFloat32Array()
static var _h_se: PackedFloat32Array = PackedFloat32Array()
static var _ramp_count: int = 0
static var _wide_ramp_pair_count: int = 0
static var _lowest_y: float = 0.0
static var _highest_y: float = 20.0
static var _spawn_pos: Vector3 = Vector3(0.0, 10.0, 0.0)
static var _forest_noise: FastNoiseLite = null
static var _forest_offset: Vector2 = Vector2.ZERO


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


static func get_playable_lowest_y() -> float:
	return get_lowest_y()


static func get_playable_highest_y() -> float:
	return get_highest_y()


static func get_skirt_y() -> float:
	return get_lowest_y() - SKIRT_DEPTH


static func get_spawn_position() -> Vector3:
	ensure_initialized()
	return _spawn_pos


static func get_ramp_count() -> int:
	ensure_initialized()
	return _ramp_count


static func get_wide_ramp_pair_count() -> int:
	ensure_initialized()
	return _wide_ramp_pair_count


# ==============================================================================
# Grid & Tile Coordinate Helpers
# ==============================================================================

static func _tidx(gx: int, gz: int) -> int:
	return gz * GRID_SIZE + gx


static func in_bounds(gx: int, gz: int) -> bool:
	return gx >= 0 and gx < GRID_SIZE and gz >= 0 and gz < GRID_SIZE


static func world_to_tile_x(wx: float) -> int:
	return clampi(int(floor((wx + HALF_WORLD) / TILE_SIZE)), 0, GRID_SIZE - 1)


static func world_to_tile_z(wz: float) -> int:
	return clampi(int(floor((wz + HALF_WORLD) / TILE_SIZE)), 0, GRID_SIZE - 1)


static func tile_min_x(gx: int) -> float:
	return -HALF_WORLD + float(gx) * TILE_SIZE


static func tile_min_z(gz: int) -> float:
	return -HALF_WORLD + float(gz) * TILE_SIZE


static func tile_center(gx: int, gz: int) -> Vector2:
	return Vector2(tile_min_x(gx) + TILE_SIZE * 0.5, tile_min_z(gz) + TILE_SIZE * 0.5)


static func is_spawn_tile(gx: int, gz: int) -> bool:
	return gx >= SPAWN_GX_MIN and gx <= SPAWN_GX_MAX and gz >= SPAWN_GZ_MIN and gz <= SPAWN_GZ_MAX


static func get_tier(gx: int, gz: int) -> int:
	ensure_initialized()
	if not in_bounds(gx, gz):
		return MAX_TIER
	return _tiers[_tidx(gx, gz)]


static func get_tier_at(x: float, z: float) -> int:
	ensure_initialized()
	return _tiers[_tidx(world_to_tile_x(x), world_to_tile_z(z))]


static func get_ramp_dir(gx: int, gz: int) -> int:
	ensure_initialized()
	if not in_bounds(gx, gz):
		return RAMP_FLAT
	return _ramp_dir[_tidx(gx, gz)]


static func is_flat_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not in_bounds(gx, gz):
		return false
	return _ramp_dir[_tidx(gx, gz)] == RAMP_FLAT


static func is_ramp_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not in_bounds(gx, gz):
		return false
	return _ramp_dir[_tidx(gx, gz)] != RAMP_FLAT


static func get_tile_base_height(gx: int, gz: int) -> float:
	return float(get_tier(gx, gz)) * STEP_HEIGHT


# Returns Vector4(h_nw, h_ne, h_sw, h_se) for playable tile (gx, gz).
static func get_tile_corners(gx: int, gz: int) -> Vector4:
	ensure_initialized()
	var cx: int = clampi(gx, 0, GRID_SIZE - 1)
	var cz: int = clampi(gz, 0, GRID_SIZE - 1)
	var idx: int = _tidx(cx, cz)
	return Vector4(_h_nw[idx], _h_ne[idx], _h_sw[idx], _h_se[idx])


static func get_tile_corner_height(gx: int, gz: int, u: float, v: float) -> float:
	var c: Vector4 = get_tile_corners(gx, gz)
	if u <= 0.5:
		return c.x if v <= 0.5 else c.z
	return c.y if v <= 0.5 else c.w


# Exact analytical height of discrete flat or cardinal ramp tile (coplanar 4 corners).
static func get_height(x: float, z: float) -> float:
	ensure_initialized()
	var fx: float = clampf((x + HALF_WORLD) / TILE_SIZE, 0.0, float(GRID_SIZE) - 0.0001)
	var fz: float = clampf((z + HALF_WORLD) / TILE_SIZE, 0.0, float(GRID_SIZE) - 0.0001)
	var gx: int = int(floor(fx))
	var gz: int = int(floor(fz))
	var u: float = fx - float(gx)
	var v: float = fz - float(gz)
	var idx: int = _tidx(gx, gz)
	var base_y: float = float(_tiers[idx]) * STEP_HEIGHT
	match _ramp_dir[idx]:
		RAMP_N:
			return base_y + STEP_HEIGHT * (1.0 - v)
		RAMP_S:
			return base_y + STEP_HEIGHT * v
		RAMP_E:
			return base_y + STEP_HEIGHT * u
		RAMP_W:
			return base_y + STEP_HEIGHT * (1.0 - u)
		_:
			return base_y


static func get_height_at(x: float, z: float) -> float:
	return get_height(x, z)


# Exact analytical surface normal of discrete flat or cardinal ramp tile.
static func get_normal(x: float, z: float) -> Vector3:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var rdir: int = _ramp_dir[_tidx(gx, gz)]
	match rdir:
		RAMP_N:
			return Vector3(0.0, TILE_SIZE, STEP_HEIGHT).normalized()
		RAMP_S:
			return Vector3(0.0, TILE_SIZE, -STEP_HEIGHT).normalized()
		RAMP_E:
			return Vector3(-STEP_HEIGHT, TILE_SIZE, 0.0).normalized()
		RAMP_W:
			return Vector3(STEP_HEIGHT, TILE_SIZE, 0.0).normalized()
		_:
			return Vector3.UP


static func get_normal_at(x: float, z: float) -> Vector3:
	return get_normal(x, z)


static func get_slope_degrees(x: float, z: float) -> float:
	var n: Vector3 = get_normal(x, z)
	return rad_to_deg(acos(clampf(n.y, 0.0, 1.0)))


static func get_downhill_dir(x: float, z: float) -> Vector2:
	var n: Vector3 = get_normal(x, z)
	var d := Vector2(n.x, n.z)
	if d.length_squared() < 1e-6:
		return Vector2(0.0, 1.0)
	return d.normalized()


static func get_height_percentile(p: float) -> float:
	ensure_initialized()
	var tier_heights: Array[float] = []
	tier_heights.resize(GRID_SIZE * GRID_SIZE)
	for i: int in range(GRID_SIZE * GRID_SIZE):
		tier_heights[i] = float(_tiers[i]) * STEP_HEIGHT
	tier_heights.sort()
	var idx: int = clampi(int(round(clampf(p, 0.0, 1.0) * float(tier_heights.size() - 1))), 0, tier_heights.size() - 1)
	return tier_heights[idx]


# Secondary Perlin forest-density mask in [0, 1]:
#   < 0.45 -> open glades (0 trees)
#   > 0.55 -> lush organic forest groves (clustered trees)
static func get_forest_density(x: float, z: float) -> float:
	ensure_initialized()
	if _forest_noise == null:
		return 0.5
	var raw: float = _forest_noise.get_noise_2d(x + _forest_offset.x, z + _forest_offset.y)
	var t: float = clampf(raw * 0.92 + 0.5, 0.0, 1.0)
	return smoothstep(0.18, 0.82, t)


# Flat discrete terraced map has no concave valley heightfield troughs; ramp lanes handle clear corridors.
static func is_in_valley_trough(_x: float, _z: float) -> bool:
	return false


# Returns true when (x, z) is within `radius` meters of a cliff step (vertical drop or rise > 1.0m).
static func has_steep_slope_nearby(x: float, z: float, radius: float, _slope_thresh_deg: float = 26.0) -> bool:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var min_x: float = tile_min_x(gx)
	var max_x: float = min_x + TILE_SIZE
	var min_z: float = tile_min_z(gz)
	var max_z: float = min_z + TILE_SIZE
	var my_h: float = get_height(x, z)

	var dx_w: float = x - min_x
	var dx_e: float = max_x - x
	var dz_n: float = z - min_z
	var dz_s: float = max_z - z

	if dx_w <= radius and gx > 0:
		if absf(get_height(min_x - 0.15, z) - my_h) > 0.8:
			return true
	if dx_e <= radius and gx < GRID_SIZE - 1:
		if absf(get_height(max_x + 0.15, z) - my_h) > 0.8:
			return true
	if dz_n <= radius and gz > 0:
		if absf(get_height(x, min_z - 0.15) - my_h) > 0.8:
			return true
	if dz_s <= radius and gz < GRID_SIZE - 1:
		if absf(get_height(x, max_z + 0.15) - my_h) > 0.8:
			return true
	return false


# Returns true when (x, z) is within `margin` meters of a downward cliff drop on a flat tile.
static func is_near_cliff_drop(x: float, z: float, margin: float) -> bool:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	if not is_flat_tile(gx, gz):
		return false
	var my_h: float = float(_tiers[_tidx(gx, gz)]) * STEP_HEIGHT
	var min_x: float = tile_min_x(gx)
	var max_x: float = min_x + TILE_SIZE
	var min_z: float = tile_min_z(gz)
	var max_z: float = min_z + TILE_SIZE
	if x - min_x <= margin and (gx == 0 or get_height(min_x - 0.15, z) < my_h - 0.5):
		return true
	if max_x - x <= margin and (gx == GRID_SIZE - 1 or get_height(max_x + 0.15, z) < my_h - 0.5):
		return true
	if z - min_z <= margin and (gz == 0 or get_height(x, min_z - 0.15) < my_h - 0.5):
		return true
	if max_z - z <= margin and (gz == GRID_SIZE - 1 or get_height(x, max_z + 0.15) < my_h - 0.5):
		return true
	return false


# Returns true if (x, z) is within `margin` meters of ANY cliff wall (up or down) or arena border.
static func is_near_cliff_edge(x: float, z: float, margin: float) -> bool:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var min_x: float = tile_min_x(gx)
	var max_x: float = min_x + TILE_SIZE
	var min_z: float = tile_min_z(gz)
	var max_z: float = min_z + TILE_SIZE
	var my_h: float = get_height(x, z)

	if x - min_x <= margin:
		if gx == 0 or absf(get_height(min_x - 0.15, z) - my_h) > 0.5:
			return true
	if max_x - x <= margin:
		if gx == GRID_SIZE - 1 or absf(get_height(max_x + 0.15, z) - my_h) > 0.5:
			return true
	if z - min_z <= margin:
		if gz == 0 or absf(get_height(x, min_z - 0.15) - my_h) > 0.5:
			return true
	if max_z - z <= margin:
		if gz == GRID_SIZE - 1 or absf(get_height(x, max_z + 0.15) - my_h) > 0.5:
			return true
	return false


# Returns true if (x, z) sits at the base (lower side) of an adjacent higher cliff face.
static func is_near_cliff_base(x: float, z: float, margin: float) -> bool:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var min_x: float = tile_min_x(gx)
	var max_x: float = min_x + TILE_SIZE
	var min_z: float = tile_min_z(gz)
	var max_z: float = min_z + TILE_SIZE
	var my_h: float = get_height(x, z)

	if x - min_x <= margin:
		if gx == 0 or get_height(min_x - 0.15, z) > my_h + 1.0:
			return true
	if max_x - x <= margin:
		if gx == GRID_SIZE - 1 or get_height(max_x + 0.15, z) > my_h + 1.0:
			return true
	if z - min_z <= margin:
		if gz == 0 or get_height(x, min_z - 0.15) > my_h + 1.0:
			return true
	if max_z - z <= margin:
		if gz == GRID_SIZE - 1 or get_height(x, max_z + 0.15) > my_h + 1.0:
			return true
	return false


# Returns true if tile (gx, gz) serves as the low entrance or high exit tile of any adjacent ramp.
static func is_ramp_endpoint_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not in_bounds(gx, gz):
		return false
	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if not in_bounds(nx, nz):
			continue
		var nr: int = _ramp_dir[_tidx(nx, nz)]
		if nr == RAMP_FLAT:
			continue
		# Ramp at (nx, nz) points along nr; its endpoints are (nx - dx, nz - dz) and (nx + dx, nz + dz).
		var rdx: int = _DIR_DX[nr]
		var rdz: int = _DIR_DZ[nr]
		if (nx - rdx == gx and nz - rdz == gz) or (nx + rdx == gx and nz + rdz == gz):
			return true
	return false


# Returns true if world position (x, z) blocks a ramp tile or the walkable apron straight into
# a ramp's low entrance or high exit.
static func is_in_ramp_apron(x: float, z: float, extra_half_width: float = 0.0, apron_depth: float = 5.5) -> bool:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	if not is_flat_tile(gx, gz):
		return true
	var min_x: float = tile_min_x(gx)
	var max_x: float = min_x + TILE_SIZE
	var min_z: float = tile_min_z(gz)
	var max_z: float = min_z + TILE_SIZE
	var mid_x: float = min_x + TILE_SIZE * 0.5
	var mid_z: float = min_z + TILE_SIZE * 0.5
	var half_w: float = 4.6 + extra_half_width

	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if not in_bounds(nx, nz):
			continue
		var nr: int = _ramp_dir[_tidx(nx, nz)]
		if nr == RAMP_FLAT:
			continue
		var rdx: int = _DIR_DX[nr]
		var rdz: int = _DIR_DZ[nr]
		var is_endpoint: bool = (nx - rdx == gx and nz - rdz == gz) or (nx + rdx == gx and nz + rdz == gz)
		if not is_endpoint:
			continue
		# Edge facing the ramp tile.
		if d == RAMP_N and (z - min_z) <= apron_depth and absf(x - mid_x) <= half_w:
			return true
		if d == RAMP_S and (max_z - z) <= apron_depth and absf(x - mid_x) <= half_w:
			return true
		if d == RAMP_W and (x - min_x) <= apron_depth and absf(z - mid_z) <= half_w:
			return true
		if d == RAMP_E and (max_x - x) <= apron_depth and absf(z - mid_z) <= half_w:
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
# Validation Diagnostics (used by headless verification & tests)
# ==============================================================================

static func get_isolated_pit_count() -> int:
	ensure_initialized()
	var count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var my_t: int = _tiers[_tidx(gx, gz)]
			var all_higher: bool = true
			var has_neighbor: bool = false
			for d: int in range(1, 5):
				var nx: int = gx + _DIR_DX[d]
				var nz: int = gz + _DIR_DZ[d]
				if not in_bounds(nx, nz):
					continue
				has_neighbor = true
				if _tiers[_tidx(nx, nz)] <= my_t:
					all_higher = false
					break
			if has_neighbor and all_higher:
				count += 1
	return count


static func get_isolated_pillar_count() -> int:
	ensure_initialized()
	var count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var my_t: int = _tiers[_tidx(gx, gz)]
			var all_lower: bool = true
			var has_neighbor: bool = false
			for d: int in range(1, 5):
				var nx: int = gx + _DIR_DX[d]
				var nz: int = gz + _DIR_DZ[d]
				if not in_bounds(nx, nz):
					continue
				has_neighbor = true
				if _tiers[_tidx(nx, nz)] >= my_t:
					all_lower = false
					break
			if has_neighbor and all_lower:
				count += 1
	return count


static func get_dead_end_ramp_count() -> int:
	ensure_initialized()
	var count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var idx: int = _tidx(gx, gz)
			var rd: int = _ramp_dir[idx]
			if rd == RAMP_FLAT:
				continue
			var t: int = _tiers[idx]
			var lx: int = gx - _DIR_DX[rd]
			var lz: int = gz - _DIR_DZ[rd]
			var hx: int = gx + _DIR_DX[rd]
			var hz: int = gz + _DIR_DZ[rd]
			if not in_bounds(lx, lz) or not in_bounds(hx, hz):
				count += 1
				continue
			var lidx: int = _tidx(lx, lz)
			var hidx: int = _tidx(hx, hz)
			if _ramp_dir[lidx] != RAMP_FLAT or _tiers[lidx] != t:
				count += 1
				continue
			if _ramp_dir[hidx] != RAMP_FLAT or _tiers[hidx] != t + 1:
				count += 1
				continue
	return count


static func compute_reachable_tiles() -> PackedByteArray:
	ensure_initialized()
	var total: int = GRID_SIZE * GRID_SIZE
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)

	var queue: Array[Vector2i] = [Vector2i(SPAWN_GX_MIN, SPAWN_GZ_MIN)]
	visited[_tidx(SPAWN_GX_MIN, SPAWN_GZ_MIN)] = 1
	var head: int = 0

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var cidx: int = _tidx(cur.x, cur.y)
		var ct: int = _tiers[cidx]
		var cr: int = _ramp_dir[cidx]

		for d: int in range(1, 5):
			var nx: int = cur.x + _DIR_DX[d]
			var nz: int = cur.y + _DIR_DZ[d]
			if not in_bounds(nx, nz):
				continue
			var nidx: int = _tidx(nx, nz)
			if visited[nidx] == 1:
				continue
			if _can_step_between(cur.x, cur.y, ct, cr, nx, nz, _tiers[nidx], _ramp_dir[nidx], d):
				visited[nidx] = 1
				queue.append(Vector2i(nx, nz))

	return visited


static func _can_step_between(
	ax: int, az: int, at: int, ar: int,
	bx: int, bz: int, bt: int, br: int,
	dir_a_to_b: int
) -> bool:
	var opp: int = _DIR_OPP[dir_a_to_b]
	if ar == RAMP_FLAT and br == RAMP_FLAT:
		return at == bt
	if ar == RAMP_FLAT and br != RAMP_FLAT:
		# Entering ramp B from flat A: only via B's low end or B's high end.
		if br == dir_a_to_b:
			return at == bt # A is low end
		if br == opp:
			return at == bt + 1 # A is high end
		return false
	if ar != RAMP_FLAT and br == RAMP_FLAT:
		# Leaving ramp A onto flat B: only via A's high end or A's low end.
		if ar == dir_a_to_b:
			return bt == at + 1 # B is high end
		if ar == opp:
			return bt == at # B is low end
		return false
	# Two adjacent parallel ramps of same tier & direction form a wide ramp.
	if ar == br and at == bt and dir_a_to_b != ar and dir_a_to_b != _DIR_OPP[ar]:
		return true
	return false


static func get_reachable_tiers() -> Array[int]:
	var visited: PackedByteArray = compute_reachable_tiles()
	var seen := {}
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var idx: int = _tidx(gx, gz)
			if visited[idx] == 1 and _ramp_dir[idx] == RAMP_FLAT:
				seen[_tiers[idx]] = true
	var out: Array[int] = []
	for t: int in range(MIN_TIER, MAX_TIER + 1):
		if seen.has(t):
			out.append(t)
	return out


static func get_reachable_tile_count() -> int:
	var visited: PackedByteArray = compute_reachable_tiles()
	var count: int = 0
	for i: int in range(visited.size()):
		if visited[i] == 1:
			count += 1
	return count


static func get_tier_flat_counts() -> Array[int]:
	ensure_initialized()
	var counts: Array[int] = []
	counts.resize(TIER_COUNT)
	counts.fill(0)
	for i: int in range(GRID_SIZE * GRID_SIZE):
		if _ramp_dir[i] == RAMP_FLAT:
			counts[_tiers[i] - MIN_TIER] += 1
	return counts


# ==============================================================================
# Macro-Contour Terraced Grid & Connected Ramp Generation
# ==============================================================================

static func _generate_grid(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Broad, low-frequency macro contour field -> sweeping highland plateaus cascading to valleys.
	var macro_noise := FastNoiseLite.new()
	macro_noise.seed = seed_val ^ 0x1A2B3C
	macro_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	macro_noise.frequency = 1.0 / 138.0
	macro_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	macro_noise.fractal_octaves = 2
	macro_noise.fractal_lacunarity = 2.0
	macro_noise.fractal_gain = 0.32

	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = seed_val ^ 0x5E6F71
	ridge_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	ridge_noise.frequency = 1.0 / 108.0
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	ridge_noise.fractal_octaves = 2
	ridge_noise.fractal_lacunarity = 2.0
	ridge_noise.fractal_gain = 0.28

	# Secondary Perlin forest-density mask (open glades < 0.45, lush groves > 0.55).
	_forest_noise = FastNoiseLite.new()
	_forest_noise.seed = seed_val ^ 0xF02E57
	_forest_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_forest_noise.frequency = 1.0 / 56.0
	_forest_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_forest_noise.fractal_octaves = 2
	_forest_noise.fractal_lacunarity = 2.0
	_forest_noise.fractal_gain = 0.38
	_forest_offset = Vector2(rng.randf_range(-120.0, 120.0), rng.randf_range(-120.0, 120.0))

	var off_a := Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
	var off_b := Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
	var sweep_ang: float = rng.randf_range(0.0, TAU)
	var sweep_dir := Vector2(cos(sweep_ang), sin(sweep_ang))
	var cross_dir := Vector2(-sweep_dir.y, sweep_dir.x)

	var total: int = GRID_SIZE * GRID_SIZE
	var field := PackedFloat32Array()
	field.resize(total)
	var sorted_vals: Array[float] = []
	sorted_vals.resize(total)

	# Pass 1: Sample wide smooth macro contour field across 18x18 tiles.
	# Design creates dramatic high overlooks on the flanks/outer ridges and sweeping valleys in between.
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var c: Vector2 = tile_center(gx, gz)
			var n_macro: float = macro_noise.get_noise_2d(c.x + off_a.x, c.y + off_a.y)
			var n_ridge: float = ridge_noise.get_noise_2d(c.x + off_b.x, c.y + off_b.y)
			var sweep_coord: float = c.dot(sweep_dir) / HALF_WORLD
			var cross_coord: float = c.dot(cross_dir) / HALF_WORLD
			# Smooth macro slope with a curved ridge-to-valley undulation across the arena.
			var broad_wave: float = sin((sweep_coord + sin(cross_coord * 1.65) * 0.35) * 1.75) * 0.55
			# Slight radial uplift near far rim corners so T3-T4 overlooks frame the horizon.
			var dist_norm: float = clampf(c.length() / (HALF_WORLD * 1.15), 0.0, 1.0)
			var rim_lift: float = pow(dist_norm, 2.0) * 0.24
			# Anchor spawn neighborhood near mid-height (T2).
			var v: float = n_macro * 0.72 + n_ridge * 0.34 + broad_wave + rim_lift
			var idx: int = _tidx(gx, gz)
			field[idx] = v
			sorted_vals[idx] = v

	# Center spawn median gently so T2 naturally bridges T0-T1 valleys and T3-T4 highlands.
	sorted_vals.sort()
	var t_cuts: Array[float] = [
		sorted_vals[int(float(total) * 0.16)], # ~16% T0 deep valley floor
		sorted_vals[int(float(total) * 0.38)], # ~22% T1 lower valley terraces
		sorted_vals[int(float(total) * 0.64)], # ~26% T2 mid plateau (spawn level)
		sorted_vals[int(float(total) * 0.85)], # ~21% T3 upper overlooks
	] # ~15% T4 dramatic high peaks

	_tiers.resize(total)
	_ramp_dir.resize(total)
	_ramp_dir.fill(RAMP_FLAT)

	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var idx: int = _tidx(gx, gz)
			var v: float = field[idx]
			var t: int = 0
			if v >= t_cuts[3]:
				t = 4
			elif v >= t_cuts[2]:
				t = 3
			elif v >= t_cuts[1]:
				t = 2
			elif v >= t_cuts[0]:
				t = 1
			else:
				t = 0
			_tiers[idx] = t

	# Pass 2: Enforce central 2x2 flat spawn plaza on Tier 2 and soften immediate spawn neighborhood
	# so you can immediately climb high overlooks or drop into valleys.
	_lock_spawn_plaza()
	_smooth_broad_contours()
	_lock_spawn_plaza()
	_cleanup_isolated_features()
	_ensure_outer_high_plateaus(rng)
	_cleanup_isolated_features()

	# Pass 3: Place valid, connected 1-tile and 2-tile-wide cascading ramps (zero dead ends!).
	_place_connected_ramps(rng)

	# Pass 4: Merge any tiny unreachable flat islands (outside spawn component) into their dominant
	# reachable neighbor tier ONLY if no ramp can connect them, then re-verify zero pits/pillars & all 5 tiers.
	_finalize_connectivity_and_cleanup(rng)

	# Pass 5: Bake exact coplanar tile corner heights and elevation bounds.
	_bake_tile_corners()


static func _lock_spawn_plaza() -> void:
	for gz: int in range(SPAWN_GZ_MIN, SPAWN_GZ_MAX + 1):
		for gx: int in range(SPAWN_GX_MIN, SPAWN_GX_MAX + 1):
			_tiers[_tidx(gx, gz)] = SPAWN_TIER
			_ramp_dir[_tidx(gx, gz)] = RAMP_FLAT


# Single mild majority-smoothing pass removes 1-tile choppy speckles from the macro contour quantization
# while preserving crisp terraced mesas and valleys.
static func _smooth_broad_contours() -> void:
	var next_tiers: PackedInt32Array = _tiers.duplicate()
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			if is_spawn_tile(gx, gz):
				continue
			var idx: int = _tidx(gx, gz)
			var my_t: int = _tiers[idx]
			var same_count: int = 0
			var higher_min: int = 99
			var lower_max: int = -99
			var hist: Array[int] = [0, 0, 0, 0, 0]
			for d: int in range(1, 5):
				var nx: int = gx + _DIR_DX[d]
				var nz: int = gz + _DIR_DZ[d]
				if not in_bounds(nx, nz):
					continue
				var nt: int = _tiers[_tidx(nx, nz)]
				hist[nt] += 1
				if nt == my_t:
					same_count += 1
				elif nt > my_t:
					if nt < higher_min:
						higher_min = nt
				else:
					if nt > lower_max:
						lower_max = nt
			if same_count == 0:
				var best_t: int = my_t
				var best_c: int = -1
				for t: int in range(MIN_TIER, MAX_TIER + 1):
					if hist[t] > best_c:
						best_c = hist[t]
						best_t = t
				next_tiers[idx] = best_t
	_tiers = next_tiers


# Eliminates ALL isolated 1-tile pits and isolated 1-tile pillars (and single-tile orphans with 0 same-tier neighbors).
static func _cleanup_isolated_features() -> void:
	for _iter: int in range(12):
		var changed: bool = false
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				if is_spawn_tile(gx, gz):
					continue
				var idx: int = _tidx(gx, gz)
				if _ramp_dir[idx] != RAMP_FLAT:
					continue
				var my_t: int = _tiers[idx]
				var same_count: int = 0
				var all_higher: bool = true
				var all_lower: bool = true
				var min_n: int = 99
				var max_n: int = -99
				var hist: Array[int] = [0, 0, 0, 0, 0]
				var n_count: int = 0
				for d: int in range(1, 5):
					var nx: int = gx + _DIR_DX[d]
					var nz: int = gz + _DIR_DZ[d]
					if not in_bounds(nx, nz):
						continue
					n_count += 1
					var nt: int = _tiers[_tidx(nx, nz)]
					hist[nt] += 1
					if nt == my_t:
						same_count += 1
						all_higher = false
						all_lower = false
					elif nt > my_t:
						all_lower = false
						if nt < min_n:
							min_n = nt
					else:
						all_higher = false
						if nt > max_n:
							max_n = nt
				if n_count == 0:
					continue
				if all_higher:
					_tiers[idx] = min_n
					changed = true
				elif all_lower:
					_tiers[idx] = max_n
					changed = true
				elif same_count == 0:
					# Prevent lonely 1-tile saddle islands too.
					var best_t: int = my_t
					var best_c: int = -1
					for t: int in range(MIN_TIER, MAX_TIER + 1):
						if hist[t] > best_c:
							best_c = hist[t]
							best_t = t
					if best_t != my_t:
						_tiers[idx] = best_t
						changed = true
		if not changed:
			break


# Guarantees broad T3/T4 flat overlooks at distance >= 90m from spawn for watchtowers & Boss Portal.
static func _ensure_outer_high_plateaus(rng: RandomNumberGenerator) -> void:
	var high_outer_count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var c: Vector2 = tile_center(gx, gz)
			if c.length() >= 92.0 and _tiers[_tidx(gx, gz)] >= 3:
				high_outer_count += 1
	if high_outer_count >= 12:
		return

	# Stamp a natural 3x3 terraced highland bluff near one outer corner if a rare seed runs low.
	var corners: Array[Vector2i] = [
		Vector2i(1, 1), Vector2i(GRID_SIZE - 4, 1),
		Vector2i(1, GRID_SIZE - 4), Vector2i(GRID_SIZE - 4, GRID_SIZE - 4),
	]
	var base: Vector2i = corners[rng.randi_range(0, corners.size() - 1)]
	for dz: int in range(4):
		for dx: int in range(4):
			var gx: int = clampi(base.x + dx, 0, GRID_SIZE - 1)
			var gz: int = clampi(base.y + dz, 0, GRID_SIZE - 1)
			if is_spawn_tile(gx, gz):
				continue
			var is_inner: bool = (dx >= 1 and dx <= 2 and dz >= 1 and dz <= 2)
			var target_t: int = 4 if is_inner else maxi(_tiers[_tidx(gx, gz)], 3)
			_tiers[_tidx(gx, gz)] = target_t


# Strictly checks whether placing a ramp at (gx, gz) ascending in `dir` at base tier `base_tier`
# leaves BOTH its low end and high end opening onto FLAT tiles of exact tiers `base_tier` and `base_tier + 1`.
static func _is_valid_ramp_placement(gx: int, gz: int, dir: int, base_tier: int) -> bool:
	if not in_bounds(gx, gz) or is_spawn_tile(gx, gz):
		return false
	if base_tier < MIN_TIER or base_tier >= MAX_TIER:
		return false
	var idx: int = _tidx(gx, gz)
	if _ramp_dir[idx] != RAMP_FLAT:
		return false
	# Only convert a tile whose current tier is base_tier (low step) or base_tier + 1 (cut into high step).
	if _tiers[idx] != base_tier and _tiers[idx] != base_tier + 1:
		return false

	var lx: int = gx - _DIR_DX[dir]
	var lz: int = gz - _DIR_DZ[dir]
	var hx: int = gx + _DIR_DX[dir]
	var hz: int = gz + _DIR_DZ[dir]
	if not in_bounds(lx, lz) or not in_bounds(hx, hz):
		return false

	var lidx: int = _tidx(lx, lz)
	var hidx: int = _tidx(hx, hz)
	if _ramp_dir[lidx] != RAMP_FLAT or _tiers[lidx] != base_tier:
		return false
	if _ramp_dir[hidx] != RAMP_FLAT or _tiers[hidx] != base_tier + 1:
		return false

	# Ensure this tile is not already serving as the low/high endpoint of another ramp!
	if is_ramp_endpoint_tile(gx, gz):
		return false

	# Avoid creating any isolated 1-tile pit/pillar on this tile OR its 4 cardinal neighbors.
	var old_t: int = _tiers[idx]
	if old_t != base_tier:
		_tiers[idx] = base_tier
		var creates_iso: bool = _is_tile_isolated(gx, gz)
		if not creates_iso:
			for d: int in range(1, 5):
				var nx: int = gx + _DIR_DX[d]
				var nz: int = gz + _DIR_DZ[d]
				if in_bounds(nx, nz) and _is_tile_isolated(nx, nz):
					creates_iso = true
					break
		_tiers[idx] = old_t
		if creates_iso:
			return false

	return true


static func _is_tile_isolated(gx: int, gz: int) -> bool:
	var my_t: int = _tiers[_tidx(gx, gz)]
	var all_higher: bool = true
	var all_lower: bool = true
	var has_neighbor: bool = false
	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if not in_bounds(nx, nz):
			continue
		has_neighbor = true
		var nt: int = _tiers[_tidx(nx, nz)]
		if nt <= my_t:
			all_higher = false
		if nt >= my_t:
			all_lower = false
		if not all_higher and not all_lower:
			return false
	return has_neighbor and (all_higher or all_lower)


static func _commit_ramp(gx: int, gz: int, dir: int, base_tier: int) -> void:
	var idx: int = _tidx(gx, gz)
	_tiers[idx] = base_tier
	_ramp_dir[idx] = dir


static func _collect_valid_ramp_candidates() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			if is_spawn_tile(gx, gz):
				continue
			var cur_t: int = _tiers[_tidx(gx, gz)]
			if _ramp_dir[_tidx(gx, gz)] != RAMP_FLAT:
				continue
			for d: int in range(1, 5):
				# Option A: Ramp rises from cur_t to cur_t + 1.
				if cur_t < MAX_TIER and _is_valid_ramp_placement(gx, gz, d, cur_t):
					out.append({"gx": gx, "gz": gz, "dir": d, "base_tier": cur_t})
				# Option B: Ramp cuts into cur_t from cur_t - 1 up to cur_t.
				if cur_t > MIN_TIER and _is_valid_ramp_placement(gx, gz, d, cur_t - 1):
					out.append({"gx": gx, "gz": gz, "dir": d, "base_tier": cur_t - 1})
	return out


static func _find_parallel_partner(gx: int, gz: int, dir: int, base_tier: int) -> Vector2i:
	# Perpendicular directions for 2-tile-wide ramp pairs.
	var perp_dirs: Array[int]
	if dir == RAMP_N or dir == RAMP_S:
		perp_dirs = [RAMP_E, RAMP_W]
	else:
		perp_dirs = [RAMP_N, RAMP_S]
	for pd: int in perp_dirs:
		var px: int = gx + _DIR_DX[pd]
		var pz: int = gz + _DIR_DZ[pd]
		if _is_valid_ramp_placement(px, pz, dir, base_tier):
			return Vector2i(px, pz)
	return Vector2i(-1, -1)


static func _has_nearby_ramp(gx: int, gz: int, radius_tiles: int) -> bool:
	for dz: int in range(-radius_tiles, radius_tiles + 1):
		for dx: int in range(-radius_tiles, radius_tiles + 1):
			var nx: int = gx + dx
			var nz: int = gz + dz
			if in_bounds(nx, nz) and _ramp_dir[_tidx(nx, nz)] != RAMP_FLAT:
				return true
	return false


static func _place_connected_ramps(rng: RandomNumberGenerator) -> void:
	# Phase A: Try placing a 2-tile-wide cascading ramp on every adjacent tier step (0<->1, 1<->2, 2<->3, 3<->4),
	# plus ensure spawn plaza has immediate access to both lower and upper transitions.
	for tier_lo: int in range(MIN_TIER, MAX_TIER):
		var cands: Array[Dictionary] = _collect_valid_ramp_candidates()
		var matching_pairs: Array[Dictionary] = []
		for c: Dictionary in cands:
			if int(c["base_tier"]) != tier_lo:
				continue
			var gx: int = int(c["gx"])
			var gz: int = int(c["gz"])
			var d: int = int(c["dir"])
			var partner: Vector2i = _find_parallel_partner(gx, gz, d, tier_lo)
			if partner.x >= 0:
				matching_pairs.append({"gx": gx, "gz": gz, "dir": d, "base_tier": tier_lo, "partner": partner})
		if not matching_pairs.is_empty():
			# Prefer pairs reasonably close to the center on tier 1<->2 and 2<->3.
			matching_pairs.shuffle()
			var chosen: Dictionary = matching_pairs[rng.randi_range(0, matching_pairs.size() - 1)]
			var cgx: int = int(chosen["gx"])
			var cgz: int = int(chosen["gz"])
			var cd: int = int(chosen["dir"])
			var pt: Vector2i = chosen["partner"]
			_commit_ramp(cgx, cgz, cd, tier_lo)
			if _is_valid_ramp_placement(pt.x, pt.y, cd, tier_lo):
				_commit_ramp(pt.x, pt.y, cd, tier_lo)

	# Phase B: Iteratively connect EVERY unreachable flat component / tier to the spawn plaza.
	for _step: int in range(36):
		var visited: PackedByteArray = compute_reachable_tiles()
		var cands: Array[Dictionary] = _collect_valid_ramp_candidates()
		var bridges: Array[Dictionary] = []
		for c: Dictionary in cands:
			var gx: int = int(c["gx"])
			var gz: int = int(c["gz"])
			var d: int = int(c["dir"])
			var lx: int = gx - _DIR_DX[d]
			var lz: int = gz - _DIR_DZ[d]
			var hx: int = gx + _DIR_DX[d]
			var hz: int = gz + _DIR_DZ[d]
			var l_reach: bool = visited[_tidx(lx, lz)] == 1
			var h_reach: bool = visited[_tidx(hx, hz)] == 1
			if l_reach != h_reach:
				bridges.append(c)
		if bridges.is_empty():
			break
		var pick: Dictionary = bridges[rng.randi_range(0, bridges.size() - 1)]
		var pgx: int = int(pick["gx"])
		var pgz: int = int(pick["gz"])
		var pd: int = int(pick["dir"])
		var pbt: int = int(pick["base_tier"])
		_commit_ramp(pgx, pgz, pd, pbt)
		# Widen to a 2-tile-wide ramp whenever a valid parallel partner is available!
		var partner: Vector2i = _find_parallel_partner(pgx, pgz, pd, pbt)
		if partner.x >= 0 and rng.randf() < 0.65 and _is_valid_ramp_placement(partner.x, partner.y, pd, pbt):
			_commit_ramp(partner.x, partner.y, pd, pbt)

	# Phase C: Guarantee at least 2 ramps per tier transition (for loops & alternate routes!)
	# using a mix of 2-tile-wide and 1-tile ramps spaced nicely around the map.
	for tier_lo: int in range(MIN_TIER, MAX_TIER):
		var target_ramps: int = 5 if (tier_lo == 1 or tier_lo == 2) else 4
		for _try_add: int in range(6):
			var cur_tier_ramps: int = _count_ramps_for_tier(tier_lo)
			if cur_tier_ramps >= target_ramps:
				break
			var cands: Array[Dictionary] = _collect_valid_ramp_candidates()
			var filtered: Array[Dictionary] = []
			for c: Dictionary in cands:
				if int(c["base_tier"]) != tier_lo:
					continue
				var gx: int = int(c["gx"])
				var gz: int = int(c["gz"])
				if not _has_nearby_ramp(gx, gz, 2):
					filtered.append(c)
			if filtered.is_empty():
				for c: Dictionary in cands:
					if int(c["base_tier"]) == tier_lo:
						filtered.append(c)
			if filtered.is_empty():
				break
			var pick: Dictionary = filtered[rng.randi_range(0, filtered.size() - 1)]
			var pgx: int = int(pick["gx"])
			var pgz: int = int(pick["gz"])
			var pd: int = int(pick["dir"])
			if not _is_valid_ramp_placement(pgx, pgz, pd, tier_lo):
				continue
			_commit_ramp(pgx, pgz, pd, tier_lo)
			if cur_tier_ramps + 1 < target_ramps and rng.randf() < 0.55:
				var partner: Vector2i = _find_parallel_partner(pgx, pgz, pd, tier_lo)
				if partner.x >= 0 and _is_valid_ramp_placement(partner.x, partner.y, pd, tier_lo):
					_commit_ramp(partner.x, partner.y, pd, tier_lo)


static func _count_ramps_for_tier(base_tier: int) -> int:
	var n: int = 0
	for i: int in range(GRID_SIZE * GRID_SIZE):
		if _ramp_dir[i] != RAMP_FLAT and _tiers[i] == base_tier:
			n += 1
	return n


static func _finalize_connectivity_and_cleanup(rng: RandomNumberGenerator) -> void:
	# If any tier 0..4 is still unreachable from spawn, carve a clean step terrace bridge and connect it.
	for _repair_pass: int in range(6):
		var reach_tiers: Array[int] = get_reachable_tiers()
		var missing: Array[int] = []
		for t: int in range(MIN_TIER, MAX_TIER + 1):
			if not reach_tiers.has(t):
				missing.append(t)
		if missing.is_empty():
			break

		for target_t: int in missing:
			var visited: PackedByteArray = compute_reachable_tiles()
			# Try to step from closest reachable tier (target_t - 1 or target_t + 1) into an adjacent plateau.
			var bridged: bool = false
			for dir_step: int in [-1, 1]:
				var src_t: int = target_t + dir_step
				if src_t < MIN_TIER or src_t > MAX_TIER:
					continue
				var lo_t: int = mini(target_t, src_t)
				for gz: int in range(1, GRID_SIZE - 1):
					if bridged:
						break
					for gx: int in range(1, GRID_SIZE - 1):
						if is_spawn_tile(gx, gz) or _ramp_dir[_tidx(gx, gz)] != RAMP_FLAT:
							continue
						if visited[_tidx(gx, gz)] != 1 or _tiers[_tidx(gx, gz)] != src_t:
							continue
						if is_ramp_endpoint_tile(gx, gz):
							continue
						for d: int in range(1, 5):
							var ax: int = gx + _DIR_DX[d]
							var az: int = gz + _DIR_DZ[d]
							var bx: int = gx + _DIR_DX[d] * 2
							var bz: int = gz + _DIR_DZ[d] * 2
							if not in_bounds(bx, bz) or is_spawn_tile(ax, az) or is_spawn_tile(bx, bz):
								continue
							if _ramp_dir[_tidx(ax, az)] != RAMP_FLAT or _ramp_dir[_tidx(bx, bz)] != RAMP_FLAT:
								continue
							if is_ramp_endpoint_tile(ax, az) or is_ramp_endpoint_tile(bx, bz):
								continue
							# Create a clean flat target_t landing at (bx, bz) and a ramp at (ax, az).
							var old_at: int = _tiers[_tidx(ax, az)]
							var old_bt: int = _tiers[_tidx(bx, bz)]
							_tiers[_tidx(ax, az)] = lo_t
							_tiers[_tidx(bx, bz)] = target_t
							var rdir: int = d if src_t < target_t else _DIR_OPP[d]
							if _is_valid_ramp_placement(ax, az, rdir, lo_t):
								_commit_ramp(ax, az, rdir, lo_t)
								bridged = true
								break
							_tiers[_tidx(ax, az)] = old_at
							_tiers[_tidx(bx, bz)] = old_bt
						if bridged:
							break

		# Run additional bridge pass after repairing tiers.
		var visited2: PackedByteArray = compute_reachable_tiles()
		var cands: Array[Dictionary] = _collect_valid_ramp_candidates()
		for c: Dictionary in cands:
			var gx: int = int(c["gx"])
			var gz: int = int(c["gz"])
			var d: int = int(c["dir"])
			var bt: int = int(c["base_tier"])
			var lx: int = gx - _DIR_DX[d]
			var lz: int = gz - _DIR_DZ[d]
			var hx: int = gx + _DIR_DX[d]
			var hz: int = gz + _DIR_DZ[d]
			if visited2[_tidx(lx, lz)] != visited2[_tidx(hx, hz)] and _is_valid_ramp_placement(gx, gz, d, bt):
				_commit_ramp(gx, gz, d, bt)
				visited2 = compute_reachable_tiles()

	# Final pass: remove any remaining isolated 1-tile pit/pillar on flat tiles (safe with ramps).
	for _iter: int in range(8):
		var changed: bool = false
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				if is_spawn_tile(gx, gz):
					continue
				var idx: int = _tidx(gx, gz)
				if _ramp_dir[idx] != RAMP_FLAT or is_ramp_endpoint_tile(gx, gz):
					continue
				var my_t: int = _tiers[idx]
				var all_higher: bool = true
				var all_lower: bool = true
				var min_n: int = 99
				var max_n: int = -99
				for d: int in range(1, 5):
					var nx: int = gx + _DIR_DX[d]
					var nz: int = gz + _DIR_DZ[d]
					if not in_bounds(nx, nz):
						continue
					var nt: int = _tiers[_tidx(nx, nz)]
					if nt <= my_t:
						all_higher = false
					if nt >= my_t:
						all_lower = false
					if nt > my_t and nt < min_n:
						min_n = nt
					if nt < my_t and nt > max_n:
						max_n = nt
				if all_higher and min_n < 99:
					_tiers[idx] = min_n
					changed = true
				elif all_lower and max_n > -99:
					_tiers[idx] = max_n
					changed = true
		if not changed:
			break

	# Count valid ramps and 2-tile-wide ramp pairs.
	_ramp_count = 0
	_wide_ramp_pair_count = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var idx: int = _tidx(gx, gz)
			var rd: int = _ramp_dir[idx]
			if rd == RAMP_FLAT:
				continue
			_ramp_count += 1
			var bt: int = _tiers[idx]
			# Count each parallel pair once (+X or +Z direction).
			if (rd == RAMP_N or rd == RAMP_S) and gx + 1 < GRID_SIZE:
				var ridx: int = _tidx(gx + 1, gz)
				if _ramp_dir[ridx] == rd and _tiers[ridx] == bt:
					_wide_ramp_pair_count += 1
			elif (rd == RAMP_E or rd == RAMP_W) and gz + 1 < GRID_SIZE:
				var bidx: int = _tidx(gx, gz + 1)
				if _ramp_dir[bidx] == rd and _tiers[bidx] == bt:
					_wide_ramp_pair_count += 1
	# Suppress unused parameter warning cleanly (kept for deterministic signature).
	if rng.seed == 0:
		pass


static func _bake_tile_corners() -> void:
	var total: int = GRID_SIZE * GRID_SIZE
	_h_nw.resize(total)
	_h_ne.resize(total)
	_h_sw.resize(total)
	_h_se.resize(total)

	_lowest_y = 1e9
	_highest_y = -1e9

	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var idx: int = _tidx(gx, gz)
			var base_y: float = float(_tiers[idx]) * STEP_HEIGHT
			var nw: float = base_y
			var ne: float = base_y
			var sw: float = base_y
			var se: float = base_y

			match _ramp_dir[idx]:
				RAMP_N:
					nw += STEP_HEIGHT
					ne += STEP_HEIGHT
				RAMP_S:
					sw += STEP_HEIGHT
					se += STEP_HEIGHT
				RAMP_E:
					ne += STEP_HEIGHT
					se += STEP_HEIGHT
				RAMP_W:
					nw += STEP_HEIGHT
					sw += STEP_HEIGHT

			_h_nw[idx] = nw
			_h_ne[idx] = ne
			_h_sw[idx] = sw
			_h_se[idx] = se

			_lowest_y = minf(_lowest_y, minf(minf(nw, ne), minf(sw, se)))
			_highest_y = maxf(_highest_y, maxf(maxf(nw, ne), maxf(sw, se)))

	_spawn_pos = Vector3(0.0, get_height(0.0, 0.0), 0.0)
