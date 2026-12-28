class_name BreakablePotGrid
extends RefCounted

# 2D spatial-hash grid for breakable Forest pots (excluded from Jolt static compounds).
# Hides broken pot instances directly in their chunked MultiMeshInstance3D.

const CELL_SIZE: float = 6.0

var _cells: Dictionary = {} # Vector2i -> Array[Dictionary]
var _broken_count: int = 0
var _total_count: int = 0


func clear() -> void:
	_cells.clear()
	_broken_count = 0
	_total_count = 0


func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / CELL_SIZE)), int(floor(z / CELL_SIZE)))


func register_pot(pos: Vector3, mmi: MultiMeshInstance3D, slot: int, pot_radius: float = 0.52) -> void:
	var cell: Vector2i = _cell_of(pos.x, pos.z)
	if not _cells.has(cell):
		_cells[cell] = []
	var bucket: Array = _cells[cell] as Array
	bucket.append({
		"pos": pos,
		"mmi": mmi,
		"slot": slot,
		"radius": pot_radius,
		"broken": false,
	})
	_total_count += 1


func check_and_break(pos: Vector3, radius: float) -> PackedVector3Array:
	var broken_positions := PackedVector3Array()
	if _cells.is_empty():
		return broken_positions
	var min_c: Vector2i = _cell_of(pos.x - radius - 1.0, pos.z - radius - 1.0)
	var max_c: Vector2i = _cell_of(pos.x + radius + 1.0, pos.z + radius + 1.0)
	var px: float = pos.x
	var pz: float = pos.z
	var py: float = pos.y

	for cz: int in range(min_c.y, max_c.y + 1):
		for cx: int in range(min_c.x, max_c.x + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				continue
			var bucket: Array = _cells[key] as Array
			for item_v: Variant in bucket:
				var item: Dictionary = item_v as Dictionary
				if bool(item["broken"]):
					continue
				var p: Vector3 = item["pos"] as Vector3
				if absf(py - p.y) > 2.6:
					continue
				var hit_r: float = radius + float(item["radius"])
				var dx: float = px - p.x
				var dz: float = pz - p.z
				if dx * dx + dz * dz <= hit_r * hit_r:
					item["broken"] = true
					_broken_count += 1
					broken_positions.append(p)
					var mmi: MultiMeshInstance3D = item["mmi"] as MultiMeshInstance3D
					if is_instance_valid(mmi) and mmi.multimesh != null:
						var slot: int = int(item["slot"])
						if slot >= 0 and slot < mmi.multimesh.instance_count:
							mmi.multimesh.set_instance_transform(
								slot,
								Transform3D(Basis.from_scale(Vector3.ZERO), p + Vector3(0.0, -50.0, 0.0))
							)
	return broken_positions


func get_total_count() -> int:
	return _total_count


func get_broken_count() -> int:
	return _broken_count
