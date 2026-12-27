class_name ArenaBuilder
extends Node3D

const TERRAIN_SIZE: float = 240.0
const GRID_SUBDIV: int = 84
const TREE_COUNT: int = 120
const ROCK_COUNT: int = 80
const SPAWN_CLEARING_RADIUS: float = 14.0
const RING_SEGMENTS: int = 96


const GRASS_TUFT_COUNT: int = 250


func _ready() -> void:
	_build_environment()
	_build_terrain()
	_build_boundary_ring()
	_build_props()
	_build_grass_tufts()


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.56, 0.88)
	sky_mat.sky_horizon_color = Color(0.98, 0.85, 0.62)
	sky_mat.ground_horizon_color = Color(0.91, 0.78, 0.55)
	sky_mat.ground_bottom_color = Color(0.42, 0.39, 0.24)
	sky_mat.sun_angle_max = 36.0
	sky_mat.sun_curve = 0.14

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.96, 0.84, 0.64)
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 115.0
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = false
	sun.light_color = Color(1.0, 0.953, 0.839)
	sun.light_energy = 1.32
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	add_child(sun)


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = TERRAIN_SIZE * 0.5
	var step: float = TERRAIN_SIZE / float(GRID_SUBDIV)

	for gz: int in range(GRID_SUBDIV):
		var z0: float = -half + float(gz) * step
		var z1: float = z0 + step
		for gx: int in range(GRID_SUBDIV):
			var x0: float = -half + float(gx) * step
			var x1: float = x0 + step

			var p00 := Vector3(x0, TerrainMath.get_height(x0, z0), z0)
			var p10 := Vector3(x1, TerrainMath.get_height(x1, z0), z0)
			var p11 := Vector3(x1, TerrainMath.get_height(x1, z1), z1)
			var p01 := Vector3(x0, TerrainMath.get_height(x0, z1), z1)

			_add_terrain_tri(st, p00, p10, p11, gx, gz, 0)
			_add_terrain_tri(st, p00, p11, p01, gx, gz, 1)

	var mesh: ArrayMesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0

	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = mesh
	terrain.material_override = mat
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func _add_terrain_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	gx: int,
	gz: int,
	tri_idx: int
) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	var center: Vector3 = (a + b + c) / 3.0
	var color: Color = _sample_terrain_color(center, normal, gx, gz, tri_idx)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(b)

	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(c)


func _sample_terrain_color(
	center: Vector3,
	normal: Vector3,
	gx: int,
	gz: int,
	tri_idx: int
) -> Color:
	# Rich sunlit Megabonk-style highland biome palette.
	var low_grass := Color(0.22, 0.48, 0.20)
	var mid_grass := Color(0.45, 0.63, 0.24)
	var sunlit_ochre := Color(0.74, 0.64, 0.31)
	var sandstone := Color(0.72, 0.55, 0.35)

	var h_norm: float = clampf((center.y + 4.5) / 11.5, 0.0, 1.0)
	var color: Color = low_grass.lerp(mid_grass, smoothstep(0.0, 0.48, h_norm))
	color = color.lerp(sunlit_ochre, smoothstep(0.44, 0.78, h_norm))
	color = color.lerp(sandstone, smoothstep(0.72, 1.0, h_norm))

	# Blend warm sandstone onto steeper slopes for readable topography.
	var slope: float = 1.0 - clampf(normal.y, 0.0, 1.0)
	color = color.lerp(sandstone, smoothstep(0.10, 0.36, slope) * 0.65)

	# Warm golden-olive clearing around spawn for immediate visual grounding.
	var r: float = sqrt(center.x * center.x + center.z * center.z)
	var spawn_blend: float = 1.0 - smoothstep(4.5, 11.5, r)
	color = color.lerp(Color(0.62, 0.66, 0.30), spawn_blend * 0.50)

	# Deterministic subtle per-facet jitter to accentuate low-poly triangles.
	var hash_val: float = fposmod(
		sin(float(gx) * 12.9898 + float(gz) * 78.233 + float(tri_idx) * 37.719) * 43758.5453,
		1.0
	)
	var shade: float = lerpf(0.95, 1.05, hash_val)
	return Color(
		clampf(color.r * shade, 0.0, 1.0),
		clampf(color.g * shade, 0.0, 1.0),
		clampf(color.b * shade, 0.0, 1.0)
	)


func _build_boundary_ring() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var inner_r: float = TerrainMath.ARENA_RADIUS - 0.55
	var outer_r: float = TerrainMath.ARENA_RADIUS + 0.55
	var wall_height: float = 1.45
	var band_color := Color(0.24, 0.22, 0.21)
	var cap_color := Color(0.42, 0.38, 0.34)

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

		# Inner face (visible from inside the arena).
		_add_flat_quad(st, it0, ib0, ib1, it1, band_color, false)
		# Outer face.
		_add_flat_quad(st, ot0, ob0, ob1, ot1, band_color, true)
		# Top cap.
		_add_flat_quad(st, ot0, it0, it1, ot1, cap_color, false)

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var ring := MeshInstance3D.new()
	ring.name = "ArenaBoundaryRing"
	ring.mesh = st.commit()
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 421337

	var placed_positions: Array[Vector2] = []
	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []

	var attempts: int = 0
	while tree_transforms.size() < TREE_COUNT and attempts < 4000:
		attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 3.5)
		if dist < SPAWN_CLEARING_RADIUS + 1.5:
			continue

		var pos2 := Vector2(cos(angle) * dist, sin(angle) * dist)
		if _is_too_close(pos2, placed_positions, 5.2):
			continue

		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.82, 1.48)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.18), s))
		tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.30, pos2.y)))

		var tint: float = rng.randf_range(0.88, 1.06)
		tree_colors.append(Color(tint * rng.randf_range(0.94, 1.02), tint, tint * rng.randf_range(0.92, 1.0)))

	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []

	attempts = 0
	while rock_transforms.size() < ROCK_COUNT and attempts < 4000:
		attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 3.0)
		if dist < SPAWN_CLEARING_RADIUS + 0.5:
			continue

		var pos2 := Vector2(cos(angle) * dist, sin(angle) * dist)
		if _is_too_close(pos2, placed_positions, 3.8):
			continue

		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.65, 1.85)
		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt_x: float = rng.randf_range(-0.18, 0.18)
		var tilt_z: float = rng.randf_range(-0.18, 0.18)
		var basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(
			Vector3(s * rng.randf_range(0.85, 1.25), s * rng.randf_range(0.65, 1.10), s * rng.randf_range(0.85, 1.25))
		)
		rock_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.18 * s, pos2.y)))

		var shade: float = rng.randf_range(0.84, 1.10)
		rock_colors.append(Color(shade, shade * rng.randf_range(0.96, 1.01), shade * rng.randf_range(0.91, 0.99)))

	var prop_mat := StandardMaterial3D.new()
	prop_mat.vertex_color_use_as_albedo = true
	prop_mat.roughness = 1.0
	prop_mat.metallic = 0.0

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
	trees_node.material_override = prop_mat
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


func _build_grass_tufts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808135

	var grass_mm := MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.use_colors = true
	grass_mm.mesh = _build_grass_tuft_mesh()
	grass_mm.instance_count = GRASS_TUFT_COUNT

	for i: int in range(GRASS_TUFT_COUNT):
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 4.0)
		var px: float = cos(angle) * dist
		var pz: float = sin(angle) * dist
		var h: float = TerrainMath.get_height(px, pz)
		var s: float = rng.randf_range(0.75, 1.45)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.35), s))
		grass_mm.set_instance_transform(i, Transform3D(basis, Vector3(px, h - 0.05, pz)))

		# Blend grass tuft tint slightly warmer on high ochre hills.
		var h_t: float = clampf((h + 2.0) / 8.0, 0.0, 1.0)
		var base_col := Color(0.32, 0.58, 0.20).lerp(Color(0.68, 0.66, 0.26), h_t)
		var shade: float = rng.randf_range(0.90, 1.12)
		grass_mm.set_instance_color(i, Color(
			clampf(base_col.r * shade, 0.0, 1.0),
			clampf(base_col.g * shade, 0.0, 1.0),
			clampf(base_col.b * shade, 0.0, 1.0)
		))

	var grass_mat := StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.roughness = 1.0
	grass_mat.metallic = 0.0

	var grass_node := MultiMeshInstance3D.new()
	grass_node.name = "GrassTufts"
	grass_node.multimesh = grass_mm
	grass_node.material_override = grass_mat
	grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass_node)


func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Three small splayed triangular grass blades per tuft (9 verts total).
	var col_base := Color(0.75, 0.75, 0.75)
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

	# Trunk (6-sided cylinder).
	_add_cylinder_prism(st, 0.0, 1.55, 0.34, 0.28, 6, Color(0.44, 0.27, 0.15))
	# Three tiered warm sunlit pine cones.
	_add_cone(st, 1.25, 3.65, 1.85, 6, Color(0.16, 0.38, 0.17))
	_add_cone(st, 2.55, 4.95, 1.48, 6, Color(0.21, 0.45, 0.19))
	_add_cone(st, 3.85, 6.20, 1.05, 6, Color(0.29, 0.54, 0.22))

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

	var base_col := Color(0.46, 0.40, 0.34)
	var mid_col := Color(0.58, 0.50, 0.41)
	var top_col := Color(0.68, 0.60, 0.48)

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
