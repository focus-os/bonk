class_name VerticalTargeter
extends RefCounted

const SAME_TIER_Y: float = 4.5
const RAMP_SLOPE_MAX: float = 0.58
const CLIFF_Y_WEIGHT: float = 3.5
const FWD_DOT_THRESH: float = 0.35
const FWD_SCORE_MULT: float = 0.85
const CLOSE_DIST_SQ: float = 36.0
const CLOSE_SCORE_MULT: float = 0.78
const DEFAULT_TERRAIN_MASK: int = 1
const ORIGIN_EYE_Y: float = 1.1
const TARGET_AIM_Y: float = 1.0

var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ray_result: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
var _top_idx: PackedInt32Array = PackedInt32Array([-1, -1, -1])
var _top_scores: PackedFloat32Array = PackedFloat32Array([INF, INF, INF])


func _init(terrain_mask: int = DEFAULT_TERRAIN_MASK) -> void:
	_ray_query.hit_from_inside = false
	_ray_query.hit_back_faces = false
	_ray_query.collision_mask = terrain_mask


func set_terrain_mask(terrain_mask: int) -> void:
	_ray_query.collision_mask = terrain_mask


func find_target(
	origin: Vector3,
	cam_fwd_xz: Vector3,
	max_range: float,
	enemy_pool: EnemyPool,
	space: PhysicsDirectSpaceState3D,
	needs_los: bool = true
) -> int:
	if enemy_pool == null or enemy_pool.active_count <= 0 or max_range <= 0.0:
		return -1

	var count: int = enemy_pool.active_count
	var max_range_sq: float = max_range * max_range

	var fwd_x: float = cam_fwd_xz.x
	var fwd_z: float = cam_fwd_xz.z
	var fwd_len_sq: float = fwd_x * fwd_x + fwd_z * fwd_z
	var has_fwd: bool = fwd_len_sq > 0.0001
	if has_fwd:
		var inv_fwd: float = 1.0 / sqrt(fwd_len_sq)
		fwd_x *= inv_fwd
		fwd_z *= inv_fwd

	_top_idx[0] = -1
	_top_idx[1] = -1
	_top_idx[2] = -1
	_top_scores[0] = INF
	_top_scores[1] = INF
	_top_scores[2] = INF

	var px: float = origin.x
	var py: float = origin.y
	var pz: float = origin.z

	for i: int in range(count):
		var dx: float = enemy_pool.pos_x[i] - px
		var dz: float = enemy_pool.pos_z[i] - pz
		var horiz_sq: float = dx * dx + dz * dz
		if horiz_sq > max_range_sq:
			continue
		var dy: float = absf(enemy_pool.pos_y[i] - py)
		if dy > max_range:
			continue

		var horiz_dist: float = sqrt(horiz_sq) if horiz_sq > 0.000001 else 0.0
		var is_flying: bool = (enemy_pool.e_is_flying[i] != 0) or (enemy_pool.e_arch[i] == EnemyPool.ARCH_GHOST)
		var wy: float = 1.0
		if (not is_flying) and dy > SAME_TIER_Y:
			if horiz_dist <= 0.0001 or (dy / horiz_dist) > RAMP_SLOPE_MAX:
				wy = CLIFF_Y_WEIGHT

		var wdy: float = wy * dy
		var score: float = horiz_sq + wdy * wdy

		if has_fwd and horiz_dist > 0.0001:
			var dot_fwd: float = (dx * fwd_x + dz * fwd_z) / horiz_dist
			if dot_fwd > FWD_DOT_THRESH:
				score *= FWD_SCORE_MULT

		if wy == 1.0 and horiz_sq < CLOSE_DIST_SQ:
			score *= CLOSE_SCORE_MULT

		if score < _top_scores[0]:
			_top_scores[2] = _top_scores[1]
			_top_idx[2] = _top_idx[1]
			_top_scores[1] = _top_scores[0]
			_top_idx[1] = _top_idx[0]
			_top_scores[0] = score
			_top_idx[0] = i
		elif score < _top_scores[1]:
			_top_scores[2] = _top_scores[1]
			_top_idx[2] = _top_idx[1]
			_top_scores[1] = score
			_top_idx[1] = i
		elif score < _top_scores[2]:
			_top_scores[2] = score
			_top_idx[2] = i

	if (not needs_los) or space == null:
		return _top_idx[0]

	var ray_from := Vector3(px, py + ORIGIN_EYE_Y, pz)
	for k: int in range(3):
		var cand: int = _top_idx[k]
		if cand < 0:
			break
		_ray_query.from = ray_from
		_ray_query.to = Vector3(enemy_pool.pos_x[cand], enemy_pool.pos_y[cand] + TARGET_AIM_Y, enemy_pool.pos_z[cand])
		if not space.intersect_ray_into(_ray_query, _ray_result):
			return cand

	return -1
