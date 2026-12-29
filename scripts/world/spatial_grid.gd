class_name SpatialGrid
extends RefCounted

const MAX_ENEMIES: int = 550
const CELL_SIZE: float = 6.0
const INV_CELL_SIZE: float = 1.0 / CELL_SIZE
const GRID_DIM: int = 100
const GRID_CELL_COUNT: int = GRID_DIM * GRID_DIM
const HALF_WORLD: float = 300.0

var cell_head: PackedInt32Array = PackedInt32Array()
var cell_next: PackedInt32Array = PackedInt32Array()
var _pos_x: PackedFloat32Array = PackedFloat32Array()
var _pos_z: PackedFloat32Array = PackedFloat32Array()
var _has_any: bool = false


func _init(initial_capacity: int = MAX_ENEMIES) -> void:
	cell_head.resize(GRID_CELL_COUNT)
	cell_head.fill(-1)
	_ensure_capacity(maxi(initial_capacity, MAX_ENEMIES))


func _ensure_capacity(min_size: int) -> void:
	if cell_next.size() >= min_size:
		return
	var new_size: int = maxi(min_size, maxi(cell_next.size() * 2, MAX_ENEMIES))
	cell_next.resize(new_size)
	_pos_x.resize(new_size)
	_pos_z.resize(new_size)


func _world_to_cell(v: float) -> int:
	return clampi(int(floor((v + HALF_WORLD) * INV_CELL_SIZE)), 0, GRID_DIM - 1)


func clear() -> void:
	cell_head.fill(-1)
	_has_any = false


func insert(index: int, x: float, z: float) -> void:
	if index < 0:
		return
	if index >= cell_next.size():
		_ensure_capacity(index + 1)
	_pos_x[index] = x
	_pos_z[index] = z
	var c: int = _world_to_cell(z) * GRID_DIM + _world_to_cell(x)
	cell_next[index] = cell_head[c]
	cell_head[c] = index
	_has_any = true


func rebuild(positions: PackedVector3Array, count: int) -> void:
	cell_head.fill(-1)
	var n: int = mini(count, positions.size())
	if n <= 0:
		_has_any = false
		return
	if n > cell_next.size():
		_ensure_capacity(n)
	for i: int in range(n):
		var p: Vector3 = positions[i]
		_pos_x[i] = p.x
		_pos_z[i] = p.z
		var c: int = clampi(int(floor((p.z + HALF_WORLD) * INV_CELL_SIZE)), 0, GRID_DIM - 1) * GRID_DIM \
			+ clampi(int(floor((p.x + HALF_WORLD) * INV_CELL_SIZE)), 0, GRID_DIM - 1)
		cell_next[i] = cell_head[c]
		cell_head[c] = i
	_has_any = true


func query_radius(center: Vector3, radius: float, positions: PackedVector3Array, out: PackedInt32Array) -> int:
	if not _has_any or radius < 0.0:
		return 0
	var out_cap: int = out.size()
	if out_cap <= 0:
		return 0
	var r: float = maxf(radius, 0.0)
	var r_sq: float = r * r
	var cx_val: float = center.x
	var cz_val: float = center.z
	var min_cx: int = _world_to_cell(cx_val - r)
	var max_cx: int = _world_to_cell(cx_val + r)
	var min_cz: int = _world_to_cell(cz_val - r)
	var max_cz: int = _world_to_cell(cz_val + r)
	var written: int = 0
	var pos_size: int = positions.size()
	for cz: int in range(min_cz, max_cz + 1):
		var row_base: int = cz * GRID_DIM
		for cx: int in range(min_cx, max_cx + 1):
			var idx: int = cell_head[row_base + cx]
			while idx != -1:
				if idx < pos_size:
					var p: Vector3 = positions[idx]
					var dx: float = p.x - cx_val
					var dz: float = p.z - cz_val
					if (dx * dx + dz * dz) <= r_sq:
						out[written] = idx
						written += 1
						if written >= out_cap:
							return written
				idx = cell_next[idx]
	return written


func query_neighbors(x: float, z: float, radius: float, out_indices: Array[int]) -> void:
	out_indices.clear()
	if not _has_any:
		return
	var r: float = maxf(radius, 0.0)
	var min_cx: int = _world_to_cell(x - r)
	var max_cx: int = _world_to_cell(x + r)
	var min_cz: int = _world_to_cell(z - r)
	var max_cz: int = _world_to_cell(z + r)
	for cz: int in range(min_cz, max_cz + 1):
		var row_base: int = cz * GRID_DIM
		for cx: int in range(min_cx, max_cx + 1):
			var idx: int = cell_head[row_base + cx]
			while idx != -1:
				out_indices.append(idx)
				idx = cell_next[idx]


func find_nearest(x: float, z: float, max_range: float) -> int:
	if max_range <= 0.0 or not _has_any:
		return -1

	var center_cx: int = _world_to_cell(x)
	var center_cz: int = _world_to_cell(z)
	var max_ring: int = int(ceil(max_range * INV_CELL_SIZE))

	var best_idx: int = -1
	var best_dist_sq: float = max_range * max_range
	var best_dist: float = max_range

	for ring: int in range(max_ring + 1):
		if best_idx != -1 and ring > 0 and float(ring - 1) * CELL_SIZE >= best_dist:
			break

		if ring == 0:
			var idx0: int = cell_head[center_cz * GRID_DIM + center_cx]
			while idx0 != -1:
				var dx0: float = _pos_x[idx0] - x
				var dz0: float = _pos_z[idx0] - z
				var d2_0: float = dx0 * dx0 + dz0 * dz0
				if d2_0 <= best_dist_sq:
					best_dist_sq = d2_0
					best_dist = sqrt(d2_0)
					best_idx = idx0
				idx0 = cell_next[idx0]
			continue

		var min_cx: int = center_cx - ring
		var max_cx: int = center_cx + ring
		var min_cz: int = center_cz - ring
		var max_cz: int = center_cz + ring
		var clamp_min_cx: int = maxi(min_cx, 0)
		var clamp_max_cx: int = mini(max_cx, GRID_DIM - 1)
		var clamp_min_cz: int = maxi(min_cz, 0)
		var clamp_max_cz: int = mini(max_cz, GRID_DIM - 1)

		# Top and bottom edges within grid bounds.
		if min_cz >= 0:
			var row_t: int = min_cz * GRID_DIM
			for cx: int in range(clamp_min_cx, clamp_max_cx + 1):
				var idx_t: int = cell_head[row_t + cx]
				while idx_t != -1:
					var dx_t: float = _pos_x[idx_t] - x
					var dz_t: float = _pos_z[idx_t] - z
					var d2_t: float = dx_t * dx_t + dz_t * dz_t
					if d2_t < best_dist_sq or (best_idx == -1 and d2_t <= best_dist_sq):
						best_dist_sq = d2_t
						best_dist = sqrt(d2_t)
						best_idx = idx_t
					idx_t = cell_next[idx_t]
		if max_cz < GRID_DIM:
			var row_b: int = max_cz * GRID_DIM
			for cx: int in range(clamp_min_cx, clamp_max_cx + 1):
				var idx_b: int = cell_head[row_b + cx]
				while idx_b != -1:
					var dx_b: float = _pos_x[idx_b] - x
					var dz_b: float = _pos_z[idx_b] - z
					var d2_b: float = dx_b * dx_b + dz_b * dz_b
					if d2_b < best_dist_sq or (best_idx == -1 and d2_b <= best_dist_sq):
						best_dist_sq = d2_b
						best_dist = sqrt(d2_b)
						best_idx = idx_b
					idx_b = cell_next[idx_b]

		# Left and right edges excluding corners already visited.
		var lr_start: int = maxi(min_cz + 1, 0)
		var lr_end: int = mini(max_cz - 1, GRID_DIM - 1)
		if lr_start <= lr_end:
			if min_cx >= 0:
				for cz: int in range(lr_start, lr_end + 1):
					var idx_l: int = cell_head[cz * GRID_DIM + min_cx]
					while idx_l != -1:
						var dx_l: float = _pos_x[idx_l] - x
						var dz_l: float = _pos_z[idx_l] - z
						var d2_l: float = dx_l * dx_l + dz_l * dz_l
						if d2_l < best_dist_sq or (best_idx == -1 and d2_l <= best_dist_sq):
							best_dist_sq = d2_l
							best_dist = sqrt(d2_l)
							best_idx = idx_l
						idx_l = cell_next[idx_l]
			if max_cx < GRID_DIM:
				for cz: int in range(lr_start, lr_end + 1):
					var idx_r: int = cell_head[cz * GRID_DIM + max_cx]
					while idx_r != -1:
						var dx_r: float = _pos_x[idx_r] - x
						var dz_r: float = _pos_z[idx_r] - z
						var d2_r: float = dx_r * dx_r + dz_r * dz_r
						if d2_r < best_dist_sq or (best_idx == -1 and d2_r <= best_dist_sq):
							best_dist_sq = d2_r
							best_dist = sqrt(d2_r)
							best_idx = idx_r
						idx_r = cell_next[idx_r]

	return best_idx
