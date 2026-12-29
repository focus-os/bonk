class_name BlobShadowLayer
extends Node3D

const BLOB_TEXTURE: Texture2D = preload("res://assets/textures/blob_shadow.png")
const MAX_DYNAMIC_SLOTS: int = 8
const MAX_ENEMY_SLOTS: int = 550
const NORMAL_LIFT: float = 0.07
const SHADOW_CUSTOM_AABB := AABB(Vector3(-320.0, -40.0, -320.0), Vector3(640.0, 200.0, 640.0))

var _mmi: MultiMeshInstance3D
var _mm: MultiMesh
var _static_entries: Array[Dictionary] = []
var _dynamic_transforms: Array[Transform3D] = []
var _dynamic_colors: Array[Color] = []
var _full_buf: PackedFloat32Array = PackedFloat32Array()
var _enemy_base: int = MAX_DYNAMIC_SLOTS
var _enemy_write_count: int = 0
var _last_enemy_count: int = 0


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
	_mm.use_custom_data = false
	_mm.mesh = plane
	_mm.custom_aabb = SHADOW_CUSTOM_AABB
	_mm.instance_count = MAX_DYNAMIC_SLOTS + _static_entries.size() + MAX_ENEMY_SLOTS
	_mm.visible_instance_count = MAX_DYNAMIC_SLOTS + _static_entries.size()

	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "BlobShadowMultiMesh"
	_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mmi.multimesh = _mm
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	if _full_buf.size() >= (slot + 1) * 16:
		_write_buf_slot(slot, xform, col)
	if _mm != null and slot < _mm.instance_count:
		_mm.set_instance_transform(slot, xform)
		_mm.set_instance_color(slot, col)


func clear_dynamic_shadows() -> void:
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var clear_col := Color(1.0, 1.0, 1.0, 0.0)
	for i: int in range(MAX_DYNAMIC_SLOTS):
		_dynamic_transforms[i] = hidden
		_dynamic_colors[i] = clear_col
		if _full_buf.size() >= (i + 1) * 16:
			_write_buf_slot(i, hidden, clear_col)
		if _mm != null and i < _mm.instance_count:
			_mm.set_instance_transform(i, hidden)
			_mm.set_instance_color(i, clear_col)


func set_enemy_shadows_begin() -> void:
	_enemy_write_count = 0


func push_enemy_shadow(rp: Vector3, ground_y: float, normal: Vector3, radius: float) -> void:
	if _enemy_write_count >= MAX_ENEMY_SLOTS or _mm == null:
		return
	var air_h: float = maxf(rp.y - ground_y, 0.0)
	var scale_f: float = clampf(1.0 - air_h * 0.08, 0.35, 1.0)
	var eff_r: float = maxf(radius * scale_f, 0.0)
	if eff_r <= 0.001:
		return
	var alpha: float = clampf(0.42 - air_h * 0.04, 0.08, 0.42)
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.001:
		n = Vector3.UP
	var ref: Vector3 = Vector3.RIGHT if absf(n.dot(Vector3.RIGHT)) < 0.95 else Vector3.BACK
	var z_axis: Vector3 = ref.cross(n).normalized()
	var x_axis: Vector3 = n.cross(z_axis).normalized()
	var d: float = eff_r * 2.0
	var ox: float = rp.x + n.x * NORMAL_LIFT
	var oy: float = ground_y + n.y * NORMAL_LIFT
	var oz: float = rp.z + n.z * NORMAL_LIFT

	var base: int = (_enemy_base + _enemy_write_count) * 16
	_full_buf[base] = x_axis.x * d
	_full_buf[base + 1] = n.x
	_full_buf[base + 2] = z_axis.x * d
	_full_buf[base + 3] = ox
	_full_buf[base + 4] = x_axis.y * d
	_full_buf[base + 5] = n.y
	_full_buf[base + 6] = z_axis.y * d
	_full_buf[base + 7] = oy
	_full_buf[base + 8] = x_axis.z * d
	_full_buf[base + 9] = n.z
	_full_buf[base + 10] = z_axis.z * d
	_full_buf[base + 11] = oz
	_full_buf[base + 12] = 1.0
	_full_buf[base + 13] = 1.0
	_full_buf[base + 14] = 1.0
	_full_buf[base + 15] = alpha
	_enemy_write_count += 1


func commit_enemy_shadows() -> void:
	if _mm == null:
		return
	if _enemy_write_count > 0 or _last_enemy_count > 0:
		RenderingServer.multimesh_set_buffer(_mm.get_rid(), _full_buf)
	_mm.visible_instance_count = _enemy_base + _enemy_write_count
	_last_enemy_count = _enemy_write_count


func _write_buf_slot(slot: int, xf: Transform3D, col: Color) -> void:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	var base: int = slot * 16
	_full_buf[base] = b.x.x
	_full_buf[base + 1] = b.y.x
	_full_buf[base + 2] = b.z.x
	_full_buf[base + 3] = o.x
	_full_buf[base + 4] = b.x.y
	_full_buf[base + 5] = b.y.y
	_full_buf[base + 6] = b.z.y
	_full_buf[base + 7] = o.y
	_full_buf[base + 8] = b.x.z
	_full_buf[base + 9] = b.y.z
	_full_buf[base + 10] = b.z.z
	_full_buf[base + 11] = o.z
	_full_buf[base + 12] = col.r
	_full_buf[base + 13] = col.g
	_full_buf[base + 14] = col.b
	_full_buf[base + 15] = col.a


func _rebuild_multimesh() -> void:
	if _mm == null:
		return
	_enemy_base = MAX_DYNAMIC_SLOTS + _static_entries.size()
	var total: int = _enemy_base + MAX_ENEMY_SLOTS
	if _mm.instance_count != total:
		_mm.instance_count = total
	_mm.custom_aabb = SHADOW_CUSTOM_AABB
	_full_buf.resize(total * 16)
	_full_buf.fill(0.0)
	for i: int in range(MAX_DYNAMIC_SLOTS):
		_write_buf_slot(i, _dynamic_transforms[i], _dynamic_colors[i])
	for i: int in range(_static_entries.size()):
		var entry: Dictionary = _static_entries[i]
		var pos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		var normal: Vector3 = entry.get("normal", Vector3.UP) as Vector3
		var radius: float = float(entry.get("radius", 1.0))
		var opacity: float = float(entry.get("opacity", 0.45))
		var idx: int = MAX_DYNAMIC_SLOTS + i
		_write_buf_slot(idx, _make_shadow_transform(pos, normal, radius), Color(1.0, 1.0, 1.0, clampf(opacity, 0.0, 1.0)))
	_enemy_write_count = 0
	_last_enemy_count = 0
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _full_buf)
	_mm.visible_instance_count = _enemy_base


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
