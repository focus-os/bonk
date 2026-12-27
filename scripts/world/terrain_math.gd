class_name TerrainMath
extends RefCounted

const ARENA_RADIUS: float = 125.0
const STEP_HEIGHT: float = 6.2
const _NORMAL_EPS: float = 0.25

# Four broad natural ramp angles (radians measured from -Z toward +X) radiating from the central plateau.
const _RAMP_ANGLES_DEG: Array[float] = [42.0, 138.0, -138.0, -42.0]


static func _ramp_corridor_weight(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)
	if r < 8.0:
		return 0.0
	var ang: float = atan2(x, -z)
	var best: float = 0.0
	for deg: float in _RAMP_ANGLES_DEG:
		var c: float = deg_to_rad(deg)
		var diff: float = absf(wrapf(ang - c, -PI, PI))
		if diff >= PI * 0.5:
			continue
		var perp: float = r * sin(diff)
		var half_w: float = lerpf(13.0, 18.0, smoothstep(18.0, 96.0, r))
		var w: float = 1.0 - smoothstep(half_w * 0.48, half_w, perp)
		w *= smoothstep(10.0, 18.0, r)
		w *= 1.0 - smoothstep(ARENA_RADIUS - 22.0, ARENA_RADIUS - 6.0, r)
		if w > best:
			best = w
	return best


static func _raw_elevation(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)

	var macro: float = (
		sin(x * 0.032 + 0.35) * cos(z * 0.030 - 0.15) * 5.8
		+ cos(x * 0.022 - z * 0.026 + 0.55) * 4.4
		+ sin(x * 0.050 + z * 0.042 - 0.80) * 2.2
	)

	# Lower terrace basin straight ahead along -Z for an immediate cliff overlook from spawn.
	var vx_f: float = (x + 2.0) / 36.0
	var vz_f: float = (z + 46.0) / 29.0
	var vista_basin: float = -exp(-(vx_f * vx_f + vz_f * vz_f)) * 9.5

	# Secondary lower flank basin for dramatic multi-tier verticality.
	var vx_e: float = (x - 52.0) / 34.0
	var vz_e: float = (z - 28.0) / 30.0
	var valley_east: float = -exp(-(vx_e * vx_e + vz_e * vz_e)) * 7.8

	# Tall outer plateau mesas framing the arena skyline.
	var mx1: float = (x + 56.0) / 34.0
	var mz1: float = (z + 64.0) / 30.0
	var m_nw: float = exp(-(mx1 * mx1 + mz1 * mz1)) * 9.2

	var mx2: float = (x - 58.0) / 34.0
	var mz2: float = (z + 58.0) / 30.0
	var m_ne: float = exp(-(mx2 * mx2 + mz2 * mz2)) * 8.8

	var mx3: float = (x + 58.0) / 34.0
	var mz3: float = (z - 52.0) / 32.0
	var m_sw: float = exp(-(mx3 * mx3 + mz3 * mz3)) * 8.2

	var mx4: float = (x - 4.0) / 38.0
	var mz4: float = (z - 68.0) / 28.0
	var m_s: float = exp(-(mx4 * mx4 + mz4 * mz4)) * 7.6

	var base: float = 7.8 + macro + vista_basin + valley_east + m_nw + m_ne + m_sw + m_s

	# Mid-high spawn plateau (flat tier 2 top ~12.4m) with a crisp drop-off straight ahead along -Z.
	var spawn_h: float = STEP_HEIGHT * 2.22
	var spawn_blend: float = 1.0 - smoothstep(16.5, 31.0, r)
	var vista_blend: float = 1.0 - smoothstep(17.5, 25.0, r)
	var ang: float = atan2(x, -z)
	var cos_fwd: float = maxf(cos(ang), 0.0)
	var fwd_lip: float = cos_fwd * cos_fwd
	var h: float = lerpf(base, spawn_h, lerpf(spawn_blend, vista_blend, fwd_lip))

	# Raised highland rim approaching ARENA_RADIUS.
	var rim_t: float = smoothstep(ARENA_RADIUS - 26.0, ARENA_RADIUS + 4.0, r)
	h += rim_t * 6.0
	return h


static func get_height(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)
	var raw_h: float = _raw_elevation(x, z)

	# Sharp-shouldered terrace shaper for flat combat plateaus separated by sheer cliff walls.
	var t: float = raw_h / STEP_HEIGHT
	var tier: float = floor(t)
	var frac: float = t - tier
	var terraced_h: float = (tier + smoothstep(0.74, 0.96, frac)) * STEP_HEIGHT

	# Blend terraced height smoothly back to raw_h inside the 4 wide ramp corridors.
	var ramp_w: float = _ramp_corridor_weight(x, z)
	var h: float = lerpf(terraced_h, raw_h, ramp_w)

	# Subtle low-amplitude ground undulation (±0.35m) so plateaus feel natural while staying crisp for kiting.
	var undulation: float = (
		sin(x * 0.095 + 0.4) * cos(z * 0.091 - 0.3) * 0.22
		+ sin(x * 0.043 - z * 0.052 + 1.1) * 0.13
	)
	h += undulation

	# Continuation rise beyond the playable ring so cliffs frame the foggy horizon.
	var outer_rise: float = maxf(r - ARENA_RADIUS, 0.0) * 0.24
	return h + outer_rise


static func get_normal(x: float, z: float) -> Vector3:
	var h_l: float = get_height(x - _NORMAL_EPS, z)
	var h_r: float = get_height(x + _NORMAL_EPS, z)
	var h_d: float = get_height(x, z - _NORMAL_EPS)
	var h_u: float = get_height(x, z + _NORMAL_EPS)
	return Vector3(h_l - h_r, 2.0 * _NORMAL_EPS, h_d - h_u).normalized()
