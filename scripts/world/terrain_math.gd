class_name TerrainMath
extends RefCounted

const GRID_SIZE: int = 44
const TILE_SIZE: float = 5.5
const HALF_WORLD: float = float(GRID_SIZE) * TILE_SIZE * 0.5
const ARENA_RADIUS: float = 112.0
const STEP_HEIGHT: float = 2.7
const MIN_TIER: int = 0
const MAX_TIER: int = 3

# Ramp ascent direction constants:
# 0 = flat, 1 = +X, 2 = -X, 3 = +Z, 4 = -Z (ascending toward the higher neighbor).
const RAMP_FLAT: int = 0
const RAMP_POS_X: int = 1
const RAMP_NEG_X: int = 2
const RAMP_POS_Z: int = 3
const RAMP_NEG_Z: int = 4

# Cardinal neighbor offsets matching ramp direction indices 1..4.
const _DIR_DX: Array[int] = [0, 1, -1, 0, 0]
const _DIR_DZ: Array[int] = [0, 0, 0, 1, -1]
const _DIR_OPP: Array[int] = [0, 2, 1, 4, 3]

# Guaranteed 5x5 flat spawn plateau at Tier 2 (center world (0,0) sits inside [20..24, 20..24]).
# Front cliff edge is at gz=20 (z = -11.0m) dropping straight down into a Tier 0 vista basin.
const SPAWN_GX_MIN: int = 20
const SPAWN_GX_MAX: int = 24
const SPAWN_GZ_MIN: int = 20
const SPAWN_GZ_MAX: int = 24
const SPAWN_TIER: int = 2

static var _initialized: bool = false
static var _tiers: PackedInt32Array = PackedInt32Array()
static var _ramp_dir: PackedInt32Array = PackedInt32Array()
static var _ramp_count: int = 0


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_generate_grid()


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


static func get_tile_corner_height(gx: int, gz: int, u: float, v: float) -> float:
	ensure_initialized()
	var cx: int = clampi(gx, 0, GRID_SIZE - 1)
	var cz: int = clampi(gz, 0, GRID_SIZE - 1)
	var i: int = _idx(cx, cz)
	var base_tier: float = float(_tiers[i])
	var rdir: int = _ramp_dir[i]
	match rdir:
		RAMP_POS_X:
			return (base_tier + u) * STEP_HEIGHT
		RAMP_NEG_X:
			return (base_tier + (1.0 - u)) * STEP_HEIGHT
		RAMP_POS_Z:
			return (base_tier + v) * STEP_HEIGHT
		RAMP_NEG_Z:
			return (base_tier + (1.0 - v)) * STEP_HEIGHT
		_:
			return base_tier * STEP_HEIGHT


static func get_height(x: float, z: float) -> float:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var i: int = _idx(gx, gz)
	var base_tier: float = float(_tiers[i])
	var rdir: int = _ramp_dir[i]
	if rdir == RAMP_FLAT:
		return base_tier * STEP_HEIGHT

	var u: float = clampf((x - tile_min_x(gx)) / TILE_SIZE, 0.0, 1.0)
	var v: float = clampf((z - tile_min_z(gz)) / TILE_SIZE, 0.0, 1.0)
	match rdir:
		RAMP_POS_X:
			return (base_tier + u) * STEP_HEIGHT
		RAMP_NEG_X:
			return (base_tier + (1.0 - u)) * STEP_HEIGHT
		RAMP_POS_Z:
			return (base_tier + v) * STEP_HEIGHT
		RAMP_NEG_Z:
			return (base_tier + (1.0 - v)) * STEP_HEIGHT
		_:
			return base_tier * STEP_HEIGHT


static func get_normal(x: float, z: float) -> Vector3:
	ensure_initialized()
	var gx: int = world_to_tile_x(x)
	var gz: int = world_to_tile_z(z)
	var rdir: int = _ramp_dir[_idx(gx, gz)]
	match rdir:
		RAMP_POS_X:
			return Vector3(-STEP_HEIGHT, TILE_SIZE, 0.0).normalized()
		RAMP_NEG_X:
			return Vector3(STEP_HEIGHT, TILE_SIZE, 0.0).normalized()
		RAMP_POS_Z:
			return Vector3(0.0, TILE_SIZE, -STEP_HEIGHT).normalized()
		RAMP_NEG_Z:
			return Vector3(0.0, TILE_SIZE, STEP_HEIGHT).normalized()
		_:
			return Vector3.UP


static func is_flat_prop_tile(gx: int, gz: int) -> bool:
	ensure_initialized()
	if not _in_bounds(gx, gz):
		return false
	var i: int = _idx(gx, gz)
	if _ramp_dir[i] != RAMP_FLAT:
		return false
	var t: int = _tiers[i]
	for d: int in range(1, 5):
		var nx: int = gx + _DIR_DX[d]
		var nz: int = gz + _DIR_DZ[d]
		if not _in_bounds(nx, nz):
			return false
		var ni: int = _idx(nx, nz)
		if _tiers[ni] != t or _ramp_dir[ni] != RAMP_FLAT:
			return false
	return true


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
	var res_x: float = from_x
	var res_z: float = from_z

	# Resolve X axis independently for smooth wall sliding.
	if absf(to_x - from_x) > 0.00001:
		var cand_hx: float = _max_footprint_height(to_x, res_z, radius)
		if cand_hx <= limit_y:
			res_x = to_x
		else:
			var from_hx: float = _max_footprint_height(from_x, res_z, radius)
			var from_cx: float = get_height(from_x, res_z)
			var cand_cx: float = get_height(to_x, res_z)
			if cand_hx < from_hx and (cand_cx <= limit_y or cand_cx < from_cx):
				# Allow moving away from an overlapping wall ledge without entering another solid terrace.
				res_x = to_x
			elif from_hx <= limit_y:
				# Binary-search flush against the vertical cliff face.
				var lo: float = from_x
				var hi: float = to_x
				for _step: int in range(4):
					var mid: float = (lo + hi) * 0.5
					if _max_footprint_height(mid, res_z, radius) <= limit_y:
						lo = mid
					else:
						hi = mid
				res_x = lo

	# Resolve Z axis independently against updated res_x.
	if absf(to_z - from_z) > 0.00001:
		var cand_hz: float = _max_footprint_height(res_x, to_z, radius)
		if cand_hz <= limit_y:
			res_z = to_z
		else:
			var from_hz: float = _max_footprint_height(res_x, from_z, radius)
			var from_cz: float = get_height(res_x, from_z)
			var cand_cz: float = get_height(res_x, to_z)
			if cand_hz < from_hz and (cand_cz <= limit_y or cand_cz < from_cz):
				res_z = to_z
			elif from_hz <= limit_y:
				var lo: float = from_z
				var hi: float = to_z
				for _step: int in range(4):
					var mid: float = (lo + hi) * 0.5
					if _max_footprint_height(res_x, mid, radius) <= limit_y:
						lo = mid
					else:
						hi = mid
				res_z = lo

	return Vector2(res_x, res_z)


static func _generate_grid() -> void:
	var total: int = GRID_SIZE * GRID_SIZE
	_tiers.resize(total)
	_ramp_dir.resize(total)
	_ramp_dir.fill(RAMP_FLAT)
	_ramp_count = 0

	# 1) Sample broad low-frequency wave field into integer tiers 0..3.
	for gz: int in range(GRID_SIZE):
		for gx: int in range(GRID_SIZE):
			var c: Vector2 = tile_center(gx, gz)
			var x: float = c.x
			var z: float = c.y
			var r: float = sqrt(x * x + z * z)

			var wave: float = (
				sin(x * 0.036 + 0.45) * cos(z * 0.034 - 0.25) * 1.15
				+ cos(x * 0.025 - z * 0.029 + 0.70) * 0.85
				+ sin((x + z) * 0.022 - 0.60) * 0.45
			)

			# Lower basin straight ahead (-Z) and secondary flank valley.
			var bx1: float = (x + 2.0) / 38.0
			var bz1: float = (z + 44.0) / 30.0
			var basin_front: float = -exp(-(bx1 * bx1 + bz1 * bz1)) * 1.95

			var bx2: float = (x - 54.0) / 32.0
			var bz2: float = (z - 22.0) / 28.0
			var basin_east: float = -exp(-(bx2 * bx2 + bz2 * bz2)) * 1.25

			# Framing high mesa plateaus in the outer quadrants.
			var m1: float = exp(-(((x + 62.0) / 32.0) ** 2 + ((z + 62.0) / 30.0) ** 2)) * 1.85
			var m2: float = exp(-(((x - 62.0) / 32.0) ** 2 + ((z + 60.0) / 30.0) ** 2)) * 1.80
			var m3: float = exp(-(((x + 58.0) / 34.0) ** 2 + ((z - 58.0) / 30.0) ** 2)) * 1.65
			var m4: float = exp(-(((x - 54.0) / 34.0) ** 2 + ((z - 64.0) / 28.0) ** 2)) * 1.55

			var rim_boost: float = smoothstep(ARENA_RADIUS - 28.0, ARENA_RADIUS + 4.0, r) * 1.15
			var raw: float = 1.48 + wave + basin_front + basin_east + m1 + m2 + m3 + m4 + rim_boost
			_tiers[_idx(gx, gz)] = clampi(int(round(raw)), MIN_TIER, MAX_TIER)

	# 2) Three passes of 3x3 majority-neighbor smoothing so plateaus are broad and open.
	for _pass_i: int in range(3):
		var next_tiers := _tiers.duplicate()
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var counts: Array[int] = [0, 0, 0, 0]
				for dz: int in range(-1, 2):
					for dx: int in range(-1, 2):
						var nx: int = clampi(gx + dx, 0, GRID_SIZE - 1)
						var nz: int = clampi(gz + dz, 0, GRID_SIZE - 1)
						var t: int = _tiers[_idx(nx, nz)]
						var w: int = 2 if (dx == 0 and dz == 0) else 1
						counts[t] += w
				var best_t: int = _tiers[_idx(gx, gz)]
				var best_c: int = counts[best_t]
				for t_cand: int in range(MIN_TIER, MAX_TIER + 1):
					if counts[t_cand] > best_c:
						best_c = counts[t_cand]
						best_t = t_cand
				next_tiers[_idx(gx, gz)] = best_t
		_tiers = next_tiers

	# 3) Stamp clean dramatic spawn layout & surrounding connected tiers.
	# Wide Tier 0 vista basin directly ahead (-Z) of spawn for immediate verticality.
	_stamp_rect(17, 27, 11, 19, 0)
	# Tier 1 flanking terraces to both West and East of spawn and behind (+Z) connecting cleanly.
	_stamp_rect(15, 19, 19, 26, 1)
	_stamp_rect(25, 29, 19, 26, 1)
	_stamp_rect(19, 25, 25, 29, 1)
	# Guaranteed 4x4+ Tier 3 mesa overlooks in NW & NE corners framing the sky.
	_stamp_rect(8, 14, 7, 13, 3)
	_stamp_rect(29, 35, 7, 13, 3)
	# Clean mid-tier steps from Tier 1 up to Tier 3 mesas so ramps bridge smoothly.
	_stamp_rect(10, 15, 14, 19, 1)
	_stamp_rect(10, 15, 13, 13, 2)
	_stamp_rect(28, 33, 14, 19, 1)
	_stamp_rect(28, 33, 13, 13, 2)
	# Clean flat 5x5 Spawn Plateau at Tier 2 centered right behind the front drop-off.
	_stamp_rect(SPAWN_GX_MIN, SPAWN_GX_MAX, SPAWN_GZ_MIN, SPAWN_GZ_MAX, SPAWN_TIER)

	# 4) Remove isolated 1-tile spikes/pits and tight dead-end corner pockets outside spawn.
	for _clean_i: int in range(3):
		for gz: int in range(1, GRID_SIZE - 1):
			for gx: int in range(1, GRID_SIZE - 1):
				if _is_protected_spawn_tile(gx, gz) or _is_vista_cliff_lip(gx, gz):
					continue
				var t: int = _tiers[_idx(gx, gz)]
				var same: int = 0
				var counts: Array[int] = [0, 0, 0, 0]
				for d: int in range(1, 5):
					var nt: int = _tiers[_idx(gx + _DIR_DX[d], gz + _DIR_DZ[d])]
					counts[nt] += 1
					if nt == t:
						same += 1
				var best_t: int = t
				var best_c: int = -1
				for tc: int in range(MIN_TIER, MAX_TIER + 1):
					if counts[tc] > best_c:
						best_c = counts[tc]
						best_t = tc
				if same == 0 or (same == 1 and best_c >= 3 and best_t != t):
					_tiers[_idx(gx, gz)] = best_t

	# 5) Carve guaranteed wide 2-tile-wide hero ramps off the spawn plateau & into the basin.
	_carve_pair_forced(19, 21, 19, 22, RAMP_POS_X) # West flank: Tier 1 -> Spawn Tier 2
	_carve_pair_forced(25, 21, 25, 22, RAMP_NEG_X) # East flank: Tier 1 -> Spawn Tier 2
	_carve_pair_forced(21, 25, 22, 25, RAMP_NEG_Z) # South flank: Tier 1 -> Spawn Tier 2
	# Basin connections (Tier 0 -> Tier 1 flanks, keeping center overlook sheer!).
	_carve_pair_forced(17, 19, 18, 19, RAMP_POS_Z) # West overlook: Tier 0 -> West Tier 1
	_carve_pair_forced(26, 19, 27, 19, RAMP_POS_Z) # East overlook: Tier 0 -> East Tier 1

	# 6) Automatically carve wide 2-tile-wide ramps across all 4 quadrants where adjacent tiers meet.
	var ramp_anchors: Array[Vector2i] = [
		Vector2i(19, 21), Vector2i(19, 22),
		Vector2i(25, 21), Vector2i(25, 22),
		Vector2i(21, 25), Vector2i(22, 25),
		Vector2i(17, 19), Vector2i(18, 19),
		Vector2i(26, 19), Vector2i(27, 19),
	]
	_carve_quadrant_ramps(ramp_anchors)
	_ensure_all_tiers_reachable(ramp_anchors)


static func _stamp_rect(gx0: int, gx1: int, gz0: int, gz1: int, tier: int) -> void:
	var t: int = clampi(tier, MIN_TIER, MAX_TIER)
	for gz: int in range(maxi(gz0, 0), mini(gz1, GRID_SIZE - 1) + 1):
		for gx: int in range(maxi(gx0, 0), mini(gx1, GRID_SIZE - 1) + 1):
			_tiers[_idx(gx, gz)] = t


static func _is_protected_spawn_tile(gx: int, gz: int) -> bool:
	return (
		gx >= SPAWN_GX_MIN and gx <= SPAWN_GX_MAX
		and gz >= SPAWN_GZ_MIN and gz <= SPAWN_GZ_MAX
	)


static func _is_vista_cliff_lip(gx: int, gz: int) -> bool:
	# Keep the central cliff drop straight ahead (-Z) of spawn crisp and sheer.
	return gx >= SPAWN_GX_MIN and gx <= SPAWN_GX_MAX and gz >= SPAWN_GZ_MIN - 1 and gz <= SPAWN_GZ_MIN


static func _carve_pair_forced(ax: int, az: int, bx: int, bz: int, rdir: int) -> bool:
	if not _in_bounds(ax, az) or not _in_bounds(bx, bz):
		return false
	var ia: int = _idx(ax, az)
	var ib: int = _idx(bx, bz)
	var dx: int = _DIR_DX[rdir]
	var dz: int = _DIR_DZ[rdir]
	if not _in_bounds(ax + dx, az + dz) or not _in_bounds(bx + dx, bz + dz):
		return false
	if _tiers[ia] != _tiers[ib]:
		return false
	var t: int = _tiers[ia]
	if _tiers[_idx(ax + dx, az + dz)] != t + 1 or _tiers[_idx(bx + dx, bz + dz)] != t + 1:
		return false
	_ramp_dir[ia] = rdir
	_ramp_dir[ib] = rdir
	_ramp_count += 2
	return true


static func _can_place_ramp_tile(gx: int, gz: int, rdir: int) -> bool:
	if not _in_bounds(gx, gz):
		return false
	if _is_protected_spawn_tile(gx, gz) or _is_vista_cliff_lip(gx, gz):
		return false
	var c: Vector2 = tile_center(gx, gz)
	if c.length() > ARENA_RADIUS - 10.0:
		return false
	var i: int = _idx(gx, gz)
	if _ramp_dir[i] != RAMP_FLAT:
		return false

	var dx: int = _DIR_DX[rdir]
	var dz: int = _DIR_DZ[rdir]
	var odx: int = _DIR_DX[_DIR_OPP[rdir]]
	var odz: int = _DIR_DZ[_DIR_OPP[rdir]]
	var hx: int = gx + dx
	var hz: int = gz + dz
	var lx: int = gx + odx
	var lz: int = gz + odz
	if not _in_bounds(hx, hz) or not _in_bounds(lx, lz):
		return false

	var t: int = _tiers[i]
	var hi: int = _idx(hx, hz)
	var li: int = _idx(lx, lz)
	if _tiers[hi] != t + 1 or _tiers[li] != t:
		return false
	if _ramp_dir[hi] != RAMP_FLAT or _ramp_dir[li] != RAMP_FLAT:
		return false
	return true


static func _too_close_to_anchor(ax: int, az: int, anchors: Array[Vector2i], min_tiles: int) -> bool:
	var min_sq: int = min_tiles * min_tiles
	for p: Vector2i in anchors:
		var dx: int = ax - p.x
		var dz: int = az - p.y
		if dx * dx + dz * dz < min_sq:
			return true
	return false


static func _carve_quadrant_ramps(anchors: Array[Vector2i]) -> void:
	# Walk in a deterministic strided order across all 4 quadrants to carve clean 2-tile-wide ramps.
	var max_total_ramps: int = 44
	for gz: int in range(3, GRID_SIZE - 4):
		for gx: int in range(3, GRID_SIZE - 4):
			if _ramp_count >= max_total_ramps:
				return
			for rdir: int in range(1, 5):
				if not _can_place_ramp_tile(gx, gz, rdir):
					continue
				# Perpendicular twin tile for a 2-tile-wide ramp corridor.
				var px: int = gx + (0 if rdir <= 2 else 1)
				var pz: int = gz + (1 if rdir <= 2 else 0)
				if not _can_place_ramp_tile(px, pz, rdir):
					continue
				if _too_close_to_anchor(gx, gz, anchors, 6) or _too_close_to_anchor(px, pz, anchors, 6):
					continue
				_ramp_dir[_idx(gx, gz)] = rdir
				_ramp_dir[_idx(px, pz)] = rdir
				_ramp_count += 2
				anchors.append(Vector2i(gx, gz))
				anchors.append(Vector2i(px, pz))
				break


static func _compute_reachable() -> PackedByteArray:
	var total: int = GRID_SIZE * GRID_SIZE
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)

	var queue: Array[int] = []
	var start: int = _idx(22, 22)
	visited[start] = 1
	queue.append(start)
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


static func _ensure_all_tiers_reachable(anchors: Array[Vector2i]) -> void:
	# Bridge any isolated tier components with a wide 2-tile ramp (or 1-tile fallback).
	for _attempt: int in range(8):
		var visited: PackedByteArray = _compute_reachable()
		var tier_ok: Array[bool] = [false, false, false, false]
		for gz: int in range(GRID_SIZE):
			for gx: int in range(GRID_SIZE):
				var i: int = _idx(gx, gz)
				if visited[i] == 1 and tile_center(gx, gz).length() < ARENA_RADIUS - 8.0:
					tier_ok[_tiers[i]] = true
		if tier_ok[0] and tier_ok[1] and tier_ok[2] and tier_ok[3]:
			return

		var bridged: bool = false
		for gz: int in range(2, GRID_SIZE - 3):
			if bridged:
				break
			for gx: int in range(2, GRID_SIZE - 3):
				if bridged:
					break
				for rdir: int in range(1, 5):
					if not _can_place_ramp_tile(gx, gz, rdir):
						continue
					var hx: int = gx + _DIR_DX[rdir]
					var hz: int = gz + _DIR_DZ[rdir]
					var i: int = _idx(gx, gz)
					var hi: int = _idx(hx, hz)
					if visited[i] == visited[hi]:
						continue
					var px: int = gx + (0 if rdir <= 2 else 1)
					var pz: int = gz + (1 if rdir <= 2 else 0)
					_ramp_dir[i] = rdir
					_ramp_count += 1
					anchors.append(Vector2i(gx, gz))
					if _can_place_ramp_tile(px, pz, rdir):
						_ramp_dir[_idx(px, pz)] = rdir
						_ramp_count += 1
						anchors.append(Vector2i(px, pz))
					bridged = true
					break
		if not bridged:
			return
