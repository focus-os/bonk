class_name TerrainMath
extends RefCounted

const ARENA_RADIUS: float = 125.0
const _NORMAL_EPS: float = 0.25


static func _mesa_profile(v: float) -> float:
	return smoothstep(0.18, 0.72, v) * 0.72 + smoothstep(0.72, 0.94, v) * 0.28


static func get_height(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)

	# Broad mountain ridges and deep sweeping valleys.
	var ridges: float = (
		sin(x * 0.027 + 0.35) * cos(z * 0.025 - 0.25) * 6.8
		+ sin(x * 0.045 - z * 0.037 + 1.10) * 3.6
		+ cos(x * 0.020 + z * 0.042 - 0.60) * 2.8
	)

	# Long sweeping downhill ski/slide valleys (primary vista opens straight along -Z).
	var dx_fwd: float = x + 4.0
	var dz_fwd: float = z + 48.0
	var v_fwd: float = exp(-(dx_fwd * dx_fwd + dz_fwd * dz_fwd) / (2.0 * 32.0 * 32.0))

	var dx_east: float = x - 54.0
	var dz_east: float = z - 22.0
	var v_east: float = exp(-(dx_east * dx_east + dz_east * dz_east) / (2.0 * 30.0 * 30.0))
	var valleys: float = -(v_fwd * 6.5 + v_east * 5.2)

	# Flat-topped stepped highland mesas framing the horizon around the arena.
	var m1: float = exp(-((x + 62.0) * (x + 62.0) + (z - 24.0) * (z - 24.0)) / (2.0 * 29.0 * 29.0))
	var m2: float = exp(-((x - 46.0) * (x - 46.0) + (z + 64.0) * (z + 64.0)) / (2.0 * 31.0 * 31.0))
	var m3: float = exp(-((x + 48.0) * (x + 48.0) + (z + 72.0) * (z + 72.0)) / (2.0 * 27.0 * 27.0))
	var m4: float = exp(-((x - 10.0) * (x - 10.0) + (z - 70.0) * (z - 70.0)) / (2.0 * 31.0 * 31.0))
	var mesas: float = (
		_mesa_profile(m1) * 12.5
		+ _mesa_profile(m2) * 12.5
		+ _mesa_profile(m3) * 11.5
		+ _mesa_profile(m4) * 11.5
	)

	# Gentle secondary roll detail so slopes stay organic and fun to carve.
	var detail: float = sin(x * 0.082 + 0.4) * cos(z * 0.078 - 0.5) * 0.75

	var raw_h: float = ridges + valleys + mesas + detail + 1.5

	# Clear, scenic central spawn hilltop plateau (~+7.2m) overlooking valleys and ridges.
	var spawn_blend: float = 1.0 - smoothstep(10.5, 36.0, r)
	var spawn_height: float = 7.2
	var h: float = lerpf(raw_h, spawn_height, spawn_blend)

	# Raised highland bowl rim approaching ARENA_RADIUS.
	var rim_t: float = smoothstep(ARENA_RADIUS - 24.0, ARENA_RADIUS + 4.0, r)
	var rim: float = rim_t * rim_t * 9.5

	# Continuation slope beyond the playable boundary so ridges frame the sky.
	var outer_rise: float = maxf(r - ARENA_RADIUS, 0.0) * 0.28

	return h + rim + outer_rise


static func get_normal(x: float, z: float) -> Vector3:
	var h_l: float = get_height(x - _NORMAL_EPS, z)
	var h_r: float = get_height(x + _NORMAL_EPS, z)
	var h_d: float = get_height(x, z - _NORMAL_EPS)
	var h_u: float = get_height(x, z + _NORMAL_EPS)
	return Vector3(h_l - h_r, 2.0 * _NORMAL_EPS, h_d - h_u).normalized()
