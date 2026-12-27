class_name ObjectiveSpawner
extends RefCounted

# Reusable biome-proof procedural objective spawner.
# Uses zero hardcoded map coordinates: derives playable bounds from the arena / ground collider,
# raycasts straight down onto the ground collider, rejects overly steep slopes and tree/obstacle
# overlaps, and snaps every placed objective flush to the ground surface.

var last_ray_hit_count: int = 0
var last_slope_rejects: int = 0
var last_obstacle_rejects: int = 0
var last_footprint_rejects: int = 0
var last_separation_rejects: int = 0
var last_fallback_used: bool = false


func reset_diagnostics() -> void:
	last_ray_hit_count = 0
	last_slope_rejects = 0
	last_obstacle_rejects = 0
	last_footprint_rejects = 0
	last_separation_rejects = 0
	last_fallback_used = false


func _derive_bounds(arena: Node3D) -> Dictionary:
	var rect := Rect2(Vector2(-100.0, -100.0), Vector2(200.0, 200.0))
	var max_radius: float = -1.0
	var ray_top: float = 64.0
	var ray_bottom: float = -24.0

	if arena != null:
		if arena.has_method("get_playable_bounds"):
			var b: Variant = arena.call("get_playable_bounds")
			if b is Rect2:
				rect = b as Rect2
		if arena.has_method("get_playable_radius"):
			var pr: Variant = arena.call("get_playable_radius")
			if pr is float or pr is int:
				max_radius = float(pr)
		if arena.has_method("get_terrain_mesh"):
			var tm: Variant = arena.call("get_terrain_mesh")
			if tm is Mesh:
				var aabb: AABB = (tm as Mesh).get_aabb()
				if not arena.has_method("get_playable_bounds"):
					var margin: float = 8.0
					rect = Rect2(
						Vector2(aabb.position.x + margin, aabb.position.z + margin),
						Vector2(maxf(aabb.size.x - margin * 2.0, 10.0), maxf(aabb.size.z - margin * 2.0, 10.0))
					)
				ray_top = aabb.position.y + aabb.size.y + 32.0
				ray_bottom = aabb.position.y - 24.0

	return {
		"rect": rect,
		"max_radius": max_radius,
		"center": rect.position + rect.size * 0.5,
		"ray_top": ray_top,
		"ray_bottom": ray_bottom,
	}


func _is_too_close(candidate: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for p: Vector2 in existing:
		if candidate.distance_squared_to(p) < min_sq:
			return true
	return false


func sample_positions(
	space_state: PhysicsDirectSpaceState3D,
	arena: Node3D,
	player_spawn: Vector3,
	count: int,
	existing_points: Array[Vector2],
	rng: RandomNumberGenerator,
	options: Dictionary = {}
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if count <= 0:
		return results

	var min_dist_spawn: float = float(options.get("min_dist_from_spawn", ObjectiveConfig.MIN_DIST_FROM_SPAWN))
	var min_dist_other: float = float(options.get("min_dist_between", ObjectiveConfig.MIN_DIST_BETWEEN_OBJECTIVES))
	var max_slope_deg: float = float(options.get("max_slope_deg", ObjectiveConfig.MAX_SLOPE_DEG))
	var min_normal_y: float = cos(deg_to_rad(max_slope_deg))
	var clearance_r: float = float(options.get("clearance_radius", ObjectiveConfig.SHRINE_CLEARANCE_RADIUS))
	var footprint_r: float = float(options.get("footprint_radius", ObjectiveConfig.SHRINE_FOOTPRINT_RADIUS))
	var footprint_max_dy: float = float(options.get("footprint_max_dy", ObjectiveConfig.FOOTPRINT_MAX_DY))
	var prefer_highest: bool = bool(options.get("prefer_highest", false))
	var highest_pool_size: int = int(options.get("highest_pool_size", 18))
	var max_attempts: int = int(options.get("max_attempts", 900))
	var ground_mask: int = int(options.get("ground_mask", ObjectiveConfig.GROUND_COLLISION_LAYER_BIT))
	var obstacle_mask: int = int(options.get("obstacle_mask", ObjectiveConfig.OBSTACLE_COLLISION_LAYER_BIT))

	var bounds: Dictionary = _derive_bounds(arena)
	var rect: Rect2 = bounds["rect"]
	var max_radius: float = float(bounds["max_radius"])
	var center: Vector2 = bounds["center"]
	var ray_top: float = float(bounds["ray_top"])
	var ray_bottom: float = float(bounds["ray_bottom"])
	var spawn_2d := Vector2(player_spawn.x, player_spawn.z)

	var placed_2d: Array[Vector2] = existing_points.duplicate()

	var sphere := SphereShape3D.new()
	sphere.radius = clearance_r
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = sphere
	shape_query.collision_mask = obstacle_mask
	shape_query.collide_with_bodies = true
	shape_query.collide_with_areas = false

	# For high-ground preference (e.g., Boss Portal), sample a pool of valid candidates and pick the highest.
	var best_candidates: Array[Dictionary] = []
	var desired_pool: int = highest_pool_size if prefer_highest else 1

	var cur_min_other: float = min_dist_other
	var relax_pass: int = 0

	while results.size() < count and relax_pass < 3:
		var attempts: int = 0
		best_candidates.clear()
		while attempts < max_attempts:
			attempts += 1
			var x: float = rng.randf_range(rect.position.x, rect.position.x + rect.size.x)
			var z: float = rng.randf_range(rect.position.y, rect.position.y + rect.size.y)
			var p2 := Vector2(x, z)

			if max_radius > 0.0 and p2.distance_to(center) > max_radius:
				continue
			if p2.distance_to(spawn_2d) < min_dist_spawn:
				last_separation_rejects += 1
				continue
			if _is_too_close(p2, placed_2d, cur_min_other):
				last_separation_rejects += 1
				continue

			var hit_data: Dictionary = _probe_ground(
				space_state,
				x,
				z,
				ray_top,
				ray_bottom,
				ground_mask,
				min_normal_y,
				footprint_r,
				footprint_max_dy
			)
			if not bool(hit_data["ok"]):
				continue

			var hit_pos: Vector3 = hit_data["position"]
			var hit_normal: Vector3 = hit_data["normal"]

			# Reject tree / rock / ruin overlaps using physics shape query on obstacle collider layer.
			if space_state != null and bool(hit_data["used_raycast"]):
				shape_query.transform = Transform3D(Basis.IDENTITY, hit_pos + Vector3(0.0, clearance_r * 0.65, 0.0))
				var overlaps: Array[Dictionary] = space_state.intersect_shape(shape_query, 1)
				if not overlaps.is_empty():
					last_obstacle_rejects += 1
					continue
			elif _overlaps_fallback_obstacles(arena, p2, clearance_r):
				last_obstacle_rejects += 1
				continue

			if prefer_highest:
				best_candidates.append(hit_data)
				if best_candidates.size() >= desired_pool:
					break
			else:
				results.append(hit_data)
				placed_2d.append(p2)
				if results.size() >= count:
					break

		if prefer_highest and not best_candidates.is_empty():
			# Pick the highest valid ground candidate (with slight tie-breaking randomness via sampling order).
			var best_idx: int = 0
			var best_y: float = (best_candidates[0]["position"] as Vector3).y
			for ci: int in range(1, best_candidates.size()):
				var cy: float = (best_candidates[ci]["position"] as Vector3).y
				if cy > best_y:
					best_y = cy
					best_idx = ci
			var chosen: Dictionary = best_candidates[best_idx]
			var cp: Vector3 = chosen["position"]
			results.append(chosen)
			placed_2d.append(Vector2(cp.x, cp.z))
			if results.size() >= count:
				break

		if results.size() < count:
			# Gently relax spacing only if terrain is extremely crowded.
			cur_min_other *= 0.80
			relax_pass += 1

	return results


func _probe_ground(
	space_state: PhysicsDirectSpaceState3D,
	x: float,
	z: float,
	ray_top: float,
	ray_bottom: float,
	ground_mask: int,
	min_normal_y: float,
	footprint_r: float,
	footprint_max_dy: float
) -> Dictionary:
	if space_state != null:
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(x, ray_top, z),
			Vector3(x, ray_bottom, z),
			ground_mask
		)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		var hit: Dictionary = space_state.intersect_ray(query)
		if not hit.is_empty():
			last_ray_hit_count += 1
			var normal: Vector3 = hit["normal"]
			if normal.y < min_normal_y:
				last_slope_rejects += 1
				return {"ok": false}
			var pos: Vector3 = hit["position"]

			# Check 4 cardinal footprint edge rays so objects sit flush and never overhang cliff edges.
			var offsets: Array[Vector2] = [
				Vector2(footprint_r, 0.0),
				Vector2(-footprint_r, 0.0),
				Vector2(0.0, footprint_r),
				Vector2(0.0, -footprint_r),
			]
			for off: Vector2 in offsets:
				var eq := PhysicsRayQueryParameters3D.create(
					Vector3(x + off.x, ray_top, z + off.y),
					Vector3(x + off.x, ray_bottom, z + off.y),
					ground_mask
				)
				eq.collide_with_bodies = true
				eq.collide_with_areas = false
				var ehit: Dictionary = space_state.intersect_ray(eq)
				if ehit.is_empty():
					last_footprint_rejects += 1
					return {"ok": false}
				var epos: Vector3 = ehit["position"]
				var enorm: Vector3 = ehit["normal"]
				if enorm.y < min_normal_y or absf(epos.y - pos.y) > footprint_max_dy:
					last_footprint_rejects += 1
					return {"ok": false}

			return {
				"ok": true,
				"position": pos,
				"normal": normal,
				"used_raycast": true,
			}

	# Analytical fallback (used only if physics space has not synced ground collider yet).
	last_fallback_used = true
	var fallback_n: Vector3 = TerrainMath.get_normal(x, z)
	if fallback_n.y < min_normal_y:
		last_slope_rejects += 1
		return {"ok": false}
	var fallback_y: float = TerrainMath.get_height(x, z)
	var f_offsets: Array[Vector2] = [
		Vector2(footprint_r, 0.0),
		Vector2(-footprint_r, 0.0),
		Vector2(0.0, footprint_r),
		Vector2(0.0, -footprint_r),
	]
	for off: Vector2 in f_offsets:
		var eh: float = TerrainMath.get_height(x + off.x, z + off.y)
		var en: Vector3 = TerrainMath.get_normal(x + off.x, z + off.y)
		if en.y < min_normal_y or absf(eh - fallback_y) > footprint_max_dy:
			last_footprint_rejects += 1
			return {"ok": false}
	return {
		"ok": true,
		"position": Vector3(x, fallback_y, z),
		"normal": fallback_n,
		"used_raycast": false,
	}


func _overlaps_fallback_obstacles(arena: Node3D, p: Vector2, clearance_r: float) -> bool:
	if arena == null or not arena.has_method("get_tree_positions"):
		return false
	var trees: Variant = arena.call("get_tree_positions")
	if not (trees is Array):
		return false
	var min_sq: float = (clearance_r + 1.4) * (clearance_r + 1.4)
	for tp: Variant in (trees as Array):
		if tp is Vector2 and p.distance_squared_to(tp as Vector2) < min_sq:
			return true
	return false
