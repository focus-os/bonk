class_name BlobShadowLayer
extends Node3D

const BLOB_TEXTURE: Texture2D = preload("res://assets/textures/blob_shadow.png")
const MAX_DYNAMIC_SLOTS: int = 8
const NORMAL_LIFT: float = 0.07

var _mmi: MultiMeshInstance3D
var _mm: MultiMesh
var _static_entries: Array[Dictionary] = []
var _dynamic_transforms: Array[Transform3D] = []
var _dynamic_colors: Array[Color] = []


func _init() -> void:
	_dynamic_transforms.resize(MAX_DYNAMIC_SLOTS)
	_dynamic_colors.resize(MAX_DYNAMIC_SLOTS)
	for i: int in range(MAX_DYNAMIC_SLOTS):
		_dynamic_transforms[i] = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
		_dynamic_colors[i] = Color(1.0, 1.0, 1.0, 0.0)


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -1
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = BLOB_TEXTURE

	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = plane
	_mm.instance_count = MAX_DYNAMIC_SLOTS + _static_entries.size()

	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "BlobShadowMultiMesh"
	_mmi.multimesh = _mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.extra_cull_margin = 2.0
	add_child(_mmi)

	_rebuild_multimesh()


func set_static_shadows(entries: Array[Dictionary]) -> void:
	_static_entries = entries.duplicate()
	if _mm != null:
		_rebuild_multimesh()


func set_dynamic_shadow(slot: int, pos: Vector3, normal: Vector3, radius: float, opacity: float) -> void:
	if slot < 0 or slot >= MAX_DYNAMIC_SLOTS:
		return
	var clamped_alpha: float = clampf(opacity, 0.0, 1.0)
	var xform: Transform3D = _make_shadow_transform(pos, normal, radius) if (radius > 0.001 and clamped_alpha > 0.001) else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var col := Color(1.0, 1.0, 1.0, clamped_alpha)
	_dynamic_transforms[slot] = xform
	_dynamic_colors[slot] = col
	if _mm != null and slot < _mm.instance_count:
		_mm.set_instance_transform(slot, xform)
		_mm.set_instance_color(slot, col)


func clear_dynamic_shadows() -> void:
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var clear_col := Color(1.0, 1.0, 1.0, 0.0)
	for i: int in range(MAX_DYNAMIC_SLOTS):
		_dynamic_transforms[i] = hidden
		_dynamic_colors[i] = clear_col
		if _mm != null and i < _mm.instance_count:
			_mm.set_instance_transform(i, hidden)
			_mm.set_instance_color(i, clear_col)


func _rebuild_multimesh() -> void:
	if _mm == null:
		return
	var total: int = MAX_DYNAMIC_SLOTS + _static_entries.size()
	if _mm.instance_count != total:
		_mm.instance_count = total
	for i: int in range(MAX_DYNAMIC_SLOTS):
		_mm.set_instance_transform(i, _dynamic_transforms[i])
		_mm.set_instance_color(i, _dynamic_colors[i])
	for i: int in range(_static_entries.size()):
		var entry: Dictionary = _static_entries[i]
		var pos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		var normal: Vector3 = entry.get("normal", Vector3.UP) as Vector3
		var radius: float = float(entry.get("radius", 1.0))
		var opacity: float = float(entry.get("opacity", 0.45))
		var idx: int = MAX_DYNAMIC_SLOTS + i
		_mm.set_instance_transform(idx, _make_shadow_transform(pos, normal, radius))
		_mm.set_instance_color(idx, Color(1.0, 1.0, 1.0, clampf(opacity, 0.0, 1.0)))


static func _make_shadow_transform(pos: Vector3, normal: Vector3, radius: float) -> Transform3D:
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.001:
		n = Vector3.UP
	var ref: Vector3 = Vector3.RIGHT if absf(n.dot(Vector3.RIGHT)) < 0.95 else Vector3.BACK
	var z_axis: Vector3 = ref.cross(n).normalized()
	var x_axis: Vector3 = n.cross(z_axis).normalized()
	var diameter: float = maxf(radius, 0.0) * 2.0
	var basis := Basis(x_axis * diameter, n, z_axis * diameter)
	return Transform3D(basis, pos + n * NORMAL_LIFT)
