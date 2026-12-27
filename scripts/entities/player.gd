class_name PlayerController
extends Node3D

signal hp_changed(current_hp: float, max_hp: float)
signal damaged(amount: float)
signal died()
signal landed(impact_speed: float)

const BASE_MOVE_SPEED: float = 11.5
const DOWNHILL_MAX_BOOST: float = 3.6
const UPHILL_MAX_PENALTY: float = 1.4
const ACCEL_GROUND: float = 64.0
const DECEL_GROUND: float = 52.0
const ACCEL_AIR: float = 34.0
const DECEL_AIR: float = 5.5
const HIGH_SPEED_AIR_DRAG: float = 1.6
const TURN_SPEED: float = 16.0
const BANK_STRENGTH: float = 0.24

const SLIDE_BURST_MULT: float = 1.18
const SLIDE_TAP_DURATION: float = 0.42
const SLIDE_MIN_SPEED: float = 3.5
const SLIDE_SLOPE_ACCEL: float = 44.0
const SLIDE_FLAT_DECEL: float = 5.6
const SLIDE_MAX_SPEED: float = 24.5
const SLIDE_STEER_RATE: float = 5.2

const GRAVITY: float = -28.0
const JUMP_IMPULSE: float = 11.5
const SLIDE_JUMP_BOOST: float = 1.06
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER_TIME: float = 0.12
const GROUND_SNAP_TOLERANCE: float = 0.35
const PLAYER_RADIUS: float = 1.15

const CAM_DEFAULT_YAW: float = 0.0
const CAM_DEFAULT_PITCH_DEG: float = 26.0
const CAM_MIN_PITCH_DEG: float = -14.0
const CAM_MAX_PITCH_DEG: float = 42.0
const CAM_DISTANCE: float = 10.0
const CAM_MIN_DISTANCE: float = 3.2
const CAM_PIVOT_HEIGHT: float = 1.85
const CAM_TERRAIN_CLEARANCE: float = 1.0
const CAM_DIST_RECOVER_SPEED: float = 10.0
const CAM_FOV: float = 70.0
const CAM_FAR: float = 320.0
const AUTO_TURN_COOLDOWN: float = 0.45
const AUTO_TURN_RATE: float = 1.0

const BASE_MAX_HP: float = 100.0
const INVULN_DURATION: float = 0.45
const HIT_FLASH_DURATION: float = 0.16
const HERO_MODEL_PATH: String = "res://assets/kaykit/Barbarian.glb"
const HERO_MODEL_SCALE: float = 0.85
const HERO_HIDDEN_MESHES: Array[String] = ["1H_Axe_Offhand", "2H_Axe", "Mug"]
const BODY_FLASH_COLOR := Color(1.0, 0.22, 0.22)
const BODY_FLASH_EMISSION := Color(0.95, 0.10, 0.08)

var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
var invuln_timer: float = 0.0
var move_speed_mult: float = 1.0
var pickup_radius: float = UpgradeConfig.BASE_PICKUP_RADIUS

var cam_yaw: float = CAM_DEFAULT_YAW
var cam_pitch: float = deg_to_rad(CAM_DEFAULT_PITCH_DEG)
var cam_distance: float = CAM_DISTANCE
var manual_look_cooldown: float = 0.0

var _move_input: Vector2 = Vector2.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _grounded: bool = true
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _slide_held: bool = false
var _slide_tap_timer: float = 0.0
var _is_sliding: bool = false
var _slide_dir: Vector3 = Vector3.FORWARD

var _facing_yaw: float = 0.0
var _bank_angle: float = 0.0
var _squash_scale: Vector3 = Vector3.ONE
var _visual_offset_y: float = 0.0
var _hit_flash_timer: float = 0.0
var _current_anim: String = ""

var _cam_current_dist: float = CAM_DISTANCE
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.0
var _shake_rng := RandomNumberGenerator.new()

var _visual_root: Node3D
var _hero_instance: Node3D
var _anim_player: AnimationPlayer
var _hero_mat: StandardMaterial3D
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _camera: Camera3D


func _ready() -> void:
	_shake_rng.seed = 77193
	_build_visuals()
	_build_shadow()
	_build_camera()

	var start_y: float = TerrainMath.get_height(global_position.x, global_position.z)
	global_position = Vector3(global_position.x, start_y, global_position.z)
	_grounded = true
	_coyote_timer = COYOTE_TIME
	reset_camera()
	_update_shadow()
	hp_changed.emit(hp, max_hp)


func set_move_input(direction: Vector2) -> void:
	_move_input = direction.limit_length(1.0)


func trigger_jump() -> void:
	_jump_buffer_timer = JUMP_BUFFER_TIME


func set_slide_held(held: bool) -> void:
	if held and not _slide_held:
		_slide_tap_timer = SLIDE_TAP_DURATION
		# Capture current momentum or camera-forward direction on slide initiation.
		var horiz := Vector3(_velocity.x, 0.0, _velocity.z)
		if horiz.length() > 0.8:
			_slide_dir = horiz.normalized()
		else:
			var wish: Vector3 = _get_camera_relative_move()
			if wish.length_squared() > 0.001:
				_slide_dir = wish.normalized()
			else:
				_slide_dir = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		if _grounded:
			var boost_speed: float = maxf(horiz.length(), BASE_MOVE_SPEED * move_speed_mult * SLIDE_BURST_MULT)
			_velocity.x = _slide_dir.x * boost_speed
			_velocity.z = _slide_dir.z * boost_speed
	_slide_held = held


func add_look_delta(delta_yaw: float, delta_pitch: float) -> void:
	if absf(delta_yaw) > 0.00001 or absf(delta_pitch) > 0.00001:
		manual_look_cooldown = AUTO_TURN_COOLDOWN
	cam_yaw = wrapf(cam_yaw + delta_yaw, -PI, PI)
	cam_pitch = clampf(
		cam_pitch + delta_pitch,
		deg_to_rad(CAM_MIN_PITCH_DEG),
		deg_to_rad(CAM_MAX_PITCH_DEG)
	)
	_apply_camera_transform(0.0)


func is_sliding() -> bool:
	return _is_sliding


func get_horizontal_speed() -> float:
	return Vector2(_velocity.x, _velocity.z).length()


func get_camera_relative_direction(stick_input: Vector2) -> Vector3:
	var cam_fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var cam_right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	return cam_right * stick_input.x + cam_fwd * (-stick_input.y)


func _get_camera_relative_move() -> Vector3:
	return get_camera_relative_direction(_move_input)


func get_camera() -> Camera3D:
	return _camera


func apply_max_hp_bonus(bonus: float) -> void:
	if bonus <= 0.0:
		return
	max_hp += bonus
	hp = minf(hp + bonus, max_hp)
	hp_changed.emit(hp, max_hp)


func add_screen_shake(intensity: float, duration: float = 0.14) -> void:
	if duration <= 0.0 or intensity <= 0.0:
		return
	if intensity >= _shake_intensity * (_shake_timer / maxf(_shake_duration, 0.001)):
		_shake_intensity = intensity
		_shake_duration = duration
		_shake_timer = duration


func take_damage(amount: float) -> bool:
	if hp <= 0.0 or invuln_timer > 0.0 or amount <= 0.0:
		return false
	hp = maxf(hp - amount, 0.0)
	invuln_timer = INVULN_DURATION
	_hit_flash_timer = HIT_FLASH_DURATION
	_apply_hit_flash(1.0)
	add_screen_shake(0.32, 0.16)
	hp_changed.emit(hp, max_hp)
	damaged.emit(amount)
	if hp <= 0.0:
		died.emit()
	return true


func reset_player() -> void:
	var start_y: float = TerrainMath.get_height(0.0, 0.0)
	global_position = Vector3(0.0, start_y, 0.0)
	_move_input = Vector2.ZERO
	_velocity = Vector3.ZERO
	_grounded = true
	_coyote_timer = COYOTE_TIME
	_jump_buffer_timer = 0.0
	_slide_held = false
	_slide_tap_timer = 0.0
	_is_sliding = false
	_slide_dir = Vector3.FORWARD
	_facing_yaw = 0.0
	_bank_angle = 0.0
	_squash_scale = Vector3.ONE
	_visual_offset_y = 0.0
	move_speed_mult = 1.0
	pickup_radius = UpgradeConfig.BASE_PICKUP_RADIUS
	max_hp = BASE_MAX_HP
	hp = BASE_MAX_HP
	invuln_timer = 0.0
	_hit_flash_timer = 0.0
	_shake_intensity = 0.0
	_shake_timer = 0.0
	_shake_duration = 0.0
	_apply_hit_flash(0.0)
	_current_anim = ""
	_play_anim("Idle", 1.0)
	if _visual_root != null:
		_visual_root.position.y = 0.0
		_visual_root.rotation = Vector3.ZERO
		_visual_root.scale = Vector3.ONE
	reset_camera()
	_update_shadow()
	hp_changed.emit(hp, max_hp)


func reset_camera() -> void:
	cam_yaw = CAM_DEFAULT_YAW
	cam_pitch = deg_to_rad(CAM_DEFAULT_PITCH_DEG)
	cam_distance = CAM_DISTANCE
	_cam_current_dist = CAM_DISTANCE
	manual_look_cooldown = 0.0
	if _camera == null:
		return
	_apply_camera_transform(0.0)


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var hero_scene: PackedScene = load(HERO_MODEL_PATH)
	if hero_scene != null:
		var inst: Node = hero_scene.instantiate()
		if inst is Node3D:
			_hero_instance = inst
			_hero_instance.name = "KayKitHero"
			# KayKit Barbarian faces +Z; rotate 180° so front aligns with -Z facing yaw.
			_hero_instance.rotation.y = PI
			_hero_instance.scale = Vector3.ONE * HERO_MODEL_SCALE
			_hero_instance.position = Vector3.ZERO
			_visual_root.add_child(_hero_instance)

			var meshes: Array[Node] = _hero_instance.find_children("*", "MeshInstance3D", true, false)
			for node: Node in meshes:
				var mi: MeshInstance3D = node
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if HERO_HIDDEN_MESHES.has(mi.name):
					mi.visible = false
					continue
				if _hero_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
					var base_mat: Material = mi.mesh.surface_get_material(0)
					if base_mat is StandardMaterial3D:
						_hero_mat = (base_mat as StandardMaterial3D).duplicate()
						_hero_mat.roughness = 0.92
						_hero_mat.metallic = 0.0
						_hero_mat.albedo_color = Color.WHITE
						_hero_mat.emission_enabled = false
				if _hero_mat != null:
					mi.material_override = _hero_mat

			var anim_nodes: Array[Node] = _hero_instance.find_children("*", "AnimationPlayer", true, false)
			if not anim_nodes.is_empty():
				_anim_player = anim_nodes[0]
				for loop_name: String in ["Idle", "Running_A", "Jump_Idle"]:
					if _anim_player.has_animation(loop_name):
						var anim: Animation = _anim_player.get_animation(loop_name)
						anim.loop_mode = Animation.LOOP_LINEAR
				_play_anim("Idle", 1.0)
	else:
		push_error("Failed to load hero model: " + HERO_MODEL_PATH)


func _apply_hit_flash(amount: float) -> void:
	if _hero_mat == null:
		return
	var t: float = clampf(amount, 0.0, 1.0)
	_hero_mat.albedo_color = Color.WHITE.lerp(BODY_FLASH_COLOR, t)
	if t > 0.001:
		_hero_mat.emission_enabled = true
		_hero_mat.emission = BODY_FLASH_EMISSION
		_hero_mat.emission_energy_multiplier = t * 1.15
	else:
		_hero_mat.emission_enabled = false
		_hero_mat.emission_energy_multiplier = 0.0


func _play_anim(anim_name: String, speed_scale: float = 1.0, blend: float = 0.12) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	_anim_player.speed_scale = speed_scale
	if _current_anim != anim_name or not _anim_player.is_playing():
		_current_anim = anim_name
		_anim_player.play(anim_name, blend)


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
	_camera.fov = CAM_FOV
	_camera.near = 0.25
	_camera.far = CAM_FAR
	_camera.top_level = true
	_camera.current = true
	add_child(_camera)


func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)

	if invuln_timer > 0.0:
		invuln_timer = maxf(invuln_timer - dt, 0.0)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(_hit_flash_timer - dt, 0.0)
		_apply_hit_flash(_hit_flash_timer / HIT_FLASH_DURATION)

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - dt, 0.0)

	if _slide_tap_timer > 0.0:
		_slide_tap_timer = maxf(_slide_tap_timer - dt, 0.0)

	if _grounded:
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(_coyote_timer - dt, 0.0)

	if manual_look_cooldown > 0.0:
		manual_look_cooldown = maxf(manual_look_cooldown - dt, 0.0)

	var input_len: float = _move_input.length()
	# Gentle smart auto-turn follows left-thumb steering when not actively swiping to free-look.
	if manual_look_cooldown <= 0.0 and absf(_move_input.x) > 0.25 and input_len > 0.35:
		cam_yaw = wrapf(cam_yaw - AUTO_TURN_RATE * _move_input.x * dt, -PI, PI)

	var move_dir: Vector3 = _get_camera_relative_move()
	if input_len > 0.001:
		move_dir = move_dir / input_len
	else:
		move_dir = Vector3.ZERO

	var normal: Vector3 = TerrainMath.get_normal(global_position.x, global_position.z)
	var down_slope := Vector3(normal.x, 0.0, normal.z)
	var effective_base_speed: float = BASE_MOVE_SPEED * move_speed_mult
	var horiz_vel := Vector3(_velocity.x, 0.0, _velocity.z)
	var horiz_speed: float = horiz_vel.length()

	var wants_slide: bool = _slide_held or _slide_tap_timer > 0.0
	var can_slide: bool = _grounded and wants_slide and (horiz_speed > SLIDE_MIN_SPEED or input_len > 0.05 or down_slope.length() > 0.08)
	_is_sliding = can_slide

	if _is_sliding:
		# Maintain heading while letting the player carve smoothly with stick/WASD.
		if horiz_speed > 0.8:
			_slide_dir = horiz_vel / horiz_speed
		if input_len > 0.05:
			_slide_dir = _slide_dir.lerp(move_dir, 1.0 - exp(-SLIDE_STEER_RATE * dt)).normalized()
			horiz_vel = _slide_dir * horiz_speed

		var slope_align: float = down_slope.dot(_slide_dir)
		if slope_align > 0.02:
			# Dramatic downhill speed boost proportional to slope steepness.
			horiz_vel += _slide_dir * (slope_align * SLIDE_SLOPE_ACCEL * dt)
		elif slope_align < -0.04:
			# Gentle braking when sliding uphill.
			horiz_vel = horiz_vel.move_toward(Vector3.ZERO, (SLIDE_FLAT_DECEL - slope_align * 18.0) * dt)
		else:
			# Low flat-ground slide friction keeps slide-hopping snappy.
			horiz_vel = horiz_vel.move_toward(Vector3.ZERO, SLIDE_FLAT_DECEL * dt)

		var max_slide: float = SLIDE_MAX_SPEED * move_speed_mult
		if horiz_vel.length() > max_slide:
			horiz_vel = horiz_vel.normalized() * max_slide
	else:
		var target_speed: float = effective_base_speed * input_len
		if input_len > 0.05:
			var slope_align: float = down_slope.dot(move_dir)
			if slope_align > 0.0:
				target_speed += minf(slope_align * 12.0, DOWNHILL_MAX_BOOST) * input_len
			else:
				target_speed = maxf(target_speed + maxf(slope_align * 5.0, -UPHILL_MAX_PENALTY) * input_len, 4.0 * input_len)

		var target_horiz: Vector3 = move_dir * target_speed
		if _grounded:
			var accel_g: float = ACCEL_GROUND if input_len > 0.05 else DECEL_GROUND
			horiz_vel = horiz_vel.move_toward(target_horiz, accel_g * dt)
		else:
			# Preserve slide-jump momentum in the air while keeping camera-relative steering crisp!
			if input_len > 0.05:
				if horiz_speed > effective_base_speed + 0.5:
					var steered_dir: Vector3 = horiz_vel.normalized().lerp(move_dir, 1.0 - exp(-4.8 * dt)).normalized()
					var new_spd: float = move_toward(horiz_speed, maxf(target_speed, effective_base_speed), HIGH_SPEED_AIR_DRAG * dt)
					horiz_vel = steered_dir * new_spd
				else:
					horiz_vel = horiz_vel.move_toward(target_horiz, ACCEL_AIR * dt)
			else:
				var air_drag: float = HIGH_SPEED_AIR_DRAG if horiz_speed > effective_base_speed else DECEL_AIR
				horiz_vel = horiz_vel.move_toward(Vector3.ZERO, air_drag * dt)

	_velocity.x = horiz_vel.x
	_velocity.z = horiz_vel.z

	# Consume jump buffer if grounded or inside coyote window (jumping out of a slide preserves & boosts speed!).
	var was_grounded: bool = _grounded
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		var was_sliding: bool = _is_sliding
		_velocity.y = JUMP_IMPULSE * (SLIDE_JUMP_BOOST if was_sliding else 1.0)
		if was_sliding and horiz_vel.length() > effective_base_speed * 0.9:
			var bonus_spd: float = minf(horiz_vel.length() * 1.08, SLIDE_MAX_SPEED * move_speed_mult)
			var dir_xz: Vector3 = horiz_vel.normalized()
			_velocity.x = dir_xz.x * bonus_spd
			_velocity.z = dir_xz.z * bonus_spd
			horiz_vel = Vector3(_velocity.x, 0.0, _velocity.z)
		_grounded = false
		_is_sliding = false
		_slide_tap_timer = 0.0
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		_squash_scale = Vector3(0.82, 1.26, 0.82)

	# Gravity and analytical position integration.
	if not _grounded:
		_velocity.y += GRAVITY * dt

	var next_pos: Vector3 = global_position + _velocity * dt

	# Blocky vertical cliff wall collision & smooth axis-separated wall sliding.
	# Players sprint freely up/down ramps, drop off cliff edges, and jump onto ledges clearing target_h - 0.35.
	var max_step_up: float = 0.85 if _grounded else 0.35
	var resolved_xz: Vector2 = TerrainMath.resolve_horizontal_move(
		global_position.x,
		global_position.z,
		next_pos.x,
		next_pos.z,
		global_position.y,
		PLAYER_RADIUS,
		max_step_up
	)
	if dt > 0.0001:
		if absf(resolved_xz.x - next_pos.x) > 0.002:
			_velocity.x = (resolved_xz.x - global_position.x) / dt
		if absf(resolved_xz.y - next_pos.z) > 0.002:
			_velocity.z = (resolved_xz.y - global_position.z) / dt
	next_pos.x = resolved_xz.x
	next_pos.z = resolved_xz.y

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

	horiz_vel = Vector3(_velocity.x, 0.0, _velocity.z)
	var ground_y: float = TerrainMath.get_height(next_pos.x, next_pos.z)
	var did_land: bool = false
	var land_impact_speed: float = 0.0

	if next_pos.y <= ground_y:
		var impact_speed: float = -_velocity.y
		next_pos.y = ground_y
		_velocity.y = 0.0
		_grounded = true
		if not was_grounded:
			did_land = true
			land_impact_speed = maxf(impact_speed, 0.0)
			if impact_speed > 2.5:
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
	_apply_camera_transform(dt)

	if did_land and land_impact_speed > 1.5:
		landed.emit(land_impact_speed)


func _update_visuals(dt: float, horiz_vel: Vector3) -> void:
	var speed: float = horiz_vel.length()
	var turn_delta: float = 0.0
	if speed > 0.35:
		var target_yaw: float = atan2(-horiz_vel.x, -horiz_vel.z)
		turn_delta = angle_difference(_facing_yaw, target_yaw)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, 1.0 - exp(-TURN_SPEED * dt))

	_visual_root.rotation.y = _facing_yaw

	# Spring squash-and-stretch smoothly back toward neutral.
	var spring_alpha: float = 1.0 - exp(-14.0 * dt)
	_squash_scale = _squash_scale.lerp(Vector3.ONE, spring_alpha)

	var lean_x: float = 0.0
	var target_offset_y: float = 0.0
	var target_scale: Vector3 = _squash_scale
	var target_bank: float = clampf(turn_delta * BANK_STRENGTH, -0.22, 0.22) * clampf(speed / BASE_MOVE_SPEED, 0.0, 1.0)

	if _is_sliding:
		# Crouched backward-leaning Megabonk-style downhill slide posture.
		_play_anim("Jump_Idle", 0.6, 0.08)
		lean_x = 0.58
		target_offset_y = -0.34
		target_scale = Vector3(_squash_scale.x * 1.06, _squash_scale.y * 0.78, _squash_scale.z * 1.10)
		target_bank *= 1.4
	elif not _grounded:
		_play_anim("Jump_Idle", 1.0, 0.10)
		lean_x = -clampf(speed / BASE_MOVE_SPEED, 0.0, 1.2) * 0.10
	elif speed > 0.6:
		var anim_spd: float = clampf((speed / BASE_MOVE_SPEED) * 1.15, 0.85, 1.95)
		_play_anim("Running_A", anim_spd, 0.12)
		lean_x = -clampf(speed / BASE_MOVE_SPEED, 0.0, 1.3) * 0.09
	else:
		_play_anim("Idle", 1.0, 0.14)

	_visual_offset_y = lerpf(_visual_offset_y, target_offset_y, 1.0 - exp(-16.0 * dt))
	_bank_angle = lerp_angle(_bank_angle, target_bank, 1.0 - exp(-12.0 * dt))

	_visual_root.position.y = _visual_offset_y
	_visual_root.scale = _visual_root.scale.lerp(target_scale, 1.0 - exp(-18.0 * dt))
	_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, lean_x, 1.0 - exp(-14.0 * dt))
	_visual_root.rotation.z = _bank_angle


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


func _apply_camera_transform(dt: float) -> void:
	if _camera == null:
		return

	var pivot: Vector3 = global_position + Vector3(0.0, CAM_PIVOT_HEIGHT, 0.0)
	var cos_p: float = cos(cam_pitch)
	var sin_p: float = sin(cam_pitch)
	var back_dir := Vector3(sin(cam_yaw) * cos_p, sin_p, cos(cam_yaw) * cos_p)

	# Check terrain clearance along the orbit arm so sheer cliff walls never block the view.
	var safe_dist: float = cam_distance
	for frac: float in [0.25, 0.42, 0.58, 0.74, 0.88, 1.0]:
		var probe_d: float = cam_distance * frac
		var probe: Vector3 = pivot + back_dir * probe_d
		var min_y: float = TerrainMath.get_height(probe.x, probe.z) + CAM_TERRAIN_CLEARANCE
		if probe.y < min_y:
			safe_dist = minf(safe_dist, maxf(CAM_MIN_DISTANCE, probe_d * 0.82))

	if dt > 0.0:
		if safe_dist < _cam_current_dist:
			_cam_current_dist = safe_dist
		else:
			_cam_current_dist = lerpf(_cam_current_dist, safe_dist, 1.0 - exp(-CAM_DIST_RECOVER_SPEED * dt))
	else:
		_cam_current_dist = safe_dist

	var shake_offset := Vector3.ZERO
	if dt > 0.0 and _shake_timer > 0.0:
		_shake_timer = maxf(_shake_timer - dt, 0.0)
		var decay: float = _shake_timer / maxf(_shake_duration, 0.001)
		var amp: float = _shake_intensity * decay * decay
		shake_offset = Vector3(
			_shake_rng.randf_range(-amp, amp),
			_shake_rng.randf_range(-amp * 0.7, amp * 0.7),
			_shake_rng.randf_range(-amp, amp)
		)

	# Rigidly locked pivot sync in X/Z/Y -> zero trailing latency behind the Barbarian.
	var cam_pos: Vector3 = pivot + back_dir * _cam_current_dist + shake_offset
	var min_cam_y: float = TerrainMath.get_height(cam_pos.x, cam_pos.z) + CAM_TERRAIN_CLEARANCE
	if cam_pos.y < min_cam_y:
		cam_pos.y = min_cam_y

	_camera.global_position = cam_pos
	var look_target: Vector3 = pivot + Vector3(shake_offset.x * 0.30, shake_offset.y * 0.25, shake_offset.z * 0.30)
	_camera.look_at(look_target, Vector3.UP)
