class_name TerrainMath
extends RefCounted

const GRID_SIZE: int = 18
const TILE_SIZE: float = 14.0
const HALF_WORLD: float = float(GRID_SIZE) * TILE_SIZE * 0.5 # 126.0m
const ARENA_RADIUS: float = HALF_WORLD # 126.0m (inscribed inside 252x252m square grid)
const STEP_HEIGHT: float = 4.8 # atan(4.8 / 14.0) = 18.93 deg slide-friendly ramp slope
const MIN_TIER: int = 0
const MAX_TIER: int = 5
const SKIRT_DEPTH: float = 12.0
const DEFAULT_SEED: int = 141041
const UNDULATION_AMP: float = 1.25 # +/- 1.25m continuous low-frequency corner height variation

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
static var _protected_mask: PackedByteArray = PackedByteArray()
static var _clearing_mask: PackedByteArray = PackedByteArray()
static var _h_nw: PackedFloat32Array = PackedFloat32Array()
static var _h_ne: PackedFloat32Array = PackedFloat32Array()
static var _h_sw: PackedFloat32Array = PackedFloat32Array()
static var _h_se: PackedFloat32Array = PackedFloat32Array()
static var _ramp_count: int = 0
static var _path_tile_count: int = 0
static var _branch_count: int = 0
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


static func is_path_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	return _path_mask[_idx(gx, gz)] == 1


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


# Returns true if (gx, gz) is directly in front of or behind a ramp mouth, so props keep ramp lanes clear.
static func is_near_ramp_lane(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return true
	if _ramp_dir[_idx(gx, gz)] != RAMP_FLAT:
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
# Seeded Megabonk-Style 2D Grid + Winding 3D Ramp Generator
# ==============================================================================

static func _generate_grid(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Seeded low-frequency wave phases for continuous +/-1.25m world-space corner undulation.
	_phase_a = rng.randf_range(0.0, TAU)
	_phase_b = rng.randf_range(0.0, TAU)
	_phase_c = rng.randf_range(0.0, TAU)
	_phase_d = rng.randf_range(0.0, TAU)

	var total: int = GRID_SIZE * GRID_SIZE
	_tiers.resize(total)
	_tiers.fill(-1)
	_ramp_dir.resize(total)
	_ramp_dir.fill(RAMP_FLAT)
	_path_mask.resize(total)
	_path_mask.fill(0)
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

	# 1) Central 2x2 flat spawn meadow at SPAWN_TIER (world (0,0) lies exactly at its center).
	for gz: int in range(SPAWN_GZ_MIN, SPAWN_GZ_MAX + 1):
		for gx: int in range(SPAWN_GX_MIN, SPAWN_GX_MAX + 1):
			var si: int = _idx(gx, gz)
			_tiers[si] = SPAWN_TIER
			_path_mask[si] = 1
			_protected_mask[si] = 1
			_clearing_mask[si] = 1
	_clearing_centers.append(Vector2.ZERO)

	# 2) Build a guaranteed connected winding valley loop across all 4 quadrants spanning tiers 0..5 (24.0m depth).
	# Keep outer anchors in [3..5] / [12..14] so summit sits >= 85m from spawn and well inside ARENA_RADIUS.
	var base_quads: Array[Vector2i] = [
		Vector2i(rng.randi_range(3, 5), rng.randi_range(3, 5)),     # NW
		Vector2i(rng.randi_range(12, 14), rng.randi_range(3, 5)),   # NE
		Vector2i(rng.randi_range(12, 14), rng.randi_range(12, 14)), # SE
		Vector2i(rng.randi_range(3, 5), rng.randi_range(12, 14)),   # SW
	]
	# Avoid inner corner (5,5)/(12,12) for the summit anchor so summit >= 89m from spawn.
	var rot: int = rng.randi_range(0, 3)
	var flip_dir: bool = rng.randf() < 0.5
	var waypoints: Array[Vector2i] = []
	for k: int in range(4):
		var qi: int = (rot + (4 - k if flip_dir else k)) % 4
		waypoints.append(base_quads[qi])
	var summit_anchor: Vector2i = waypoints[3]
	if tile_center(summit_anchor.x, summit_anchor.y).length() < 90.0:
		summit_anchor.x = 3 if summit_anchor.x <= 5 else 14
		waypoints[3] = summit_anchor

	# Tier profile along the winding main spine across all 6 tiers (0..5):
	# Spawn (T2, 9.6m) -> deep basin (T0, 0m) -> lower terrace (T1, 4.8m) -> ridge (T3, 14.4m) -> summit (T5, 24.0m).
	# Tier 4 (19.2m) is interpolated cleanly along the ascent from T3 to T5.
	var wp_tiers: Array[int] = [0, 1, 3, 5]
	var start_cell: Vector2i = _pick_spawn_exit(waypoints[0])

	var main_chain: Array[Vector2i] = [start_cell]
	var used_in_main: Dictionary = {}
	for gz: int in range(SPAWN_GZ_MIN, SPAWN_GZ_MAX + 1):
		for gx: int in range(SPAWN_GX_MIN, SPAWN_GX_MAX + 1):
			used_in_main[_idx(gx, gz)] = true
	used_in_main.erase(_idx(start_cell.x, start_cell.y))

	var cur_cell: Vector2i = start_cell
	var wp_indices: Array[int] = [0]
	for w: int in range(waypoints.size()):
		var target: Vector2i = waypoints[w]
		var seg: Array[Vector2i] = _carve_winding_segment(cur_cell, target, used_in_main, rng)
		if seg.size() >= 2:
			for s_i: int in range(1, seg.size()):
				var p: Vector2i = seg[s_i]
				main_chain.append(p)
				used_in_main[_idx(p.x, p.y)] = true
			cur_cell = seg[seg.size() - 1]
		wp_indices.append(main_chain.size() - 1)

	var node_tiers: Array[int] = [SPAWN_TIER, wp_tiers[0], wp_tiers[1], wp_tiers[2], wp_tiers[3]]
	_stamp_chain_with_ramps(main_chain, wp_indices, node_tiers)

	# Stamp ONLY 2 additional small intentional 2x2 pockets (3 clearings total including spawn meadow).
	var summit: Vector2i = main_chain[main_chain.size() - 1]
	_stamp_plateau_patch(summit, 5, 2, rng, true)
	if wp_indices.size() >= 2:
		_stamp_plateau_patch(main_chain[wp_indices[1]], 0, 2, rng, true)

	# 3) Carve 3 interwoven winding cross-valleys linking distant quadrants across tiers.
	var branch_pairs: Array[Array] = []
	branch_pairs.append([wp_indices[4], wp_indices[1]])
	branch_pairs.append([wp_indices[2], wp_indices[4]])
	branch_pairs.append([wp_indices[1], wp_indices[3]])
	for bp: Array in branch_pairs:
		var idx_a: int = int(bp[0])
		var idx_b: int = int(bp[1])
		if idx_a < 0 or idx_a >= main_chain.size() or idx_b < 0 or idx_b >= main_chain.size():
			continue
		var cell_a: Vector2i = main_chain[idx_a]
		var cell_b: Vector2i = main_chain[idx_b]
		if cell_a == cell_b:
			continue
		if _try_carve_loop_branch(cell_a, cell_b, rng):
			_branch_count += 1

	# 4) Fill all remaining off-path tiles with tight terraced ledges, stepped ridges & narrow valleys.
	_fill_off_path_regions(rng)

	# 5) Single conservative pass removes isolated spikes without merging ridges into tabletops.
	_smooth_off_path_tiles(1)

	# 6) Break up any accidental 3x3 flat same-tier tabletops outside the 3 small 2x2 clearings.
	_break_large_tabletops(rng)

	# 7) Re-validate ramps, add extra interwoven terrace ramps, ensure all 6 tiers reachable, and bake undulating corners.
	_enforce_ramp_consistency()
	_add_interwoven_ramps(rng, 10)
	_enforce_ramp_consistency()
	_ensure_all_tiers_reachable()
	_bake_corner_heights()


static func _pick_spawn_exit(target: Vector2i) -> Vector2i:
	var best := Vector2i(SPAWN_GX_MIN, SPAWN_GZ_MIN)
	var best_d: int = 999999
	for gz: int in range(SPAWN_GZ_MIN, SPAWN_GZ_MAX + 1):
		for gx: int in range(SPAWN_GX_MIN, SPAWN_GX_MAX + 1):
			var d: int = absi(gx - target.x) + absi(gz - target.y)
			if d < best_d:
				best_d = d
				best = Vector2i(gx, gz)
	return best


static func _carve_winding_segment(
	start: Vector2i,
	goal: Vector2i,
	blocked: Dictionary,
	rng: RandomNumberGenerator
) -> Array[Vector2i]:
	# Weighted A* search with seeded random edge costs produces organic winding paths
	# that avoid colliding with previously carved path tiles.
	var start_i: int = _idx(start.x, start.y)
	var goal_i: int = _idx(goal.x, goal.y)
	if start_i == goal_i:
		return [start]

	var open: Array[int] = [start_i]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start_i: 0.0}
	var f_score: Dictionary = {start_i: float(absi(goal.x - start.x) + absi(goal.y - start.y))}
	var noise_cost: PackedFloat32Array = PackedFloat32Array()
	noise_cost.resize(GRID_SIZE * GRID_SIZE)
	for i: int in range(noise_cost.size()):
		noise_cost[i] = rng.randf_range(0.0, 2.8)

	var max_iters: int = 1200
	var iters: int = 0
	var best_fallback: int = start_i
	var best_fb_dist: int = absi(goal.x - start.x) + absi(goal.y - start.y)

	while not open.is_empty() and iters < max_iters:
		iters += 1
		var best_pos: int = 0
		var cur: int = open[0]
		var best_f: float = float(f_score.get(cur, INF))
		for k: int in range(1, open.size()):
			var cand: int = open[k]
			var cf: float = float(f_score.get(cand, INF))
			if cf < best_f:
				best_f = cf
				cur = cand
				best_pos = k
		open.remove_at(best_pos)

		if cur == goal_i:
			return _reconstruct_path(came_from, cur)

		var cx: int = cur % GRID_SIZE
		var cz: int = cur / GRID_SIZE
		var d_goal: int = absi(goal.x - cx) + absi(goal.y - cz)
		if d_goal < best_fb_dist:
			best_fb_dist = d_goal
			best_fallback = cur

		var prev_dir: int = 0
		if came_from.has(cur):
			var p: int = int(came_from[cur])
			var pdx: int = cx - (p % GRID_SIZE)
			var pdz: int = cz - (p / GRID_SIZE)
			for d: int in range(1, 5):
				if _DIR_DX[d] == pdx and _DIR_DZ[d] == pdz:
					prev_dir = d
					break

		for d: int in range(1, 5):
			var nx: int = cx + _DIR_DX[d]
			var nz: int = cz + _DIR_DZ[d]
			# Keep paths inside [1..GRID_SIZE-2] and comfortably inside playable radius.
			if nx < 1 or nx >= GRID_SIZE - 1 or nz < 1 or nz >= GRID_SIZE - 1:
				continue
			if tile_center(nx, nz).length() > ARENA_RADIUS - 13.0:
				continue
			var ni: int = _idx(nx, nz)
			if ni != goal_i and blocked.has(ni):
				continue

			# Encourage straight runs of 2-3 tiles so 14m ramps have clean landings.
			var turn_penalty: float = 0.0
			if prev_dir != 0 and prev_dir != d:
				turn_penalty = 0.65
			var step_cost: float = 1.0 + noise_cost[ni] + turn_penalty
			var tent_g: float = float(g_score.get(cur, INF)) + step_cost
			if tent_g < float(g_score.get(ni, INF)):
				came_from[ni] = cur
				g_score[ni] = tent_g
				var h: float = float(absi(goal.x - nx) + absi(goal.y - nz))
				f_score[ni] = tent_g + h
				if not open.has(ni):
					open.append(ni)

	return _reconstruct_path(came_from, best_fallback)


static func _reconstruct_path(came_from: Dictionary, end_idx: int) -> Array[Vector2i]:
	var rev: Array[Vector2i] = []
	var cur: int = end_idx
	while true:
		rev.append(Vector2i(cur % GRID_SIZE, cur / GRID_SIZE))
		if not came_from.has(cur):
			break
		cur = int(came_from[cur])
	rev.reverse()
	return rev


static func _stamp_chain_with_ramps(
	chain: Array[Vector2i],
	wp_indices: Array[int],
	node_tiers: Array[int]
) -> void:
	if chain.is_empty():
		return

	# First mark all cells in chain as path and assign interpolated tiers per segment.
	var chain_tiers: Array[int] = []
	chain_tiers.resize(chain.size())
	for s: int in range(mini(wp_indices.size() - 1, node_tiers.size() - 1)):
		var i0: int = wp_indices[s]
		var i1: int = wp_indices[s + 1]
		var t0: int = node_tiers[s]
		var t1: int = node_tiers[s + 1]
		var span: int = maxi(i1 - i0, 1)
		for idx: int in range(i0, i1 + 1):
			var frac: float = float(idx - i0) / float(span)
			var interp_t: int = int(round(lerpf(float(t0), float(t1), frac)))
			chain_tiers[idx] = clampi(interp_t, MIN_TIER, MAX_TIER)

	# Stamp tiers onto the grid while keeping spawn plaza locked at SPAWN_TIER.
	for k: int in range(chain.size()):
		var p: Vector2i = chain[k]
		var gi: int = _idx(p.x, p.y)
		_path_mask[gi] = 1
		_protected_mask[gi] = 1
		if is_spawn_tile(p.x, p.y):
			_tiers[gi] = SPAWN_TIER
			chain_tiers[k] = SPAWN_TIER
		else:
			_tiers[gi] = chain_tiers[k]

	# Enforce max ±1 step along chain and place clean collinear ramps at tier transitions.
	for k: int in range(1, chain.size()):
		var prev_p: Vector2i = chain[k - 1]
		var cur_p: Vector2i = chain[k]
		var prev_t: int = _tiers[_idx(prev_p.x, prev_p.y)]
		var cur_t: int = _tiers[_idx(cur_p.x, cur_p.y)]
		if absi(cur_t - prev_t) > 1 and not is_spawn_tile(cur_p.x, cur_p.y):
			var clamped_t: int = prev_t + signi(cur_t - prev_t)
			_tiers[_idx(cur_p.x, cur_p.y)] = clamped_t

	# Convert any straight path tile sitting directly between t and t±1 into a clean ramp.
	for k: int in range(1, chain.size() - 1):
		var a: Vector2i = chain[k - 1]
		var b: Vector2i = chain[k]
		var c: Vector2i = chain[k + 1]
		if is_spawn_tile(b.x, b.y):
			continue
		var ib: int = _idx(b.x, b.y)
		if _ramp_dir[_idx(a.x, a.y)] != RAMP_FLAT:
			continue
		var ta: int = _tiers[_idx(a.x, a.y)]
		var tc: int = _tiers[_idx(c.x, c.y)]
		if absi(tc - ta) != 1:
			continue
		# Require collinear straight transition (not a corner).
		if a.x != c.x and a.y != c.y:
			continue
		var dir_ab: int = _cardinal_dir(a, b)
		var dir_bc: int = _cardinal_dir(b, c)
		if dir_ab == 0 or dir_ab != dir_bc:
			continue
		if tc == ta + 1:
			_tiers[ib] = ta
			_ramp_dir[ib] = dir_bc
			_ramp_count += 1
		else:
			_tiers[ib] = tc
			_ramp_dir[ib] = _DIR_OPP[dir_bc]
			_ramp_count += 1


static func _try_carve_loop_branch(cell_a: Vector2i, cell_b: Vector2i, rng: RandomNumberGenerator) -> bool:
	# Find a winding path between two existing path tiles through off-path cells.
	var blocked: Dictionary = {}
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var gi: int = _idx(gx, gz)
			if _path_mask[gi] == 1:
				blocked[gi] = true
	blocked.erase(_idx(cell_a.x, cell_a.y))
	blocked.erase(_idx(cell_b.x, cell_b.y))

	var seg: Array[Vector2i] = _carve_winding_segment(cell_a, cell_b, blocked, rng)
	if seg.size() < 4:
		return false

	var t_a: int = _tiers[_idx(cell_a.x, cell_a.y)]
	var t_b: int = _tiers[_idx(cell_b.x, cell_b.y)]
	var seg_len: int = seg.size()

	for k: int in range(1, seg_len - 1):
		var p: Vector2i = seg[k]
		var gi: int = _idx(p.x, p.y)
		if is_spawn_tile(p.x, p.y):
			continue
		var frac: float = float(k) / float(seg_len - 1)
		_tiers[gi] = clampi(int(round(lerpf(float(t_a), float(t_b), frac))), MIN_TIER, MAX_TIER)
		_path_mask[gi] = 1
		_protected_mask[gi] = 1

	# Smooth tier transitions and insert collinear ramps along branch.
	for k: int in range(1, seg_len - 1):
		var a: Vector2i = seg[k - 1]
		var b: Vector2i = seg[k]
		var c: Vector2i = seg[k + 1]
		if is_spawn_tile(b.x, b.y):
			continue
		var ib: int = _idx(b.x, b.y)
		if _ramp_dir[_idx(a.x, a.y)] != RAMP_FLAT or _ramp_dir[_idx(c.x, c.y)] != RAMP_FLAT:
			continue
		var ta: int = _tiers[_idx(a.x, a.y)]
		var tc: int = _tiers[_idx(c.x, c.y)]
		if absi(tc - ta) != 1:
			continue
		if a.x != c.x and a.y != c.y:
			continue
		var dir_ab: int = _cardinal_dir(a, b)
		var dir_bc: int = _cardinal_dir(b, c)
		if dir_ab == 0 or dir_ab != dir_bc:
			continue
		if tc == ta + 1:
			_tiers[ib] = ta
			_ramp_dir[ib] = dir_bc
			_ramp_count += 1
		else:
			_tiers[ib] = tc
			_ramp_dir[ib] = _DIR_OPP[dir_bc]
			_ramp_count += 1

	return true


static func _stamp_plateau_patch(
	center: Vector2i,
	tier: int,
	size: int,
	rng: RandomNumberGenerator,
	mark_clearing: bool = false
) -> void:
	var ox: int = -1 if rng.randf() < 0.5 else 0
	var oz: int = -1 if rng.randf() < 0.5 else 0
	var sum_pos := Vector2.ZERO
	var count_pos: int = 0
	for dz: int in range(size):
		for dx: int in range(size):
			var nx: int = clampi(center.x + ox + dx, 1, GRID_SIZE - 2)
			var nz: int = clampi(center.y + oz + dz, 1, GRID_SIZE - 2)
			if is_spawn_tile(nx, nz):
				continue
			if tile_center(nx, nz).length() > ARENA_RADIUS - 12.0:
				continue
			var ni: int = _idx(nx, nz)
			if _ramp_dir[ni] != RAMP_FLAT:
				continue
			if _protected_mask[ni] == 1 and _tiers[ni] != tier:
				continue
			_tiers[ni] = tier
			_protected_mask[ni] = 1
			if mark_clearing:
				_clearing_mask[ni] = 1
				sum_pos += tile_center(nx, nz)
				count_pos += 1
	if mark_clearing and count_pos > 0:
		_clearing_centers.append(sum_pos / float(count_pos))


static func _fill_off_path_regions(rng: RandomNumberGenerator) -> void:
	# Multi-source randomized BFS grows tight terraced ledges, stepped ridges, and narrow canyon drops.
	var frontier: Array[int] = []
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var gi: int = _idx(gx, gz)
			if _tiers[gi] >= 0:
				frontier.append(gi)

	while not frontier.is_empty():
		var pick: int = rng.randi_range(0, frontier.size() - 1)
		var cur: int = frontier[pick]
		frontier[pick] = frontier[frontier.size() - 1]
		frontier.pop_back()

		var cx: int = cur % GRID_SIZE
		var cz: int = cur / GRID_SIZE
		var ct: int = _tiers[cur]
		for d: int in range(1, 5):
			var nx: int = cx + _DIR_DX[d]
			var nz: int = cz + _DIR_DZ[d]
			if not _in_bounds(nx, nz):
				continue
			var ni: int = _idx(nx, nz)
			if _tiers[ni] >= 0:
				continue
			# Bias toward frequent terraced ledges & stepped ridges instead of giant flat tabletops.
			var roll: float = rng.randf()
			var nt: int = ct
			var is_border: bool = (nx == 0 or nx == GRID_SIZE - 1 or nz == 0 or nz == GRID_SIZE - 1)
			if roll < 0.44:
				nt = ct
			elif roll < 0.84:
				var up_chance: float = 0.64 if is_border else 0.52
				nt = clampi(ct + (1 if rng.randf() < up_chance else -1), MIN_TIER, MAX_TIER)
			else:
				var up_chance2: float = 0.65 if is_border else 0.50
				nt = clampi(ct + (2 if rng.randf() < up_chance2 else -2), MIN_TIER, MAX_TIER)
			_tiers[ni] = nt
			frontier.append(ni)

	# Safety fallback in case any cell stayed negative.
	for i: int in range(_tiers.size()):
		if _tiers[i] < 0:
			_tiers[i] = SPAWN_TIER


static func _smooth_off_path_tiles(passes: int) -> void:
	var tier_count: int = MAX_TIER - MIN_TIER + 1
	for _p: int in range(passes):
		var next_tiers: PackedInt32Array = _tiers.duplicate()
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var gi: int = _idx(gx, gz)
				if _protected_mask[gi] == 1 or _ramp_dir[gi] != RAMP_FLAT:
					continue
				var counts: Array[int] = []
				counts.resize(tier_count)
				counts.fill(0)
				for d: int in range(1, 5):
					var nx: int = gx + _DIR_DX[d]
					var nz: int = gz + _DIR_DZ[d]
					if _in_bounds(nx, nz):
						counts[_tiers[_idx(nx, nz)] - MIN_TIER] += 1
				var cur_t: int = _tiers[gi]
				var best_t: int = cur_t
				var best_c: int = counts[cur_t - MIN_TIER]
				for t_cand: int in range(MIN_TIER, MAX_TIER + 1):
					if counts[t_cand - MIN_TIER] > best_c:
						best_c = counts[t_cand - MIN_TIER]
						best_t = t_cand
				# Only collapse single-tile isolated pits/pillars (4 matching cardinal neighbors) to keep ridges crisp.
				if best_c >= 4:
					next_tiers[gi] = best_t
		_tiers = next_tiers


static func _break_large_tabletops(rng: RandomNumberGenerator) -> void:
	# Eliminate any accidental 3x3 same-tier flat tabletops by stepping an unprotected tile up or down by 1 tier.
	for gz: int in range(GRID_SIZE - 2):
		for gx: int in range(GRID_SIZE - 2):
			var base_i: int = _idx(gx, gz)
			var t0: int = _tiers[base_i]
			var all_flat_same: bool = true
			var candidates: Array[int] = []
			for dz: int in range(3):
				for dx: int in range(3):
					var gi: int = _idx(gx + dx, gz + dz)
					if _tiers[gi] != t0 or _ramp_dir[gi] != RAMP_FLAT:
						all_flat_same = false
						break
					if _protected_mask[gi] == 0 and _clearing_mask[gi] == 0:
						candidates.append(gi)
				if not all_flat_same:
					break
			if all_flat_same and not candidates.is_empty():
				var pick_i: int = candidates[rng.randi_range(0, candidates.size() - 1)]
				var delta: int = 1 if rng.randf() < 0.55 else -1
				var next_t: int = clampi(t0 + delta, MIN_TIER, MAX_TIER)
				if next_t == t0:
					next_t = clampi(t0 - delta, MIN_TIER, MAX_TIER)
				_tiers[pick_i] = next_t


static func _add_interwoven_ramps(rng: RandomNumberGenerator, max_extra: int) -> void:
	# Collect every flat non-clearing tile that cleanly bridges t -> t+1 across a cardinal axis.
	var candidates: Array[Vector3i] = []
	for gz: int in range(1, GRID_SIZE - 1):
		for gx: int in range(1, GRID_SIZE - 1):
			if is_spawn_tile(gx, gz) or _clearing_mask[_idx(gx, gz)] == 1:
				continue
			var gi: int = _idx(gx, gz)
			if _ramp_dir[gi] != RAMP_FLAT:
				continue
			var t: int = _tiers[gi]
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
				if _tiers[hi] == t + 1 and _tiers[li] == t:
					candidates.append(Vector3i(gx, gz, d))
					break

	# Shuffle deterministically.
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector3i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var added: int = 0
	for c: Vector3i in candidates:
		if added >= max_extra:
			break
		var gx: int = c.x
		var gz: int = c.y
		var d: int = c.z
		var gi: int = _idx(gx, gz)
		var hx: int = gx + _DIR_DX[d]
		var hz: int = gz + _DIR_DZ[d]
		var lx: int = gx + _DIR_DX[_DIR_OPP[d]]
		var lz: int = gz + _DIR_DZ[_DIR_OPP[d]]
		var hi: int = _idx(hx, hz)
		var li: int = _idx(lx, lz)
		if _ramp_dir[gi] != RAMP_FLAT or _ramp_dir[hi] != RAMP_FLAT or _ramp_dir[li] != RAMP_FLAT:
			continue
		if _tiers[hi] != _tiers[gi] + 1 or _tiers[li] != _tiers[gi]:
			continue
		_ramp_dir[gi] = d
		_path_mask[gi] = 1
		added += 1


static func _cardinal_dir(from_p: Vector2i, to_p: Vector2i) -> int:
	var dx: int = to_p.x - from_p.x
	var dz: int = to_p.y - from_p.y
	for d: int in range(1, 5):
		if _DIR_DX[d] == dx and _DIR_DZ[d] == dz:
			return d
	return 0


static func _enforce_ramp_consistency() -> void:
	# Guarantee every ramp tile bridges exactly low=t -> high=t+1 flat neighbors cleanly.
	_ramp_count = 0
	_path_tile_count = 0
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var gi: int = _idx(gx, gz)
			if _path_mask[gi] == 1:
				_path_tile_count += 1
			var rdir: int = _ramp_dir[gi]
			if rdir == RAMP_FLAT:
				continue
			var hx: int = gx + _DIR_DX[rdir]
			var hz: int = gz + _DIR_DZ[rdir]
			var lx: int = gx + _DIR_DX[_DIR_OPP[rdir]]
			var lz: int = gz + _DIR_DZ[_DIR_OPP[rdir]]
			if not _in_bounds(hx, hz) or not _in_bounds(lx, lz):
				_ramp_dir[gi] = RAMP_FLAT
				continue
			var hi: int = _idx(hx, hz)
			var li: int = _idx(lx, lz)
			var t: int = _tiers[gi]
			if _ramp_dir[hi] != RAMP_FLAT or _ramp_dir[li] != RAMP_FLAT:
				_ramp_dir[gi] = RAMP_FLAT
				continue
			if _tiers[hi] != t + 1 or _tiers[li] != t:
				_ramp_dir[gi] = RAMP_FLAT
				continue
			_ramp_count += 1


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
		var ct: int = _tiers[cur]
		var cr: int = _ramp_dir[cur]

		for d: int in range(1, 5):
			var nx: int = cx + _DIR_DX[d]
			var nz: int = cz + _DIR_DZ[d]
			if not _in_bounds(nx, nz):
				continue
			var ni: int = _idx(nx, nz)
			if visited[ni] == 1:
				continue
			var nt: int = _tiers[ni]
			var nr: int = _ramp_dir[ni]
			var passable: bool = false
			if ct == nt and cr == RAMP_FLAT and nr == RAMP_FLAT:
				passable = true
			elif cr == d and nt == ct + 1:
				passable = true
			elif cr == _DIR_OPP[d] and nt == ct:
				passable = true
			elif nr == _DIR_OPP[d] and ct == nt + 1:
				passable = true
			elif nr == d and ct == nt:
				passable = true
			elif cr != RAMP_FLAT and nr == cr and ct == nt:
				passable = true

			if passable:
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
				if visited[gi] == 1 and tile_center(gx, gz).length() <= ARENA_RADIUS - 10.0:
					tier_ok[_tiers[gi] - MIN_TIER] = true
		var all_ok: bool = true
		for ok: bool in tier_ok:
			if not ok:
				all_ok = false
				break
		if all_ok:
			return

		var bridged: bool = false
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
					_ramp_dir[gi] = d
					_path_mask[gi] = 1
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
	# Smooth continuous low-frequency rolling height variation in [-UNDULATION_AMP, +UNDULATION_AMP].
	var w1: float = sin(wx * 0.044 + _phase_a) * cos(wz * 0.041 + _phase_b)
	var w2: float = sin((wx * 0.72 - wz * 0.69) * 0.056 + _phase_c)
	var w3: float = cos((wx * 0.55 + wz * 0.83) * 0.034 + _phase_d)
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
			# Add identical shared-corner undulation so same-tier tiles & ramps stitch seamlessly.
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
