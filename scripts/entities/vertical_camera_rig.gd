class_name VerticalCameraRig
extends Node3D

const SHOULDER_X: float = 0.55
const SHOULDER_MARGIN: float = 0.12
const BOOM_BASE: float = 4.60
const BOOM_BASE_TABLET: float = 5.90
const BOOM_DOWN_EXTRA: float = 0.70
const BOOM_MARGIN: float = 0.18
const BOOM_RAY_MARGIN: float = 0.22
const SPINE_BASE_Y: float = 1.55
const SPINE_BASE_Y_TABLET: float = 1.70
const SPINE_DOWN_EXTRA_Y: float = 0.55
const ASPECT_TABLET: float = 1.65
const ASPECT_PHONE: float = 2.15
const DIST_SCALE_MIN: float = 0.80
const DIST_SCALE_MAX: float = 1.30
const DIST_SCALE_DEFAULT: float = 1.0
const SPHERE_RADIUS: float = 0.32
const MIN_PITCH_DEG: float = -72.0
const MAX_PITCH_DEG: float = 58.0
const TRACK_XZ_RATE: float = 28.0
const TRACK_Y_FALL_RATE: float = 24.0
const TRACK_Y_NORMAL_RATE: float = 14.0
const TRACK_Y_CLAMP: float = 0.65
const FALL_VEL_THRESHOLD: float = -8.0
const UNBLOCK_HOLD_SEC: float = 0.07
const BOOM_RELEASE_OMEGA: float = 2.0 / 0.22
const SHOULDER_RELEASE_RATE: float = 10.0
const CAMERA_NEAR: float = 0.20
const CAMERA_FAR: float = 260.0
const CAMERA_BASE_FOV: float = 72.0

var _player: Node3D = null
var _terrain_ruin_mask: int = 1
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-22.0)
var _distance_scale: float = DIST_SCALE_DEFAULT
var _desired_boom: float = BOOM_BASE
var _safe_boom: float = BOOM_BASE
var _cur_boom: float = BOOM_BASE
var _boom_vel: float = 0.0
var _unblock_hold: float = 0.0
var _safe_sh_x: float = SHOULDER_X
var _cur_sh_x: float = SHOULDER_X
var _rig_pos: Vector3 = Vector3.ZERO
var _initialized: bool = false

var _yaw_pivot: Node3D = null
var _pitch_pivot: Node3D = null
var _boom_anchor: Node3D = null
var _camera: Camera3D = null

var _sweep_shape: SphereShape3D = null
var _shape_query: PhysicsShapeQueryParameters3D = null
var _cast_res: PhysicsCastMotionResult3D = null
var _ray_query: PhysicsRayQueryParameters3D = null


const CLEARANCE_RADIUS: float = 0.48
const CLEARANCE_PAD: float = 0.02
const CLEARANCE_MAX_PUSH: float = 0.58
const DEPEN_RELEASE_RATE: float = 12.0

var _clearance_shape: SphereShape3D
var _clearance_query: PhysicsShapeQueryParameters3D
var _safe_depen_offset: Vector3 = Vector3.ZERO
var _cur_depen_offset: Vector3 = Vector3.ZERO


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	_yaw_pivot = Node3D.new()
	_yaw_pivot.name = "YawPivot"
	add_child(_yaw_pivot)

	_pitch_pivot = Node3D.new()
	_pitch_pivot.name = "PitchPivot"
	_yaw_pivot.add_child(_pitch_pivot)

	_boom_anchor = Node3D.new()
	_boom_anchor.name = "BoomAnchor"
	_boom_anchor.position = Vector3(SHOULDER_X, 0.0, BOOM_BASE)
	_pitch_pivot.add_child(_boom_anchor)

	_camera = Camera3D.new()
	_camera.name = "FollowCamera"
	_camera.fov = CAMERA_BASE_FOV
	_camera.near = CAMERA_NEAR
	_camera.far = CAMERA_FAR
	_camera.current = true
	_camera.position = Vector3.ZERO
	_boom_anchor.add_child(_camera)

	_sweep_shape = SphereShape3D.new()
	_sweep_shape.radius = SPHERE_RADIUS

	_shape_query = PhysicsShapeQueryParameters3D.new()
	_shape_query.shape = _sweep_shape
	_shape_query.margin = 0.0
	_shape_query.collide_with_areas = false
	_shape_query.collide_with_bodies = true
	_shape_query.collision_mask = _terrain_ruin_mask

	_clearance_shape = SphereShape3D.new()
	_clearance_shape.radius = CLEARANCE_RADIUS

	_clearance_query = PhysicsShapeQueryParameters3D.new()
	_clearance_query.shape = _clearance_shape
	_clearance_query.margin = 0.0
	_clearance_query.collide_with_areas = false
	_clearance_query.collide_with_bodies = true
	_clearance_query.collision_mask = _terrain_ruin_mask

	_cast_res = PhysicsCastMotionResult3D.new()

	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true
	_ray_query.hit_from_inside = true
	_ray_query.collision_mask = _terrain_ruin_mask


func setup(player_node: Node3D, terrain_ruin_mask: int) -> void:
	_player = player_node
	_terrain_ruin_mask = terrain_ruin_mask
	_shape_query.collision_mask = terrain_ruin_mask
	_ray_query.collision_mask = terrain_ruin_mask
	if _player != null:
		snap_after_teleport()


func get_camera() -> Camera3D:
	return _camera


func get_current_boom() -> float:
	return _cur_boom


func set_angles(yaw: float, pitch: float) -> void:
	_yaw = wrapf(yaw, -PI, PI)
	_pitch = clampf(pitch, deg_to_rad(MIN_PITCH_DEG), deg_to_rad(MAX_PITCH_DEG))
	if _yaw_pivot != null:
		_yaw_pivot.rotation = Vector3(0.0, _yaw, 0.0)
	if _pitch_pivot != null:
		_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)


func set_distance_scale(scale: float) -> void:
	_distance_scale = clampf(scale, DIST_SCALE_MIN, DIST_SCALE_MAX)


func _get_aspect_framing() -> Vector2:
	var aspect: float = 1.6
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	if vp == null and _camera != null:
		vp = _camera.get_viewport()
	if vp != null:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.y > 1.0:
			aspect = sz.x / sz.y
	var t: float = clampf((aspect - ASPECT_TABLET) / (ASPECT_PHONE - ASPECT_TABLET), 0.0, 1.0)
	var base_boom: float = lerpf(BOOM_BASE_TABLET, BOOM_BASE, t)
	var base_pivot_y: float = lerpf(SPINE_BASE_Y_TABLET, SPINE_BASE_Y, t)
	return Vector2(base_boom, base_pivot_y)


func snap_after_teleport() -> void:
	if _player == null:
		return
	var down_t: float = clampf((-rad_to_deg(_pitch) - 15.0) / 55.0, 0.0, 1.0)
	var framing: Vector2 = _get_aspect_framing()
	_desired_boom = framing.x * _distance_scale + BOOM_DOWN_EXTRA * down_t
	_safe_boom = _desired_boom
	_cur_boom = _desired_boom
	_boom_vel = 0.0
	_unblock_hold = 0.0
	_safe_sh_x = SHOULDER_X
	_cur_sh_x = SHOULDER_X
	_rig_pos = _player.global_position + Vector3(0.0, framing.y + SPINE_DOWN_EXTRA_Y * down_t, 0.0)
	_initialized = true
	_apply_rig_transform()


func _physics_process(_delta: float) -> void:
	if _player == null or not is_inside_tree():
		return
	var world: World3D = get_world_3d()
	if world == null:
		return
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	if space == null:
		return

	var down_t: float = clampf((-rad_to_deg(_pitch) - 15.0) / 55.0, 0.0, 1.0)
	var framing: Vector2 = _get_aspect_framing()
	_desired_boom = framing.x * _distance_scale + BOOM_DOWN_EXTRA * down_t
	var raw_spine: Vector3 = _player.global_position + Vector3(0.0, framing.y + SPINE_DOWN_EXTRA_Y * down_t, 0.0)
	var spine: Vector3 = raw_spine
	var b: Basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0), EULER_ORDER_YXZ)

	# Stage 0: 0.48m clearance depenetration at spine before sweeps so cast_motion_into() never starts embedded.
	var spine_depen: Vector3 = Vector3.ZERO
	for _s_iter: int in range(2):
		_clearance_query.transform = Transform3D(Basis.IDENTITY, spine)
		var s_rest: Dictionary = space.get_rest_info(_clearance_query)
		if s_rest.is_empty():
			break
		var sn: Vector3 = s_rest["normal"] as Vector3
		if sn.length_squared() < 0.001:
			break
		var sp: Vector3 = s_rest["point"] as Vector3
		var s_dist: float = (spine - sp).dot(sn)
		var s_pen: float = (CLEARANCE_RADIUS + CLEARANCE_PAD) - s_dist
		if s_pen <= 0.001:
			break
		spine_depen += sn * s_pen
		if spine_depen.length_squared() > CLEARANCE_MAX_PUSH * CLEARANCE_MAX_PUSH:
			spine_depen = spine_depen.normalized() * CLEARANCE_MAX_PUSH
		spine = raw_spine + spine_depen

	# Stage 1: right shoulder sweep with unscaled orthonormal basis for Jolt safety.
	_shape_query.transform = Transform3D(Basis.IDENTITY, spine)
	_shape_query.motion = b.x * SHOULDER_X
	var s_hit: bool = space.cast_motion_into(_shape_query, _cast_res)
	var s_frac: float = _cast_res.safe_fraction if s_hit else 1.0
	_safe_sh_x = maxf(0.0, SHOULDER_X * s_frac - SHOULDER_MARGIN)

	# Stage 2: axial boom sweep from resolved shoulder point.
	var shoulder_pt: Vector3 = spine + b.x * _safe_sh_x
	_shape_query.transform = Transform3D(Basis.IDENTITY, shoulder_pt)
	_shape_query.motion = b.z * _desired_boom
	var b_hit: bool = space.cast_motion_into(_shape_query, _cast_res)
	var b_frac: float = _cast_res.safe_fraction if b_hit else 1.0
	_safe_boom = maxf(0.0, _desired_boom * b_frac - BOOM_MARGIN)

	# Backface ray guard from spine to resolved camera point.
	_ray_query.from = spine
	_ray_query.to = shoulder_pt + b.z * _safe_boom
	var hit: Dictionary = space.intersect_ray(_ray_query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		var along_boom: float = (hit_pos - shoulder_pt).dot(b.z)
		if along_boom > 0.0:
			_safe_boom = minf(_safe_boom, maxf(0.0, along_boom - BOOM_RAY_MARGIN))
		else:
			var along_sh: float = (hit_pos - spine).dot(b.x)
			_safe_sh_x = minf(_safe_sh_x, maxf(0.0, along_sh - SHOULDER_MARGIN))
			_safe_boom = 0.0

	# Stage 3: 0.48m near-plane clearance depenetration (covers 20:9 corner 0.455m at near=0.20, VFOV=80°).
	var depen_acc: Vector3 = Vector3.ZERO
	var resolved_cam_pos: Vector3 = spine + b.x * _safe_sh_x + b.z * _safe_boom
	for _iter: int in range(2):
		_clearance_query.transform = Transform3D(Basis.IDENTITY, resolved_cam_pos)
		var rest: Dictionary = space.get_rest_info(_clearance_query)
		if rest.is_empty():
			break
		var r_normal: Vector3 = rest["normal"] as Vector3
		if r_normal.length_squared() < 0.001:
			break
		var r_point: Vector3 = rest["point"] as Vector3
		var dist_from_pt: float = (resolved_cam_pos - r_point).dot(r_normal)
		var pen: float = (CLEARANCE_RADIUS + CLEARANCE_PAD) - dist_from_pt
		if pen <= 0.001:
			break
		var push: Vector3 = r_normal * pen
		var along_sh_push: float = push.dot(b.x)
		if along_sh_push < 0.0:
			var new_sh: float = maxf(0.0, _safe_sh_x + along_sh_push)
			push -= b.x * (new_sh - _safe_sh_x)
			_safe_sh_x = new_sh
		var along_bm_push: float = push.dot(b.z)
		if along_bm_push < 0.0:
			var new_bm: float = maxf(0.0, _safe_boom + along_bm_push)
			push -= b.z * (new_bm - _safe_boom)
			_safe_boom = new_bm
		depen_acc += push
		if depen_acc.length_squared() > CLEARANCE_MAX_PUSH * CLEARANCE_MAX_PUSH:
			depen_acc = depen_acc.normalized() * CLEARANCE_MAX_PUSH
		resolved_cam_pos = spine + b.x * _safe_sh_x + b.z * _safe_boom + depen_acc
	_safe_depen_offset = spine_depen + depen_acc


func _process(delta: float) -> void:
	if _player == null or not is_inside_tree():
		return
	var dt: float = minf(delta, 0.05)
	var down_t: float = clampf((-rad_to_deg(_pitch) - 15.0) / 55.0, 0.0, 1.0)
	var framing: Vector2 = _get_aspect_framing()
	var interp_origin: Vector3 = _player.get_global_transform_interpolated().origin
	var target: Vector3 = interp_origin + Vector3(0.0, framing.y + SPINE_DOWN_EXTRA_Y * down_t, 0.0)

	if not _initialized:
		_rig_pos = target
		_cur_boom = _safe_boom
		_cur_sh_x = _safe_sh_x
		_cur_depen_offset = _safe_depen_offset
		_initialized = true
	else:
		var xz_alpha: float = 1.0 - exp(-TRACK_XZ_RATE * dt)
		_rig_pos.x = lerpf(_rig_pos.x, target.x, xz_alpha)
		_rig_pos.z = lerpf(_rig_pos.z, target.z, xz_alpha)

		var vel_y: float = 0.0
		if _player.has_method("get_velocity_y"):
			vel_y = float(_player.get_velocity_y())
		var y_rate: float = TRACK_Y_FALL_RATE if vel_y < FALL_VEL_THRESHOLD else TRACK_Y_NORMAL_RATE
		var y_alpha: float = 1.0 - exp(-y_rate * dt)
		_rig_pos.y = clampf(
			lerpf(_rig_pos.y, target.y, y_alpha),
			target.y - TRACK_Y_CLAMP,
			target.y + TRACK_Y_CLAMP
		)

		# Asymmetric boom recovery: instant snap-in with 70ms hysteresis, critically damped release.
		if _safe_boom < _cur_boom:
			_cur_boom = _safe_boom
			_boom_vel = 0.0
			_unblock_hold = UNBLOCK_HOLD_SEC
		elif _unblock_hold > 0.0:
			_unblock_hold = maxf(_unblock_hold - dt, 0.0)
		else:
			var e: float = exp(-BOOM_RELEASE_OMEGA * dt)
			var d: float = _cur_boom - _safe_boom
			var tmp: float = (_boom_vel + BOOM_RELEASE_OMEGA * d) * dt
			_cur_boom = minf(_safe_boom + (d + tmp) * e, _desired_boom)
			_boom_vel = (_boom_vel - BOOM_RELEASE_OMEGA * tmp) * e

		# Lateral shoulder snaps in instantly, releases smoothly.
		if _safe_sh_x < _cur_sh_x:
			_cur_sh_x = _safe_sh_x
		else:
			_cur_sh_x = lerpf(_cur_sh_x, _safe_sh_x, 1.0 - exp(-SHOULDER_RELEASE_RATE * dt))

		# Near-plane depenetration snaps away instantly and releases smoothly.
		var safe_sq: float = _safe_depen_offset.length_squared()
		var cur_sq: float = _cur_depen_offset.length_squared()
		if safe_sq > cur_sq + 0.00001 or (safe_sq > 0.0001 and _safe_depen_offset.dot(_cur_depen_offset) <= 0.0):
			_cur_depen_offset = _safe_depen_offset
		else:
			_cur_depen_offset = _cur_depen_offset.lerp(_safe_depen_offset, 1.0 - exp(-DEPEN_RELEASE_RATE * dt))

	_apply_rig_transform()


func _apply_rig_transform() -> void:
	var final_pos: Vector3 = _rig_pos + _cur_depen_offset
	if is_inside_tree():
		global_position = final_pos
	else:
		position = final_pos
	if _yaw_pivot != null:
		_yaw_pivot.rotation = Vector3(0.0, _yaw, 0.0)
	if _pitch_pivot != null:
		_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	if _boom_anchor != null:
		_boom_anchor.position = Vector3(_cur_sh_x, 0.0, _cur_boom)
