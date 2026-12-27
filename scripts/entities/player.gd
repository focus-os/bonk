class_name PlayerController
extends Node3D

const BASE_MOVE_SPEED: float = 11.5
const DOWNHILL_MAX_BOOST: float = 3.2
const UPHILL_MAX_PENALTY: float = 1.2
const ACCEL_GROUND: float = 62.0
const DECEL_GROUND: float = 52.0
const ACCEL_AIR: float = 26.0
const DECEL_AIR: float = 6.5
const TURN_SPEED: float = 16.0

const GRAVITY: float = -28.0
const JUMP_IMPULSE: float = 11.5
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER_TIME: float = 0.12
const GROUND_SNAP_TOLERANCE: float = 0.35
const PLAYER_RADIUS: float = 1.15

const CAM_OFFSET := Vector3(0.0, 9.2, 14.5)
const CAM_LOOK_HEIGHT: float = 1.35
const CAM_LOOK_AHEAD: float = 2.0
const CAM_FOLLOW_SPEED: float = 7.5
const CAM_MIN_HEIGHT_ABOVE_GROUND: float = 2.2

var _move_input: Vector2 = Vector2.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _grounded: bool = true
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _facing_yaw: float = 0.0
var _squash_scale: Vector3 = Vector3.ONE
var _run_phase: float = 0.0

var _visual_root: Node3D
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _camera: Camera3D


func _ready() -> void:
	_build_visuals()
	_build_shadow()
	_build_camera()

	var start_y: float = TerrainMath.get_height(global_position.x, global_position.z)
	global_position = Vector3(global_position.x, start_y, global_position.z)
	_grounded = true
	_coyote_timer = COYOTE_TIME
	reset_camera()
	_update_shadow()


func set_move_input(direction: Vector2) -> void:
	_move_input = direction.limit_length(1.0)


func trigger_jump() -> void:
	_jump_buffer_timer = JUMP_BUFFER_TIME


func reset_camera() -> void:
	if _camera == null:
		return
	var desired: Vector3 = global_position + CAM_OFFSET
	var min_y: float = TerrainMath.get_height(desired.x, desired.z) + CAM_MIN_HEIGHT_ABOVE_GROUND
	desired.y = maxf(desired.y, min_y)
	_camera.global_position = desired
	_camera.look_at(global_position + Vector3(0.0, CAM_LOOK_HEIGHT, 0.0), Vector3.UP)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.52
	body_mesh.height = 1.76
	body_mesh.radial_segments = 12
	body_mesh.rings = 3

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.98, 0.39, 0.21)
	body_mat.roughness = 1.0
	body_mat.metallic = 0.0

	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = body_mesh
	body.material_override = body_mat
	body.position = Vector3(0.0, 0.88, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(body)

	# Dark frame + bright visor strip on -Z face to show facing direction clearly.
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(0.72, 0.24, 0.22)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.11, 0.14, 0.20)
	frame_mat.roughness = 1.0
	frame_mat.metallic = 0.0

	var visor_frame := MeshInstance3D.new()
	visor_frame.name = "VisorFrame"
	visor_frame.mesh = frame_mesh
	visor_frame.material_override = frame_mat
	visor_frame.position = Vector3(0.0, 1.24, -0.43)
	visor_frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(visor_frame)

	var lens_mesh := BoxMesh.new()
	lens_mesh.size = Vector3(0.58, 0.13, 0.08)

	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.45, 0.94, 1.0)
	lens_mat.roughness = 1.0
	lens_mat.metallic = 0.0
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var visor_lens := MeshInstance3D.new()
	visor_lens.name = "VisorLens"
	visor_lens.mesh = lens_mesh
	visor_lens.material_override = lens_mat
	visor_lens.position = Vector3(0.0, 1.24, -0.52)
	visor_lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(visor_lens)


func _build_shadow() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.80
	disc.bottom_radius = 0.80
	disc.height = 0.02
	disc.radial_segments = 16
	disc.rings = 1

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0.04, 0.08, 0.12, 0.36)
	_shadow_mat.roughness = 1.0
	_shadow_mat.metallic = 0.0

	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "BlobShadow"
	_shadow_mesh.mesh = disc
	_shadow_mesh.material_override = _shadow_mat
	_shadow_mesh.top_level = true
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "FollowCamera"
	_camera.fov = 58.0
	_camera.near = 0.25
	_camera.far = 280.0
	_camera.top_level = true
	_camera.current = true
	add_child(_camera)


func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - dt, 0.0)

	if _grounded:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(_coyote_timer - dt, 0.0)

	var input_len: float = _move_input.length()
	var move_dir := Vector3(_move_input.x, 0.0, _move_input.y)
	if input_len > 0.001:
		move_dir = move_dir / input_len

	# Subtle downhill speed boost / gentle uphill resistance.
	var normal: Vector3 = TerrainMath.get_normal(global_position.x, global_position.z)
	var target_speed: float = BASE_MOVE_SPEED * input_len
	if input_len > 0.05:
		var slope_horiz := Vector3(normal.x, 0.0, normal.z)
		var slope_align: float = slope_horiz.dot(move_dir)
		if slope_align > 0.0:
			target_speed += minf(slope_align * 11.0, DOWNHILL_MAX_BOOST) * input_len
		else:
			target_speed = maxf(target_speed + maxf(slope_align * 5.0, -UPHILL_MAX_PENALTY) * input_len, 4.0 * input_len)

	var horiz_vel := Vector3(_velocity.x, 0.0, _velocity.z)
	var target_horiz: Vector3 = move_dir * target_speed
	var accel: float = (ACCEL_GROUND if input_len > 0.05 else DECEL_GROUND) if _grounded else (ACCEL_AIR if input_len > 0.05 else DECEL_AIR)
	horiz_vel = horiz_vel.move_toward(target_horiz, accel * dt)

	_velocity.x = horiz_vel.x
	_velocity.z = horiz_vel.z

	# Consume jump buffer if grounded or inside coyote window.
	var was_grounded: bool = _grounded
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		_velocity.y = JUMP_IMPULSE
		_grounded = false
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		_squash_scale = Vector3(0.82, 1.26, 0.82)

	# Gravity and analytical position integration.
	if not _grounded:
		_velocity.y += GRAVITY * dt

	var next_pos: Vector3 = global_position + _velocity * dt

	# Smooth circular arena clamping with clean wall sliding.
	var max_r: float = TerrainMath.ARENA_RADIUS - PLAYER_RADIUS
	var horiz_pos := Vector2(next_pos.x, next_pos.z)
	var dist_sq: float = horiz_pos.length_squared()
	if dist_sq > max_r * max_r:
		var dist: float = sqrt(dist_sq)
		var radial_dir: Vector2 = horiz_pos / dist
		horiz_pos = radial_dir * max_r
		next_pos.x = horiz_pos.x
		next_pos.z = horiz_pos.y

		var vel_2d := Vector2(_velocity.x, _velocity.z)
		var outward: float = vel_2d.dot(radial_dir)
		if outward > 0.0:
			vel_2d -= radial_dir * outward
			_velocity.x = vel_2d.x
			_velocity.z = vel_2d.y

	var ground_y: float = TerrainMath.get_height(next_pos.x, next_pos.z)

	if next_pos.y <= ground_y:
		var impact_speed: float = -_velocity.y
		next_pos.y = ground_y
		_velocity.y = 0.0
		_grounded = true
		if not was_grounded and impact_speed > 2.5:
			var amount: float = clampf(impact_speed / 22.0, 0.08, 0.28)
			_squash_scale = Vector3(1.0 + amount, 1.0 - amount * 0.9, 1.0 + amount)
	elif _grounded and _velocity.y <= 0.0 and (next_pos.y - ground_y) <= GROUND_SNAP_TOLERANCE:
		next_pos.y = ground_y
		_velocity.y = 0.0
	else:
		_grounded = false

	global_position = next_pos

	_update_visuals(dt, horiz_vel)
	_update_shadow()
	_update_camera(dt, horiz_vel)


func _update_visuals(dt: float, horiz_vel: Vector3) -> void:
	var speed: float = horiz_vel.length()
	if speed > 0.35:
		var target_yaw: float = atan2(-horiz_vel.x, -horiz_vel.z)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, 1.0 - exp(-TURN_SPEED * dt))

	_visual_root.rotation.y = _facing_yaw

	# Spring squash-and-stretch smoothly back toward neutral.
	var spring_alpha: float = 1.0 - exp(-14.0 * dt)
	_squash_scale = _squash_scale.lerp(Vector3.ONE, spring_alpha)

	var bob_y: float = 0.0
	var lean_x: float = 0.0
	if _grounded and speed > 0.6:
		_run_phase += dt * lerpf(8.0, 15.0, clampf(speed / BASE_MOVE_SPEED, 0.0, 1.0))
		bob_y = absf(sin(_run_phase)) * 0.10 * clampf(speed / BASE_MOVE_SPEED, 0.0, 1.0)
		lean_x = -clampf(speed / BASE_MOVE_SPEED, 0.0, 1.2) * 0.12
	else:
		lean_x = -clampf(speed / BASE_MOVE_SPEED, 0.0, 1.0) * 0.08

	_visual_root.position.y = bob_y
	_visual_root.scale = _squash_scale
	_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, lean_x, 1.0 - exp(-12.0 * dt))


func _update_shadow() -> void:
	if _shadow_mesh == null:
		return
	var ground_y: float = TerrainMath.get_height(global_position.x, global_position.z)
	var normal: Vector3 = TerrainMath.get_normal(global_position.x, global_position.z)
	var air_height: float = maxf(global_position.y - ground_y, 0.0)

	var scale_factor: float = clampf(1.0 - air_height * 0.085, 0.45, 1.0)
	var alpha: float = clampf(0.38 - air_height * 0.032, 0.10, 0.38)
	_shadow_mat.albedo_color = Color(0.04, 0.08, 0.12, alpha)

	var ref_right := Vector3.RIGHT
	var z_axis: Vector3 = ref_right.cross(normal).normalized()
	if z_axis.length_squared() < 0.001:
		z_axis = Vector3.BACK
	var x_axis: Vector3 = normal.cross(z_axis).normalized()
	var basis := Basis(x_axis, normal, z_axis).scaled(Vector3(scale_factor, 1.0, scale_factor))
	_shadow_mesh.global_transform = Transform3D(basis, Vector3(global_position.x, ground_y + 0.05, global_position.z))


func _update_camera(dt: float, horiz_vel: Vector3) -> void:
	if _camera == null:
		return
	var look_ahead: Vector3 = Vector3(horiz_vel.x, 0.0, horiz_vel.z).limit_length(BASE_MOVE_SPEED) / BASE_MOVE_SPEED * CAM_LOOK_AHEAD
	var desired: Vector3 = global_position + CAM_OFFSET + look_ahead * 0.5
	var min_cam_y: float = TerrainMath.get_height(desired.x, desired.z) + CAM_MIN_HEIGHT_ABOVE_GROUND
	desired.y = maxf(desired.y, min_cam_y)

	var alpha: float = 1.0 - exp(-CAM_FOLLOW_SPEED * dt)
	var next_cam: Vector3 = _camera.global_position.lerp(desired, alpha)
	var safe_y: float = TerrainMath.get_height(next_cam.x, next_cam.z) + CAM_MIN_HEIGHT_ABOVE_GROUND
	next_cam.y = maxf(next_cam.y, safe_y)
	_camera.global_position = next_cam

	var look_target: Vector3 = global_position + Vector3(0.0, CAM_LOOK_HEIGHT, 0.0) + look_ahead
	_camera.look_at(look_target, Vector3.UP)
