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

const BASE_MOVE_SPEED: float = 11.5
const DOWNHILL_MAX_BOOST: float = 3.6
const UPHILL_MAX_PENALTY: float = 1.4
const ACCEL_GROUND: float = 64.0
const DECEL_GROUND: float = 52.0
const ACCEL_AIR: float = 34.0
const DECEL_AIR: float = 5.5
const HIGH_SPEED_AIR_DRAG: float = 1.6
const TURN_SPEED: float = 16.0
const MAX_SPRINT_LEAN_DEG: float = 10.0
const MAX_BANK_DEG: float = 12.0
const BANK_STRENGTH: float = 0.26

const SLIDE_BURST_MULT: float = 1.18
const SLIDE_TAP_DURATION: float = 0.42
const SLIDE_MIN_SPEED: float = 3.5
const SLIDE_SLOPE_ACCEL: float = 44.0
const SLIDE_FLAT_DECEL: float = 5.6
const SLIDE_MAX_SPEED: float = 24.5
const SLIDE_STEER_RATE: float = 5.2
const SLIDE_PUFF_INTERVAL: float = 0.075
const RUN_PUFF_INTERVAL: float = 0.165
const SLIDE_OFFSET_Y: float = 0.30
# Raw Mixamo Slide leans back ~43 deg; tilt forward -24 deg so upper torso stays ~16 deg upright above grass.
const SLIDE_BACK_LEAN_DEG: float = -24.0

const GRAVITY: float = -28.0
const MAX_FALL_SPEED: float = 30.0
const JUMP_IMPULSE: float = 11.5
const DOUBLE_JUMP_IMPULSE: float = 10.8
const DOUBLE_JUMP_SPEED_KICK: float = 2.4
const MAX_JUMPS: int = 2
const SLIDE_JUMP_BOOST: float = 1.06
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER_TIME: float = 0.12
const GROUND_SNAP_TOLERANCE: float = 0.35
const PLAYER_RADIUS: float = 1.15
const LEDGE_MANTLE_HEIGHT: float = 0.90
const LEDGE_MANTLE_COOLDOWN: float = 0.18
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
const CAM_DEFAULT_PITCH_DEG: float = 26.0
const CAM_MIN_PITCH_DEG: float = -14.0
const CAM_MAX_PITCH_DEG: float = 42.0
const CAM_DISTANCE: float = 10.0
const CAM_MIN_DISTANCE: float = 3.6
const CAM_PIVOT_HEIGHT: float = 1.48
const CAM_TERRAIN_CLEARANCE: float = 1.0
const CAM_MIN_GRASS_CLEARANCE: float = 0.45
const CAM_WALL_PADDING: float = 0.65
const CAM_DIST_PULL_IN_SPEED: float = 16.0
const CAM_DIST_RECOVER_SPEED: float = 6.5
const CAM_Y_LIFT_SPEED: float = 10.0
const CAM_Y_LIFT_RECOVER_SPEED: float = 6.5
const CAM_MAX_WALL_LIFT: float = 5.8
const CAM_FOV: float = 70.0
const CAM_BOOST_FOV: float = 75.0
const CAM_FOV_LERP_SPEED: float = 7.5
const CAM_FAR: float = 320.0
const AUTO_TURN_COOLDOWN: float = 0.45
const AUTO_TURN_RATE: float = 1.0

const BASE_MAX_HP: float = 100.0
const INVULN_DURATION: float = 0.45
const HIT_FLASH_DURATION: float = 0.16
const HERO_MODEL_PATH: String = "res://assets/models/gladius.glb"
const HERO_RIM_SHADER_PATH: String = "res://scripts/shaders/hero_rim.gdshader"
# Gladius raw height is ~0.968m -> scale Y = 1.91 gives ~1.85m tall knight.
# Trim horizontal X/Z width by ~10% relative to Y for a lean, athletic Megabonk silhouette.
const HERO_TARGET_HEIGHT: float = 1.85
const HERO_HEIGHT_SCALE: float = 1.91
const HERO_WIDTH_RATIO: float = 0.90
const HERO_FLOOR_OFFSET_Y: float = 0.03
const HERO_RIM_POWER: float = 3.2
const HERO_RIM_STRENGTH: float = 0.72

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
var _velocity: Vector3 = Vector3.ZERO
var _grounded: bool = true
var _jumps_remaining: int = MAX_JUMPS
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _mantle_cooldown: float = 0.0
var _is_mantling: bool = false
var _slide_held: bool = false
var _slide_tap_timer: float = 0.0
var _is_sliding: bool = false
var _slide_dir: Vector3 = Vector3.FORWARD
var _slide_puff_timer: float = 0.0
var _run_puff_timer: float = 0.0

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


func get_hero_instance() -> Node3D:
	return _hero_instance


func get_anim_map() -> Dictionary:
	return _anim_map


func get_right_hand_bone_name() -> String:
	return _right_hand_bone_name


func get_sword_attachment() -> BoneAttachment3D:
	return _sword_attachment


func get_chest_position() -> Vector3:
	return global_position + Vector3(0.0, 0.72 if _is_sliding else 1.18, 0.0)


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
	_velocity = Vector3.ZERO
	_grounded = true
	_jumps_remaining = max_jumps
	_coyote_timer = COYOTE_TIME
	_jump_buffer_timer = 0.0
	_mantle_cooldown = 0.0
	_is_mantling = false
	_slide_held = false
	_slide_tap_timer = 0.0
	_is_sliding = false
	_slide_dir = Vector3.FORWARD
	_slide_puff_timer = 0.0
	_run_puff_timer = 0.0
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
			# Scale ~1.85m tall with slightly slender (~10% narrower) X/Z silhouette.
			var xz_scale: float = HERO_HEIGHT_SCALE * HERO_WIDTH_RATIO
			_hero_instance.scale = Vector3(xz_scale, HERO_HEIGHT_SCALE, xz_scale)
			_hero_instance.position = Vector3(0.0, HERO_FLOOR_OFFSET_Y, 0.0)
			_visual_root.add_child(_hero_instance)

			var rim_shader: Shader = load(HERO_RIM_SHADER_PATH)

			# Preserve Gladius's embedded weathered pixel-painted steel texture (+ optional normal map)
			# with nearest-neighbor mipmapped filtering, matte PS1 roughness, and subtle cyan Fresnel rim.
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
					if albedo_tex != null:
						_hero_mat.set_shader_parameter("albedo_tex", albedo_tex)
					if normal_tex != null:
						_hero_mat.set_shader_parameter("normal_tex", normal_tex)
						_hero_mat.set_shader_parameter("use_normal_map", 1.0)
						_hero_mat.set_shader_parameter("normal_depth", 0.55)
					else:
						_hero_mat.set_shader_parameter("use_normal_map", 0.0)
					_hero_mat.set_shader_parameter("rim_color", Color(0.25, 0.92, 1.0))
					_hero_mat.set_shader_parameter("rim_power", HERO_RIM_POWER)
					_hero_mat.set_shader_parameter("rim_strength", HERO_RIM_STRENGTH)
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
	if _is_dead:
		_step_anim_12fps("death", minf(delta, 0.05), 1.0)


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
		_jumps_remaining = max_jumps
	else:
		_coyote_timer = maxf(_coyote_timer - dt, 0.0)

	if _mantle_cooldown > 0.0:
		_mantle_cooldown = maxf(_mantle_cooldown - dt, 0.0)
	_is_mantling = false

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

		_slide_puff_timer -= dt
		if _slide_puff_timer <= 0.0 and horiz_vel.length() > 2.5:
			_slide_puff_timer = SLIDE_PUFF_INTERVAL
			slide_puff_requested.emit(global_position, _slide_dir)
	else:
		_slide_puff_timer = 0.0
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

	# Consume jump buffer: ground/coyote jump first, or crisp double-jump while airborne.
	var was_grounded: bool = _grounded
	if _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			var was_sliding: bool = _is_sliding
			_velocity.y = JUMP_IMPULSE * jump_power_mult * (SLIDE_JUMP_BOOST if was_sliding else 1.0)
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
			_jumps_remaining = maxi(max_jumps - 1, 0)
			_squash_scale = Vector3(0.82, 1.26, 0.82)
			jumped.emit(global_position, false)
		elif _jumps_remaining > 0:
			_jumps_remaining -= 1
			_velocity.y = DOUBLE_JUMP_IMPULSE * jump_power_mult
			# Brief forward speed kick toward input (or current facing/velocity heading).
			var kick_dir: Vector3 = move_dir
			if kick_dir.length_squared() < 0.001:
				if horiz_vel.length_squared() > 0.25:
					kick_dir = horiz_vel.normalized()
				else:
					kick_dir = get_facing_direction()
			var boosted_spd: float = minf(maxf(horiz_vel.length() + DOUBLE_JUMP_SPEED_KICK, effective_base_speed * 1.05), SLIDE_MAX_SPEED * move_speed_mult)
			_velocity.x = kick_dir.x * boosted_spd
			_velocity.z = kick_dir.z * boosted_spd
			horiz_vel = Vector3(_velocity.x, 0.0, _velocity.z)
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

	# Ledge Auto-Mantle: when airborne moving toward a wall whose top is within 0.9m above feet,
	# smoothly boost up onto the ledge instead of shin-bonking back into the swarm.
	if not _grounded and _mantle_cooldown <= 0.0 and (blocked_x or blocked_z):
		var wish_xz: Vector3 = move_dir if input_len > 0.05 else horiz_vel
		if wish_xz.length_squared() > 0.04:
			var wdir: Vector3 = wish_xz.normalized()
			var mantle_step_limit: float = LEDGE_MANTLE_HEIGHT + 0.05
			var probe_x: float = next_pos.x + wdir.x * (PLAYER_RADIUS + 0.25)
			var probe_z: float = next_pos.z + wdir.z * (PLAYER_RADIUS + 0.25)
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
					next_pos.y = maxf(next_pos.y, lerpf(global_position.y, ledge_h + 0.05, 0.78))
					_velocity.y = maxf(_velocity.y, 5.2)
					var mantle_spd: float = maxf(horiz_vel.length(), effective_base_speed * 0.78)
					_velocity.x = wdir.x * mantle_spd
					_velocity.z = wdir.z * mantle_spd
					_mantle_cooldown = LEDGE_MANTLE_COOLDOWN
					_is_mantling = true
					_squash_scale = Vector3(1.12, 0.86, 1.12)
					mantled.emit(Vector3(resolved_xz.x, ledge_h, resolved_xz.y))

	if dt > 0.0001:
		if blocked_x:
			_velocity.x = (resolved_xz.x - global_position.x) / dt
		if blocked_z:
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
		_jumps_remaining = max_jumps
		if not was_grounded:
			did_land = true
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

	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(_attack_anim_timer - dt, 0.0)
	if _hit_anim_timer > 0.0:
		_hit_anim_timer = maxf(_hit_anim_timer - dt, 0.0)
	if _land_anim_timer > 0.0:
		_land_anim_timer = maxf(_land_anim_timer - dt, 0.0)

	_update_visuals(dt, horiz_vel, normal)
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

	# Continuous terrain-wall raycast along the orbit arm so vertical brick walls pull the
	# camera smoothly in instead of clipping inside, and release cleanly once clear.
	var safe_dist: float = cam_distance
	if is_inside_tree():
		var world: World3D = get_world_3d()
		if world != null:
			var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
			if space_state != null:
				var ray_end: Vector3 = pivot + back_dir * cam_distance
				var ray_q := PhysicsRayQueryParameters3D.create(
					pivot,
					ray_end,
					ObjectiveConfig.GROUND_COLLISION_LAYER_BIT
				)
				ray_q.collide_with_bodies = true
				ray_q.collide_with_areas = false
				var hit: Dictionary = space_state.intersect_ray(ray_q)
				if not hit.is_empty():
					var hit_dist: float = pivot.distance_to(hit["position"] as Vector3)
					safe_dist = minf(safe_dist, maxf(CAM_MIN_DISTANCE, hit_dist - CAM_WALL_PADDING))

	# Dense height-field probes guarantee clearance even before physics broadphase syncs.
	for frac: float in [0.25, 0.40, 0.55, 0.70, 0.85, 1.0]:
		var probe_d: float = cam_distance * frac
		var probe: Vector3 = pivot + back_dir * probe_d
		var min_y: float = TerrainMath.get_height(probe.x, probe.z) + CAM_TERRAIN_CLEARANCE
		if probe.y < min_y:
			safe_dist = minf(safe_dist, maxf(CAM_MIN_DISTANCE, probe_d * 0.86))

	safe_dist = maxf(safe_dist, CAM_MIN_DISTANCE)

	if dt > 0.0:
		var dist_rate: float = CAM_DIST_PULL_IN_SPEED if safe_dist < _cam_current_dist else CAM_DIST_RECOVER_SPEED
		_cam_current_dist = lerpf(_cam_current_dist, safe_dist, 1.0 - exp(-dist_rate * dt))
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

	# Smooth vertical terrain clearance lift so brushing a vertical brick wall clears the lip,
	# then smoothly eases back down to 0.0 (default pitch/height) once clear.
	var desired_cam_pos: Vector3 = pivot + back_dir * _cam_current_dist
	var cam_ground_y: float = TerrainMath.get_height(desired_cam_pos.x, desired_cam_pos.z)
	var min_cam_y: float = cam_ground_y + CAM_TERRAIN_CLEARANCE
	var target_lift: float = clampf(min_cam_y - desired_cam_pos.y, 0.0, CAM_MAX_WALL_LIFT)
	if dt > 0.0:
		var lift_rate: float = CAM_Y_LIFT_SPEED if target_lift > _cam_current_y_lift else CAM_Y_LIFT_RECOVER_SPEED
		_cam_current_y_lift = lerpf(_cam_current_y_lift, target_lift, 1.0 - exp(-lift_rate * dt))
	else:
		_cam_current_y_lift = target_lift

	# Dynamic FOV boost (70° -> 75°) during high-speed slides and b-hops for speed sensation.
	var horiz_spd: float = get_horizontal_speed()
	var base_spd: float = BASE_MOVE_SPEED * move_speed_mult
	var speed_boost_t: float = 0.0
	if _is_sliding:
		speed_boost_t = clampf((horiz_spd - base_spd * 0.85) / (base_spd * 0.9), 0.35, 1.0)
	elif horiz_spd > base_spd * 1.12:
		speed_boost_t = clampf((horiz_spd - base_spd * 1.12) / (base_spd * 0.85), 0.0, 1.0)
	var target_fov: float = lerpf(CAM_FOV, CAM_BOOST_FOV, speed_boost_t)
	if dt > 0.0:
		_cam_current_fov = lerpf(_cam_current_fov, target_fov, 1.0 - exp(-CAM_FOV_LERP_SPEED * dt))
	else:
		_cam_current_fov = target_fov
	_camera.fov = _cam_current_fov

	var cam_pos: Vector3 = desired_cam_pos + Vector3(0.0, _cam_current_y_lift, 0.0) + shake_offset
	var hard_min_y: float = cam_ground_y + CAM_MIN_GRASS_CLEARANCE
	if cam_pos.y < hard_min_y:
		cam_pos.y = hard_min_y
	_camera.global_position = cam_pos
	var look_target: Vector3 = pivot + Vector3(shake_offset.x * 0.30, shake_offset.y * 0.25, shake_offset.z * 0.30)
	_camera.look_at(look_target, Vector3.UP)
