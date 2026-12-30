class_name PlayerController
extends Node3D

signal hp_changed(current_hp: float, max_hp: float)
signal damaged(amount: float)
signal died()
signal landed(impact_speed: float)
signal jumped(world_pos: Vector3, is_double_jump: bool)
signal mantled(world_pos: Vector3)
signal slide_puff_requested(world_pos: Vector3, move_dir: Vector3)
signal run_puff_requested(world_pos: Vector3, move_dir: Vector3)
signal speed_streak_requested(world_pos: Vector3, move_dir: Vector3, speed_ratio: float)
signal bhop_dust_requested(world_pos: Vector3, move_dir: Vector3, speed_ratio: float)
signal sticky_slide_disarmed()
signal shield_changed(current_shield: float, max_shield: float)
signal shield_broken()
signal overheal_changed(current_overheal: float, max_overheal: float)
signal player_evaded()
signal player_thorns_triggered(damage: float)
signal wax_rail_triggered(duration_sec: float)
signal flex_block_triggered(pos: Vector3)

const BASE_MOVE_SPEED: float = 10.5
const DOWNHILL_MAX_BOOST: float = 2.9
const UPHILL_MAX_PENALTY: float = 1.4
const UPHILL_RAMP_ASSIST_MULT: float = 1.08
const ACCEL_GROUND: float = 58.0
const DECEL_GROUND: float = 46.0
const OVER_SPEED_GROUND_DECEL: float = 12.0
const UPHILL_OVER_SPEED_DECEL: float = 4.2
const REVERSE_BRAKE_EXP: float = 8.5
const REVERSE_BRAKE_DECEL: float = 34.0
const AIR_REVERSE_BRAKE_EXP: float = 2.0
const AIR_REVERSE_BRAKE_DECEL: float = 18.0
const WALKABLE_SLOPE_COS: float = 0.819152
const ACCEL_AIR: float = 32.0
const AIR_STRAFE_TURN_RATE: float = 3.8
const MOMENTUM_SOFT_CAP_MULT: float = 2.60
const MOMENTUM_HARD_CAP_MULT: float = 2.72
const OVER_CAP_AIR_DRAG: float = 3.2
const TURN_SPEED: float = 16.0
const MAX_SPRINT_LEAN_DEG: float = 10.0
const MAX_BANK_DEG: float = 12.0
const BANK_STRENGTH: float = 0.26

const SLIDE_BURST_MULT: float = 1.24
const SLIDE_BURST_COOLDOWN: float = 0.30
const SLIDE_TAP_DURATION: float = 0.44
const SLIDE_MIN_SPEED: float = 3.2
const STICKY_SLIDE_DISARM_SPEED: float = 9.0
const SLIDE_KICK_PROTECT_TIME: float = 0.16
const SLIDE_JUMP_OVERLAP_TIME: float = 0.10
const SLIDE_GRAVITY_SCALE: float = 1.65
const SLIDE_FLAT_DECEL: float = 0.90
const SLIDE_FLAT_OVER_DRAG: float = 0.10
const SLIDE_DOWNHILL_DECEL: float = 0.85
const SLIDE_STEER_RATE: float = 2.8
const SLIDE_PUFF_INTERVAL: float = 0.068
const RUN_PUFF_INTERVAL: float = 0.165
const SPEED_VFX_THRESHOLD_MULT: float = 1.35
const SPEED_STREAK_INTERVAL_BASE: float = 0.062
const SPEED_STREAK_INTERVAL_MIN: float = 0.024
const SLIDE_OFFSET_Y: float = 0.34
# Raw Mixamo Slide leans back ~43 deg; tilt forward -24 deg so upper torso stays ~16 deg upright above grass.
const SLIDE_BACK_LEAN_DEG: float = -24.0

const GRAVITY: float = -28.0
const MAX_FALL_SPEED: float = 30.0
const JUMP_IMPULSE: float = 11.5
const DOUBLE_JUMP_IMPULSE: float = 10.8
const DOUBLE_JUMP_SPEED_KICK: float = 1.5
const MAX_JUMPS: int = 2
const SLIDE_JUMP_BOOST: float = 1.06
const BHOP_BOOST_MULT: float = 1.078
const BHOP_GRACE_TIME: float = 0.11
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER_TIME: float = 0.14
const GROUND_SNAP_TOLERANCE: float = 0.55
const FLOOR_MAX_ANGLE_DEG: float = 36.0
const AIR_ANIM_HYSTERESIS_TIME: float = 0.14
const AIR_ANIM_MIN_HEIGHT: float = 0.45
const LAND_VFX_MIN_AIR_TIME: float = 0.25
const PLAYER_RADIUS: float = 1.32
const LEDGE_MANTLE_HEIGHT: float = 1.35
const LEDGE_MANTLE_COOLDOWN: float = 0.16
const CEILING_GUARD_RAY_TOP: float = 20.0
const CEILING_GUARD_RAY_PAD: float = 0.10
const CEILING_GUARD_PENETRATION_THRESHOLD: float = 0.40
const CEILING_GUARD_EJECT_OFFSET: float = 0.05

const STOP_MOTION_FPS: float = 12.0
const STOP_MOTION_STEP: float = 1.0 / STOP_MOTION_FPS
const LAND_ANIM_DURATION: float = 0.26
const HIT_ANIM_DURATION: float = 0.28
const ATTACK_ANIM_MAX_DURATION: float = 0.42

const CAM_DEFAULT_YAW: float = 0.0
# Positive cam_pitch = camera elevated behind/above pivot, so 19 deg -> looking down at -19 deg through canopy.
const CAM_DEFAULT_PITCH_DEG: float = 19.0
const CAM_MIN_PITCH_DEG: float = -15.0
const CAM_MAX_PITCH_DEG: float = 42.0
const CAM_PITCH_BIAS_MAX_DEG: float = 5.0
const CAM_PITCH_BIAS_LERP_SPEED: float = 5.5
const CAM_DISTANCE: float = 6.1
const CAM_BOOST_DISTANCE: float = 7.6
const CAM_MIN_DISTANCE: float = 2.4
const CAM_PIVOT_HEIGHT: float = 2.00
const CAM_SHOULDER_OFFSET_X: float = 0.48
const CAM_SPRING_RADIUS: float = 0.36
const CAM_SPRING_MARGIN: float = 0.30
const CAM_TERRAIN_CLEARANCE: float = 1.20
const CAM_PLAYER_MIN_Y_OFFSET: float = 0.85
const CAM_ROLL_NORMAL_DEG: float = 2.5
const CAM_ROLL_MAX_DEG: float = 5.5
const CAM_ROLL_LERP_SPEED: float = 10.5
const CAM_LAG_XZ_SPEED: float = 11.5
const CAM_LAG_Y_SPEED: float = 16.0
const CAM_MAX_LAG_XZ: float = 0.85
const CAM_MAX_LAG_Y: float = 0.65
const CAM_FOV: float = 75.0
const CAM_BOOST_FOV: float = 90.0
const CAM_FOV_LERP_SPEED: float = 8.5
const CAM_FAR: float = 420.0
const AUTO_TURN_COOLDOWN: float = 0.45
const AUTO_TURN_RATE: float = 1.0

const BASE_MAX_HP: float = 100.0
const INVULN_DURATION: float = 0.30
const BASE_MAX_SHIELD: float = 15.0
const SHIELD_RECHARGE_DELAY: float = 4.0
const SHIELD_RECHARGE_FRAC: float = 0.30
const BASE_HP_REGEN_PER_MIN: float = 24.0
const BASE_PLAYER_DAMAGE: float = 8.0
const HIT_FLASH_DURATION: float = 0.16
const HERO_MODEL_PATH: String = "res://assets/models/gladius.glb"
const HERO_RIM_SHADER_PATH: String = "res://scripts/shaders/hero_rim.gdshader"
# Gladius raw height is ~0.967944m -> scale Y = 2.195 gives ~2.125m tall knight (-2.5% vs 2.18m).
# Trim horizontal X/Z width by ~10% relative to Y for a lean, athletic Megabonk silhouette.
const HERO_TARGET_HEIGHT: float = 2.125
const HERO_HEIGHT_SCALE: float = 2.195
const HERO_WIDTH_RATIO: float = 0.90
const HERO_FLOOR_OFFSET_Y: float = 0.015
const HERO_ALBEDO_PIVOT: float = 0.22
const HERO_ALBEDO_CONTRAST: float = 1.32
const HERO_ALBEDO_LIFT: float = 0.18
const SHADOW_RADIUS: float = 0.92
const SHADOW_HOVER_Y: float = 0.04

var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
var max_shield: float = BASE_MAX_SHIELD
var shield: float = BASE_MAX_SHIELD
var shield_recharge_delay: float = SHIELD_RECHARGE_DELAY
var _shield_delay_timer: float = 0.0
var hp_regen_per_min: float = BASE_HP_REGEN_PER_MIN
var _hp_regen_accum: float = 0.0
var raw_armor: float = 0.0
var raw_evasion: float = 0.0
var overheal: float = 0.0
var overheal_max: float = 0.0
var thorns_damage: float = 0.0
var extra_jumps: int = 0
var jump_height_mult: float = 1.0
var _hp_loss_buckets: PackedFloat32Array = PackedFloat32Array()
var _hp_loss_bucket_idx: int = 0
var _hp_loss_bucket_timer: float = 0.0
var _hp_loss_total: float = 0.0
var _feathers_jump_speed_boost: float = 0.0
var _last_tracked_pos: Vector3 = Vector3.ZERO
var _has_tracked_pos: bool = false
var _moved_dist_window: float = 0.0
var _healed_window: float = 0.0
var _was_slide_jumping_from_ramp: bool = false
var level: int = 1
var player_base_damage: float = BASE_PLAYER_DAMAGE + 1.0
var _evasion_rng := RandomNumberGenerator.new()
var max_jumps: int = MAX_JUMPS
var invuln_timer: float = 0.0
var move_speed_mult: float = 1.0
var jump_power_mult: float = 1.0
var pickup_radius: float = UpgradeConfig.BASE_PICKUP_RADIUS

var cam_yaw: float = CAM_DEFAULT_YAW
var cam_pitch: float = deg_to_rad(CAM_DEFAULT_PITCH_DEG)
var cam_distance: float = CAM_DISTANCE
var manual_look_cooldown: float = 0.0

var _move_input: Vector2 = Vector2.ZERO
var _horiz_vel: Vector2 = Vector2.ZERO
var _velocity: Vector3 = Vector3.ZERO
var floor_max_angle: float = deg_to_rad(FLOOR_MAX_ANGLE_DEG)
var floor_snap_length: float = GROUND_SNAP_TOLERANCE
var _grounded: bool = true
var _air_time: float = 0.0
var _just_jumped: bool = false
var _last_air_time_on_land: float = 0.0
var _jumps_remaining: int = MAX_JUMPS
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_held: bool = false
var _auto_bhop_enabled: bool = true
var _sticky_slide_enabled: bool = true
var _slide_sticky_armed: bool = false
var _slide_exit_grace_timer: float = 0.0
var _slide_kick_active_timer: float = 0.0
var _bhop_grace_timer: float = 0.0
var _bhop_chain_count: int = 0
var _mantle_cooldown: float = 0.0
var _is_mantling: bool = false
var _slide_held: bool = false
var _slide_tap_timer: float = 0.0
var _slide_burst_cooldown: float = 0.0
var _is_sliding: bool = false
var _slide_dir: Vector3 = Vector3.FORWARD
var _slide_puff_timer: float = 0.0
var _run_puff_timer: float = 0.0
var _speed_streak_timer: float = 0.0

var _facing_yaw: float = 0.0
var _bank_angle: float = 0.0
var _squash_scale: Vector3 = Vector3.ONE
var _visual_offset_y: float = 0.0
var _hit_flash_timer: float = 0.0
var _current_anim: String = ""
var _anim_accum: float = 0.0
var _anim_step_count: int = 0
var _anim_clip_pos: float = 0.0
var _anim_map: Dictionary = {}
var _right_hand_bone_name: String = ""
var _attack_anim_timer: float = 0.0
var _hit_anim_timer: float = 0.0
var _land_anim_timer: float = 0.0
var _is_dead: bool = false

var _cam_current_dist: float = CAM_DISTANCE
var _cam_current_y_lift: float = 0.0
var _cam_current_fov: float = CAM_FOV
var _cam_current_roll: float = 0.0
var _cam_pitch_bias: float = 0.0
var _cam_prev_yaw: float = CAM_DEFAULT_YAW
var _cam_yaw_rate: float = 0.0
var _cam_look_target: Vector3 = Vector3.ZERO
var _cam_look_target_init: bool = false
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.0
var _shake_rng := RandomNumberGenerator.new()

var _visual_root: Node3D
var _hero_instance: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _hero_mat: ShaderMaterial
var _sword_attachment: BoneAttachment3D
var _sword_mesh: MeshInstance3D
var _sword_mat: ShaderMaterial
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _cam_pivot: Node3D
var _spring_arm: SpringArm3D
var _cam_mount: Node3D
var _camera: Camera3D


const CAM_RIG_MIN_PITCH_DEG: float = -58.0
const CAM_RIG_MAX_PITCH_DEG: float = 72.0
const CLOSE_FADE_START: float = 0.75
const CLOSE_FADE_HIDE: float = 0.45

var _cam_rig: VerticalCameraRig = null
var _cam_juice: CameraJuice = null
var _gladius_meshes: Array[GeometryInstance3D] = []
var _gladius_meshes_collected: bool = false
var _prev_gladius_transp: float = -1.0
var _prev_gladius_vis: bool = true


func _ready() -> void:
	_shake_rng.seed = 77193
	_evasion_rng.seed = 88231
	_build_visuals()
	_build_shadow()
	_build_camera()

	var start_y: float = TerrainMath.get_height(global_position.x, global_position.z)
	global_position = Vector3(global_position.x, start_y, global_position.z)
	reset_physics_interpolation()
	_grounded = true
	_jumps_remaining = max_jumps
	_coyote_timer = COYOTE_TIME
	reset_camera()
	_update_shadow()
	hp_changed.emit(hp, max_hp)
	shield_changed.emit(shield, max_shield)


func set_move_input(direction: Vector2) -> void:
	_move_input = direction.limit_length(1.0)


func trigger_jump() -> void:
	_jump_buffer_timer = JUMP_BUFFER_TIME


func set_jump_held(held: bool) -> void:
	_jump_held = held


func set_auto_bhop_enabled(enabled: bool) -> void:
	_auto_bhop_enabled = enabled


func set_sticky_slide_enabled(enabled: bool) -> void:
	_sticky_slide_enabled = enabled
	if not enabled and _slide_sticky_armed:
		_slide_sticky_armed = false
		sticky_slide_disarmed.emit()


func set_slide_held(held: bool) -> void:
	if held and not _slide_held:
		_slide_tap_timer = SLIDE_TAP_DURATION
		if _sticky_slide_enabled:
			_slide_sticky_armed = true
			_slide_kick_active_timer = SLIDE_KICK_PROTECT_TIME
		# Capture current momentum or camera-forward direction on slide initiation.
		var speed: float = _horiz_vel.length()
		if speed > 0.8:
			_slide_dir = Vector3(_horiz_vel.x / speed, 0.0, _horiz_vel.y / speed)
		else:
			var wish: Vector3 = _get_camera_relative_move()
			if wish.length_squared() > 0.001:
				_slide_dir = wish.normalized()
			else:
				_slide_dir = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		if _grounded and _slide_burst_cooldown <= 0.0:
			var boost_speed: float = maxf(speed, BASE_MOVE_SPEED * move_speed_mult * SLIDE_BURST_MULT)
			_horiz_vel = Vector2(_slide_dir.x, _slide_dir.z) * boost_speed
			_velocity.x = _horiz_vel.x
			_velocity.z = _horiz_vel.y
			_slide_burst_cooldown = SLIDE_BURST_COOLDOWN
			_slide_puff_timer = 0.0
	elif not held:
		if _is_sliding:
			_slide_exit_grace_timer = SLIDE_JUMP_OVERLAP_TIME
		_slide_sticky_armed = false
	_slide_held = held


func add_look_delta(delta_yaw: float, delta_pitch: float) -> void:
	if absf(delta_yaw) > 0.00001 or absf(delta_pitch) > 0.00001:
		manual_look_cooldown = AUTO_TURN_COOLDOWN
	cam_yaw = wrapf(cam_yaw + delta_yaw, -PI, PI)
	cam_pitch = clampf(
		cam_pitch + delta_pitch,
		deg_to_rad(CAM_RIG_MIN_PITCH_DEG),
		deg_to_rad(CAM_RIG_MAX_PITCH_DEG)
	)
	_apply_camera_transform(0.0)


func is_sliding() -> bool:
	return _is_sliding


func is_grounded() -> bool:
	return _grounded


func get_ground_normal() -> Vector3:
	return TerrainMath.get_normal(global_position.x, global_position.z)


func get_bhop_chain_count() -> int:
	return _bhop_chain_count


func get_camera_roll_deg() -> float:
	if _cam_juice != null:
		return _cam_juice.get_roll_deg()
	return rad_to_deg(_cam_current_roll)


func get_jumps_remaining() -> int:
	return _jumps_remaining


func get_facing_direction() -> Vector3:
	return Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))


func get_current_anim_name() -> String:
	return _current_anim


func get_anim_step_count() -> int:
	return _anim_step_count


func get_visual_root() -> Node3D:
	return _visual_root


func get_hero_material() -> ShaderMaterial:
	return _hero_mat


func get_spring_arm() -> SpringArm3D:
	return _spring_arm


func get_camera_rig() -> VerticalCameraRig:
	return _cam_rig


func get_camera_juice() -> CameraJuice:
	return _cam_juice


func get_hero_instance() -> Node3D:
	return _hero_instance


func get_anim_map() -> Dictionary:
	return _anim_map


func get_right_hand_bone_name() -> String:
	return _right_hand_bone_name


func get_sword_attachment() -> BoneAttachment3D:
	return _sword_attachment


func get_chest_position() -> Vector3:
	return global_position + Vector3(0.0, 0.83 if _is_sliding else 1.36, 0.0)


func get_horizontal_speed() -> float:
	return _horiz_vel.length()


func get_velocity_y() -> float:
	return _velocity.y


func get_lateral_speed_rel_look() -> float:
	return _horiz_vel.x * cos(cam_yaw) - _horiz_vel.y * sin(cam_yaw)


func get_camera_relative_direction(stick_input: Vector2) -> Vector3:
	var cam_fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var cam_right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	return cam_right * stick_input.x + cam_fwd * (-stick_input.y)


func _get_camera_relative_move() -> Vector3:
	return get_camera_relative_direction(_move_input)


func get_camera() -> Camera3D:
	if _cam_rig != null:
		return _cam_rig.get_camera()
	return _camera


func get_camera_yaw() -> float:
	return cam_yaw


func trigger_attack() -> void:
	if _is_dead or _is_sliding or not _grounded:
		return
	# Play full-body melee slash when standing or moving lightly so sprinting legs stay lively.
	if get_horizontal_speed() < 3.2 and _anim_map.has("attack"):
		var clip_name: String = str(_anim_map["attack"])
		if _anim_player != null and _anim_player.has_animation(clip_name):
			var clip_len: float = _anim_player.get_animation(clip_name).length
			_attack_anim_timer = clampf(clip_len, 0.24, ATTACK_ANIM_MAX_DURATION)
			_set_anim_clip(clip_name, true)


func apply_max_hp_bonus(bonus: float) -> void:
	if bonus <= 0.0:
		return
	max_hp += bonus
	hp = minf(hp + bonus, max_hp)
	hp_changed.emit(hp, max_hp)


var _flex_enabled: bool = false
var _flex_cooldown_timer: float = 0.0
var _hero_accent_color: Color = Color(1.0, 1.0, 1.0, 1.0)
var _has_hero_accent: bool = false
var _hero_tint_checked: bool = false
var _sword_tint_checked: bool = false
var _hero_tint_uniform: StringName = &""
var _sword_tint_uniform: StringName = &""
var _hero_base_rim: Color = Color(1.0, 1.0, 1.0, 1.0)
var _sword_base_rim: Color = Color(1.0, 1.0, 1.0, 1.0)


func set_flex_enabled(enabled: bool) -> void:
	_flex_enabled = enabled
	if not enabled:
		_flex_cooldown_timer = 0.0


func set_hero_accent(col: Color) -> void:
	_hero_accent_color = col
	_has_hero_accent = true
	_apply_hero_accent()


func _find_tint_uniform(mat: ShaderMaterial) -> StringName:
	if mat == null or mat.shader == null:
		return &""
	var candidates: Array[StringName] = [&"rim_color", &"accent_color", &"tint_color", &"hero_tint", &"tint"]
	var uniforms: Array = mat.shader.get_shader_uniform_list()
	for u_var: Variant in uniforms:
		var u: Dictionary = u_var
		var uname: StringName = StringName(str(u.get("name", "")))
		if candidates.has(uname):
			return uname
	return &""


func _apply_hero_accent() -> void:
	if not _has_hero_accent:
		return
	if _hero_mat != null:
		if not _hero_tint_checked:
			_hero_tint_checked = true
			_hero_tint_uniform = _find_tint_uniform(_hero_mat)
			if _hero_tint_uniform != &"":
				var base_v: Variant = _hero_mat.get_shader_parameter(_hero_tint_uniform)
				if base_v is Color:
					_hero_base_rim = base_v as Color
		if _hero_tint_uniform != &"":
			_hero_mat.set_shader_parameter(_hero_tint_uniform, _hero_base_rim.lerp(_hero_accent_color, 0.45))
	if _sword_mat != null:
		if not _sword_tint_checked:
			_sword_tint_checked = true
			_sword_tint_uniform = _find_tint_uniform(_sword_mat)
			if _sword_tint_uniform != &"":
				var s_base_v: Variant = _sword_mat.get_shader_parameter(_sword_tint_uniform)
				if s_base_v is Color:
					_sword_base_rim = s_base_v as Color
		if _sword_tint_uniform != &"":
			_sword_mat.set_shader_parameter(_sword_tint_uniform, _sword_base_rim.lerp(_hero_accent_color, 0.55))


func sync_from_stats_cache(stats: PlayerStatsCache, feathers_copies: int = -1) -> void:
	if stats == null:
		return
	stats.recompute_if_dirty()
	var prev_max_hp: float = max_hp
	var new_max_hp: float = maxf(stats.get_stat(BuildTypes.StatId.MAX_HP), 1.0)
	var hp_delta: float = new_max_hp - prev_max_hp
	max_hp = new_max_hp
	if hp_delta > 0.0:
		hp = minf(hp + hp_delta, max_hp)
	else:
		hp = minf(hp, max_hp)
	hp_changed.emit(hp, max_hp)

	hp_regen_per_min = maxf(stats.get_stat(BuildTypes.StatId.HP_REGEN), 0.0)

	var prev_max_shield: float = max_shield
	var new_max_shield: float = maxf(stats.get_stat(BuildTypes.StatId.SHIELD), 0.0)
	max_shield = new_max_shield
	if max_shield > prev_max_shield:
		shield = minf(shield + (max_shield - prev_max_shield), max_shield)
	else:
		shield = minf(shield, max_shield)
	shield_changed.emit(shield, max_shield)

	overheal_max = max_hp * maxf(0.0, stats.get_stat(BuildTypes.StatId.OVERHEAL))
	overheal = minf(overheal, overheal_max)
	overheal_changed.emit(overheal, overheal_max)

	raw_armor = maxf(stats.get_stat(BuildTypes.StatId.ARMOR), 0.0)
	raw_evasion = maxf(stats.get_stat(BuildTypes.StatId.EVASION), 0.0)
	thorns_damage = maxf(stats.get_stat(BuildTypes.StatId.THORNS), 0.0)
	move_speed_mult = maxf(stats.get_stat(BuildTypes.StatId.MOVE_SPEED), 0.1)
	extra_jumps = maxi(0, int(floor(stats.get_stat(BuildTypes.StatId.EXTRA_JUMPS))))
	max_jumps = MAX_JUMPS + extra_jumps
	if feathers_copies >= 0:
		_feathers_jump_speed_boost = 2.2 * float(feathers_copies)
	jump_height_mult = maxf(1.0 + stats.get_stat(BuildTypes.StatId.JUMP_HEIGHT), 0.25)
	jump_power_mult = jump_height_mult
	pickup_radius = UpgradeConfig.BASE_PICKUP_RADIUS * maxf(stats.get_stat(BuildTypes.StatId.PICKUP_RANGE), 0.1)
	level = stats.player_level
	player_base_damage = stats.player_base_damage


func set_feathers_copies(count: int) -> void:
	_feathers_jump_speed_boost = 2.2 * float(maxi(count, 0))


func is_airborne() -> bool:
	return not _grounded


func get_and_reset_moved_distance() -> float:
	var d: float = _moved_dist_window
	_moved_dist_window = 0.0
	return d


func get_and_reset_healed_window() -> float:
	var h: float = _healed_window
	_healed_window = 0.0
	return h


func on_level_up(new_level: int) -> void:
	level = maxi(new_level, 1)
	var prev_hp: float = hp
	var micro_heal: float = max_hp * 0.10
	hp = minf(hp + micro_heal, max_hp)
	if hp > prev_hp:
		_healed_window += hp - prev_hp
	player_base_damage = BASE_PLAYER_DAMAGE + float(level)
	hp_changed.emit(hp, max_hp)


func heal_hp(amount: float, allow_overheal: bool = false) -> void:
	if amount <= 0.0 or hp <= 0.0 or _is_dead:
		return
	var prev_hp: float = hp
	var missing: float = maxf(max_hp - hp, 0.0)
	var to_hp: float = minf(amount, missing)
	hp += to_hp
	var actual_healed: float = hp - prev_hp
	var leftover: float = amount - to_hp
	if hp > prev_hp:
		hp_changed.emit(hp, max_hp)
	if allow_overheal and leftover > 0.0 and overheal_max > 0.0:
		var prev_oh: float = overheal
		overheal = minf(overheal + leftover, overheal_max)
		if overheal > prev_oh:
			actual_healed += overheal - prev_oh
			overheal_changed.emit(overheal, overheal_max)
	if actual_healed > 0.0:
		_healed_window += actual_healed


func get_shield() -> float:
	return shield


func get_max_shield() -> float:
	return max_shield


func get_overheal() -> float:
	return overheal


func get_max_overheal() -> float:
	return overheal_max


func get_recent_hp_loss_frac() -> float:
	return clampf(_hp_loss_total, 0.0, 1.0)


func _ensure_hp_loss_buckets() -> void:
	if _hp_loss_buckets.size() != 30:
		_hp_loss_buckets.resize(30)
		_hp_loss_buckets.fill(0.0)
		_hp_loss_bucket_idx = 0
		_hp_loss_bucket_timer = 0.0
		_hp_loss_total = 0.0


func _record_hp_loss(loss_frac: float) -> void:
	if loss_frac <= 0.0:
		return
	_ensure_hp_loss_buckets()
	_hp_loss_buckets[_hp_loss_bucket_idx] += loss_frac
	_hp_loss_total += loss_frac


func get_player_base_damage() -> float:
	return player_base_damage


func _step_sustain(dt: float) -> void:
	if _is_dead or hp <= 0.0:
		return
	if _flex_cooldown_timer > 0.0:
		_flex_cooldown_timer = maxf(_flex_cooldown_timer - dt, 0.0)
	_ensure_hp_loss_buckets()
	_hp_loss_bucket_timer += dt
	while _hp_loss_bucket_timer >= 1.0:
		_hp_loss_bucket_timer -= 1.0
		_hp_loss_bucket_idx = (_hp_loss_bucket_idx + 1) % 30
		var old_val: float = _hp_loss_buckets[_hp_loss_bucket_idx]
		_hp_loss_buckets[_hp_loss_bucket_idx] = 0.0
		_hp_loss_total = maxf(0.0, _hp_loss_total - old_val)
	if hp_regen_per_min > 0.0 and hp < max_hp:
		_hp_regen_accum += (hp_regen_per_min / 60.0) * dt
		if _hp_regen_accum >= 0.01:
			var tick_heal: float = minf(_hp_regen_accum, max_hp - hp)
			_hp_regen_accum -= tick_heal
			hp = minf(hp + tick_heal, max_hp)
			_healed_window += tick_heal
			hp_changed.emit(hp, max_hp)
	else:
		_hp_regen_accum = 0.0
	if overheal > 0.0:
		if overheal_max > 0.0:
			overheal = maxf(0.0, overheal - overheal_max * 0.04 * dt)
		else:
			overheal = 0.0
		overheal_changed.emit(overheal, overheal_max)
	if _shield_delay_timer > 0.0:
		_shield_delay_timer = maxf(_shield_delay_timer - dt, 0.0)
	elif max_shield > 0.0 and shield < max_shield:
		shield = minf(shield + max_shield * SHIELD_RECHARGE_FRAC * dt, max_shield)
		shield_changed.emit(shield, max_shield)


func add_screen_shake(intensity: float, duration: float = 0.14) -> void:
	if duration <= 0.0 or intensity <= 0.0:
		return
	if intensity >= _shake_intensity * (_shake_timer / maxf(_shake_duration, 0.001)):
		_shake_intensity = intensity
		_shake_duration = duration
		_shake_timer = duration


func take_damage(amount: float, is_boss_hit: bool = false) -> bool:
	if hp <= 0.0 or invuln_timer > 0.0 or amount <= 0.0:
		return false

	# Megachad Flex passive: block hit every 10s and emit radial stun hook.
	if _flex_enabled and _flex_cooldown_timer <= 0.0:
		_flex_cooldown_timer = HeroCatalog.MEGACHAD_FLEX_COOLDOWN
		invuln_timer = INVULN_DURATION
		_hit_flash_timer = HIT_FLASH_DURATION * 0.75
		_apply_hit_flash(0.75)
		add_screen_shake(0.18, 0.10)
		flex_block_triggered.emit(global_position)
		return false

	# Hyperbolic evasion check (asymptotic cap 99.9%).
	if raw_evasion > 0.0:
		var ev_val: float = maxf(raw_evasion, 0.0)
		var evasion_chance: float = (ev_val / (ev_val + 1.0)) * 0.999
		if _evasion_rng.randf() < evasion_chance:
			player_evaded.emit()
			return false

	# Hyperbolic armor DR (alpha = 0.50 on boss/miniboss hits, 1.0 otherwise).
	var armor_val: float = maxf(raw_armor, 0.0)
	var armor_dr: float = (armor_val / (armor_val + 0.75)) * 0.999
	var alpha: float = 0.50 if is_boss_hit else 1.0
	var damage_taken: float = maxf(1.0, amount * (1.0 - alpha * armor_dr))

	_shield_delay_timer = shield_recharge_delay

	# One-Shot Overflow Gate: any hit while shield > 0.0 NEVER overflows into HP.
	if shield > 0.0:
		var prev_shield: float = shield
		shield = maxf(shield - damage_taken, 0.0)
		invuln_timer = INVULN_DURATION
		_hit_flash_timer = HIT_FLASH_DURATION
		_apply_hit_flash(1.0)
		add_screen_shake(0.24, 0.12)
		shield_changed.emit(shield, max_shield)
		damaged.emit(prev_shield - shield)
		if thorns_damage > 0.0:
			player_thorns_triggered.emit(thorns_damage)
		if shield <= 0.0:
			shield_broken.emit()
		if _grounded and not _is_sliding and _anim_map.has("hit"):
			_hit_anim_timer = HIT_ANIM_DURATION
			_set_anim_clip(str(_anim_map["hit"]), true)
		return true

	# Absorb through Overheal before base HP.
	var rem_dmg: float = damage_taken
	if overheal > 0.0:
		var absorbed_oh: float = minf(overheal, rem_dmg)
		overheal = maxf(overheal - absorbed_oh, 0.0)
		rem_dmg -= absorbed_oh
		overheal_changed.emit(overheal, overheal_max)
	var prev_hp: float = hp
	hp = maxf(hp - rem_dmg, 0.0)
	var hp_lost: float = prev_hp - hp
	if hp_lost > 0.0 and max_hp > 0.0:
		_record_hp_loss(hp_lost / max_hp)
	invuln_timer = INVULN_DURATION
	_hit_flash_timer = HIT_FLASH_DURATION
	_apply_hit_flash(1.0)
	add_screen_shake(0.32, 0.16)
	hp_changed.emit(hp, max_hp)
	damaged.emit(damage_taken)
	if thorns_damage > 0.0:
		player_thorns_triggered.emit(thorns_damage)
	if hp <= 0.0:
		_is_dead = true
		_attack_anim_timer = 0.0
		_hit_anim_timer = 0.0
		_land_anim_timer = 0.0
		if _anim_map.has("death"):
			_set_anim_clip(str(_anim_map["death"]), true)
		died.emit()
	elif _grounded and not _is_sliding and _anim_map.has("hit"):
		_hit_anim_timer = HIT_ANIM_DURATION
		_set_anim_clip(str(_anim_map["hit"]), true)
	return true


func reset_player() -> void:
	var start_y: float = TerrainMath.get_height(0.0, 0.0)
	global_position = Vector3(0.0, start_y, 0.0)
	reset_physics_interpolation()
	_move_input = Vector2.ZERO
	_horiz_vel = Vector2.ZERO
	_velocity = Vector3.ZERO
	_grounded = true
	_air_time = 0.0
	_just_jumped = false
	_last_air_time_on_land = 0.0
	extra_jumps = 0
	jump_height_mult = 1.0
	max_jumps = MAX_JUMPS
	_jumps_remaining = max_jumps
	_coyote_timer = COYOTE_TIME
	_jump_buffer_timer = 0.0
	_jump_held = false
	_slide_sticky_armed = false
	_slide_exit_grace_timer = 0.0
	_slide_kick_active_timer = 0.0
	_bhop_grace_timer = 0.0
	_bhop_chain_count = 0
	_mantle_cooldown = 0.0
	_is_mantling = false
	_slide_held = false
	_slide_tap_timer = 0.0
	_slide_burst_cooldown = 0.0
	_is_sliding = false
	_slide_dir = Vector3.FORWARD
	_slide_puff_timer = 0.0
	_run_puff_timer = 0.0
	_speed_streak_timer = 0.0
	_facing_yaw = 0.0
	_bank_angle = 0.0
	_squash_scale = Vector3.ONE
	_visual_offset_y = 0.0
	move_speed_mult = 1.0
	jump_power_mult = 1.0
	pickup_radius = UpgradeConfig.BASE_PICKUP_RADIUS
	max_hp = BASE_MAX_HP
	hp = BASE_MAX_HP
	max_shield = BASE_MAX_SHIELD
	shield = BASE_MAX_SHIELD
	overheal = 0.0
	overheal_max = 0.0
	thorns_damage = 0.0
	_ensure_hp_loss_buckets()
	_hp_loss_buckets.fill(0.0)
	_hp_loss_bucket_idx = 0
	_hp_loss_bucket_timer = 0.0
	_hp_loss_total = 0.0
	_feathers_jump_speed_boost = 0.0
	_has_tracked_pos = false
	_last_tracked_pos = global_position
	_moved_dist_window = 0.0
	_healed_window = 0.0
	_was_slide_jumping_from_ramp = false
	shield_recharge_delay = SHIELD_RECHARGE_DELAY
	_shield_delay_timer = 0.0
	hp_regen_per_min = BASE_HP_REGEN_PER_MIN
	_hp_regen_accum = 0.0
	raw_armor = 0.0
	raw_evasion = 0.0
	level = 1
	player_base_damage = BASE_PLAYER_DAMAGE + 1.0
	invuln_timer = 0.0
	_flex_cooldown_timer = 0.0
	_hit_flash_timer = 0.0
	_is_dead = false
	_attack_anim_timer = 0.0
	_hit_anim_timer = 0.0
	_land_anim_timer = 0.0
	_shake_intensity = 0.0
	_shake_timer = 0.0
	_shake_duration = 0.0
	_apply_hit_flash(0.0)
	_apply_hero_accent()
	_current_anim = ""
	_anim_accum = 0.0
	_anim_step_count = 0
	_anim_clip_pos = 0.0
	_set_anim_state("idle")
	if _visual_root != null:
		_visual_root.position.y = 0.0
		_visual_root.rotation = Vector3.ZERO
		_visual_root.scale = Vector3.ONE
	reset_camera()
	_update_shadow()
	hp_changed.emit(hp, max_hp)
	overheal_changed.emit(overheal, overheal_max)
	shield_changed.emit(shield, max_shield)


func reset_camera() -> void:
	cam_yaw = CAM_DEFAULT_YAW
	cam_pitch = clampf(deg_to_rad(CAM_DEFAULT_PITCH_DEG), deg_to_rad(CAM_RIG_MIN_PITCH_DEG), deg_to_rad(CAM_RIG_MAX_PITCH_DEG))
	cam_distance = CAM_DISTANCE
	_cam_current_dist = CAM_DISTANCE
	_cam_current_y_lift = 0.0
	_cam_current_fov = CAM_FOV
	_cam_current_roll = 0.0
	_cam_pitch_bias = 0.0
	_cam_prev_yaw = cam_yaw
	_cam_yaw_rate = 0.0
	_cam_look_target_init = false
	manual_look_cooldown = 0.0
	if _cam_rig != null:
		_cam_rig.set_angles(cam_yaw, -cam_pitch)
		_cam_rig.snap_after_teleport()
		_camera = _cam_rig.get_camera()
	if _cam_juice != null:
		_cam_juice.reset(_camera)
	if _camera != null:
		_camera.position = Vector3.ZERO
	_prev_gladius_transp = -1.0
	_update_gladius_close_fade()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var hero_scene: PackedScene = load(HERO_MODEL_PATH)
	if hero_scene != null:
		var inst: Node = hero_scene.instantiate()
		if inst is Node3D:
			_hero_instance = inst
			_hero_instance.name = "GladiusHero"
			# Gladius faces +Z in local rig space; rotate 180 deg so front aligns with -Z facing yaw.
			_hero_instance.rotation.y = PI
			# Scale ~2.18m tall with slightly slender (~10% narrower) X/Z silhouette.
			var xz_scale: float = HERO_HEIGHT_SCALE * HERO_WIDTH_RATIO
			_hero_instance.scale = Vector3(xz_scale, HERO_HEIGHT_SCALE, xz_scale)
			_hero_instance.position = Vector3(0.0, HERO_FLOOR_OFFSET_Y, 0.0)
			_visual_root.add_child(_hero_instance)

			var rim_shader: Shader = load(HERO_RIM_SHADER_PATH)

			# Preserve Gladius's embedded weathered pixel-painted steel texture (+ optional normal map)
			# with nearest-neighbor mipmapped filtering and clean opaque PS1 steel shading (no outline).
			var meshes: Array[Node] = _hero_instance.find_children("*", "MeshInstance3D", true, false)
			for node: Node in meshes:
				var mi: MeshInstance3D = node
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if _hero_mat == null and rim_shader != null:
					var albedo_tex: Texture2D = null
					var normal_tex: Texture2D = null
					if mi.mesh != null and mi.mesh.get_surface_count() > 0:
						var base_mat: Material = mi.mesh.surface_get_material(0)
						if base_mat is StandardMaterial3D:
							var sm := base_mat as StandardMaterial3D
							albedo_tex = sm.albedo_texture
							if sm.normal_enabled and sm.normal_texture != null:
								normal_tex = sm.normal_texture
					_hero_mat = ShaderMaterial.new()
					_hero_mat.shader = rim_shader
					_hero_mat.render_priority = 0
					if albedo_tex != null:
						_hero_mat.set_shader_parameter("albedo_tex", albedo_tex)
					if normal_tex != null:
						_hero_mat.set_shader_parameter("normal_tex", normal_tex)
						_hero_mat.set_shader_parameter("use_normal_map", 1.0)
						_hero_mat.set_shader_parameter("normal_depth", 0.55)
					else:
						_hero_mat.set_shader_parameter("use_normal_map", 0.0)
					_hero_mat.set_shader_parameter("albedo_pivot", HERO_ALBEDO_PIVOT)
					_hero_mat.set_shader_parameter("albedo_contrast", HERO_ALBEDO_CONTRAST)
					_hero_mat.set_shader_parameter("albedo_lift", HERO_ALBEDO_LIFT)
					_hero_mat.set_shader_parameter("hit_flash", 0.0)
				if _hero_mat != null:
					mi.material_override = _hero_mat

			# Inspect Skeleton3D & attach slender retro knight sword to Mixamo right-hand bone.
			var skel_nodes: Array[Node] = _hero_instance.find_children("*", "Skeleton3D", true, false)
			if not skel_nodes.is_empty():
				_skeleton = skel_nodes[0] as Skeleton3D
				_right_hand_bone_name = MixamoAnimMap.find_right_hand_bone(_skeleton)
				if _right_hand_bone_name != "":
					_sword_attachment = BoneAttachment3D.new()
					_sword_attachment.name = "RightHandAttachment"
					_sword_attachment.bone_name = _right_hand_bone_name
					_skeleton.add_child(_sword_attachment)

					_sword_mesh = RetroSword.build_sword_instance(rim_shader)
					if _sword_mesh.material_override is ShaderMaterial:
						_sword_mat = _sword_mesh.material_override as ShaderMaterial
					_sword_attachment.add_child(_sword_mesh)
				else:
					push_warning("Right-hand bone not found on Gladius skeleton.")

			# Inspect & resolve AnimationPlayer via shared Mixamo animation map.
			var anim_nodes: Array[Node] = _hero_instance.find_children("*", "AnimationPlayer", true, false)
			if not anim_nodes.is_empty():
				_anim_player = anim_nodes[0] as AnimationPlayer
				_anim_player.speed_scale = 0.0
				_anim_map = MixamoAnimMap.resolve_clips(_anim_player)
				print("[Gladius] Right-hand bone: %s | Matched anims: %s" % [
					_right_hand_bone_name if _right_hand_bone_name != "" else "<none>",
					MixamoAnimMap.format_mapping(_anim_map)
				])
				_set_anim_state("idle")
	else:
		push_error("Failed to load hero model: " + HERO_MODEL_PATH)


func _apply_hit_flash(amount: float) -> void:
	var clamped: float = clampf(amount, 0.0, 1.0)
	if _hero_mat != null:
		_hero_mat.set_shader_parameter("hit_flash", clamped)
	if _sword_mat != null:
		_sword_mat.set_shader_parameter("hit_flash", clamped)


func _set_anim_state(state_key: String, force_restart: bool = false) -> void:
	if not _anim_map.has(state_key):
		return
	_set_anim_clip(str(_anim_map[state_key]), force_restart)


func _set_anim_clip(anim_name: String, force_restart: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	_anim_player.speed_scale = 0.0
	if force_restart or _current_anim != anim_name:
		_current_anim = anim_name
		_anim_accum = 0.0
		_anim_clip_pos = 0.0
		_anim_player.play(anim_name, 0.0)
		_anim_player.seek(0.0, true)


func _step_anim_12fps(state_key: String, dt: float, rate: float) -> void:
	if _anim_player == null or not _anim_map.has(state_key):
		return
	var anim_name: String = str(_anim_map[state_key])
	if not _anim_player.has_animation(anim_name):
		return
	_set_anim_clip(anim_name)
	_anim_accum += dt * rate
	if _anim_accum >= STOP_MOTION_STEP:
		var steps: int = int(_anim_accum / STOP_MOTION_STEP)
		var step_dt: float = float(steps) * STOP_MOTION_STEP
		_anim_accum -= step_dt
		_anim_step_count += steps
		var anim: Animation = _anim_player.get_animation(anim_name)
		var anim_len: float = maxf(anim.length, 0.01) if anim != null else 0.01
		if MixamoAnimMap.LOOPING_STATES.has(state_key):
			_anim_clip_pos = fmod(_anim_clip_pos + step_dt, anim_len)
		else:
			_anim_clip_pos = minf(_anim_clip_pos + step_dt, anim_len)
		_anim_player.seek(_anim_clip_pos, true)


func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if _is_dead:
		_step_anim_12fps("death", dt, 1.0)
	else:
		_step_sustain(dt)
	if _cam_rig != null:
		_camera = _cam_rig.get_camera()
	if _cam_juice != null and _camera != null:
		_cam_juice.step_juice(
			dt,
			_camera,
			get_horizontal_speed(),
			get_lateral_speed_rel_look(),
			_cam_yaw_rate
		)
	if _camera != null:
		if _shake_timer > 0.0:
			_shake_timer = maxf(_shake_timer - dt, 0.0)
			var decay: float = _shake_timer / maxf(_shake_duration, 0.001)
			var amp: float = _shake_intensity * decay * decay
			_camera.position.x = _shake_rng.randf_range(-amp, amp)
			_camera.position.y += _shake_rng.randf_range(-amp * 0.7, amp * 0.7)
			_camera.position.z = _shake_rng.randf_range(-amp, amp)
		else:
			_camera.position.x = 0.0
			_camera.position.z = 0.0
	_update_gladius_close_fade()


func _ensure_gladius_meshes() -> void:
	if _gladius_meshes_collected:
		return
	_gladius_meshes_collected = true
	_gladius_meshes.clear()
	if _hero_instance != null:
		_collect_geometry_instances(_hero_instance)
	if _sword_attachment != null and (_hero_instance == null or not _hero_instance.is_ancestor_of(_sword_attachment)):
		_collect_geometry_instances(_sword_attachment)


func _collect_geometry_instances(node: Node) -> void:
	if node is GeometryInstance3D:
		_gladius_meshes.append(node as GeometryInstance3D)
	for child: Node in node.get_children():
		_collect_geometry_instances(child)


func _update_gladius_close_fade() -> void:
	if _cam_rig == null:
		return
	_ensure_gladius_meshes()
	if _gladius_meshes.is_empty():
		return
	var boom: float = _cam_rig.get_current_boom()
	var transp: float = 0.0
	var vis: bool = true
	if boom < CLOSE_FADE_HIDE:
		transp = 1.0
		vis = false
	elif boom < CLOSE_FADE_START:
		transp = clampf((CLOSE_FADE_START - boom) / (CLOSE_FADE_START - CLOSE_FADE_HIDE), 0.0, 1.0)
		vis = true
	if absf(transp - _prev_gladius_transp) <= 0.005 and vis == _prev_gladius_vis:
		return
	_prev_gladius_transp = transp
	_prev_gladius_vis = vis
	for gi: GeometryInstance3D in _gladius_meshes:
		if gi != null:
			gi.transparency = transp
			gi.visible = vis


func _build_shadow() -> void:
	# Retired: player shadow is now batched in the global BlobShadowLayer MultiMesh (slot 0).
	pass


func _build_camera() -> void:
	var cam_mask: int = (ObjectiveConfig.GROUND_COLLISION_LAYER_BIT | ObjectiveConfig.OBSTACLE_COLLISION_LAYER_BIT) & ~ChunkColliderBuilder.CLUTTER_COLLISION_LAYER_BIT
	_cam_rig = VerticalCameraRig.new()
	_cam_rig.name = "VerticalCameraRig"
	add_child(_cam_rig)
	_cam_rig.setup(self, cam_mask)
	_camera = _cam_rig.get_camera()
	_cam_pivot = _cam_rig
	_spring_arm = null
	_cam_mount = null

	_cam_juice = CameraJuice.new()
	_cam_juice.name = "CameraJuice"
	add_child(_cam_juice)
	_cam_juice.reset(_camera)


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

	if _slide_burst_cooldown > 0.0:
		_slide_burst_cooldown = maxf(_slide_burst_cooldown - dt, 0.0)

	if _slide_exit_grace_timer > 0.0:
		_slide_exit_grace_timer = maxf(_slide_exit_grace_timer - dt, 0.0)

	if _slide_kick_active_timer > 0.0:
		_slide_kick_active_timer = maxf(_slide_kick_active_timer - dt, 0.0)

	if _grounded:
		_coyote_timer = COYOTE_TIME
		_jumps_remaining = max_jumps
		if _auto_bhop_enabled and _jump_held and _jump_buffer_timer <= 0.0:
			_jump_buffer_timer = JUMP_BUFFER_TIME
		if _bhop_grace_timer > 0.0:
			_bhop_grace_timer = maxf(_bhop_grace_timer - dt, 0.0)
			if _bhop_grace_timer <= 0.0 and not _is_sliding:
				_bhop_chain_count = 0
	else:
		_coyote_timer = maxf(_coyote_timer - dt, 0.0)

	if _mantle_cooldown > 0.0:
		_mantle_cooldown = maxf(_mantle_cooldown - dt, 0.0)
	_is_mantling = false

	if manual_look_cooldown > 0.0:
		manual_look_cooldown = maxf(manual_look_cooldown - dt, 0.0)

	var prev_yaw: float = cam_yaw
	var input_len: float = _move_input.length()
	# Gentle smart auto-turn follows left-thumb steering when not actively swiping to free-look.
	if manual_look_cooldown <= 0.0 and absf(_move_input.x) > 0.25 and input_len > 0.35:
		cam_yaw = wrapf(cam_yaw - AUTO_TURN_RATE * _move_input.x * dt, -PI, PI)

	if dt > 0.0001:
		var yaw_diff: float = angle_difference(_cam_prev_yaw, cam_yaw)
		_cam_yaw_rate = lerpf(_cam_yaw_rate, yaw_diff / dt, 1.0 - exp(-14.0 * dt))
		_cam_prev_yaw = cam_yaw
	elif prev_yaw != cam_yaw:
		_cam_prev_yaw = cam_yaw

	var move_dir: Vector3 = _get_camera_relative_move()
	if input_len > 0.001:
		move_dir = move_dir / input_len
	else:
		move_dir = Vector3.ZERO
	var move_dir_2d := Vector2(move_dir.x, move_dir.z)

	var normal: Vector3 = TerrainMath.get_normal(global_position.x, global_position.z)
	var down_slope := Vector3(normal.x, 0.0, normal.z)
	var effective_base_speed: float = BASE_MOVE_SPEED * move_speed_mult
	var soft_cap: float = effective_base_speed * MOMENTUM_SOFT_CAP_MULT
	var hard_cap: float = effective_base_speed * MOMENTUM_HARD_CAP_MULT
	var horiz_speed: float = _horiz_vel.length()

	var vel_dir_dot_pre: float = (_horiz_vel / horiz_speed).dot(move_dir_2d) if (input_len > 0.25 and horiz_speed > 0.25) else 1.0
	var is_reversing_pre: bool = input_len > 0.25 and horiz_speed > 0.25 and vel_dir_dot_pre < -0.35
	# Smart Sticky Slide carries across ramp hops; disarms on slow grounded speed (< 9 u/s post-kick) or reverse-stick braking.
	if _sticky_slide_enabled and _slide_sticky_armed and _grounded and _slide_kick_active_timer <= 0.0:
		if horiz_speed < STICKY_SLIDE_DISARM_SPEED or is_reversing_pre:
			_slide_sticky_armed = false
			_slide_held = false
			_slide_tap_timer = 0.0
			_slide_exit_grace_timer = SLIDE_JUMP_OVERLAP_TIME
			sticky_slide_disarmed.emit()

	var wants_slide: bool = _slide_held or (_sticky_slide_enabled and _slide_sticky_armed) or _slide_tap_timer > 0.0
	var was_sliding_prev: bool = _is_sliding
	var can_slide: bool = _grounded and wants_slide and (horiz_speed > SLIDE_MIN_SPEED or input_len > 0.05 or down_slope.length() > 0.08)
	_is_sliding = can_slide
	if was_sliding_prev and not _is_sliding:
		_slide_exit_grace_timer = SLIDE_JUMP_OVERLAP_TIME

	# Trigger crisp slide burst if entering slide cleanly (e.g., landing while holding slide).
	if _is_sliding and not was_sliding_prev and _slide_burst_cooldown <= 0.0:
		var entry_dir: Vector2 = _horiz_vel.normalized() if horiz_speed > 0.8 else (move_dir_2d if input_len > 0.05 else Vector2(-sin(cam_yaw), -cos(cam_yaw)))
		var entry_spd: float = maxf(horiz_speed, effective_base_speed * SLIDE_BURST_MULT)
		_horiz_vel = entry_dir * entry_spd
		horiz_speed = entry_spd
		_slide_burst_cooldown = SLIDE_BURST_COOLDOWN
		_slide_puff_timer = 0.0

	if _is_sliding:
		# Responsive gentle steering while preserving momentum magnitude.
		if horiz_speed > 0.45 and input_len > 0.05:
			var cur_dir: Vector2 = _horiz_vel / horiz_speed
			var ang_diff: float = cur_dir.angle_to(move_dir_2d)
			var max_turn: float = SLIDE_STEER_RATE * dt
			var steered: Vector2 = cur_dir.rotated(clampf(ang_diff, -max_turn, max_turn))
			_horiz_vel = steered * horiz_speed
		elif horiz_speed <= 0.45 and input_len > 0.05:
			_horiz_vel = move_dir_2d * (effective_base_speed * 0.45)
			horiz_speed = _horiz_vel.length()

		# Project gravity along the terrain normal so downhill slides build smoothly over 1.4s-1.8s
		# (~1.24x -> 2.0x -> 2.60x BASE_MOVE_SPEED) and uphill slides naturally bleed speed.
		var g_vec := Vector3(0.0, GRAVITY * SLIDE_GRAVITY_SCALE, 0.0)
		var slope_grav: Vector3 = g_vec - normal * g_vec.dot(normal)
		var slope_grav_2d := Vector2(slope_grav.x, slope_grav.z)
		_horiz_vel += slope_grav_2d * dt

		# Gentle flat-ground decay (1.24x -> ~1.0x over ~1.2s); very low friction while surfing downhill.
		var slide_spd_after: float = _horiz_vel.length()
		if slide_spd_after > 0.001:
			var slide_unit: Vector2 = _horiz_vel / slide_spd_after
			var is_downhill: bool = slope_grav_2d.dot(slide_unit) > 1.2
			var decel: float = SLIDE_DOWNHILL_DECEL if is_downhill else (SLIDE_FLAT_DECEL + maxf(slide_spd_after - effective_base_speed, 0.0) * SLIDE_FLAT_OVER_DRAG)
			_horiz_vel = _horiz_vel.move_toward(Vector2.ZERO, decel * dt)
			# Smooth soft-cap drag around ~2.60x-2.72x BASE_MOVE_SPEED.
			var post_spd: float = _horiz_vel.length()
			if post_spd > soft_cap:
				var over: float = post_spd - soft_cap
				var damped: float = maxf(soft_cap, post_spd - (OVER_CAP_AIR_DRAG + over * 8.0) * dt)
				_horiz_vel = _horiz_vel.normalized() * minf(damped, hard_cap)

		var final_slide_spd: float = _horiz_vel.length()
		if final_slide_spd > 0.4:
			_slide_dir = Vector3(_horiz_vel.x / final_slide_spd, 0.0, _horiz_vel.y / final_slide_spd)

		_slide_puff_timer -= dt
		if _slide_puff_timer <= 0.0 and final_slide_spd > 2.5:
			_slide_puff_timer = SLIDE_PUFF_INTERVAL
			slide_puff_requested.emit(global_position, _slide_dir)
	else:
		_slide_puff_timer = 0.0
		var is_walkable_slope: bool = normal.y >= WALKABLE_SLOPE_COS
		var slope_align: float = down_slope.dot(move_dir) if input_len > 0.05 else 0.0
		var is_uphill_walkable: bool = input_len > 0.05 and is_walkable_slope and slope_align < -0.05
		var target_speed: float = effective_base_speed * input_len
		if input_len > 0.05:
			if slope_align > 0.0:
				target_speed += minf(slope_align * 9.5, DOWNHILL_MAX_BOOST) * input_len
			elif is_uphill_walkable:
				var uphill_t: float = clampf((-slope_align - 0.05) / 0.35, 0.0, 1.0)
				target_speed *= lerpf(1.0, UPHILL_RAMP_ASSIST_MULT, uphill_t)
			elif not is_walkable_slope:
				target_speed = maxf(target_speed + maxf(slope_align * 5.0, -UPHILL_MAX_PENALTY) * input_len, 3.8 * input_len)

		var target_horiz_2d: Vector2 = move_dir_2d * target_speed
		var vel_dir_dot: float = (_horiz_vel / horiz_speed).dot(move_dir_2d) if (input_len > 0.25 and horiz_speed > 0.25) else 1.0
		if _grounded:
			var is_reversing: bool = input_len > 0.25 and horiz_speed > 0.25 and vel_dir_dot < -0.35
			if is_reversing:
				# Cancel bhop landing grace on frame 1 so uncrouched reverse braking halts crisply at shrines.
				_bhop_grace_timer = 0.0
				_bhop_chain_count = 0
				var brake_spd: float = horiz_speed * exp(-REVERSE_BRAKE_EXP * dt)
				brake_spd = maxf(brake_spd - REVERSE_BRAKE_DECEL * dt, 0.0)
				_horiz_vel = (_horiz_vel / horiz_speed) * brake_spd
			else:
				# Apply normal ground friction outside bhop grace window (and skip on same-tick slide-jump handoff).
				var slide_jump_handoff: bool = (was_sliding_prev or _slide_exit_grace_timer > 0.0) and _jump_buffer_timer > 0.0
				if _bhop_grace_timer <= 0.0 and not slide_jump_handoff:
					var accel_g: float
					if input_len <= 0.05:
						accel_g = DECEL_GROUND
					elif horiz_speed > target_speed + 0.5:
						accel_g = UPHILL_OVER_SPEED_DECEL if is_uphill_walkable else OVER_SPEED_GROUND_DECEL
					else:
						accel_g = ACCEL_GROUND
					_horiz_vel = _horiz_vel.move_toward(target_horiz_2d, accel_g * dt)
				elif input_len > 0.05 and horiz_speed > 0.4:
					# Inside bhop grace window: preserve momentum on flat/downhill/walkable ramps, bleed only on steep (>35 deg) uphill.
					var cur_dir: Vector2 = _horiz_vel / horiz_speed
					var ang_diff: float = cur_dir.angle_to(move_dir_2d)
					var max_turn: float = AIR_STRAFE_TURN_RATE * dt
					var steered_dir: Vector2 = cur_dir.rotated(clampf(ang_diff, -max_turn, max_turn))
					var preserved_spd: float = maxf(horiz_speed, target_speed)
					if not is_walkable_slope:
						var g_vec_g := Vector3(0.0, GRAVITY * SLIDE_GRAVITY_SCALE, 0.0)
						var slope_g: Vector3 = g_vec_g - normal * g_vec_g.dot(normal)
						var up_align: float = Vector2(slope_g.x, slope_g.z).dot(steered_dir)
						if up_align < -1.5:
							preserved_spd = maxf(target_speed, preserved_spd + up_align * 0.85 * dt)
					_horiz_vel = steered_dir * preserved_spd
		else:
			# Airborne: modest reverse air-brake assist only when pulling strictly backward (dot < -0.60);
			# otherwise zero ground friction and untouched air-strafing.
			if input_len > 0.25 and horiz_speed > 0.25 and vel_dir_dot < -0.60:
				var air_brake_spd: float = horiz_speed * exp(-AIR_REVERSE_BRAKE_EXP * dt)
				air_brake_spd = maxf(air_brake_spd - AIR_REVERSE_BRAKE_DECEL * dt, 0.0)
				_horiz_vel = (_horiz_vel / horiz_speed) * air_brake_spd
			elif input_len > 0.05:
				if horiz_speed > effective_base_speed * 0.95:
					var cur_dir: Vector2 = _horiz_vel / horiz_speed
					var ang_diff: float = cur_dir.angle_to(move_dir_2d)
					var max_turn: float = AIR_STRAFE_TURN_RATE * dt
					var steered_dir: Vector2 = cur_dir.rotated(clampf(ang_diff, -max_turn, max_turn))
					var new_spd: float = horiz_speed
					if new_spd > soft_cap:
						var over: float = new_spd - soft_cap
						new_spd = maxf(soft_cap, new_spd - (OVER_CAP_AIR_DRAG + over * 6.0) * dt)
					_horiz_vel = steered_dir * new_spd
				else:
					_horiz_vel = _horiz_vel.move_toward(target_horiz_2d, ACCEL_AIR * dt)
			elif horiz_speed > soft_cap:
				var over: float = horiz_speed - soft_cap
				var damped: float = maxf(soft_cap, horiz_speed - (OVER_CAP_AIR_DRAG + over * 6.0) * dt)
				_horiz_vel = _horiz_vel.normalized() * damped

	_velocity.x = _horiz_vel.x
	_velocity.z = _horiz_vel.y

	# Consume jump buffer: ground/coyote/bhop jump first, or crisp double-jump while airborne.
	var was_grounded: bool = _grounded
	if _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			var was_sliding: bool = _is_sliding or was_sliding_prev or _slide_exit_grace_timer > 0.0
			var is_bhop: bool = was_sliding or _bhop_grace_timer > 0.0
			_was_slide_jumping_from_ramp = is_bhop and normal.y < 0.996
			_velocity.y = JUMP_IMPULSE * jump_power_mult * (SLIDE_JUMP_BOOST if was_sliding else 1.0)
			if is_bhop:
				_bhop_chain_count += 1
				if _cam_juice != null:
					_cam_juice.trigger_bhop_kick()
				var cur_spd: float = _horiz_vel.length()
				var base_hop_spd: float = maxf(cur_spd, effective_base_speed)
				var boosted_spd: float = base_hop_spd * BHOP_BOOST_MULT + _feathers_jump_speed_boost
				if boosted_spd > soft_cap:
					boosted_spd = lerpf(soft_cap, minf(boosted_spd, hard_cap), 0.35)
				var hop_dir: Vector2
				if cur_spd > 0.5:
					hop_dir = _horiz_vel / cur_spd
					if input_len > 0.05:
						hop_dir = hop_dir.lerp(move_dir_2d, 0.22).normalized()
				elif input_len > 0.05:
					hop_dir = move_dir_2d
				else:
					hop_dir = Vector2(-sin(cam_yaw), -cos(cam_yaw))
				_horiz_vel = hop_dir * boosted_spd
				_velocity.x = _horiz_vel.x
				_velocity.z = _horiz_vel.y
				if boosted_spd > effective_base_speed * SPEED_VFX_THRESHOLD_MULT:
					bhop_dust_requested.emit(
						global_position,
						Vector3(hop_dir.x, 0.0, hop_dir.y),
						boosted_spd / maxf(effective_base_speed, 0.01)
					)
			else:
				_bhop_chain_count = 0
				if _feathers_jump_speed_boost > 0.0:
					var f_dir: Vector2 = move_dir_2d
					if f_dir.length_squared() < 0.001:
						if _horiz_vel.length_squared() > 0.25:
							f_dir = _horiz_vel.normalized()
						else:
							var ff: Vector3 = get_facing_direction()
							f_dir = Vector2(ff.x, ff.z)
					var f_spd: float = minf(_horiz_vel.length() + _feathers_jump_speed_boost, hard_cap)
					_horiz_vel = f_dir.normalized() * f_spd
					_velocity.x = _horiz_vel.x
					_velocity.z = _horiz_vel.y
			_grounded = false
			_just_jumped = true
			_is_sliding = false
			_slide_tap_timer = 0.0
			_slide_exit_grace_timer = 0.0
			_coyote_timer = 0.0
			_bhop_grace_timer = 0.0
			_jump_buffer_timer = 0.0
			_jumps_remaining = maxi(max_jumps - 1, 0)
			_squash_scale = Vector3(0.82, 1.26, 0.82)
			jumped.emit(global_position, false)
		elif _jumps_remaining > 0:
			_jumps_remaining -= 1
			_just_jumped = true
			_velocity.y = DOUBLE_JUMP_IMPULSE * jump_power_mult
			# Brief forward speed kick toward input (or current facing/velocity heading) without capping high bhop speed.
			var kick_dir: Vector2 = move_dir_2d
			if kick_dir.length_squared() < 0.001:
				if _horiz_vel.length_squared() > 0.25:
					kick_dir = _horiz_vel.normalized()
				else:
					var f: Vector3 = get_facing_direction()
					kick_dir = Vector2(f.x, f.z)
			var cur_air_spd: float = _horiz_vel.length()
			var boosted_spd: float = maxf(cur_air_spd + DOUBLE_JUMP_SPEED_KICK + _feathers_jump_speed_boost, effective_base_speed * 1.05)
			if boosted_spd > soft_cap:
				boosted_spd = minf(boosted_spd, hard_cap)
			_horiz_vel = kick_dir.normalized() * boosted_spd
			_velocity.x = _horiz_vel.x
			_velocity.z = _horiz_vel.y
			_jump_buffer_timer = 0.0
			_squash_scale = Vector3(0.78, 1.28, 0.78)
			jumped.emit(global_position, true)

	# Gravity and analytical position integration (clamped to safe terminal speed).
	if not _grounded:
		_velocity.y = maxf(_velocity.y + GRAVITY * dt, -MAX_FALL_SPEED)

	var next_pos: Vector3 = global_position + _velocity * dt

	# Blocky vertical cliff wall collision & smooth axis-separated wall sliding.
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

	var blocked_x: bool = absf(resolved_xz.x - next_pos.x) > 0.002
	var blocked_z: bool = absf(resolved_xz.y - next_pos.z) > 0.002

	# Ledge Vault: when airborne jumping into a cliff face within ~1.35m of the top lip,
	# smoothly vault Gladius over the ledge instead of dead-stopping.
	if not _grounded and _mantle_cooldown <= 0.0 and (blocked_x or blocked_z):
		var wish_2d: Vector2 = move_dir_2d if input_len > 0.05 else _horiz_vel
		if wish_2d.length_squared() > 0.04:
			var wdir: Vector2 = wish_2d.normalized()
			var mantle_step_limit: float = LEDGE_MANTLE_HEIGHT + 0.08
			var probe_x: float = next_pos.x + wdir.x * (PLAYER_RADIUS + 0.28)
			var probe_z: float = next_pos.z + wdir.y * (PLAYER_RADIUS + 0.28)
			var ledge_h: float = TerrainMath.get_height(probe_x, probe_z)
			if ledge_h > global_position.y + 0.20 and ledge_h <= global_position.y + mantle_step_limit:
				var mantle_res: Vector2 = TerrainMath.resolve_horizontal_move(
					global_position.x,
					global_position.z,
					next_pos.x,
					next_pos.z,
					global_position.y,
					PLAYER_RADIUS,
					mantle_step_limit
				)
				if mantle_res.distance_squared_to(resolved_xz) > 0.0001:
					resolved_xz = mantle_res
					blocked_x = false
					blocked_z = false
					next_pos.y = maxf(next_pos.y, ledge_h + 0.06)
					_velocity.y = maxf(_velocity.y, 6.2)
					var mantle_spd: float = maxf(_horiz_vel.length(), effective_base_speed * 0.85)
					_horiz_vel = wdir * mantle_spd
					_velocity.x = _horiz_vel.x
					_velocity.z = _horiz_vel.y
					_mantle_cooldown = LEDGE_MANTLE_COOLDOWN
					_is_mantling = true
					_squash_scale = Vector3(1.12, 0.86, 1.12)
					mantled.emit(Vector3(resolved_xz.x, ledge_h, resolved_xz.y))

	if dt > 0.0001:
		if blocked_x:
			_horiz_vel.x = (resolved_xz.x - global_position.x) / dt
			_velocity.x = _horiz_vel.x
		if blocked_z:
			_horiz_vel.y = (resolved_xz.y - global_position.z) / dt
			_velocity.z = _horiz_vel.y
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

		var outward: float = _horiz_vel.dot(radial_dir)
		if outward > 0.0:
			_horiz_vel -= radial_dir * outward
			_velocity.x = _horiz_vel.x
			_velocity.z = _horiz_vel.y

	if next_pos.y < global_position.y - 0.01:
		var post_drop_xz: Vector2 = TerrainMath.depenetrate_horizontal(
			next_pos.x,
			next_pos.z,
			next_pos.y,
			PLAYER_RADIUS,
			0.35
		)
		next_pos.x = post_drop_xz.x
		next_pos.z = post_drop_xz.y

	var horiz_vel_3d := Vector3(_horiz_vel.x, 0.0, _horiz_vel.y)
	var final_horiz_spd: float = _horiz_vel.length()
	var ground_y: float = TerrainMath.get_height(next_pos.x, next_pos.z)
	var did_land: bool = false
	var land_impact_speed: float = 0.0

	var next_normal: Vector3 = TerrainMath.get_normal(next_pos.x, next_pos.z)
	var snap_dist: float = floor_snap_length if (not _just_jumped and _velocity.y <= 0.0 and next_normal.y >= cos(floor_max_angle)) else 0.0

	if next_pos.y <= ground_y:
		var impact_speed: float = -_velocity.y
		next_pos.y = ground_y
		_velocity.y = 0.0
		_grounded = true
		_jumps_remaining = max_jumps
		if not was_grounded:
			did_land = true
			_last_air_time_on_land = _air_time
			_air_time = 0.0
			_just_jumped = false
			_bhop_grace_timer = BHOP_GRACE_TIME
			if _auto_bhop_enabled and _jump_held:
				_jump_buffer_timer = JUMP_BUFFER_TIME
			land_impact_speed = maxf(impact_speed, 0.0)
			if _cam_juice != null and land_impact_speed > 1.5 and _last_air_time_on_land >= LAND_VFX_MIN_AIR_TIME:
				_cam_juice.trigger_landing_dip(land_impact_speed)
			if _last_air_time_on_land >= LAND_VFX_MIN_AIR_TIME:
				if impact_speed > 2.5:
					var amount: float = clampf(impact_speed / 22.0, 0.08, 0.28)
					_squash_scale = Vector3(1.0 + amount, 1.0 - amount * 0.9, 1.0 + amount)
				if impact_speed > 4.5 and not _is_sliding and _anim_map.has("land"):
					_land_anim_timer = LAND_ANIM_DURATION
		else:
			_air_time = 0.0
			_just_jumped = false
			_last_air_time_on_land = 0.0
	elif _grounded and _velocity.y <= 0.0 and (next_pos.y - ground_y) <= snap_dist:
		next_pos.y = ground_y
		_velocity.y = 0.0
		_air_time = 0.0
		_just_jumped = false
		_last_air_time_on_land = 0.0
	else:
		_grounded = false
		_air_time += dt

	next_pos = _apply_terrain_ceiling_guard(next_pos)
	global_position = next_pos
	if _has_tracked_pos:
		var mdx: float = next_pos.x - _last_tracked_pos.x
		var mdz: float = next_pos.z - _last_tracked_pos.z
		var step_dist: float = sqrt(mdx * mdx + mdz * mdz)
		if step_dist > 0.0 and step_dist < 20.0:
			_moved_dist_window += step_dist
	_last_tracked_pos = next_pos
	_has_tracked_pos = true

	if did_land:
		if (_is_sliding or _slide_sticky_armed or _was_slide_jumping_from_ramp) and final_horiz_spd > 24.0 and (next_normal.y < 0.996 or _was_slide_jumping_from_ramp):
			wax_rail_triggered.emit(2.5)
		_was_slide_jumping_from_ramp = false

	# Emit lightweight cyan wind/speed streaks & high-speed bhop landing dust above 1.35x BASE_SPEED, sliding, or > 28 u/s.
	var speed_ratio: float = final_horiz_spd / maxf(effective_base_speed, 0.01)
	var wants_streak: bool = speed_ratio > SPEED_VFX_THRESHOLD_MULT or final_horiz_spd > 28.0 or (_is_sliding and final_horiz_spd > 2.5)
	if wants_streak:
		var move_unit_3d: Vector3 = horiz_vel_3d / maxf(final_horiz_spd, 0.001)
		_speed_streak_timer -= dt
		if _speed_streak_timer <= 0.0:
			var t_spd: float = clampf((speed_ratio - SPEED_VFX_THRESHOLD_MULT) / 1.45, 0.0, 1.0)
			_speed_streak_timer = lerpf(SPEED_STREAK_INTERVAL_BASE, SPEED_STREAK_INTERVAL_MIN, t_spd)
			speed_streak_requested.emit(global_position, move_unit_3d, maxf(speed_ratio, 1.0))
		if did_land and _last_air_time_on_land >= LAND_VFX_MIN_AIR_TIME and speed_ratio > SPEED_VFX_THRESHOLD_MULT:
			bhop_dust_requested.emit(global_position, move_unit_3d, speed_ratio)
	else:
		_speed_streak_timer = 0.0

	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(_attack_anim_timer - dt, 0.0)
	if _hit_anim_timer > 0.0:
		_hit_anim_timer = maxf(_hit_anim_timer - dt, 0.0)
	if _land_anim_timer > 0.0:
		_land_anim_timer = maxf(_land_anim_timer - dt, 0.0)

	_update_visuals(dt, horiz_vel_3d, normal)
	_update_shadow()
	_apply_camera_transform(dt)

	if did_land and land_impact_speed > 1.5 and _last_air_time_on_land >= LAND_VFX_MIN_AIR_TIME:
		landed.emit(land_impact_speed)


func _update_visuals(dt: float, horiz_vel: Vector3, terrain_normal: Vector3) -> void:
	var speed: float = horiz_vel.length()
	var effective_base: float = BASE_MOVE_SPEED * move_speed_mult
	var turn_delta: float = 0.0
	if speed > 0.35:
		var target_yaw: float = atan2(-horiz_vel.x, -horiz_vel.z)
		turn_delta = angle_difference(_facing_yaw, target_yaw)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, 1.0 - exp(-TURN_SPEED * dt))

	_visual_root.rotation.y = _facing_yaw

	# Spring squash-and-stretch smoothly back toward neutral.
	var spring_alpha: float = 1.0 - exp(-14.0 * dt)
	_squash_scale = _squash_scale.lerp(Vector3.ONE, spring_alpha)

	var max_bank_rad: float = deg_to_rad(MAX_BANK_DEG)
	var max_sprint_lean_rad: float = deg_to_rad(MAX_SPRINT_LEAN_DEG)
	var speed_ratio: float = clampf(speed / maxf(effective_base, 0.01), 0.0, 1.25)

	var lean_x: float = 0.0
	var target_offset_y: float = 0.0
	var target_scale: Vector3 = _squash_scale
	var target_bank: float = clampf(turn_delta * BANK_STRENGTH, -max_bank_rad, max_bank_rad) * clampf(speed_ratio, 0.0, 1.0)

	var height_above_ground: float = maxf(global_position.y - TerrainMath.get_height(global_position.x, global_position.z), 0.0)
	var show_air_anim: bool = (not _grounded) and (
		_just_jumped
		or (_air_time >= AIR_ANIM_HYSTERESIS_TIME and height_above_ground >= AIR_ANIM_MIN_HEIGHT)
	)

	if _is_dead:
		_run_puff_timer = 0.0
		_step_anim_12fps("death", dt, 1.0)
	elif _is_sliding:
		_run_puff_timer = 0.0
		# Real Mixamo Slide clip stepped at 12 FPS, lifted slightly so boots clear cobblestones.
		_step_anim_12fps("slide", dt, 1.0)
		var fwd_dir := Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw))
		var slope_pitch: float = atan2(terrain_normal.dot(fwd_dir), maxf(terrain_normal.y, 0.25))
		lean_x = deg_to_rad(SLIDE_BACK_LEAN_DEG) + clampf(slope_pitch, -0.45, 0.45)
		target_offset_y = SLIDE_OFFSET_Y
		target_bank = clampf(target_bank * 1.15, -max_bank_rad, max_bank_rad)
	elif show_air_anim:
		_run_puff_timer = 0.0
		if _velocity.y > 2.2:
			_step_anim_12fps("jump_start", dt, 1.15)
			lean_x = -deg_to_rad(8.0) * clampf(speed_ratio, 0.35, 1.0)
		else:
			_step_anim_12fps("fall", dt, 1.0)
			lean_x = -deg_to_rad(5.0) * clampf(speed_ratio, 0.25, 0.9)
		if absf(_velocity.y) < 3.0:
			target_scale = Vector3(_squash_scale.x * 1.04, _squash_scale.y * 0.93, _squash_scale.z * 1.04)
	elif _hit_anim_timer > 0.0:
		_run_puff_timer = 0.0
		_step_anim_12fps("hit", dt, 1.0)
	elif _land_anim_timer > 0.0 and speed < 3.2:
		_run_puff_timer = 0.0
		_step_anim_12fps("land", dt, 1.55)
	elif _attack_anim_timer > 0.0 and speed < 3.2:
		_run_puff_timer = 0.0
		_step_anim_12fps("attack", dt, 1.0)
	elif speed > 0.6:
		# Clean forward sprint stepped at 12 FPS stop-motion while movement stays silky at 60 FPS.
		var anim_spd: float = clampf(speed_ratio * 1.15, 0.85, 1.85)
		_step_anim_12fps("run", dt, anim_spd)
		lean_x = -max_sprint_lean_rad * clampf(speed_ratio, 0.0, 1.0)
		_run_puff_timer -= dt
		if _run_puff_timer <= 0.0 and speed > 3.2:
			_run_puff_timer = RUN_PUFF_INTERVAL / clampf(speed_ratio, 0.8, 1.4)
			run_puff_requested.emit(global_position, horiz_vel / speed)
	else:
		_run_puff_timer = 0.0
		_step_anim_12fps("idle", dt, 1.0)

	_visual_offset_y = maxf(lerpf(_visual_offset_y, target_offset_y, 1.0 - exp(-16.0 * dt)), 0.0)
	_bank_angle = lerp_angle(_bank_angle, target_bank, 1.0 - exp(-12.0 * dt))

	_visual_root.position.y = _visual_offset_y
	_visual_root.scale = _visual_root.scale.lerp(target_scale, 1.0 - exp(-18.0 * dt))
	_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, lean_x, 1.0 - exp(-14.0 * dt))
	_visual_root.rotation.z = _bank_angle


func _apply_terrain_ceiling_guard(pos: Vector3) -> Vector3:
	# Lightweight per-tick terrain-only safety net against ending up underneath a solid terrace.
	# Queries strictly ObjectiveConfig.GROUND_COLLISION_LAYER_BIT (ignores enemies/props/trees).
	var top_y: float = -INF
	var has_hit: bool = false

	if is_inside_tree():
		var world: World3D = get_world_3d()
		if world != null:
			var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
			if space_state != null:
				var query := PhysicsRayQueryParameters3D.create(
					Vector3(pos.x, pos.y + CEILING_GUARD_RAY_TOP, pos.z),
					Vector3(pos.x, pos.y + CEILING_GUARD_RAY_PAD, pos.z),
					ObjectiveConfig.GROUND_COLLISION_LAYER_BIT
				)
				query.collide_with_bodies = true
				query.collide_with_areas = false
				query.hit_from_inside = true
				var hit: Dictionary = space_state.intersect_ray(query)
				if not hit.is_empty():
					top_y = (hit["position"] as Vector3).y
					has_hit = true

	var analytic_y: float = TerrainMath.get_height(pos.x, pos.z)
	if not has_hit or analytic_y > top_y:
		top_y = analytic_y
		has_hit = true

	# If feet are > 0.4m below a solid terrace surface directly above, eject cleanly onto the roof.
	# (Future intentional bridges/arches should live on a separate collision layer.)
	if has_hit and (top_y - pos.y) > CEILING_GUARD_PENETRATION_THRESHOLD:
		pos.y = top_y + CEILING_GUARD_EJECT_OFFSET
		if _velocity.y < 0.0:
			_velocity.y = 0.0
		_grounded = true
		_air_time = 0.0
		_just_jumped = false
		_jumps_remaining = max_jumps
	return pos


func _update_shadow() -> void:
	# Retired: player shadow is now updated in main.gd via BlobShadowLayer slot 0.
	pass


func _apply_camera_transform(_dt: float) -> void:
	if _cam_rig == null:
		return
	var horiz_spd: float = _horiz_vel.length()
	var base_spd: float = maxf(BASE_MOVE_SPEED * move_speed_mult, 0.01)
	var speed_ratio: float = horiz_spd / base_spd
	var momentum_t: float = clampf((speed_ratio - 1.0) / maxf(MOMENTUM_SOFT_CAP_MULT - 1.0, 0.01), 0.0, 1.0)
	cam_distance = lerpf(CAM_DISTANCE, CAM_BOOST_DISTANCE, momentum_t)
	_cam_current_dist = _cam_rig.get_current_boom()

	var clamped_pitch: float = clampf(
		cam_pitch,
		deg_to_rad(CAM_RIG_MIN_PITCH_DEG),
		deg_to_rad(CAM_RIG_MAX_PITCH_DEG)
	)
	_cam_rig.set_angles(cam_yaw, -clamped_pitch)
	_camera = _cam_rig.get_camera()
