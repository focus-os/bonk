class_name TerrainMath
extends RefCounted

# Monumental Megabonk 14x14 discrete macro-forest terraced cliff + ramp grid:
#   TILE_SIZE = 36.0m -> 504m x 504m playable world, HALF_WORLD = ARENA_RADIUS = 252.0m
#   5 crisp elevation tiers (0..4), STEP_HEIGHT = 16.0m -> 64.0m total vertical valley depth
#   Ramp slope: atan(16.0 / 36.0) = 23.96 deg (~39.4m slope length per ramp; ~78.8m per 2-tile ski-run)
const GRID_SIZE: int = 14
const TILE_SIZE: float = 36.0
const HALF_WORLD: float = float(GRID_SIZE) * TILE_SIZE * 0.5 # 252.0m
const ARENA_RADIUS: float = HALF_WORLD # 252.0m
const STEP_HEIGHT: float = 16.0
const MIN_TIER: int = 0
const MAX_TIER: int = 4
const TIER_COUNT: int = MAX_TIER - MIN_TIER + 1 # 5 tiers (0..4)
const SKIRT_DEPTH: float = 20.0
const RELIEF_MAX_AMP: float = 1.35
const DEFAULT_SEED: int = 150042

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

# Central 2x2 flat spawn meadow (72m x 72m) covering tiles [6..7, 6..7]; world (0, 0) is its exact center.
const SPAWN_GX_MIN: int = 6
const SPAWN_GX_MAX: int = 7
const SPAWN_GZ_MIN: int = 6
const SPAWN_GZ_MAX: int = 7
const SPAWN_TIER: int = 2

const TARGET_CHAINED_RUNS: int = 3

static var _initialized: bool = false
static var _seed: int = DEFAULT_SEED
static var _tiers: PackedInt32Array = PackedInt32Array()
static var _ramp_dir: PackedInt32Array = PackedInt32Array()
static var _locked_tile: PackedByteArray = PackedByteArray()
static var _h_nw: PackedFloat32Array = PackedFloat32Array()
static var _h_ne: PackedFloat32Array = PackedFloat32Array()
static var _h_sw: PackedFloat32Array = PackedFloat32Array()
static var _h_se: PackedFloat32Array = PackedFloat32Array()
static var _ramp_count: int = 0
static var _wide_ramp_pair_count: int = 0
static var _chained_run_count: int = 0
static var _lowest_y: float = 0.0
static var _highest_y: float = 64.0
static var _spawn_pos: Vector3 = Vector3(0.0, 32.0, 0.0)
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


static func get_chained_ski_run_count() -> int:
	ensure_initialized()
	return _chained_run_count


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


static func is_near_cliff_seam(wx: float, wz: float, margin: float = 2.2) -> bool:
	ensure_initialized()
	var fx: float = (wx + HALF_WORLD) / TILE_SIZE
	var fz: float = (wz + HALF_WORLD) / TILE_SIZE
	var gx: int = int(floor(fx))
	var gz: int = int(floor(fz))
	if not in_bounds(gx, gz):
		return true
	var local_x: float = (fx - float(gx)) * TILE_SIZE
	var local_z: float = (fz - float(gz)) * TILE_SIZE
	var my_tier: int = get_tier(gx, gz)
	var my_ramp: int = get_ramp_dir(gx, gz)
	if local_x < margin:
		if get_tier(gx - 1, gz) != my_tier and my_ramp != RAMP_W and get_ramp_dir(gx - 1, gz) != RAMP_E:
			return true
	elif local_x > TILE_SIZE - margin:
		if get_tier(gx + 1, gz) != my_tier and my_ramp != RAMP_E and get_ramp_dir(gx + 1, gz) != RAMP_W:
			return true
	if local_z < margin:
		if get_tier(gx, gz - 1) != my_tier and my_ramp != RAMP_N and get_ramp_dir(gx, gz - 1) != RAMP_S:
			return true
	elif local_z > TILE_SIZE - margin:
		if get_tier(gx, gz + 1) != my_tier and my_ramp != RAMP_S and get_ramp_dir(gx, gz + 1) != RAMP_N:
			return true
	return false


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


# Exact height interpolated on the exact NW -> SE mesh triangle diagonal matching
# TerrainMesh and the 2 triangular ConvexPolygonShape3D prisms per cell.
static func get_height(x: float, z: float) -> float:
	ensure_initialized()
	var fx: float = clampf((x + HALF_WORLD) / TILE_SIZE, 0.0, float(GRID_SIZE) - 0.0001)
	var fz: float = clampf((z + HALF_WORLD) / TILE_SIZE, 0.0, float(GRID_SIZE) - 0.0001)
	var gx: int = int(floor(fx))
	var gz: int = int(floor(fz))
	var u: float = fx - float(gx)
	var v: float = fz - float(gz)
	var idx: int = _tidx(gx, gz)
	var h_nw: float = _h_nw[idx]
	var h_ne: float = _h_ne[idx]
	var h_sw: float = _h_sw[idx]
	var h_se: float = _h_se[idx]
	if u >= v:
		# Upper-east triangle: (NW, NE, SE)
		return h_nw + (h_ne - h_nw) * u + (h_se - h_ne) * v
	# Lower-west triangle: (NW, SE, SW)
	return h_nw + (h_se - h_sw) * u + (h_sw - h_nw) * v


static func get_height_at(x: float, z: float) -> float:
	return get_height(x, z)


# Exact surface normal interpolated on the exact NW -> SE mesh triangle diagonal.
static func get_normal(x: float, z: float) -> Vector3:
	ensure_initialized()
	var fx: float = clampf((x + HALF_WORLD) / TILE_SIZE, 0.0, float(GRID_SIZE) - 0.0001)
	var fz: float = clampf((z + HALF_WORLD) / TILE_SIZE, 0.0, float(GRID_SIZE) - 0.0001)
	var gx: int = int(floor(fx))
	var gz: int = int(floor(fz))
	var u: float = fx - float(gx)
	var v: float = fz - float(gz)
	var idx: int = _tidx(gx, gz)
	var h_nw: float = _h_nw[idx]
	var h_ne: float = _h_ne[idx]
	var h_sw: float = _h_sw[idx]
	var h_se: float = _h_se[idx]
	if u >= v:
		# Triangle (NW, NE, SE): dh/dx = (h_ne - h_nw)/TS, dh/dz = (h_se - h_ne)/TS
		return Vector3(-(h_ne - h_nw), TILE_SIZE, -(h_se - h_ne)).normalized()
	# Triangle (NW, SE, SW): dh/dx = (h_se - h_sw)/TS, dh/dz = (h_sw - h_nw)/TS
	return Vector3(-(h_se - h_sw), TILE_SIZE, -(h_sw - h_nw)).normalized()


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
#   < 0.44 -> open glades (0 trees)
#   > 0.54 -> lush organic forest groves (clustered trees)
static func get_forest_density(x: float, z: float) -> float:
	ensure_initialized()
	if _forest_noise == null:
		return 0.5
	var raw: float = _forest_noise.get_noise_2d(x + _forest_offset.x, z + _forest_offset.y)
	var t: float = clampf(raw * 0.96 + 0.5, 0.0, 1.0)
	return smoothstep(0.18, 0.82, t)


static func is_in_valley_trough(_x: float, _z: float) -> bool:
	return false


# Returns true when (x, z) is within `radius` meters of a cliff step (vertical drop or rise > 1.5m).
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
		if absf(get_height(min_x - 0.15, z) - my_h) > 1.5:
			return true
	if dx_e <= radius and gx < GRID_SIZE - 1:
		if absf(get_height(max_x + 0.15, z) - my_h) > 1.5:
			return true
	if dz_n <= radius and gz > 0:
		if absf(get_height(x, min_z - 0.15) - my_h) > 1.5:
			return true
	if dz_s <= radius and gz < GRID_SIZE - 1:
		if absf(get_height(x, max_z + 0.15) - my_h) > 1.5:
			return true
	return false


# Returns true when (x, z) is within `margin` meters of a downward cliff drop on a flat tile.
static func is_near_cliff_drop(x: float, z: float, margin: float) -> bool:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	if not is_flat_tile(gx, gz):
		return false
	var my_h: float = get_height(x, z)
	var min_x: float = tile_min_x(gx)
	var max_x: float = min_x + TILE_SIZE
	var min_z: float = tile_min_z(gz)
	var max_z: float = min_z + TILE_SIZE
	if x - min_x <= margin and (gx == 0 or get_height(min_x - 0.15, z) < my_h - 1.5):
		return true
	if max_x - x <= margin and (gx == GRID_SIZE - 1 or get_height(max_x + 0.15, z) < my_h - 1.5):
		return true
	if z - min_z <= margin and (gz == 0 or get_height(x, min_z - 0.15) < my_h - 1.5):
		return true
	if max_z - z <= margin and (gz == GRID_SIZE - 1 or get_height(x, max_z + 0.15) < my_h - 1.5):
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
		if gx == 0 or absf(get_height(min_x - 0.15, z) - my_h) > 1.5:
			return true
	if max_x - x <= margin:
		if gx == GRID_SIZE - 1 or absf(get_height(max_x + 0.15, z) - my_h) > 1.5:
			return true
	if z - min_z <= margin:
		if gz == 0 or absf(get_height(x, min_z - 0.15) - my_h) > 1.5:
			return true
	if max_z - z <= margin:
		if gz == GRID_SIZE - 1 or absf(get_height(x, max_z + 0.15) - my_h) > 1.5:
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
		if gx == 0 or get_height(min_x - 0.15, z) > my_h + 1.5:
			return true
	if max_x - x <= margin:
		if gx == GRID_SIZE - 1 or get_height(max_x + 0.15, z) > my_h + 1.5:
			return true
	if z - min_z <= margin:
		if gz == 0 or get_height(x, min_z - 0.15) > my_h + 1.5:
			return true
	if max_z - z <= margin:
		if gz == GRID_SIZE - 1 or get_height(x, max_z + 0.15) > my_h + 1.5:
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
		var rdx: int = _DIR_DX[nr]
		var rdz: int = _DIR_DZ[nr]
		if (nx - rdx == gx and nz - rdz == gz) or (nx + rdx == gx and nz + rdz == gz):
			return true
	return false


# Returns true if world position (x, z) blocks a ramp tile or the wide walkable apron straight into
# a ramp's low entrance or high exit.
static func is_in_ramp_apron(x: float, z: float, extra_half_width: float = 0.0, apron_depth: float = 8.5) -> bool:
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
	var half_w: float = 12.5 + extra_half_width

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
		if d == RAMP_N and (z - min_z) <= apron_depth and absf(x - mid_x) <= half_w:
			return true
		if d == RAMP_S and (max_z - z) <= apron_depth and absf(x - mid_x) <= half_w:
			return true
		if d == RAMP_W and (x - min_x) <= apron_depth and absf(z - mid_z) <= half_w:
			return true
		if d == RAMP_E and (max_x - x) <= apron_depth and absf(z - mid_z) <= half_w:
			return true
	return false


# Returns the exact minimum horizontal Euclidean distance from (x, z) to any ramp tile footprint.
# Returns 0.0 if (x, z) lies inside a ramp tile (or INF if the map has no ramps).
static func distance_to_nearest_ramp_tile(x: float, z: float) -> float:
	ensure_initialized()
	var best_sq: float = INF
	for gz: int in range(GRID_SIZE):
		var rz0: float = tile_min_z(gz)
		var rz1: float = rz0 + TILE_SIZE
		var dz: float = 0.0
		if z < rz0:
			dz = rz0 - z
		elif z > rz1:
			dz = z - rz1
		for gx: int in range(GRID_SIZE):
			if _ramp_dir[_tidx(gx, gz)] == RAMP_FLAT:
				continue
			var rx0: float = tile_min_x(gx)
			var rx1: float = rx0 + TILE_SIZE
			var dx: float = 0.0
			if x < rx0:
				dx = rx0 - x
			elif x > rx1:
				dx = x - rx1
			var d_sq: float = dx * dx + dz * dz
			if d_sq < best_sq:
				best_sq = d_sq
				if best_sq <= 0.0:
					return 0.0
	return sqrt(best_sq) if best_sq < INF else INF


# Returns true if (x, z) is inside or within `margin` meters horizontally of any ramp tile footprint.
static func is_near_ramp_tile(x: float, z: float, margin: float) -> bool:
	return distance_to_nearest_ramp_tile(x, z) < margin


const RAMP_SIDE_CLEARANCE: float = 0.55
const _RING16_COS := [
	1.0, 0.92387953, 0.70710678, 0.38268343,
	0.0, -0.38268343, -0.70710678, -0.92387953,
	-1.0, -0.92387953, -0.70710678, -0.38268343,
	0.0, 0.38268343, 0.70710678, 0.92387953
]
const _RING16_SIN := [
	0.0, 0.38268343, 0.70710678, 0.92387953,
	1.0, 0.92387953, 0.70710678, 0.38268343,
	0.0, -0.38268343, -0.70710678, -0.92387953,
	-1.0, -0.92387953, -0.70710678, -0.38268343
]


static func _max_footprint_height(cx: float, cz: float, radius: float) -> float:
	var eff_r: float = minf(maxf(radius, 0.0), RAMP_SIDE_CLEARANCE)
	var max_h: float = get_height(cx, cz)
	for i: int in range(16):
		var h: float = get_height(cx + _RING16_COS[i] * eff_r, cz + _RING16_SIN[i] * eff_r)
		if h > max_h:
			max_h = h
	return max_h


static func _crosses_steep_step(
	from_x: float,
	from_z: float,
	to_x: float,
	to_z: float,
	max_seg_tan: float = 0.75,
	limit_y: float = -1.0e20
) -> bool:
	var dx: float = to_x - from_x
	var dz: float = to_z - from_z
	var seg_len: float = sqrt(dx * dx + dz * dz) / 4.0
	if seg_len <= 0.00001:
		return false
	var prev_h: float = get_height(from_x, from_z)
	var seg_lim: float = seg_len * max_seg_tan + 0.10
	for s: int in range(1, 5):
		var t: float = float(s) * 0.25
		var cur_h: float = get_height(from_x + dx * t, from_z + dz * t)
		# One-way upward check: never reject crossing over terrain at or below limit_y.
		if cur_h > limit_y and cur_h - prev_h > seg_lim:
			return true
		prev_h = cur_h
	return false


static func depenetrate_horizontal(
	px: float,
	pz: float,
	current_y: float,
	radius: float,
	max_step_up: float = 0.85
) -> Vector2:
	ensure_initialized()
	var wall_r: float = minf(maxf(radius, 0.0), RAMP_SIDE_CLEARANCE)
	var limit_y: float = current_y + max_step_up
	var bound: float = HALF_WORLD - maxf(radius, 0.25)
	var rx: float = clampf(px, -bound, bound)
	var rz: float = clampf(pz, -bound, bound)
	var center_h: float = get_height(rx, rz)

	# Rescue if player center fell well below an overhanging ramp/cliff top (post-drop side-wall embed).
	if center_h > limit_y + 0.85:
		var best_x: float = rx
		var best_z: float = rz
		var found_floor: bool = false
		var rings: Array[float] = [0.25, 0.55, 0.85, 1.20]
		for rr: float in rings:
			for i: int in range(16):
				var tx: float = clampf(rx + _RING16_COS[i] * rr, -bound, bound)
				var tz: float = clampf(rz + _RING16_SIN[i] * rr, -bound, bound)
				if get_height(tx, tz) <= limit_y:
					best_x = tx
					best_z = tz
					found_floor = true
					break
			if found_floor:
				break
		if found_floor:
			rx = best_x
			rz = best_z
			center_h = get_height(rx, rz)
		else:
			return Vector2(rx, rz)

	# Push outward cleanly from any adjacent higher vertical wall/ramp side-wall within wall_r (0.55m).
	for _iter: int in range(3):
		var push_x: float = 0.0
		var push_z: float = 0.0
		var hit_count: int = 0
		for i: int in range(16):
			var cx: float = _RING16_COS[i]
			var sz: float = _RING16_SIN[i]
			var sx: float = rx + cx * wall_r
			var sz_pos: float = rz + sz * wall_r
			var sh: float = get_height(sx, sz_pos)
			if sh <= limit_y:
				continue
			var found_step: bool = false
			var t_wall: float = 1.0
			var prev_h: float = center_h
			for s: int in range(1, 5):
				var ts: float = float(s) * 0.25
				var mid_h: float = get_height(rx + cx * wall_r * ts, rz + sz * wall_r * ts)
				if mid_h > limit_y and mid_h - prev_h > 0.35:
					t_wall = ts
					found_step = true
					break
				prev_h = mid_h
			if not found_step:
				var sn: Vector3 = get_normal(sx, sz_pos)
				if sn.y >= 0.80:
					continue
				t_wall = 0.5
			var lo: float = maxf(t_wall - 0.25, 0.0)
			var hi: float = t_wall
			if found_step:
				for _b: int in range(4):
					var mid: float = (lo + hi) * 0.5
					if get_height(rx + cx * wall_r * mid, rz + sz * wall_r * mid) > limit_y:
						hi = mid
					else:
						lo = mid
			var pen: float = maxf(wall_r - lo * wall_r + 0.04, 0.0)
			if pen > 0.001:
				push_x -= cx * pen
				push_z -= sz * pen
				hit_count += 1
		if hit_count == 0:
			break
		var avg_x: float = push_x / float(hit_count)
		var avg_z: float = push_z / float(hit_count)
		var push_len: float = sqrt(avg_x * avg_x + avg_z * avg_z)
		if push_len < 0.002:
			break
		var step_d: float = minf(push_len * 1.45, wall_r + 0.18)
		var nx: float = clampf(rx + (avg_x / push_len) * step_d, -bound, bound)
		var nz: float = clampf(rz + (avg_z / push_len) * step_d, -bound, bound)
		var nh: float = get_height(nx, nz)
		if nh <= limit_y:
			rx = nx
			rz = nz
			center_h = nh
		else:
			break
	return Vector2(rx, rz)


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
	# Use actual body clearance (0.55m) for wall/side-wall rejection rather than wider 1.32m support radius.
	var eff_r: float = minf(maxf(radius, 0.0), RAMP_SIDE_CLEARANCE)
	var limit_y: float = current_y + max_step_up
	var bound: float = HALF_WORLD - maxf(radius, 0.25)
	var clamped_to_x: float = clampf(to_x, -bound, bound)
	var clamped_to_z: float = clampf(to_z, -bound, bound)
	var res_x: float = clampf(from_x, -bound, bound)
	var res_z: float = clampf(from_z, -bound, bound)

	# Resolve X axis independently for smooth wall sliding (one-way upward check only).
	if absf(clamped_to_x - res_x) > 0.00001:
		var cand_hx: float = _max_footprint_height(clamped_to_x, res_z, eff_r)
		if (cand_hx <= limit_y and not _crosses_steep_step(res_x, res_z, clamped_to_x, res_z, 0.75, limit_y)) or _is_walkable_ramp_step(res_x, res_z, clamped_to_x, res_z, current_y, eff_r, max_step_up, cand_hx):
			res_x = clamped_to_x
		else:
			var from_hx: float = _max_footprint_height(res_x, res_z, eff_r)
			var from_cx: float = get_height(res_x, res_z)
			var cand_cx: float = get_height(clamped_to_x, res_z)
			if cand_hx < from_hx and cand_cx <= limit_y and cand_cx <= from_cx and not _crosses_steep_step(res_x, res_z, clamped_to_x, res_z, 0.75, limit_y):
				res_x = clamped_to_x
			elif from_hx <= limit_y:
				var lo: float = res_x
				var hi: float = clamped_to_x
				for _step: int in range(6):
					var mid: float = (lo + hi) * 0.5
					if _max_footprint_height(mid, res_z, eff_r) <= limit_y and not _crosses_steep_step(res_x, res_z, mid, res_z, 0.75, limit_y):
						lo = mid
					else:
						hi = mid
				res_x = lo

	# Resolve Z axis independently against updated res_x (one-way upward check only).
	if absf(clamped_to_z - res_z) > 0.00001:
		var cand_hz: float = _max_footprint_height(res_x, clamped_to_z, eff_r)
		if (cand_hz <= limit_y and not _crosses_steep_step(res_x, res_z, res_x, clamped_to_z, 0.75, limit_y)) or _is_walkable_ramp_step(res_x, res_z, res_x, clamped_to_z, current_y, eff_r, max_step_up, cand_hz):
			res_z = clamped_to_z
		else:
			var from_hz: float = _max_footprint_height(res_x, res_z, eff_r)
			var from_cz: float = get_height(res_x, res_z)
			var cand_cz: float = get_height(res_x, clamped_to_z)
			if cand_hz < from_hz and cand_cz <= limit_y and cand_cz <= from_cz and not _crosses_steep_step(res_x, res_z, res_x, clamped_to_z, 0.75, limit_y):
				res_z = clamped_to_z
			elif from_hz <= limit_y:
				var lo: float = res_z
				var hi: float = clamped_to_z
				for _step: int in range(6):
					var mid: float = (lo + hi) * 0.5
					if _max_footprint_height(res_x, mid, eff_r) <= limit_y and not _crosses_steep_step(res_x, res_z, res_x, mid, 0.75, limit_y):
						lo = mid
					else:
						hi = mid
				res_z = lo

	var pushed: Vector2 = depenetrate_horizontal(res_x, res_z, current_y, radius, max_step_up)
	return Vector2(clampf(pushed.x, -bound, bound), clampf(pushed.y, -bound, bound))


static func _is_walkable_ramp_step(
	from_x: float,
	from_z: float,
	cand_x: float,
	cand_z: float,
	current_y: float,
	radius: float,
	max_step_up: float,
	cand_h: float
) -> bool:
	var dx: float = cand_x - from_x
	var dz: float = cand_z - from_z
	var step_d: float = sqrt(dx * dx + dz * dz)
	if step_d <= 0.00001:
		return false
	var eff_r: float = minf(maxf(radius, 0.0), RAMP_SIDE_CLEARANCE)
	var from_c: float = get_height(from_x, from_z)
	var cand_c: float = get_height(cand_x, cand_z)
	var max_walk_tan: float = 0.72
	var max_seg_tan: float = 0.75
	var min_walk_ny: float = 0.80
	# Anchor step-up strictly to current_y (no maxf(current_y, from_c) inflation).
	var limit_y: float = current_y + max_step_up
	if cand_c > current_y + maxf(max_step_up, step_d * max_walk_tan + 0.10):
		return false
	if cand_h > current_y + maxf(max_step_up, (step_d + eff_r) * max_walk_tan + 0.14):
		return false
	var cand_n: Vector3 = get_normal(cand_x, cand_z)
	# One-way upward: allow stepping down onto lower cliff/ramp drop lips without normal rejection.
	if cand_c > current_y and cand_n.y < min_walk_ny:
		return false

	# Sub-step continuity along (from -> cand): reject vertical side-wall jumps and lateral ramp crossings above limit_y.
	var move_dir := Vector2(dx / step_d, dz / step_d)
	var sub_len: float = step_d * 0.25
	var sub_lim: float = sub_len * max_seg_tan + 0.10
	var prev_h: float = from_c
	for s: int in range(1, 5):
		var t: float = float(s) * 0.25
		var sx: float = from_x + dx * t
		var sz: float = from_z + dz * t
		var sh: float = get_height(sx, sz)
		var dh: float = sh - prev_h
		if sh > limit_y and dh > sub_lim:
			return false
		var sn: Vector3 = get_normal(sx, sz)
		if sh > limit_y and sn.y < min_walk_ny:
			return false
		# Strictly reject lateral crossing across a ramp's vertical side-wall plane above limit_y.
		if sh > limit_y and prev_h <= limit_y and dh > 0.18:
			var n_xz := Vector2(sn.x, sn.z)
			if n_xz.length_squared() > 0.0064:
				var ramp_dir: Vector2 = n_xz.normalized()
				if absf(move_dir.dot(ramp_dir)) < 0.45:
					return false
		prev_h = sh

	# Verify all 16 footprint ring samples (at body clearance 0.55m); ignore lower drop-offs.
	var max_foot_h: float = maxf(cand_c, current_y) + eff_r * max_walk_tan + 0.14
	var sub_r_lim: float = (eff_r * 0.25) * max_seg_tan + 0.10
	for i: int in range(16):
		var ox: float = _RING16_COS[i] * eff_r
		var oz: float = _RING16_SIN[i] * eff_r
		if not _is_footprint_sample_walkable(cand_x, cand_z, cand_c, ox, oz, limit_y, max_foot_h, sub_r_lim, min_walk_ny):
			return false
	return true


static func _is_footprint_sample_walkable(
	cand_x: float,
	cand_z: float,
	cand_c: float,
	off_x: float,
	off_z: float,
	limit_y: float,
	max_foot_h: float,
	sub_r_lim: float,
	min_walk_ny: float
) -> bool:
	var px: float = cand_x + off_x
	var pz: float = cand_z + off_z
	var ph: float = get_height(px, pz)
	if ph <= limit_y:
		return true
	if ph > max_foot_h:
		return false
	var off_len: float = sqrt(off_x * off_x + off_z * off_z)
	var ray_dir: Vector2 = Vector2(off_x / maxf(off_len, 0.0001), off_z / maxf(off_len, 0.0001))
	var prev_h: float = cand_c
	for s: int in range(1, 5):
		var t: float = float(s) * 0.25
		var sx: float = cand_x + off_x * t
		var sz: float = cand_z + off_z * t
		var sh: float = get_height(sx, sz)
		var dh: float = sh - prev_h
		if sh > limit_y and dh > sub_r_lim:
			return false
		var sn: Vector3 = get_normal(sx, sz)
		if sh > limit_y and sn.y < min_walk_ny:
			return false
		if sh > limit_y and prev_h <= limit_y and dh > 0.18:
			var n_xz := Vector2(sn.x, sn.z)
			if n_xz.length_squared() > 0.0064 and absf(ray_dir.dot(n_xz.normalized())) < 0.45:
				return false
		prev_h = sh
	return true


# ==============================================================================
# Validation Diagnostics (used by headless verification & tests)
# ==============================================================================

static func get_isolated_pit_count() -> int:
	ensure_initialized()
	var count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			if _ramp_dir[_tidx(gx, gz)] != RAMP_FLAT:
				continue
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
			if _ramp_dir[_tidx(gx, gz)] != RAMP_FLAT:
				continue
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


# Counts narrow 1-tile walled alley trenches on flat tiles:
# opposite cardinal neighbors (E & W, or N & S) are both strictly higher than this tile's tier.
static func get_alley_trench_count() -> int:
	ensure_initialized()
	var count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			if _ramp_dir[_tidx(gx, gz)] != RAMP_FLAT:
				continue
			if _is_tile_alley_trench(gx, gz):
				count += 1
	return count


static func _is_tile_alley_trench(gx: int, gz: int) -> bool:
	var my_t: int = _tiers[_tidx(gx, gz)]
	var w_hi: bool = (gx > 0 and _tiers[_tidx(gx - 1, gz)] > my_t)
	var e_hi: bool = (gx < GRID_SIZE - 1 and _tiers[_tidx(gx + 1, gz)] > my_t)
	if w_hi and e_hi:
		return true
	var n_hi: bool = (gz > 0 and _tiers[_tidx(gx, gz - 1)] > my_t)
	var s_hi: bool = (gz < GRID_SIZE - 1 and _tiers[_tidx(gx, gz + 1)] > my_t)
	if n_hi and s_hi:
		return true
	return false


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
			var l_ok: bool = (
				(_ramp_dir[lidx] == RAMP_FLAT and _tiers[lidx] == t)
				or (_ramp_dir[lidx] == rd and _tiers[lidx] == t - 1)
			)
			var h_ok: bool = (
				(_ramp_dir[hidx] == RAMP_FLAT and _tiers[hidx] == t + 1)
				or (_ramp_dir[hidx] == rd and _tiers[hidx] == t + 1)
			)
			if not l_ok or not h_ok:
				count += 1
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
	var bfs_steps: int = 0
	var max_bfs_steps: int = total * 4

	while head < queue.size() and bfs_steps < max_bfs_steps:
		bfs_steps += 1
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
			if _can_step_between(ct, cr, _tiers[nidx], _ramp_dir[nidx], d):
				visited[nidx] = 1
				queue.append(Vector2i(nx, nz))

	return visited


static func _can_step_between(
	at: int, ar: int,
	bt: int, br: int,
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
	# Two aligned consecutive ramps form a chained 2-tile downhill mega ski-run.
	if ar == br and dir_a_to_b == ar and bt == at + 1:
		return true
	if ar == br and ar == opp and at == bt + 1:
		return true
	return false


static func get_unreachable_flat_tile_count() -> int:
	var visited: PackedByteArray = compute_reachable_tiles()
	var count: int = 0
	for i: int in range(GRID_SIZE * GRID_SIZE):
		if _ramp_dir[i] == RAMP_FLAT and visited[i] == 0:
			count += 1
	return count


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


static func _compute_chained_ski_runs() -> int:
	var count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var i1: int = _tidx(gx, gz)
			var rd: int = _ramp_dir[i1]
			if rd == RAMP_FLAT:
				continue
			var t1: int = _tiers[i1]
			var x2: int = gx + _DIR_DX[rd]
			var z2: int = gz + _DIR_DZ[rd]
			if not in_bounds(x2, z2):
				continue
			var i2: int = _tidx(x2, z2)
			if _ramp_dir[i2] != rd or _tiers[i2] != t1 + 1:
				continue
			# Require clean flat low entry and high exit (or further aligned ramp).
			var lx: int = gx - _DIR_DX[rd]
			var lz: int = gz - _DIR_DZ[rd]
			var hx: int = x2 + _DIR_DX[rd]
			var hz: int = z2 + _DIR_DZ[rd]
			if not in_bounds(lx, lz) or not in_bounds(hx, hz):
				continue
			var li: int = _tidx(lx, lz)
			var hi: int = _tidx(hx, hz)
			var l_ok: bool = (_ramp_dir[li] == RAMP_FLAT and _tiers[li] == t1)
			var h_ok: bool = (_ramp_dir[hi] == RAMP_FLAT and _tiers[hi] == t1 + 2)
			if l_ok and h_ok:
				count += 1
	return count


# ==============================================================================
# Macro-Contour Perlin Forest Generation, Chained Ski-Runs & 100% Connectivity
# ==============================================================================

static func _generate_grid(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Broad, low-frequency seeded Perlin noise (~6 tiles wavelength = 216m)
	# so sweeping ridges, broad plateaus, and valley basins form naturally.
	var macro_noise := FastNoiseLite.new()
	macro_noise.seed = seed_val ^ 0x1A2B3C
	macro_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	macro_noise.frequency = 1.0 / 216.0
	macro_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	macro_noise.fractal_octaves = 2
	macro_noise.fractal_lacunarity = 2.0
	macro_noise.fractal_gain = 0.28

	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = seed_val ^ 0x5E6F71
	ridge_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	ridge_noise.frequency = 1.0 / 180.0
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	ridge_noise.fractal_octaves = 1

	# Secondary Perlin forest-density mask (open glades < 0.44, lush groves > 0.54).
	_forest_noise = FastNoiseLite.new()
	_forest_noise.seed = seed_val ^ 0xF02E57
	_forest_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_forest_noise.frequency = 1.0 / 92.0
	_forest_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_forest_noise.fractal_octaves = 2
	_forest_noise.fractal_lacunarity = 2.0
	_forest_noise.fractal_gain = 0.38
	_forest_offset = Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))

	var off_a := Vector2(rng.randf_range(-350.0, 350.0), rng.randf_range(-350.0, 350.0))
	var off_b := Vector2(rng.randf_range(-350.0, 350.0), rng.randf_range(-350.0, 350.0))
	var sweep_ang: float = rng.randf_range(0.0, TAU)
	var sweep_dir := Vector2(cos(sweep_ang), sin(sweep_ang))
	var cross_dir := Vector2(-sweep_dir.y, sweep_dir.x)

	var total: int = GRID_SIZE * GRID_SIZE
	var field := PackedFloat32Array()
	field.resize(total)
	var sorted_vals: Array[float] = []
	sorted_vals.resize(total)

	# Pass 1: Sample broad smooth macro contour field across 14x14 tiles.
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var c: Vector2 = tile_center(gx, gz)
			var n_macro: float = macro_noise.get_noise_2d(c.x + off_a.x, c.y + off_a.y)
			var n_ridge: float = ridge_noise.get_noise_2d(c.x + off_b.x, c.y + off_b.y)
			var sweep_coord: float = c.dot(sweep_dir) / HALF_WORLD
			var cross_coord: float = c.dot(cross_dir) / HALF_WORLD
			# Gentle continental valley-to-ridge undulation spanning the full 504m map.
			var broad_wave: float = sin((sweep_coord + sin(cross_coord * 1.45) * 0.28) * 1.65) * 0.52
			var dist_norm: float = clampf(c.length() / (HALF_WORLD * 1.15), 0.0, 1.0)
			var rim_lift: float = pow(dist_norm, 2.0) * 0.20
			var v: float = n_macro * 0.78 + n_ridge * 0.22 + broad_wave + rim_lift
			var idx: int = _tidx(gx, gz)
			field[idx] = v
			sorted_vals[idx] = v

	sorted_vals.sort()
	var t_cuts: Array[float] = [
		sorted_vals[int(float(total) * 0.17)], # ~17% T0 deep valley floor
		sorted_vals[int(float(total) * 0.39)], # ~22% T1 lower valley terraces
		sorted_vals[int(float(total) * 0.63)], # ~24% T2 mid meadow (spawn level)
		sorted_vals[int(float(total) * 0.84)], # ~21% T3 upper overlooks
	] # ~16% T4 towering high peaks

	_tiers.resize(total)
	_ramp_dir.resize(total)
	_ramp_dir.fill(RAMP_FLAT)
	_locked_tile.resize(total)
	_locked_tile.fill(0)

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

	# Pass 2: Enforce broad 2x2 spawn meadow on Tier 2, ensure outer T3/T4 high plateaus,
	# and run strict morphological cleanup (zero 1-tile pits, pillars, or walled alley trenches).
	_lock_spawn_plaza()
	_ensure_outer_high_plateaus(rng)
	_cleanup_morphological()

	# Pass 3: Explicitly carve at least 3 chained 2-tile downhill mega ski-runs (32m vertical drop
	# across 78.8m uninterrupted 24 deg slope), including direct access near the spawn meadow.
	_carve_chained_mega_ski_runs(rng)
	_cleanup_morphological()

	# Pass 4: Connect 100% of flat playable tiles & add looping cross-connections.
	_connect_all_regions_and_add_loops(rng)

	# Pass 5: Final repair & morphological polish guaranteeing:
	#   0 isolated pits, 0 isolated pillars, 0 alley trenches, 0 dead-end ramps, 0 unreachable flat tiles.
	_finalize_invariants()

	# Pass 6: Bake exact triangle-matched tile corners with gentle continuous +-1.35m relief
	# ONLY on strictly interior plateau vertices (ramp edges & cliff breaks stay razor-clean).
	_bake_tile_corners(seed_val, rng)


static func _lock_spawn_plaza() -> void:
	for gz: int in range(SPAWN_GZ_MIN, SPAWN_GZ_MAX + 1):
		for gx: int in range(SPAWN_GX_MIN, SPAWN_GX_MAX + 1):
			var idx: int = _tidx(gx, gz)
			_tiers[idx] = SPAWN_TIER
			_ramp_dir[idx] = RAMP_FLAT
			_locked_tile[idx] = 1


static func _ensure_outer_high_plateaus(rng: RandomNumberGenerator) -> void:
	var high_outer_count: int = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var c: Vector2 = tile_center(gx, gz)
			if c.length() >= 158.0 and _tiers[_tidx(gx, gz)] >= 3:
				high_outer_count += 1
	if high_outer_count >= 12:
		return

	var corners: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(GRID_SIZE - 4, 0),
		Vector2i(0, GRID_SIZE - 4), Vector2i(GRID_SIZE - 4, GRID_SIZE - 4),
	]
	var base: Vector2i = corners[rng.randi_range(0, corners.size() - 1)]
	for dz: int in range(4):
		for dx: int in range(4):
			var gx: int = clampi(base.x + dx, 0, GRID_SIZE - 1)
			var gz: int = clampi(base.y + dz, 0, GRID_SIZE - 1)
			if is_spawn_tile(gx, gz):
				continue
			var is_inner: bool = (dx >= 1 and dx <= 2 and dz >= 1 and dz <= 2)
			var idx: int = _tidx(gx, gz)
			_tiers[idx] = 4 if is_inner else maxi(_tiers[idx], 3)


# Eliminates isolated 1-tile pits, isolated 1-tile pillars, 1-tile orphans, and narrow
# 1-tile walled alley trenches on unlocked flat tiles (never corrupting ramp endpoints).
static func _cleanup_morphological() -> void:
	for _iter: int in range(20):
		var changed: bool = false
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var idx: int = _tidx(gx, gz)
				if _locked_tile[idx] == 1 or _ramp_dir[idx] != RAMP_FLAT:
					continue
				if is_ramp_endpoint_tile(gx, gz):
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
				elif _is_tile_alley_trench(gx, gz):
					# Lift the narrow trench floor to match the lower of its opposing wall pair.
					var lift_t: int = my_t
					if gx > 0 and gx < GRID_SIZE - 1:
						var wt: int = _tiers[_tidx(gx - 1, gz)]
						var et: int = _tiers[_tidx(gx + 1, gz)]
						if wt > my_t and et > my_t:
							lift_t = maxi(lift_t, mini(wt, et))
					if gz > 0 and gz < GRID_SIZE - 1:
						var nt_s: int = _tiers[_tidx(gx, gz - 1)]
						var st_s: int = _tiers[_tidx(gx, gz + 1)]
						if nt_s > my_t and st_s > my_t:
							lift_t = maxi(lift_t, mini(nt_s, st_s))
					if lift_t != my_t:
						_tiers[idx] = lift_t
						changed = true
				elif same_count == 0:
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


# Explicitly carves >= 3 chained 2-tile downhill mega ski-runs (L=T, R1=T ramp d, R2=T+1 ramp d, H=T+2).
# Prioritizes:
#   1) A dramatic run descending from Spawn T2 -> T1 -> T0 (or climbing T2 -> T3 -> T4)
#   2) Complementary upper/lower chained runs across distinct quadrants.
static func _carve_chained_mega_ski_runs(rng: RandomNumberGenerator) -> void:
	var placed_centers: Array[Vector2] = []
	var target_base_tiers: Array[int] = [0, 2, 1] # T2->T0, T4->T2, T3->T1

	for slot: int in range(TARGET_CHAINED_RUNS):
		var want_base: int = target_base_tiers[slot]
		var best_cand: Dictionary = {}
		var best_score: float = -1e9

		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				for d: int in range(1, 5):
					var dx: int = _DIR_DX[d]
					var dz: int = _DIR_DZ[d]
					var lx: int = gx
					var lz: int = gz
					var r1x: int = gx + dx
					var r1z: int = gz + dz
					var r2x: int = gx + dx * 2
					var r2z: int = gz + dz * 2
					var hx: int = gx + dx * 3
					var hz: int = gz + dz * 3
					if not in_bounds(hx, hz) or not in_bounds(r1x, r1z) or not in_bounds(r2x, r2z):
						continue

					# Keep ramp tiles themselves strictly outside the 2x2 spawn meadow and locked tiles.
					if is_spawn_tile(r1x, r1z) or is_spawn_tile(r2x, r2z):
						continue
					var li: int = _tidx(lx, lz)
					var r1i: int = _tidx(r1x, r1z)
					var r2i: int = _tidx(r2x, r2z)
					var hi: int = _tidx(hx, hz)
					if _ramp_dir[li] != RAMP_FLAT or _ramp_dir[r1i] != RAMP_FLAT or _ramp_dir[r2i] != RAMP_FLAT or _ramp_dir[hi] != RAMP_FLAT:
						continue
					if _locked_tile[r1i] == 1 or _locked_tile[r2i] == 1:
						continue
					if is_ramp_endpoint_tile(r1x, r1z) or is_ramp_endpoint_tile(r2x, r2z):
						continue
					# Allow L or H to share the SPAWN meadow (instant canyon drop / ridge climb from spawn!),
					# but never overwrite an already-locked chained endpoint.
					if _locked_tile[li] == 1 and not is_spawn_tile(lx, lz):
						continue
					if _locked_tile[hi] == 1 and not is_spawn_tile(hx, hz):
						continue
					if is_spawn_tile(lx, lz) and want_base != SPAWN_TIER:
						continue
					if is_spawn_tile(hx, hz) and want_base + 2 != SPAWN_TIER:
						continue

					# Keep chained runs spaced nicely across the 504m world.
					var mid_pt := (tile_center(r1x, r1z) + tile_center(r2x, r2z)) * 0.5
					var too_close: bool = false
					for pc: Vector2 in placed_centers:
						if mid_pt.distance_to(pc) < TILE_SIZE * 3.0:
							too_close = true
							break
					if too_close:
						continue

					# Score by how naturally the existing contour aligns with (T, T, T+1, T+2)
					# plus mild bonus for spawn adjacency on slots 0..1.
					var cost: float = (
						absf(float(_tiers[li] - want_base))
						+ absf(float(_tiers[r1i] - want_base)) * 0.7
						+ absf(float(_tiers[r2i] - (want_base + 1))) * 0.7
						+ absf(float(_tiers[hi] - (want_base + 2)))
					)
					var spawn_touch_bonus: float = 0.0
					if slot <= 1 and (is_spawn_tile(lx, lz) or is_spawn_tile(hx, hz)):
						spawn_touch_bonus = 2.6
					var score: float = -cost + spawn_touch_bonus + rng.randf_range(0.0, 0.35)
					if score > best_score:
						best_score = score
						best_cand = {
							"lx": lx, "lz": lz,
							"r1x": r1x, "r1z": r1z,
							"r2x": r2x, "r2z": r2z,
							"hx": hx, "hz": hz,
							"dir": d, "base_tier": want_base,
							"mid": mid_pt,
						}

		if not best_cand.is_empty():
			var bt: int = int(best_cand["base_tier"])
			var d: int = int(best_cand["dir"])
			var li: int = _tidx(int(best_cand["lx"]), int(best_cand["lz"]))
			var r1i: int = _tidx(int(best_cand["r1x"]), int(best_cand["r1z"]))
			var r2i: int = _tidx(int(best_cand["r2x"]), int(best_cand["r2z"]))
			var hi: int = _tidx(int(best_cand["hx"]), int(best_cand["hz"]))
			_tiers[li] = bt
			_ramp_dir[li] = RAMP_FLAT
			_locked_tile[li] = 1
			_tiers[r1i] = bt
			_ramp_dir[r1i] = d
			_locked_tile[r1i] = 1
			_tiers[r2i] = bt + 1
			_ramp_dir[r2i] = d
			_locked_tile[r2i] = 1
			_tiers[hi] = bt + 2
			_ramp_dir[hi] = RAMP_FLAT
			_locked_tile[hi] = 1
			placed_centers.append(best_cand["mid"] as Vector2)

			# Broaden the high/low landings slightly perpendicular to the run so neither landing
			# is a 1-tile pit/pillar/alley trench.
			_ensure_landing_support(int(best_cand["lx"]), int(best_cand["lz"]), d, bt)
			_ensure_landing_support(int(best_cand["hx"]), int(best_cand["hz"]), d, bt + 2)


static func _ensure_landing_support(gx: int, gz: int, ramp_dir: int, target_tier: int) -> void:
	var perp_dirs: Array[int] = []
	if ramp_dir == RAMP_N or ramp_dir == RAMP_S:
		perp_dirs = [RAMP_E, RAMP_W]
	else:
		perp_dirs = [RAMP_N, RAMP_S]
	var same_count: int = 0
	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if in_bounds(nx, nz) and _ramp_dir[_tidx(nx, nz)] == RAMP_FLAT and _tiers[_tidx(nx, nz)] == target_tier:
			same_count += 1
	if same_count >= 1:
		return
	for pd: int in perp_dirs:
		var nx: int = gx + _DIR_DX[pd]
		var nz: int = gz + _DIR_DZ[pd]
		if not in_bounds(nx, nz) or is_spawn_tile(nx, nz):
			continue
		var nidx: int = _tidx(nx, nz)
		if _locked_tile[nidx] == 1 or _ramp_dir[nidx] != RAMP_FLAT:
			continue
		_tiers[nidx] = target_tier
		break


# Strictly checks whether placing a ramp at (gx, gz) ascending in `dir` at base tier `base_tier`
# leaves BOTH its low end and high end opening onto FLAT tiles of exact tiers `base_tier` and `base_tier + 1`.
static func _is_valid_ramp_placement(gx: int, gz: int, dir: int, base_tier: int) -> bool:
	if not in_bounds(gx, gz) or is_spawn_tile(gx, gz):
		return false
	if base_tier < MIN_TIER or base_tier >= MAX_TIER:
		return false
	var idx: int = _tidx(gx, gz)
	if _locked_tile[idx] == 1 or _ramp_dir[idx] != RAMP_FLAT:
		return false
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
	if is_ramp_endpoint_tile(gx, gz):
		return false

	return true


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
			var idx: int = _tidx(gx, gz)
			if _locked_tile[idx] == 1 or _ramp_dir[idx] != RAMP_FLAT:
				continue
			var cur_t: int = _tiers[idx]
			for d: int in range(1, 5):
				if cur_t < MAX_TIER and _is_valid_ramp_placement(gx, gz, d, cur_t):
					out.append({"gx": gx, "gz": gz, "dir": d, "base_tier": cur_t})
				if cur_t > MIN_TIER and _is_valid_ramp_placement(gx, gz, d, cur_t - 1):
					out.append({"gx": gx, "gz": gz, "dir": d, "base_tier": cur_t - 1})
	return out


static func _has_nearby_ramp(gx: int, gz: int, radius_tiles: int) -> bool:
	for dz: int in range(-radius_tiles, radius_tiles + 1):
		for dx: int in range(-radius_tiles, radius_tiles + 1):
			var nx: int = gx + dx
			var nz: int = gz + dz
			if in_bounds(nx, nz) and _ramp_dir[_tidx(nx, nz)] != RAMP_FLAT:
				return true
	return false


static func _connect_all_regions_and_add_loops(rng: RandomNumberGenerator) -> void:
	# Phase A: Connect every unreachable flat component reachable via a clean single-tile ramp.
	for _step: int in range(48):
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
			if visited[_tidx(lx, lz)] != visited[_tidx(hx, hz)]:
				bridges.append(c)
		if bridges.is_empty():
			break
		var pick: Dictionary = bridges[rng.randi_range(0, bridges.size() - 1)]
		_commit_ramp(int(pick["gx"]), int(pick["gz"]), int(pick["dir"]), int(pick["base_tier"]))

	# Phase B: Add looping cross-connections across all 4 tier transitions (0<->1, 1<->2, 2<->3, 3<->4)
	# so the map plays as a rich interconnected Megabonk ski-loop without introducing pits/pillars/trenches.
	for tier_lo: int in range(MIN_TIER, MAX_TIER):
		var target_ramps: int = 4 if (tier_lo == 1 or tier_lo == 2) else 3
		for _try_add: int in range(8):
			if _count_ramps_for_tier(tier_lo) >= target_ramps:
				break
			var cands: Array[Dictionary] = _collect_valid_ramp_candidates()
			var spaced: Array[Dictionary] = []
			var fallback: Array[Dictionary] = []
			for c: Dictionary in cands:
				if int(c["base_tier"]) != tier_lo:
					continue
				var cgx: int = int(c["gx"])
				var cgz: int = int(c["gz"])
				var cd: int = int(c["dir"])
				if _ramp_would_create_defect(cgx, cgz, cd, tier_lo):
					continue
				fallback.append(c)
				if not _has_nearby_ramp(cgx, cgz, 2):
					spaced.append(c)
			var pool: Array[Dictionary] = spaced if not spaced.is_empty() else fallback
			if pool.is_empty():
				break
			var pick: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
			var pgx: int = int(pick["gx"])
			var pgz: int = int(pick["gz"])
			var pd: int = int(pick["dir"])
			if _is_valid_ramp_placement(pgx, pgz, pd, tier_lo):
				_commit_ramp(pgx, pgz, pd, tier_lo)


static func _ramp_would_create_defect(gx: int, gz: int, _dir: int, base_tier: int) -> bool:
	var idx: int = _tidx(gx, gz)
	var old_t: int = _tiers[idx]
	var old_r: int = _ramp_dir[idx]
	_tiers[idx] = base_tier
	_ramp_dir[idx] = _dir
	var bad: bool = false
	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if not in_bounds(nx, nz):
			continue
		if _ramp_dir[_tidx(nx, nz)] == RAMP_FLAT:
			if _is_tile_isolated(nx, nz) or _is_tile_alley_trench(nx, nz):
				bad = true
				break
	_tiers[idx] = old_t
	_ramp_dir[idx] = old_r
	return bad


static func _count_ramps_for_tier(base_tier: int) -> int:
	var n: int = 0
	for i: int in range(GRID_SIZE * GRID_SIZE):
		if _ramp_dir[i] != RAMP_FLAT and _tiers[i] == base_tier:
			n += 1
	return n


# Guarantees 100% flat-tile reachability from spawn, all 5 tiers reachable,
# 0 isolated pits/pillars, 0 alley trenches, and 0 dead-end ramps.
static func _finalize_invariants() -> void:
	for _pass: int in range(64):
		# 0) Dissolve any non-locked dead-end ramp caused by prior morphological edits.
		var dissolved_dead: bool = false
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var idx: int = _tidx(gx, gz)
				var rd: int = _ramp_dir[idx]
				if rd == RAMP_FLAT or _locked_tile[idx] == 1:
					continue
				var t: int = _tiers[idx]
				var lx: int = gx - _DIR_DX[rd]
				var lz: int = gz - _DIR_DZ[rd]
				var hx: int = gx + _DIR_DX[rd]
				var hz: int = gz + _DIR_DZ[rd]
				if not in_bounds(lx, lz) or not in_bounds(hx, hz):
					_ramp_dir[idx] = RAMP_FLAT
					dissolved_dead = true
					continue
				var lidx: int = _tidx(lx, lz)
				var hidx: int = _tidx(hx, hz)
				var l_ok: bool = (
					(_ramp_dir[lidx] == RAMP_FLAT and _tiers[lidx] == t)
					or (_ramp_dir[lidx] == rd and _tiers[lidx] == t - 1)
				)
				var h_ok: bool = (
					(_ramp_dir[hidx] == RAMP_FLAT and _tiers[hidx] == t + 1)
					or (_ramp_dir[hidx] == rd and _tiers[hidx] == t + 1)
				)
				if not l_ok or not h_ok:
					_ramp_dir[idx] = RAMP_FLAT
					dissolved_dead = true
		if dissolved_dead:
			continue

		# 1) Try bridging any remaining unreachable flat island via a clean ramp.
		var visited: PackedByteArray = compute_reachable_tiles()
		var bridged_any: bool = false
		var cands: Array[Dictionary] = _collect_valid_ramp_candidates()
		for c: Dictionary in cands:
			var gx: int = int(c["gx"])
			var gz: int = int(c["gz"])
			var d: int = int(c["dir"])
			var lx: int = gx - _DIR_DX[d]
			var lz: int = gz - _DIR_DZ[d]
			var hx: int = gx + _DIR_DX[d]
			var hz: int = gz + _DIR_DZ[d]
			if visited[_tidx(lx, lz)] != visited[_tidx(hx, hz)] and _is_valid_ramp_placement(gx, gz, d, int(c["base_tier"])):
				_commit_ramp(gx, gz, d, int(c["base_tier"]))
				visited = compute_reachable_tiles()
				bridged_any = true

		# 2) Repair any remaining unreachable flat tile / stranded mini-island.
		if get_unreachable_flat_tile_count() > 0:
			var fixed_island: bool = false
			visited = compute_reachable_tiles()
			# 2a) Dissolve any non-locked ramp sitting entirely inside an unreachable component.
			for gz: int in range(GRID_SIZE):
				if fixed_island:
					break
				for gx: int in range(GRID_SIZE):
					var idx: int = _tidx(gx, gz)
					if _ramp_dir[idx] != RAMP_FLAT and visited[idx] == 0 and _locked_tile[idx] == 0:
						_ramp_dir[idx] = RAMP_FLAT
						fixed_island = true
						break
			# 2b) Bridge or assimilate an unreachable non-endpoint flat tile touching a reachable flat tile.
			if not fixed_island:
				for gz: int in range(GRID_SIZE):
					if fixed_island:
						break
					for gx: int in range(GRID_SIZE):
						var idx: int = _tidx(gx, gz)
						if _ramp_dir[idx] != RAMP_FLAT or visited[idx] == 1 or _locked_tile[idx] == 1:
							continue
						if is_ramp_endpoint_tile(gx, gz):
							continue
						var best_rt: int = -1
						var best_diff: int = 99
						for d: int in range(1, 5):
							var nx: int = gx + _DIR_DX[d]
							var nz: int = gz + _DIR_DZ[d]
							if not in_bounds(nx, nz):
								continue
							var nidx: int = _tidx(nx, nz)
							if visited[nidx] == 1 and _ramp_dir[nidx] == RAMP_FLAT:
								var diff: int = absi(_tiers[nidx] - _tiers[idx])
								if diff < best_diff:
									best_diff = diff
									best_rt = _tiers[nidx]
						if best_rt >= 0:
							var placed_ramp: bool = false
							if best_diff == 1:
								for d: int in range(1, 5):
									var lo_t: int = mini(_tiers[idx], best_rt)
									if _is_valid_ramp_placement(gx, gz, d, lo_t):
										_commit_ramp(gx, gz, d, lo_t)
										placed_ramp = true
										break
							if not placed_ramp:
								_tiers[idx] = best_rt
							fixed_island = true
							break
			# 2c) If still unreachable because a non-locked ramp blocks assimilation, dissolve one adjacent non-locked ramp.
			if not fixed_island:
				for gz: int in range(GRID_SIZE):
					if fixed_island:
						break
					for gx: int in range(GRID_SIZE):
						var idx: int = _tidx(gx, gz)
						if _ramp_dir[idx] != RAMP_FLAT or visited[idx] == 1:
							continue
						for d: int in range(1, 5):
							var nx: int = gx + _DIR_DX[d]
							var nz: int = gz + _DIR_DZ[d]
							if not in_bounds(nx, nz):
								continue
							var nidx: int = _tidx(nx, nz)
							if _ramp_dir[nidx] != RAMP_FLAT and _locked_tile[nidx] == 0:
								_ramp_dir[nidx] = RAMP_FLAT
								fixed_island = true
								break
						if fixed_island:
							break
			# 2d) If a locked support cluster is still isolated, match one bordering reachable non-spawn flat tile
			# (not a ramp endpoint) down/up to bridge the cluster cleanly.
			if not fixed_island:
				for gz: int in range(GRID_SIZE):
					if fixed_island:
						break
					for gx: int in range(GRID_SIZE):
						var idx: int = _tidx(gx, gz)
						if _ramp_dir[idx] != RAMP_FLAT or visited[idx] == 1:
							continue
						var my_t: int = _tiers[idx]
						for d: int in range(1, 5):
							var nx: int = gx + _DIR_DX[d]
							var nz: int = gz + _DIR_DZ[d]
							if not in_bounds(nx, nz) or is_spawn_tile(nx, nz):
								continue
							var nidx: int = _tidx(nx, nz)
							if visited[nidx] == 1 and _ramp_dir[nidx] == RAMP_FLAT and not is_ramp_endpoint_tile(nx, nz) and _locked_tile[nidx] == 0:
								_tiers[nidx] = my_t
								fixed_island = true
								break
							if visited[nidx] == 1 and _ramp_dir[nidx] == RAMP_FLAT and not is_ramp_endpoint_tile(gx, gz):
								_tiers[idx] = _tiers[nidx]
								_locked_tile[idx] = 0
								fixed_island = true
								break
						if fixed_island:
							break
			if fixed_island:
				continue

		# 3) Repair any remaining isolated 1-tile pit, pillar, or flat-tile alley trench.
		var morphed: bool = false
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var idx: int = _tidx(gx, gz)
				if _ramp_dir[idx] != RAMP_FLAT:
					continue
				if _is_tile_isolated(gx, gz) or _is_tile_alley_trench(gx, gz):
					var my_t: int = _tiers[idx]
					if _locked_tile[idx] == 1 or is_ramp_endpoint_tile(gx, gz):
						# First try widening an unlocked non-endpoint neighbor to match my_t and lock it as support
						# so the next pass cannot ping-pong it back.
						var fixed_n: bool = false
						for d: int in range(1, 5):
							var nx: int = gx + _DIR_DX[d]
							var nz: int = gz + _DIR_DZ[d]
							if not in_bounds(nx, nz) or is_spawn_tile(nx, nz):
								continue
							var nidx: int = _tidx(nx, nz)
							if _locked_tile[nidx] == 1 or _ramp_dir[nidx] != RAMP_FLAT or is_ramp_endpoint_tile(nx, nz):
								continue
							_tiers[nidx] = my_t
							_locked_tile[nidx] = 1
							morphed = true
							fixed_n = true
							break
						# Otherwise dissolve a non-locked adjacent ramp that pinned this tile into a trench/pillar.
						if not fixed_n:
							for d: int in range(1, 5):
								var nx: int = gx + _DIR_DX[d]
								var nz: int = gz + _DIR_DZ[d]
								if not in_bounds(nx, nz):
									continue
								var nidx: int = _tidx(nx, nz)
								if _ramp_dir[nidx] != RAMP_FLAT and _locked_tile[nidx] == 0:
									_ramp_dir[nidx] = RAMP_FLAT
									morphed = true
									fixed_n = true
									break
						# Last resort: match a non-locked neighbor tier and lock as support.
						if not fixed_n:
							for d: int in range(1, 5):
								var nx: int = gx + _DIR_DX[d]
								var nz: int = gz + _DIR_DZ[d]
								if not in_bounds(nx, nz) or is_spawn_tile(nx, nz):
									continue
								var nidx: int = _tidx(nx, nz)
								if _locked_tile[nidx] == 0 and _ramp_dir[nidx] == RAMP_FLAT:
									_tiers[nidx] = my_t
									_locked_tile[nidx] = 1
									morphed = true
									fixed_n = true
									break
					else:
						var target_t: int = my_t
						if _is_tile_alley_trench(gx, gz):
							# Prefer widening one unlocked opposing wall tile down to my_t so the valley
							# stays connected instead of severing a reachable corridor.
							var widened: bool = false
							for d: int in range(1, 5):
								var nx: int = gx + _DIR_DX[d]
								var nz: int = gz + _DIR_DZ[d]
								if not in_bounds(nx, nz) or is_spawn_tile(nx, nz):
									continue
								var nidx: int = _tidx(nx, nz)
								if _locked_tile[nidx] == 0 and _ramp_dir[nidx] == RAMP_FLAT and not is_ramp_endpoint_tile(nx, nz) and _tiers[nidx] > my_t:
									_tiers[nidx] = my_t
									morphed = true
									widened = true
									break
							if widened:
								continue
							if gx > 0 and gx < GRID_SIZE - 1:
								var wt: int = _tiers[_tidx(gx - 1, gz)]
								var et: int = _tiers[_tidx(gx + 1, gz)]
								if wt > my_t and et > my_t:
									target_t = maxi(target_t, mini(wt, et))
							if gz > 0 and gz < GRID_SIZE - 1:
								var nt_s: int = _tiers[_tidx(gx, gz - 1)]
								var st_s: int = _tiers[_tidx(gx, gz + 1)]
								if nt_s > my_t and st_s > my_t:
									target_t = maxi(target_t, mini(nt_s, st_s))
						else:
							var min_hi: int = 99
							var max_lo: int = -99
							for d: int in range(1, 5):
								var nx: int = gx + _DIR_DX[d]
								var nz: int = gz + _DIR_DZ[d]
								if not in_bounds(nx, nz):
									continue
								var nt: int = _tiers[_tidx(nx, nz)]
								if nt > my_t and nt < min_hi:
									min_hi = nt
								if nt < my_t and nt > max_lo:
									max_lo = nt
							if min_hi < 99:
								target_t = min_hi
							elif max_lo > -99:
								target_t = max_lo
						if target_t != my_t:
							_tiers[idx] = target_t
							morphed = true

		if not bridged_any and not morphed:
			if get_unreachable_flat_tile_count() == 0:
				break

	# Bounded safety pass (max 24 steps): assimilate any leftover unreachable flat tile
	# to its closest reachable flat neighbor tier (without spawning new ramps).
	for _safe_step: int in range(24):
		if get_unreachable_flat_tile_count() == 0:
			break
		var vis_final: PackedByteArray = compute_reachable_tiles()
		var snapped_any: bool = false
		for gz: int in range(GRID_SIZE):
			if snapped_any:
				break
			for gx: int in range(GRID_SIZE):
				var idx: int = _tidx(gx, gz)
				if _ramp_dir[idx] != RAMP_FLAT or vis_final[idx] == 1 or is_spawn_tile(gx, gz):
					continue
				if is_ramp_endpoint_tile(gx, gz):
					continue
				var best_rt: int = -1
				var best_diff: int = 99
				for d: int in range(1, 5):
					var nx: int = gx + _DIR_DX[d]
					var nz: int = gz + _DIR_DZ[d]
					if not in_bounds(nx, nz):
						continue
					var nidx: int = _tidx(nx, nz)
					if vis_final[nidx] == 1 and _ramp_dir[nidx] == RAMP_FLAT:
						var diff: int = absi(_tiers[nidx] - _tiers[idx])
						if diff < best_diff:
							best_diff = diff
							best_rt = _tiers[nidx]
				if best_rt >= 0:
					_tiers[idx] = best_rt
					snapped_any = true
					break
		if not snapped_any:
			break

	# Count final validated ramps, wide parallel pairs, and chained 2-tile ski-runs.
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
			if (rd == RAMP_N or rd == RAMP_S) and gx + 1 < GRID_SIZE:
				var ridx: int = _tidx(gx + 1, gz)
				if _ramp_dir[ridx] == rd and _tiers[ridx] == bt:
					_wide_ramp_pair_count += 1
			elif (rd == RAMP_E or rd == RAMP_W) and gz + 1 < GRID_SIZE:
				var bidx: int = _tidx(gx, gz + 1)
				if _ramp_dir[bidx] == rd and _tiers[bidx] == bt:
					_wide_ramp_pair_count += 1
	_chained_run_count = _compute_chained_ski_runs()


# Bakes tile corners with subtle continuous Perlin micro-relief (+-1.35m) on STRICTLY INTERIOR
# plateau vertices only (all 4 meeting tiles are in-bounds, flat, and identical tier).
# Ramp edges, chained ramp seams, cliff breaks, and border edges stay razor-clean at exact tier*STEP_HEIGHT.
static func _bake_tile_corners(seed_val: int, rng: RandomNumberGenerator) -> void:
	var relief_noise := FastNoiseLite.new()
	relief_noise.seed = seed_val ^ 0x7E11EF
	relief_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	relief_noise.frequency = 1.0 / 128.0
	relief_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	relief_noise.fractal_octaves = 2
	relief_noise.fractal_lacunarity = 2.0
	relief_noise.fractal_gain = 0.35
	var relief_off := Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-300.0, 300.0))

	var stride: int = GRID_SIZE + 1
	var v_relief := PackedFloat32Array()
	v_relief.resize(stride * stride)
	v_relief.fill(0.0)

	for vz: int in range(1, GRID_SIZE):
		var wz: float = tile_min_z(vz)
		for vx: int in range(1, GRID_SIZE):
			var i00: int = _tidx(vx - 1, vz - 1)
			var i10: int = _tidx(vx, vz - 1)
			var i01: int = _tidx(vx - 1, vz)
			var i11: int = _tidx(vx, vz)
			# Only apply relief when all 4 meeting tiles are flat and on the exact same tier.
			if (
				_ramp_dir[i00] != RAMP_FLAT
				or _ramp_dir[i10] != RAMP_FLAT
				or _ramp_dir[i01] != RAMP_FLAT
				or _ramp_dir[i11] != RAMP_FLAT
			):
				continue
			# Fade micro-relief weight to 0.0 on every vertex shared with OR adjacent to a ramp tile
			# so ramp-mouth and flanking tiles stay 100% flat with zero diagonal creases or snag lips.
			var near_ramp: bool = false
			for rgz: int in range(maxi(vz - 2, 0), mini(vz + 2, GRID_SIZE)):
				for rgx: int in range(maxi(vx - 2, 0), mini(vx + 2, GRID_SIZE)):
					if _ramp_dir[_tidx(rgx, rgz)] != RAMP_FLAT:
						near_ramp = true
						break
				if near_ramp:
					break
			if near_ramp:
				continue
			var t0: int = _tiers[i00]
			if _tiers[i10] != t0 or _tiers[i01] != t0 or _tiers[i11] != t0:
				continue
			var wx: float = tile_min_x(vx)
			var raw: float = relief_noise.get_noise_2d(wx + relief_off.x, wz + relief_off.y)
			v_relief[vz * stride + vx] = clampf(raw * 2.1, -RELIEF_MAX_AMP, RELIEF_MAX_AMP)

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

			var rd: int = _ramp_dir[idx]
			if rd == RAMP_FLAT:
				nw += v_relief[gz * stride + gx]
				ne += v_relief[gz * stride + (gx + 1)]
				sw += v_relief[(gz + 1) * stride + gx]
				se += v_relief[(gz + 1) * stride + (gx + 1)]
			else:
				match rd:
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
