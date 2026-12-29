class_name CameraJuice
extends Node

const ASPECT_16_10: float = 1.6
const ASPECT_20_9: float = 20.0 / 9.0
const BASE_FOV_16_10: float = 72.0
const BASE_FOV_20_9: float = 68.0
const FOV_SPEED_DEADZONE: float = 12.0
const FOV_SPEED_RANGE: float = 34.0
const FOV_MAX_BOOST: float = 12.0
const FOV_ACCEL_RATE: float = 6.5
const FOV_DECEL_RATE: float = 3.2
const ROLL_SPEED_DEADZONE: float = 12.0
const ROLL_MAX_DEG: float = 4.5
const ROLL_LERP_RATE: float = 8.0
const DIP_OMEGA: float = 2.0 / 0.11
const DIP_MIN_Y: float = -0.16
const DIP_MAX_Y: float = 0.06

@export var fov_boost_scale: float = 1.0
@export var tilt_scale: float = 1.0

var _current_fov: float = BASE_FOV_16_10
var _current_roll_rad: float = 0.0
var _dip_y: float = 0.0
var _dip_vel: float = 0.0
var _initialized: bool = false


func get_roll_deg() -> float:
	return rad_to_deg(_current_roll_rad)


func get_dip_y() -> float:
	return _dip_y


func _compute_base_fov(cam: Camera3D) -> float:
	var aspect: float = ASPECT_16_10
	if cam != null:
		var vp: Viewport = cam.get_viewport()
		if vp != null:
			var sz: Vector2 = vp.get_visible_rect().size
			if sz.y > 1.0:
				aspect = sz.x / sz.y
	var aspect_t: float = clampf((aspect - ASPECT_16_10) / (ASPECT_20_9 - ASPECT_16_10), 0.0, 1.0)
	return lerpf(BASE_FOV_16_10, BASE_FOV_20_9, aspect_t)


func trigger_landing_dip(impact_vy: float) -> void:
	var impulse: float = clampf(absf(impact_vy) * 0.24, 1.2, 6.0) * maxf(tilt_scale, 0.25)
	_dip_vel -= impulse


func trigger_bhop_kick() -> void:
	_dip_vel += 1.8 * maxf(tilt_scale, 0.25)


func reset(cam: Camera3D = null) -> void:
	_current_roll_rad = 0.0
	_dip_y = 0.0
	_dip_vel = 0.0
	_current_fov = _compute_base_fov(cam)
	_initialized = cam != null
	if cam != null:
		cam.fov = _current_fov
		cam.position.y = 0.0
		cam.rotation.z = 0.0


func step_juice(
	delta: float,
	cam: Camera3D,
	horiz_spd: float,
	vel_rel_x: float,
	yaw_rate: float
) -> void:
	if cam == null:
		return
	var dt: float = minf(delta, 0.05)
	var base_fov: float = _compute_base_fov(cam)

	var t: float = clampf((horiz_spd - FOV_SPEED_DEADZONE) / FOV_SPEED_RANGE, 0.0, 1.0)
	var smooth_t: float = 0.35 * t + 0.65 * t * t * (3.0 - 2.0 * t)
	var target_fov: float = base_fov + FOV_MAX_BOOST * smooth_t * fov_boost_scale

	if not _initialized:
		_current_fov = target_fov
		_initialized = true
	else:
		var fov_rate: float = FOV_ACCEL_RATE if target_fov > _current_fov else FOV_DECEL_RATE
		_current_fov = lerpf(_current_fov, target_fov, 1.0 - exp(-fov_rate * dt))

	var gate: float = 0.0 if horiz_spd <= ROLL_SPEED_DEADZONE else clampf((horiz_spd - ROLL_SPEED_DEADZONE) / 6.0, 0.0, 1.0)
	var target_roll_deg: float = clampf((-vel_rel_x * 0.14 - yaw_rate * 1.1) * gate, -ROLL_MAX_DEG, ROLL_MAX_DEG) * tilt_scale
	_current_roll_rad = lerpf(_current_roll_rad, deg_to_rad(target_roll_deg), 1.0 - exp(-ROLL_LERP_RATE * dt))

	var e: float = exp(-DIP_OMEGA * dt)
	var tmp: float = (_dip_vel + DIP_OMEGA * _dip_y) * dt
	_dip_y = clampf((_dip_y + tmp) * e, DIP_MIN_Y, DIP_MAX_Y)
	_dip_vel = (_dip_vel - DIP_OMEGA * tmp) * e

	cam.fov = _current_fov
	cam.position.y = _dip_y
	cam.rotation.z = _current_roll_rad
