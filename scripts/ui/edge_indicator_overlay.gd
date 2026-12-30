class_name EdgeIndicatorOverlay
extends Control

const SAFE_MARGIN: float = 38.0
const ELEV_THRESH: float = 8.0
const PORTAL_ACTIVE_COL := Color(1.0, 0.48, 0.22, 0.96)
const PORTAL_DISCOVERED_COL := Color(1.0, 0.24, 0.24, 0.96)
const PORTAL_DORMANT_COL := Color(0.76, 0.58, 1.0, 0.92)
const PORTAL_OVERTIME_COL := Color(0.32, 0.98, 0.88, 1.0)
const PORTAL_OVERTIME_GOLD := Color(1.0, 0.86, 0.28, 0.98)
const SHRINE_COL := Color(0.36, 0.95, 1.0, 0.95)
const MINIBOSS_COL := Color(1.0, 0.22, 0.26, 0.98)
const CHEV_UP_COL := Color(1.0, 0.96, 0.52, 1.0)
const CHEV_DN_COL := Color(0.78, 0.88, 0.96, 0.90)

var _atlas: Texture2D = null
var _cam: Camera3D = null
var _player_pos: Vector3 = Vector3.ZERO
var _portal_pos: Vector3 = Vector3.ZERO
var _portal_valid: bool = false
var _portal_active: bool = false
var _portal_state: int = 0
var _miniboss_pos: Vector3 = Vector3.ZERO
var _miniboss_active: bool = false
var _shrine_pos := PackedVector3Array()
var _shrine_done := PackedByteArray()
var _shrine_count: int = 0
var _near_idx: Array[int] = [-1, -1]
var _near_dsq: Array[float] = [1.0e20, 1.0e20]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_atlas = MinimapBaker.bake_icon_atlas()
	_shrine_pos.resize(16)
	_shrine_done.resize(16)


static func project_poi(cam: Camera3D, world_pos: Vector3, vp_size: Vector2, margin: float) -> Dictionary:
	if cam == null or vp_size.x <= 2.0 or vp_size.y <= 2.0:
		return {"pos": vp_size * 0.5, "angle": 0.0, "on_screen": true, "dir": Vector2.ZERO}
	var local: Vector3 = cam.to_local(world_pos)
	var center: Vector2 = vp_size * 0.5
	var m: float = minf(margin, minf(center.x, center.y) - 4.0)
	var half_box := Vector2(maxf(center.x - m, 1.0), maxf(center.y - m, 1.0))

	if local.z < -0.05 and not cam.is_position_behind(world_pos):
		var sp: Vector2 = cam.unproject_position(world_pos)
		if sp.x >= m and sp.x <= vp_size.x - m and sp.y >= m and sp.y <= vp_size.y - m:
			return {"pos": sp, "angle": 0.0, "on_screen": true, "dir": Vector2.ZERO}

	# Continuous view-space vector avoids flips/NaNs even at -72 deg downward pitch.
	var dir := Vector2(local.x, -local.y)
	var len_sq: float = dir.length_squared()
	if len_sq < 0.00001:
		dir = Vector2(0.0, 1.0)
	else:
		dir = dir / sqrt(len_sq)

	var tx: float = half_box.x / absf(dir.x) if absf(dir.x) > 0.0001 else 1.0e20
	var ty: float = half_box.y / absf(dir.y) if absf(dir.y) > 0.0001 else 1.0e20
	var edge_pos: Vector2 = center + dir * minf(tx, ty)
	var angle: float = atan2(dir.x, -dir.y)
	return {"pos": edge_pos, "angle": angle, "on_screen": false, "dir": dir}


func set_frame_state(
	cam: Camera3D,
	player_pos: Vector3,
	shrine_pos: PackedVector3Array,
	shrine_done: PackedByteArray,
	shrine_count: int,
	portal_pos: Vector3,
	portal_valid: bool,
	portal_active: bool,
	miniboss_pos: Vector3 = Vector3.ZERO,
	miniboss_active: bool = false,
	portal_state: int = -1
) -> void:
	_cam = cam
	_player_pos = player_pos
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
	_shrine_count = mini(shrine_count, _shrine_pos.size())
	for i: int in range(_shrine_count):
		_shrine_pos[i] = shrine_pos[i]
		_shrine_done[i] = shrine_done[i]
	queue_redraw()


func _draw() -> void:
	if _atlas == null or _cam == null or size.x <= 4.0 or size.y <= 4.0:
		return

	# Priority 0: Active timed Miniboss or Elder Bark Boss (crimson diamond arrow if off-screen).
	if _miniboss_active:
		var mb_proj: Dictionary = project_poi(_cam, _miniboss_pos, size, SAFE_MARGIN)
		if not bool(mb_proj["on_screen"]):
			var mb_pos: Vector2 = mb_proj["pos"] as Vector2
			var mb_ang: float = float(mb_proj["angle"])
			var mb_dy: float = _miniboss_pos.y - _player_pos.y
			draw_set_transform(mb_pos, mb_ang, Vector2.ONE)
			draw_texture_rect_region(_atlas, Rect2(-12.0, -16.0, 24.0, 24.0), MinimapBaker.RECT_EDGE_ARROW, MINIBOSS_COL)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var out_pts := PackedVector2Array([
				mb_pos + Vector2(0.0, -8.5),
				mb_pos + Vector2(8.5, 0.0),
				mb_pos + Vector2(0.0, 8.5),
				mb_pos + Vector2(-8.5, 0.0),
			])
			var in_pts := PackedVector2Array([
				mb_pos + Vector2(0.0, -6.0),
				mb_pos + Vector2(6.0, 0.0),
				mb_pos + Vector2(0.0, 6.0),
				mb_pos + Vector2(-6.0, 0.0),
			])
			draw_colored_polygon(out_pts, Color(0.06, 0.02, 0.04, 0.96))
			draw_colored_polygon(in_pts, MINIBOSS_COL)
			if mb_dy >= ELEV_THRESH:
				draw_texture_rect_region(_atlas, Rect2(mb_pos.x - 5.0, mb_pos.y - 20.0, 10.0, 10.0), MinimapBaker.RECT_CHEVRON_UP, CHEV_UP_COL)
			elif mb_dy <= -ELEV_THRESH:
				draw_texture_rect_region(_atlas, Rect2(mb_pos.x - 5.0, mb_pos.y + 10.0, 10.0, 10.0), MinimapBaker.RECT_CHEVRON_DOWN, CHEV_DN_COL)

	# Priority 1: Boss Portal (hidden while HIDDEN; red when DISCOVERED; live Boss marker replaces it during BOSS_ACTIVE; cyan-gold when PORTAL_OPEN_OVERTIME).
	var show_portal_arrow: bool = _portal_valid and _portal_state != 0 and not (_portal_state == 2 and _miniboss_active)
	if show_portal_arrow:
		var p_proj: Dictionary = project_poi(_cam, _portal_pos, size, SAFE_MARGIN)
		if not bool(p_proj["on_screen"]):
			var pcol: Color = PORTAL_DISCOVERED_COL
			if _portal_state == 2:
				pcol = PORTAL_ACTIVE_COL
			elif _portal_state == 3:
				pcol = PORTAL_OVERTIME_COL
			var p_pos: Vector2 = p_proj["pos"] as Vector2
			if _portal_state == 3:
				draw_circle(p_pos, 11.5, PORTAL_OVERTIME_GOLD)
			_draw_indicator(p_pos, float(p_proj["angle"]), MinimapBaker.RECT_PORTAL, pcol, _portal_pos.y - _player_pos.y)

	# Priority 2: Nearest 1-2 active uncompleted shrines.
	_near_idx[0] = -1
	_near_idx[1] = -1
	_near_dsq[0] = 1.0e20
	_near_dsq[1] = 1.0e20
	for i: int in range(_shrine_count):
		if _shrine_done[i] != 0:
			continue
		var dsq: float = _shrine_pos[i].distance_squared_to(_player_pos)
		if dsq < _near_dsq[0]:
			_near_dsq[1] = _near_dsq[0]
			_near_idx[1] = _near_idx[0]
			_near_dsq[0] = dsq
			_near_idx[0] = i
		elif dsq < _near_dsq[1]:
			_near_dsq[1] = dsq
			_near_idx[1] = i

	for slot: int in range(2):
		var si: int = _near_idx[slot]
		if si < 0:
			continue
		var spos: Vector3 = _shrine_pos[si]
		var s_proj: Dictionary = project_poi(_cam, spos, size, SAFE_MARGIN)
		if not bool(s_proj["on_screen"]):
			_draw_indicator(s_proj["pos"] as Vector2, float(s_proj["angle"]), MinimapBaker.RECT_SHRINE_ACTIVE, SHRINE_COL, spos.y - _player_pos.y)


func _draw_indicator(pos: Vector2, angle: float, icon_rect: Rect2, col: Color, dy: float) -> void:
	draw_set_transform(pos, angle, Vector2.ONE)
	draw_texture_rect_region(_atlas, Rect2(-10.0, -14.0, 20.0, 20.0), MinimapBaker.RECT_EDGE_ARROW, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var icon_col: Color = col
	if dy <= -ELEV_THRESH:
		icon_col.a *= 0.78
	draw_texture_rect_region(_atlas, Rect2(pos.x - 6.0, pos.y - 6.0, 12.0, 12.0), icon_rect, icon_col)
	if dy >= ELEV_THRESH:
		draw_texture_rect_region(_atlas, Rect2(pos.x - 5.0, pos.y - 18.0, 10.0, 10.0), MinimapBaker.RECT_CHEVRON_UP, CHEV_UP_COL)
	elif dy <= -ELEV_THRESH:
		draw_texture_rect_region(_atlas, Rect2(pos.x - 5.0, pos.y + 8.0, 10.0, 10.0), MinimapBaker.RECT_CHEVRON_DOWN, CHEV_DN_COL)
