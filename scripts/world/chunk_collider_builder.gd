class_name ChunkColliderBuilder
extends RefCounted

# Jolt PhysicsServer3D compound static collider builder with quantized primitive shape pooling.
# Builds 1 BODY_MODE_STATIC RID per 3x3 chunk per collision layer (no StaticBody3D node sprawl).
# Strict Jolt rules: rotation + translation only (NO non-uniform scale on shape transforms).

const CLUTTER_COLLISION_LAYER_BIT: int = 1 << 6 # Dedicated layer for trees/boulders/fences (excluded from SpringArm3D)

var _cylinder_pool: Dictionary = {}
var _box_pool: Dictionary = {}
var _sphere_pool: Dictionary = {}


static func _q(v: float) -> int:
	return maxi(roundi(v * 10.0), 1)


func get_cylinder_shape(radius: float, height: float) -> RID:
	var qr: int = _q(radius)
	var qh: int = _q(height)
	var key := Vector2i(qr, qh)
	if _cylinder_pool.has(key):
		return _cylinder_pool[key] as RID
	var rid: RID = PhysicsServer3D.cylinder_shape_create()
	PhysicsServer3D.shape_set_data(rid, {"radius": float(qr) * 0.1, "height": float(qh) * 0.1})
	_cylinder_pool[key] = rid
	return rid


func get_box_shape(half_extents: Vector3) -> RID:
	var qx: int = _q(half_extents.x)
	var qy: int = _q(half_extents.y)
	var qz: int = _q(half_extents.z)
	var key := Vector3i(qx, qy, qz)
	if _box_pool.has(key):
		return _box_pool[key] as RID
	var rid: RID = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(rid, Vector3(float(qx) * 0.1, float(qy) * 0.1, float(qz) * 0.1))
	_box_pool[key] = rid
	return rid


func get_sphere_shape(radius: float) -> RID:
	var qr: int = _q(radius)
	if _sphere_pool.has(qr):
		return _sphere_pool[qr] as RID
	var rid: RID = PhysicsServer3D.sphere_shape_create()
	PhysicsServer3D.shape_set_data(rid, float(qr) * 0.1)
	_sphere_pool[qr] = rid
	return rid


# Builds 1 BODY_MODE_STATIC RID containing all shapes for a chunk + layer.
# Each entry dict: {type: "cylinder"|"box"|"sphere", origin: Vector3, yaw: float, radius: float, height: float, half_extents: Vector3}
func build_chunk_body(space_rid: RID, layer_bit: int, entries: Array[Dictionary]) -> RID:
	if entries.is_empty() or not space_rid.is_valid():
		return RID()
	var body: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, layer_bit)
	PhysicsServer3D.body_set_collision_mask(body, 0)

	for e: Dictionary in entries:
		var shape_type: String = str(e.get("type", "cylinder"))
		var origin: Vector3 = e.get("origin", Vector3.ZERO) as Vector3
		var yaw: float = float(e.get("yaw", 0.0))
		var basis := Basis(Vector3.UP, yaw) # Pure orthonormal rotation (NO scale).
		var xform := Transform3D(basis, origin)
		var shape_rid: RID
		match shape_type:
			"box":
				var he: Vector3 = e.get("half_extents", Vector3(0.5, 0.5, 0.5)) as Vector3
				shape_rid = get_box_shape(he)
			"sphere":
				shape_rid = get_sphere_shape(float(e.get("radius", 0.5)))
			_:
				shape_rid = get_cylinder_shape(float(e.get("radius", 0.4)), float(e.get("height", 2.0)))
		PhysicsServer3D.body_add_shape(body, shape_rid, xform)

	PhysicsServer3D.body_set_space(body, space_rid)
	return body


static func free_chunk_body(body: RID) -> void:
	if body.is_valid():
		PhysicsServer3D.free_rid(body)


func free_all_shapes() -> void:
	for rid_v: Variant in _cylinder_pool.values():
		var rid: RID = rid_v as RID
		if rid.is_valid():
			PhysicsServer3D.free_rid(rid)
	_cylinder_pool.clear()
	for rid_v: Variant in _box_pool.values():
		var rid: RID = rid_v as RID
		if rid.is_valid():
			PhysicsServer3D.free_rid(rid)
	_box_pool.clear()
	for rid_v: Variant in _sphere_pool.values():
		var rid: RID = rid_v as RID
		if rid.is_valid():
			PhysicsServer3D.free_rid(rid)
	_sphere_pool.clear()
