class_name TerrainMath
extends RefCounted

const ARENA_RADIUS: float = 110.0
const _NORMAL_EPS: float = 0.25


static func get_height(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)

	# Keep spawn area flat-ish so the player starts cleanly oriented.
	var hill_mask: float = smoothstep(8.0, 34.0, r)

	# Layered low-frequency sine/cosine waves for smooth rolling hills (~5-6m tall).
	var h: float = 0.0
	h += sin(x * 0.044 + 0.35) * cos(z * 0.041 - 0.25) * 3.4
	h += sin(x * 0.071 - z * 0.056 + 1.15) * 1.55
	h += cos(x * 0.032 + z * 0.084 - 0.65) * 1.15
	h += sin(x * 0.135) * cos(z * 0.125) * 0.42
	h *= hill_mask

	# Subtle raised bowl rim approaching ARENA_RADIUS.
	var rim_t: float = smoothstep(ARENA_RADIUS - 22.0, ARENA_RADIUS + 4.0, r)
	var rim: float = rim_t * rim_t * 5.2

	# Gentle continuation slope beyond the playable boundary.
	var outer_rise: float = maxf(r - ARENA_RADIUS, 0.0) * 0.22

	return h + rim + outer_rise


static func get_normal(x: float, z: float) -> Vector3:
	var h_l: float = get_height(x - _NORMAL_EPS, z)
	var h_r: float = get_height(x + _NORMAL_EPS, z)
	var h_d: float = get_height(x, z - _NORMAL_EPS)
	var h_u: float = get_height(x, z + _NORMAL_EPS)
	return Vector3(h_l - h_r, 2.0 * _NORMAL_EPS, h_d - h_u).normalized()
