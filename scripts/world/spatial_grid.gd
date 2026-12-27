class_name SpatialGrid
extends RefCounted

const CELL_SIZE: float = 4.0
const INV_CELL_SIZE: float = 1.0 / CELL_SIZE

var _cell_heads: Dictionary = {}
var _next_idx: PackedInt32Array = PackedInt32Array()
var _pos_x: PackedFloat32Array = PackedFloat32Array()
var _pos_z: PackedFloat32Array = PackedFloat32Array()


func _init(initial_capacity: int = CombatConfig.MAX_ENEMIES) -> void:
	_ensure_capacity(maxi(initial_capacity, 1))


func _ensure_capacity(min_size: int) -> void:
	if _next_idx.size() >= min_size:
		return
	var new_size: int = maxi(min_size, _next_idx.size() * 2)
	_next_idx.resize(new_size)
	_pos_x.resize(new_size)
	_pos_z.resize(new_size)


func _cell_key(cx: int, cz: int) -> int:
	return (cx << 20) | (cz & 0xFFFFF)


func clear() -> void:
	_cell_heads.clear()


func insert(index: int, x: float, z: float) -> void:
	if index < 0:
		return
	if index >= _next_idx.size():
		_ensure_capacity(index + 1)

	_pos_x[index] = x
	_pos_z[index] = z

	var cx: int = int(floor(x * INV_CELL_SIZE))
	var cz: int = int(floor(z * INV_CELL_SIZE))
	var key: int = _cell_key(cx, cz)
	var head: int = int(_cell_heads.get(key, -1))
	_next_idx[index] = head
	_cell_heads[key] = index


func query_neighbors(x: float, z: float, radius: float, out_indices: Array[int]) -> void:
	out_indices.clear()
	var r: float = maxf(radius, 0.0)
	var min_cx: int = int(floor((x - r) * INV_CELL_SIZE))
	var max_cx: int = int(floor((x + r) * INV_CELL_SIZE))
	var min_cz: int = int(floor((z - r) * INV_CELL_SIZE))
	var max_cz: int = int(floor((z + r) * INV_CELL_SIZE))

	for cz: int in range(min_cz, max_cz + 1):
		for cx: int in range(min_cx, max_cx + 1):
			var key: int = _cell_key(cx, cz)
			var idx: int = int(_cell_heads.get(key, -1))
			while idx != -1:
				out_indices.append(idx)
				idx = _next_idx[idx]


func find_nearest(x: float, z: float, max_range: float) -> int:
	if max_range <= 0.0 or _cell_heads.is_empty():
		return -1

	var center_cx: int = int(floor(x * INV_CELL_SIZE))
	var center_cz: int = int(floor(z * INV_CELL_SIZE))
	var max_ring: int = int(ceil(max_range * INV_CELL_SIZE))

	var best_idx: int = -1
	var best_dist_sq: float = max_range * max_range
	var best_dist: float = max_range

	for ring: int in range(max_ring + 1):
		# Minimum distance from (x, z) to any cell on Chebyshev ring r >= 1 is (r - 1) * CELL_SIZE.
		if best_idx != -1 and ring > 0 and float(ring - 1) * CELL_SIZE >= best_dist:
			break

		if ring == 0:
			var key0: int = _cell_key(center_cx, center_cz)
			var idx0: int = int(_cell_heads.get(key0, -1))
			while idx0 != -1:
				var dx0: float = _pos_x[idx0] - x
				var dz0: float = _pos_z[idx0] - z
				var d2_0: float = dx0 * dx0 + dz0 * dz0
				if d2_0 <= best_dist_sq:
					best_dist_sq = d2_0
					best_dist = sqrt(d2_0)
					best_idx = idx0
				idx0 = _next_idx[idx0]
			continue

		var min_cx: int = center_cx - ring
		var max_cx: int = center_cx + ring
		var min_cz: int = center_cz - ring
		var max_cz: int = center_cz + ring

		# Top and bottom edges of the ring.
		for cx: int in range(min_cx, max_cx + 1):
			for edge_i: int in range(2):
				var cz_edge: int = min_cz if edge_i == 0 else max_cz
				var key_tb: int = _cell_key(cx, cz_edge)
				var idx_tb: int = int(_cell_heads.get(key_tb, -1))
				while idx_tb != -1:
					var dx_tb: float = _pos_x[idx_tb] - x
					var dz_tb: float = _pos_z[idx_tb] - z
					var d2_tb: float = dx_tb * dx_tb + dz_tb * dz_tb
					if d2_tb < best_dist_sq or (best_idx == -1 and d2_tb <= best_dist_sq):
						best_dist_sq = d2_tb
						best_dist = sqrt(d2_tb)
						best_idx = idx_tb
					idx_tb = _next_idx[idx_tb]

		# Left and right edges excluding corners already visited.
		for cz: int in range(min_cz + 1, max_cz):
			for edge_i: int in range(2):
				var cx_edge: int = min_cx if edge_i == 0 else max_cx
				var key_lr: int = _cell_key(cx_edge, cz)
				var idx_lr: int = int(_cell_heads.get(key_lr, -1))
				while idx_lr != -1:
					var dx_lr: float = _pos_x[idx_lr] - x
					var dz_lr: float = _pos_z[idx_lr] - z
					var d2_lr: float = dx_lr * dx_lr + dz_lr * dz_lr
					if d2_lr < best_dist_sq or (best_idx == -1 and d2_lr <= best_dist_sq):
						best_dist_sq = d2_lr
						best_dist = sqrt(d2_lr)
						best_idx = idx_lr
					idx_lr = _next_idx[idx_lr]

	return best_idx
