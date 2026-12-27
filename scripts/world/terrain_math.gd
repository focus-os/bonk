class_name TerrainMath
extends RefCounted

# Smooth-terraced rolling PS1 heightfield (270m x 270m playable + rising canyon rim out to 175.5m).
const PLAYABLE_CELLS: int = 80
const RIM_EXTRA_CELLS: int = 12
const TOTAL_CELLS: int = PLAYABLE_CELLS + RIM_EXTRA_CELLS * 2 # 104
const VERTS_PER_SIDE: int = TOTAL_CELLS + 1 # 105
const CELL_SIZE: float = 3.375 # 80 * 3.375 = 270.0m exact playable span
const HALF_WORLD: float = float(PLAYABLE_CELLS) * CELL_SIZE * 0.5 # 135.0m
const ARENA_RADIUS: float = HALF_WORLD # 135.0m
const HEIGHTFIELD_HALF: float = float(TOTAL_CELLS) * CELL_SIZE * 0.5 # 175.5m

const RIM_START_RADIUS: float = 135.0
const RIM_END_RADIUS: float = 175.0
const SPAWN_MEADOW_RADIUS: float = 16.0
const SPAWN_BLEND_END: float = 36.0
const SKIRT_DEPTH: float = 12.0
const DEFAULT_SEED: int = 141041

# Compatibility constants used by legacy helpers (kept minimal).
const GRID_SIZE: int = PLAYABLE_CELLS
const TILE_SIZE: float = CELL_SIZE

static var _initialized: bool = false
static var _seed: int = DEFAULT_SEED
static var _heights: PackedFloat32Array = PackedFloat32Array()
static var _playable_low_y: float = 0.0
static var _playable_high_y: float = 24.0
static var _lowest_y: float = 0.0
static var _highest_y: float = 60.0
static var _spawn_pos: Vector3 = Vector3.ZERO
static var _sorted_playable_heights: PackedFloat32Array = PackedFloat32Array()
static var _forest_noise: FastNoiseLite = null
static var _forest_offset: Vector2 = Vector2.ZERO
static var _trough_mask: PackedByteArray = PackedByteArray()


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_generate_heightfield(_seed)


static func set_seed(new_seed: int, force_regenerate: bool = true) -> void:
	_seed = new_seed if new_seed != 0 else DEFAULT_SEED
	if force_regenerate or not _initialized:
		_initialized = true
		_generate_heightfield(_seed)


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
	ensure_initialized()
	return _playable_low_y


static func get_playable_highest_y() -> float:
	ensure_initialized()
	return _playable_high_y


static func get_skirt_y() -> float:
	return get_lowest_y() - SKIRT_DEPTH


static func get_spawn_position() -> Vector3:
	ensure_initialized()
	return _spawn_pos


static func get_heights_array() -> PackedFloat32Array:
	ensure_initialized()
	return _heights


static func get_height_percentile(p: float) -> float:
	ensure_initialized()
	if _sorted_playable_heights.is_empty():
		return _spawn_pos.y
	var clamped: float = clampf(p, 0.0, 1.0)
	var idx: int = int(round(clamped * float(_sorted_playable_heights.size() - 1)))
	return _sorted_playable_heights[clampi(idx, 0, _sorted_playable_heights.size() - 1)]


static func _vidx(vx: int, vz: int) -> int:
	return vz * VERTS_PER_SIDE + vx


static func get_vertex_height(vx: int, vz: int) -> float:
	ensure_initialized()
	var cx: int = clampi(vx, 0, VERTS_PER_SIDE - 1)
	var cz: int = clampi(vz, 0, VERTS_PER_SIDE - 1)
	return _heights[_vidx(cx, cz)]


static func vertex_world_x(vx: int) -> float:
	return -HEIGHTFIELD_HALF + float(vx) * CELL_SIZE


static func vertex_world_z(vz: int) -> float:
	return -HEIGHTFIELD_HALF + float(vz) * CELL_SIZE


# Exact interpolation matching Godot 4.8 HeightMapShape3D NE->SW diagonal split:
#   Triangle 0 (u + v <= 1.0): (NW, NE, SW)
#   Triangle 1 (u + v >  1.0): (NE, SE, SW)
static func get_height(x: float, z: float) -> float:
	ensure_initialized()
	var fx: float = clampf((x + HEIGHTFIELD_HALF) / CELL_SIZE, 0.0, float(TOTAL_CELLS) - 0.0001)
	var fz: float = clampf((z + HEIGHTFIELD_HALF) / CELL_SIZE, 0.0, float(TOTAL_CELLS) - 0.0001)
	var ix: int = int(floor(fx))
	var iz: int = int(floor(fz))
	var u: float = fx - float(ix)
	var v: float = fz - float(iz)

	var nw: float = _heights[_vidx(ix, iz)]
	var ne: float = _heights[_vidx(ix + 1, iz)]
	var sw: float = _heights[_vidx(ix, iz + 1)]
	var se: float = _heights[_vidx(ix + 1, iz + 1)]

	if u + v <= 1.0:
		return nw + (ne - nw) * u + (sw - nw) * v
	return se + (sw - se) * (1.0 - u) + (ne - se) * (1.0 - v)


static func get_height_at(x: float, z: float) -> float:
	return get_height(x, z)


static func get_normal(x: float, z: float) -> Vector3:
	ensure_initialized()
	var fx: float = clampf((x + HEIGHTFIELD_HALF) / CELL_SIZE, 0.0, float(TOTAL_CELLS) - 0.0001)
	var fz: float = clampf((z + HEIGHTFIELD_HALF) / CELL_SIZE, 0.0, float(TOTAL_CELLS) - 0.0001)
	var ix: int = int(floor(fx))
	var iz: int = int(floor(fz))
	var u: float = fx - float(ix)
	var v: float = fz - float(iz)

	var nw: float = _heights[_vidx(ix, iz)]
	var ne: float = _heights[_vidx(ix + 1, iz)]
	var sw: float = _heights[_vidx(ix, iz + 1)]
	var se: float = _heights[_vidx(ix + 1, iz + 1)]

	if u + v <= 1.0:
		# Normal of triangle (NW, NE, SW)
		return Vector3(-(ne - nw), CELL_SIZE, -(sw - nw)).normalized()
	# Normal of triangle (NE, SE, SW)
	return Vector3(-(se - sw), CELL_SIZE, -(se - ne)).normalized()


static func get_normal_at(x: float, z: float) -> Vector3:
	return get_normal(x, z)


static func get_slope_degrees(x: float, z: float) -> float:
	var n: Vector3 = get_normal(x, z)
	return rad_to_deg(acos(clampf(n.y, 0.0, 1.0)))


# Returns downhill tangent direction in XZ (points straight down the slope).
static func get_downhill_dir(x: float, z: float) -> Vector2:
	var n: Vector3 = get_normal(x, z)
	var d := Vector2(n.x, n.z)
	if d.length_squared() < 1e-6:
		return Vector2(0.0, 1.0)
	return d.normalized()


# Secondary Perlin forest-density mask in [0, 1]:
#   < 0.45 -> open glades / wide surfable valley bowls (0 trees)
#   > 0.55 -> lush organic forest groves (tightly packed trees)
static func get_forest_density(x: float, z: float) -> float:
	ensure_initialized()
	if _forest_noise == null:
		return 0.5
	var raw: float = _forest_noise.get_noise_2d(x + _forest_offset.x, z + _forest_offset.y)
	# Perlin typically spans ~[-0.65, +0.65]; remap and sharpen slightly for crisp glade/grove contrast.
	var t: float = clampf(raw * 0.92 + 0.5, 0.0, 1.0)
	return smoothstep(0.18, 0.82, t)


# Returns true when (x, z) sits in a concave downhill valley trough (surf lane) where tree trunks
# should be suppressed so Gladius has sweeping unobstructed downhill runs.
static func is_in_valley_trough(x: float, z: float) -> bool:
	ensure_initialized()
	var vx: int = clampi(int(round((x + HEIGHTFIELD_HALF) / CELL_SIZE)), 0, VERTS_PER_SIDE - 1)
	var vz: int = clampi(int(round((z + HEIGHTFIELD_HALF) / CELL_SIZE)), 0, VERTS_PER_SIDE - 1)
	return _trough_mask[_vidx(vx, vz)] == 1


# Smoothly checks whether any steep cliff/outcrop (> slope_thresh_deg) lies within radius meters.
static func has_steep_slope_nearby(x: float, z: float, radius: float, slope_thresh_deg: float = 26.0) -> bool:
	ensure_initialized()
	var min_ny: float = cos(deg_to_rad(slope_thresh_deg))
	if get_normal(x, z).y < min_ny:
		return true
	var d: float = radius * 0.70710678
	var pts: Array[Vector2] = [
		Vector2(x + radius, z),
		Vector2(x - radius, z),
		Vector2(x, z + radius),
		Vector2(x, z - radius),
		Vector2(x + d, z + d),
		Vector2(x - d, z + d),
		Vector2(x + d, z - d),
		Vector2(x - d, z - d),
	]
	for p: Vector2 in pts:
		if get_normal(p.x, p.y).y < min_ny:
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
# Deterministic Smooth-Terraced Rolling Heightfield Generation
# ==============================================================================

static func _smooth_terrace(t: float, bands: float, sharpness: float) -> float:
	var u: float = t * bands
	var base: float = floor(u)
	var frac: float = u - base
	# Smooth staircase riser centered in [0.5 - w, 0.5 + w] so broad flats/slopes dominate
	# and narrow risers carve occasional craggy rocky outcrops.
	var w: float = clampf(sharpness, 0.08, 0.45)
	var riser: float = smoothstep(0.5 - w, 0.5 + w, frac)
	return (base + riser) / bands


static func _sample_raw_bilinear(field: PackedFloat32Array, wx: float, wz: float) -> float:
	var fx: float = clampf((wx + HEIGHTFIELD_HALF) / CELL_SIZE, 0.0, float(TOTAL_CELLS) - 0.0001)
	var fz: float = clampf((wz + HEIGHTFIELD_HALF) / CELL_SIZE, 0.0, float(TOTAL_CELLS) - 0.0001)
	var ix: int = int(floor(fx))
	var iz: int = int(floor(fz))
	var u: float = fx - float(ix)
	var v: float = fz - float(iz)
	var nw: float = field[_vidx(ix, iz)]
	var ne: float = field[_vidx(ix + 1, iz)]
	var sw: float = field[_vidx(ix, iz + 1)]
	var se: float = field[_vidx(ix + 1, iz + 1)]
	return lerpf(lerpf(nw, ne, u), lerpf(sw, se, u), v)


static func _generate_heightfield(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Broad macro hills & curved valley bowls (wavelength ~96m-118m).
	var macro_noise := FastNoiseLite.new()
	macro_noise.seed = seed_val
	macro_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	macro_noise.frequency = 1.0 / 106.0
	macro_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	macro_noise.fractal_octaves = 2
	macro_noise.fractal_lacunarity = 2.0
	macro_noise.fractal_gain = 0.34

	# Secondary valley-shaping wave (wavelength ~68m) to sweep curved valley runs and bowls.
	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = seed_val ^ 0x3C71B9
	ridge_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	ridge_noise.frequency = 1.0 / 74.0
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	ridge_noise.fractal_octaves = 2
	ridge_noise.fractal_lacunarity = 2.0
	ridge_noise.fractal_gain = 0.30

	# Craggy canyon rim mountain silhouette modulation.
	var rim_noise := FastNoiseLite.new()
	rim_noise.seed = seed_val ^ 0x7A42D5
	rim_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rim_noise.frequency = 1.0 / 48.0
	rim_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	rim_noise.fractal_octaves = 3
	rim_noise.fractal_lacunarity = 2.1
	rim_noise.fractal_gain = 0.45

	# Secondary Perlin forest-density mask (open glades < 0.45, dense groves > 0.55).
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
	var bowl_angle: float = rng.randf_range(0.0, TAU)
	var bowl_dir := Vector2(cos(bowl_angle), sin(bowl_angle))

	var total_verts: int = VERTS_PER_SIDE * VERTS_PER_SIDE
	var raw_field := PackedFloat32Array()
	raw_field.resize(total_verts)

	var p_min: float = 1e9
	var p_max: float = -1e9

	# Pass 1: Sample continuous macro rolling hills & curved valley bowls across entire grid.
	for vz: int in range(VERTS_PER_SIDE):
		var wz: float = vertex_world_z(vz)
		for vx: int in range(VERTS_PER_SIDE):
			var wx: float = vertex_world_x(vx)
			var r: float = sqrt(wx * wx + wz * wz)

			var n_macro: float = macro_noise.get_noise_2d(wx + off_a.x, wz + off_a.y)
			var n_ridge: float = ridge_noise.get_noise_2d(wx + off_b.x, wz + off_b.y)

			# Add a gentle directional sweeping valley-wave so long curved ski runs flow across the map.
			var sweep_coord: float = (wx * bowl_dir.x + wz * bowl_dir.y)
			var cross_coord: float = (-wx * bowl_dir.y + wz * bowl_dir.x)
			var sweep_wave: float = sin((sweep_coord + sin(cross_coord * 0.025) * 24.0) * TAU / 128.0) * 0.24

			# Subtle outer amphitheater lift near edges so horizons curve upward naturally.
			var radial_t: float = clampf(r / ARENA_RADIUS, 0.0, 1.0)
			var amphitheater: float = pow(radial_t, 2.2) * 0.26

			var h_raw: float = n_macro * 0.88 + n_ridge * 0.42 + sweep_wave + amphitheater
			raw_field[_vidx(vx, vz)] = h_raw

			if r <= ARENA_RADIUS:
				if h_raw < p_min:
					p_min = h_raw
				if h_raw > p_max:
					p_max = h_raw

	var span_raw: float = maxf(p_max - p_min, 0.001)
	var target_span: float = 22.8 # ~22m-26m total elevation range inside playable arena

	_heights.resize(total_verts)
	_sorted_playable_heights.clear()

	# First compute normalized + softly terraced height at spawn origin so the spawn meadow blends smoothly.
	var spawn_center_raw: float = raw_field[_vidx(TOTAL_CELLS >> 1, TOTAL_CELLS >> 1)]
	var spawn_norm_c: float = clampf((spawn_center_raw - p_min) / span_raw, 0.0, 1.0)
	# Keep spawn meadow in a comfortable mid-band overlooking valley bowls (around 8.5m-12.5m).
	var spawn_y: float = lerpf(8.5, 12.5, clampf(spawn_norm_c, 0.0, 1.0))

	_playable_low_y = 1e9
	_playable_high_y = -1e9
	_lowest_y = 1e9
	_highest_y = -1e9

	# Pass 2: Apply soft smoothstep terracing on mid/high bands + spawn meadow + enclosed canyon rim.
	for vz: int in range(VERTS_PER_SIDE):
		var wz: float = vertex_world_z(vz)
		for vx: int in range(VERTS_PER_SIDE):
			var wx: float = vertex_world_x(vx)
			var r: float = sqrt(wx * wx + wz * wz)

			var h_norm: float = clampf((raw_field[_vidx(vx, vz)] - p_min) / span_raw, 0.0, 1.0)
			# Subtle soft staircase shaping on mid/high bands creates occasional 35-52 deg craggy outcrops
			# while leaving ~65-70% of the map as sweeping 10-24 deg surfable slopes.
			var terrace_mask: float = smoothstep(0.32, 0.72, h_norm)
			var terraced_norm: float = _smooth_terrace(h_norm, 3.0, 0.13)
			var shaped_norm: float = lerpf(h_norm, terraced_norm, 0.48 * terrace_mask)
			var h: float = shaped_norm * target_span

			# Extra sculpted outcrop bump on high ridge crests for vertical launch lips.
			if h_norm > 0.72:
				var crest_t: float = smoothstep(0.72, 0.96, h_norm)
				var lip_n: float = clampf(rim_noise.get_noise_2d(wx * 1.15 + off_b.x, wz * 1.15 + off_a.y) * 0.5 + 0.5, 0.0, 1.0)
				h += crest_t * crest_t * (0.9 + lip_n * 1.8)

			# Blend gentle, open spawn meadow near (0, 0) (radius ~16m, slope <= 8 deg).
			if r < SPAWN_BLEND_END:
				var sm_t: float = 1.0 - smoothstep(SPAWN_MEADOW_RADIUS, SPAWN_BLEND_END, r)
				# Tiny gentle undulation inside spawn meadow so it feels natural while staying <= 3 deg.
				var gentle: float = sin(wx * 0.14) * cos(wz * 0.14) * 0.18
				h = lerpf(h, spawn_y + gentle, sm_t)

			var base_h: float = h

			# Wrap outer boundary (r > 135m out to 175m) in a smoothly rising enclosed canyon/mountain rim.
			if r > RIM_START_RADIUS:
				var rt: float = clampf((r - RIM_START_RADIUS) / (RIM_END_RADIUS - RIM_START_RADIUS), 0.0, 1.0)
				var edge_x: float = (wx / r) * RIM_START_RADIUS
				var edge_z: float = (wz / r) * RIM_START_RADIUS
				var edge_raw_h: float = clampf((_sample_raw_bilinear(raw_field, edge_x, edge_z) - p_min) / span_raw, 0.0, 1.0)
				var edge_h_base: float = lerpf(edge_raw_h, _smooth_terrace(edge_raw_h, 3.0, 0.13), 0.48 * smoothstep(0.32, 0.72, edge_raw_h)) * target_span
				var rn: float = clampf(rim_noise.get_noise_2d(wx + off_a.x, wz + off_b.y) * 0.68 + 0.5, 0.0, 1.0)
				# Add angular ridge peaks so skyline feels hand-sculpted and dramatic.
				var ang: float = atan2(wz, wx)
				var peaks: float = 0.5 + 0.5 * sin(ang * 7.0 + float(seed_val % 53)) * cos(ang * 3.0 - 0.8)
				var rim_target: float = lerpf(24.0, 42.0, clampf(rn * 0.68 + peaks * 0.32, 0.0, 1.0))
				# Steep initial cliff kick right outside playable boundary for dramatic canyon walls.
				var rise_curve: float = smoothstep(0.0, 0.72, rt)
				h = lerpf(base_h, edge_h_base, rise_curve) + rim_target * rise_curve

			_heights[_vidx(vx, vz)] = h

			if h < _lowest_y:
				_lowest_y = h
			if h > _highest_y:
				_highest_y = h

			if r <= ARENA_RADIUS:
				if h < _playable_low_y:
					_playable_low_y = h
				if h > _playable_high_y:
					_playable_high_y = h
				_sorted_playable_heights.append(h)

	_sorted_playable_heights.sort()
	_spawn_pos = Vector3(0.0, get_height(0.0, 0.0), 0.0)

	# Pass 3: Compute concave downhill valley-trough mask so trees never block clean surf lanes.
	_trough_mask.resize(total_verts)
	_trough_mask.fill(0)
	var low_cutoff: float = get_height_percentile(0.36)
	for vz: int in range(1, VERTS_PER_SIDE - 1):
		var wz: float = vertex_world_z(vz)
		for vx: int in range(1, VERTS_PER_SIDE - 1):
			var wx: float = vertex_world_x(vx)
			if wx * wx + wz * wz > ARENA_RADIUS * ARENA_RADIUS:
				continue
			var hc: float = _heights[_vidx(vx, vz)]
			if hc > low_cutoff:
				continue
			# Discrete Laplacian over 2-cell ring detects valley floors/troughs.
			var avg_n: float = 0.25 * (
				_heights[_vidx(maxi(vx - 2, 0), vz)]
				+ _heights[_vidx(mini(vx + 2, VERTS_PER_SIDE - 1), vz)]
				+ _heights[_vidx(vx, maxi(vz - 2, 0))]
				+ _heights[_vidx(vx, mini(vz + 2, VERTS_PER_SIDE - 1))]
			)
			var slope_deg: float = get_slope_degrees(wx, wz)
			if avg_n - hc > 0.28 and slope_deg >= 7.0 and slope_deg <= 26.0:
				_trough_mask[_vidx(vx, vz)] = 1
