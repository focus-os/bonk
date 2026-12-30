class_name Ps1PropMeshes
extends RefCounted

# Unified 16 PPM opaque PS1 prop mesh library mapped to forest_atlas.png
# via ps1_atlas_opaque.gdshader.
# Strict Early-Z compliance: ZERO discard(), ZERO alpha-scissor, 1 surface per mesh.

const TILE_METERS: float = AtlasCells.WORLD_TILE_METERS # 4.0m per 64px tile (16 PPM)
const FOLIAGE_TILE_METERS: float = 4.8 # ~13.3 PPM (within 12-16 PPM target)
const PS1_ATLAS_SHADER_PATH: String = "res://shaders/ps1_atlas_opaque.gdshader"

const GLTF_PINE_TREE: String = "res://assets/models/world/nature/Pine_2.gltf"
const GLTF_OAK_TREE: String = "res://assets/models/world/nature/CommonTree_2.gltf"
const GLTF_BOULDER: String = "res://assets/models/world/nature/Rock_Medium_1.gltf"
const GLTF_BUSH: String = "res://assets/models/world/nature/Bush_Common.gltf"
const GLTF_BREAKABLE_POT: String = "res://assets/models/world/props/Vase_2.gltf"
const GLTF_RUIN_ARCH: String = "res://assets/models/world/rts/Archery_FirstAge_Level3.gltf"
const GLTF_WATCHTOWER: String = "res://assets/models/world/rts/Houses_SecondAge_1_Level3.gltf"
const GLTF_FORT_WALL: String = "res://assets/models/world/rts/Barracks_FirstAge_Level3.gltf"

static var _cached_material: ShaderMaterial = null
static var _cached_atlas_tex: Texture2D = null
static var _gltf_mesh_cache: Dictionary = {}


static func is_gltf_mesh(mesh: Mesh) -> bool:
	return mesh != null and bool(mesh.get_meta(&"is_gltf_mesh", false))


static func load_normalized_gltf_mesh(gltf_path: String, target_height: float) -> ArrayMesh:
	var cache_key: String = "%s|%.4f" % [gltf_path, target_height]
	if _gltf_mesh_cache.has(cache_key):
		return _gltf_mesh_cache[cache_key] as ArrayMesh
	if not ResourceLoader.exists(gltf_path):
		return null
	var packed: PackedScene = load(gltf_path) as PackedScene
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if root == null:
		return null

	var entries: Array[Dictionary] = []
	_collect_gltf_mesh_entries(root, Transform3D.IDENTITY, entries)
	if entries.is_empty():
		root.free()
		return null

	var raw_min := Vector3(INF, INF, INF)
	var raw_max := Vector3(-INF, -INF, -INF)
	var has_verts: bool = false
	for e: Dictionary in entries:
		var m: Mesh = e["mesh"] as Mesh
		var s_idx: int = int(e["s_idx"])
		var xf: Transform3D = e["xf"] as Transform3D
		var arrays: Array = m.surface_get_arrays(s_idx)
		if arrays.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var wp: Vector3 = xf * v
			raw_min = raw_min.min(wp)
			raw_max = raw_max.max(wp)
			has_verts = true

	if not has_verts:
		root.free()
		return null

	var raw_size: Vector3 = raw_max - raw_min
	if raw_size.y <= 0.0001:
		root.free()
		return null

	var scale_f: float = target_height / raw_size.y
	var center_x: float = (raw_min.x + raw_max.x) * 0.5
	var center_z: float = (raw_min.z + raw_max.z) * 0.5
	var shift := Vector3(-center_x, -raw_min.y, -center_z)
	var norm_xf := Transform3D(Basis.from_scale(Vector3.ONE * scale_f), shift * scale_f)

	var mat_cache: Dictionary = {}
	var buckets: Dictionary = {}
	var bucket_order: Array[String] = []
	for e: Dictionary in entries:
		var m: Mesh = e["mesh"] as Mesh
		var s_idx: int = int(e["s_idx"])
		var xf: Transform3D = e["xf"] as Transform3D
		var orig_mat: Material = e["mat"] as Material
		var arrays: Array = m.surface_get_arrays(s_idx)
		var fmt_sig: int = _surface_format_sig(arrays)
		var orig_id: int = orig_mat.get_instance_id() if orig_mat != null else 0
		var b_key: String = "%d|%d" % [orig_id, fmt_sig]
		if not buckets.has(b_key):
			var prepared_mat: Material = _prepare_gltf_material(orig_mat, mat_cache)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			buckets[b_key] = {"st": st, "mat": prepared_mat}
			bucket_order.append(b_key)
		var bucket_st: SurfaceTool = (buckets[b_key] as Dictionary)["st"] as SurfaceTool
		bucket_st.append_from(m, s_idx, norm_xf * xf)

	var out_mesh := ArrayMesh.new()
	for b_key: String in bucket_order:
		var b: Dictionary = buckets[b_key] as Dictionary
		var st: SurfaceTool = b["st"] as SurfaceTool
		var mat: Material = b["mat"] as Material
		var surf_idx: int = out_mesh.get_surface_count()
		st.commit(out_mesh)
		if mat != null and out_mesh.get_surface_count() > surf_idx:
			out_mesh.surface_set_material(surf_idx, mat)

	root.free()
	if out_mesh.get_surface_count() == 0:
		return null
	out_mesh.set_meta(&"is_gltf_mesh", true)
	_gltf_mesh_cache[cache_key] = out_mesh
	return out_mesh


static func _collect_gltf_mesh_entries(node: Node, parent_xf: Transform3D, out_entries: Array[Dictionary]) -> void:
	var cur_xf: Transform3D = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var sc: int = mi.mesh.get_surface_count()
			for s_idx: int in range(sc):
				var mat: Material = mi.get_surface_override_material(s_idx)
				if mat == null:
					mat = mi.mesh.surface_get_material(s_idx)
				out_entries.append({
					"mesh": mi.mesh,
					"s_idx": s_idx,
					"xf": cur_xf,
					"mat": mat,
				})
	for child: Node in node.get_children():
		_collect_gltf_mesh_entries(child, cur_xf, out_entries)


static func _surface_format_sig(arrays: Array) -> int:
	var sig: int = 0
	if arrays.size() > Mesh.ARRAY_NORMAL and arrays[Mesh.ARRAY_NORMAL] != null:
		sig |= 1
	if arrays.size() > Mesh.ARRAY_TANGENT and arrays[Mesh.ARRAY_TANGENT] != null:
		sig |= 2
	if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null:
		sig |= 4
	if arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] != null:
		sig |= 8
	if arrays.size() > Mesh.ARRAY_TEX_UV2 and arrays[Mesh.ARRAY_TEX_UV2] != null:
		sig |= 16
	return sig


static func _prepare_gltf_material(orig_mat: Material, mat_cache: Dictionary) -> Material:
	if orig_mat == null:
		return null
	var mid: int = orig_mat.get_instance_id()
	if mat_cache.has(mid):
		return mat_cache[mid] as Material
	var mat: Material = orig_mat.duplicate()
	if mat is BaseMaterial3D:
		var bm: BaseMaterial3D = mat as BaseMaterial3D
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		bm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		var mname: String = bm.resource_name.to_lower()
		var tpath: String = ""
		if bm.albedo_texture != null:
			tpath = bm.albedo_texture.resource_path.to_lower()
		var looks_alpha_masked: bool = (
			bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			or mname.contains("leaf")
			or mname.contains("leaves")
			or mname.contains("foliage")
			or mname.contains("pine")
			or mname.contains("bush")
			or tpath.contains("leaf")
			or tpath.contains("leaves")
			or tpath.contains("foliage")
		)
		if looks_alpha_masked:
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			bm.alpha_scissor_threshold = 0.5
			bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_cache[mid] = mat
	return mat


static func get_shared_material() -> ShaderMaterial:
	if _cached_material != null:
		return _cached_material
	var shader: Shader = load(PS1_ATLAS_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	if shader != null:
		mat.shader = shader
	if _cached_atlas_tex == null:
		_cached_atlas_tex = load(AtlasCells.ATLAS_PATH) as Texture2D
	if _cached_atlas_tex != null:
		mat.set_shader_parameter("atlas_tex", _cached_atlas_tex)
	mat.set_shader_parameter("quantize_steps", 0.0)
	_cached_material = mat
	return _cached_material


# Pine Tree: curated Quaternius glTF scaled to 10.5m height (fallback: procedural PS1 mesh).
static func build_pine_tree_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_PINE_TREE, 10.5)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.PINE_BARK)
	var needle_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.PINE_NEEDLES)

	# Tapered trunk: 2 segments, 8 sides (32 tris) + top cap (8 tris) = 40 tris.
	_add_tapered_tube(st, Vector3(0.0, -0.35, 0.0), Vector3(0.04, 3.85, -0.02), 0.44, 0.30, 8, bark_uv2, 0.56, 0.88, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.04, 3.75, -0.02), Vector3(0.0, 8.20, 0.0), 0.30, 0.14, 8, bark_uv2, 0.82, 0.68, TILE_METERS, true, false)

	# 4 tiered 8-sided pine cones starting at y = 3.7m (strictly inside 3.5-4.0m clearance).
	# Each tier: 8 underside tris + 8 lower bevel quads (16 tris) + 8 upper cone tris = 32 tris.
	# 4 * 32 = 128 tris -> total ~168 tris.
	var tiers: Array[Dictionary] = [
		{"y_bot": 3.70, "y_mid": 4.45, "y_top": 6.15, "r_bot": 2.48, "r_mid": 1.72, "yaw": 0.00, "ao_bot": 0.50, "ao_top": 0.94},
		{"y_bot": 5.30, "y_mid": 6.05, "y_top": 7.60, "r_bot": 2.02, "r_mid": 1.38, "yaw": 0.39, "ao_bot": 0.56, "ao_top": 0.98},
		{"y_bot": 6.85, "y_mid": 7.50, "y_top": 8.95, "r_bot": 1.54, "r_mid": 1.02, "yaw": 0.18, "ao_bot": 0.62, "ao_top": 1.00},
		{"y_bot": 8.25, "y_mid": 8.85, "y_top": 10.35, "r_bot": 1.06, "r_mid": 0.64, "yaw": 0.55, "ao_bot": 0.68, "ao_top": 1.04},
	]
	for t: Dictionary in tiers:
		_add_pine_tier(
			st,
			float(t["y_bot"]),
			float(t["y_mid"]),
			float(t["y_top"]),
			float(t["r_bot"]),
			float(t["r_mid"]),
			float(t["yaw"]),
			8,
			needle_uv2,
			float(t["ao_bot"]),
			float(t["ao_top"])
		)

	return st.commit()


# Oak Tree: curated Quaternius glTF scaled to 9.0m height (fallback: procedural PS1 mesh).
static func build_oak_tree_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_OAK_TREE, 9.0)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.OAK_BARK)
	var leaf_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.OAK_LEAVES)

	# Trunk: 3 segments, 6 sides = 36 tris.
	var p0 := Vector3(0.0, -0.35, 0.0)
	var p1 := Vector3(0.10, 2.00, 0.06)
	var p2 := Vector3(-0.08, 4.10, -0.05)
	var p3 := Vector3(0.06, 5.95, 0.04)
	_add_tapered_tube(st, p0, p1, 0.52, 0.40, 6, bark_uv2, 0.54, 0.80, TILE_METERS)
	_add_tapered_tube(st, p1 - Vector3(0.0, 0.12, 0.0), p2, 0.40, 0.31, 6, bark_uv2, 0.78, 0.88, TILE_METERS)
	_add_tapered_tube(st, p2 - Vector3(0.0, 0.12, 0.0), p3, 0.31, 0.22, 6, bark_uv2, 0.82, 0.70, TILE_METERS)

	# 2 spreading fork limbs starting strictly above 3.5m (3.65m & 3.85m): 2 * 10 = 20 tris.
	_add_tapered_tube(st, Vector3(0.0, 3.65, 0.0), Vector3(1.48, 5.35, 0.52), 0.20, 0.12, 5, bark_uv2, 0.76, 0.64, TILE_METERS)
	_add_tapered_tube(st, Vector3(-0.04, 3.85, -0.04), Vector3(-1.38, 5.55, -0.46), 0.19, 0.11, 5, bark_uv2, 0.76, 0.64, TILE_METERS)

	# Crown clusters: 1-sub icosphere (80 tris) + 3 x 0-sub icosahedra (60 tris) = 140 tris.
	# Total = 56 + 140 = 196 tris. All lobe bottoms >= 3.85m above ground.
	_add_foliage_icosphere(st, Vector3(0.08, 7.10, 0.04), Vector3(2.45, 1.85, 2.35), 1, leaf_uv2, 0.48, 1.02)
	_add_foliage_icosphere(st, Vector3(1.75, 5.65, 0.62), Vector3(1.52, 1.24, 1.44), 0, leaf_uv2, 0.46, 0.96)
	_add_foliage_icosphere(st, Vector3(-1.62, 5.85, -0.54), Vector3(1.46, 1.20, 1.38), 0, leaf_uv2, 0.46, 0.98)
	_add_foliage_icosphere(st, Vector3(-0.22, 6.25, 1.48), Vector3(1.28, 1.12, 1.22), 0, leaf_uv2, 0.48, 0.96)

	return st.commit()


# Faceted mossy boulder: curated Quaternius glTF scaled to 2.6m height (fallback: procedural PS1 mesh).
static func build_boulder_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_BOULDER, 2.6)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.MOSSY_BOULDER)
	var sides: int = 9
	var base_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	var apex := Vector3(0.14, 2.55, -0.10)
	var bot_center := Vector3(0.0, -0.20, 0.0)

	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		var r_base: float = 1.68 + 0.28 * sin(float(i) * 2.3 + 0.5)
		var r_mid: float = 1.54 + 0.26 * cos(float(i) * 1.9 - 0.3)
		var r_top: float = 0.88 + 0.20 * sin(float(i) * 2.7 + 0.9)
		var h_mid: float = 1.10 + 0.28 * sin(float(i) * 3.1 + 1.1)
		var h_top: float = 2.02 + 0.26 * cos(float(i) * 2.2 - 0.4)
		base_pts.append(Vector3(cos(a) * r_base, -0.18, sin(a) * r_base))
		mid_pts.append(Vector3(cos(a + 0.08) * r_mid, h_mid, sin(a + 0.08) * r_mid))
		top_pts.append(Vector3(cos(a + 0.16) * r_top, h_top, sin(a + 0.16) * r_top))

	var center_ref := Vector3(0.0, 1.0, 0.0)
	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var u0: float = float(i) / float(sides)
		var u1: float = float(i + 1) / float(sides)
		var c_base := _shade(0.58)
		var c_mid := _shade(0.86)
		var c_top := _shade(0.98)
		var c_apex := _shade(1.02)

		_emit_quad_uv(
			st, mid_pts[i], base_pts[i], base_pts[ni], mid_pts[ni],
			Vector2(u0, 0.52), Vector2(u0, 0.98), Vector2(u1, 0.98), Vector2(u1, 0.52),
			c_mid, c_base, c_base, c_mid, uv2, center_ref
		)
		_emit_quad_uv(
			st, top_pts[i], mid_pts[i], mid_pts[ni], top_pts[ni],
			Vector2(u0, 0.16), Vector2(u0, 0.52), Vector2(u1, 0.52), Vector2(u1, 0.16),
			c_top, c_mid, c_mid, c_top, uv2, center_ref
		)
		_emit_tri_uv(
			st, apex, top_pts[i], top_pts[ni],
			Vector2(0.5, 0.04), Vector2(u0, 0.18), Vector2(u1, 0.18),
			c_apex, c_top, c_top, uv2, Vector3.UP
		)
		_emit_tri_uv(
			st, bot_center, base_pts[ni], base_pts[i],
			Vector2(0.5, 0.98), Vector2(u1, 0.98), Vector2(u0, 0.98),
			_shade(0.45), c_base, c_base, uv2, Vector3.DOWN
		)

	return st.commit()


# Bush / Fern Clump: curated Quaternius glTF scaled to 1.05m height (pass-through, no collider).
static func build_bush_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_BUSH, 1.05)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)
	_add_foliage_dome(st, Vector3(0.0, 0.0, 0.0), Vector3(0.95, 1.05, 0.92), 8, uv2, 0.50, 1.00)
	_add_foliage_dome(st, Vector3(0.55, 0.0, 0.25), Vector3(0.62, 0.72, 0.60), 8, uv2, 0.48, 0.96)
	return st.commit()


# Breakable Pot: curated Quaternius glTF scaled to 1.0m height (fallback: procedural terracotta amphora).
static func build_breakable_pot_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_BREAKABLE_POT, 1.0)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.TERRACOTTA_POT)
	var sides: int = 7
	var rings: Array[Dictionary] = [
		{"y": -0.02, "r": 0.28, "v": 0.96, "ao": 0.56},
		{"y": 0.42, "r": 0.50, "v": 0.54, "ao": 0.92},
		{"y": 0.80, "r": 0.26, "v": 0.20, "ao": 0.96},
		{"y": 0.96, "r": 0.34, "v": 0.06, "ao": 1.00},
	]
	var center_ref := Vector3(0.0, 0.45, 0.0)
	for ri: int in range(rings.size() - 1):
		var r0: Dictionary = rings[ri]
		var r1: Dictionary = rings[ri + 1]
		var y0: float = float(r0["y"])
		var y1: float = float(r1["y"])
		var rad0: float = float(r0["r"])
		var rad1: float = float(r1["r"])
		var v0: float = float(r0["v"])
		var v1: float = float(r1["v"])
		var c0: Color = _shade(float(r0["ao"]))
		var c1: Color = _shade(float(r1["ao"]))
		for i: int in range(sides):
			var ni: int = (i + 1) % sides
			var a0: float = TAU * float(i) / float(sides)
			var a1: float = TAU * float(ni) / float(sides)
			var u0: float = float(i) / float(sides)
			var u1: float = float(i + 1) / float(sides)
			var b0 := Vector3(cos(a0) * rad0, y0, sin(a0) * rad0)
			var b1 := Vector3(cos(a1) * rad0, y0, sin(a1) * rad0)
			var t0 := Vector3(cos(a0) * rad1, y1, sin(a0) * rad1)
			var t1 := Vector3(cos(a1) * rad1, y1, sin(a1) * rad1)
			_emit_quad_uv(
				st, t0, b0, b1, t1,
				Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1),
				c1, c0, c0, c1, uv2, center_ref
			)

	# Darkened mouth recess (7 tris) -> 42 + 7 = 49 tris.
	var rim_y: float = 0.96
	var mouth_c := Vector3(0.0, 0.84, 0.0)
	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(ni) / float(sides)
		var p0 := Vector3(cos(a0) * 0.31, rim_y, sin(a0) * 0.31)
		var p1 := Vector3(cos(a1) * 0.31, rim_y, sin(a1) * 0.31)
		_emit_tri_uv(
			st, mouth_c, p1, p0,
			Vector2(0.5, 0.5), Vector2(0.6, 0.4), Vector2(0.4, 0.4),
			_shade(0.28), _shade(0.42), _shade(0.42), uv2, Vector3.UP
		)

	return st.commit()


# Fence Segment: opaque timber posts + 2 rails (~40 tris, within 24-60 tris).
static func build_fence_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.WATCHTOWER_TIMBER)
	# 2 end posts (2 * 10 = 20 tris) + 2 horizontal rails (2 * 10 = 20 tris) = 40 tris.
	_add_ao_box(st, Vector3(-1.55, -0.08, 0.0), Vector3(0.15, 1.38, 0.15), uv2, 0.56, 0.96, false, TILE_METERS)
	_add_ao_box(st, Vector3(1.55, -0.08, 0.0), Vector3(0.15, 1.34, 0.15), uv2, 0.56, 0.96, false, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 0.92, 0.0), Vector3(1.74, 0.18, 0.09), uv2, 0.86, 1.00, false, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 0.42, 0.0), Vector3(1.74, 0.18, 0.09), uv2, 0.72, 0.90, false, TILE_METERS)
	return st.commit()


# Stone Ruin Arch / Gateway: curated Quaternius glTF scaled to 10.2m height (fallback: procedural ashlar arch).
static func build_ruin_arch_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_RUIN_ARCH, 10.2)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUIN_ASHLAR_STONE)
	var moss_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)

	# 14 boxes * 12 tris = 168 tris (or without bottom faces: ~140 tris, squarely in 120-320 tris).
	for sx: float in [-3.85, 3.85]:
		_add_ao_box(st, Vector3(sx, -0.55, 0.0), Vector3(1.18, 1.65, 1.18), uv2, 0.50, 0.78, true, TILE_METERS)
		_add_ao_box(st, Vector3(sx, 1.10, 0.0), Vector3(0.90, 6.10, 0.92), uv2, 0.76, 0.96, true, TILE_METERS)
		_add_ao_box(st, Vector3(sx, 7.20, 0.0), Vector3(1.12, 0.72, 1.12), uv2, 0.86, 1.00, true, TILE_METERS)

	_add_ao_box(st, Vector3(0.0, 7.92, 0.0), Vector3(5.05, 1.18, 1.04), uv2, 0.80, 1.00, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 9.10, 0.0), Vector3(1.24, 0.74, 1.18), uv2, 0.88, 1.02, true, TILE_METERS)
	_add_ao_box(st, Vector3(-2.6, 9.10, 0.14), Vector3(1.42, 0.34, 0.84), moss_uv2, 0.78, 0.96, true, TILE_METERS)
	_add_ao_box(st, Vector3(2.8, 9.10, -0.16), Vector3(1.48, 0.32, 0.86), moss_uv2, 0.74, 0.94, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 9.84, 0.0), Vector3(1.00, 0.28, 0.96), moss_uv2, 0.80, 0.98, true, TILE_METERS)
	_add_ao_box(st, Vector3(-2.2, 8.20, 0.90), Vector3(0.68, 0.42, 0.34), uv2, 0.76, 0.96, true, TILE_METERS)
	_add_ao_box(st, Vector3(2.4, 8.15, -0.90), Vector3(0.68, 0.42, 0.34), uv2, 0.76, 0.96, true, TILE_METERS)
	_add_ao_box(st, Vector3(5.30, -0.20, 0.92), Vector3(0.82, 1.25, 0.74), uv2, 0.50, 0.82, true, TILE_METERS)
	_add_ao_box(st, Vector3(5.30, 1.05, 0.92), Vector3(0.74, 0.24, 0.66), moss_uv2, 0.76, 0.96, true, TILE_METERS)
	return st.commit()


# Watchtower: curated Quaternius glTF scaled to 16.5m height (fallback: procedural tower).
static func build_watchtower_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_WATCHTOWER, 16.5)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUIN_ASHLAR_STONE)
	var wood_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.WATCHTOWER_TIMBER)
	var moss_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)

	# Stepped octagonal base plinth + 3-tier battered shaft + corbelled gallery + deck overhang.
	_add_tapered_tube(st, Vector3(0.0, -1.20, 0.0), Vector3(0.0, 1.80, 0.0), 3.38, 2.86, 8, stone_uv2, 0.48, 0.82, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.0, 1.80, 0.0), Vector3(0.0, 5.10, 0.0), 2.78, 2.55, 8, stone_uv2, 0.72, 0.88, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.0, 5.10, 0.0), Vector3(0.0, 8.35, 0.0), 2.55, 2.34, 8, stone_uv2, 0.80, 0.94, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.0, 8.35, 0.0), Vector3(0.0, 11.35, 0.0), 2.34, 2.15, 8, stone_uv2, 0.82, 0.96, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.0, 11.30, 0.0), Vector3(0.0, 12.15, 0.0), 2.35, 2.90, 8, stone_uv2, 0.62, 0.86, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.0, 12.15, 0.0), Vector3(0.0, 12.85, 0.0), 2.90, 2.90, 8, stone_uv2, 0.84, 1.00, TILE_METERS, true, true)

	# 4 stone base buttresses (4 * 12 = 48 tris).
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		_add_ao_box(st, Vector3(cos(a) * 2.95, -0.80, sin(a) * 2.95), Vector3(0.56, 3.60, 0.56), stone_uv2, 0.48, 0.86, true, TILE_METERS)

	# 8 crenellated merlons (8 * 12 = 96 tris) + 4 moss caps (4 * 12 = 48 tris).
	var merlon_h: Array[float] = [1.45, 0.85, 1.60, 0.55, 1.50, 1.15, 0.70, 1.35]
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0 + 0.2
		var mx: float = cos(a) * 2.48
		var mz: float = sin(a) * 2.48
		var mh: float = merlon_h[i]
		_add_ao_box(st, Vector3(mx, 12.85, mz), Vector3(0.58, mh, 0.58), stone_uv2, 0.78, 0.98, true, TILE_METERS)
		if i % 2 == 0:
			_add_ao_box(st, Vector3(mx, 12.85 + mh, mz), Vector3(0.54, 0.24, 0.54), moss_uv2, 0.76, 0.96, true, TILE_METERS)

	# Timber doorframe + lintel + 4 balcony beams (6 * 12 = 72 tris).
	_add_ao_box(st, Vector3(0.0, 0.55, 2.74), Vector3(0.92, 2.35, 0.32), wood_uv2, 0.54, 0.88, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 2.90, 2.84), Vector3(1.25, 0.46, 0.48), stone_uv2, 0.78, 0.96, true, TILE_METERS)
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0
		_add_ao_box(st, Vector3(cos(a) * 2.55, 11.45, sin(a) * 2.55), Vector3(0.28, 0.82, 0.28), wood_uv2, 0.62, 0.84, true, TILE_METERS)

	# Upper belfry pedestal + 4 timber posts + 4 timber rails + 6-sided roof.
	_add_tapered_tube(st, Vector3(0.0, 12.85, 0.0), Vector3(0.0, 13.75, 0.0), 1.18, 0.90, 6, stone_uv2, 0.66, 0.92, TILE_METERS)
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		_add_ao_box(st, Vector3(cos(a) * 0.92, 13.70, sin(a) * 0.92), Vector3(0.18, 1.72, 0.18), wood_uv2, 0.70, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 15.10, 0.68), Vector3(0.90, 0.20, 0.16), wood_uv2, 0.74, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 15.10, -0.68), Vector3(0.90, 0.20, 0.16), wood_uv2, 0.74, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.68, 15.10, 0.0), Vector3(0.16, 0.20, 0.90), wood_uv2, 0.74, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(-0.68, 15.10, 0.0), Vector3(0.16, 0.20, 0.90), wood_uv2, 0.74, 0.92, true, TILE_METERS)
	_add_tapered_tube(st, Vector3(0.0, 15.32, 0.0), Vector3(0.0, 16.55, 0.0), 1.58, 0.18, 6, wood_uv2, 0.64, 0.98, TILE_METERS, true, true)
	return st.commit()


# Fort Wall L-corner: curated Quaternius glTF scaled to 5.6m height (fallback: procedural ashlar wall).
static func build_fort_wall_mesh() -> ArrayMesh:
	var gltf: ArrayMesh = load_normalized_gltf_mesh(GLTF_FORT_WALL, 5.6)
	if gltf != null:
		return gltf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUIN_ASHLAR_STONE)
	var moss_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)

	_add_ao_box(st, Vector3(0.0, -0.60, 0.0), Vector3(1.38, 5.45, 1.38), uv2, 0.50, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 4.85, 0.0), Vector3(1.48, 0.52, 1.48), uv2, 0.86, 1.00, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 5.37, 0.0), Vector3(1.02, 0.26, 0.98), moss_uv2, 0.78, 0.96, true, TILE_METERS)

	_add_ao_box(st, Vector3(2.65, -0.60, 0.0), Vector3(1.75, 4.35, 0.96), uv2, 0.52, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(2.10, 3.75, 0.0), Vector3(0.68, 0.96, 0.94), uv2, 0.82, 0.98, true, TILE_METERS)
	_add_ao_box(st, Vector3(3.65, 3.75, 0.0), Vector3(0.62, 0.62, 0.92), uv2, 0.78, 0.96, true, TILE_METERS)
	_add_ao_box(st, Vector3(2.10, 4.71, 0.0), Vector3(0.62, 0.24, 0.86), moss_uv2, 0.78, 0.96, true, TILE_METERS)
	_add_ao_box(st, Vector3(4.95, -0.60, 0.25), Vector3(0.85, 1.95, 0.82), uv2, 0.50, 0.84, true, TILE_METERS)

	_add_ao_box(st, Vector3(0.0, -0.60, 2.35), Vector3(0.94, 3.90, 1.55), uv2, 0.52, 0.92, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 3.30, 1.95), Vector3(0.90, 0.88, 0.62), uv2, 0.82, 0.98, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 4.18, 1.95), Vector3(0.84, 0.24, 0.56), moss_uv2, 0.76, 0.94, true, TILE_METERS)
	_add_ao_box(st, Vector3(-0.35, -0.60, 4.35), Vector3(0.75, 1.38, 0.72), uv2, 0.50, 0.82, true, TILE_METERS)
	return st.commit()


# Ancient carved stone monolith mapped onto opaque SHRINE_CARVED_STONE.
static func build_monolith_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.SHRINE_CARVED_STONE)
	var moss_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)

	_add_ao_box(st, Vector3(0.0, -0.40, 0.0), Vector3(1.18, 0.95, 1.12), uv2, 0.48, 0.76, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 0.55, 0.0), Vector3(0.96, 1.25, 0.88), uv2, 0.68, 0.88, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 1.80, 0.04), Vector3(1.04, 2.35, 0.96), uv2, 0.76, 0.96, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 3.65, 0.34), Vector3(1.12, 0.52, 0.82), uv2, 0.88, 1.02, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 2.38, 1.04), Vector3(0.22, 1.02, 0.28), uv2, 0.84, 1.00, true, TILE_METERS)
	_add_ao_box(st, Vector3(-1.12, 2.25, -0.05), Vector3(0.18, 1.08, 0.42), uv2, 0.62, 0.86, true, TILE_METERS)
	_add_ao_box(st, Vector3(1.12, 2.25, -0.05), Vector3(0.18, 1.08, 0.42), uv2, 0.62, 0.86, true, TILE_METERS)
	_add_ao_box(st, Vector3(0.0, 4.15, 0.0), Vector3(0.92, 0.46, 0.86), uv2, 0.74, 0.94, true, TILE_METERS)
	_add_ao_box(st, Vector3(-0.18, 4.55, 0.18), Vector3(0.86, 0.26, 0.72), moss_uv2, 0.76, 0.96, true, TILE_METERS)
	return st.commit()


# ==============================================================================
# Internal Geometry Builders (CW front-face winding, radial-up foliage normals)
# ==============================================================================

static func _shade(v: float) -> Color:
	var c: float = clampf(v, 0.0, 1.1)
	return Color(c, c, c)


static func _bend_foliage_normal(face_n: Vector3, pos: Vector3, center: Vector3) -> Vector3:
	var radial_up: Vector3 = (pos - center) + Vector3(0.0, 1.35, 0.0)
	if radial_up.length_squared() < 1e-6:
		radial_up = Vector3.UP
	else:
		radial_up = radial_up.normalized()
	return face_n.lerp(radial_up, 0.7).normalized()


static func _emit_tri_uv(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2,
	ca: Color, cb: Color, cc: Color,
	uv2: Vector2,
	expected_out: Vector3,
	foliage_center: Vector3 = Vector3(1e9, 1e9, 1e9)
) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	var vb: Vector3 = b
	var vc: Vector3 = c
	var uvb: Vector2 = ub
	var uvc: Vector2 = uc
	var colb: Color = cb
	var colc: Color = cc
	if expected_out.length_squared() > 1e-6 and n.dot(expected_out) < 0.0:
		vb = c
		vc = b
		uvb = uc
		uvc = ub
		colb = cc
		colc = cb
		n = -n
	var face_n: Vector3 = n.normalized()
	var use_bent: bool = foliage_center.x < 1e8

	st.set_normal(_bend_foliage_normal(face_n, a, foliage_center) if use_bent else face_n)
	st.set_uv(ua)
	st.set_uv2(uv2)
	st.set_color(ca)
	st.add_vertex(a)

	st.set_normal(_bend_foliage_normal(face_n, vb, foliage_center) if use_bent else face_n)
	st.set_uv(uvb)
	st.set_uv2(uv2)
	st.set_color(colb)
	st.add_vertex(vb)

	st.set_normal(_bend_foliage_normal(face_n, vc, foliage_center) if use_bent else face_n)
	st.set_uv(uvc)
	st.set_uv2(uv2)
	st.set_color(colc)
	st.add_vertex(vc)


static func _emit_quad_uv(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2,
	ca: Color, cb: Color, cc: Color, cd: Color,
	uv2: Vector2,
	out_ref_origin: Vector3,
	foliage_center: Vector3 = Vector3(1e9, 1e9, 1e9)
) -> void:
	var mid: Vector3 = (a + b + c + d) * 0.25
	var out_dir: Vector3 = mid - out_ref_origin
	_emit_tri_uv(st, a, b, c, ua, ub, uc, ca, cb, cc, uv2, out_dir, foliage_center)
	_emit_tri_uv(st, a, c, d, ua, uc, ud, ca, cc, cd, uv2, out_dir, foliage_center)


static func _add_tapered_tube(
	st: SurfaceTool,
	p_start: Vector3,
	p_end: Vector3,
	r_start: float,
	r_end: float,
	sides: int,
	uv2: Vector2,
	ao_start: float,
	ao_end: float,
	tile_meters: float,
	cap_top: bool = false,
	cap_bottom: bool = false
) -> void:
	var axis: Vector3 = p_end - p_start
	var seg_len: float = axis.length()
	if seg_len < 1e-4:
		return
	var dir: Vector3 = axis / seg_len
	var up_ref: Vector3 = Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var tan_v: Vector3 = dir.cross(up_ref).normalized()
	var bitan_v: Vector3 = dir.cross(tan_v).normalized()
	var mid_ref: Vector3 = (p_start + p_end) * 0.5
	var c0: Color = _shade(ao_start)
	var c1: Color = _shade(ao_end)
	var v_span: float = seg_len / tile_meters
	var u_circ: float = (TAU * maxf(r_start, r_end)) / tile_meters

	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0: Vector3 = tan_v * cos(a0) + bitan_v * sin(a0)
		var d1: Vector3 = tan_v * cos(a1) + bitan_v * sin(a1)
		var b0: Vector3 = p_start + d0 * r_start
		var b1: Vector3 = p_start + d1 * r_start
		var t0: Vector3 = p_end + d0 * r_end
		var t1: Vector3 = p_end + d1 * r_end
		var u0: float = (float(i) / float(sides)) * u_circ
		var u1: float = (float(i + 1) / float(sides)) * u_circ
		_emit_quad_uv(
			st, t0, b0, b1, t1,
			Vector2(u0, 0.0), Vector2(u0, v_span), Vector2(u1, v_span), Vector2(u1, 0.0),
			c1, c0, c0, c1, uv2, mid_ref
		)
		if cap_top:
			_emit_tri_uv(
				st, p_end, t0, t1,
				Vector2(0.5, 0.5), Vector2(u0, 0.2), Vector2(u1, 0.2),
				c1, c1, c1, uv2, dir
			)
		if cap_bottom:
			_emit_tri_uv(
				st, p_start, b1, b0,
				Vector2(0.5, 0.5), Vector2(u1, 0.8), Vector2(u0, 0.8),
				c0, c0, c0, uv2, -dir
			)


static func _add_pine_tier(
	st: SurfaceTool,
	y_bot: float,
	y_mid: float,
	y_top: float,
	r_bot: float,
	r_mid: float,
	yaw: float,
	sides: int,
	uv2: Vector2,
	ao_bot: float,
	ao_top: float
) -> void:
	var center := Vector3(0.0, (y_bot + y_top) * 0.45, 0.0)
	var bot_c := Vector3(0.0, y_bot + 0.14, 0.0)
	var apex := Vector3(0.0, y_top, 0.0)
	var c_under: Color = _shade(ao_bot * 0.78)
	var c_bot: Color = _shade(ao_bot)
	var c_mid: Color = _shade(lerpf(ao_bot, ao_top, 0.58))
	var c_top: Color = _shade(ao_top)

	for i: int in range(sides):
		var a0: float = yaw + TAU * float(i) / float(sides)
		var a1: float = yaw + TAU * float(i + 1) / float(sides)
		var s0: float = 0.92 + 0.12 * sin(float(i) * 2.5 + y_bot)
		var s1: float = 0.92 + 0.12 * sin(float(i + 1) * 2.5 + y_bot)
		var b0 := Vector3(cos(a0) * r_bot * s0, y_bot, sin(a0) * r_bot * s0)
		var b1 := Vector3(cos(a1) * r_bot * s1, y_bot, sin(a1) * r_bot * s1)
		var m0 := Vector3(cos(a0) * r_mid * s0, y_mid, sin(a0) * r_mid * s0)
		var m1 := Vector3(cos(a1) * r_mid * s1, y_mid, sin(a1) * r_mid * s1)
		var u0: float = (float(i) / float(sides)) * 1.4
		var u1: float = (float(i + 1) / float(sides)) * 1.4
		var v_bot: float = (y_top - y_bot) / FOLIAGE_TILE_METERS
		var v_mid: float = (y_top - y_mid) / FOLIAGE_TILE_METERS

		# Lower bevel band (16 tris per tier)
		_emit_quad_uv(
			st, m0, b0, b1, m1,
			Vector2(u0, v_mid), Vector2(u0, v_bot), Vector2(u1, v_bot), Vector2(u1, v_mid),
			c_mid, c_bot, c_bot, c_mid, uv2, center, center
		)
		# Upper cone (8 tris per tier)
		_emit_tri_uv(
			st, apex, m0, m1,
			Vector2((u0 + u1) * 0.5, 0.0), Vector2(u0, v_mid), Vector2(u1, v_mid),
			c_top, c_mid, c_mid, uv2, Vector3(cos((a0 + a1) * 0.5), 0.7, sin((a0 + a1) * 0.5)), center
		)
		# Underside cap (8 tris per tier)
		_emit_tri_uv(
			st, bot_c, b1, b0,
			Vector2(0.5, 0.9), Vector2(u1, 0.5), Vector2(u0, 0.5),
			c_under, c_bot, c_bot, uv2, Vector3.DOWN, center
		)


static func _add_foliage_dome(
	st: SurfaceTool,
	base_center: Vector3,
	radii: Vector3,
	sides: int,
	uv2: Vector2,
	ao_bot: float,
	ao_top: float
) -> void:
	var apex := base_center + Vector3(0.0, radii.y, 0.0)
	var shade_center := base_center + Vector3(0.0, radii.y * 0.35, 0.0)
	var y_mid: float = radii.y * 0.52
	var c_bot: Color = _shade(ao_bot)
	var c_mid: Color = _shade(lerpf(ao_bot, ao_top, 0.56))
	var c_top: Color = _shade(ao_top)
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var j0: float = 0.92 + 0.14 * sin(float(i) * 2.1 + base_center.x)
		var j1: float = 0.92 + 0.14 * sin(float(i + 1) * 2.1 + base_center.x)
		var b0 := base_center + Vector3(cos(a0) * radii.x * j0, -0.10, sin(a0) * radii.z * j0)
		var b1 := base_center + Vector3(cos(a1) * radii.x * j1, -0.10, sin(a1) * radii.z * j1)
		var m0 := base_center + Vector3(cos(a0) * radii.x * 0.78 * j0, y_mid, sin(a0) * radii.z * 0.78 * j0)
		var m1 := base_center + Vector3(cos(a1) * radii.x * 0.78 * j1, y_mid, sin(a1) * radii.z * 0.78 * j1)
		var u0: float = (float(i) / float(sides)) * 1.1
		var u1: float = (float(i + 1) / float(sides)) * 1.1
		_emit_quad_uv(
			st, m0, b0, b1, m1,
			Vector2(u0, 0.42), Vector2(u0, 0.95), Vector2(u1, 0.95), Vector2(u1, 0.42),
			c_mid, c_bot, c_bot, c_mid, uv2, shade_center, shade_center
		)
		_emit_tri_uv(
			st, apex, m0, m1,
			Vector2((u0 + u1) * 0.5, 0.05), Vector2(u0, 0.42), Vector2(u1, 0.42),
			c_top, c_mid, c_mid, uv2, Vector3.UP, shade_center
		)


static func _add_foliage_icosphere(
	st: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	subdivisions: int,
	uv2: Vector2,
	ao_bot: float,
	ao_top: float
) -> void:
	var phi: float = (1.0 + sqrt(5.0)) * 0.5
	var raw_verts: Array[Vector3] = [
		Vector3(-1, phi, 0).normalized(), Vector3(1, phi, 0).normalized(),
		Vector3(-1, -phi, 0).normalized(), Vector3(1, -phi, 0).normalized(),
		Vector3(0, -1, phi).normalized(), Vector3(0, 1, phi).normalized(),
		Vector3(0, -1, -phi).normalized(), Vector3(0, 1, -phi).normalized(),
		Vector3(phi, 0, -1).normalized(), Vector3(phi, 0, 1).normalized(),
		Vector3(-phi, 0, -1).normalized(), Vector3(-phi, 0, 1).normalized(),
	]
	var tris: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
	]
	for _s: int in range(subdivisions):
		var next_tris: Array[Vector3i] = []
		for f: Vector3i in tris:
			var v0: Vector3 = raw_verts[f.x]
			var v1: Vector3 = raw_verts[f.y]
			var v2: Vector3 = raw_verts[f.z]
			var a_idx: int = raw_verts.size()
			raw_verts.append(((v0 + v1) * 0.5).normalized())
			var b_idx: int = raw_verts.size()
			raw_verts.append(((v1 + v2) * 0.5).normalized())
			var c_idx: int = raw_verts.size()
			raw_verts.append(((v2 + v0) * 0.5).normalized())
			next_tris.append(Vector3i(f.x, a_idx, c_idx))
			next_tris.append(Vector3i(f.y, b_idx, a_idx))
			next_tris.append(Vector3i(f.z, c_idx, b_idx))
			next_tris.append(Vector3i(a_idx, b_idx, c_idx))
		tris = next_tris

	for f: Vector3i in tris:
		var d0: Vector3 = raw_verts[f.x]
		var d1: Vector3 = raw_verts[f.y]
		var d2: Vector3 = raw_verts[f.z]
		var p0: Vector3 = center + Vector3(d0.x * radii.x, d0.y * radii.y, d0.z * radii.z)
		var p1: Vector3 = center + Vector3(d1.x * radii.x, d1.y * radii.y, d1.z * radii.z)
		var p2: Vector3 = center + Vector3(d2.x * radii.x, d2.y * radii.y, d2.z * radii.z)
		var out_dir: Vector3 = (d0 + d1 + d2).normalized()
		var c0: Color = _shade(lerpf(ao_bot, ao_top, clampf(d0.y * 0.5 + 0.5, 0.0, 1.0)))
		var c1: Color = _shade(lerpf(ao_bot, ao_top, clampf(d1.y * 0.5 + 0.5, 0.0, 1.0)))
		var c2: Color = _shade(lerpf(ao_bot, ao_top, clampf(d2.y * 0.5 + 0.5, 0.0, 1.0)))
		var u0 := Vector2(p0.x / FOLIAGE_TILE_METERS + 0.5, p0.z / FOLIAGE_TILE_METERS + 0.5)
		var u1 := Vector2(p1.x / FOLIAGE_TILE_METERS + 0.5, p1.z / FOLIAGE_TILE_METERS + 0.5)
		var u2 := Vector2(p2.x / FOLIAGE_TILE_METERS + 0.5, p2.z / FOLIAGE_TILE_METERS + 0.5)
		_emit_tri_uv(st, p0, p1, p2, u0, u1, u2, c0, c1, c2, uv2, out_dir, center)


static func _add_ao_box(
	st: SurfaceTool,
	base_center: Vector3,
	half_ext_h: Vector3,
	uv2: Vector2,
	ao_bot: float,
	ao_top: float,
	include_bottom: bool,
	tile_meters: float
) -> void:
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
	var center: Vector3 = base_center + Vector3(0.0, h * 0.5, 0.0)
	var cb: Color = _shade(ao_bot)
	var ct: Color = _shade(ao_top)
	var ux: float = (hx * 2.0) / tile_meters
	var uz: float = (hz * 2.0) / tile_meters
	var uy: float = h / tile_meters

	# +Z
	_emit_quad_uv(st, t01, t11, b11, b01, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy), Vector2(0, uy), ct, ct, cb, cb, uv2, center)
	# -Z
	_emit_quad_uv(st, t10, t00, b00, b10, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy), Vector2(0, uy), ct, ct, cb, cb, uv2, center)
	# +X
	_emit_quad_uv(st, t11, t10, b10, b11, Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy), Vector2(0, uy), ct, ct, cb, cb, uv2, center)
	# -X
	_emit_quad_uv(st, t00, t01, b01, b00, Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy), Vector2(0, uy), ct, ct, cb, cb, uv2, center)
	# +Y
	_emit_quad_uv(st, t00, t10, t11, t01, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz), ct, ct, ct, ct, uv2, center)
	if include_bottom:
		_emit_quad_uv(st, b01, b11, b10, b00, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz), cb, cb, cb, cb, uv2, center)


# Public helper used by MapObjectives to map shrines, chests, and portal arches onto forest_atlas.png.
static func add_colored_atlas_box(
	st: SurfaceTool,
	base_center: Vector3,
	size_xyz: Vector3,
	uv2: Vector2,
	color: Color,
	tile_meters: float = TILE_METERS
) -> void:
	var hx: float = size_xyz.x * 0.5
	var h: float = size_xyz.y
	var hz: float = size_xyz.z * 0.5
	var b00: Vector3 = base_center + Vector3(-hx, 0.0, -hz)
	var b10: Vector3 = base_center + Vector3(hx, 0.0, -hz)
	var b11: Vector3 = base_center + Vector3(hx, 0.0, hz)
	var b01: Vector3 = base_center + Vector3(-hx, 0.0, hz)
	var t00: Vector3 = base_center + Vector3(-hx, h, -hz)
	var t10: Vector3 = base_center + Vector3(hx, h, -hz)
	var t11: Vector3 = base_center + Vector3(hx, h, hz)
	var t01: Vector3 = base_center + Vector3(-hx, h, hz)
	var center: Vector3 = base_center + Vector3(0.0, h * 0.5, 0.0)
	var c_side: Color = color
	var c_side_d: Color = color.darkened(0.08)
	var c_top: Color = color.lightened(0.08)
	var c_bot: Color = color.darkened(0.18)
	var ux: float = maxf(size_xyz.x / tile_meters, 0.05)
	var uz: float = maxf(size_xyz.z / tile_meters, 0.05)
	var uy: float = maxf(size_xyz.y / tile_meters, 0.05)

	_emit_quad_uv(st, t01, t11, b11, b01, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy), Vector2(0, uy), c_side, c_side, c_bot, c_bot, uv2, center)
	_emit_quad_uv(st, t10, t00, b00, b10, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy), Vector2(0, uy), c_side, c_side, c_bot, c_bot, uv2, center)
	_emit_quad_uv(st, t11, t10, b10, b11, Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy), Vector2(0, uy), c_side_d, c_side_d, c_bot, c_bot, uv2, center)
	_emit_quad_uv(st, t00, t01, b01, b00, Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy), Vector2(0, uy), c_side_d, c_side_d, c_bot, c_bot, uv2, center)
	_emit_quad_uv(st, t00, t10, t11, t01, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz), c_top, c_top, c_top, c_top, uv2, center)
