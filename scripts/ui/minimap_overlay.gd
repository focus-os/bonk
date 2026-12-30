class_name MinimapOverlay
extends Control

const MAX_ENEMIES: int = 550
const SWARM_HZ_INTERVAL: float = 0.05 # 20 Hz
const RADAR_RADIUS_JOG: float = 85.0
const RADAR_RADIUS_FAST: float = 120.0
const RADAR_SPEED_JOG: float = 14.0
const RADAR_SPEED_FAST: float = 45.0
const CORNER_R_FRAC: float = 0.14
const ELEV_THRESH: float = 8.0
const ENEMY_ELEV_THRESH: float = 10.0

const ENEMY_SAME_COL := Color(1.0, 0.22, 0.22, 1.0)
const ENEMY_DIM_COL := Color(0.65, 0.15, 0.20, 0.55)
const SHRINE_ACTIVE_COL := Color(0.36, 0.95, 1.0, 1.0)
const SHRINE_DONE_COL := Color(0.62, 0.72, 0.68, 0.68)
const CHEST_COL := Color(1.0, 0.84, 0.26, 1.0)
const PORTAL_ACTIVE_COL := Color(1.0, 0.48, 0.22, 1.0)
const PORTAL_DISCOVERED_COL := Color(1.0, 0.24, 0.24, 1.0)
const PORTAL_DORMANT_COL := Color(0.76, 0.58, 1.0, 0.95)
const PORTAL_OVERTIME_COL := Color(0.32, 0.98, 0.88, 1.0)
const PORTAL_OVERTIME_GOLD := Color(1.0, 0.86, 0.28, 1.0)
const AURA_RING_COL := Color(0.32, 0.94, 1.0, 0.42)
const PLAYER_COL := Color(1.0, 1.0, 1.0, 0.98)
const MINIBOSS_COL := Color(1.0, 0.20, 0.24, 1.0)
const CHEV_UP_COL := Color(1.0, 0.96, 0.52, 1.0)
const CHEV_DN_COL := Color(0.78, 0.88, 0.96, 0.88)

var _bg_rect: ColorRect = null
var _bg_mat: ShaderMaterial = null
var _enemy_mmi: MultiMeshInstance2D = null
var _enemy_mm: MultiMesh = null
var _mm_buf := PackedFloat32Array()
var _atlas: Texture2D = null

var _player_pos: Vector3 = Vector3.ZERO
var _cam_yaw: float = 0.0
var _horiz_spd: float = 0.0
var _aura_radius_m: float = 3.8
var _north_up: bool = false
var _radar_radius_m: float = RADAR_RADIUS_JOG
var _swarm_timer: float = SWARM_HZ_INTERVAL

# Preallocated POI buffers (zero per-frame heap allocations in _draw()).
var _shrine_pos := PackedVector3Array()
var _shrine_done := PackedByteArray()
var _shrine_count: int = 0
var _chest_pos := PackedVector3Array()
var _chest_opened := PackedByteArray()
var _chest_count: int = 0
var _portal_pos: Vector3 = Vector3.ZERO
var _portal_valid: bool = false
var _portal_active: bool = false
var _portal_state: int = 0
var _miniboss_pos: Vector3 = Vector3.ZERO
var _miniboss_active: bool = false

var _has_enemies: bool = false
var _enemy_positions := PackedVector3Array()
var _enemy_count: int = 0


const SUPER_GEM_COL := Color(0.76, 0.34, 1.0, 0.98)
const MAX_SUPER_GEMS: int = 64

var _super_gem_pos := PackedVector3Array()
var _super_gem_count: int = 0
var _super_gem_poly_out := PackedVector2Array()
var _super_gem_poly_in := PackedVector2Array()

const MAX_EXTRA_POIS: int = 32
const EXTRA_POI_COLORS: Array[Color] = [
	Color(1.0, 0.56, 0.14, 1.0), # Greed (orange)
	Color(0.22, 0.88, 0.80, 1.0), # Moai (teal)
	Color(1.0, 0.94, 0.72, 1.0), # Shady Guy (gold-white)
	Color(0.24, 0.96, 1.0, 1.0), # Magnet (cyan)
	Color(0.98, 0.28, 0.90, 1.0), # Challenge (magenta)
	Color(0.56, 1.0, 0.24, 1.0), # Microwave (lime)
]
var _extra_poi_pos := PackedVector3Array()
var _extra_poi_kind := PackedByteArray()
var _extra_poi_count: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atlas = MinimapBaker.bake_icon_atlas()
	_shrine_pos.resize(16)
	_shrine_done.resize(16)
	_chest_pos.resize(32)
	_chest_opened.resize(32)
	_super_gem_pos.resize(MAX_SUPER_GEMS)
	_super_gem_poly_out.resize(4)
	_super_gem_poly_in.resize(4)
	_mm_buf.resize(MAX_ENEMIES * 12)
	_setup_bg_and_swarm()


func _setup_bg_and_swarm() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.name = "MinimapBg"
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.show_behind_parent = true
	var sh: Shader = load("res://shaders/minimap_bg.gdshader") as Shader
	if sh != null:
		_bg_mat = ShaderMaterial.new()
		_bg_mat.shader = sh
		_bg_mat.set_shader_parameter("u_corner_r", CORNER_R_FRAC)
		_bg_mat.set_shader_parameter("u_border_col", Vector4(0.08, 0.10, 0.09, 0.95))
		_bg_rect.material = _bg_mat
	add_child(_bg_rect)

	var quad := QuadMesh.new()
	quad.size = Vector2(3.0, 3.0)
	_enemy_mm = MultiMesh.new()
	_enemy_mm.transform_format = MultiMesh.TRANSFORM_2D
	_enemy_mm.use_colors = true
	_enemy_mm.mesh = quad
	_enemy_mm.instance_count = MAX_ENEMIES
	_enemy_mm.visible_instance_count = 0

	_enemy_mmi = MultiMeshInstance2D.new()
	_enemy_mmi.name = "EnemySwarmMMI"
	_enemy_mmi.multimesh = _enemy_mm
	_enemy_mmi.z_index = 0
	add_child(_enemy_mmi)


func set_map_texture(tex: Texture2D) -> void:
	if _bg_mat != null and tex != null:
		_bg_mat.set_shader_parameter("u_map_tex", tex)


func set_north_up(north_up: bool) -> void:
	_north_up = north_up
	_sync_bg_shader()
	queue_redraw()


func set_frame_state(
	player_pos: Vector3,
	cam_yaw: float,
	horiz_spd: float,
	aura_radius_m: float,
	enemy_positions: PackedVector3Array,
	enemy_count: int,
	shrine_pos: PackedVector3Array,
	shrine_done: PackedByteArray,
	shrine_count: int,
	chest_pos: PackedVector3Array,
	chest_opened: PackedByteArray,
	chest_count: int,
	portal_pos: Vector3,
	portal_valid: bool,
	portal_active: bool,
	delta: float,
	miniboss_pos: Vector3 = Vector3.ZERO,
	miniboss_active: bool = false,
	super_gem_pos: PackedVector3Array = PackedVector3Array(),
	super_gem_count: int = 0,
	portal_state: int = -1
) -> void:
	_player_pos = player_pos
	_cam_yaw = cam_yaw
	_horiz_spd = horiz_spd
	_aura_radius_m = aura_radius_m
	_enemy_positions = enemy_positions
	_enemy_count = mini(enemy_count, MAX_ENEMIES)
	_has_enemies = _enemy_count > 0

	_shrine_count = mini(shrine_count, _shrine_pos.size())
	for i: int in range(_shrine_count):
		_shrine_pos[i] = shrine_pos[i]
		_shrine_done[i] = shrine_done[i]

	_chest_count = mini(chest_count, _chest_pos.size())
	for i: int in range(_chest_count):
		_chest_pos[i] = chest_pos[i]
		_chest_opened[i] = chest_opened[i]

	_super_gem_count = mini(super_gem_count, mini(_super_gem_pos.size(), super_gem_pos.size()))
	for i: int in range(_super_gem_count):
		_super_gem_pos[i] = super_gem_pos[i]

	_portal_pos = portal_pos
	_portal_valid = portal_valid
	_portal_active = portal_active
	if portal_state >= 0:
		_portal_state = portal_state
	elif not portal_valid:
		_portal_state = 0
	elif portal_active:
		_portal_state = 2
	else:
		_portal_state = 1
	_miniboss_pos = miniboss_pos
	_miniboss_active = miniboss_active

	var dt: float = clampf(delta, 0.0, 0.05)
	var spd_t: float = clampf((horiz_spd - RADAR_SPEED_JOG) / (RADAR_SPEED_FAST - RADAR_SPEED_JOG), 0.0, 1.0)
	var target_r: float = lerpf(RADAR_RADIUS_JOG, RADAR_RADIUS_FAST, spd_t)
	_radar_radius_m = lerpf(_radar_radius_m, target_r, 1.0 - exp(-8.0 * dt))

	_sync_bg_shader()

	_swarm_timer += dt
	if _swarm_timer >= SWARM_HZ_INTERVAL:
		_swarm_timer = 0.0
		_upload_enemy_swarm()

	queue_redraw()


func set_extra_pois(poi_pos: PackedVector3Array, poi_kind: PackedByteArray, poi_count: int) -> void:
	if _extra_poi_pos.size() < MAX_EXTRA_POIS:
		_extra_poi_pos.resize(MAX_EXTRA_POIS)
		_extra_poi_kind.resize(MAX_EXTRA_POIS)
	var n: int = mini(poi_count, mini(MAX_EXTRA_POIS, mini(poi_pos.size(), poi_kind.size())))
	_extra_poi_count = n
	for i: int in range(n):
		_extra_poi_pos[i] = poi_pos[i]
		_extra_poi_kind[i] = poi_kind[i]


func _sync_bg_shader() -> void:
	if _bg_mat == null:
		return
	var inv_world: float = 1.0 / (TerrainMath.HALF_WORLD * 2.0)
	var u: float = (_player_pos.x + TerrainMath.HALF_WORLD) * inv_world
	var v: float = (_player_pos.z + TerrainMath.HALF_WORLD) * inv_world
	var uv_span: float = _radar_radius_m / TerrainMath.HALF_WORLD
	var rot_rad: float = 0.0 if _north_up else _cam_yaw
	_bg_mat.set_shader_parameter("u_player_uv", Vector2(u, v))
	_bg_mat.set_shader_parameter("u_uv_span", uv_span)
	_bg_mat.set_shader_parameter("u_rot_rad", rot_rad)


func _world_to_radar(world_pos: Vector3, px_per_m: float, c_rot: float, s_rot: float) -> Vector2:
	var dx: float = world_pos.x - _player_pos.x
	var dz: float = world_pos.z - _player_pos.z
	if _north_up:
		return Vector2(dx * px_per_m, dz * px_per_m)
	# Heading-up: cam_fwd = (-sin(yaw), -cos(yaw)), cam_right = (cos(yaw), -sin(yaw)).
	return Vector2((dx * c_rot - dz * s_rot) * px_per_m, (dx * s_rot + dz * c_rot) * px_per_m)


func _upload_enemy_swarm() -> void:
	if _enemy_mm == null or size.x <= 4.0:
		return
	var half: float = size.x * 0.5
	var lim: float = maxf(half - 5.0, 2.0)
	var corner_r: float = size.x * CORNER_R_FRAC
	var box_b: float = maxf(lim - corner_r, 0.0)
	var px_per_m: float = half / maxf(_radar_radius_m, 1.0)
	var c_rot: float = cos(_cam_yaw)
	var s_rot: float = sin(_cam_yaw)

	var vis: int = 0
	var count: int = _enemy_count
	if _has_enemies and count <= _enemy_positions.size():
		for i: int in range(count):
			var ep: Vector3 = _enemy_positions[i]
			var dx: float = ep.x - _player_pos.x
			var dz: float = ep.z - _player_pos.z
			var rx: float
			var ry: float
			if _north_up:
				rx = dx * px_per_m
				ry = dz * px_per_m
			else:
				rx = (dx * c_rot - dz * s_rot) * px_per_m
				ry = (dx * s_rot + dz * c_rot) * px_per_m

			# Rounded-square SDF clip.
			var qx: float = absf(rx) - box_b
			var qy: float = absf(ry) - box_b
			var ox: float = maxf(qx, 0.0)
			var oy: float = maxf(qy, 0.0)
			var sd: float = sqrt(ox * ox + oy * oy) + minf(maxf(qx, qy), 0.0) - corner_r
			if sd > 0.0:
				continue

			var dy: float = absf(ep.y - _player_pos.y)
			var col: Color = ENEMY_SAME_COL if dy < ENEMY_ELEV_THRESH else ENEMY_DIM_COL
			var o: int = vis * 12
			_mm_buf[o] = 1.0
			_mm_buf[o + 1] = 0.0
			_mm_buf[o + 2] = 0.0
			_mm_buf[o + 3] = half + rx
			_mm_buf[o + 4] = 0.0
			_mm_buf[o + 5] = 1.0
			_mm_buf[o + 6] = 0.0
			_mm_buf[o + 7] = half + ry
			_mm_buf[o + 8] = col.r
			_mm_buf[o + 9] = col.g
			_mm_buf[o + 10] = col.b
			_mm_buf[o + 11] = col.a
			vis += 1
			if vis >= MAX_ENEMIES:
				break

	_enemy_mm.visible_instance_count = vis
	if vis > 0:
		RenderingServer.multimesh_set_buffer(_enemy_mm.get_rid(), _mm_buf)


static func clamp_rounded_rim(rel: Vector2, half_sz: float, corner_r: float) -> Vector2:
	var cr: float = clampf(corner_r, 0.0, half_sz)
	var b: float = half_sz - cr
	var ax: float = absf(rel.x)
	var ay: float = absf(rel.y)
	var qx: float = ax - b
	var qy: float = ay - b
	var ox: float = maxf(qx, 0.0)
	var oy: float = maxf(qy, 0.0)
	if sqrt(ox * ox + oy * oy) + minf(maxf(qx, qy), 0.0) - cr <= 0.0:
		return rel

	var t: float = 1.0
	if ax > 0.0001 and ay * (half_sz / ax) <= b:
		t = half_sz / ax
	elif ay > 0.0001 and ax * (half_sz / ay) <= b:
		t = half_sz / ay
	else:
		# Exact ray-circle intersection against corner arc centered at (b, b).
		var a_q: float = ax * ax + ay * ay
		if a_q > 0.00001:
			var hb: float = b * (ax + ay)
			var c_q: float = 2.0 * b * b - cr * cr
			var disc: float = maxf(hb * hb - a_q * c_q, 0.0)
			t = (hb + sqrt(disc)) / a_q
	return rel * clampf(t, 0.0, 1.0)


func _draw() -> void:
	if _atlas == null or size.x <= 4.0:
		return
	var half: float = size.x * 0.5
	var center := Vector2(half, half)
	var px_per_m: float = half / maxf(_radar_radius_m, 1.0)
	var rim_half: float = maxf(half - 8.0, 4.0)
	var rim_cr: float = size.x * CORNER_R_FRAC * 0.85
	var c_rot: float = cos(_cam_yaw)
	var s_rot: float = sin(_cam_yaw)

	# 1. Kill Aura ring scaled to aura_radius_m * px_per_m.
	var aura_r_px: float = clampf(_aura_radius_m * px_per_m, 6.0, half - 4.0)
	draw_texture_rect_region(
		_atlas,
		Rect2(center.x - aura_r_px, center.y - aura_r_px, aura_r_px * 2.0, aura_r_px * 2.0),
		MinimapBaker.RECT_AURA,
		AURA_RING_COL
	)

	# 2. Unopened chests (clipped inside rim).
	for i: int in range(_chest_count):
		if _chest_opened[i] != 0:
			continue
		var rel: Vector2 = _world_to_radar(_chest_pos[i], px_per_m, c_rot, s_rot)
		if rel.x < -rim_half or rel.x > rim_half or rel.y < -rim_half or rel.y > rim_half:
			continue
		var cp: Vector2 = center + rel
		draw_texture_rect_region(_atlas, Rect2(cp.x - 4.5, cp.y - 4.5, 9.0, 9.0), MinimapBaker.RECT_CHEST, CHEST_COL)

	# 2a. Forest Stage 1 interactables (color-coded dots clipped inside rim).
	for i: int in range(_extra_poi_count):
		var erel: Vector2 = _world_to_radar(_extra_poi_pos[i], px_per_m, c_rot, s_rot)
		if erel.x < -rim_half or erel.x > rim_half or erel.y < -rim_half or erel.y > rim_half:
			continue
		var ekind: int = clampi(int(_extra_poi_kind[i]), 0, EXTRA_POI_COLORS.size() - 1)
		var ep: Vector2 = center + erel
		draw_circle(ep, 4.4, Color(0.04, 0.06, 0.10, 0.90))
		draw_circle(ep, 3.0, EXTRA_POI_COLORS[ekind])

	# 2b. Super-Gems (>= 50 XP, rim-clamped violet diamonds).
	for i: int in range(_super_gem_count):
		var grel: Vector2 = _world_to_radar(_super_gem_pos[i], px_per_m, c_rot, s_rot)
		var gcl: Vector2 = clamp_rounded_rim(grel, rim_half, rim_cr)
		var gp: Vector2 = center + gcl
		_super_gem_poly_out[0] = gp + Vector2(0.0, -5.5)
		_super_gem_poly_out[1] = gp + Vector2(5.5, 0.0)
		_super_gem_poly_out[2] = gp + Vector2(0.0, 5.5)
		_super_gem_poly_out[3] = gp + Vector2(-5.5, 0.0)
		_super_gem_poly_in[0] = gp + Vector2(0.0, -3.7)
		_super_gem_poly_in[1] = gp + Vector2(3.7, 0.0)
		_super_gem_poly_in[2] = gp + Vector2(0.0, 3.7)
		_super_gem_poly_in[3] = gp + Vector2(-3.7, 0.0)
		draw_colored_polygon(_super_gem_poly_out, Color(0.08, 0.02, 0.14, 0.94))
		draw_colored_polygon(_super_gem_poly_in, SUPER_GEM_COL)

	# 3. Shrines (active shrines clamp to rounded rim; completed show subtle dot).
	for i: int in range(_shrine_count):
		var sp: Vector3 = _shrine_pos[i]
		var done: bool = _shrine_done[i] != 0
		var rel: Vector2 = _world_to_radar(sp, px_per_m, c_rot, s_rot)
		if done:
			if absf(rel.x) > rim_half or absf(rel.y) > rim_half:
				continue
			var dp: Vector2 = center + rel
			draw_texture_rect_region(_atlas, Rect2(dp.x - 5.0, dp.y - 5.0, 10.0, 10.0), MinimapBaker.RECT_SHRINE_DONE, SHRINE_DONE_COL)
		else:
			var cl: Vector2 = clamp_rounded_rim(rel, rim_half, rim_cr)
			var dy: float = sp.y - _player_pos.y
			var col: Color = SHRINE_ACTIVE_COL
			if dy <= -ELEV_THRESH:
				col.a *= 0.72
			var ip: Vector2 = center + cl
			draw_texture_rect_region(_atlas, Rect2(ip.x - 6.5, ip.y - 6.5, 13.0, 13.0), MinimapBaker.RECT_SHRINE_ACTIVE, col)
			if dy >= ELEV_THRESH:
				draw_texture_rect_region(_atlas, Rect2(ip.x - 4.5, ip.y - 12.5, 9.0, 9.0), MinimapBaker.RECT_CHEVRON_UP, CHEV_UP_COL)
			elif dy <= -ELEV_THRESH:
				draw_texture_rect_region(_atlas, Rect2(ip.x - 4.5, ip.y + 3.5, 9.0, 9.0), MinimapBaker.RECT_CHEVRON_DOWN, CHEV_DN_COL)

	# 4. Boss Portal (hidden while HIDDEN; red when DISCOVERED; live Boss marker replaces it during BOSS_ACTIVE; cyan-gold when PORTAL_OPEN_OVERTIME).
	var show_portal_icon: bool = _portal_valid and _portal_state != 0 and not (_portal_state == 2 and _miniboss_active)
	if show_portal_icon:
		var prel: Vector2 = _world_to_radar(_portal_pos, px_per_m, c_rot, s_rot)
		var pcl: Vector2 = clamp_rounded_rim(prel, rim_half, rim_cr)
		var pdy: float = _portal_pos.y - _player_pos.y
		var pcol: Color = PORTAL_DISCOVERED_COL
		var psz: float = 16.0
		if _portal_state == 2:
			pcol = PORTAL_ACTIVE_COL
		elif _portal_state == 3:
			pcol = PORTAL_OVERTIME_COL
			psz = 18.0
		if pdy <= -ELEV_THRESH and _portal_state != 3:
			pcol.a *= 0.72
		var pp: Vector2 = center + pcl
		if _portal_state == 3:
			draw_rect(Rect2(pp.x - 10.5, pp.y - 10.5, 21.0, 21.0), PORTAL_OVERTIME_GOLD, false, 2.0)
		draw_texture_rect_region(_atlas, Rect2(pp.x - psz * 0.5, pp.y - psz * 0.5, psz, psz), MinimapBaker.RECT_PORTAL, pcol)
		if pdy >= ELEV_THRESH:
			draw_texture_rect_region(_atlas, Rect2(pp.x - 5.0, pp.y - 14.0, 10.0, 10.0), MinimapBaker.RECT_CHEVRON_UP, CHEV_UP_COL)
		elif pdy <= -ELEV_THRESH:
			draw_texture_rect_region(_atlas, Rect2(pp.x - 5.0, pp.y + 4.0, 10.0, 10.0), MinimapBaker.RECT_CHEVRON_DOWN, CHEV_DN_COL)

	# 4b. Active timed Miniboss or Elder Bark Boss (rim-clamped crimson diamond).
	if _miniboss_active:
		var mrel: Vector2 = _world_to_radar(_miniboss_pos, px_per_m, c_rot, s_rot)
		var mcl: Vector2 = clamp_rounded_rim(mrel, rim_half, rim_cr)
		var mp: Vector2 = center + mcl
		var mdy: float = _miniboss_pos.y - _player_pos.y
		var m_out := PackedVector2Array([
			mp + Vector2(0.0, -7.5),
			mp + Vector2(7.5, 0.0),
			mp + Vector2(0.0, 7.5),
			mp + Vector2(-7.5, 0.0),
		])
		var m_in := PackedVector2Array([
			mp + Vector2(0.0, -5.2),
			mp + Vector2(5.2, 0.0),
			mp + Vector2(0.0, 5.2),
			mp + Vector2(-5.2, 0.0),
		])
		draw_colored_polygon(m_out, Color(0.05, 0.02, 0.04, 0.96))
		draw_colored_polygon(m_in, MINIBOSS_COL)
		if mdy >= ELEV_THRESH:
			draw_texture_rect_region(_atlas, Rect2(mp.x - 4.5, mp.y - 13.5, 9.0, 9.0), MinimapBaker.RECT_CHEVRON_UP, CHEV_UP_COL)
		elif mdy <= -ELEV_THRESH:
			draw_texture_rect_region(_atlas, Rect2(mp.x - 4.5, mp.y + 4.5, 9.0, 9.0), MinimapBaker.RECT_CHEVRON_DOWN, CHEV_DN_COL)

	# 5. Player heading cone at center (same atlas texture -> same draw call!).
	var cone_rot: float = -_cam_yaw if _north_up else 0.0
	draw_set_transform(center, cone_rot, Vector2.ONE)
	draw_texture_rect_region(_atlas, Rect2(-6.5, -8.0, 13.0, 13.0), MinimapBaker.RECT_PLAYER_CONE, PLAYER_COL)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
