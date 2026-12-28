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

const BASE_MOVE_SPEED: float = 10.5
const DOWNHILL_MAX_BOOST: float = 2.9
const UPHILL_MAX_PENALTY: float = 1.4
const ACCEL_GROUND: float = 58.0
const DECEL_GROUND: float = 46.0
const OVER_SPEED_GROUND_DECEL: float = 12.0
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
const BHOP_GRACE_TIME: float = 0.24
const COYOTE_TIME: float = 0.14
const JUMP_BUFFER_TIME: float = 0.16
const GROUND_SNAP_TOLERANCE: float = 0.35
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
const INVULN_DURATION: float = 0.45
const HIT_FLASH_DURATION: float = 0.16
const HERO_MODEL_PATH: String = "res://assets/models/gladius.glb"
const HERO_RIM_SHADER_PATH: String = "res://scripts/shaders/hero_rim.gdshader"
const HERO_OUTLINE_SHADER_PATH: String = "res://scripts/shaders/hero_outline.gdshader"
# Gladius raw height is ~0.967944m -> scale Y = 2.195 gives ~2.125m tall knight (-2.5% vs 2.18m).
# Trim horizontal X/Z width by ~10% relative to Y for a lean, athletic Megabonk silhouette.
const HERO_TARGET_HEIGHT: float = 2.125
const HERO_HEIGHT_SCALE: float = 2.195
const HERO_WIDTH_RATIO: float = 0.90
const HERO_FLOOR_OFFSET_Y: float = 0.015
const HERO_OUTLINE_COLOR := Color(0.02, 0.02, 0.02)
const HERO_OUTLINE_THICKNESS: float = 0.020
const HERO_ALBEDO_PIVOT: float = 0.24
const HERO_ALBEDO_CONTRAST: float = 1.24
const HERO_ALBEDO_LIFT: float = 0.12
const SHADOW_RADIUS: float = 0.92
const SHADOW_HOVER_Y: float = 0.04

var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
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
var _grounded: bool = true
var _jumps_remaining: int = MAX_JUMPS
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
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
var _hero_outline_mat: ShaderMaterial
var _hero_outline_meshes: Array[MeshInstance3D] = []
var _sword_attachment: BoneAttachment3D
var _sword_mesh: MeshInstance3D
var _sword_mat: ShaderMaterial
var _shadow_mesh: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _cam_pivot: Node3D
var _spring_arm: SpringArm3D
var _cam_mount: Node3D
var _camera: Camera3D


func _ready() -> void:
	_shake_rng.seed = 77193
	_build_visuals()
	_build_shadow()
	_build_camera()

	var start_y: float = TerrainMath.get_height(global_position.x, global_position.z)
	global_position = Vector3(global_position.x, start_y, global_position.z)
	_grounded = true
	_jumps_remaining = max_jumps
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


func is_grounded() -> bool:
	return _grounded


func get_ground_normal() -> Vector3:
	return TerrainMath.get_normal(global_position.x, global_position.z)


func get_bhop_chain_count() -> int:
	return _bhop_chain_count


func get_camera_roll_deg() -> float:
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


func get_hero_outline_material() -> ShaderMaterial:
	return _hero_outline_mat


func get_outline_meshes() -> Array[MeshInstance3D]:
	return _hero_outline_meshes


func get_spring_arm() -> SpringArm3D:
	return _spring_arm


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


func get_camera_relative_direction(stick_input: Vector2) -> Vector3:
	var cam_fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var cam_right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	return cam_right * stick_input.x + cam_fwd * (-stick_input.y)


func _get_camera_relative_move() -> Vector3:
	return get_camera_relative_direction(_move_input)


func get_camera() -> Camera3D:
	return _camera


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
	_move_input = Vector2.ZERO
	_horiz_vel = Vector2.ZERO
	_velocity = Vector3.ZERO
	_grounded = true
	_jumps_remaining = max_jumps
	_coyote_timer = COYOTE_TIME
	_jump_buffer_timer = 0.0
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
	invuln_timer = 0.0
	_hit_flash_timer = 0.0
	_is_dead = false
	_attack_anim_timer = 0.0
	_hit_anim_timer = 0.0
	_land_anim_timer = 0.0
	_shake_intensity = 0.0
	_shake_timer = 0.0
	_shake_duration = 0.0
	_apply_hit_flash(0.0)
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


func reset_camera() -> void:
	cam_yaw = CAM_DEFAULT_YAW
	cam_pitch = deg_to_rad(CAM_DEFAULT_PITCH_DEG)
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
	if _camera == null:
		return
	_camera.fov = CAM_FOV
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
			_hero_instance.name = "GladiusHero"
			# Gladius faces +Z in local rig space; rotate 180 deg so front aligns with -Z facing yaw.
			_hero_instance.rotation.y = PI
			# Scale ~2.18m tall with slightly slender (~10% narrower) X/Z silhouette.
			var xz_scale: float = HERO_HEIGHT_SCALE * HERO_WIDTH_RATIO
			_hero_instance.scale = Vector3(xz_scale, HERO_HEIGHT_SCALE, xz_scale)
			_hero_instance.position = Vector3(0.0, HERO_FLOOR_OFFSET_Y, 0.0)
			_visual_root.add_child(_hero_instance)

			var rim_shader: Shader = load(HERO_RIM_SHADER_PATH)
			var outline_shader: Shader = load(HERO_OUTLINE_SHADER_PATH)

			# Preserve Gladius's embedded weathered pixel-painted steel texture (+ optional normal map)
			# with nearest-neighbor mipmapped filtering, clean bright armor shading (stencil write = 1),
			# and a native external-only black silhouette outline mesh (stencil != 1) using
			# position-averaged smooth normals so hard armor seams never split during animation.
			_hero_outline_meshes.clear()
			_hero_outline_mat = null
			if outline_shader != null:
				_hero_outline_mat = ShaderMaterial.new()
				_hero_outline_mat.shader = outline_shader
				_hero_outline_mat.render_priority = 1
				_hero_outline_mat.set_shader_parameter("outline_color", HERO_OUTLINE_COLOR)
				_hero_outline_mat.set_shader_parameter("outline_thickness", HERO_OUTLINE_THICKNESS)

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

				if _hero_outline_mat != null and mi.mesh != null and mi.get_parent() != null:
					var smooth_mesh: ArrayMesh = _build_smooth_normal_mesh(mi.mesh)
					if smooth_mesh != null:
						var out_mi := MeshInstance3D.new()
						out_mi.name = mi.name + "_StencilOutline"
						out_mi.mesh = smooth_mesh
						out_mi.transform = mi.transform
						out_mi.skeleton = mi.skeleton
						out_mi.skin = mi.skin
						out_mi.material_override = _hero_outline_mat
						out_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						mi.get_parent().add_child(out_mi)
						_hero_outline_meshes.append(out_mi)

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
	if _is_dead:
		_step_anim_12fps("death", minf(delta, 0.05), 1.0)


func _build_shadow() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = SHADOW_RADIUS
	disc.bottom_radius = SHADOW_RADIUS
	disc.height = 0.015
	disc.radial_segments = 20
	disc.rings = 1

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mat.albedo_color = Color(0.02, 0.04, 0.07, 0.48)
	_shadow_mat.roughness = 1.0
	_shadow_mat.metallic = 0.0

	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "BlobShadow"
	_shadow_mesh.mesh = disc
	_shadow_mesh.material_override = _shadow_mat
	_shadow_mesh.top_level = true
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_mesh)


func _build_smooth_normal_mesh(src_mesh: Mesh) -> ArrayMesh:
	if src_mesh == null or src_mesh.get_surface_count() == 0:
		return null
	var out_mesh := ArrayMesh.new()
	var added_any: bool = false
	for s_idx: int in range(src_mesh.get_surface_count()):
		var arrays: Array = src_mesh.surface_get_arrays(s_idx)
		if arrays.is_empty():
			continue
		var verts_v = arrays[Mesh.ARRAY_VERTEX]
		var norms_v = arrays[Mesh.ARRAY_NORMAL]
		if verts_v == null or norms_v == null:
			continue
		var verts: PackedVector3Array = verts_v
		var norms: PackedVector3Array = norms_v
		if verts.size() == 0 or verts.size() != norms.size():
			continue

		# Average vertex normals across shared quantized positions so hard armor seams never split.
		var accum: Dictionary = {}
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var key := Vector3i(
				int(round(v.x * 2000.0)),
				int(round(v.y * 2000.0)),
				int(round(v.z * 2000.0))
			)
			if accum.has(key):
				accum[key] = (accum[key] as Vector3) + norms[i]
			else:
				accum[key] = norms[i]

		var smooth_norms := PackedVector3Array()
		smooth_norms.resize(verts.size())
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var key := Vector3i(
				int(round(v.x * 2000.0)),
				int(round(v.y * 2000.0)),
				int(round(v.z * 2000.0))
			)
			var avg: Vector3 = accum[key]
			smooth_norms[i] = avg.normalized() if avg.length_squared() > 0.00001 else norms[i]

		var new_arrays: Array = arrays.duplicate()
		new_arrays[Mesh.ARRAY_NORMAL] = smooth_norms
		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
		added_any = true
	return out_mesh if added_any else null


func _build_camera() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CameraPivot"
	_cam_pivot.top_level = true
	add_child(_cam_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraSpringArm"
	_spring_arm.position = Vector3.ZERO
	_spring_arm.spring_length = CAM_DISTANCE
	_spring_arm.collision_mask = ObjectiveConfig.GROUND_COLLISION_LAYER_BIT | ObjectiveConfig.OBSTACLE_COLLISION_LAYER_BIT
	_spring_arm.margin = CAM_SPRING_MARGIN
	var sphere := SphereShape3D.new()
	# Strictly smaller than Gladius's PLAYER_RADIUS (1.32m) so wall contact cannot push sphere origin inside geometry.
	sphere.radius = CAM_SPRING_RADIUS
	_spring_arm.shape = sphere
	_cam_pivot.add_child(_spring_arm)

	# Dummy Node3D mount between SpringArm3D and Camera3D for clean shake/roll/min-pullback separation.
	_cam_mount = Node3D.new()
	_cam_mount.name = "CameraMount"
	_cam_mount.position = Vector3.ZERO
	_spring_arm.add_child(_cam_mount)

	_camera = Camera3D.new()
	_camera.name = "FollowCamera"
	_camera.fov = CAM_FOV
	_camera.near = 0.25
	_camera.far = CAM_FAR
	_camera.current = true
	_camera.position = Vector3.ZERO
	_cam_mount.add_child(_camera)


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

	if _grounded:
		_coyote_timer = COYOTE_TIME
		_jumps_remaining = max_jumps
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

	var wants_slide: bool = _slide_held or _slide_tap_timer > 0.0
	var was_sliding_prev: bool = _is_sliding
	var can_slide: bool = _grounded and wants_slide and (horiz_speed > SLIDE_MIN_SPEED or input_len > 0.05 or down_slope.length() > 0.08)
	_is_sliding = can_slide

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
		var target_speed: float = effective_base_speed * input_len
		if input_len > 0.05:
			var slope_align: float = down_slope.dot(move_dir)
			if slope_align > 0.0:
				target_speed += minf(slope_align * 9.5, DOWNHILL_MAX_BOOST) * input_len
			else:
				target_speed = maxf(target_speed + maxf(slope_align * 5.0, -UPHILL_MAX_PENALTY) * input_len, 3.8 * input_len)

		var target_horiz_2d: Vector2 = move_dir_2d * target_speed
		if _grounded:
			# Apply normal ground friction outside bhop grace window (and skip on same-tick slide-jump handoff).
			var slide_jump_handoff: bool = was_sliding_prev and _jump_buffer_timer > 0.0
			if _bhop_grace_timer <= 0.0 and not slide_jump_handoff:
				var accel_g: float
				if input_len <= 0.05:
					accel_g = DECEL_GROUND
				elif horiz_speed > target_speed + 0.5:
					accel_g = OVER_SPEED_GROUND_DECEL
				else:
					accel_g = ACCEL_GROUND
				_horiz_vel = _horiz_vel.move_toward(target_horiz_2d, accel_g * dt)
			elif input_len > 0.05 and horiz_speed > 0.4:
				# Inside bhop grace window: preserve momentum on flat/downhill, bleed if cutting sharply uphill.
				var cur_dir: Vector2 = _horiz_vel / horiz_speed
				var ang_diff: float = cur_dir.angle_to(move_dir_2d)
				var max_turn: float = AIR_STRAFE_TURN_RATE * dt
				var steered_dir: Vector2 = cur_dir.rotated(clampf(ang_diff, -max_turn, max_turn))
				var g_vec_g := Vector3(0.0, GRAVITY * SLIDE_GRAVITY_SCALE, 0.0)
				var slope_g: Vector3 = g_vec_g - normal * g_vec_g.dot(normal)
				var up_align: float = Vector2(slope_g.x, slope_g.z).dot(steered_dir)
				var preserved_spd: float = maxf(horiz_speed, target_speed)
				if up_align < -1.5:
					preserved_spd = maxf(target_speed, preserved_spd + up_align * 0.85 * dt)
				_horiz_vel = steered_dir * preserved_spd
		else:
			# Airborne: zero ground friction! Smoothly curve momentum with air-strafing without killing speed.
			if input_len > 0.05:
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
			var was_sliding: bool = _is_sliding or was_sliding_prev
			var is_bhop: bool = was_sliding or _bhop_grace_timer > 0.0
			_velocity.y = JUMP_IMPULSE * jump_power_mult * (SLIDE_JUMP_BOOST if was_sliding else 1.0)
			if is_bhop:
				_bhop_chain_count += 1
				var cur_spd: float = _horiz_vel.length()
				var base_hop_spd: float = maxf(cur_spd, effective_base_speed)
				var boosted_spd: float = base_hop_spd * BHOP_BOOST_MULT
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
			_grounded = false
			_is_sliding = false
			_slide_tap_timer = 0.0
			_coyote_timer = 0.0
			_bhop_grace_timer = 0.0
			_jump_buffer_timer = 0.0
			_jumps_remaining = maxi(max_jumps - 1, 0)
			_squash_scale = Vector3(0.82, 1.26, 0.82)
			jumped.emit(global_position, false)
		elif _jumps_remaining > 0:
			_jumps_remaining -= 1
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
			var boosted_spd: float = maxf(cur_air_spd + DOUBLE_JUMP_SPEED_KICK, effective_base_speed * 1.05)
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

	var horiz_vel_3d := Vector3(_horiz_vel.x, 0.0, _horiz_vel.y)
	var final_horiz_spd: float = _horiz_vel.length()
	var ground_y: float = TerrainMath.get_height(next_pos.x, next_pos.z)
	var did_land: bool = false
	var land_impact_speed: float = 0.0

	if next_pos.y <= ground_y:
		var impact_speed: float = -_velocity.y
		next_pos.y = ground_y
		_velocity.y = 0.0
		_grounded = true
		_jumps_remaining = max_jumps
		if not was_grounded:
			did_land = true
			_bhop_grace_timer = BHOP_GRACE_TIME
			land_impact_speed = maxf(impact_speed, 0.0)
			if impact_speed > 2.5:
				var amount: float = clampf(impact_speed / 22.0, 0.08, 0.28)
				_squash_scale = Vector3(1.0 + amount, 1.0 - amount * 0.9, 1.0 + amount)
			if impact_speed > 4.5 and not _is_sliding and _anim_map.has("land"):
				_land_anim_timer = LAND_ANIM_DURATION
	elif _grounded and _velocity.y <= 0.0 and (next_pos.y - ground_y) <= GROUND_SNAP_TOLERANCE:
		next_pos.y = ground_y
		_velocity.y = 0.0
	else:
		_grounded = false

	next_pos = _apply_terrain_ceiling_guard(next_pos)
	global_position = next_pos

	# Emit lightweight cyan wind/speed streaks & high-speed bhop landing dust above 1.35x BASE_SPEED.
	var speed_ratio: float = final_horiz_spd / maxf(effective_base_speed, 0.01)
	if speed_ratio > SPEED_VFX_THRESHOLD_MULT:
		var move_unit_3d: Vector3 = horiz_vel_3d / maxf(final_horiz_spd, 0.001)
		_speed_streak_timer -= dt
		if _speed_streak_timer <= 0.0:
			var t_spd: float = clampf((speed_ratio - SPEED_VFX_THRESHOLD_MULT) / 1.45, 0.0, 1.0)
			_speed_streak_timer = lerpf(SPEED_STREAK_INTERVAL_BASE, SPEED_STREAK_INTERVAL_MIN, t_spd)
			speed_streak_requested.emit(global_position, move_unit_3d, speed_ratio)
		if did_land:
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

	if did_land and land_impact_speed > 1.5:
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
	elif not _grounded:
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
		_jumps_remaining = max_jumps
	return pos


func _update_shadow() -> void:
	if _shadow_mesh == null:
		return
	var ground_y: float = TerrainMath.get_height_at(global_position.x, global_position.z)
	var normal: Vector3 = TerrainMath.get_normal(global_position.x, global_position.z)
	var air_height: float = maxf(global_position.y - ground_y, 0.0)

	var scale_factor: float = clampf(1.0 - air_height * 0.09, 0.42, 1.0)
	var alpha: float = clampf(0.48 - air_height * 0.045, 0.10, 0.48)
	_shadow_mat.albedo_color = Color(0.02, 0.04, 0.07, alpha)

	var ref_right := Vector3.RIGHT
	var z_axis: Vector3 = ref_right.cross(normal).normalized()
	if z_axis.length_squared() < 0.001:
		z_axis = Vector3.BACK
	var x_axis: Vector3 = normal.cross(z_axis).normalized()
	var basis := Basis(x_axis, normal, z_axis).scaled(Vector3(scale_factor, 1.0, scale_factor))
	_shadow_mesh.global_transform = Transform3D(basis, Vector3(global_position.x, ground_y + SHADOW_HOVER_Y, global_position.z))


func _apply_camera_transform(dt: float) -> void:
	if _camera == null:
		return

	var cam_fwd := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var cam_right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var horiz_vel_3d := Vector3(_horiz_vel.x, 0.0, _horiz_vel.y)
	var horiz_spd: float = _horiz_vel.length()
	var base_spd: float = maxf(BASE_MOVE_SPEED * move_speed_mult, 0.01)
	var speed_ratio: float = horiz_spd / base_spd
	# Normalized momentum ratio: 0.0 at/below calm jog (1.0x BASE_MOVE_SPEED), 1.0 at peak surf (2.60x).
	var momentum_t: float = clampf((speed_ratio - 1.0) / maxf(MOMENTUM_SOFT_CAP_MULT - 1.0, 0.01), 0.0, 1.0)
	cam_distance = lerpf(CAM_DISTANCE, CAM_BOOST_DISTANCE, momentum_t)

	# Subtle over-shoulder pivot offset (y + 2.00m), trimmed if shoulder point sits inside a cliff wall.
	var base_pivot: Vector3 = global_position + Vector3(0.0, CAM_PIVOT_HEIGHT, 0.0)
	var shoulder_pos: Vector3 = base_pivot + cam_right * CAM_SHOULDER_OFFSET_X
	if TerrainMath.get_height_at(shoulder_pos.x, shoulder_pos.z) > shoulder_pos.y - 0.35:
		shoulder_pos = base_pivot

	# Subtle horizontal/vertical spring follow lag so Gladius shifts slightly off dead-center on sharp cuts.
	if not _cam_look_target_init:
		_cam_look_target = shoulder_pos
		_cam_look_target_init = true
	elif dt > 0.0:
		var lag_xz_alpha: float = 1.0 - exp(-CAM_LAG_XZ_SPEED * dt)
		var lag_y_alpha: float = 1.0 - exp(-CAM_LAG_Y_SPEED * dt)
		_cam_look_target.x = lerpf(_cam_look_target.x, shoulder_pos.x, lag_xz_alpha)
		_cam_look_target.z = lerpf(_cam_look_target.z, shoulder_pos.z, lag_xz_alpha)
		_cam_look_target.y = lerpf(_cam_look_target.y, shoulder_pos.y, lag_y_alpha)

		var diff_xz := Vector2(_cam_look_target.x - shoulder_pos.x, _cam_look_target.z - shoulder_pos.z)
		if diff_xz.length() > CAM_MAX_LAG_XZ:
			diff_xz = diff_xz.normalized() * CAM_MAX_LAG_XZ
			_cam_look_target.x = shoulder_pos.x + diff_xz.x
			_cam_look_target.z = shoulder_pos.z + diff_xz.y
		_cam_look_target.y = clampf(_cam_look_target.y, shoulder_pos.y - CAM_MAX_LAG_Y, shoulder_pos.y + CAM_MAX_LAG_Y)

	# Slope-reactive pitch bias (+/- 5 deg): look deeper into valleys when diving/sliding downhill,
	# lift slightly when climbing uphill or launching upward.
	var vy_bias: float = clampf(-_velocity.y / 14.0, -1.0, 1.0)
	var terrain_n: Vector3 = TerrainMath.get_normal(global_position.x, global_position.z)
	var down_slope := Vector3(terrain_n.x, 0.0, terrain_n.z)
	var move_unit: Vector3 = (horiz_vel_3d / horiz_spd) if horiz_spd > 0.5 else cam_fwd
	var slope_bias: float = clampf(down_slope.dot(move_unit) * 3.0, -1.0, 1.0)
	var target_pitch_bias: float = deg_to_rad(CAM_PITCH_BIAS_MAX_DEG) * clampf(vy_bias * 0.65 + slope_bias * 0.55, -1.0, 1.0)
	if dt > 0.0:
		_cam_pitch_bias = lerpf(_cam_pitch_bias, target_pitch_bias, 1.0 - exp(-CAM_PITCH_BIAS_LERP_SPEED * dt))

	var effective_pitch: float = clampf(
		cam_pitch + _cam_pitch_bias,
		deg_to_rad(CAM_MIN_PITCH_DEG),
		deg_to_rad(CAM_MAX_PITCH_DEG)
	)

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

	# Dynamic perspective FOV expansion (75 deg -> 90 deg) scaled strictly to normalized momentum.
	var target_fov: float = lerpf(CAM_FOV, CAM_BOOST_FOV, momentum_t)
	if dt > 0.0:
		_cam_current_fov = lerpf(_cam_current_fov, target_fov, 1.0 - exp(-CAM_FOV_LERP_SPEED * dt))
	_camera.fov = _cam_current_fov

	# Dynamic Dutch-angle Z-roll (+/-2.5 deg jogging -> +/-5.5 deg peak surfing) scaled strictly to momentum.
	var lat_speed: float = horiz_vel_3d.dot(cam_right)
	var lat_ratio: float = clampf(lat_speed / base_spd, -1.8, 1.8)
	var turn_ratio: float = clampf(-_cam_yaw_rate / 2.2, -1.0, 1.0)
	var bank_signal: float = clampf(lat_ratio * 0.72 + _move_input.x * 0.38 + turn_ratio * 0.45, -1.0, 1.0)
	var max_roll_deg: float = lerpf(CAM_ROLL_NORMAL_DEG, CAM_ROLL_MAX_DEG, momentum_t)
	var max_roll_rad: float = deg_to_rad(CAM_ROLL_MAX_DEG)
	var target_roll: float = clampf(-bank_signal * deg_to_rad(max_roll_deg), -max_roll_rad, max_roll_rad)
	if dt > 0.0:
		_cam_current_roll = lerpf(_cam_current_roll, target_roll, 1.0 - exp(-CAM_ROLL_LERP_SPEED * dt))

	# Drive shoulder-height pivot -> SpringArm3D (local 0,0,0) -> dummy CameraMount -> Camera3D.
	# Positive effective_pitch elevates the arm behind Gladius (pivot.rotation.x = -effective_pitch).
	if _cam_pivot != null and _spring_arm != null:
		_cam_pivot.global_position = _cam_look_target
		_cam_pivot.rotation = Vector3(-effective_pitch, cam_yaw, 0.0)
		_spring_arm.spring_length = cam_distance

		var hit_len: float = _spring_arm.get_hit_length()
		var arm_dist: float = hit_len if (is_inside_tree() and hit_len > 0.001) else cam_distance
		var min_pull_extra: float = maxf(CAM_MIN_DISTANCE - arm_dist, 0.0)
		_cam_current_dist = maxf(arm_dist, CAM_MIN_DISTANCE)

		# Apply minimum safe pullback + shake cleanly on Camera3D without changing SpringArm3D pitch.
		_camera.position = Vector3(shake_offset.x, shake_offset.y, min_pull_extra + shake_offset.z)
		_camera.rotation = Vector3(0.0, 0.0, _cam_current_roll)

		# Gentle floor clearance guard against final world Y so grass/cliff lips never bury the lens.
		var cam_world: Vector3 = _camera.global_position
		var strict_min_y: float = maxf(
			TerrainMath.get_height_at(cam_world.x, cam_world.z) + CAM_TERRAIN_CLEARANCE,
			global_position.y + CAM_PLAYER_MIN_Y_OFFSET
		)
		if cam_world.y < strict_min_y:
			_camera.global_position = Vector3(cam_world.x, strict_min_y, cam_world.z)
	else:
		_camera.global_position = _cam_look_target + Vector3(sin(cam_yaw), sin(effective_pitch), cos(cam_yaw)) * cam_distance
		_camera.look_at(_cam_look_target, Vector3.UP)
