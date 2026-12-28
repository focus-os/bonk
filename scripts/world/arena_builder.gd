class_name ArenaBuilder
extends Node3D

# Pass 1 — Skyline & Valley Landmarks (snapped to flat non-ramp plateaus)
const WATCHTOWER_TARGET: int = 9
const GATEWAY_TARGET: int = 13
const FORT_WALL_TARGET: int = 24

# Pass 2 — Noise-Masked Organic Forest Groves (340-380 trees)
const TREE_TARGET: int = 360
const TREE_MASK_CLEAR: float = 0.44
const TREE_MASK_GROVE: float = 0.54

# Pass 3 — Packed Anchored Environmental Storytelling Clutter
const ROCK_COUNT: int = 220
const MONOLITH_TARGET: int = 17
const FENCE_COUNT: int = 55
const CRATE_BARREL_COUNT: int = 45
const CLAY_POT_COUNT: int = 30
const MUSHROOM_COUNT: int = 100
const BUSH_COUNT: int = 180
const LOG_COUNT: int = 65
const GRASS_TUFT_COUNT: int = 320

const SPAWN_CLEARING_RADIUS: float = 20.0
const SHRINE_EXCLUSION_RADIUS: float = 11.0
const CHEST_EXCLUSION_RADIUS: float = 5.0
const CLUTTER_VIS_RANGE_END: float = 85.0
const CLUTTER_VIS_RANGE_MARGIN: float = 10.0
const WALL_EPS: float = 0.005
const RIM_RING_COUNT: int = 2
const PERIMETER_WALL_THICKNESS: float = 4.0
const PERIMETER_WALL_TOP_PAD: float = 72.0
const TERRAIN_TILE_METERS: float = AtlasCells.WORLD_TILE_METERS # 4.0m per 64px tile (16 PPM = 6.25 cm/px)
const MOSSY_RIM_HEIGHT: float = TERRAIN_TILE_METERS

const PS1_ATLAS_SHADER_PATH: String = "res://shaders/ps1_atlas_opaque.gdshader"
const TREE_DITHER_SHADER_PATH: String = "res://scripts/shaders/tree_dither.gdshader"
const LANDMARK_DITHER_SHADER_PATH: String = "res://scripts/shaders/landmark_dither.gdshader"
const LANDMARK_CLIFF_DROP_MARGIN: float = 6.0
const LANDMARK_RAMP_CLEARANCE: float = 8.0

var defer_props: bool = false

var _terrain_mat: ShaderMaterial
var _tree_mat: ShaderMaterial
var _landmark_dither_mat: ShaderMaterial
var _terrain_mesh: ArrayMesh
var _ground_collider: StaticBody3D
var _obstacle_collider: StaticBody3D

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
var _obstacle_records: Array[Dictionary] = [] # {pos: Vector2, y: float, radius: float, height: float}
var _tile_collider_count: int = 0
var _prop_counts: Dictionary = {}
var _static_draw_calls: int = 0
var _bad_wall_normal_count: int = 0


func _ready() -> void:
	TerrainMath.ensure_initialized()
	_build_base_world()
	if not defer_props:
		populate_props()


func set_objective_exclusions(shrine_and_portal_pos: Array[Vector2], chest_pos: Array[Vector2]) -> void:
	_shrine_portal_exclusions = shrine_and_portal_pos.duplicate()
	_chest_exclusions = chest_pos.duplicate()


func rebuild_for_seed(new_seed: int) -> void:
	TerrainMath.regenerate(new_seed)
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_clear_prop_state()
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
	# 3 ordered hierarchical placement passes snapped strictly onto flat non-ramp plateaus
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


func set_player_chest_position(pos: Vector3) -> void:
	if _tree_mat != null:
		_tree_mat.set_shader_parameter("player_pos", pos)
	if _landmark_dither_mat != null:
		_landmark_dither_mat.set_shader_parameter("player_pos", pos)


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
	return 1.0 - minf(float(taller) * 0.10, 0.22)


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
	# Calm valley olive-sage -> warm sunlit highland plateau tint.
	var valley_col := Color(0.84, 0.91, 0.80, 1.0)
	var ridge_col := Color(1.13, 1.12, 0.96, 1.0)
	var c: Color = valley_col.lerp(ridge_col, ht)
	if is_ramp:
		# Subtle sunlit path cue so slideable ramps pop cleanly across cliffs.
		c = Color(
			clampf(c.r * 1.10, 0.0, 1.24),
			clampf(c.g * 1.05, 0.0, 1.24),
			clampf(c.b * 0.84, 0.0, 1.24),
			1.0
		)
	return c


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


func _hits_objective_exclusion(pos2: Vector2, shrine_pad: float = 0.0, chest_pad: float = 0.0) -> bool:
	var sr: float = SHRINE_EXCLUSION_RADIUS + shrine_pad
	var sr_sq: float = sr * sr
	for sp: Vector2 in _shrine_portal_exclusions:
		if pos2.distance_squared_to(sp) < sr_sq:
			return true
	if chest_pad >= 0.0:
		var cr: float = CHEST_EXCLUSION_RADIUS + chest_pad
		var cr_sq: float = cr * cr
		for cp: Vector2 in _chest_exclusions:
			if pos2.distance_squared_to(cp) < cr_sq:
				return true
	return false


func _hits_clutter_exclusion(pos2: Vector2, shrine_r: float = 6.5, chest_r: float = 3.2) -> bool:
	var sr_sq: float = shrine_r * shrine_r
	for sp: Vector2 in _shrine_portal_exclusions:
		if pos2.distance_squared_to(sp) < sr_sq:
			return true
	var cr_sq: float = chest_r * chest_r
	for cp: Vector2 in _chest_exclusions:
		if pos2.distance_squared_to(cp) < cr_sq:
			return true
	return false


func _footprint_matches_flat_tier(
	points: Array[Vector2],
	expected_tier: int,
	cliff_drop_margin: float = 0.0,
	ramp_clearance: float = 0.0
) -> bool:
	for p: Vector2 in points:
		if absf(p.x) >= TerrainMath.HALF_WORLD - 1.2 or absf(p.y) >= TerrainMath.HALF_WORLD - 1.2:
			return false
		var gx: int = TerrainMath.world_to_tile_x(p.x)
		var gz: int = TerrainMath.world_to_tile_z(p.y)
		if not TerrainMath.is_flat_tile(gx, gz):
			return false
		if TerrainMath.get_tier(gx, gz) != expected_tier:
			return false
		if TerrainMath.is_in_ramp_apron(p.x, p.y, 0.5, 7.5):
			return false
		if ramp_clearance > 0.0 and TerrainMath.is_near_ramp_tile(p.x, p.y, ramp_clearance):
			return false
		if cliff_drop_margin > 0.0 and TerrainMath.is_near_cliff_drop(p.x, p.y, cliff_drop_margin):
			return false
	return true


# ==============================================================================
# Pass 1 — Skyline & Valley Landmarks (Monumental Scale on Flat Plateaus)
# ==============================================================================

func _build_landmarks_pass1() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x909137

	var lm_shader: Shader = load(LANDMARK_DITHER_SHADER_PATH)
	var stone_mat: Material
	if lm_shader != null:
		_landmark_dither_mat = ShaderMaterial.new()
		_landmark_dither_mat.shader = lm_shader
		_landmark_dither_mat.set_shader_parameter("player_pos", Vector3(0.0, 1.36, 0.0))
		_landmark_dither_mat.set_shader_parameter("cutout_radius", 1.95)
		_landmark_dither_mat.set_shader_parameter("fade_width", 0.75)
		_landmark_dither_mat.set_shader_parameter("player_pad", 0.35)
		stone_mat = _landmark_dither_mat
	else:
		push_error("Failed to load landmark dither shader: " + LANDMARK_DITHER_SHADER_PATH)
		stone_mat = _make_vertex_mat()

	# 1A) 9 Mossy Ruined Watchtowers / "Lighthouse" Towers (18m-24m tall) crowning T3-T4 overlooks.
	var tower_transforms: Array[Transform3D] = []
	var tower_colors: Array[Color] = []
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
			var min_dist: float = 82.0 if pool_idx == 0 else 58.0
			for tile: Vector2i in pool:
				var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
				if c.length() < 56.0:
					continue
				if pool_idx == 0:
					var ang: float = wrapf(atan2(c.y, c.x) - s_start, 0.0, TAU)
					if ang > (s_end - s_start) * 1.25:
						continue
				if _is_too_close(c, _watchtower_positions, min_dist):
					continue
				# Try tile center and a few radial offsets to clear shrines/portals, cliff drops & ramps.
				var candidate_pts: Array[Vector2] = [
					c + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)),
					c + Vector2(rng.randf_range(-9.5, 9.5), rng.randf_range(-9.5, 9.5)),
					c,
				]
				var p := Vector2.ZERO
				var p_ok: bool = false
				for cp: Vector2 in candidate_pts:
					if _hits_objective_exclusion(cp, 3.8, 2.5):
						continue
					if TerrainMath.is_near_ramp_tile(cp.x, cp.y, LANDMARK_RAMP_CLEARANCE + 2.8):
						continue
					if _is_flat_safe(cp, LANDMARK_CLIFF_DROP_MARGIN, 1.0, 8.5) and not TerrainMath.is_near_cliff_drop(cp.x, cp.y, LANDMARK_CLIFF_DROP_MARGIN):
						p = cp
						p_ok = true
						break
				if not p_ok:
					continue
				var t: int = TerrainMath.get_tier(tile.x, tile.y)
				var overlook_bonus: float = 14.0 if TerrainMath.is_near_cliff_drop(p.x, p.y, 14.5) else 0.0
				var apron_pen: float = -8.0 if TerrainMath.is_ramp_endpoint_tile(tile.x, tile.y) else 0.0
				var score: float = float(t) * 20.0 + overlook_bonus + apron_pen + rng.randf_range(0.0, 4.0)
				if score > best_score:
					best_score = score
					best_pos = p
					found = true

		if found:
			_watchtower_positions.append(best_pos)
			_ruin_positions.append(best_pos)
			# Watchtower mesh height from base (-0.85) is ~15.7m at sy=1.0 -> sy 1.18..1.48 gives ~18.5m..23.6m tall!
			var sy: float = rng.randf_range(1.18, 1.48)
			var sxz: float = rng.randf_range(1.06, 1.24)
			var yaw: float = rng.randf_range(0.0, TAU)
			var h: float = TerrainMath.get_height(best_pos.x, best_pos.y)
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sy, sxz))
			tower_transforms.append(Transform3D(basis, Vector3(best_pos.x, h - 0.85, best_pos.y)))
			var shade: float = rng.randf_range(0.90, 1.06)
			tower_colors.append(Color(shade, shade, shade * 0.98))

			var l_basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sxz, sxz))
			lantern_transforms.append(Transform3D(l_basis, Vector3(best_pos.x, h - 0.85 + 14.15 * sy, best_pos.y)))
			var lcol: Color = Color.html("#4AF4FF") if (s_idx % 2 == 0) else Color.html("#FFB93E")
			lantern_colors.append(lcol)

			_obstacle_records.append({"pos": best_pos, "y": h - 0.5, "radius": 2.65 * sxz, "height": 16.0 * sy})

	# 1B) 13 Wide Stone Ruin Archways / Gateways (11m-13m tall) framing flat valley avenues & plateau approaches.
	var gate_transforms: Array[Transform3D] = []
	var gate_colors: Array[Color] = []
	var gate_tiles: Array[Vector2i] = _collect_flat_tiles(0, 3, true)
	gate_tiles.shuffle()
	var min_gate_dist: float = 54.0
	var gate_attempts: int = 0
	var all_flat_tiles: Array[Vector2i] = _collect_flat_tiles(0, 4, true)
	while gate_transforms.size() < GATEWAY_TARGET and gate_attempts < 7000:
		gate_attempts += 1
		if gate_attempts == 3600:
			min_gate_dist = 38.0
		var pool: Array[Vector2i] = gate_tiles if (gate_attempts < 4200 and not gate_tiles.is_empty()) else all_flat_tiles
		if pool.is_empty():
			break
		var tile: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		if c.length() < 34.0 or c.length() > get_playable_radius() - 8.0:
			continue
		if _is_too_close(c, _watchtower_positions, 18.0):
			continue
		if _is_too_close(c, get_gateway_positions(), min_gate_dist):
			continue
		var my_t: int = TerrainMath.get_tier(tile.x, tile.y)
		if TerrainMath.is_ramp_endpoint_tile(tile.x, tile.y) and gate_attempts < 3800:
			continue
		var p: Vector2 = c + Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0))
		if not _is_flat_safe(p, LANDMARK_CLIFF_DROP_MARGIN, 0.8, 9.0):
			p = c
			if not _is_flat_safe(p, LANDMARK_CLIFF_DROP_MARGIN, 0.4, 8.5):
				continue
		if TerrainMath.is_near_ramp_tile(p.x, p.y, LANDMARK_RAMP_CLEARANCE):
			continue

		var cardinal_yaws: Array[float] = [0.0, PI * 0.5]
		var yaw: float = cardinal_yaws[rng.randi_range(0, 1)] + rng.randf_range(-0.14, 0.14)
		# Gateway mesh top is ~9.57m above ground at sy=1.0 -> sy 1.16..1.34 gives ~11.1m..12.8m tall!
		var s: float = rng.randf_range(1.06, 1.24)
		var sy: float = rng.randf_range(1.16, 1.34)
		var right_dir := Vector2(cos(yaw), -sin(yaw))
		var fwd_dir := Vector2(sin(yaw), cos(yaw))
		var half_span: float = 3.85 * s

		var p_left: Vector2 = p - right_dir * (half_span + 0.8)
		var p_right: Vector2 = p + right_dir * (half_span + 0.8)
		if not _footprint_matches_flat_tier([p, p_left, p_right], my_t, LANDMARK_CLIFF_DROP_MARGIN, LANDMARK_RAMP_CLEARANCE):
			yaw = (0.0 if absf(fwd_dir.x) > 0.5 else PI * 0.5)
			right_dir = Vector2(cos(yaw), -sin(yaw))
			fwd_dir = Vector2(sin(yaw), cos(yaw))
			p_left = p - right_dir * (half_span + 0.8)
			p_right = p + right_dir * (half_span + 0.8)
			if not _footprint_matches_flat_tier([p, p_left, p_right], my_t, LANDMARK_CLIFF_DROP_MARGIN, LANDMARK_RAMP_CLEARANCE):
				continue

		# Hard exclusion: center AND both gateway pillars strictly clear of every Charge Shrine / Boss Portal / Chest!
		if (
			_hits_objective_exclusion(p, 1.6, 1.4)
			or _hits_objective_exclusion(p_left, 1.4, 1.2)
			or _hits_objective_exclusion(p_right, 1.4, 1.2)
		):
			continue

		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		gate_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.55, p.y)))
		var gshade: float = rng.randf_range(0.90, 1.06)
		gate_colors.append(Color(gshade, gshade, gshade * 0.98))

		_gateway_records.append({"pos": p, "yaw": yaw, "scale": s, "forward": fwd_dir, "right": right_dir})
		_ruin_positions.append(p)

		# Twin pillar colliders ONLY so Gladius slides cleanly underneath the archway.
		_obstacle_records.append({"pos": p - right_dir * half_span, "y": h - 0.5, "radius": 1.00 * s, "height": 10.2 * sy})
		_obstacle_records.append({"pos": p + right_dir * half_span, "y": h - 0.5, "radius": 1.00 * s, "height": 10.2 * sy})

	# 1C) 24 Broken Medieval Fort Walls / L-Corners crowning plateau rims and watchtower approaches.
	var wall_transforms: Array[Transform3D] = []
	var wall_colors: Array[Color] = []
	var wall_attempts: int = 0
	var min_wall_dist: float = 24.0
	while wall_transforms.size() < FORT_WALL_TARGET and wall_attempts < 12000:
		wall_attempts += 1
		if wall_attempts == 6500:
			min_wall_dist = 17.5
		var p: Vector2
		var yaw: float = rng.randf_range(0.0, TAU)
		var framing_tower: bool = (wall_transforms.size() < mini(_watchtower_positions.size() * 2, 16)) and not _watchtower_positions.is_empty() and wall_attempts < 5200
		if framing_tower:
			var tpos: Vector2 = _watchtower_positions[wall_transforms.size() % _watchtower_positions.size()]
			var tang: float = rng.randf_range(0.0, TAU)
			p = tpos + Vector2(cos(tang), sin(tang)) * rng.randf_range(11.0, 26.0)
			yaw = tang + PI * 0.5 + rng.randf_range(-0.35, 0.35)
		else:
			if all_flat_tiles.is_empty():
				break
			var tile: Vector2i = all_flat_tiles[rng.randi_range(0, all_flat_tiles.size() - 1)]
			if wall_attempts < 5200 and TerrainMath.get_tier(tile.x, tile.y) < 2:
				continue
			var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
			p = c + Vector2(rng.randf_range(-10.5, 10.5), rng.randf_range(-10.5, 10.5))

		if p.length() < 26.0 or p.length() > get_playable_radius() - 6.0:
			continue
		if _is_too_close(p, _watchtower_positions, 10.0):
			continue
		if _is_too_close(p, get_gateway_positions(), 14.0):
			continue
		if _is_too_close(p, _wall_positions, min_wall_dist):
			continue
		if not _is_flat_safe(p, LANDMARK_CLIFF_DROP_MARGIN, 0.8, 8.8):
			continue
		if TerrainMath.is_near_ramp_tile(p.x, p.y, LANDMARK_RAMP_CLEARANCE):
			continue

		var my_t: int = TerrainMath.get_tier_at(p.x, p.y)
		var s: float = rng.randf_range(1.00, 1.25)
		var sy: float = rng.randf_range(1.05, 1.32)
		var fwd := Vector2(sin(yaw), cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		var wing_a: Vector2 = p + right * (3.8 * s)
		var wing_b: Vector2 = p + fwd * (3.4 * s)
		if not _footprint_matches_flat_tier([p, wing_a, wing_b], my_t, LANDMARK_CLIFF_DROP_MARGIN, LANDMARK_RAMP_CLEARANCE):
			continue
		if (
			_hits_objective_exclusion(p, 1.8, 1.5)
			or _hits_objective_exclusion(wing_a, 1.6, 1.4)
			or _hits_objective_exclusion(wing_b, 1.6, 1.4)
		):
			continue

		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		wall_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.65, p.y)))
		var wshade: float = rng.randf_range(0.88, 1.07)
		wall_colors.append(Color(wshade, wshade, wshade * 0.98))

		_wall_positions.append(p)
		_ruin_positions.append(p)
		_obstacle_records.append({"pos": p, "y": h - 0.5, "radius": 1.35 * s, "height": 5.5 * sy})
		_obstacle_records.append({"pos": p + right * (2.6 * s), "y": h - 0.5, "radius": 1.25 * s, "height": 5.0 * sy})
		_obstacle_records.append({"pos": p + fwd * (2.3 * s), "y": h - 0.5, "radius": 1.25 * s, "height": 4.8 * sy})

	var lantern_mat := StandardMaterial3D.new()
	lantern_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_mat.vertex_color_use_as_albedo = true
	lantern_mat.disable_fog = true

	_add_multimesh("Watchtowers", _build_watchtower_mesh(), stone_mat, tower_transforms, tower_colors)
	_add_multimesh("WatchtowerLanterns", _build_lantern_flame_mesh(), lantern_mat, lantern_transforms, lantern_colors)
	_add_multimesh("RuinGateways", _build_mossy_gateway_mesh(), stone_mat, gate_transforms, gate_colors)
	_add_multimesh("FortWalls", _build_fort_wall_mesh(), stone_mat, wall_transforms, wall_colors)

	_prop_counts["watchtowers"] = tower_transforms.size()
	_prop_counts["gateways"] = gate_transforms.size()
	_prop_counts["walls"] = wall_transforms.size()
	_prop_counts["ruins"] = tower_transforms.size() + gate_transforms.size() + wall_transforms.size()


# ==============================================================================
# Pass 2 — Noise-Masked Organic Forest Groves (250-275 Trees, Flat Non-Ramp Only)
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


func _is_clear_for_tree(pos2: Vector2, density: float, min_density: float, existing: Array[Vector2], min_spacing: float) -> bool:
	var r: float = pos2.length()
	if r < SPAWN_CLEARING_RADIUS or r > TerrainMath.ARENA_RADIUS - 3.5:
		return false
	if absf(pos2.x) > TerrainMath.HALF_WORLD - 3.2 or absf(pos2.y) > TerrainMath.HALF_WORLD - 3.2:
		return false
	if density < min_density:
		return false
	if not _is_flat_safe(pos2, 2.5, 1.0, 9.0):
		return false
	if _hits_objective_exclusion(pos2, 0.8, 0.6):
		return false
	if _is_too_close(pos2, _watchtower_positions, 8.2):
		return false
	if _is_too_close(pos2, _wall_positions, 5.8):
		return false
	if _blocks_gateway_lane(pos2, 1.4):
		return false
	if _is_too_close(pos2, existing, min_spacing):
		return false
	return true


func _build_forest_pass2() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x51A9F3

	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []

	var flat_tiles: Array[Vector2i] = _collect_flat_tiles(0, 4, true)
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5 - 2.6

	# Sub-pass A: Organic grove seed centers inside high-density Perlin islands.
	var grove_seeds: Array[Vector2] = []
	for _i: int in range(3200):
		if grove_seeds.size() >= 36 or flat_tiles.is_empty():
			break
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var p: Vector2 = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-ts_half, ts_half), rng.randf_range(-ts_half, ts_half))
		if p.length() < SPAWN_CLEARING_RADIUS + 6.0:
			continue
		var d: float = TerrainMath.get_forest_density(p.x, p.y)
		if d < 0.55:
			continue
		if _hits_objective_exclusion(p, 1.0, 0.8):
			continue
		if not _is_flat_safe(p, 2.8, 1.0, 9.0):
			continue
		if _is_too_close(p, grove_seeds, 22.0):
			continue
		grove_seeds.append(p)

	for seed_p: Vector2 in grove_seeds:
		if tree_transforms.size() >= TREE_TARGET:
			break
		var sd: float = TerrainMath.get_forest_density(seed_p.x, seed_p.y)
		if _is_clear_for_tree(seed_p, sd, TREE_MASK_CLEAR, _tree_positions, 5.4):
			_record_tree(seed_p, sd, rng, tree_transforms, tree_colors)

		var target_cluster: int = rng.randi_range(10, 18)
		var added: int = 0
		var tries: int = 0
		while added < target_cluster and tries < 140 and tree_transforms.size() < TREE_TARGET:
			tries += 1
			var base_p: Vector2 = seed_p
			if added > 0 and rng.randf() < 0.72:
				var idx: int = maxi(_tree_positions.size() - rng.randi_range(1, mini(added, _tree_positions.size())), 0)
				base_p = _tree_positions[idx]
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(5.4, 9.2)
			var p: Vector2 = base_p + Vector2(cos(ang) * dist, sin(ang) * dist)
			var d: float = TerrainMath.get_forest_density(p.x, p.y)
			if d < TREE_MASK_CLEAR:
				continue
			var min_sp: float = 5.4 if d > 0.74 else (6.4 if d > 0.62 else 7.4)
			if _is_clear_for_tree(p, d, TREE_MASK_CLEAR, _tree_positions, min_sp):
				_record_tree(p, d, rng, tree_transforms, tree_colors)
				added += 1

	# Sub-pass B: Fill remaining trees strictly inside noise-masked groves on flat plateaus & rims.
	var attempts: int = 0
	while tree_transforms.size() < TREE_TARGET and attempts < 36000 and not flat_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var p: Vector2 = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-ts_half, ts_half), rng.randf_range(-ts_half, ts_half))
		var d: float = TerrainMath.get_forest_density(p.x, p.y)
		var min_d: float = TREE_MASK_CLEAR if attempts < 22000 else 0.28
		if d < min_d:
			continue
		var min_sp: float
		if attempts >= 28000:
			min_sp = 4.8
		elif d > 0.74:
			min_sp = 5.4
		elif d > 0.62:
			min_sp = 6.4
		elif d > TREE_MASK_GROVE:
			min_sp = 7.6
		else:
			if attempts < 18000 and rng.randf() > 0.38:
				continue
			min_sp = 8.6
		if _is_clear_for_tree(p, d, min_d, _tree_positions, min_sp):
			_record_tree(p, d, rng, tree_transforms, tree_colors)

	var tree_shader: Shader = load(TREE_DITHER_SHADER_PATH)
	var tree_mat_override: Material
	if tree_shader != null:
		_tree_mat = ShaderMaterial.new()
		_tree_mat.shader = tree_shader
		_tree_mat.set_shader_parameter("player_pos", Vector3(0.0, 1.36, 0.0))
		_tree_mat.set_shader_parameter("cutout_radius", 1.55)
		_tree_mat.set_shader_parameter("fade_width", 0.65)
		_tree_mat.set_shader_parameter("player_pad", 0.35)
		_tree_mat.set_shader_parameter("cam_fade_radius", 6.0)
		_tree_mat.set_shader_parameter("cam_fade_inner", 2.6)
		tree_mat_override = _tree_mat
	else:
		push_error("Failed to load tree dither shader: " + TREE_DITHER_SHADER_PATH)
		tree_mat_override = _make_vertex_mat()

	_add_multimesh("RoundCanopyTrees", _build_round_canopy_tree_mesh(), tree_mat_override, tree_transforms, tree_colors)
	_prop_counts["trees"] = tree_transforms.size()


func _record_tree(
	pos2: Vector2,
	density: float,
	rng: RandomNumberGenerator,
	tree_transforms: Array[Transform3D],
	tree_colors: Array[Color]
) -> void:
	_tree_positions.append(pos2)
	var h: float = TerrainMath.get_height(pos2.x, pos2.y)
	var is_interior: bool = density > 0.68
	var s: float = rng.randf_range(0.92, 1.24) if is_interior else rng.randf_range(0.76, 1.04)
	var sy: float = rng.randf_range(1.06, 1.48) if is_interior else rng.randf_range(0.78, 1.10)
	var yaw: float = rng.randf_range(0.0, TAU)
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
	tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.35, pos2.y)))
	# Slim trunk-only collider.
	_obstacle_records.append({"pos": pos2, "y": h - 0.3, "radius": 0.42 * s, "height": 7.4 * sy})
	var tint: float = rng.randf_range(0.84, 1.07)
	tree_colors.append(Color(tint * rng.randf_range(0.92, 1.04), tint, tint * rng.randf_range(0.86, 1.00)))


# ==============================================================================
# Pass 3 — Packed Anchored Clutter (Flat Non-Ramp Tiles, vis_range_end = 85.0)
# ==============================================================================

func _build_clutter_pass3() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x808135

	var prop_mat: StandardMaterial3D = _make_vertex_mat()
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.0
	var flat_tiles: Array[Vector2i] = _collect_flat_tiles(0, 4, true)
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5 - 2.0

	# 3A) Large Jagged Boulders (~220, 3m-6.5m tall) anchored near cliff bases and groves.
	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	var attempts: int = 0
	var min_rock_dist: float = 4.2
	while rock_transforms.size() < ROCK_COUNT and attempts < 40000 and not flat_tiles.is_empty():
		attempts += 1
		if attempts == 22000:
			min_rock_dist = 3.2
		var p: Vector2
		var mode: float = rng.randf()
		if mode < 0.58:
			var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
			p = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-ts_half, ts_half), rng.randf_range(-ts_half, ts_half))
			if attempts < 26000 and not TerrainMath.is_near_cliff_base(p.x, p.y, 7.2):
				continue
		elif mode < 0.90 and not _tree_positions.is_empty():
			var anchor: Vector2 = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(3.2, 8.8)
		elif not _ruin_positions.is_empty():
			var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(5.5, 14.5)
		else:
			continue

		if p.length() < SPAWN_CLEARING_RADIUS - 1.5 or p.length() > max_r:
			continue
		if absf(p.x) > TerrainMath.HALF_WORLD - 2.6 or absf(p.y) > TerrainMath.HALF_WORLD - 2.6:
			continue
		if not _is_flat_safe(p, 2.2, 0.8, 8.8):
			continue
		if _hits_objective_exclusion(p, 1.2, 0.8):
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
		var h: float = TerrainMath.get_height(p.x, p.y)
		# Rock mesh height is 3.60m at s_y=1.0 -> s_y 0.96..1.88 gives ~3.1m..6.1m visible height!
		var s_y: float = rng.randf_range(0.96, 1.88)
		var s_xz: float = rng.randf_range(0.85, 1.45)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(
			Vector3(s_xz * rng.randf_range(0.84, 1.18), s_y, s_xz * rng.randf_range(0.84, 1.18))
		)
		rock_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.34 * s_y, p.y)))
		_obstacle_records.append({"pos": p, "y": h - 0.3, "radius": 1.28 * s_xz, "height": 3.1 * s_y})
		var shade: float = rng.randf_range(0.82, 1.07)
		rock_colors.append(Color(shade * 0.98, shade, shade * 1.03))

	# 3B) 17 Quirky Carved Moai Stone Heads / Monoliths near overlooks, towers, and ruins.
	var mono_transforms: Array[Transform3D] = []
	var mono_colors: Array[Color] = []
	var overlook_tiles: Array[Vector2i] = _collect_flat_tiles(3, 4, true)
	attempts = 0
	while mono_transforms.size() < MONOLITH_TARGET and attempts < 9000:
		attempts += 1
		var p: Vector2
		var look_target := Vector2.ZERO
		if mono_transforms.size() < _watchtower_positions.size() and attempts < 3000:
			var tp: Vector2 = _watchtower_positions[mono_transforms.size()]
			var ang: float = rng.randf_range(0.0, TAU)
			p = tp + Vector2(cos(ang), sin(ang)) * rng.randf_range(9.5, 20.0)
			look_target = Vector2.ZERO
		elif not _ruin_positions.is_empty() and rng.randf() < 0.65:
			var rp: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = rp + Vector2(cos(ang), sin(ang)) * rng.randf_range(8.5, 18.0)
			look_target = rp
		else:
			var pool: Array[Vector2i] = overlook_tiles if (not overlook_tiles.is_empty() and attempts < 6000) else flat_tiles
			if pool.is_empty():
				break
			var tile: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			p = TerrainMath.tile_center(tile.x, tile.y) + Vector2(rng.randf_range(-9.0, 9.0), rng.randf_range(-9.0, 9.0))
			look_target = Vector2.ZERO

		if p.length() < 26.0 or p.length() > max_r - 3.0:
			continue
		if not _is_flat_safe(p, 2.8, 0.8, 8.8):
			continue
		if _hits_objective_exclusion(p, 1.0, 0.6):
			continue
		if _blocks_gateway_lane(p, 1.8):
			continue
		if _is_too_close(p, _watchtower_positions, 7.2):
			continue
		if _is_too_close(p, _wall_positions, 4.8):
			continue
		if _is_too_close(p, _monolith_positions, 22.0 if attempts < 5500 else 14.0):
			continue

		_monolith_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var to_look: Vector2 = (look_target - p)
		var yaw: float = atan2(to_look.x, to_look.y) + rng.randf_range(-0.45, 0.45)
		var s: float = rng.randf_range(1.06, 1.42)
		var sy: float = rng.randf_range(1.08, 1.50)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), yaw, rng.randf_range(-0.05, 0.05))).scaled(Vector3(s, sy, s))
		mono_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.35, p.y)))
		_obstacle_records.append({"pos": p, "y": h - 0.3, "radius": 1.05 * s, "height": 4.9 * sy})
		var mshade: float = rng.randf_range(0.88, 1.08)
		mono_colors.append(Color(mshade, mshade, mshade * 0.99))

	# 3C) Weathered Wooden Fences (~55) near fort walls, gateways, and watchtower approaches.
	var fence_transforms: Array[Transform3D] = []
	var fence_colors: Array[Color] = []
	var placed_fences: Array[Vector2] = []
	attempts = 0
	while fence_transforms.size() < FENCE_COUNT and attempts < 11000 and not _ruin_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(6.5, 22.0)
		var p: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() < SPAWN_CLEARING_RADIUS - 1.0 or p.length() > max_r:
			continue
		if not _is_flat_safe(p, 2.2, 0.6, 8.5):
			continue
		if _hits_clutter_exclusion(p, 7.2, 3.8):
			continue
		var my_t: int = TerrainMath.get_tier_at(p.x, p.y)
		var yaw: float = ang + PI * 0.5 + rng.randf_range(-0.22, 0.22)
		var s: float = rng.randf_range(0.95, 1.24)
		var right := Vector2(cos(yaw), -sin(yaw))
		if not _footprint_matches_flat_tier([p - right * (1.7 * s), p + right * (1.7 * s)], my_t):
			continue
		if _blocks_gateway_lane(p, 0.4):
			continue
		if _is_too_close(p, _watchtower_positions, 5.8):
			continue
		if _is_too_close(p, _wall_positions, 3.4):
			continue
		if _is_too_close(p, placed_fences, 4.2):
			continue
		placed_fences.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		fence_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.14, p.y)))
		var fshade: float = rng.randf_range(0.86, 1.06)
		fence_colors.append(Color(fshade, fshade * 0.96, fshade * 0.92))

	# 3D) Stacked Crates/Barrels (~45) & Clay Pots (~30) = 75 clustered near ruins & watchtowers.
	var crate_transforms: Array[Transform3D] = []
	var crate_colors: Array[Color] = []
	var pot_transforms: Array[Transform3D] = []
	var pot_colors: Array[Color] = []
	var ruin_clutter_anchors: Array[Vector2] = []
	ruin_clutter_anchors.append_array(_watchtower_positions)
	ruin_clutter_anchors.append_array(_wall_positions)
	ruin_clutter_anchors.append_array(get_gateway_positions())
	var placed_crates: Array[Vector2] = []

	attempts = 0
	while crate_transforms.size() < CRATE_BARREL_COUNT and attempts < 8000 and not ruin_clutter_anchors.is_empty():
		attempts += 1
		var anchor: Vector2 = ruin_clutter_anchors[rng.randi_range(0, ruin_clutter_anchors.size() - 1)]
		var is_tower: bool = _is_too_close(anchor, _watchtower_positions, 1.0)
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(4.4, 11.5) if is_tower else rng.randf_range(2.8, 9.2)
		var p: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() > max_r or not _is_flat_safe(p, 1.5, 0.4, 8.2):
			continue
		if _hits_clutter_exclusion(p, 6.8, 3.4):
			continue
		if _blocks_gateway_lane(p, 0.6):
			continue
		if _is_too_close(p, _watchtower_positions, 4.0):
			continue
		if _is_too_close(p, placed_crates, 1.85):
			continue
		placed_crates.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.92, 1.28)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		crate_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.08, p.y)))
		var cshade: float = rng.randf_range(0.88, 1.08)
		crate_colors.append(Color(cshade, cshade * 0.96, cshade * 0.92))

	attempts = 0
	while pot_transforms.size() < CLAY_POT_COUNT and attempts < 6500 and not _ruin_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(3.6, 12.2)
		var p: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() > max_r or not _is_flat_safe(p, 1.4, 0.3, 8.0):
			continue
		if _hits_clutter_exclusion(p, 6.5, 3.2):
			continue
		if _blocks_gateway_lane(p, 0.4):
			continue
		if _is_too_close(p, _watchtower_positions, 3.8):
			continue
		if _is_too_close(p, placed_crates, 1.3):
			continue
		placed_crates.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.90, 1.34)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(Vector3(s, s, s))
		pot_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.06, p.y)))
		var pshade: float = rng.randf_range(0.88, 1.08)
		pot_colors.append(Color(pshade, pshade * 0.94, pshade * 0.90))

	# 3E) Mossy Fallen Logs (~65) tucked around tree groves.
	var log_transforms: Array[Transform3D] = []
	var log_colors: Array[Color] = []
	attempts = 0
	while log_transforms.size() < LOG_COUNT and attempts < 18000 and not _tree_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(3.0, 9.6)
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r - 2.0:
			continue
		if not _is_flat_safe(p, 2.8, 0.6, 8.8):
			continue
		var my_t: int = TerrainMath.get_tier_at(p.x, p.y)
		var s: float = rng.randf_range(0.86, 1.24)
		var yaw: float = rng.randf_range(0.0, TAU)
		var axis_dir := Vector2(cos(yaw), -sin(yaw))
		var la: Vector2 = p - axis_dir * (2.2 * s)
		var lb: Vector2 = p + axis_dir * (2.2 * s)
		if not _footprint_matches_flat_tier([la, lb], my_t):
			continue
		if _hits_objective_exclusion(p, 0.8, 0.6) or _hits_objective_exclusion(la, 0.6, 0.4) or _hits_objective_exclusion(lb, 0.6, 0.4):
			continue
		if _blocks_gateway_lane(p, 1.0):
			continue
		if _is_too_close(p, _ruin_positions, 5.5):
			continue
		if _is_too_close(p, _tree_positions, 2.4):
			continue
		if _is_too_close(p, _rock_positions, 2.8):
			continue
		if _is_too_close(p, _log_positions, 5.2):
			continue
		_log_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		log_transforms.append(Transform3D(basis, Vector3(p.x, h + 0.24 * s, p.y)))
		_obstacle_records.append({"pos": p, "y": h - 0.1, "radius": 1.40 * s, "height": 1.2 * s})
		var lshade: float = rng.randf_range(0.86, 1.06)
		log_colors.append(Color(lshade, lshade * 0.98, lshade * 0.95))

	# 3F) Giant Red-Cap Forest Toadstools (~100) tucked around tree bases, logs & rocks.
	var mush_transforms: Array[Transform3D] = []
	var mush_colors: Array[Color] = []
	attempts = 0
	while mush_transforms.size() < MUSHROOM_COUNT and attempts < 14000 and not _tree_positions.is_empty():
		attempts += 1
		var anchor: Vector2
		var mode: float = rng.randf()
		if mode < 0.62:
			anchor = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		elif mode < 0.84 and not _log_positions.is_empty():
			anchor = _log_positions[rng.randi_range(0, _log_positions.size() - 1)]
		elif not _rock_positions.is_empty():
			anchor = _rock_positions[rng.randi_range(0, _rock_positions.size() - 1)]
		else:
			anchor = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(1.6, 5.4)
		if p.length() < SPAWN_CLEARING_RADIUS - 2.5 or p.length() > max_r:
			continue
		if not _is_flat_safe(p, 1.2, 0.2, 7.6):
			continue
		if _hits_clutter_exclusion(p, 6.2, 3.0):
			continue
		if _blocks_gateway_lane(p, 0.4):
			continue
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.82, 1.48)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(Vector3(s, s * rng.randf_range(0.85, 1.24), s))
		mush_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.08, p.y)))
		var msh: float = rng.randf_range(0.90, 1.08)
		mush_colors.append(Color(msh, msh, msh))

	# 3G) Chunky Bushes (~180) tucked around tree bases, boulders & ruin walls.
	var bush_transforms: Array[Transform3D] = []
	var bush_colors: Array[Color] = []
	attempts = 0
	while bush_transforms.size() < BUSH_COUNT and attempts < 20000 and not _tree_positions.is_empty():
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
		if p.length() < SPAWN_CLEARING_RADIUS - 2.5 or p.length() > max_r:
			continue
		if not _is_flat_safe(p, 1.4, 0.2, 7.6):
			continue
		if _hits_clutter_exclusion(p, 6.5, 3.2):
			continue
		if _blocks_gateway_lane(p, 0.5):
			continue
		_bush_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.84, 1.46)
		var sy: float = s * rng.randf_range(0.78, 1.24)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		bush_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.14, p.y)))
		var bc: Color = Color.html("#4A6E35").lerp(Color.html("#6D904A"), rng.randf())
		var bshade: float = rng.randf_range(0.88, 1.07)
		bush_colors.append(Color(clampf(bc.r * bshade, 0.0, 1.0), clampf(bc.g * bshade, 0.0, 1.0), clampf(bc.b * bshade, 0.0, 1.0)))

	# 3H) Grass Tufts (~320) anchored around trees, rocks, bushes, logs & ruins.
	var tuft_transforms: Array[Transform3D] = []
	var tuft_colors: Array[Color] = []
	attempts = 0
	while tuft_transforms.size() < GRASS_TUFT_COUNT and attempts < 22000:
		attempts += 1
		var anchor: Vector2
		var mode: float = rng.randf()
		if mode < 0.36 and not _tree_positions.is_empty():
			anchor = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		elif mode < 0.62 and not _rock_positions.is_empty():
			anchor = _rock_positions[rng.randi_range(0, _rock_positions.size() - 1)]
		elif mode < 0.80 and not _bush_positions.is_empty():
			anchor = _bush_positions[rng.randi_range(0, _bush_positions.size() - 1)]
		elif mode < 0.90 and not _log_positions.is_empty():
			anchor = _log_positions[rng.randi_range(0, _log_positions.size() - 1)]
		elif not _ruin_positions.is_empty():
			anchor = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		else:
			continue
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(1.2, 5.4)
		if p.length() > max_r or not _is_flat_safe(p, 0.6, 0.0, 5.0):
			continue
		if _hits_clutter_exclusion(p, 5.4, 2.4):
			continue
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.92, 1.56)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.90, 1.32), s))
		tuft_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.05, p.y)))
		var gcol: Color = Color.html("#55743D").lerp(Color.html("#749452"), rng.randf())
		var gshade: float = rng.randf_range(0.92, 1.06)
		tuft_colors.append(Color(clampf(gcol.r * gshade, 0.0, 1.0), clampf(gcol.g * gshade, 0.0, 1.0), clampf(gcol.b * gshade, 0.0, 1.0)))

	var grass_tuft_mat: StandardMaterial3D = _make_vertex_mat()
	grass_tuft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_add_multimesh("Rocks", _build_rock_mesh(), prop_mat, rock_transforms, rock_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("Monoliths", _build_ancient_head_monolith_mesh(), prop_mat, mono_transforms, mono_colors)
	_add_multimesh("WoodFences", _build_wood_fence_mesh(), prop_mat, fence_transforms, fence_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("CratesBarrels", _build_crates_barrel_mesh(), prop_mat, crate_transforms, crate_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("ClayPots", _build_clay_pots_mesh(), prop_mat, pot_transforms, pot_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("FallenLogs", _build_fallen_log_mesh(), prop_mat, log_transforms, log_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("Mushrooms", _build_red_mushroom_mesh(), prop_mat, mush_transforms, mush_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("Bushes", _build_bush_mesh(), prop_mat, bush_transforms, bush_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("GrassTufts", _build_grass_tuft_mesh(), grass_tuft_mat, tuft_transforms, tuft_colors, CLUTTER_VIS_RANGE_END)

	_prop_counts["rocks"] = rock_transforms.size()
	_prop_counts["monoliths"] = mono_transforms.size()
	_prop_counts["fences"] = fence_transforms.size()
	_prop_counts["crates_barrels"] = crate_transforms.size()
	_prop_counts["clay_pots"] = pot_transforms.size()
	_prop_counts["crates_and_pots"] = crate_transforms.size() + pot_transforms.size()
	_prop_counts["fallen_logs"] = log_transforms.size()
	_prop_counts["mushrooms"] = mush_transforms.size()
	_prop_counts["bushes"] = bush_transforms.size()
	_prop_counts["tufts"] = tuft_transforms.size()


# ==============================================================================
# Helper Utilities
# ==============================================================================

func _make_vertex_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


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

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


# ==============================================================================
# Procedural Low-Poly PS1 Meshes (Preserved 1.41i Models)
# ==============================================================================

func _build_watchtower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_dark := Color.html("#46494F")
	var stone_mid := Color.html("#61656B")
	var stone_hi := Color.html("#797C82")
	var moss := Color.html("#447C36")
	var wood_dark := Color.html("#4B311E")

	_add_cylinder_prism(st, -1.2, 1.8, 3.35, 2.85, 8, stone_dark)
	_add_cylinder_prism(st, 1.8, 11.4, 2.75, 2.15, 8, stone_mid)
	_add_cylinder_prism(st, 11.3, 12.15, 2.35, 2.88, 8, stone_dark)
	_add_cylinder_prism(st, 12.15, 12.85, 2.88, 2.88, 8, stone_hi)
	var deck_c := Vector3(0.0, 12.85, 0.0)
	for i: int in range(8):
		var a0: float = TAU * float(i) / 8.0
		var a1: float = TAU * float(i + 1) / 8.0
		_add_flat_tri(st, deck_c, Vector3(cos(a1) * 2.88, 12.85, sin(a1) * 2.88), Vector3(cos(a0) * 2.88, 12.85, sin(a0) * 2.88), stone_dark)

	var merlon_h: Array[float] = [1.45, 0.85, 1.60, 0.45, 1.50, 1.15, 0.65, 1.35]
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0 + 0.2
		var mx: float = cos(a) * 2.48
		var mz: float = sin(a) * 2.48
		var mh: float = merlon_h[i]
		_add_box_prism(st, Vector3(mx, 12.85, mz), Vector3(0.60, mh, 0.60), stone_mid if (i % 2 == 0) else stone_hi)
		if i % 2 == 0:
			_add_box_prism(st, Vector3(mx, 12.85 + mh, mz), Vector3(0.56, 0.26, 0.56), moss)

	_add_box_prism(st, Vector3(0.0, 0.6, 2.75), Vector3(0.95, 2.4, 0.35), wood_dark)
	_add_box_prism(st, Vector3(0.0, 3.0, 2.85), Vector3(1.25, 0.48, 0.50), stone_hi)

	_add_cylinder_prism(st, 12.85, 13.75, 1.18, 0.88, 6, stone_dark)
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		_add_box_prism(st, Vector3(cos(a) * 0.92, 13.70, sin(a) * 0.92), Vector3(0.16, 1.72, 0.16), stone_dark)
	_add_cylinder_prism(st, 15.35, 16.55, 1.55, 0.22, 6, stone_dark)
	_add_box_prism(st, Vector3(0.4, 15.95, -0.3), Vector3(0.45, 0.26, 0.45), moss)

	_add_box_prism(st, Vector3(2.25, 4.2, 0.4), Vector3(0.42, 0.72, 0.65), moss)
	_add_box_prism(st, Vector3(-2.15, 7.6, -0.5), Vector3(0.40, 0.62, 0.60), moss.darkened(0.06))
	_add_box_prism(st, Vector3(0.6, 11.4, -2.55), Vector3(0.75, 0.36, 0.42), moss)
	return st.commit()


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


func _build_mossy_gateway_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#62656A")
	var stone_dark := Color.html("#484B50")
	var stone_light := Color.html("#7A7D82")
	var moss_cap := Color.html("#467F38")

	for sx: float in [-3.85, 3.85]:
		_add_box_prism(st, Vector3(sx, -0.5, 0.0), Vector3(1.16, 1.65, 1.18), stone_dark)
		_add_box_prism(st, Vector3(sx, 1.15, 0.0), Vector3(0.88, 6.05, 0.90), stone_main)
		_add_box_prism(st, Vector3(sx, 7.20, 0.0), Vector3(1.10, 0.72, 1.10), stone_light)

	_add_box_prism(st, Vector3(0.0, 7.92, 0.0), Vector3(5.05, 1.18, 1.02), stone_main)
	_add_box_prism(st, Vector3(0.0, 9.10, 0.0), Vector3(1.22, 0.74, 1.16), stone_light)
	_add_box_prism(st, Vector3(-2.6, 9.10, 0.16), Vector3(1.45, 0.34, 0.84), moss_cap)
	_add_box_prism(st, Vector3(2.8, 9.10, -0.18), Vector3(1.50, 0.32, 0.86), moss_cap.darkened(0.06))
	_add_box_prism(st, Vector3(0.0, 9.84, 0.0), Vector3(1.02, 0.28, 0.96), moss_cap)
	_add_box_prism(st, Vector3(5.35, -0.2, 0.95), Vector3(0.80, 1.25, 0.72), stone_dark)
	_add_box_prism(st, Vector3(5.35, 1.05, 0.95), Vector3(0.74, 0.24, 0.66), moss_cap)
	return st.commit()


func _build_fort_wall_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#606368")
	var stone_dark := Color.html("#46494F")
	var stone_light := Color.html("#787B81")
	var moss_cap := Color.html("#457E37")

	_add_box_prism(st, Vector3(0.0, -0.6, 0.0), Vector3(1.38, 5.45, 1.38), stone_dark)
	_add_box_prism(st, Vector3(0.0, 4.85, 0.0), Vector3(1.48, 0.52, 1.48), stone_light)
	_add_box_prism(st, Vector3(0.0, 5.37, 0.0), Vector3(1.02, 0.26, 0.98), moss_cap)

	_add_box_prism(st, Vector3(2.65, -0.6, 0.0), Vector3(1.75, 4.35, 0.96), stone_main)
	_add_box_prism(st, Vector3(2.10, 3.75, 0.0), Vector3(0.68, 0.96, 0.94), stone_light)
	_add_box_prism(st, Vector3(3.65, 3.75, 0.0), Vector3(0.62, 0.62, 0.92), stone_dark)
	_add_box_prism(st, Vector3(2.10, 4.71, 0.0), Vector3(0.62, 0.24, 0.86), moss_cap)
	_add_box_prism(st, Vector3(4.95, -0.6, 0.25), Vector3(0.85, 1.95, 0.82), stone_dark)

	_add_box_prism(st, Vector3(0.0, -0.6, 2.35), Vector3(0.94, 3.90, 1.55), stone_main)
	_add_box_prism(st, Vector3(0.0, 3.30, 1.95), Vector3(0.90, 0.88, 0.62), stone_light)
	_add_box_prism(st, Vector3(0.0, 4.18, 1.95), Vector3(0.84, 0.24, 0.56), moss_cap.darkened(0.05))
	_add_box_prism(st, Vector3(-0.35, -0.6, 4.35), Vector3(0.75, 1.38, 0.72), stone_dark)
	return st.commit()


func _build_ancient_head_monolith_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_dark := Color.html("#4A4D53")
	var stone_mid := Color.html("#6A6E74")
	var stone_hi := Color.html("#82868D")
	var eye_shadow := Color.html("#272B30")
	var moss := Color.html("#468237")

	_add_box_prism(st, Vector3(0.0, -0.4, 0.0), Vector3(1.18, 0.95, 1.12), stone_dark)
	_add_box_prism(st, Vector3(0.0, 0.55, 0.0), Vector3(0.96, 1.25, 0.88), stone_mid)
	_add_box_prism(st, Vector3(0.0, 1.80, 0.04), Vector3(1.04, 2.35, 0.96), stone_mid)
	_add_box_prism(st, Vector3(0.0, 3.65, 0.34), Vector3(1.12, 0.52, 0.82), stone_hi)
	_add_box_prism(st, Vector3(-0.44, 3.05, 0.96), Vector3(0.24, 0.36, 0.14), eye_shadow)
	_add_box_prism(st, Vector3(0.44, 3.05, 0.96), Vector3(0.24, 0.36, 0.14), eye_shadow)
	_add_box_prism(st, Vector3(0.0, 2.38, 1.06), Vector3(0.22, 1.02, 0.28), stone_hi)
	_add_box_prism(st, Vector3(0.0, 1.82, 0.96), Vector3(0.44, 0.14, 0.12), eye_shadow)
	_add_box_prism(st, Vector3(-1.12, 2.25, -0.05), Vector3(0.18, 1.08, 0.42), stone_dark)
	_add_box_prism(st, Vector3(1.12, 2.25, -0.05), Vector3(0.18, 1.08, 0.42), stone_dark)
	_add_box_prism(st, Vector3(0.0, 4.15, 0.0), Vector3(0.92, 0.46, 0.86), stone_dark)
	_add_box_prism(st, Vector3(-0.18, 4.55, 0.18), Vector3(0.86, 0.28, 0.72), moss)
	_add_box_prism(st, Vector3(0.42, 4.15, 0.44), Vector3(0.38, 0.22, 0.42), moss.lightened(0.06))
	return st.commit()


func _build_wood_fence_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_dark := Color.html("#4A311D")
	var wood_mid := Color.html("#6B492D")
	var wood_hi := Color.html("#825B3A")
	var moss := Color.html("#457E37")

	_add_box_prism(st, Vector3(-1.65, -0.1, 0.0), Vector3(0.16, 1.48, 0.16), wood_dark)
	_add_box_prism(st, Vector3(0.0, -0.1, 0.0), Vector3(0.15, 1.38, 0.15), wood_mid)
	_add_box_prism(st, Vector3(1.65, -0.1, 0.0), Vector3(0.16, 1.44, 0.16), wood_dark)
	_add_box_prism(st, Vector3(0.0, 0.96, 0.0), Vector3(1.92, 0.16, 0.10), wood_hi)
	_add_box_prism(st, Vector3(0.0, 0.44, 0.0), Vector3(1.88, 0.16, 0.10), wood_mid)
	_add_box_prism(st, Vector3(-1.65, 1.38, 0.0), Vector3(0.18, 0.12, 0.18), moss)
	return st.commit()


func _build_crates_barrel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crate_dark := Color.html("#5C3D23")
	var crate_mid := Color.html("#855B34")
	var crate_trim := Color.html("#9E7043")
	var iron := Color.html("#3E434A")

	_add_box_prism(st, Vector3(-0.35, 0.0, 0.0), Vector3(0.58, 1.02, 0.58), crate_mid)
	_add_box_prism(st, Vector3(-0.35, 0.90, 0.0), Vector3(0.62, 0.14, 0.62), crate_trim)
	_add_box_prism(st, Vector3(-0.35, 0.0, 0.0), Vector3(0.62, 0.14, 0.62), crate_dark)
	_add_box_prism(st, Vector3(-0.22, 1.02, 0.05), Vector3(0.36, 0.68, 0.36), crate_trim)
	_add_cylinder_prism_at(st, Vector3(0.66, 0.0, 0.24), 0.0, 1.12, 0.40, 0.42, 7, crate_dark)
	_add_cylinder_prism_at(st, Vector3(0.66, 0.0, 0.24), 0.16, 0.26, 0.44, 0.44, 7, iron)
	_add_cylinder_prism_at(st, Vector3(0.66, 0.0, 0.24), 0.82, 0.92, 0.44, 0.44, 7, iron)
	var top_c := Vector3(0.66, 1.12, 0.24)
	for i: int in range(7):
		var a0: float = TAU * float(i) / 7.0
		var a1: float = TAU * float(i + 1) / 7.0
		_add_flat_tri(
			st,
			top_c,
			top_c + Vector3(cos(a1) * 0.42, 0.0, sin(a1) * 0.42),
			top_c + Vector3(cos(a0) * 0.42, 0.0, sin(a0) * 0.42),
			crate_mid
		)
	return st.commit()


func _build_clay_pots_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clay_dark := Color.html("#8B472D")
	var clay_mid := Color.html("#B5633F")
	var clay_hi := Color.html("#CC7B52")
	var inner_dark := Color.html("#3A2016")

	_add_cylinder_prism_at(st, Vector3(-0.22, 0.0, 0.0), 0.0, 0.46, 0.26, 0.42, 7, clay_dark)
	_add_cylinder_prism_at(st, Vector3(-0.22, 0.0, 0.0), 0.46, 0.82, 0.42, 0.24, 7, clay_mid)
	_add_cylinder_prism_at(st, Vector3(-0.22, 0.0, 0.0), 0.82, 0.98, 0.24, 0.30, 7, clay_hi)
	var c1 := Vector3(-0.22, 0.96, 0.0)
	for i: int in range(7):
		var a0: float = TAU * float(i) / 7.0
		var a1: float = TAU * float(i + 1) / 7.0
		_add_flat_tri(st, c1, c1 + Vector3(cos(a1) * 0.26, 0.0, sin(a1) * 0.26), c1 + Vector3(cos(a0) * 0.26, 0.0, sin(a0) * 0.26), inner_dark)

	_add_cylinder_prism_at(st, Vector3(0.42, 0.0, 0.18), 0.0, 0.32, 0.22, 0.34, 6, clay_dark)
	_add_cylinder_prism_at(st, Vector3(0.42, 0.0, 0.18), 0.32, 0.56, 0.34, 0.22, 6, clay_mid)
	_add_cylinder_prism_at(st, Vector3(0.42, 0.0, 0.18), 0.56, 0.68, 0.22, 0.26, 6, clay_hi)
	return st.commit()


func _build_red_mushroom_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stem_col := Color.html("#E8DEC6")
	var stem_shadow := Color.html("#C2B496")
	var cap_red := Color.html("#CC2E2B")
	var cap_hi := Color.html("#E64A3E")
	var spot_cream := Color.html("#F7F0DC")

	_add_oriented_cylinder(st, Vector3(0.0, 0.0, 0.0), Vector3(0.08, 0.62, 0.04), 0.28, 0.22, 6, stem_shadow)
	_add_oriented_cylinder(st, Vector3(0.08, 0.58, 0.04), Vector3(0.0, 1.15, 0.0), 0.22, 0.20, 6, stem_col)

	var sides: int = 8
	var r_rim: float = 0.92
	var r_top: float = 0.50
	var y_rim: float = 1.05
	var y_top: float = 1.48
	var apex := Vector3(0.0, 1.66, 0.0)
	var under_c := Vector3(0.0, 1.06, 0.0)
	var rim_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		rim_pts.append(Vector3(cos(a) * r_rim, y_rim, sin(a) * r_rim))
		top_pts.append(Vector3(cos(a) * r_top, y_top, sin(a) * r_top))
	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var c_side: Color = cap_red if (i % 2 == 0) else cap_hi
		_add_flat_quad(st, top_pts[i], rim_pts[i], rim_pts[ni], top_pts[ni], c_side, false)
		_add_flat_tri(st, apex, top_pts[i], top_pts[ni], cap_hi)
		_add_flat_tri(st, under_c, rim_pts[ni], rim_pts[i], stem_shadow)

	_add_box_prism(st, Vector3(0.38, 1.40, 0.30), Vector3(0.18, 0.12, 0.18), spot_cream)
	_add_box_prism(st, Vector3(-0.42, 1.36, 0.22), Vector3(0.16, 0.11, 0.16), spot_cream)
	_add_box_prism(st, Vector3(0.08, 1.38, -0.46), Vector3(0.17, 0.11, 0.17), spot_cream)
	_add_box_prism(st, Vector3(-0.18, 1.56, -0.08), Vector3(0.14, 0.10, 0.14), spot_cream)
	return st.commit()


func _build_round_canopy_tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_dark := Color.html("#4A2E1B")
	var bark_mid := Color.html("#6A4529")
	var bark_hi := Color.html("#7A5233")

	var p0 := Vector3(0.0, 0.0, 0.0)
	var p1 := Vector3(0.18, 2.40, 0.08)
	var p2 := Vector3(-0.20, 5.20, -0.10)
	var p3 := Vector3(0.12, 7.80, 0.06)
	_add_oriented_cylinder(st, p0, p1, 0.46, 0.35, 6, bark_dark)
	_add_oriented_cylinder(st, p1 - Vector3(0.0, 0.12, 0.0), p2, 0.35, 0.26, 6, bark_mid)
	_add_oriented_cylinder(st, p2 - Vector3(0.0, 0.12, 0.0), p3, 0.26, 0.19, 6, bark_hi)

	_add_oriented_cylinder(st, Vector3(-0.06, 5.15, -0.04), Vector3(1.36, 6.72, 0.48), 0.17, 0.11, 5, bark_mid)
	_add_oriented_cylinder(st, Vector3(-0.15, 5.55, -0.08), Vector3(-1.26, 6.95, -0.42), 0.16, 0.10, 5, bark_mid)

	_add_blocky_canopy_lobe(st, Vector3(0.12, 8.95, 0.08), Vector3(1.98, 1.48, 1.90), Color.html("#2D6630"), Color.html("#589A48"))
	_add_blocky_canopy_lobe(st, Vector3(1.56, 7.18, 0.58), Vector3(1.25, 1.00, 1.20), Color.html("#27582A"), Color.html("#4F8B41"))
	_add_blocky_canopy_lobe(st, Vector3(-1.44, 7.34, -0.48), Vector3(1.18, 0.96, 1.14), Color.html("#347034"), Color.html("#60A24E"))
	return st.commit()


func _add_oriented_cylinder(
	st: SurfaceTool,
	p_start: Vector3,
	p_end: Vector3,
	r_start: float,
	r_end: float,
	sides: int,
	color: Color
) -> void:
	var axis: Vector3 = p_end - p_start
	if axis.length_squared() < 1e-6:
		return
	var dir: Vector3 = axis.normalized()
	var up_ref: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var tangent: Vector3 = dir.cross(up_ref).normalized()
	var bitangent: Vector3 = dir.cross(tangent).normalized()

	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0: Vector3 = tangent * cos(a0) + bitangent * sin(a0)
		var d1: Vector3 = tangent * cos(a1) + bitangent * sin(a1)
		_add_flat_quad(
			st,
			p_end + d0 * r_end,
			p_start + d0 * r_start,
			p_start + d1 * r_start,
			p_end + d1 * r_end,
			color,
			false
		)


func _add_blocky_canopy_lobe(
	st: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	col_dark: Color,
	col_bright: Color
) -> void:
	var sides: int = 7
	var r_bot: float = 0.62
	var r_mid: float = 1.0
	var r_top: float = 0.58
	var y_bot: float = -radii.y * 0.62
	var y_mid: float = -radii.y * 0.06
	var y_top: float = radii.y * 0.64
	var apex: Vector3 = center + Vector3(0.0, radii.y, 0.0)
	var bot_center: Vector3 = center + Vector3(0.0, -radii.y * 0.72, 0.0)

	var bot_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides) + 0.18
		var jitter: float = 0.92 + 0.14 * sin(float(i) * 2.7 + center.x)
		var ca: float = cos(a) * jitter
		var sa: float = sin(a) * jitter
		bot_pts.append(center + Vector3(ca * radii.x * r_bot, y_bot, sa * radii.z * r_bot))
		mid_pts.append(center + Vector3(ca * radii.x * r_mid, y_mid, sa * radii.z * r_mid))
		top_pts.append(center + Vector3(ca * radii.x * r_top, y_top, sa * radii.z * r_top))

	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var dither_t: float = 0.5 + 0.5 * sin(float(i) * 2.1 + center.y)
		var side_col: Color = col_dark.lerp(col_bright, 0.25 + dither_t * 0.45)
		var up_col: Color = col_dark.lerp(col_bright, 0.55 + dither_t * 0.45)
		var cap_col: Color = col_dark.darkened(0.18)

		_add_flat_quad(st, mid_pts[i], bot_pts[i], bot_pts[ni], mid_pts[ni], col_dark.lerp(side_col, 0.45), false)
		_add_flat_quad(st, top_pts[i], mid_pts[i], mid_pts[ni], top_pts[ni], side_col, false)
		_add_flat_tri(st, apex, top_pts[i], top_pts[ni], up_col)
		_add_flat_tri(st, bot_center, bot_pts[ni], bot_pts[i], cap_col)


func _build_fallen_log_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_dark := Color.html("#4A2F1C")
	var bark_mid := Color.html("#684428")
	var wood_end := Color.html("#A68259")
	var moss := Color.html("#488839")

	var sides: int = 6
	var half_len: float = 2.40
	var r0: float = 0.50
	var r1: float = 0.42
	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		left_pts.append(Vector3(-half_len, sin(a) * r0, cos(a) * r0))
		right_pts.append(Vector3(half_len, sin(a) * r1, cos(a) * r1))

	var left_c := Vector3(-half_len, 0.0, 0.0)
	var right_c := Vector3(half_len, 0.0, 0.0)
	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var col: Color = bark_mid if (i % 2 == 0) else bark_dark
		_add_flat_quad(st, right_pts[i], left_pts[i], left_pts[ni], right_pts[ni], col, false)
		_add_flat_tri(st, left_c, left_pts[i], left_pts[ni], wood_end)
		_add_flat_tri(st, right_c, right_pts[ni], right_pts[i], wood_end.darkened(0.08))

	_add_box_prism(st, Vector3(-0.78, 0.36, 0.05), Vector3(0.66, 0.14, 0.32), moss)
	_add_box_prism(st, Vector3(0.95, 0.32, -0.06), Vector3(0.52, 0.12, 0.28), moss.lightened(0.08))
	return st.commit()


func _build_bush_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blocky_canopy_lobe(st, Vector3(0.0, 0.56, 0.0), Vector3(0.90, 0.66, 0.88), Color(0.58, 0.68, 0.56), Color(1.0, 1.0, 0.96))
	_add_blocky_canopy_lobe(st, Vector3(0.56, 0.38, 0.26), Vector3(0.56, 0.44, 0.54), Color(0.52, 0.62, 0.50), Color(0.92, 0.96, 0.88))
	_add_blocky_canopy_lobe(st, Vector3(-0.50, 0.42, -0.24), Vector3(0.60, 0.46, 0.56), Color(0.54, 0.64, 0.52), Color(0.96, 1.0, 0.92))
	return st.commit()


func _build_rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sides: int = 7
	var base_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	var top_center := Vector3(0.18, 3.60, -0.12)

	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		var r_base: float = 2.00 + 0.40 * sin(float(i) * 2.3 + 0.6)
		var r_mid: float = 1.80 + 0.34 * cos(float(i) * 1.9 - 0.4)
		var r_top: float = 1.02 + 0.26 * sin(float(i) * 2.9 + 0.8)
		var h_mid: float = 1.55 + 0.42 * sin(float(i) * 3.1 + 1.2)
		var h_top: float = 2.82 + 0.44 * cos(float(i) * 2.4 - 0.5)
		base_pts.append(Vector3(cos(a) * r_base, 0.0, sin(a) * r_base))
		mid_pts.append(Vector3(cos(a + 0.08) * r_mid, h_mid, sin(a + 0.08) * r_mid))
		top_pts.append(Vector3(cos(a + 0.20) * r_top, h_top, sin(a + 0.20) * r_top))

	var base_col := Color.html("#4C5057")
	var mid_col := Color.html("#6A6F76")
	var top_col := Color.html("#777C82").lerp(Color.html("#49823A"), 0.40)

	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var shade_lo: Color = base_col.lerp(mid_col, fposmod(float(i) * 0.37, 0.7))
		var shade_hi: Color = mid_col.lerp(Color.html("#828890"), fposmod(float(i) * 0.53, 0.8))
		_add_flat_quad(st, mid_pts[i], base_pts[i], base_pts[ni], mid_pts[ni], shade_lo, false)
		_add_flat_quad(st, top_pts[i], mid_pts[i], mid_pts[ni], top_pts[ni], shade_hi, false)
		_add_flat_tri(st, top_center, top_pts[i], top_pts[ni], top_col)

	return st.commit()


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_base := Color(0.68, 0.68, 0.68)
	var col_tip := Color(1.0, 1.0, 1.0)
	for b: int in range(3):
		var a: float = (float(b) / 3.0) * TAU + 0.25
		var dir_x: float = cos(a)
		var dir_z: float = sin(a)
		var side_x: float = -dir_z * 0.15
		var side_z: float = dir_x * 0.15
		var height: float = 0.58 + float(b % 2) * 0.14
		var lean: float = 0.18

		var p0 := Vector3(side_x, 0.0, side_z)
		var p1 := Vector3(-side_x, 0.0, -side_z)
		var tip := Vector3(dir_x * lean, height, dir_z * lean)
		var n: Vector3 = (p1 - p0).cross(tip - p0).normalized()

		st.set_normal(n)
		st.set_color(col_base)
		st.add_vertex(p0)

		st.set_normal(n)
		st.set_color(col_base)
		st.add_vertex(p1)

		st.set_normal(n)
		st.set_color(col_tip)
		st.add_vertex(tip)

	return st.commit()


func _add_box_prism(st: SurfaceTool, base_center: Vector3, half_ext_h: Vector3, color: Color) -> void:
	var hx: float = half_ext_h.x
	var h: float = half_ext_h.y
	var hz: float = half_ext_h.z
	var b00: Vector3 = base_center + Vector3(-hx, 0.0, -hz)
	var b10: Vector3 = base_center + Vector3(hx, 0.0, -hz)
	var b11: Vector3 = base_center + Vector3(hx, 0.0, hz)
	var b01: Vector3 = base_center + Vector3(-hx, 0.0, hz)
	var t00: Vector3 = base_center + Vector3(-hx, h, -hz)
	var t10: Vector3 = base_center + Vector3(hx, h, -hz)
	var t11: Vector3 = base_center + Vector3(hx, h, hz)
	var t01: Vector3 = base_center + Vector3(-hx, h, hz)

	_add_flat_quad(st, t01, t11, b11, b01, color, false) # +Z
	_add_flat_quad(st, t10, t00, b00, b10, color, false) # -Z
	_add_flat_quad(st, t11, t10, b10, b11, color.darkened(0.08), false) # +X
	_add_flat_quad(st, t00, t01, b01, b00, color.darkened(0.08), false) # -X
	_add_flat_quad(st, t00, t10, t11, t01, color.lightened(0.10), false) # +Y


func _add_cylinder_prism(
	st: SurfaceTool,
	y_bottom: float,
	y_top: float,
	r_bottom: float,
	r_top: float,
	sides: int,
	color: Color
) -> void:
	_add_cylinder_prism_at(st, Vector3.ZERO, y_bottom, y_top, r_bottom, r_top, sides, color)


func _add_cylinder_prism_at(
	st: SurfaceTool,
	offset: Vector3,
	y_bottom: float,
	y_top: float,
	r_bottom: float,
	r_top: float,
	sides: int,
	color: Color
) -> void:
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var b0 := offset + Vector3(cos(a0) * r_bottom, y_bottom, sin(a0) * r_bottom)
		var b1 := offset + Vector3(cos(a1) * r_bottom, y_bottom, sin(a1) * r_bottom)
		var t0 := offset + Vector3(cos(a0) * r_top, y_top, sin(a0) * r_top)
		var t1 := offset + Vector3(cos(a1) * r_top, y_top, sin(a1) * r_top)
		_add_flat_quad(st, t0, b0, b1, t1, color, false)


func _add_flat_quad(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	color: Color,
	flip: bool
) -> void:
	if flip:
		_add_flat_tri(st, a, c, b, color)
		_add_flat_tri(st, a, d, c, color)
	else:
		_add_flat_tri(st, a, b, c, color)
		_add_flat_tri(st, a, c, d, color)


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
	# 3) Static obstacle colliders for watchtowers, twin gateway pillars, fort walls, monoliths, tree trunks, boulders & logs.
	_obstacle_collider = StaticBody3D.new()
	_obstacle_collider.name = "ObstacleColliders"
	_obstacle_collider.collision_layer = ObjectiveConfig.OBSTACLE_COLLISION_LAYER_BIT
	_obstacle_collider.collision_mask = 0
	for i: int in range(_obstacle_records.size()):
		var rec: Dictionary = _obstacle_records[i]
		var pos2: Vector2 = rec["pos"]
		var base_y: float = float(rec["y"])
		var r: float = float(rec["radius"])
		var h: float = float(rec["height"])
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = h
		var ocs := CollisionShape3D.new()
		ocs.shape = cyl
		ocs.position = Vector3(pos2.x, base_y + h * 0.5, pos2.y)
		_obstacle_collider.add_child(ocs)
	add_child(_obstacle_collider)
