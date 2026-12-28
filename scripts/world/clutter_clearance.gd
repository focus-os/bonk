class_name ClutterClearance
extends RefCounted

# Gameplay-safe clearance rules for landmarks, trees, boulders, fences, pots & bushes.

const SPAWN_CLEAR_RADIUS: float = 10.0
const RAMP_SIDE_EXPAND: float = 2.5
const RAMP_END_EXPAND: float = 8.0
const SHRINE_CLEAR_PROP: float = 7.5
const SHRINE_CLEAR_TALL_RUIN: float = 10.0
const CLIFF_EDGE_CLEAR: float = 3.0


# Pre-expands every cardinal ramp Rect2 by +2.5m on sides and +8.0m on uphill/downhill ends.
static func build_expanded_ramp_rects() -> Array[Rect2]:
	TerrainMath.ensure_initialized()
	var rects: Array[Rect2] = []
	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	for gz: int in range(gs):
		for gx: int in range(gs):
			if not TerrainMath.is_ramp_tile(gx, gz):
				continue
			var min_x: float = TerrainMath.tile_min_x(gx)
			var min_z: float = TerrainMath.tile_min_z(gz)
			var r := Rect2(Vector2(min_x, min_z), Vector2(ts, ts))
			# Determine uphill/downhill axis via height delta across tile edges.
			var dx: float = absf(
				TerrainMath.get_height_at(min_x + ts * 0.95, min_z + ts * 0.5)
				- TerrainMath.get_height_at(min_x + ts * 0.05, min_z + ts * 0.5)
			)
			var dz: float = absf(
				TerrainMath.get_height_at(min_x + ts * 0.5, min_z + ts * 0.95)
				- TerrainMath.get_height_at(min_x + ts * 0.5, min_z + ts * 0.05)
			)
			if dx >= dz:
				r = r.grow_individual(RAMP_END_EXPAND, RAMP_SIDE_EXPAND, RAMP_END_EXPAND, RAMP_SIDE_EXPAND)
			else:
				r = r.grow_individual(RAMP_SIDE_EXPAND, RAMP_END_EXPAND, RAMP_SIDE_EXPAND, RAMP_END_EXPAND)
			rects.append(r)
	return rects


# Samples cliff-edge XZ lip points along flat tile borders adjacent to drops > 1.5m or world bounds.
static func build_cliff_edge_points() -> PackedVector2Array:
	TerrainMath.ensure_initialized()
	var pts := PackedVector2Array()
	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var step: float = 2.0
	for gz: int in range(gs):
		for gx: int in range(gs):
			if TerrainMath.is_ramp_tile(gx, gz):
				continue
			var min_x: float = TerrainMath.tile_min_x(gx)
			var max_x: float = min_x + ts
			var min_z: float = TerrainMath.tile_min_z(gz)
			var max_z: float = min_z + ts
			var mid_x: float = min_x + ts * 0.5
			var mid_z: float = min_z + ts * 0.5
			var my_h: float = TerrainMath.get_height_at(mid_x, mid_z)
			if gx == 0 or absf(TerrainMath.get_height_at(min_x - 0.25, mid_z) - my_h) > 1.5:
				var z: float = min_z
				while z <= max_z:
					pts.append(Vector2(min_x, z))
					z += step
			if gx == gs - 1 or absf(TerrainMath.get_height_at(max_x + 0.25, mid_z) - my_h) > 1.5:
				var z2: float = min_z
				while z2 <= max_z:
					pts.append(Vector2(max_x, z2))
					z2 += step
			if gz == 0 or absf(TerrainMath.get_height_at(mid_x, min_z - 0.25) - my_h) > 1.5:
				var x: float = min_x
				while x <= max_x:
					pts.append(Vector2(x, min_z))
					x += step
			if gz == gs - 1 or absf(TerrainMath.get_height_at(mid_x, max_z + 0.25) - my_h) > 1.5:
				var x2: float = min_x
				while x2 <= max_x:
					pts.append(Vector2(x2, max_z))
					x2 += step
	return pts


static func is_clear(
	pt: Vector3,
	prop_radius: float,
	ramp_rects: Array[Rect2],
	shrines: PackedVector3Array,
	spawn_pos: Vector3,
	cliff_edges_xz: PackedVector2Array,
	allow_ledge_bush: bool = false,
	is_tall_ruin: bool = false
) -> bool:
	var p2 := Vector2(pt.x, pt.z)

	# 1) Player spawn tile clearance: reject < 10.0 + prop_radius.
	var spawn2 := Vector2(spawn_pos.x, spawn_pos.z)
	var spawn_r: float = SPAWN_CLEAR_RADIUS + prop_radius
	if p2.distance_squared_to(spawn2) < spawn_r * spawn_r:
		return false

	# 2) Pre-expanded 26.57 deg ramp rects.
	for r: Rect2 in ramp_rects:
		if r.grow(prop_radius).has_point(p2):
			return false

	# 3) Shrine & boss portal clearance.
	var shrine_r: float = (SHRINE_CLEAR_TALL_RUIN if is_tall_ruin else SHRINE_CLEAR_PROP) + prop_radius
	var shrine_r_sq: float = shrine_r * shrine_r
	for sp: Vector3 in shrines:
		var sp2 := Vector2(sp.x, sp.z)
		if p2.distance_squared_to(sp2) < shrine_r_sq:
			return false

	# 4) Cliff ledge lip clearance (except low ledge bushes <= 1.2m).
	if not allow_ledge_bush:
		var cliff_r: float = CLIFF_EDGE_CLEAR + prop_radius
		var cliff_r_sq: float = cliff_r * cliff_r
		if cliff_edges_xz.is_empty():
			if TerrainMath.is_near_cliff_edge(pt.x, pt.z, cliff_r):
				return false
		else:
			for ce: Vector2 in cliff_edges_xz:
				if p2.distance_squared_to(ce) < cliff_r_sq:
					return false

	return true
