class_name ArenaBuilder
extends Node3D

const TREE_COUNT: int = 96
const ROCK_COUNT: int = 76
const LANDMARK_COUNT: int = 26
const SPAWN_CLEARING_RADIUS: float = 13.5
const RING_SEGMENTS: int = 96
const GRASS_TUFT_COUNT: int = 240
const SOLID_TERRAIN_BOTTOM_Y: float = -3.5

const TREE_DITHER_SHADER_PATH: String = "res://scripts/shaders/tree_dither.gdshader"

var _grass_mat: StandardMaterial3D
var _cliff_mat: StandardMaterial3D
var _tree_mat: ShaderMaterial
var _terrain_mesh: ArrayMesh
var _ground_collider: StaticBody3D
var _obstacle_collider: StaticBody3D
var _tree_positions: Array[Vector2] = []
var _obstacle_records: Array[Dictionary] = []


func _ready() -> void:
	TerrainMath.ensure_initialized()
	_build_environment()
	_build_terrain()
	_build_boundary_ring()
	_build_props()
	_build_landmarks()
	_build_grass_tufts()
	_build_objective_colliders()


func get_terrain_material() -> StandardMaterial3D:
	return _grass_mat


func get_grass_material() -> StandardMaterial3D:
	return _grass_mat


func get_cliff_material() -> StandardMaterial3D:
	return _cliff_mat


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


func get_playable_radius() -> float:
	return TerrainMath.ARENA_RADIUS - 8.5


func get_playable_bounds() -> Rect2:
	var r: float = get_playable_radius()
	return Rect2(Vector2(-r, -r), Vector2(r * 2.0, r * 2.0))


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color.html("#3D769E")
	sky_mat.sky_horizon_color = Color.html("#8DAEB2")
	sky_mat.sky_curve = 0.14
	sky_mat.ground_horizon_color = Color.html("#7D9FA4")
	sky_mat.ground_bottom_color = Color.html("#7D9FA4")
	sky_mat.ground_curve = 0.25
	sky_mat.sun_angle_max = 32.0
	sky_mat.sun_curve = 0.16

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.68
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color.html("#7D9FA4")
	env.fog_depth_begin = 55.0
	env.fog_depth_end = 160.0
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = false
	sun.light_color = Color.html("#FFF4E0")
	sun.light_energy = 1.08
	sun.rotation_degrees = Vector3(-42.0, -36.0, 0.0)
	add_child(sun)


func _corner_top_ao(gx: int, gz: int, corner_du: int, corner_dv: int, h: float) -> float:
	# Darken flat/ramp corners touching taller neighboring plateau walls for crisp voxel AO.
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
	return 1.0 - minf(float(taller) * 0.13, 0.28)


func _build_terrain() -> void:
	var st_top := SurfaceTool.new()
	st_top.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_wall := SurfaceTool.new()
	st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var sh: float = TerrainMath.STEP_HEIGHT
	var skirt_y: float = -sh * 1.2

	var ramp_tint := Color(1.16, 1.04, 0.80)
	var wall_top_tint := Color(0.90, 0.98, 0.82)
	var wall_bot_tint := Color(0.56, 0.51, 0.46)

	for gz: int in range(gs):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(gs):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var tier: int = TerrainMath.get_tile_tier(gx, gz)
			var rdir: int = TerrainMath.get_ramp_dir(gx, gz)

			# Exact corner heights matching TerrainMath.get_height().
			var h00: float = TerrainMath.get_tile_corner_height(gx, gz, 0.0, 0.0)
			var h10: float = TerrainMath.get_tile_corner_height(gx, gz, 1.0, 0.0)
			var h11: float = TerrainMath.get_tile_corner_height(gx, gz, 1.0, 1.0)
			var h01: float = TerrainMath.get_tile_corner_height(gx, gz, 0.0, 1.0)

			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p11 := Vector3(x1, h11, z1)
			var p01 := Vector3(x0, h01, z1)

			# Slight vertical value gradient across tiers so high mesas catch light & basins feel deep.
			var tier_val: float = lerpf(0.88, 1.08, float(tier) / float(TerrainMath.MAX_TIER))
			var base_tint := Color(tier_val, tier_val, tier_val, 1.0)
			if rdir != TerrainMath.RAMP_FLAT:
				base_tint = Color(
					clampf(tier_val * ramp_tint.r, 0.0, 1.25),
					clampf(tier_val * ramp_tint.g, 0.0, 1.25),
					clampf(tier_val * ramp_tint.b, 0.0, 1.25),
					1.0
				)

			var c00: Color = base_tint * _corner_top_ao(gx, gz, 0, 0, h00)
			var c10: Color = base_tint * _corner_top_ao(gx, gz, 1, 0, h10)
			var c11: Color = base_tint * _corner_top_ao(gx, gz, 1, 1, h11)
			var c01: Color = base_tint * _corner_top_ao(gx, gz, 0, 1, h01)
			c00.a = 1.0
			c10.a = 1.0
			c11.a = 1.0
			c01.a = 1.0

			# Surface 0: flat plateau top quad or inclined ramp deck quad (outward +Y CW winding).
			_add_uv_quad(
				st_top,
				p00, p10, p11, p01,
				Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
				c00, c10, c11, c01
			)

			# Surface 1: vertical cliff walls & ramp side-cheeks against lower cardinal neighbors.
			# +X edge (neighbor gx+1, gz)
			var nx_pos: float = TerrainMath.get_tile_corner_height(gx + 1, gz, 0.0, 1.0) if gx + 1 < gs else skirt_y
			var nx_neg: float = TerrainMath.get_tile_corner_height(gx + 1, gz, 0.0, 0.0) if gx + 1 < gs else skirt_y
			_emit_wall_segment(
				st_wall,
				x1, z1, h11, nx_pos,
				x1, z0, h10, nx_neg,
				Vector3.RIGHT,
				wall_top_tint, wall_bot_tint, sh
			)

			# -X edge (neighbor gx-1, gz)
			var px_neg: float = TerrainMath.get_tile_corner_height(gx - 1, gz, 1.0, 0.0) if gx - 1 >= 0 else skirt_y
			var px_pos: float = TerrainMath.get_tile_corner_height(gx - 1, gz, 1.0, 1.0) if gx - 1 >= 0 else skirt_y
			_emit_wall_segment(
				st_wall,
				x0, z0, h00, px_neg,
				x0, z1, h01, px_pos,
				Vector3.LEFT,
				wall_top_tint, wall_bot_tint, sh
			)

			# +Z edge (neighbor gx, gz+1)
			var nz_neg: float = TerrainMath.get_tile_corner_height(gx, gz + 1, 0.0, 0.0) if gz + 1 < gs else skirt_y
			var nz_pos: float = TerrainMath.get_tile_corner_height(gx, gz + 1, 1.0, 0.0) if gz + 1 < gs else skirt_y
			_emit_wall_segment(
				st_wall,
				x0, z1, h01, nz_neg,
				x1, z1, h11, nz_pos,
				Vector3.BACK,
				wall_top_tint, wall_bot_tint, sh
			)

			# -Z edge (neighbor gx, gz-1)
			var pz_pos: float = TerrainMath.get_tile_corner_height(gx, gz - 1, 1.0, 1.0) if gz - 1 >= 0 else skirt_y
			var pz_neg: float = TerrainMath.get_tile_corner_height(gx, gz - 1, 0.0, 1.0) if gz - 1 >= 0 else skirt_y
			_emit_wall_segment(
				st_wall,
				x1, z0, h10, pz_pos,
				x0, z0, h00, pz_neg,
				Vector3.FORWARD,
				wall_top_tint, wall_bot_tint, sh
			)

	st_top.index()
	st_wall.index()

	# Build 1 single indexed ArrayMesh with 2 clean surfaces (only 2 draw calls total).
	_terrain_mesh = st_top.commit()
	st_wall.commit(_terrain_mesh)

	_grass_mat = StandardMaterial3D.new()
	_grass_mat.albedo_texture = RetroTextures.get_grass_texture()
	_grass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_grass_mat.vertex_color_use_as_albedo = true
	_grass_mat.roughness = 0.95
	_grass_mat.metallic = 0.0
	_grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_cliff_mat = StandardMaterial3D.new()
	_cliff_mat.albedo_texture = RetroTextures.get_cliff_texture()
	_cliff_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_cliff_mat.vertex_color_use_as_albedo = true
	_cliff_mat.roughness = 0.96
	_cliff_mat.metallic = 0.0
	_cliff_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_terrain_mesh.surface_set_material(0, _grass_mat)
	_terrain_mesh.surface_set_material(1, _cliff_mat)

	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = _terrain_mesh
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func _emit_wall_segment(
	st: SurfaceTool,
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

	# Subtle directional shading baked into cliff faces so 90-degree corners pop effortlessly.
	var face_shade: float = 1.0 if absf(normal.z) > 0.5 else 0.88
	var tc: Color = Color(top_tint.r * face_shade, top_tint.g * face_shade, top_tint.b * face_shade, 1.0)
	var bc: Color = Color(bot_tint.r * face_shade, bot_tint.g * face_shade, bot_tint.b * face_shade, 1.0)

	var v_t0: float = -h0 / step_h
	var v_b0: float = -nh0 / step_h
	var v_t1: float = -h1 / step_h
	var v_b1: float = -nh1 / step_h

	var a := Vector3(x0, h0, z0)
	var b := Vector3(x1, h1, z1)
	var c := Vector3(x1, nh1, z1)
	var d := Vector3(x0, nh0, z0)

	var uv_a := Vector2(0.0, v_t0)
	var uv_b := Vector2(1.0, v_t1)
	var uv_c := Vector2(1.0, v_b1)
	var uv_d := Vector2(0.0, v_b0)

	if d0 > 0.005 and d1 > 0.005:
		_add_wall_tri(st, a, b, c, normal, uv_a, uv_b, uv_c, tc, tc, bc)
		_add_wall_tri(st, a, c, d, normal, uv_a, uv_c, uv_d, tc, bc, bc)
	elif d0 > 0.005:
		# Right-triangle ramp side-cheek high at endpoint 0, meeting neighbor at endpoint 1.
		_add_wall_tri(st, a, b, d, normal, uv_a, uv_b, uv_d, tc, tc, bc)
	else:
		# Right-triangle ramp side-cheek meeting neighbor at endpoint 0, high at endpoint 1.
		_add_wall_tri(st, a, b, c, normal, uv_a, uv_b, uv_c, tc, tc, bc)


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


func _build_boundary_ring() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var inner_r: float = TerrainMath.ARENA_RADIUS - 0.55
	var outer_r: float = TerrainMath.ARENA_RADIUS + 0.55
	var wall_height: float = 1.45
	var band_color := Color(0.18, 0.19, 0.20)
	var cap_color := Color(0.28, 0.30, 0.29)

	for i: int in range(RING_SEGMENTS):
		var a0: float = TAU * float(i) / float(RING_SEGMENTS)
		var a1: float = TAU * float(i + 1) / float(RING_SEGMENTS)

		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)

		var ix0: float = c0 * inner_r
		var iz0: float = s0 * inner_r
		var ox0: float = c0 * outer_r
		var oz0: float = s0 * outer_r

		var ix1: float = c1 * inner_r
		var iz1: float = s1 * inner_r
		var ox1: float = c1 * outer_r
		var oz1: float = s1 * outer_r

		var ih0: float = TerrainMath.get_height(ix0, iz0)
		var oh0: float = TerrainMath.get_height(ox0, oz0)
		var ih1: float = TerrainMath.get_height(ix1, iz1)
		var oh1: float = TerrainMath.get_height(ox1, oz1)

		var ib0 := Vector3(ix0, ih0 - 0.4, iz0)
		var it0 := Vector3(ix0, ih0 + wall_height, iz0)
		var ib1 := Vector3(ix1, ih1 - 0.4, iz1)
		var it1 := Vector3(ix1, ih1 + wall_height, iz1)

		var ob0 := Vector3(ox0, oh0 - 0.4, oz0)
		var ot0 := Vector3(ox0, oh0 + wall_height, oz0)
		var ob1 := Vector3(ox1, oh1 - 0.4, oz1)
		var ot1 := Vector3(ox1, oh1 + wall_height, oz1)

		_add_flat_quad(st, it0, ib0, ib1, it1, band_color, false)
		_add_flat_quad(st, ot0, ob0, ob1, ot1, band_color, true)
		_add_flat_quad(st, ot0, it0, it1, ot1, cap_color, false)

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var ring := MeshInstance3D.new()
	ring.name = "ArenaBoundaryRing"
	ring.mesh = st.commit()
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _collect_flat_prop_tiles() -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for gz: int in range(TerrainMath.GRID_SIZE):
		for gx: int in range(TerrainMath.GRID_SIZE):
			if not TerrainMath.is_flat_prop_tile(gx, gz):
				continue
			var c: Vector2 = TerrainMath.tile_center(gx, gz)
			if c.length() > TerrainMath.ARENA_RADIUS - 6.0:
				continue
			tiles.append(Vector2i(gx, gz))
	return tiles


func _is_flat_prop_pos(x: float, z: float) -> bool:
	var gx: int = TerrainMath.world_to_tile_x(x)
	var gz: int = TerrainMath.world_to_tile_z(z)
	return TerrainMath.is_flat_prop_tile(gx, gz)


func _find_flat_prop_tile_near(seed_pos: Vector2, flat_tiles: Array[Vector2i]) -> Vector2:
	var best_p := Vector2.ZERO
	var best_d2: float = INF
	for t: Vector2i in flat_tiles:
		var c: Vector2 = TerrainMath.tile_center(t.x, t.y)
		if c.length() < SPAWN_CLEARING_RADIUS + 4.0:
			continue
		var d2: float = c.distance_squared_to(seed_pos)
		if d2 < best_d2:
			best_d2 = d2
			best_p = c
	return best_p


func _is_tree_tile_safe(gx: int, gz: int) -> bool:
	if not TerrainMath.is_flat_prop_tile(gx, gz):
		return false
	var t: int = TerrainMath.get_tile_tier(gx, gz)
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var nx: int = gx + dx
			var nz: int = gz + dz
			if nx < 0 or nx >= TerrainMath.GRID_SIZE or nz < 0 or nz >= TerrainMath.GRID_SIZE:
				return false
			if TerrainMath.get_tile_tier(nx, nz) != t:
				return false
			if TerrainMath.get_ramp_dir(nx, nz) != TerrainMath.RAMP_FLAT:
				return false
	return true


func _collect_safe_tree_tiles() -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for gz: int in range(TerrainMath.GRID_SIZE):
		for gx: int in range(TerrainMath.GRID_SIZE):
			if not _is_tree_tile_safe(gx, gz):
				continue
			var c: Vector2 = TerrainMath.tile_center(gx, gz)
			if c.length() > TerrainMath.ARENA_RADIUS - 6.0:
				continue
			tiles.append(Vector2i(gx, gz))
	return tiles


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 421337

	var flat_tiles: Array[Vector2i] = _collect_flat_prop_tiles()
	var tree_tiles: Array[Vector2i] = _collect_safe_tree_tiles()
	var placed_positions: Array[Vector2] = []
	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []

	var attempts: int = 0
	while tree_transforms.size() < TREE_COUNT and attempts < 8000 and not tree_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = tree_tiles[rng.randi_range(0, tree_tiles.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var pos2 := Vector2(
			c.x + rng.randf_range(-1.1, 1.1),
			c.y + rng.randf_range(-1.1, 1.1)
		)
		var dist: float = pos2.length()
		if dist < SPAWN_CLEARING_RADIUS + 4.0 or dist > TerrainMath.ARENA_RADIUS - 6.0:
			continue
		# Keep the initial spawn sightline over the sheer cliff drop-off unobstructed.
		if absf(pos2.x) < 13.0 and pos2.y < 14.0 and pos2.y > -48.0:
			continue
		if not _is_tree_tile_safe(TerrainMath.world_to_tile_x(pos2.x), TerrainMath.world_to_tile_z(pos2.y)):
			continue
		if _is_too_close(pos2, placed_positions, 7.6):
			continue

		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.84, 1.34)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.20), s))
		tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.15, pos2.y)))

		var tint: float = rng.randf_range(0.86, 1.06)
		tree_colors.append(Color(tint * rng.randf_range(0.92, 1.0), tint, tint * rng.randf_range(0.92, 1.02)))

	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []

	attempts = 0
	while rock_transforms.size() < ROCK_COUNT and attempts < 6000 and not flat_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var pos2 := Vector2(
			c.x + rng.randf_range(-1.6, 1.6),
			c.y + rng.randf_range(-1.6, 1.6)
		)
		var dist: float = pos2.length()
		if dist < SPAWN_CLEARING_RADIUS + 1.0 or dist > TerrainMath.ARENA_RADIUS - 5.5:
			continue
		if not _is_flat_prop_pos(pos2.x, pos2.y):
			continue
		if _is_too_close(pos2, placed_positions, 4.6):
			continue

		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.68, 1.75)
		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt_x: float = rng.randf_range(-0.10, 0.10)
		var tilt_z: float = rng.randf_range(-0.10, 0.10)
		var basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(
			Vector3(s * rng.randf_range(0.88, 1.24), s * rng.randf_range(0.62, 1.02), s * rng.randf_range(0.88, 1.24))
		)
		rock_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.18 * s, pos2.y)))

		var shade: float = rng.randf_range(0.86, 1.08)
		rock_colors.append(Color(shade * 0.98, shade, shade * 1.02))

	var prop_mat := StandardMaterial3D.new()
	prop_mat.vertex_color_use_as_albedo = true
	prop_mat.roughness = 1.0
	prop_mat.metallic = 0.0
	prop_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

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

	var tree_mm := MultiMesh.new()
	tree_mm.transform_format = MultiMesh.TRANSFORM_3D
	tree_mm.use_colors = true
	tree_mm.mesh = _build_pine_tree_mesh()
	tree_mm.instance_count = tree_transforms.size()
	for i: int in range(tree_transforms.size()):
		tree_mm.set_instance_transform(i, tree_transforms[i])
		tree_mm.set_instance_color(i, tree_colors[i])

	var trees_node := MultiMeshInstance3D.new()
	trees_node.name = "PineTrees"
	trees_node.multimesh = tree_mm
	trees_node.material_override = tree_mat_override
	trees_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trees_node)

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.use_colors = true
	rock_mm.mesh = _build_rock_mesh()
	rock_mm.instance_count = rock_transforms.size()
	for i: int in range(rock_transforms.size()):
		rock_mm.set_instance_transform(i, rock_transforms[i])
		rock_mm.set_instance_color(i, rock_colors[i])

	var rocks_node := MultiMeshInstance3D.new()
	rocks_node.name = "Rocks"
	rocks_node.multimesh = rock_mm
	rocks_node.material_override = prop_mat
	rocks_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rocks_node)


func _build_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909137

	var flat_tiles: Array[Vector2i] = _collect_flat_prop_tiles()
	var placed: Array[Vector2] = []
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	# Guaranteed vista ruins framed across the lower basin & flanking plateau rims from spawn.
	var anchor_seeds: Array[Vector2] = [
		Vector2(-10.0, -40.0),
		Vector2(14.0, -44.0),
		Vector2(-46.0, -28.0),
		Vector2(48.0, -32.0),
	]
	for seed_p: Vector2 in anchor_seeds:
		if flat_tiles.is_empty():
			break
		var p: Vector2 = _find_flat_prop_tile_near(seed_p, flat_tiles)
		if p == Vector2.ZERO or _is_too_close(p, placed, 16.0):
			continue
		if not _is_flat_prop_pos(p.x, p.y):
			continue
		placed.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var yaw: float = atan2(-p.x, -p.y) + rng.randf_range(-0.35, 0.35)
		var s: float = rng.randf_range(0.95, 1.18)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.95, 1.16), s))
		transforms.append(Transform3D(basis, Vector3(p.x, h - 0.65, p.y)))
		_obstacle_records.append({"pos": p, "y": h, "radius": 3.8 * s, "height": 6.5 * s})
		var shade: float = rng.randf_range(0.92, 1.06)
		colors.append(Color(shade, shade, shade))

	var attempts: int = 0
	while transforms.size() < LANDMARK_COUNT and attempts < 6000 and not flat_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var pos2: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var dist: float = pos2.length()
		if dist < 24.0 or dist > TerrainMath.ARENA_RADIUS - 11.0:
			continue
		if _is_too_close(pos2, placed, 18.0):
			continue
		placed.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var yaw: float = rng.randf_range(0.0, TAU)
		var s: float = rng.randf_range(0.84, 1.24)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.20), s))
		transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.65, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 3.8 * s, "height": 6.5 * s})
		var shade: float = rng.randf_range(0.86, 1.08)
		colors.append(Color(shade, shade * rng.randf_range(0.98, 1.02), shade * rng.randf_range(0.96, 1.02)))

	var landmark_mat := StandardMaterial3D.new()
	landmark_mat.vertex_color_use_as_albedo = true
	landmark_mat.roughness = 1.0
	landmark_mat.metallic = 0.0
	landmark_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var landmark_mm := MultiMesh.new()
	landmark_mm.transform_format = MultiMesh.TRANSFORM_3D
	landmark_mm.use_colors = true
	landmark_mm.mesh = _build_mossy_ruin_mesh()
	landmark_mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		landmark_mm.set_instance_transform(i, transforms[i])
		landmark_mm.set_instance_color(i, colors[i])

	var landmarks_node := MultiMeshInstance3D.new()
	landmarks_node.name = "AncientLandmarks"
	landmarks_node.multimesh = landmark_mm
	landmarks_node.material_override = landmark_mat
	landmarks_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(landmarks_node)


func _build_mossy_ruin_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#4E4F52")
	var stone_dark := Color.html("#3C3D40")
	var brick_seam := Color.html("#252628")
	var moss_cap := Color.html("#386935")

	_add_box_prism(st, Vector3(-1.45, 0.0, 0.0), Vector3(1.16, 5.42, 1.00), brick_seam)
	_add_box_prism(st, Vector3(1.62, 0.0, 0.0), Vector3(1.68, 2.52, 0.58), brick_seam)

	var tower_courses: Array[float] = [0.0, 1.38, 2.76, 4.14]
	for ci: int in range(tower_courses.size()):
		var cy: float = tower_courses[ci]
		var alt: bool = (ci % 2) == 1
		var c_a: Color = stone_dark if ci < 2 else stone_main
		var c_b: Color = stone_main if alt else stone_dark
		if not alt:
			_add_box_prism(st, Vector3(-2.14, cy, 0.0), Vector3(0.62, 1.24, 1.18), c_a)
			_add_box_prism(st, Vector3(-0.76, cy, 0.0), Vector3(0.62, 1.24, 1.16), c_b)
		else:
			_add_box_prism(st, Vector3(-1.82, cy, 0.0), Vector3(0.94, 1.24, 1.18), c_a)
			_add_box_prism(st, Vector3(-0.44, cy, 0.0), Vector3(0.30, 1.24, 1.16), c_b)

	_add_box_prism(st, Vector3(-2.12, 5.46, 0.36), Vector3(0.66, 0.92, 0.72), stone_main)
	_add_box_prism(st, Vector3(-0.88, 5.46, -0.34), Vector3(0.60, 0.66, 0.66), stone_dark)
	_add_box_prism(st, Vector3(-2.12, 6.38, 0.36), Vector3(0.72, 0.28, 0.78), moss_cap)
	_add_box_prism(st, Vector3(-0.88, 6.12, -0.34), Vector3(0.66, 0.26, 0.72), moss_cap)
	_add_box_prism(st, Vector3(-1.45, 5.42, -0.02), Vector3(0.95, 0.22, 0.92), moss_cap)

	_add_box_prism(st, Vector3(0.70, 0.0, 0.0), Vector3(0.84, 1.16, 0.78), stone_dark)
	_add_box_prism(st, Vector3(2.48, 0.0, 0.0), Vector3(0.80, 1.16, 0.78), stone_main)
	_add_box_prism(st, Vector3(1.10, 1.30, 0.0), Vector3(1.06, 1.16, 0.76), stone_main)
	_add_box_prism(st, Vector3(2.85, 1.30, 0.0), Vector3(0.56, 1.16, 0.74), stone_dark)
	_add_box_prism(st, Vector3(0.75, 2.60, 0.0), Vector3(0.84, 0.96, 0.74), stone_main)
	_add_box_prism(st, Vector3(2.12, 2.60, 0.0), Vector3(0.46, 0.62, 0.72), stone_dark)

	_add_box_prism(st, Vector3(0.75, 3.56, 0.0), Vector3(0.92, 0.28, 0.80), moss_cap)
	_add_box_prism(st, Vector3(2.12, 3.22, 0.0), Vector3(0.54, 0.24, 0.78), moss_cap)
	_add_box_prism(st, Vector3(2.90, 2.46, 0.0), Vector3(0.54, 0.24, 0.74), moss_cap)

	_add_box_prism(st, Vector3(3.85, 0.0, 0.62), Vector3(0.64, 1.18, 0.56), stone_dark)
	_add_box_prism(st, Vector3(3.85, 1.18, 0.62), Vector3(0.58, 0.22, 0.52), moss_cap)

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


func _build_grass_tufts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808135

	var flat_tiles: Array[Vector2i] = _collect_flat_prop_tiles()
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts: int = 0
	while transforms.size() < GRASS_TUFT_COUNT and attempts < 6000 and not flat_tiles.is_empty():
		attempts += 1
		var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var px: float = c.x + rng.randf_range(-2.1, 2.1)
		var pz: float = c.y + rng.randf_range(-2.1, 2.1)
		if px * px + pz * pz > (TerrainMath.ARENA_RADIUS - 4.5) * (TerrainMath.ARENA_RADIUS - 4.5):
			continue
		if not _is_flat_prop_pos(px, pz):
			continue
		var h: float = TerrainMath.get_height(px, pz)
		var s: float = rng.randf_range(0.72, 1.38)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.82, 1.28), s))
		transforms.append(Transform3D(basis, Vector3(px, h - 0.04, pz)))

		var base_col := Color.html("#214223").lerp(Color.html("#345E2F"), rng.randf())
		var shade: float = rng.randf_range(0.86, 1.10)
		colors.append(Color(
			clampf(base_col.r * shade, 0.0, 1.0),
			clampf(base_col.g * shade, 0.0, 1.0),
			clampf(base_col.b * shade, 0.0, 1.0)
		))

	var grass_mm := MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.use_colors = true
	grass_mm.mesh = _build_grass_tuft_mesh()
	grass_mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		grass_mm.set_instance_transform(i, transforms[i])
		grass_mm.set_instance_color(i, colors[i])

	var grass_mat := StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.roughness = 1.0
	grass_mat.metallic = 0.0
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var grass_node := MultiMeshInstance3D.new()
	grass_node.name = "GrassTufts"
	grass_node.multimesh = grass_mm
	grass_node.material_override = grass_mat
	grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass_node)


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_base := Color(0.68, 0.68, 0.68)
	var col_tip := Color(1.0, 1.0, 1.0)
	for b: int in range(3):
		var a: float = (float(b) / 3.0) * TAU + 0.25
		var dir_x: float = cos(a)
		var dir_z: float = sin(a)
		var side_x: float = -dir_z * 0.14
		var side_z: float = dir_x * 0.14
		var height: float = 0.56 + float(b % 2) * 0.14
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


func _is_too_close(candidate: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for p: Vector2 in existing:
		if candidate.distance_squared_to(p) < min_sq:
			return true
	return false


func _build_pine_tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Sleeker (~0.82x width) canopy with taller trunk clearance so combat camera stays readable.
	_add_cylinder_prism(st, 0.0, 2.25, 0.28, 0.23, 6, Color.html("#3B2618"))
	_add_cone(st, 1.95, 4.10, 1.52, 6, Color.html("#143318"))
	_add_cone(st, 3.15, 5.35, 1.21, 6, Color.html("#1A401D"))
	_add_cone(st, 4.35, 6.50, 0.86, 6, Color.html("#234E23"))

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

	var base_col := Color.html("#3C3F44")
	var mid_col := Color.html("#555960")
	var top_col := Color.html("#61656B").lerp(Color.html("#385E33"), 0.28)

	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var shade_col: Color = base_col.lerp(mid_col, fposmod(float(i) * 0.37, 1.0))
		_add_flat_quad(st, top_pts[i], base_pts[i], base_pts[ni], top_pts[ni], shade_col, false)
		_add_flat_tri(st, top_center, top_pts[i], top_pts[ni], top_col)

	return st.commit()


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


func _add_cone(
	st: SurfaceTool,
	y_bottom: float,
	y_top: float,
	radius: float,
	sides: int,
	color: Color
) -> void:
	var apex := Vector3(0.0, y_top, 0.0)
	var bottom_center := Vector3(0.0, y_bottom, 0.0)
	var cap_color := Color(color.r * 0.62, color.g * 0.62, color.b * 0.62)

	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var p0 := Vector3(cos(a0) * radius, y_bottom, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, y_bottom, sin(a1) * radius)
		_add_flat_tri(st, apex, p0, p1, color)
		_add_flat_tri(st, bottom_center, p1, p0, cap_color)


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


func _build_objective_colliders() -> void:
	# Build solid full-depth collision volumes (NO thin-shell trimesh / NO hollow cavities)
	# on the dedicated static terrain layer for objective placement raycasts,
	# the player surface-snap safety net, and camera wall-clip probes.
	_ground_collider = StaticBody3D.new()
	_ground_collider.name = "TerrainCollider"
	_ground_collider.collision_layer = ObjectiveConfig.GROUND_COLLISION_LAYER_BIT
	_ground_collider.collision_mask = 0

	var gs: int = TerrainMath.GRID_SIZE
	var claimed := PackedByteArray()
	claimed.resize(gs * gs)
	claimed.fill(0)

	# 1) Greedy-merge contiguous flat tiles of the same tier into solid full-depth BoxShape3Ds.
	var box_idx: int = 0
	for gz: int in range(gs):
		for gx: int in range(gs):
			var flat_i: int = gz * gs + gx
			if claimed[flat_i] == 1:
				continue
			if TerrainMath.get_ramp_dir(gx, gz) != TerrainMath.RAMP_FLAT:
				continue
			var tier: int = TerrainMath.get_tile_tier(gx, gz)

			# Expand maximally along +X.
			var gx_end: int = gx + 1
			while gx_end < gs:
				var ni: int = gz * gs + gx_end
				if claimed[ni] == 1:
					break
				if TerrainMath.get_ramp_dir(gx_end, gz) != TerrainMath.RAMP_FLAT:
					break
				if TerrainMath.get_tile_tier(gx_end, gz) != tier:
					break
				gx_end += 1

			# Expand maximally along +Z while the whole row matches tier & is flat/unclaimed.
			var gz_end: int = gz + 1
			while gz_end < gs:
				var row_ok: bool = true
				for rx: int in range(gx, gx_end):
					var ri: int = gz_end * gs + rx
					if claimed[ri] == 1 or TerrainMath.get_ramp_dir(rx, gz_end) != TerrainMath.RAMP_FLAT or TerrainMath.get_tile_tier(rx, gz_end) != tier:
						row_ok = false
						break
				if not row_ok:
					break
				gz_end += 1

			for cz: int in range(gz, gz_end):
				for cx: int in range(gx, gx_end):
					claimed[cz * gs + cx] = 1

			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = TerrainMath.tile_min_x(gx_end)
			var z0: float = TerrainMath.tile_min_z(gz)
			var z1: float = TerrainMath.tile_min_z(gz_end)
			var top_y: float = float(tier) * TerrainMath.STEP_HEIGHT
			var height: float = top_y - SOLID_TERRAIN_BOTTOM_Y

			var box := BoxShape3D.new()
			box.size = Vector3(x1 - x0, height, z1 - z0)
			var cs := CollisionShape3D.new()
			cs.name = "TerraceBox_%d_T%d" % [box_idx, tier]
			cs.shape = box
			cs.position = Vector3((x0 + x1) * 0.5, SOLID_TERRAIN_BOTTOM_Y + height * 0.5, (z0 + z1) * 0.5)
			_ground_collider.add_child(cs)
			box_idx += 1

	# 2) Build closed solid ConvexPolygonShape3D wedge prisms for every ramp tile.
	var ramp_idx: int = 0
	for gz: int in range(gs):
		for gx: int in range(gs):
			if TerrainMath.get_ramp_dir(gx, gz) == TerrainMath.RAMP_FLAT:
				continue
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = TerrainMath.tile_min_x(gx + 1)
			var z0: float = TerrainMath.tile_min_z(gz)
			var z1: float = TerrainMath.tile_min_z(gz + 1)
			var h00: float = TerrainMath.get_tile_corner_height(gx, gz, 0.0, 0.0)
			var h10: float = TerrainMath.get_tile_corner_height(gx, gz, 1.0, 0.0)
			var h11: float = TerrainMath.get_tile_corner_height(gx, gz, 1.0, 1.0)
			var h01: float = TerrainMath.get_tile_corner_height(gx, gz, 0.0, 1.0)

			var wedge := ConvexPolygonShape3D.new()
			wedge.points = PackedVector3Array([
				Vector3(x0, SOLID_TERRAIN_BOTTOM_Y, z0),
				Vector3(x1, SOLID_TERRAIN_BOTTOM_Y, z0),
				Vector3(x1, SOLID_TERRAIN_BOTTOM_Y, z1),
				Vector3(x0, SOLID_TERRAIN_BOTTOM_Y, z1),
				Vector3(x0, h00, z0),
				Vector3(x1, h10, z0),
				Vector3(x1, h11, z1),
				Vector3(x0, h01, z1),
			])
			var cs := CollisionShape3D.new()
			cs.name = "RampWedge_%d" % ramp_idx
			cs.shape = wedge
			_ground_collider.add_child(cs)
			ramp_idx += 1

	add_child(_ground_collider)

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
		var cs := CollisionShape3D.new()
		cs.shape = cyl
		cs.position = Vector3(pos2.x, base_y + h * 0.5, pos2.y)
		_obstacle_collider.add_child(cs)
	add_child(_obstacle_collider)

