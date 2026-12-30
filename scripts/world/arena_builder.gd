class_name ArenaBuilder
extends Node3D

# Pass 1 — Skyline & Valley Landmarks (snapped to flat non-ramp plateaus)
const WATCHTOWER_TARGET: int = 9
const GATEWAY_TARGET: int = 13
const FORT_WALL_TARGET: int = 24

# Pass 2 — Perlin + Blue-Noise Forest Groves (mixed Pine & Oak)
const TREE_TARGET: int = 340
const TREE_MASK_CLEAR: float = 0.36
const TREE_MASK_GROVE: float = 0.54

# Pass 3 — Packed Anchored Environmental Storytelling Clutter
const ROCK_COUNT: int = 180
const MONOLITH_TARGET: int = 17
const FENCE_COUNT: int = 44
const BREAKABLE_POT_COUNT: int = 54
const BUSH_COUNT: int = 150

const CHUNK_GRID: int = 3
const SPAWN_CLEARING_RADIUS: float = 12.0
const SHRINE_EXCLUSION_RADIUS: float = 7.5
const CHEST_EXCLUSION_RADIUS: float = 4.5
const CLUTTER_VIS_RANGE_END: float = 95.0
const CLUTTER_VIS_RANGE_MARGIN: float = 12.0
const WALL_EPS: float = 0.005
const RIM_RING_COUNT: int = 2
const PERIMETER_WALL_THICKNESS: float = 4.0
const PERIMETER_WALL_TOP_PAD: float = 72.0
const TERRAIN_TILE_METERS: float = AtlasCells.WORLD_TILE_METERS # 4.0m per 64px tile (16 PPM = 6.25 cm/px)
const MOSSY_RIM_HEIGHT: float = TERRAIN_TILE_METERS

const PS1_ATLAS_SHADER_PATH: String = "res://shaders/ps1_atlas_opaque.gdshader"
const LANDMARK_CLIFF_DROP_MARGIN: float = 4.5
const LANDMARK_RAMP_CLEARANCE: float = 8.0

var defer_props: bool = false

var _terrain_mat: ShaderMaterial
var _tree_mat: ShaderMaterial
var _landmark_dither_mat: ShaderMaterial
var _opaque_prop_mat: ShaderMaterial
var _terrain_mesh: ArrayMesh
var _ground_collider: StaticBody3D
var _obstacle_collider: StaticBody3D

var _collider_builder: ChunkColliderBuilder = ChunkColliderBuilder.new()
var _chunk_body_rids: Array[RID] = []
var _chunk_obstacle_entries: Array = [] # 9 buckets of Array[Dictionary]
var _chunk_clutter_entries: Array = [] # 9 buckets of Array[Dictionary]
var _pot_grid: BreakablePotGrid = BreakablePotGrid.new()
var _static_shadow_entries: Array[Dictionary] = []

var _ramp_rects: Array[Rect2] = []
var _cliff_edges_xz: PackedVector2Array = PackedVector2Array()
var _shrine_pts: PackedVector3Array = PackedVector3Array()
var _spawn_pos: Vector3 = Vector3.ZERO

var _shrine_portal_exclusions: Array[Vector2] = []
var _chest_exclusions: Array[Vector2] = []
var _prop_nodes: Array[Node] = []

var _watchtower_positions: Array[Vector2] = []
var _gateway_records: Array[Dictionary] = [] # {pos: Vector2, yaw: float, scale: float, forward: Vector2, right: Vector2}
var _wall_positions: Array[Vector2] = []
var _monolith_positions: Array[Vector2] = []
var _ruin_positions: Array[Vector2] = [] # union of watchtowers, gateways, fort walls
var _tree_positions: Array[Vector2] = []
var _rock_positions: Array[Vector2] = []
var _log_positions: Array[Vector2] = []
var _bush_positions: Array[Vector2] = []
var _obstacle_records: Array[Dictionary] = []
var _tile_collider_count: int = 0
var _prop_counts: Dictionary = {}
var _static_draw_calls: int = 0
var _bad_wall_normal_count: int = 0


func _ready() -> void:
	TerrainMath.ensure_initialized()
	_build_base_world()
	if not defer_props:
		populate_props()


func _exit_tree() -> void:
	_free_chunk_physics()


func _free_chunk_physics() -> void:
	# Strict Jolt cleanup order: ALWAYS free ALL chunk bodies BEFORE freeing pooled shapes.
	for body_rid: RID in _chunk_body_rids:
		ChunkColliderBuilder.free_chunk_body(body_rid)
	_chunk_body_rids.clear()
	if _collider_builder != null:
		_collider_builder.free_all_shapes()


func set_objective_exclusions(shrine_and_portal_pos: Array[Vector2], chest_pos: Array[Vector2]) -> void:
	_shrine_portal_exclusions = shrine_and_portal_pos.duplicate()
	_chest_exclusions = chest_pos.duplicate()


func rebuild_for_seed(new_seed: int) -> void:
	TerrainMath.regenerate(new_seed)
	_clear_prop_state()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_tile_collider_count = 0
	_static_draw_calls = 0
	_bad_wall_normal_count = 0
	_terrain_mesh = null
	_ground_collider = null
	_obstacle_collider = null
	_build_base_world()
	if not defer_props:
		populate_props()


func _clear_prop_state() -> void:
	_free_chunk_physics()
	_pot_grid.clear()
	_static_shadow_entries.clear()
	for pn: Node in _prop_nodes:
		if is_instance_valid(pn):
			if pn.get_parent() == self:
				remove_child(pn)
			pn.queue_free()
	_prop_nodes.clear()
	if is_instance_valid(_obstacle_collider):
		if _obstacle_collider.get_parent() == self:
			remove_child(_obstacle_collider)
		_obstacle_collider.queue_free()
	_obstacle_collider = null
	_chunk_obstacle_entries.clear()
	_chunk_clutter_entries.clear()
	for _i: int in range(CHUNK_GRID * CHUNK_GRID):
		_chunk_obstacle_entries.append([])
		_chunk_clutter_entries.append([])
	_watchtower_positions.clear()
	_gateway_records.clear()
	_wall_positions.clear()
	_monolith_positions.clear()
	_ruin_positions.clear()
	_tree_positions.clear()
	_rock_positions.clear()
	_log_positions.clear()
	_bush_positions.clear()
	_obstacle_records.clear()
	_prop_counts.clear()


func _build_base_world() -> void:
	_build_environment()
	_build_terrain()
	_build_ground_colliders()
	_count_static_draw_calls()


func populate_props() -> void:
	_clear_prop_state()
	_opaque_prop_mat = Ps1PropMeshes.get_shared_material()
	_tree_mat = _opaque_prop_mat
	_landmark_dither_mat = _opaque_prop_mat

	_spawn_pos = TerrainMath.get_spawn_position()
	_ramp_rects = ClutterClearance.build_expanded_ramp_rects()
	_cliff_edges_xz = ClutterClearance.build_cliff_edge_points()
	_shrine_pts = PackedVector3Array()
	for sp: Vector2 in _shrine_portal_exclusions:
		var sy: float = TerrainMath.get_height_at(sp.x, sp.y)
		_shrine_pts.append(Vector3(sp.x, sy, sp.y))
		_add_static_shadow(Vector3(sp.x, sy, sp.y), 2.35, 0.44)

	# 3 ordered hierarchical placement passes snapped strictly onto flat non-ramp plateaus.
	_build_landmarks_pass1()
	_build_forest_pass2()
	_build_clutter_pass3()
	_build_obstacle_colliders()
	_count_static_draw_calls()


func _count_static_draw_calls() -> void:
	var calls: int = 0
	for child: Node in get_children():
		if child is MultiMeshInstance3D:
			var mmi := child as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.instance_count > 0 and mmi.multimesh.mesh != null:
				calls += mmi.multimesh.mesh.get_surface_count()
		elif child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh != null:
				calls += mi.mesh.get_surface_count()
	_static_draw_calls = calls


# ==============================================================================
# Public API / Getters (compatibility + validation diagnostics)
# ==============================================================================

func get_terrain_material() -> ShaderMaterial:
	return _terrain_mat


func get_tree_material() -> ShaderMaterial:
	return _tree_mat


func get_landmark_dither_material() -> ShaderMaterial:
	return _landmark_dither_mat


func set_player_chest_position(_pos: Vector3) -> void:
	# Opaque Early-Z props intentionally omit cutout/dither shaders; keep API for callers.
	pass


func get_terrain_mesh() -> ArrayMesh:
	return _terrain_mesh


func get_ground_collider() -> StaticBody3D:
	return _ground_collider


func get_obstacle_collider() -> StaticBody3D:
	return _obstacle_collider


func get_tree_positions() -> Array[Vector2]:
	return _tree_positions


func get_watchtower_positions() -> Array[Vector2]:
	return _watchtower_positions


func get_gateway_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for rec: Dictionary in _gateway_records:
		out.append(rec["pos"] as Vector2)
	return out


func get_wall_positions() -> Array[Vector2]:
	return _wall_positions


func get_monolith_positions() -> Array[Vector2]:
	return _monolith_positions


func get_tile_collider_count() -> int:
	return _tile_collider_count


func get_bad_wall_normal_count() -> int:
	return _bad_wall_normal_count


func get_prop_counts() -> Dictionary:
	return _prop_counts.duplicate()


func get_static_draw_call_count() -> int:
	return _static_draw_calls


func get_static_shadow_entries() -> Array[Dictionary]:
	return _static_shadow_entries


func check_breakable_pots(pos: Vector3, radius: float = 1.35) -> PackedVector3Array:
	return _pot_grid.check_and_break(pos, radius)


func get_breakable_pot_counts() -> Dictionary:
	return {"total": _pot_grid.get_total_count(), "broken": _pot_grid.get_broken_count()}


func get_playable_radius() -> float:
	return TerrainMath.ARENA_RADIUS - 6.0


func get_playable_bounds() -> Rect2:
	var r: float = get_playable_radius()
	return Rect2(Vector2(-r, -r), Vector2(r * 2.0, r * 2.0))



# ==============================================================================
# Environment & Sky-Blue Megabonk Atmosphere
# ==============================================================================

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	add_child(sun)

	EnvironmentRig.apply_daylight_preset(sun, world_env)


# ==============================================================================
# Single Batched 3-Surface Terraced TerrainMesh (Grass, Cliff Walls, Grass Lips)
# + 2-Ring Towering Enclosed Outer Canyon Rim (+18m to +34m above border tiles)
# ==============================================================================

func _corner_top_ao(gx: int, gz: int, corner_du: int, corner_dv: int, h: float) -> float:
	var taller: int = 0
	var dx_sign: int = 1 if corner_du == 1 else -1
	var dz_sign: int = 1 if corner_dv == 1 else -1
	var checks: Array[Vector2i] = [
		Vector2i(gx + dx_sign, gz),
		Vector2i(gx, gz + dz_sign),
		Vector2i(gx + dx_sign, gz + dz_sign),
	]
	for ch: Vector2i in checks:
		if not TerrainMath.in_bounds(ch.x, ch.y):
			taller += 1
			continue
		var nu: float = 0.0 if ch.x > gx else (1.0 if ch.x < gx else float(corner_du))
		var nv: float = 0.0 if ch.y > gz else (1.0 if ch.y < gz else float(corner_dv))
		var nh: float = TerrainMath.get_tile_corner_height(ch.x, ch.y, nu, nv)
		if nh > h + 0.15:
			taller += 1
	return maxf(1.0 - minf(float(taller) * 0.08, 0.18), 0.82)


func _rim_hash01(gx: int, gz: int) -> float:
	var s: int = TerrainMath.get_seed()
	var n: int = (gx * 374761393 + gz * 668265263 + s * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


func _get_cell_corners_with_rim(gx: int, gz: int, gs: int) -> Vector4:
	if gx >= 0 and gx < gs and gz >= 0 and gz < gs:
		return TerrainMath.get_tile_corners(gx, gz)

	# Non-playable outer 2-ring towering enclosed canyon rim (+28m to +54m above border tiles).
	var bx: int = clampi(gx, 0, gs - 1)
	var bz: int = clampi(gz, 0, gs - 1)
	var border_base: float = TerrainMath.get_tile_base_height(bx, bz)
	var ring: int = maxi(maxi(-gx, gx - (gs - 1)), maxi(-gz, gz - (gs - 1)))
	var h_noise: float = _rim_hash01(gx, gz)
	var wave: float = 0.5 + 0.5 * sin(float(gx) * 0.65 + float(gz) * 0.45 + float(TerrainMath.get_seed() % 97) * 0.37)
	var blend_n: float = clampf(h_noise * 0.62 + wave * 0.38, 0.0, 1.0)
	var rise: float
	if ring == 1:
		rise = lerpf(28.0, 41.0, blend_n)
	else:
		rise = lerpf(41.0, 54.0, blend_n)
	var rim_y: float = border_base + rise
	return Vector4(rim_y, rim_y, rim_y, rim_y)


func _grass_corner_tint(h: float, low_y: float, span_y: float, is_ramp: bool) -> Color:
	var ht: float = clampf((h - low_y) / maxf(span_y, 0.001), 0.0, 1.0)
	if is_ramp:
		# Clean warm sunlit sandstone cue so slideable ramps pop across every elevation tier.
		return Color(1.06, 1.02, 0.90, 1.0).lerp(Color(1.18, 1.12, 0.96, 1.0), ht)
	# Cool emerald-teal valley -> vibrant sunlit lime highland plateau tint.
	var valley_col := Color(0.76, 0.94, 0.88, 1.0)
	var ridge_col := Color(1.08, 1.16, 0.86, 1.0)
	return valley_col.lerp(ridge_col, ht)


func _compute_ramp_uvs(
	gx: int, gz: int,
	x0: float, x1: float, z0: float, z1: float,
	h_nw: float, h_ne: float, h_sw: float, h_se: float,
	ramp_dir: int
) -> Array[Vector2]:
	var ts: float = TerrainMath.TILE_SIZE
	var tier: int = TerrainMath.get_tier(gx, gz)
	var dy: float
	var hyp: float
	var v_lo: float
	var v_hi: float
	var u0: float
	var u1: float

	if ramp_dir == TerrainMath.RAMP_N:
		dy = absf(h_nw - h_sw)
		hyp = sqrt(ts * ts + dy * dy)
		v_lo = float(tier) * hyp / TERRAIN_TILE_METERS
		v_hi = v_lo + hyp / TERRAIN_TILE_METERS
		u0 = x0 / TERRAIN_TILE_METERS
		u1 = x1 / TERRAIN_TILE_METERS
		return [Vector2(u0, v_hi), Vector2(u1, v_hi), Vector2(u1, v_lo), Vector2(u0, v_lo)]
	elif ramp_dir == TerrainMath.RAMP_S:
		dy = absf(h_sw - h_nw)
		hyp = sqrt(ts * ts + dy * dy)
		v_lo = float(tier) * hyp / TERRAIN_TILE_METERS
		v_hi = v_lo + hyp / TERRAIN_TILE_METERS
		u0 = x0 / TERRAIN_TILE_METERS
		u1 = x1 / TERRAIN_TILE_METERS
		return [Vector2(u0, v_lo), Vector2(u1, v_lo), Vector2(u1, v_hi), Vector2(u0, v_hi)]
	elif ramp_dir == TerrainMath.RAMP_E:
		dy = absf(h_ne - h_nw)
		hyp = sqrt(ts * ts + dy * dy)
		v_lo = float(tier) * hyp / TERRAIN_TILE_METERS
		v_hi = v_lo + hyp / TERRAIN_TILE_METERS
		u0 = z0 / TERRAIN_TILE_METERS
		u1 = z1 / TERRAIN_TILE_METERS
		return [Vector2(u0, v_lo), Vector2(u0, v_hi), Vector2(u1, v_hi), Vector2(u1, v_lo)]
	else:
		# TerrainMath.RAMP_W
		dy = absf(h_nw - h_ne)
		hyp = sqrt(ts * ts + dy * dy)
		v_lo = float(tier) * hyp / TERRAIN_TILE_METERS
		v_hi = v_lo + hyp / TERRAIN_TILE_METERS
		u0 = z0 / TERRAIN_TILE_METERS
		u1 = z1 / TERRAIN_TILE_METERS
		return [Vector2(u0, v_hi), Vector2(u0, v_lo), Vector2(u1, v_lo), Vector2(u1, v_hi)]


func _build_terrain() -> void:
	var st_terrain := SurfaceTool.new()
	st_terrain.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var skirt_y: float = TerrainMath.get_skirt_y()
	var outer_min: int = -RIM_RING_COUNT
	var outer_max: int = gs + RIM_RING_COUNT - 1

	var uv2_grass: Vector2 = AtlasCells.get_uv2(AtlasCells.GRASS_TOP)
	var uv2_cliff: Vector2 = AtlasCells.get_uv2(AtlasCells.CLIFF_ROCK)
	var uv2_mossy_rim: Vector2 = AtlasCells.get_uv2(AtlasCells.MOSSY_CLIFF_RIM)
	_bad_wall_normal_count = 0

	# Pass 1: bucket cliff-base / ramp-crease segments per tile for O(1) 3x3 neighborhood AO queries.
	var wall_seg_starts: Dictionary = {}
	var wall_seg_ends: Dictionary = {}
	for gz: int in range(outer_min, outer_max + 1):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(outer_min, outer_max + 1):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var c_h: Vector4 = _get_cell_corners_with_rim(gx, gz, gs)
			var seg_s := PackedVector3Array()
			var seg_e := PackedVector3Array()
			if gx + 1 <= outer_max:
				var e_nc: Vector4 = _get_cell_corners_with_rim(gx + 1, gz, gs)
				_collect_wall_base_seg(seg_s, seg_e, x1, z1, c_h.w, e_nc.z, x1, z0, c_h.y, e_nc.x)
			if gx - 1 >= outer_min:
				var w_nc: Vector4 = _get_cell_corners_with_rim(gx - 1, gz, gs)
				_collect_wall_base_seg(seg_s, seg_e, x0, z0, c_h.x, w_nc.y, x0, z1, c_h.z, w_nc.w)
			if gz + 1 <= outer_max:
				var s_nc: Vector4 = _get_cell_corners_with_rim(gx, gz + 1, gs)
				_collect_wall_base_seg(seg_s, seg_e, x0, z1, c_h.z, s_nc.x, x1, z1, c_h.w, s_nc.y)
			if gz - 1 >= outer_min:
				var n_nc: Vector4 = _get_cell_corners_with_rim(gx, gz - 1, gs)
				_collect_wall_base_seg(seg_s, seg_e, x1, z0, c_h.y, n_nc.w, x0, z0, c_h.x, n_nc.z)
			if seg_s.size() > 0:
				var key := Vector2i(gx, gz)
				wall_seg_starts[key] = seg_s
				wall_seg_ends[key] = seg_e

	# Pass 2: emit terrain tops (Option 1 natural grass ramps with hypotenuse UVs) + cliff walls with baked AO.
	for gz: int in range(outer_min, outer_max + 1):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(outer_min, outer_max + 1):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var is_playable: bool = (gx >= 0 and gx < gs and gz >= 0 and gz < gs)

			var c_h: Vector4 = _get_cell_corners_with_rim(gx, gz, gs)
			var h_nw: float = c_h.x
			var h_ne: float = c_h.y
			var h_sw: float = c_h.z
			var h_se: float = c_h.w

			var p_nw := Vector3(x0, h_nw, z0)
			var p_ne := Vector3(x1, h_ne, z0)
			var p_se := Vector3(x1, h_se, z1)
			var p_sw := Vector3(x0, h_sw, z1)

			var ramp_dir: int = TerrainMath.get_ramp_dir(gx, gz) if is_playable else TerrainMath.RAMP_FLAT
			var top_uv2: Vector2 = uv2_grass
			var uv_nw: Vector2
			var uv_ne: Vector2
			var uv_se: Vector2
			var uv_sw: Vector2

			if ramp_dir != TerrainMath.RAMP_FLAT:
				var ruvs: Array[Vector2] = _compute_ramp_uvs(gx, gz, x0, x1, z0, z1, h_nw, h_ne, h_sw, h_se, ramp_dir)
				uv_nw = ruvs[0]
				uv_ne = ruvs[1]
				uv_se = ruvs[2]
				uv_sw = ruvs[3]
			else:
				var u_x0: float = x0 / TERRAIN_TILE_METERS
				var u_x1: float = x1 / TERRAIN_TILE_METERS
				var v_z0: float = z0 / TERRAIN_TILE_METERS
				var v_z1: float = z1 / TERRAIN_TILE_METERS
				uv_nw = Vector2(u_x0, v_z0)
				uv_ne = Vector2(u_x1, v_z0)
				uv_se = Vector2(u_x1, v_z1)
				uv_sw = Vector2(u_x0, v_z1)

			var local_starts := PackedVector3Array()
			var local_ends := PackedVector3Array()
			for dz: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var nkey := Vector2i(gx + dx, gz + dz)
					if wall_seg_starts.has(nkey):
						local_starts.append_array(wall_seg_starts[nkey] as PackedVector3Array)
						local_ends.append_array(wall_seg_ends[nkey] as PackedVector3Array)

			var base_ao_nw: float = _corner_top_ao(gx, gz, 0, 0, h_nw) if is_playable else 1.0
			var base_ao_ne: float = _corner_top_ao(gx, gz, 1, 0, h_ne) if is_playable else 1.0
			var base_ao_se: float = _corner_top_ao(gx, gz, 1, 1, h_se) if is_playable else 1.0
			var base_ao_sw: float = _corner_top_ao(gx, gz, 0, 1, h_sw) if is_playable else 1.0

			var n_q0: Vector3 = (p_se - p_nw).cross(p_ne - p_nw).normalized()
			var n_q1: Vector3 = (p_sw - p_nw).cross(p_se - p_nw).normalized()
			var n_avg: Vector3 = (n_q0 + n_q1).normalized()
			var col_nw: Color = VertexAOBaker.compute_ao_color(p_nw, n_avg, base_ao_nw, 0.0, 0.0, local_starts, local_ends)
			var col_ne: Color = VertexAOBaker.compute_ao_color(p_ne, n_q0, base_ao_ne, 0.0, 0.0, local_starts, local_ends)
			var col_se: Color = VertexAOBaker.compute_ao_color(p_se, n_avg, base_ao_se, 0.0, 0.0, local_starts, local_ends)
			var col_sw: Color = VertexAOBaker.compute_ao_color(p_sw, n_q1, base_ao_sw, 0.0, 0.0, local_starts, local_ends)

			# Surface 0: unified 16 PPM terrain tops, hypotenuse-scaled grass ramps, and canyon rim crests.
			_add_uv_quad_colored(
				st_terrain,
				p_nw, p_ne, p_se, p_sw,
				uv_nw, uv_ne, uv_se, uv_sw,
				top_uv2,
				col_nw, col_ne, col_se, col_sw
			)

			# Vertical cliff walls & ramp side wedges into the same opaque surface.
			# +X edge (East neighbor gx+1, gz)
			var e_in: bool = (gx + 1 <= outer_max)
			var e_nc: Vector4 = _get_cell_corners_with_rim(gx + 1, gz, gs) if e_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall(
				st_terrain,
				x1, z1, h_se, e_nc.z,
				x1, z0, h_ne, e_nc.x,
				Vector3.RIGHT,
				uv2_cliff, uv2_mossy_rim
			)

			# -X edge (West neighbor gx-1, gz)
			var w_in: bool = (gx - 1 >= outer_min)
			var w_nc: Vector4 = _get_cell_corners_with_rim(gx - 1, gz, gs) if w_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall(
				st_terrain,
				x0, z0, h_nw, w_nc.y,
				x0, z1, h_sw, w_nc.w,
				Vector3.LEFT,
				uv2_cliff, uv2_mossy_rim
			)

			# +Z edge (South neighbor gx, gz+1)
			var s_in: bool = (gz + 1 <= outer_max)
			var s_nc: Vector4 = _get_cell_corners_with_rim(gx, gz + 1, gs) if s_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall(
				st_terrain,
				x0, z1, h_sw, s_nc.x,
				x1, z1, h_se, s_nc.y,
				Vector3.BACK,
				uv2_cliff, uv2_mossy_rim
			)

			# -Z edge (North neighbor gx, gz-1)
			var n_in: bool = (gz - 1 >= outer_min)
			var n_nc: Vector4 = _get_cell_corners_with_rim(gx, gz - 1, gs) if n_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall(
				st_terrain,
				x1, z0, h_ne, n_nc.w,
				x0, z0, h_nw, n_nc.z,
				Vector3.FORWARD,
				uv2_cliff, uv2_mossy_rim
			)

	st_terrain.index()

	# Single batched ArrayMesh with 1 opaque surface (1 draw call for entire world + canyon rim).
	_terrain_mesh = st_terrain.commit()

	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = load(PS1_ATLAS_SHADER_PATH) as Shader
	_terrain_mat.set_shader_parameter("atlas_tex", load(AtlasCells.ATLAS_PATH) as Texture2D)
	_terrain_mat.set_shader_parameter("quantize_steps", 0.0)
	_terrain_mesh.surface_set_material(0, _terrain_mat)

	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = _terrain_mesh
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func _collect_wall_base_seg(
	seg_starts: PackedVector3Array,
	seg_ends: PackedVector3Array,
	x0: float, z0: float, h0: float, nh0: float,
	x1: float, z1: float, h1: float, nh1: float
) -> void:
	var d0: float = h0 - nh0
	var d1: float = h1 - nh1
	if d0 <= WALL_EPS and d1 <= WALL_EPS:
		return

	var sx0: float = x0
	var sz0: float = z0
	var snh0: float = nh0
	var sx1: float = x1
	var sz1: float = z1
	var snh1: float = nh1

	if d0 > WALL_EPS and d1 < -WALL_EPS:
		var t: float = clampf(d0 / (d0 - d1), 0.0, 1.0)
		sx1 = lerpf(x0, x1, t)
		sz1 = lerpf(z0, z1, t)
		snh1 = lerpf(h0, h1, t)
	elif d0 < -WALL_EPS and d1 > WALL_EPS:
		var t: float = clampf(-d0 / (d1 - d0), 0.0, 1.0)
		sx0 = lerpf(x0, x1, t)
		sz0 = lerpf(z0, z1, t)
		snh0 = lerpf(h0, h1, t)
	else:
		if d0 <= WALL_EPS:
			snh0 = maxf(h0, nh0)
		if d1 <= WALL_EPS:
			snh1 = maxf(h1, nh1)

	seg_starts.append(Vector3(sx0, snh0, sz0))
	seg_ends.append(Vector3(sx1, snh1, sz1))


func _clip_poly_y(poly: Array[Vector3], y_plane: float, keep_above: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var count: int = poly.size()
	if count == 0:
		return out
	for i: int in range(count):
		var curr: Vector3 = poly[i]
		var prev: Vector3 = poly[(i + count - 1) % count]
		var curr_in: bool = (curr.y >= y_plane) if keep_above else (curr.y <= y_plane)
		var prev_in: bool = (prev.y >= y_plane) if keep_above else (prev.y <= y_plane)
		if curr_in != prev_in:
			var dy: float = curr.y - prev.y
			var t: float = clampf((y_plane - prev.y) / dy, 0.0, 1.0) if absf(dy) > 1e-6 else 0.0
			var hit: Vector3 = prev.lerp(curr, t)
			hit.y = y_plane
			out.append(hit)
		if curr_in:
			out.append(curr)
	return out


func _emit_wall_poly(
	st: SurfaceTool,
	poly: Array[Vector3],
	normal: Vector3,
	uv2: Vector2,
	v_origin_y: float,
	clamp_rim_v: bool,
	seg_start_xz: Vector2 = Vector2.ZERO,
	seg_end_xz: Vector2 = Vector2.ZERO,
	base_y0: float = 0.0,
	base_y1: float = 0.0,
	top_y0: float = 0.0,
	top_y1: float = 0.0
) -> void:
	if poly.size() < 3:
		return
	var use_z: bool = absf(normal.x) > 0.5
	var uvs: Array[Vector2] = []
	var cols: Array[Color] = []
	uvs.resize(poly.size())
	cols.resize(poly.size())
	var seg_dx: float = seg_end_xz.x - seg_start_xz.x
	var seg_dz: float = seg_end_xz.y - seg_start_xz.y
	var seg_len_sq: float = seg_dx * seg_dx + seg_dz * seg_dz
	for i: int in range(poly.size()):
		var p: Vector3 = poly[i]
		var u: float = (p.z if use_z else p.x) / TERRAIN_TILE_METERS
		var v: float = (v_origin_y - p.y) / TERRAIN_TILE_METERS
		if clamp_rim_v:
			v = clampf(v, 0.0, 0.9995)
		uvs[i] = Vector2(u, v)
		var t_seg: float = 0.0
		if seg_len_sq > 1e-8:
			t_seg = clampf(((p.x - seg_start_xz.x) * seg_dx + (p.z - seg_start_xz.y) * seg_dz) / seg_len_sq, 0.0, 1.0)
		var base_y_at_p: float = lerpf(base_y0, base_y1, t_seg)
		var top_y_at_p: float = lerpf(top_y0, top_y1, t_seg)
		var local_h: float = maxf(p.y - base_y_at_p, 0.0)
		var local_step: float = maxf(top_y_at_p - base_y_at_p, 0.0)
		cols[i] = VertexAOBaker.cliff_wall_color(local_h, local_step)
	for i: int in range(1, poly.size() - 1):
		_add_wall_tri_colored(
			st,
			poly[0], poly[i], poly[i + 1],
			normal,
			uvs[0], uvs[i], uvs[i + 1],
			uv2,
			cols[0], cols[i], cols[i + 1]
		)


func _emit_wall(
	st_terrain: SurfaceTool,
	x0: float, z0: float, h0: float, nh0: float,
	x1: float, z1: float, h1: float, nh1: float,
	normal: Vector3,
	uv2_cliff: Vector2,
	uv2_mossy_rim: Vector2
) -> void:
	var d0: float = h0 - nh0
	var d1: float = h1 - nh1
	if d0 <= WALL_EPS and d1 <= WALL_EPS:
		return

	var sx0: float = x0
	var sz0: float = z0
	var sh0: float = h0
	var snh0: float = nh0
	var sx1: float = x1
	var sz1: float = z1
	var sh1: float = h1
	var snh1: float = nh1

	if d0 > WALL_EPS and d1 < -WALL_EPS:
		var t: float = clampf(d0 / (d0 - d1), 0.0, 1.0)
		sx1 = lerpf(x0, x1, t)
		sz1 = lerpf(z0, z1, t)
		sh1 = lerpf(h0, h1, t)
		snh1 = sh1
		d1 = 0.0
	elif d0 < -WALL_EPS and d1 > WALL_EPS:
		var t: float = clampf(-d0 / (d1 - d0), 0.0, 1.0)
		sx0 = lerpf(x0, x1, t)
		sz0 = lerpf(z0, z1, t)
		sh0 = lerpf(h0, h1, t)
		snh0 = sh0
		d0 = 0.0

	if d0 <= WALL_EPS:
		sh0 = maxf(sh0, snh0)
		snh0 = sh0
		d0 = 0.0
	if d1 <= WALL_EPS:
		sh1 = maxf(sh1, snh1)
		snh1 = sh1
		d1 = 0.0

	if d0 <= WALL_EPS and d1 <= WALL_EPS:
		return

	var a := Vector3(sx0, sh0, sz0)
	var b := Vector3(sx1, sh1, sz1)
	var c := Vector3(sx1, snh1, sz1)
	var d := Vector3(sx0, snh0, sz0)

	var poly: Array[Vector3]
	if d0 > WALL_EPS and d1 > WALL_EPS:
		poly = [a, b, c, d]
	elif d0 > WALL_EPS:
		poly = [a, b, d]
	else:
		poly = [a, b, c]

	var seg_start_xz := Vector2(sx0, sz0)
	var seg_end_xz := Vector2(sx1, sz1)

	# Flat-top cliff faces get a crisp 4.0m mossy rim band at the top edge and seamless cliff rock below.
	# Sloped ramp side-wedges use continuous planar cliff rock UVs at strict 16 PPM.
	var is_flat_top: bool = absf(sh0 - sh1) <= 0.05
	if is_flat_top and maxf(d0, d1) > 0.12:
		var y_top: float = maxf(sh0, sh1)
		var y_split: float = y_top - MOSSY_RIM_HEIGHT
		var upper: Array[Vector3] = _clip_poly_y(poly, y_split, true)
		var lower: Array[Vector3] = _clip_poly_y(poly, y_split, false)
		_emit_wall_poly(st_terrain, upper, normal, uv2_mossy_rim, y_top, true, seg_start_xz, seg_end_xz, snh0, snh1, sh0, sh1)
		_emit_wall_poly(st_terrain, lower, normal, uv2_cliff, y_split, false, seg_start_xz, seg_end_xz, snh0, snh1, sh0, sh1)
	else:
		_emit_wall_poly(st_terrain, poly, normal, uv2_cliff, 0.0, false, seg_start_xz, seg_end_xz, snh0, snh1, sh0, sh1)


func _add_wall_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	normal: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2,
	uv2: Vector2,
	col: Color
) -> void:
	_add_wall_tri_colored(st, a, b, c, normal, uv_a, uv_b, uv_c, uv2, col, col, col)


func _add_wall_tri_colored(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	normal: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2,
	uv2: Vector2,
	col_a: Color, col_b: Color, col_c: Color
) -> void:
	var geo: Vector3 = (c - a).cross(b - a)
	if geo.length_squared() < 1e-10:
		return
	var vb: Vector3 = b
	var vc: Vector3 = c
	var uvb: Vector2 = uv_b
	var uvc: Vector2 = uv_c
	var cb: Color = col_b
	var cc: Color = col_c
	if geo.dot(normal) < 0.0:
		vb = c
		vc = b
		uvb = uv_c
		uvc = uv_b
		cb = col_c
		cc = col_b
	if (vc - a).cross(vb - a).dot(normal) <= 0.0:
		_bad_wall_normal_count += 1

	st.set_normal(normal)
	st.set_uv(uv_a)
	st.set_uv2(uv2)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_uv(uvb)
	st.set_uv2(uv2)
	st.set_color(cb)
	st.add_vertex(vb)

	st.set_normal(normal)
	st.set_uv(uvc)
	st.set_uv2(uv2)
	st.set_color(cc)
	st.add_vertex(vc)


func _add_uv_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2,
	uv2: Vector2,
	col: Color
) -> void:
	_add_uv_quad_colored(st, a, b, c, d, uv_a, uv_b, uv_c, uv_d, uv2, col, col, col, col)


func _add_uv_quad_colored(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2,
	uv2: Vector2,
	col_a: Color, col_b: Color, col_c: Color, col_d: Color
) -> void:
	# Strictly coplanar flat or cardinal ramp quad -> exact match to TerrainMath.get_height_at and solid prisms.
	var n0: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n0)
	st.set_uv(uv_a)
	st.set_uv2(uv2)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(n0)
	st.set_uv(uv_b)
	st.set_uv2(uv2)
	st.set_color(col_b)
	st.add_vertex(b)

	st.set_normal(n0)
	st.set_uv(uv_c)
	st.set_uv2(uv2)
	st.set_color(col_c)
	st.add_vertex(c)

	var n1: Vector3 = (d - a).cross(c - a).normalized()
	st.set_normal(n1)
	st.set_uv(uv_a)
	st.set_uv2(uv2)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(n1)
	st.set_uv(uv_c)
	st.set_uv2(uv2)
	st.set_color(col_c)
	st.add_vertex(c)

	st.set_normal(n1)
	st.set_uv(uv_d)
	st.set_uv2(uv2)
	st.set_color(col_d)
	st.add_vertex(d)


# ==============================================================================
# Flat-Plateau Placement Helpers (Zero Ramps Blocked, Zero Cliff Overhangs)
# ==============================================================================

func _collect_flat_tiles(min_tier: int = 0, max_tier: int = 4, skip_spawn: bool = true) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var gs: int = TerrainMath.GRID_SIZE
	for gz: int in range(gs):
		for gx: int in range(gs):
			if skip_spawn and TerrainMath.is_spawn_tile(gx, gz):
				continue
			if not TerrainMath.is_flat_tile(gx, gz):
				continue
			var t: int = TerrainMath.get_tier(gx, gz)
			if t < min_tier or t > max_tier:
				continue
			out.append(Vector2i(gx, gz))
	return out


func _is_flat_safe(pos2: Vector2, edge_margin: float, apron_extra_w: float = 0.0, apron_depth: float = 8.5) -> bool:
	var gx: int = TerrainMath.world_to_tile_x(pos2.x)
	var gz: int = TerrainMath.world_to_tile_z(pos2.y)
	if not TerrainMath.is_flat_tile(gx, gz):
		return false
	if TerrainMath.is_in_ramp_apron(pos2.x, pos2.y, apron_extra_w, apron_depth):
		return false
	if edge_margin > 0.0 and TerrainMath.is_near_cliff_edge(pos2.x, pos2.y, edge_margin):
		return false
	return true


func _is_prop_clear(
	pos2: Vector2,
	prop_radius: float,
	allow_ledge_bush: bool = false,
	is_tall_ruin: bool = false
) -> bool:
	var h: float = TerrainMath.get_height_at(pos2.x, pos2.y)
	if not ClutterClearance.is_clear(
		Vector3(pos2.x, h, pos2.y),
		prop_radius,
		_ramp_rects,
		_shrine_pts,
		_spawn_pos,
		_cliff_edges_xz,
		allow_ledge_bush,
		is_tall_ruin
	):
		return false
	if _chest_exclusions.size() > 0:
		var cr: float = CHEST_EXCLUSION_RADIUS + prop_radius * 0.5
		var cr_sq: float = cr * cr
		for cp: Vector2 in _chest_exclusions:
			if pos2.distance_squared_to(cp) < cr_sq:
				return false
	return true


func _footprint_matches_flat_tier(
	points: Array[Vector2],
	expected_tier: int,
	prop_radius: float = 0.5,
	is_tall_ruin: bool = false
) -> bool:
	for p: Vector2 in points:
		if absf(p.x) >= TerrainMath.HALF_WORLD - 1.5 or absf(p.y) >= TerrainMath.HALF_WORLD - 1.5:
			return false
		var gx: int = TerrainMath.world_to_tile_x(p.x)
		var gz: int = TerrainMath.world_to_tile_z(p.y)
		if not TerrainMath.is_flat_tile(gx, gz):
			return false
		if TerrainMath.get_tier(gx, gz) != expected_tier:
			return false
		if not _is_prop_clear(p, prop_radius, false, is_tall_ruin):
			return false
	return true


func _chunk_index(x: float, z: float) -> int:
	var span: float = TerrainMath.ARENA_RADIUS * 2.0
	var cx: int = clampi(int(floor(((x + TerrainMath.ARENA_RADIUS) / span) * float(CHUNK_GRID))), 0, CHUNK_GRID - 1)
	var cz: int = clampi(int(floor(((z + TerrainMath.ARENA_RADIUS) / span) * float(CHUNK_GRID))), 0, CHUNK_GRID - 1)
	return cz * CHUNK_GRID + cx


func _queue_chunk_collider(
	chunk_idx: int,
	is_heavy_obstacle: bool,
	entry: Dictionary
) -> void:
	if chunk_idx < 0 or chunk_idx >= CHUNK_GRID * CHUNK_GRID:
		return
	if is_heavy_obstacle:
		(_chunk_obstacle_entries[chunk_idx] as Array).append(entry)
	else:
		(_chunk_clutter_entries[chunk_idx] as Array).append(entry)


func _add_static_shadow(pos: Vector3, radius: float, opacity: float) -> void:
	var n: Vector3 = TerrainMath.get_normal_at(pos.x, pos.z)
	_static_shadow_entries.append({
		"pos": Vector3(pos.x, TerrainMath.get_height_at(pos.x, pos.z), pos.z),
		"normal": n,
		"radius": radius,
		"opacity": opacity,
	})


func _grove_tint(rng: RandomNumberGenerator, warm_bias: float = 0.0) -> Color:
	var v: float = rng.randf_range(0.94, 1.12)
	return Color(
		clampf(v + rng.randf_range(-0.04, 0.05) + warm_bias, 0.90, 1.16),
		clampf(v + rng.randf_range(-0.02, 0.05), 0.92, 1.16),
		clampf(v + rng.randf_range(-0.05, 0.04) - warm_bias * 0.5, 0.88, 1.12)
	)


func _compute_tight_world_aabb(mesh: ArrayMesh, transforms: Array[Transform3D]) -> AABB:
	if transforms.is_empty() or mesh == null:
		return AABB()
	var local_aabb: AABB = mesh.get_aabb()
	var corners: Array[Vector3] = []
	for ix: int in range(2):
		for iy: int in range(2):
			for iz: int in range(2):
				corners.append(Vector3(
					local_aabb.position.x + local_aabb.size.x * float(ix),
					local_aabb.position.y + local_aabb.size.y * float(iy),
					local_aabb.position.z + local_aabb.size.z * float(iz)
				))
	var first_pt: Vector3 = transforms[0] * corners[0]
	var min_p: Vector3 = first_pt
	var max_p: Vector3 = first_pt
	for xf: Transform3D in transforms:
		for c: Vector3 in corners:
			var wp: Vector3 = xf * c
			min_p = min_p.min(wp)
			max_p = max_p.max(wp)
	return AABB(min_p, max_p - min_p)


func _add_chunked_multimeshes(
	archetype_name: String,
	mesh: ArrayMesh,
	mat: Material,
	transforms: Array[Transform3D],
	colors: Array[Color],
	positions_2d: Array[Vector2],
	vis_range_end: float = 0.0,
	register_pots: bool = false,
	grid_dim: int = CHUNK_GRID
) -> void:
	if transforms.is_empty():
		return
	var eff_dim: int = maxi(grid_dim, 1)
	if eff_dim == 1:
		var mmi_all: MultiMeshInstance3D = _add_multimesh(
			archetype_name,
			mesh,
			mat,
			transforms,
			colors,
			vis_range_end
		)
		if register_pots:
			for j: int in range(transforms.size()):
				var p_world: Vector3 = transforms[j].origin
				var p2: Vector2 = positions_2d[j]
				_pot_grid.register_pot(Vector3(p2.x, p_world.y, p2.y), mmi_all, j, 0.54)
		return

	var n_chunks: int = eff_dim * eff_dim
	var span: float = TerrainMath.ARENA_RADIUS * 2.0
	var buckets_xf: Array = []
	var buckets_col: Array = []
	var buckets_pos: Array = []
	for _c: int in range(n_chunks):
		buckets_xf.append([])
		buckets_col.append([])
		buckets_pos.append([])

	for i: int in range(transforms.size()):
		var p2: Vector2 = positions_2d[i]
		var cx: int = clampi(int(floor(((p2.x + TerrainMath.ARENA_RADIUS) / span) * float(eff_dim))), 0, eff_dim - 1)
		var cz: int = clampi(int(floor(((p2.y + TerrainMath.ARENA_RADIUS) / span) * float(eff_dim))), 0, eff_dim - 1)
		var ci: int = cz * eff_dim + cx
		(buckets_xf[ci] as Array).append(transforms[i])
		(buckets_col[ci] as Array).append(colors[i])
		(buckets_pos[ci] as Array).append(p2)

	for ci: int in range(n_chunks):
		var xf_raw: Array = buckets_xf[ci] as Array
		if xf_raw.is_empty():
			continue
		var xf_list: Array[Transform3D] = []
		var col_list: Array[Color] = []
		var col_raw: Array = buckets_col[ci] as Array
		for j: int in range(xf_raw.size()):
			xf_list.append(xf_raw[j] as Transform3D)
			col_list.append(col_raw[j] as Color)

		var mmi: MultiMeshInstance3D = _add_multimesh(
			"%s_C%d" % [archetype_name, ci],
			mesh,
			mat,
			xf_list,
			col_list,
			vis_range_end
		)

		if register_pots:
			var pos_raw: Array = buckets_pos[ci] as Array
			for j: int in range(xf_list.size()):
				var p_world: Vector3 = xf_list[j].origin
				var p2: Vector2 = pos_raw[j] as Vector2
				_pot_grid.register_pot(Vector3(p2.x, p_world.y, p2.y), mmi, j, 0.54)


# ==============================================================================
# Pass 1 — Skyline & Valley Landmarks (Opaque 16 PPM, Strict Clearance)
# ==============================================================================

func _build_landmarks_pass1() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x909137

	# 1A) 9 Watchtowers crowning T3-T4 overlooks (OBSTACLE_COLLISION_LAYER_BIT).
	var tower_transforms: Array[Transform3D] = []
	var tower_colors: Array[Color] = []
	var tower_pos2: Array[Vector2] = []
	var lantern_transforms: Array[Transform3D] = []
	var lantern_colors: Array[Color] = []

	var high_tiles: Array[Vector2i] = _collect_flat_tiles(3, 4, true)
	var fallback_tiles: Array[Vector2i] = _collect_flat_tiles(2, 4, true)
	var sector_span: float = TAU / float(WATCHTOWER_TARGET)
	var base_sector_ang: float = rng.randf_range(0.0, TAU)

	for s_idx: int in range(WATCHTOWER_TARGET):
		var best_pos := Vector2.ZERO
		var best_score: float = -1e9
		var found: bool = false
		var s_start: float = base_sector_ang + float(s_idx) * sector_span
		var s_end: float = s_start + sector_span

		var pools: Array = [high_tiles, fallback_tiles]
		for pool_idx: int in range(pools.size()):
			if found:
				break
			var pool: Array[Vector2i] = pools[pool_idx]
			var min_dist: float = 80.0 if pool_idx == 0 else 56.0
			for tile: Vector2i in pool:
				var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
				if c.length() < 52.0:
					continue
				if pool_idx == 0:
					var ang: float = wrapf(atan2(c.y, c.x) - s_start, 0.0, TAU)
					if ang > (s_end - s_start) * 1.25:
						continue
				if _is_too_close(c, _watchtower_positions, min_dist):
					continue
				var candidate_pts: Array[Vector2] = [
					c + Vector2(rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5)),
					c + Vector2(rng.randf_range(-8.5, 8.5), rng.randf_range(-8.5, 8.5)),
					c,
				]
				var p := Vector2.ZERO
				var p_ok: bool = false
				for cp: Vector2 in candidate_pts:
					if _is_prop_clear(cp, 3.0, false, true) and _is_flat_safe(cp, LANDMARK_CLIFF_DROP_MARGIN, 1.0, 8.5):
						p = cp
						p_ok = true
						break
				if not p_ok:
					continue
				var t: int = TerrainMath.get_tier(tile.x, tile.y)
				var score: float = float(t) * 20.0 + rng.randf_range(0.0, 6.0)
				if score > best_score:
					best_score = score
					best_pos = p
					found = true

		if found:
			_watchtower_positions.append(best_pos)
			_ruin_positions.append(best_pos)
			tower_pos2.append(best_pos)
			var sy: float = rng.randf_range(1.16, 1.44)
			var sxz: float = rng.randf_range(1.06, 1.22)
			var yaw: float = rng.randf_range(0.0, TAU)
			var h: float = TerrainMath.get_height(best_pos.x, best_pos.y)
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sy, sxz))
			tower_transforms.append(Transform3D(basis, Vector3(best_pos.x, h - 0.85, best_pos.y)))
			tower_colors.append(_grove_tint(rng, 0.01))

			var l_basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sxz, sxz))
			lantern_transforms.append(Transform3D(l_basis, Vector3(best_pos.x, h - 0.85 + 14.15 * sy, best_pos.y)))
			var lcol: Color = Color.html("#4AF4FF") if (s_idx % 2 == 0) else Color.html("#FFB93E")
			lantern_colors.append(lcol)

			var col_r: float = 2.65 * sxz
			var col_h: float = 16.0 * sy
			_queue_chunk_collider(_chunk_index(best_pos.x, best_pos.y), true, {
				"type": "cylinder",
				"origin": Vector3(best_pos.x, h - 0.5 + col_h * 0.5, best_pos.y),
				"yaw": 0.0,
				"radius": col_r,
				"height": col_h,
			})
			_add_static_shadow(Vector3(best_pos.x, h, best_pos.y), 4.4 * sxz, 0.50)

	# 1B) 13 Stone Ruin Archways / Gateways (OBSTACLE_COLLISION_LAYER_BIT).
	var gate_transforms: Array[Transform3D] = []
	var gate_colors: Array[Color] = []
	var gate_pos2: Array[Vector2] = []
	var gate_tiles: Array[Vector2i] = _collect_flat_tiles(0, 3, true)
	gate_tiles.shuffle()
	var all_flat_tiles: Array[Vector2i] = _collect_flat_tiles(0, 4, true)
	var min_gate_dist: float = 52.0
	var gate_attempts: int = 0
	while gate_transforms.size() < GATEWAY_TARGET and gate_attempts < 7000:
		gate_attempts += 1
		if gate_attempts == 3600:
			min_gate_dist = 36.0
		var pool: Array[Vector2i] = gate_tiles if (gate_attempts < 4200 and not gate_tiles.is_empty()) else all_flat_tiles
		if pool.is_empty():
			break
		var tile: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		if c.length() < 32.0 or c.length() > get_playable_radius() - 8.0:
			continue
		if _is_too_close(c, _watchtower_positions, 18.0):
			continue
		if _is_too_close(c, get_gateway_positions(), min_gate_dist):
			continue
		var my_t: int = TerrainMath.get_tier(tile.x, tile.y)
		var p: Vector2 = c + Vector2(rng.randf_range(-7.5, 7.5), rng.randf_range(-7.5, 7.5))
		if not _is_prop_clear(p, 2.2, false, true):
			p = c
			if not _is_prop_clear(p, 2.2, false, true):
				continue

		var cardinal_yaws: Array[float] = [0.0, PI * 0.5]
		var yaw: float = cardinal_yaws[rng.randi_range(0, 1)] + rng.randf_range(-0.14, 0.14)
		var s: float = rng.randf_range(1.04, 1.22)
		var sy: float = rng.randf_range(1.14, 1.32)
		var right_dir := Vector2(cos(yaw), -sin(yaw))
		var fwd_dir := Vector2(sin(yaw), cos(yaw))
		var half_span: float = 3.85 * s
		var p_left: Vector2 = p - right_dir * (half_span + 0.8)
		var p_right: Vector2 = p + right_dir * (half_span + 0.8)
		if not _footprint_matches_flat_tier([p, p_left, p_right], my_t, 1.6, true):
			continue

		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		gate_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.55, p.y)))
		gate_colors.append(_grove_tint(rng, 0.01))
		gate_pos2.append(p)
		_gateway_records.append({"pos": p, "yaw": yaw, "scale": s, "forward": fwd_dir, "right": right_dir})
		_ruin_positions.append(p)

		var pr: float = 1.00 * s
		var ph: float = 10.2 * sy
		for side_p: Vector2 in [p - right_dir * half_span, p + right_dir * half_span]:
			_queue_chunk_collider(_chunk_index(side_p.x, side_p.y), true, {
				"type": "cylinder",
				"origin": Vector3(side_p.x, h - 0.5 + ph * 0.5, side_p.y),
				"yaw": 0.0,
				"radius": pr,
				"height": ph,
			})
			_add_static_shadow(Vector3(side_p.x, h, side_p.y), 1.9 * s, 0.42)

	# 1C) 24 Broken Medieval Fort Walls (unchunked single MultiMesh to stay inside draw-call budget).
	var wall_transforms: Array[Transform3D] = []
	var wall_colors: Array[Color] = []
	var wall_attempts: int = 0
	var min_wall_dist: float = 24.0
	while wall_transforms.size() < FORT_WALL_TARGET and wall_attempts < 10000:
		wall_attempts += 1
		if wall_attempts == 5500:
			min_wall_dist = 17.5
		var p: Vector2
		var yaw: float = rng.randf_range(0.0, TAU)
		var framing_tower: bool = (wall_transforms.size() < mini(_watchtower_positions.size() * 2, 16)) and not _watchtower_positions.is_empty() and wall_attempts < 4600
		if framing_tower:
			var tpos: Vector2 = _watchtower_positions[wall_transforms.size() % _watchtower_positions.size()]
			var tang: float = rng.randf_range(0.0, TAU)
			p = tpos + Vector2(cos(tang), sin(tang)) * rng.randf_range(11.0, 24.0)
			yaw = tang + PI * 0.5 + rng.randf_range(-0.35, 0.35)
		else:
			if all_flat_tiles.is_empty():
				break
			var tile: Vector2i = all_flat_tiles[rng.randi_range(0, all_flat_tiles.size() - 1)]
			if wall_attempts < 4600 and TerrainMath.get_tier(tile.x, tile.y) < 2:
				continue
			var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
			p = c + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0))

		if p.length() < 26.0 or p.length() > get_playable_radius() - 6.0:
			continue
		if _is_too_close(p, _watchtower_positions, 10.0):
			continue
		if _is_too_close(p, get_gateway_positions(), 14.0):
			continue
		if _is_too_close(p, _wall_positions, min_wall_dist):
			continue
		if not _is_prop_clear(p, 1.8, false, true):
			continue

		var my_t: int = TerrainMath.get_tier_at(p.x, p.y)
		var s: float = rng.randf_range(1.00, 1.24)
		var sy: float = rng.randf_range(1.05, 1.30)
		var fwd := Vector2(sin(yaw), cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		var wing_a: Vector2 = p + right * (3.6 * s)
		var wing_b: Vector2 = p + fwd * (3.2 * s)
		if not _footprint_matches_flat_tier([p, wing_a, wing_b], my_t, 1.5, true):
			continue

		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		wall_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.65, p.y)))
		wall_colors.append(_grove_tint(rng, 0.01))
		_wall_positions.append(p)
		_ruin_positions.append(p)

		_queue_chunk_collider(_chunk_index(p.x, p.y), true, {
			"type": "cylinder",
			"origin": Vector3(p.x, h - 0.5 + 2.75 * sy, p.y),
			"yaw": 0.0,
			"radius": 1.35 * s,
			"height": 5.5 * sy,
		})
		_queue_chunk_collider(_chunk_index(p.x + right.x * 2.6 * s, p.y + right.y * 2.6 * s), true, {
			"type": "cylinder",
			"origin": Vector3(p.x + right.x * 2.6 * s, h - 0.5 + 2.5 * sy, p.y + right.y * 2.6 * s),
			"yaw": 0.0,
			"radius": 1.25 * s,
			"height": 5.0 * sy,
		})
		_queue_chunk_collider(_chunk_index(p.x + fwd.x * 2.3 * s, p.y + fwd.y * 2.3 * s), true, {
			"type": "cylinder",
			"origin": Vector3(p.x + fwd.x * 2.3 * s, h - 0.5 + 2.4 * sy, p.y + fwd.y * 2.3 * s),
			"yaw": 0.0,
			"radius": 1.25 * s,
			"height": 4.8 * sy,
		})
		_add_static_shadow(Vector3(p.x, h, p.y), 3.6 * s, 0.44)

	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_mat.vertex_color_use_as_albedo = true
	lantern_mat.disable_fog = true

	_add_chunked_multimeshes("Watchtowers", Ps1PropMeshes.build_watchtower_mesh(), _opaque_prop_mat, tower_transforms, tower_colors, tower_pos2, 0.0, false, 1)
	_add_multimesh("WatchtowerLanterns", _build_lantern_flame_mesh(), lantern_mat, lantern_transforms, lantern_colors)
	_add_chunked_multimeshes("RuinArches", Ps1PropMeshes.build_ruin_arch_mesh(), _opaque_prop_mat, gate_transforms, gate_colors, gate_pos2, 0.0, false, 1)
	_add_multimesh("FortWalls", Ps1PropMeshes.build_fort_wall_mesh(), _opaque_prop_mat, wall_transforms, wall_colors)

	_prop_counts["watchtowers"] = tower_transforms.size()
	_prop_counts["gateways"] = gate_transforms.size()
	_prop_counts["walls"] = wall_transforms.size()
	_prop_counts["ruins"] = tower_transforms.size() + gate_transforms.size() + wall_transforms.size()


# ==============================================================================
# Pass 2 — Non-Uniform Perlin + Variable-Radius Blue-Noise Groves (Pine & Oak)
# ==============================================================================

func _blocks_gateway_lane(p: Vector2, extra_pad: float = 0.0) -> bool:
	for rec: Dictionary in _gateway_records:
		var gp: Vector2 = rec["pos"]
		var fwd: Vector2 = rec["forward"]
		var right: Vector2 = rec["right"]
		var s: float = float(rec["scale"])
		var d: Vector2 = p - gp
		var along: float = absf(d.dot(fwd))
		var across: float = absf(d.dot(right))
		if along < 8.5 + extra_pad and across < 4.6 * s + extra_pad:
			return true
	return false


func _build_forest_pass2() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x51A9F3

	var flat_tiles: Array[Vector2i] = _collect_flat_tiles(0, 4, true)
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5 - 2.4
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.5

	# Generate jittered candidates scored by low-frequency Perlin grove mask (local maxima first).
	var candidates: Array[Dictionary] = []
	var candidate_count: int = 2400
	for _i: int in range(candidate_count):
		if flat_tiles.is_empty():
			break
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var p: Vector2 = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-ts_half, ts_half), rng.randf_range(-ts_half, ts_half))
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r:
			continue
		if absf(p.x) > TerrainMath.HALF_WORLD - 3.2 or absf(p.y) > TerrainMath.HALF_WORLD - 3.2:
			continue
		var d: float = TerrainMath.get_forest_density(p.x, p.y)
		if d < TREE_MASK_CLEAR:
			continue # Preserve open surf glades.
		var score: float = d * 1.4 + rng.randf_range(0.0, 0.72)
		candidates.append({"pos": p, "density": d, "score": score, "tier": TerrainMath.get_tier(tile.x, tile.y)})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	# Variable-radius Blue-Noise filtering via 2D spatial hash.
	var hash_cell: float = 8.0
	var grid: Dictionary = {}
	var pine_xf: Array[Transform3D] = []
	var pine_col: Array[Color] = []
	var pine_pos: Array[Vector2] = []
	var oak_xf: Array[Transform3D] = []
	var oak_col: Array[Color] = []
	var oak_pos: Array[Vector2] = []

	for cand: Dictionary in candidates:
		if _tree_positions.size() >= TREE_TARGET:
			break
		var p: Vector2 = cand["pos"] as Vector2
		var d: float = float(cand["density"])
		var tier: int = int(cand["tier"])
		var min_sp: float = 5.2 if d > 0.72 else (6.6 if d > TREE_MASK_GROVE else 8.4)
		var min_sp_sq: float = min_sp * min_sp

		if not _is_prop_clear(p, 1.1, false, false):
			continue
		if _is_too_close(p, _watchtower_positions, 8.0):
			continue
		if _is_too_close(p, _wall_positions, 5.6):
			continue
		if _blocks_gateway_lane(p, 1.4):
			continue

		var cx: int = int(floor(p.x / hash_cell))
		var cz: int = int(floor(p.y / hash_cell))
		var too_close: bool = false
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var key := Vector2i(cx + dx, cz + dz)
				if not grid.has(key):
					continue
				for ep: Vector2 in (grid[key] as Array):
					if p.distance_squared_to(ep) < min_sp_sq:
						too_close = true
						break
				if too_close:
					break
			if too_close:
				break
		if too_close:
			continue

		var key_self := Vector2i(cx, cz)
		if not grid.has(key_self):
			grid[key_self] = []
		(grid[key_self] as Array).append(p)
		_tree_positions.append(p)

		var h: float = TerrainMath.get_height(p.x, p.y)
		var is_interior: bool = d > 0.68
		var s: float = rng.randf_range(0.92, 1.22) if is_interior else rng.randf_range(0.80, 1.06)
		var sy: float = rng.randf_range(1.04, 1.38) if is_interior else rng.randf_range(0.86, 1.12)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		var xf := Transform3D(basis, Vector3(p.x, h - 0.15, p.y))
		var tint: Color = _grove_tint(rng, rng.randf_range(-0.02, 0.03))

		var pine_chance: float = 0.66 if tier >= 2 else 0.42
		var is_pine: bool = rng.randf() < pine_chance
		var trunk_col_r: float
		if is_pine:
			pine_xf.append(xf)
			pine_col.append(tint)
			pine_pos.append(p)
			trunk_col_r = 0.44 * 0.80 * s # 80% of visual trunk radius (75-85% rule)
		else:
			oak_xf.append(xf)
			oak_col.append(tint)
			oak_pos.append(p)
			trunk_col_r = 0.52 * 0.80 * s # 80% of visual trunk radius (75-85% rule)

		# Tree trunk collider on dedicated CLUTTER_COLLISION_LAYER_BIT (excluded from SpringArm3D).
		var col_h: float = 7.2 * sy
		_queue_chunk_collider(_chunk_index(p.x, p.y), false, {
			"type": "cylinder",
			"origin": Vector3(p.x, h - 0.1 + col_h * 0.5, p.y),
			"yaw": 0.0,
			"radius": trunk_col_r,
			"height": col_h,
		})
		_add_static_shadow(Vector3(p.x, h, p.y), (2.45 if is_pine else 2.85) * s, 0.42)

	_add_chunked_multimeshes("PineTrees", Ps1PropMeshes.build_pine_tree_mesh(), _opaque_prop_mat, pine_xf, pine_col, pine_pos)
	_add_chunked_multimeshes("OakTrees", Ps1PropMeshes.build_oak_tree_mesh(), _opaque_prop_mat, oak_xf, oak_col, oak_pos)
	_prop_counts["trees"] = _tree_positions.size()
	_prop_counts["pine_trees"] = pine_xf.size()
	_prop_counts["oak_trees"] = oak_xf.size()


# ==============================================================================
# Pass 3 — Opaque Clutter, Breakable Pots & Static Ground Shadows
# ==============================================================================

func _build_clutter_pass3() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x808135

	var max_r: float = TerrainMath.ARENA_RADIUS - 3.0
	var flat_tiles: Array[Vector2i] = _collect_flat_tiles(0, 4, true)
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5 - 2.0

	# 3A) Faceted Mossy Boulders (CLUTTER_COLLISION_LAYER_BIT).
	var rock_xf: Array[Transform3D] = []
	var rock_col: Array[Color] = []
	var rock_pos: Array[Vector2] = []
	var attempts: int = 0
	var min_rock_dist: float = 4.2
	while rock_xf.size() < ROCK_COUNT and attempts < 26000 and not flat_tiles.is_empty():
		attempts += 1
		if attempts == 15000:
			min_rock_dist = 3.2
		var p: Vector2
		var mode: float = rng.randf()
		if mode < 0.55:
			var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
			p = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-ts_half, ts_half), rng.randf_range(-ts_half, ts_half))
		elif mode < 0.88 and not _tree_positions.is_empty():
			var anchor: Vector2 = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(3.2, 8.6)
		elif not _ruin_positions.is_empty():
			var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(5.5, 14.0)
		else:
			continue

		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r:
			continue
		if absf(p.x) > TerrainMath.HALF_WORLD - 2.6 or absf(p.y) > TerrainMath.HALF_WORLD - 2.6:
			continue
		if not _is_prop_clear(p, 1.35, false, false):
			continue
		if _blocks_gateway_lane(p, 1.2):
			continue
		if _is_too_close(p, _watchtower_positions, 6.2):
			continue
		if _is_too_close(p, _wall_positions, 4.2):
			continue
		if _is_too_close(p, _tree_positions, 2.8):
			continue
		if _is_too_close(p, _rock_positions, min_rock_dist):
			continue

		_rock_positions.append(p)
		rock_pos.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s_y: float = rng.randf_range(0.90, 1.65)
		var s_xz: float = rng.randf_range(0.86, 1.38)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s_xz, s_y, s_xz))
		rock_xf.append(Transform3D(basis, Vector3(p.x, h - 0.12 * s_y, p.y)))
		rock_col.append(_grove_tint(rng, 0.0))

		var col_h: float = 2.4 * s_y
		_queue_chunk_collider(_chunk_index(p.x, p.y), false, {
			"type": "cylinder",
			"origin": Vector3(p.x, h - 0.1 + col_h * 0.5, p.y),
			"yaw": 0.0,
			"radius": 1.40 * s_xz,
			"height": col_h,
		})
		_add_static_shadow(Vector3(p.x, h, p.y), 1.95 * s_xz, 0.40)

	# 3B) 17 Carved Monoliths (OBSTACLE_COLLISION_LAYER_BIT, single unchunked MultiMesh).
	var mono_xf: Array[Transform3D] = []
	var mono_col: Array[Color] = []
	var overlook_tiles: Array[Vector2i] = _collect_flat_tiles(3, 4, true)
	attempts = 0
	while mono_xf.size() < MONOLITH_TARGET and attempts < 8000:
		attempts += 1
		var p: Vector2
		var look_target := Vector2.ZERO
		if not _ruin_positions.is_empty() and rng.randf() < 0.65:
			var rp: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = rp + Vector2(cos(ang), sin(ang)) * rng.randf_range(9.0, 19.0)
			look_target = rp
		else:
			var pool: Array[Vector2i] = overlook_tiles if (not overlook_tiles.is_empty() and attempts < 5000) else flat_tiles
			if pool.is_empty():
				break
			var tile: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			p = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-8.5, 8.5), rng.randf_range(-8.5, 8.5))

		if p.length() < 24.0 or p.length() > max_r - 3.0:
			continue
		if not _is_prop_clear(p, 1.4, false, true):
			continue
		if _blocks_gateway_lane(p, 1.8):
			continue
		if _is_too_close(p, _watchtower_positions, 7.2):
			continue
		if _is_too_close(p, _wall_positions, 4.8):
			continue
		if _is_too_close(p, _monolith_positions, 20.0 if attempts < 4500 else 13.0):
			continue

		_monolith_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var to_look: Vector2 = (look_target - p)
		var yaw: float = atan2(to_look.x, to_look.y) + rng.randf_range(-0.4, 0.4)
		var s: float = rng.randf_range(1.06, 1.38)
		var sy: float = rng.randf_range(1.08, 1.46)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		mono_xf.append(Transform3D(basis, Vector3(p.x, h - 0.35, p.y)))
		mono_col.append(_grove_tint(rng, 0.01))

		_queue_chunk_collider(_chunk_index(p.x, p.y), true, {
			"type": "cylinder",
			"origin": Vector3(p.x, h - 0.3 + 2.45 * sy, p.y),
			"yaw": 0.0,
			"radius": 1.05 * s,
			"height": 4.9 * sy,
		})
		_add_static_shadow(Vector3(p.x, h, p.y), 1.9 * s, 0.42)

	# 3C) Opaque Timber Fences (CLUTTER_COLLISION_LAYER_BIT, box shape with rotation + translation only).
	var fence_xf: Array[Transform3D] = []
	var fence_col: Array[Color] = []
	var fence_pos: Array[Vector2] = []
	attempts = 0
	while fence_xf.size() < FENCE_COUNT and attempts < 10000 and not _ruin_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(6.8, 22.0)
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r:
			continue
		if not _is_prop_clear(p, 1.6, false, false):
			continue
		var my_t: int = TerrainMath.get_tier_at(p.x, p.y)
		var yaw: float = ang + PI * 0.5 + rng.randf_range(-0.2, 0.2)
		var s: float = rng.randf_range(0.95, 1.18)
		var right := Vector2(cos(yaw), -sin(yaw))
		if not _footprint_matches_flat_tier([p - right * (1.6 * s), p + right * (1.6 * s)], my_t, 0.6, false):
			continue
		if _blocks_gateway_lane(p, 0.5):
			continue
		if _is_too_close(p, _watchtower_positions, 5.8):
			continue
		if _is_too_close(p, _wall_positions, 3.4):
			continue
		if _is_too_close(p, fence_pos, 4.2):
			continue
		fence_pos.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		fence_xf.append(Transform3D(basis, Vector3(p.x, h - 0.06, p.y)))
		fence_col.append(_grove_tint(rng, 0.02))

		_queue_chunk_collider(_chunk_index(p.x, p.y), false, {
			"type": "box",
			"origin": Vector3(p.x, h + 0.62 * s, p.y),
			"yaw": yaw,
			"half_extents": Vector3(1.70 * s, 0.68 * s, 0.16 * s),
		})

	# 3D) Breakable Terracotta Pots (~54) — NO Jolt collider; tracked in BreakablePotGrid.
	var pot_xf: Array[Transform3D] = []
	var pot_col: Array[Color] = []
	var pot_pos: Array[Vector2] = []
	attempts = 0
	while pot_xf.size() < BREAKABLE_POT_COUNT and attempts < 9000:
		attempts += 1
		var anchor: Vector2
		if not _ruin_positions.is_empty() and rng.randf() < 0.72:
			anchor = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		elif not _tree_positions.is_empty():
			anchor = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		else:
			break
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(3.4, 13.0)
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r:
			continue
		if not _is_prop_clear(p, 0.65, false, false):
			continue
		if _blocks_gateway_lane(p, 0.4):
			continue
		if _is_too_close(p, _watchtower_positions, 3.8):
			continue
		if _is_too_close(p, pot_pos, 1.55):
			continue
		pot_pos.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.92, 1.24)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		pot_xf.append(Transform3D(basis, Vector3(p.x, h - 0.02, p.y)))
		pot_col.append(_grove_tint(rng, 0.03))

	# 3E) Opaque Faceted Bushes (pass-through, NO collider, allowed near cliff ledge if <= 1.2m).
	var bush_xf: Array[Transform3D] = []
	var bush_col: Array[Color] = []
	var bush_pos: Array[Vector2] = []
	attempts = 0
	while bush_xf.size() < BUSH_COUNT and attempts < 14000 and not _tree_positions.is_empty():
		attempts += 1
		var anchor: Vector2
		var mode: float = rng.randf()
		if mode < 0.56:
			anchor = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		elif mode < 0.86 and not _rock_positions.is_empty():
			anchor = _rock_positions[rng.randi_range(0, _rock_positions.size() - 1)]
		elif not _ruin_positions.is_empty():
			anchor = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		else:
			anchor = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(2.0, 6.2)
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r:
			continue
		if not _is_prop_clear(p, 0.75, true, false):
			continue
		if _blocks_gateway_lane(p, 0.5):
			continue
		_bush_positions.append(p)
		bush_pos.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.84, 1.12) # Height stays <= 1.18m (<= 1.2m ledge cap).
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		bush_xf.append(Transform3D(basis, Vector3(p.x, h - 0.05, p.y)))
		bush_col.append(_grove_tint(rng, -0.01))

	_add_chunked_multimeshes("Boulders", Ps1PropMeshes.build_boulder_mesh(), _opaque_prop_mat, rock_xf, rock_col, rock_pos, 0.0, false, 2)
	_add_multimesh("Monoliths", Ps1PropMeshes.build_monolith_mesh(), _opaque_prop_mat, mono_xf, mono_col)
	_add_chunked_multimeshes("Fences", Ps1PropMeshes.build_fence_mesh(), _opaque_prop_mat, fence_xf, fence_col, fence_pos, 0.0, false, 1)
	_add_chunked_multimeshes("BreakablePots", Ps1PropMeshes.build_breakable_pot_mesh(), _opaque_prop_mat, pot_xf, pot_col, pot_pos, 0.0, true, 1)
	_add_chunked_multimeshes("Bushes", Ps1PropMeshes.build_bush_mesh(), _opaque_prop_mat, bush_xf, bush_col, bush_pos, CLUTTER_VIS_RANGE_END)

	_prop_counts["rocks"] = rock_xf.size()
	_prop_counts["monoliths"] = mono_xf.size()
	_prop_counts["fences"] = fence_xf.size()
	_prop_counts["clay_pots"] = pot_xf.size()
	_prop_counts["breakable_pots"] = pot_xf.size()
	_prop_counts["bushes"] = bush_xf.size()


# ==============================================================================
# Helper Utilities
# ==============================================================================

func _add_multimesh(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	transforms: Array[Transform3D],
	colors: Array[Color],
	vis_range_end: float = 0.0
) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var tight_aabb: AABB = _compute_tight_world_aabb(mesh, transforms)
	mm.custom_aabb = tight_aabb

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if mat != null and not Ps1PropMeshes.is_gltf_mesh(mesh):
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.custom_aabb = tight_aabb
	if vis_range_end > 0.0:
		mmi.visibility_range_end = vis_range_end
		mmi.visibility_range_end_margin = CLUTTER_VIS_RANGE_MARGIN
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	_prop_nodes.append(mmi)
	return mmi


func _is_too_close(candidate: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for p: Vector2 in existing:
		if candidate.distance_squared_to(p) < min_sq:
			return true
	return false


func _build_lantern_flame_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = 0.74
	var h_bot: float = -0.38
	var h_top: float = 1.12
	var pts: Array[Vector3] = [
		Vector3(r, 0.0, 0.0),
		Vector3(0.0, 0.0, r),
		Vector3(-r, 0.0, 0.0),
		Vector3(0.0, 0.0, -r),
	]
	var top := Vector3(0.0, h_top, 0.0)
	var bot := Vector3(0.0, h_bot, 0.0)
	var c_core := Color(1.0, 1.0, 1.0)
	var c_mid := Color(0.86, 0.96, 1.0)
	for i: int in range(4):
		var ni: int = (i + 1) % 4
		_add_flat_tri(st, top, pts[i], pts[ni], c_core)
		_add_flat_tri(st, bot, pts[ni], pts[i], c_mid)
	return st.commit()


func _add_flat_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color
) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(b)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(c)


# ==============================================================================
# 392 Solid Full-Depth Triangular ConvexPolygonShape3D Prisms + Perimeter Walls
# ==============================================================================

func _build_ground_colliders() -> void:
	_ground_collider = StaticBody3D.new()
	_ground_collider.name = "TerrainCollider"
	_ground_collider.collision_layer = ObjectiveConfig.GROUND_COLLISION_LAYER_BIT
	_ground_collider.collision_mask = 0

	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var bottom_y: float = TerrainMath.get_skirt_y() # lowest_y - 20.0
	var wall_top_y: float = TerrainMath.get_highest_y() + PERIMETER_WALL_TOP_PAD
	_tile_collider_count = 0

	# 1) Exactly 392 (14x14x2) solid full-depth 6-vertex triangular ConvexPolygonShape3D prisms
	# matching the exact NW -> SE diagonal of TerrainMesh and TerrainMath.get_height_at().
	for gz: int in range(gs):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(gs):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var ch: Vector4 = TerrainMath.get_tile_corners(gx, gz) # (h_nw, h_ne, h_sw, h_se)

			# Upper-east triangle prism: (NW, NE, SE) covering u >= v.
			var prism_a := ConvexPolygonShape3D.new()
			prism_a.points = PackedVector3Array([
				Vector3(x0, bottom_y, z0),
				Vector3(x1, bottom_y, z0),
				Vector3(x1, bottom_y, z1),
				Vector3(x0, ch.x, z0),
				Vector3(x1, ch.y, z0),
				Vector3(x1, ch.w, z1),
			])
			var cs_a := CollisionShape3D.new()
			cs_a.name = "TilePrismA_%d_%d" % [gx, gz]
			cs_a.shape = prism_a
			_ground_collider.add_child(cs_a)
			_tile_collider_count += 1

			# Lower-west triangle prism: (NW, SE, SW) covering v > u.
			var prism_b := ConvexPolygonShape3D.new()
			prism_b.points = PackedVector3Array([
				Vector3(x0, bottom_y, z0),
				Vector3(x1, bottom_y, z1),
				Vector3(x0, bottom_y, z1),
				Vector3(x0, ch.x, z0),
				Vector3(x1, ch.w, z1),
				Vector3(x0, ch.z, z1),
			])
			var cs_b := CollisionShape3D.new()
			cs_b.name = "TilePrismB_%d_%d" % [gx, gz]
			cs_b.shape = prism_b
			_ground_collider.add_child(cs_b)
			_tile_collider_count += 1

	# 2) Invisible perimeter walls strictly outside [-HALF_WORLD, +HALF_WORLD] (+/-252.0m).
	var hw: float = TerrainMath.HALF_WORLD
	var t: float = PERIMETER_WALL_THICKNESS
	var wall_h: float = wall_top_y - bottom_y
	var wall_cy: float = bottom_y + wall_h * 0.5
	var full_span: float = hw * 2.0 + t * 2.0

	var wall_defs: Array[Dictionary] = [
		{"name": "PerimeterWall_N", "size": Vector3(full_span, wall_h, t), "pos": Vector3(0.0, wall_cy, -(hw + t * 0.5))},
		{"name": "PerimeterWall_S", "size": Vector3(full_span, wall_h, t), "pos": Vector3(0.0, wall_cy, hw + t * 0.5)},
		{"name": "PerimeterWall_W", "size": Vector3(t, wall_h, full_span), "pos": Vector3(-(hw + t * 0.5), wall_cy, 0.0)},
		{"name": "PerimeterWall_E", "size": Vector3(t, wall_h, full_span), "pos": Vector3(hw + t * 0.5, wall_cy, 0.0)},
	]
	for wd: Dictionary in wall_defs:
		var box := BoxShape3D.new()
		box.size = wd["size"] as Vector3
		var wcs := CollisionShape3D.new()
		wcs.name = str(wd["name"])
		wcs.shape = box
		wcs.position = wd["pos"] as Vector3
		_ground_collider.add_child(wcs)

	add_child(_ground_collider)


func _build_obstacle_colliders() -> void:
	# 3) Jolt PhysicsServer3D compound static bodies: 1 BODY_MODE_STATIC RID per 3x3 chunk per layer.
	# Heavy landmarks (watchtowers, arches, fort walls, monoliths) -> OBSTACLE_COLLISION_LAYER_BIT.
	# Trees (trunk 80%), boulders, fences -> CLUTTER_COLLISION_LAYER_BIT (excluded from SpringArm3D).
	var world_3d: World3D = get_world_3d()
	if world_3d == null or not world_3d.space.is_valid():
		return
	var space_rid: RID = world_3d.space
	var n_chunks: int = CHUNK_GRID * CHUNK_GRID
	for ci: int in range(n_chunks):
		var obs_raw: Array = _chunk_obstacle_entries[ci] as Array
		if not obs_raw.is_empty():
			var obs_list: Array[Dictionary] = []
			for e: Variant in obs_raw:
				obs_list.append(e as Dictionary)
			var obs_body: RID = _collider_builder.build_chunk_body(space_rid, ObjectiveConfig.OBSTACLE_COLLISION_LAYER_BIT, obs_list)
			if obs_body.is_valid():
				_chunk_body_rids.append(obs_body)
		var clu_raw: Array = _chunk_clutter_entries[ci] as Array
		if not clu_raw.is_empty():
			var clu_list: Array[Dictionary] = []
			for e: Variant in clu_raw:
				clu_list.append(e as Dictionary)
			var clu_body: RID = _collider_builder.build_chunk_body(space_rid, ChunkColliderBuilder.CLUTTER_COLLISION_LAYER_BIT, clu_list)
			if clu_body.is_valid():
				_chunk_body_rids.append(clu_body)
