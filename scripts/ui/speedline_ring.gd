class_name SpeedlineRing
extends Control

const SEGMENTS: int = 16
const INNER_R: float = 0.86
const OUTER_R: float = 1.45
const SPEED_START: float = 24.0
const SPEED_RANGE: float = 22.0
const VIS_EPS: float = 0.01

var _shader_mat: ShaderMaterial = null
var _last_intensity: float = -1.0
var _enabled: bool = true
var _verts := PackedVector2Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

	var sh: Shader = load("res://shaders/speedline_ring.gdshader") as Shader
	if sh != null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh
		_shader_mat.set_shader_parameter("intensity", 0.0)
		_shader_mat.set_shader_parameter("u_rect_size", Vector2(1280.0, 800.0))
		material = _shader_mat

	_init_buffers()
	resized.connect(_rebuild_verts)


func _init_buffers() -> void:
	var vert_count: int = SEGMENTS * 2
	_verts.resize(vert_count)
	_uvs.resize(vert_count)
	_colors.resize(vert_count)
	_indices.resize(SEGMENTS * 6)

	for i: int in range(SEGMENTS):
		var a: float = (float(i) / float(SEGMENTS)) * TAU
		var ca: float = cos(a)
		var sa: float = sin(a)
		var vi: int = i * 2
		_uvs[vi] = Vector2(ca * INNER_R, sa * INNER_R)
		_uvs[vi + 1] = Vector2(ca * OUTER_R, sa * OUTER_R)
		_colors[vi] = Color.WHITE
		_colors[vi + 1] = Color.WHITE

		var ni: int = ((i + 1) % SEGMENTS) * 2
		var ii: int = i * 6
		_indices[ii] = vi
		_indices[ii + 1] = vi + 1
		_indices[ii + 2] = ni + 1
		_indices[ii + 3] = vi
		_indices[ii + 4] = ni + 1
		_indices[ii + 5] = ni


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_rebuild_verts()


func sync_viewport_size(vp_size: Vector2) -> void:
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	position = Vector2.ZERO
	size = vp_size
	_rebuild_verts()


func _rebuild_verts() -> void:
	var eff_size: Vector2 = size
	if eff_size.x <= 0.0 or eff_size.y <= 0.0:
		var vp: Viewport = get_viewport()
		if vp != null:
			eff_size = vp.get_visible_rect().size
	if eff_size.x <= 0.0 or eff_size.y <= 0.0:
		return
	var half: Vector2 = eff_size * 0.5
	for i: int in range(SEGMENTS):
		var vi: int = i * 2
		_verts[vi] = half + Vector2(_uvs[vi].x * half.x, _uvs[vi].y * half.y)
		_verts[vi + 1] = half + Vector2(_uvs[vi + 1].x * half.x, _uvs[vi + 1].y * half.y)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("u_rect_size", eff_size)
	queue_redraw()


func set_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if not _enabled:
		visible = false
		if _shader_mat != null and _last_intensity != 0.0:
			_last_intensity = 0.0
			_shader_mat.set_shader_parameter("intensity", 0.0)


func set_speed(horiz_spd: float) -> void:
	if not _enabled:
		if visible:
			visible = false
		return
	var intensity: float = clampf((horiz_spd - SPEED_START) / SPEED_RANGE, 0.0, 1.0)
	var show_ring: bool = intensity > VIS_EPS
	var became_visible: bool = show_ring and not visible
	if visible != show_ring:
		visible = show_ring
	if became_visible or (show_ring and (_verts.is_empty() or _verts[1] == Vector2.ZERO)):
		_rebuild_verts()
	if _shader_mat != null and absf(intensity - _last_intensity) > 0.005:
		_last_intensity = intensity
		_shader_mat.set_shader_parameter("intensity", intensity)


func _draw() -> void:
	if _verts.is_empty() or _verts[1] == Vector2.ZERO:
		return
	RenderingServer.canvas_item_add_triangle_array(
		get_canvas_item(),
		_indices,
		_verts,
		_colors,
		_uvs
	)
