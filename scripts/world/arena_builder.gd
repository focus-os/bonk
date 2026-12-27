class_name ArenaBuilder
extends Node3D

const TERRAIN_SIZE: float = 270.0
const GRID_SUBDIV: int = 112
const TREE_COUNT: int = 96
const ROCK_COUNT: int = 76
const LANDMARK_COUNT: int = 26
const SPAWN_CLEARING_RADIUS: float = 16.0
const RING_SEGMENTS: int = 96
const GRASS_TUFT_COUNT: int = 240
const FLAT_PROP_NORMAL_Y: float = 0.86
const TERRAIN_SHADER_PATH: String = "res://scripts/shaders/terrain_stylized.gdshader"

var _terrain_mat: ShaderMaterial


func _ready() -> void:
	_build_environment()
	_build_terrain()
	_build_boundary_ring()
	_build_props()
	_build_landmarks()
	_build_grass_tufts()


func get_terrain_material() -> ShaderMaterial:
	return _terrain_mat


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
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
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

			_add_terrain_tri(st, p00, p10, p11)
			_add_terrain_tri(st, p00, p11, p01)

	var mesh: ArrayMesh = st.commit()
	var terrain_shader: Shader = load(TERRAIN_SHADER_PATH)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = terrain_shader

	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = mesh
	terrain.material_override = _terrain_mat
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


func _add_terrain_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3
) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()

	st.set_normal(normal)
	st.add_vertex(a)

	st.set_normal(normal)
	st.add_vertex(b)

	st.set_normal(normal)
	st.add_vertex(c)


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


func _is_flat_enough(x: float, z: float, min_ny: float = FLAT_PROP_NORMAL_Y) -> bool:
	return TerrainMath.get_normal(x, z).y > min_ny


func _find_flat_anchor(seed_pos: Vector2) -> Vector2:
	if _is_flat_enough(seed_pos.x, seed_pos.y, FLAT_PROP_NORMAL_Y) and _are_offsets_flat(seed_pos, 1.8, 0.80):
		return seed_pos
	for ring: int in range(1, 7):
		var rad: float = float(ring) * 2.5
		for k: int in range(12):
			var a: float = TAU * float(k) / 12.0
			var cand := seed_pos + Vector2(cos(a) * rad, sin(a) * rad)
			if cand.length() >= TerrainMath.ARENA_RADIUS - 10.0:
				continue
			if _is_flat_enough(cand.x, cand.y, FLAT_PROP_NORMAL_Y) and _are_offsets_flat(cand, 1.8, 0.80):
				return cand
	return seed_pos


func _are_offsets_flat(center: Vector2, offset: float, min_ny: float) -> bool:
	return (
		TerrainMath.get_normal(center.x + offset, center.y).y > min_ny
		and TerrainMath.get_normal(center.x - offset, center.y).y > min_ny
		and TerrainMath.get_normal(center.x, center.y + offset).y > min_ny
		and TerrainMath.get_normal(center.x, center.y - offset).y > min_ny
	)


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 421337

	var placed_positions: Array[Vector2] = []
	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []

	var attempts: int = 0
	while tree_transforms.size() < TREE_COUNT and attempts < 8000:
		attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 5.0)
		if dist < SPAWN_CLEARING_RADIUS + 4.0:
			continue

		var pos2 := Vector2(cos(angle) * dist, sin(angle) * dist)
		# Keep the initial spawn sightline over the cliff drop-off unobstructed.
		if absf(pos2.x) < 12.0 and pos2.y < 14.0 and pos2.y > -46.0:
			continue
		if not _is_flat_enough(pos2.x, pos2.y, FLAT_PROP_NORMAL_Y):
			continue
		if _is_too_close(pos2, placed_positions, 8.0):
			continue

		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.84, 1.34)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.20), s))
		tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.50, pos2.y)))

		var tint: float = rng.randf_range(0.86, 1.06)
		tree_colors.append(Color(tint * rng.randf_range(0.92, 1.0), tint, tint * rng.randf_range(0.92, 1.02)))

	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []

	attempts = 0
	while rock_transforms.size() < ROCK_COUNT and attempts < 6000:
		attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 4.0)
		if dist < SPAWN_CLEARING_RADIUS + 0.5:
			continue

		var pos2 := Vector2(cos(angle) * dist, sin(angle) * dist)
		if not _is_flat_enough(pos2.x, pos2.y, FLAT_PROP_NORMAL_Y):
			continue
		if _is_too_close(pos2, placed_positions, 4.4):
			continue

		placed_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.68, 1.85)
		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt_x: float = rng.randf_range(-0.14, 0.14)
		var tilt_z: float = rng.randf_range(-0.14, 0.14)
		var basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(
			Vector3(s * rng.randf_range(0.88, 1.26), s * rng.randf_range(0.62, 1.04), s * rng.randf_range(0.88, 1.26))
		)
		rock_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.30 * s, pos2.y)))

		var shade: float = rng.randf_range(0.86, 1.08)
		rock_colors.append(Color(shade * 0.98, shade, shade * 1.02))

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


func _build_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909137

	var placed: Array[Vector2] = []
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	# Guaranteed vista ruins framed across the lower terrace & flanking plateau rims from spawn.
	var anchor_seeds: Array[Vector2] = [
		Vector2(-10.0, -46.0),
		Vector2(14.0, -50.0),
		Vector2(-48.0, -28.0),
		Vector2(50.0, -34.0),
	]
	for seed_p: Vector2 in anchor_seeds:
		var p: Vector2 = _find_flat_anchor(seed_p)
		if not _is_flat_enough(p.x, p.y, FLAT_PROP_NORMAL_Y):
			continue
		placed.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var yaw: float = atan2(-p.x, -p.y) + rng.randf_range(-0.35, 0.35)
		var s: float = rng.randf_range(1.05, 1.32)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.95, 1.18), s))
		transforms.append(Transform3D(basis, Vector3(p.x, h - 1.0, p.y)))
		var shade: float = rng.randf_range(0.92, 1.06)
		colors.append(Color(shade, shade, shade))

	var attempts: int = 0
	while transforms.size() < LANDMARK_COUNT and attempts < 5000:
		attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(26.0, TerrainMath.ARENA_RADIUS - 11.0)
		var pos2 := Vector2(cos(angle) * dist, sin(angle) * dist)
		if not _is_flat_enough(pos2.x, pos2.y, FLAT_PROP_NORMAL_Y):
			continue
		if _is_too_close(pos2, placed, 20.0):
			continue
		placed.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var yaw: float = rng.randf_range(0.0, TAU)
		var s: float = rng.randf_range(0.88, 1.36)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.24), s))
		# Base embedded 1.0m into ground so stone blocks never float near cliff rims.
		transforms.append(Transform3D(basis, Vector3(pos2.x, h - 1.0, pos2.y)))
		var shade: float = rng.randf_range(0.86, 1.08)
		colors.append(Color(shade, shade * rng.randf_range(0.98, 1.02), shade * rng.randf_range(0.96, 1.02)))

	var landmark_mat := StandardMaterial3D.new()
	landmark_mat.vertex_color_use_as_albedo = true
	landmark_mat.roughness = 1.0
	landmark_mat.metallic = 0.0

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

	# Dark recessed mortar cores strictly inset inside outer stone bricks so seams pop with zero Z-fighting.
	_add_box_prism(st, Vector3(-1.45, 0.0, 0.0), Vector3(1.16, 5.42, 1.00), brick_seam)
	_add_box_prism(st, Vector3(1.62, 0.0, 0.0), Vector3(1.68, 2.52, 0.58), brick_seam)

	# Short ruined corner tower courses (bottom starts at y=0.0, embedded 1.0m underground).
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

	# Broken tower crown crenellations + thick mossy cap slabs.
	_add_box_prism(st, Vector3(-2.12, 5.46, 0.36), Vector3(0.66, 0.92, 0.72), stone_main)
	_add_box_prism(st, Vector3(-0.88, 5.46, -0.34), Vector3(0.60, 0.66, 0.66), stone_dark)
	_add_box_prism(st, Vector3(-2.12, 6.38, 0.36), Vector3(0.72, 0.28, 0.78), moss_cap)
	_add_box_prism(st, Vector3(-0.88, 6.12, -0.34), Vector3(0.66, 0.26, 0.72), moss_cap)
	_add_box_prism(st, Vector3(-1.45, 5.42, -0.02), Vector3(0.95, 0.22, 0.92), moss_cap)

	# Adjacent chunky broken brick wall stepping down from the tower.
	_add_box_prism(st, Vector3(0.70, 0.0, 0.0), Vector3(0.84, 1.16, 0.78), stone_dark)
	_add_box_prism(st, Vector3(2.48, 0.0, 0.0), Vector3(0.80, 1.16, 0.78), stone_main)
	_add_box_prism(st, Vector3(1.10, 1.30, 0.0), Vector3(1.06, 1.16, 0.76), stone_main)
	_add_box_prism(st, Vector3(2.85, 1.30, 0.0), Vector3(0.56, 1.16, 0.74), stone_dark)
	_add_box_prism(st, Vector3(0.75, 2.60, 0.0), Vector3(0.84, 0.96, 0.74), stone_main)
	_add_box_prism(st, Vector3(2.12, 2.60, 0.0), Vector3(0.46, 0.62, 0.72), stone_dark)

	# Mossy cap slabs draped across the broken stepped wall.
	_add_box_prism(st, Vector3(0.75, 3.56, 0.0), Vector3(0.92, 0.28, 0.80), moss_cap)
	_add_box_prism(st, Vector3(2.12, 3.22, 0.0), Vector3(0.54, 0.24, 0.78), moss_cap)
	_add_box_prism(st, Vector3(2.90, 2.46, 0.0), Vector3(0.54, 0.24, 0.74), moss_cap)

	# Fallen stone rubble chunk resting firmly near the base.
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

	# Outward CW winding matching Godot's _add_flat_tri normal = (c - a).cross(b - a).
	_add_flat_quad(st, t01, t11, b11, b01, color, false) # +Z
	_add_flat_quad(st, t10, t00, b00, b10, color, false) # -Z
	_add_flat_quad(st, t11, t10, b10, b11, color.darkened(0.08), false) # +X
	_add_flat_quad(st, t00, t01, b01, b00, color.darkened(0.08), false) # -X
	_add_flat_quad(st, t00, t10, t11, t01, color.lightened(0.10), false) # +Y


func _build_grass_tufts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808135

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts: int = 0
	while transforms.size() < GRASS_TUFT_COUNT and attempts < 6000:
		attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 4.0)
		var px: float = cos(angle) * dist
		var pz: float = sin(angle) * dist
		if not _is_flat_enough(px, pz, FLAT_PROP_NORMAL_Y):
			continue
		var h: float = TerrainMath.get_height(px, pz)
		var s: float = rng.randf_range(0.72, 1.38)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.82, 1.28), s))
		transforms.append(Transform3D(basis, Vector3(px, h - 0.06, pz)))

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

	# Trunk (6-sided cylinder) with deeper forest bark.
	_add_cylinder_prism(st, 0.0, 1.65, 0.34, 0.28, 6, Color.html("#3B2618"))
	# Three tiered deep forest-green pine cones.
	_add_cone(st, 1.30, 3.70, 1.85, 6, Color.html("#143318"))
	_add_cone(st, 2.60, 5.00, 1.48, 6, Color.html("#1A401D"))
	_add_cone(st, 3.90, 6.25, 1.05, 6, Color.html("#234E23"))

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
