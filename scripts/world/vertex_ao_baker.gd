class_name VertexAOBaker
extends RefCounted

const AO_MIN: float = 0.62
const AO_MAX: float = 1.05
const CLIFF_BAND_HEIGHT: float = 3.5
const CLIFF_RIDGE_MARGIN: float = 1.5
const CLIFF_RIDGE_LIFT: float = 1.05
const CREASE_RADIUS_XZ: float = 3.2
const CREASE_MAX_DY: float = 0.8


static func tint_ao(ao: float) -> Color:
	var clamped: float = clampf(ao, AO_MIN, AO_MAX)
	var t: float = clampf((clamped - AO_MIN) / maxf(1.0 - AO_MIN, 0.001), 0.0, 1.0)
	return Color(
		clamped * lerpf(0.76, 1.0, t),
		clamped * lerpf(0.84, 1.0, t),
		clamped * lerpf(0.98, 1.0, t),
		1.0
	)


static func cliff_wall_ao(height_above_base: float, step_height: float) -> float:
	var h: float = maxf(height_above_base, 0.0)
	var ao: float = lerpf(0.62, 1.0, clampf(h / CLIFF_BAND_HEIGHT, 0.0, 1.0))
	if h > step_height - CLIFF_RIDGE_MARGIN:
		ao *= CLIFF_RIDGE_LIFT
	return clampf(ao, AO_MIN, AO_MAX)


static func cliff_wall_color(height_above_base: float, step_height: float) -> Color:
	return tint_ao(cliff_wall_ao(height_above_base, step_height))


static func ground_crease_ao(
	pos: Vector3,
	base_ao: float,
	seg_starts: PackedVector3Array,
	seg_ends: PackedVector3Array
) -> float:
	var ao: float = base_ao
	var count: int = mini(seg_starts.size(), seg_ends.size())
	for i: int in range(count):
		var a: Vector3 = seg_starts[i]
		var b: Vector3 = seg_ends[i]
		var ab_x: float = b.x - a.x
		var ab_z: float = b.z - a.z
		var ab_len_sq: float = ab_x * ab_x + ab_z * ab_z
		var t: float = 0.0
		if ab_len_sq > 1e-6:
			t = clampf(((pos.x - a.x) * ab_x + (pos.z - a.z) * ab_z) / ab_len_sq, 0.0, 1.0)
		var qx: float = a.x + ab_x * t
		var qy: float = lerpf(a.y, b.y, t)
		var qz: float = a.z + ab_z * t
		if absf(pos.y - qy) >= CREASE_MAX_DY:
			continue
		var dx: float = pos.x - qx
		var dz: float = pos.z - qz
		var d: float = sqrt(dx * dx + dz * dz)
		if d < CREASE_RADIUS_XZ:
			ao = minf(ao, lerpf(0.64, 1.0, d / CREASE_RADIUS_XZ))
	return clampf(ao, AO_MIN, AO_MAX)


static func compute_ao_color(
	pos: Vector3,
	normal: Vector3,
	base_ao: float,
	height_above_base: float,
	step_height: float,
	seg_starts: PackedVector3Array,
	seg_ends: PackedVector3Array
) -> Color:
	var ao: float
	if absf(normal.y) < 0.65:
		ao = cliff_wall_ao(height_above_base, step_height)
	else:
		ao = ground_crease_ao(pos, base_ao, seg_starts, seg_ends)
	return tint_ao(ao)
