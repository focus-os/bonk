class_name ArenaBuilder
extends Node3D

const TREE_COUNT: int = 34
const ROCK_COUNT: int = 32
const LOG_COUNT: int = 14
const LANDMARK_MIN_COUNT: int = 2
const LANDMARK_MAX_COUNT: int = 3
const GRASS_TUFT_COUNT: int = 110
const SPAWN_CLEARING_RADIUS: float = 11.5
const LIP_OUTWARD_OFFSET: float = 0.04
const LIP_MAX_DEPTH: float = 0.85
const PERIMETER_WALL_THICKNESS: float = 4.0
const PERIMETER_WALL_TOP_PAD: float = 32.0

const TREE_DITHER_SHADER_PATH: String = "res://scripts/shaders/tree_dither.gdshader"

var _grass_mat: StandardMaterial3D
var _cliff_mat: StandardMaterial3D
var _lip_mat: StandardMaterial3D
var _tree_mat: ShaderMaterial
var _terrain_mesh: ArrayMesh
var _ground_collider: StaticBody3D
var _obstacle_collider: StaticBody3D
var _tree_positions: Array[Vector2] = []
var _obstacle_records: Array[Dictionary] = []
var _tile_collider_count: int = 0
var _prop_counts: Dictionary = {}


func _ready() -> void:
	TerrainMath.ensure_initialized()
	_build_environment()
	_build_terrain()
	_build_props()
	_build_landmarks()
	_build_grass_tufts()
	_build_terrain_colliders()


func rebuild_for_seed(new_seed: int) -> void:
	TerrainMath.regenerate(new_seed)
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_tree_positions.clear()
	_obstacle_records.clear()
	_tile_collider_count = 0
	_prop_counts.clear()
	_terrain_mesh = null
	_ground_collider = null
	_obstacle_collider = null
	_build_environment()
	_build_terrain()
	_build_props()
	_build_landmarks()
	_build_grass_tufts()
	_build_terrain_colliders()


func get_terrain_material() -> StandardMaterial3D:
	return _grass_mat


func get_grass_material() -> StandardMaterial3D:
	return _grass_mat


func get_cliff_material() -> StandardMaterial3D:
	return _cliff_mat


func get_lip_material() -> StandardMaterial3D:
	return _lip_mat


func get_tree_material() -> ShaderMaterial:
	return _tree_mat


func set_player_chest_position(pos: Vector3) -> void:
	if _tree_mat != null:
		_tree_mat.set_shader_parameter("player_pos", pos)


func get_terrain_mesh() -> ArrayMesh:
	return _terrain_mesh


func get_ground_collider() -> StaticBody3D:
	return _ground_collider


func get_obstacle_collider() -> StaticBody3D:
	return _obstacle_collider


func get_tree_positions() -> Array[Vector2]:
	return _tree_positions


func get_tile_collider_count() -> int:
	return _tile_collider_count


func get_prop_counts() -> Dictionary:
	return _prop_counts.duplicate()


func get_playable_radius() -> float:
	return TerrainMath.ARENA_RADIUS - 8.5


func get_playable_bounds() -> Rect2:
	var r: float = get_playable_radius()
	return Rect2(Vector2(-r, -r), Vector2(r * 2.0, r * 2.0))


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color.html("#3B84BC")
	sky_mat.sky_horizon_color = Color.html("#9FC7CF")
	sky_mat.sky_curve = 0.14
	sky_mat.ground_horizon_color = Color.html("#8CB5BD")
	sky_mat.ground_bottom_color = Color.html("#729AA3")
	sky_mat.ground_curve = 0.25
	sky_mat.sun_angle_max = 32.0
	sky_mat.sun_curve = 0.16

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color.html("#90B6BF")
	env.fog_depth_begin = 58.0
	env.fog_depth_end = 155.0
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = false
	sun.light_color = Color.html("#FFF5E2")
	sun.light_energy = 1.12
	sun.rotation_degrees = Vector3(-44.0, -34.0, 0.0)
	add_child(sun)


func _corner_top_ao(gx: int, gz: int, corner_du: int, corner_dv: int, h: float) -> float:
	# Subtle corner AO where flat/ramp decks touch taller neighboring cliff faces.
	var taller: int = 0
	var dx_sign: int = 1 if corner_du == 1 else -1
	var dz_sign: int = 1 if corner_dv == 1 else -1
	var checks: Array[Vector2i] = [
		Vector2i(gx + dx_sign, gz),
		Vector2i(gx, gz + dz_sign),
		Vector2i(gx + dx_sign, gz + dz_sign),
	]
	for ch: Vector2i in checks:
		if ch.x < 0 or ch.x >= TerrainMath.GRID_SIZE or ch.y < 0 or ch.y >= TerrainMath.GRID_SIZE:
			continue
		var nu: float = 0.0 if ch.x > gx else (1.0 if ch.x < gx else float(corner_du))
		var nv: float = 0.0 if ch.y > gz else (1.0 if ch.y < gz else float(corner_dv))
		var nh: float = TerrainMath.get_tile_corner_height(ch.x, ch.y, nu, nv)
		if nh > h + 0.15:
			taller += 1
	return 1.0 - minf(float(taller) * 0.11, 0.24)


func _build_terrain() -> void:
	var st_top := SurfaceTool.new()
	st_top.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_wall := SurfaceTool.new()
	st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_lip := SurfaceTool.new()
	st_lip.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var sh: float = TerrainMath.STEP_HEIGHT
	var skirt_y: float = TerrainMath.get_skirt_y()
	var uv_tile_top: float = 2.0

	var ramp_tint := Color(1.12, 1.06, 0.84)
	var wall_top_tint := Color(1.0, 0.96, 0.90)
	var wall_bot_tint := Color(0.58, 0.50, 0.44)

	for gz: int in range(gs):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(gs):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var tier: int = TerrainMath.get_tile_tier(gx, gz)
			var rdir: int = TerrainMath.get_ramp_dir(gx, gz)

			# Exact 4-corner heights matching TerrainMath.get_tile_corners().
			var c_h: Vector4 = TerrainMath.get_tile_corners(gx, gz)
			var h_nw: float = c_h.x
			var h_ne: float = c_h.y
			var h_sw: float = c_h.z
			var h_se: float = c_h.w

			var p_nw := Vector3(x0, h_nw, z0)
			var p_ne := Vector3(x1, h_ne, z0)
			var p_se := Vector3(x1, h_se, z1)
			var p_sw := Vector3(x0, h_sw, z1)

			var tier_val: float = lerpf(0.90, 1.08, float(tier) / float(TerrainMath.MAX_TIER))
			var base_tint := Color(tier_val, tier_val, tier_val, 1.0)
			if rdir != TerrainMath.RAMP_FLAT:
				base_tint = Color(
					clampf(tier_val * ramp_tint.r, 0.0, 1.25),
					clampf(tier_val * ramp_tint.g, 0.0, 1.25),
					clampf(tier_val * ramp_tint.b, 0.0, 1.25),
					1.0
				)

			var col_nw: Color = base_tint * _corner_top_ao(gx, gz, 0, 0, h_nw)
			var col_ne: Color = base_tint * _corner_top_ao(gx, gz, 1, 0, h_ne)
			var col_se: Color = base_tint * _corner_top_ao(gx, gz, 1, 1, h_se)
			var col_sw: Color = base_tint * _corner_top_ao(gx, gz, 0, 1, h_sw)
			col_nw.a = 1.0
			col_ne.a = 1.0
			col_se.a = 1.0
			col_sw.a = 1.0

			# Surface 0: grass top / slideable ramp deck (outward +Y CW winding).
			_add_uv_quad(
				st_top,
				p_nw, p_ne, p_se, p_sw,
				Vector2(0.0, 0.0), Vector2(uv_tile_top, 0.0), Vector2(uv_tile_top, uv_tile_top), Vector2(0.0, uv_tile_top),
				col_nw, col_ne, col_se, col_sw
			)

			# Surface 1 (cliff walls & ramp side wedges) + Surface 2 (hanging grass overhang lips).
			# +X edge (East neighbor gx+1, gz)
			var e_n_se: float = TerrainMath.get_tile_corners(gx + 1, gz).z if gx + 1 < gs else skirt_y
			var e_n_ne: float = TerrainMath.get_tile_corners(gx + 1, gz).x if gx + 1 < gs else skirt_y
			_emit_wall_and_lip(
				st_wall, st_lip,
				x1, z1, h_se, e_n_se,
				x1, z0, h_ne, e_n_ne,
				Vector3.RIGHT,
				wall_top_tint, wall_bot_tint, sh
			)

			# -X edge (West neighbor gx-1, gz)
			var w_n_nw: float = TerrainMath.get_tile_corners(gx - 1, gz).y if gx - 1 >= 0 else skirt_y
			var w_n_sw: float = TerrainMath.get_tile_corners(gx - 1, gz).w if gx - 1 >= 0 else skirt_y
			_emit_wall_and_lip(
				st_wall, st_lip,
				x0, z0, h_nw, w_n_nw,
				x0, z1, h_sw, w_n_sw,
				Vector3.LEFT,
				wall_top_tint, wall_bot_tint, sh
			)

			# +Z edge (South neighbor gx, gz+1)
			var s_n_sw: float = TerrainMath.get_tile_corners(gx, gz + 1).x if gz + 1 < gs else skirt_y
			var s_n_se: float = TerrainMath.get_tile_corners(gx, gz + 1).y if gz + 1 < gs else skirt_y
			_emit_wall_and_lip(
				st_wall, st_lip,
				x0, z1, h_sw, s_n_sw,
				x1, z1, h_se, s_n_se,
				Vector3.BACK,
				wall_top_tint, wall_bot_tint, sh
			)

			# -Z edge (North neighbor gx, gz-1)
			var n_n_ne: float = TerrainMath.get_tile_corners(gx, gz - 1).w if gz - 1 >= 0 else skirt_y
			var n_n_nw: float = TerrainMath.get_tile_corners(gx, gz - 1).z if gz - 1 >= 0 else skirt_y
			_emit_wall_and_lip(
				st_wall, st_lip,
				x1, z0, h_ne, n_n_ne,
				x0, z0, h_nw, n_n_nw,
				Vector3.FORWARD,
				wall_top_tint, wall_bot_tint, sh
			)

	st_top.index()
	st_wall.index()
	st_lip.index()

	# 1 single batched ArrayMesh with 3 clean surfaces (3 draw calls for entire terrain).
	_terrain_mesh = st_top.commit()
	st_wall.commit(_terrain_mesh)
	st_lip.commit(_terrain_mesh)

	_grass_mat = StandardMaterial3D.new()
	_grass_mat.albedo_texture = RetroTextures.get_grass_texture()
	_grass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_grass_mat.vertex_color_use_as_albedo = true
	_grass_mat.roughness = 1.0
	_grass_mat.metallic = 0.0
	_grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_cliff_mat = StandardMaterial3D.new()
	_cliff_mat.albedo_texture = RetroTextures.get_cliff_texture()
	_cliff_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_cliff_mat.vertex_color_use_as_albedo = true
	_cliff_mat.roughness = 1.0
	_cliff_mat.metallic = 0.0
	_cliff_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_lip_mat = StandardMaterial3D.new()
	_lip_mat.albedo_texture = RetroTextures.get_grass_lip_texture()
	_lip_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_lip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_lip_mat.alpha_scissor_threshold = 0.5
	_lip_mat.vertex_color_use_as_albedo = true
	_lip_mat.roughness = 1.0
	_lip_mat.metallic = 0.0
	_lip_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_lip_mat.cull_mode = BaseMaterial3D.CULL_BACK

	_terrain_mesh.surface_set_material(0, _grass_mat)
	_terrain_mesh.surface_set_material(1, _cliff_mat)
	_terrain_mesh.surface_set_material(2, _lip_mat)

	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = _terrain_mesh
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func _emit_wall_and_lip(
	st_wall: SurfaceTool,
	st_lip: SurfaceTool,
	x0: float, z0: float, h0: float, nh0: float,
	x1: float, z1: float, h1: float, nh1: float,
	normal: Vector3,
	top_tint: Color,
	bot_tint: Color,
	step_h: float
) -> void:
	var d0: float = h0 - nh0
	var d1: float = h1 - nh1
	if d0 <= 0.005 and d1 <= 0.005:
		return

	# Handle general edge crossings (e.g. opposing ramps) cleanly with zero gaps or z-fighting.
	var sx0: float = x0
	var sz0: float = z0
	var sh0: float = h0
	var snh0: float = nh0
	var u0: float = 0.0
	var sx1: float = x1
	var sz1: float = z1
	var sh1: float = h1
	var snh1: float = nh1
	var u1: float = 2.0

	if d0 > 0.005 and d1 < -0.005:
		var t: float = clampf(d0 / (d0 - d1), 0.0, 1.0)
		sx1 = lerpf(x0, x1, t)
		sz1 = lerpf(z0, z1, t)
		sh1 = lerpf(h0, h1, t)
		snh1 = sh1
		u1 = 2.0 * t
		d1 = 0.0
	elif d0 < -0.005 and d1 > 0.005:
		var t: float = clampf(-d0 / (d1 - d0), 0.0, 1.0)
		sx0 = lerpf(x0, x1, t)
		sz0 = lerpf(z0, z1, t)
		sh0 = lerpf(h0, h1, t)
		snh0 = sh0
		u0 = 2.0 * t
		d0 = 0.0

	var face_shade: float = 1.0 if absf(normal.z) > 0.5 else 0.87
	var tc := Color(top_tint.r * face_shade, top_tint.g * face_shade, top_tint.b * face_shade, 1.0)
	var bc := Color(bot_tint.r * face_shade, bot_tint.g * face_shade, bot_tint.b * face_shade, 1.0)

	var a := Vector3(sx0, sh0, sz0)
	var b := Vector3(sx1, sh1, sz1)
	var c := Vector3(sx1, snh1, sz1)
	var d := Vector3(sx0, snh0, sz0)

	var uv_a := Vector2(u0, -sh0 / step_h)
	var uv_b := Vector2(u1, -sh1 / step_h)
	var uv_c := Vector2(u1, -snh1 / step_h)
	var uv_d := Vector2(u0, -snh0 / step_h)

	if d0 > 0.005 and d1 > 0.005:
		_add_wall_tri(st_wall, a, b, c, normal, uv_a, uv_b, uv_c, tc, tc, bc)
		_add_wall_tri(st_wall, a, c, d, normal, uv_a, uv_c, uv_d, tc, bc, bc)
	elif d0 > 0.005:
		_add_wall_tri(st_wall, a, b, d, normal, uv_a, uv_b, uv_d, tc, tc, bc)
	else:
		_add_wall_tri(st_wall, a, b, c, normal, uv_a, uv_b, uv_c, tc, tc, bc)

	# Surface 2: hanging pixel-art grass rim lip slightly offset outward along cliff normal.
	if d0 > 0.10 or d1 > 0.10:
		var lip_d0: float = minf(maxf(d0, 0.0), LIP_MAX_DEPTH)
		var lip_d1: float = minf(maxf(d1, 0.0), LIP_MAX_DEPTH)
		var off: Vector3 = normal * LIP_OUTWARD_OFFSET
		var la := a + off + Vector3(0.0, 0.02, 0.0)
		var lb := b + off + Vector3(0.0, 0.02, 0.0)
		var lc := b + off - Vector3(0.0, lip_d1, 0.0)
		var ld := a + off - Vector3(0.0, lip_d0, 0.0)
		var lip_col := Color(face_shade, face_shade, face_shade, 1.0)
		var luv_a := Vector2(u0, 0.0)
		var luv_b := Vector2(u1, 0.0)
		var luv_c := Vector2(u1, clampf(lip_d1 / LIP_MAX_DEPTH, 0.0, 1.0))
		var luv_d := Vector2(u0, clampf(lip_d0 / LIP_MAX_DEPTH, 0.0, 1.0))
		if lip_d0 > 0.01 and lip_d1 > 0.01:
			_add_wall_tri(st_lip, la, lb, lc, normal, luv_a, luv_b, luv_c, lip_col, lip_col, lip_col)
			_add_wall_tri(st_lip, la, lc, ld, normal, luv_a, luv_c, luv_d, lip_col, lip_col, lip_col)
		elif lip_d0 > 0.01:
			_add_wall_tri(st_lip, la, lb, ld, normal, luv_a, luv_b, luv_d, lip_col, lip_col, lip_col)
		elif lip_d1 > 0.01:
			_add_wall_tri(st_lip, la, lb, lc, normal, luv_a, luv_b, luv_c, lip_col, lip_col, lip_col)


func _add_wall_tri(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	normal: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2,
	col_a: Color, col_b: Color, col_c: Color
) -> void:
	st.set_normal(normal)
	st.set_uv(uv_a)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_uv(uv_b)
	st.set_color(col_b)
	st.add_vertex(b)

	st.set_normal(normal)
	st.set_uv(uv_c)
	st.set_color(col_c)
	st.add_vertex(c)


func _add_uv_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2,
	col_a: Color, col_b: Color, col_c: Color, col_d: Color
) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()

	st.set_normal(normal)
	st.set_uv(uv_a)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_uv(uv_b)
	st.set_color(col_b)
	st.add_vertex(b)

	st.set_normal(normal)
	st.set_uv(uv_c)
	st.set_color(col_c)
	st.add_vertex(c)

	st.set_normal(normal)
	st.set_uv(uv_a)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_uv(uv_c)
	st.set_color(col_c)
	st.add_vertex(c)

	st.set_normal(normal)
	st.set_uv(uv_d)
	st.set_color(col_d)
	st.add_vertex(d)


# ==============================================================================
# PS1 Megabonk-Style Props & Landmarks (Batched MultiMesh)
# ==============================================================================

func _collect_prop_tiles(require_clear_ramp_lane: bool = true) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var max_r: float = get_playable_radius() + 2.0
	for gz: int in range(TerrainMath.GRID_SIZE):
		for gx: int in range(TerrainMath.GRID_SIZE):
			if not TerrainMath.is_flat_prop_tile(gx, gz):
				continue
			if require_clear_ramp_lane and TerrainMath.is_near_ramp_lane(gx, gz):
				continue
			var c: Vector2 = TerrainMath.tile_center(gx, gz)
			if c.length() > max_r:
				continue
			tiles.append(Vector2i(gx, gz))
	return tiles


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x51A9F3

	var prop_tiles: Array[Vector2i] = _collect_prop_tiles(true)
	var flat_tiles: Array[Vector2i] = _collect_prop_tiles(false)
	var placed_positions: Array[Vector2] = []
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5
	var max_r: float = TerrainMath.ARENA_RADIUS - 5.5

	# 1) Sparser chunky PS1 round-canopy trees on flat tiles with clear lanes around ramps.
	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []
	var attempts: int = 0
	while tree_transforms.size() < TREE_COUNT and attempts < 4000 and not prop_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = prop_tiles[rng.randi_range(0, prop_tiles.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var pos2 := Vector2(
			c.x + rng.randf_range(-ts_half * 0.52, ts_half * 0.52),
			c.y + rng.randf_range(-ts_half * 0.52, ts_half * 0.52)
		)
		var dist: float = pos2.length()
		if dist < SPAWN_CLEARING_RADIUS + 2.5 or dist > max_r:
			continue
		if _is_too_close(pos2, placed_positions, 8.2):
			continue
		placed_positions.append(pos2)
		_tree_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.88, 1.28)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.15), s))
		tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.12, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 0.95 * s, "height": 5.5 * s})

		var tint: float = rng.randf_range(0.88, 1.08)
		tree_colors.append(Color(tint * rng.randf_range(0.94, 1.04), tint, tint * rng.randf_range(0.90, 1.0)))

	# 2) Chunky mossy boulders.
	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	attempts = 0
	var rock_pool: Array[Vector2i] = prop_tiles if prop_tiles.size() >= 10 else flat_tiles
	while rock_transforms.size() < ROCK_COUNT and attempts < 4000 and not rock_pool.is_empty():
		attempts += 1
		var tile: Vector2i = rock_pool[rng.randi_range(0, rock_pool.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var pos2 := Vector2(
			c.x + rng.randf_range(-ts_half * 0.60, ts_half * 0.60),
			c.y + rng.randf_range(-ts_half * 0.60, ts_half * 0.60)
		)
		var dist: float = pos2.length()
		if dist < SPAWN_CLEARING_RADIUS or dist > max_r:
			continue
		if _is_too_close(pos2, placed_positions, 5.2):
			continue
		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.68, 1.48)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(
			Vector3(s * rng.randf_range(0.88, 1.24), s * rng.randf_range(0.68, 1.04), s * rng.randf_range(0.88, 1.24))
		)
		rock_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.16 * s, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 1.15 * s, "height": 1.8 * s})

		var shade: float = rng.randf_range(0.86, 1.08)
		rock_colors.append(Color(shade * 0.98, shade, shade * 1.02))

	# 3) Weathered mossy fallen logs.
	var log_transforms: Array[Transform3D] = []
	var log_colors: Array[Color] = []
	attempts = 0
	while log_transforms.size() < LOG_COUNT and attempts < 3000 and not prop_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = prop_tiles[rng.randi_range(0, prop_tiles.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var pos2 := Vector2(
			c.x + rng.randf_range(-ts_half * 0.45, ts_half * 0.45),
			c.y + rng.randf_range(-ts_half * 0.45, ts_half * 0.45)
		)
		var dist: float = pos2.length()
		if dist < SPAWN_CLEARING_RADIUS + 2.0 or dist > max_r - 2.0:
			continue
		if _is_too_close(pos2, placed_positions, 6.2):
			continue
		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.85, 1.22)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		log_transforms.append(Transform3D(basis, Vector3(pos2.x, h + 0.24 * s, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 1.35 * s, "height": 1.1 * s})
		var lshade: float = rng.randf_range(0.88, 1.08)
		log_colors.append(Color(lshade, lshade * 0.98, lshade * 0.95))

	var prop_mat := StandardMaterial3D.new()
	prop_mat.vertex_color_use_as_albedo = true
	prop_mat.roughness = 1.0
	prop_mat.metallic = 0.0
	prop_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	# Keep existing camera-to-player Bayer dither shader active on the new PS1 round-canopy trees.
	var tree_shader: Shader = load(TREE_DITHER_SHADER_PATH)
	var tree_mat_override: Material = prop_mat
	if tree_shader != null:
		_tree_mat = ShaderMaterial.new()
		_tree_mat.shader = tree_shader
		_tree_mat.set_shader_parameter("player_pos", Vector3(0.0, 1.18, 0.0))
		_tree_mat.set_shader_parameter("cutout_radius", 1.65)
		_tree_mat.set_shader_parameter("fade_width", 0.65)
		_tree_mat.set_shader_parameter("player_pad", 0.35)
		tree_mat_override = _tree_mat
	else:
		push_error("Failed to load tree dither shader: " + TREE_DITHER_SHADER_PATH)

	_add_multimesh("RoundCanopyTrees", _build_round_canopy_tree_mesh(), tree_mat_override, tree_transforms, tree_colors)
	_add_multimesh("Rocks", _build_rock_mesh(), prop_mat, rock_transforms, rock_colors)
	_add_multimesh("FallenLogs", _build_fallen_log_mesh(), prop_mat, log_transforms, log_colors)

	_prop_counts["trees"] = tree_transforms.size()
	_prop_counts["rocks"] = rock_transforms.size()
	_prop_counts["logs"] = log_transforms.size()


func _build_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x909137

	var target_count: int = rng.randi_range(LANDMARK_MIN_COUNT, LANDMARK_MAX_COUNT)
	var prop_tiles: Array[Vector2i] = _collect_prop_tiles(true)
	var placed: Array[Vector2] = []
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	var attempts: int = 0
	while transforms.size() < target_count and attempts < 2000 and not prop_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = prop_tiles[rng.randi_range(0, prop_tiles.size() - 1)]
		var pos2: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var dist: float = pos2.length()
		if dist < 18.0 or dist > get_playable_radius() - 6.0:
			continue
		if _is_too_close(pos2, placed, 24.0):
			continue
		if _is_too_close(pos2, _tree_positions, 6.0):
			continue
		placed.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var yaw: float = rng.randf_range(0.0, TAU)
		var s: float = rng.randf_range(0.95, 1.18)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.94, 1.12), s))
		transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.15, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 3.4 * s, "height": 6.2 * s})
		var shade: float = rng.randf_range(0.90, 1.06)
		colors.append(Color(shade, shade, shade * 0.98))

	var landmark_mat := StandardMaterial3D.new()
	landmark_mat.vertex_color_use_as_albedo = true
	landmark_mat.roughness = 1.0
	landmark_mat.metallic = 0.0
	landmark_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_add_multimesh("AncientLandmarks", _build_mossy_ruin_arch_mesh(), landmark_mat, transforms, colors)
	_prop_counts["ruins"] = transforms.size()


func _build_grass_tufts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x808135

	var flat_tiles: Array[Vector2i] = _collect_prop_tiles(false)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5
	var max_r_sq: float = (TerrainMath.ARENA_RADIUS - 4.0) * (TerrainMath.ARENA_RADIUS - 4.0)
	var attempts: int = 0
	while transforms.size() < GRASS_TUFT_COUNT and attempts < 3000 and not flat_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var px: float = c.x + rng.randf_range(-ts_half * 0.78, ts_half * 0.78)
		var pz: float = c.y + rng.randf_range(-ts_half * 0.78, ts_half * 0.78)
		if px * px + pz * pz > max_r_sq:
			continue
		var h: float = TerrainMath.get_height(px, pz)
		var s: float = rng.randf_range(0.76, 1.32)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s))
		transforms.append(Transform3D(basis, Vector3(px, h - 0.04, pz)))
		var base_col := Color.html("#366C2D").lerp(Color.html("#5EA342"), rng.randf())
		var shade: float = rng.randf_range(0.88, 1.10)
		colors.append(Color(clampf(base_col.r * shade, 0.0, 1.0), clampf(base_col.g * shade, 0.0, 1.0), clampf(base_col.b * shade, 0.0, 1.0)))

	var grass_mat := StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.roughness = 1.0
	grass_mat.metallic = 0.0
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_add_multimesh("GrassTufts", _build_grass_tuft_mesh(), grass_mat, transforms, colors)
	_prop_counts["tufts"] = transforms.size()


func _add_multimesh(
	node_name: String,
	mesh: ArrayMesh,
	mat: Material,
	transforms: Array[Transform3D],
	colors: Array[Color]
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
	add_child(mmi)
	return mmi


func _is_too_close(candidate: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for p: Vector2 in existing:
		if candidate.distance_squared_to(p) < min_sq:
			return true
	return false


func _build_round_canopy_tree_mesh() -> ArrayMesh:
	# Chunky low-poly PS1 Megabonk tree: thick warm brown trunk + bright blocky leafy crown lobes.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_dark := Color.html("#52341F")
	var bark_mid := Color.html("#6A4529")
	_add_cylinder_prism(st, 0.0, 2.55, 0.42, 0.30, 6, bark_mid)
	_add_cylinder_prism(st, 0.0, 0.55, 0.54, 0.42, 6, bark_dark)

	# Blocky low-poly round crown clusters (multi-tone vibrant PS1 leaf colors).
	_add_blocky_canopy_lobe(st, Vector3(0.0, 3.65, 0.0), Vector3(1.55, 1.32, 1.55), Color.html("#2E7D32"), Color.html("#4CAF50"))
	_add_blocky_canopy_lobe(st, Vector3(0.88, 3.30, 0.46), Vector3(0.95, 0.85, 0.92), Color.html("#266B2B"), Color.html("#459E42"))
	_add_blocky_canopy_lobe(st, Vector3(-0.82, 3.38, -0.40), Vector3(0.98, 0.88, 0.94), Color.html("#28702C"), Color.html("#57B347"))
	_add_blocky_canopy_lobe(st, Vector3(-0.18, 4.55, 0.14), Vector3(1.06, 0.86, 1.04), Color.html("#3E8F36"), Color.html("#6ECB4F"))

	return st.commit()


func _add_blocky_canopy_lobe(
	st: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	col_dark: Color,
	col_bright: Color
) -> void:
	# Chunky 7-sided chamfered low-poly puff crown (flat bottom, broad mid ring, dome top).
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
	var half_len: float = 1.65
	var r0: float = 0.36
	var r1: float = 0.31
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

	# Small blocky moss patches clinging to the top of the fallen log.
	_add_box_prism(st, Vector3(-0.55, 0.28, 0.04), Vector3(0.46, 0.10, 0.22), moss)
	_add_box_prism(st, Vector3(0.68, 0.24, -0.06), Vector3(0.36, 0.09, 0.20), moss.lightened(0.08))
	return st.commit()


func _build_rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sides: int = 7
	var base_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	var top_center := Vector3(0.06, 1.08, -0.04)

	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		var r_base: float = 1.0 + 0.18 * sin(float(i) * 2.3 + 0.6)
		var r_mid: float = 0.72 + 0.14 * cos(float(i) * 1.9 - 0.4)
		var h_mid: float = 0.72 + 0.18 * sin(float(i) * 3.1 + 1.2)
		base_pts.append(Vector3(cos(a) * r_base, 0.0, sin(a) * r_base))
		top_pts.append(Vector3(cos(a + 0.14) * r_mid, h_mid, sin(a + 0.14) * r_mid))

	var base_col := Color.html("#4C5057")
	var mid_col := Color.html("#6A6F76")
	var top_col := Color.html("#777C82").lerp(Color.html("#49823A"), 0.36)

	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var shade_col: Color = base_col.lerp(mid_col, fposmod(float(i) * 0.37, 1.0))
		_add_flat_quad(st, top_pts[i], base_pts[i], base_pts[ni], top_pts[ni], shade_col, false)
		_add_flat_tri(st, top_center, top_pts[i], top_pts[ni], top_col)

	return st.commit()


func _build_mossy_ruin_arch_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#626468")
	var stone_dark := Color.html("#494B4F")
	var stone_light := Color.html("#787A7E")
	var moss_cap := Color.html("#467F38")

	# Twin stepped stone pillars connected by a weathered mossy arch lintel.
	_add_box_prism(st, Vector3(-2.1, 0.0, 0.0), Vector3(0.76, 0.62, 0.76), stone_dark)
	_add_box_prism(st, Vector3(-2.1, 0.62, 0.0), Vector3(0.58, 3.90, 0.58), stone_main)
	_add_box_prism(st, Vector3(-2.1, 4.52, 0.0), Vector3(0.72, 0.44, 0.72), stone_light)

	_add_box_prism(st, Vector3(2.1, 0.0, 0.0), Vector3(0.76, 0.62, 0.76), stone_dark)
	_add_box_prism(st, Vector3(2.1, 0.62, 0.0), Vector3(0.58, 3.90, 0.58), stone_main)
	_add_box_prism(st, Vector3(2.1, 4.52, 0.0), Vector3(0.72, 0.44, 0.72), stone_light)

	# Heavy lintel beam & keystone.
	_add_box_prism(st, Vector3(0.0, 4.96, 0.0), Vector3(2.85, 0.78, 0.66), stone_main)
	_add_box_prism(st, Vector3(0.0, 5.74, 0.0), Vector3(0.72, 0.46, 0.74), stone_light)

	# Moss overhang caps + tumbled broken stone block beside base.
	_add_box_prism(st, Vector3(-1.85, 5.74, 0.16), Vector3(0.88, 0.24, 0.54), moss_cap)
	_add_box_prism(st, Vector3(1.65, 5.74, -0.14), Vector3(0.96, 0.22, 0.56), moss_cap.darkened(0.06))
	_add_box_prism(st, Vector3(0.0, 6.20, 0.0), Vector3(0.62, 0.20, 0.62), moss_cap)
	_add_box_prism(st, Vector3(3.15, 0.0, 0.72), Vector3(0.54, 0.85, 0.48), stone_dark)
	_add_box_prism(st, Vector3(3.15, 0.85, 0.72), Vector3(0.50, 0.18, 0.44), moss_cap)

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
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var b0 := Vector3(cos(a0) * r_bottom, y_bottom, sin(a0) * r_bottom)
		var b1 := Vector3(cos(a1) * r_bottom, y_bottom, sin(a1) * r_bottom)
		var t0 := Vector3(cos(a0) * r_top, y_top, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, y_top, sin(a1) * r_top)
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
# 100% Solid Per-Tile Convex Prism Colliders + Invisible Perimeter Walls
# ==============================================================================

func _build_terrain_colliders() -> void:
	_ground_collider = StaticBody3D.new()
	_ground_collider.name = "TerrainCollider"
	_ground_collider.collision_layer = ObjectiveConfig.GROUND_COLLISION_LAYER_BIT
	_ground_collider.collision_mask = 0

	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var bottom_y: float = TerrainMath.get_skirt_y() # lowest_y - 8.0
	var wall_top_y: float = TerrainMath.get_highest_y() + PERIMETER_WALL_TOP_PAD
	_tile_collider_count = 0

	# 1) One solid full-depth ConvexPolygonShape3D prism per grid cell.
	for gz: int in range(gs):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(gs):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var ch: Vector4 = TerrainMath.get_tile_corners(gx, gz) # (h_nw, h_ne, h_sw, h_se)

			var prism := ConvexPolygonShape3D.new()
			prism.points = PackedVector3Array([
				Vector3(x0, bottom_y, z0),
				Vector3(x1, bottom_y, z0),
				Vector3(x1, bottom_y, z1),
				Vector3(x0, bottom_y, z1),
				Vector3(x0, ch.x, z0),
				Vector3(x1, ch.y, z0),
				Vector3(x1, ch.w, z1),
				Vector3(x0, ch.z, z1),
			])
			var cs := CollisionShape3D.new()
			cs.name = "TilePrism_%d_%d" % [gx, gz]
			cs.shape = prism
			_ground_collider.add_child(cs)
			_tile_collider_count += 1

	# 2) Invisible perimeter walls strictly outside [-HALF_WORLD, +HALF_WORLD] so neither
	# player nor enemies fall off, and downward interior ceiling-guard rays never hit them.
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

	# 3) Static obstacle colliders for trees, boulders, fallen logs, and mossy ruin arches.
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
