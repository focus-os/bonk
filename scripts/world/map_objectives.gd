class_name MapObjectives
extends Node3D

signal shrine_completed(shrine_index: int, world_pos: Vector3)
signal shrine_progress_changed(active: bool, progress: float)
signal chest_opened(chest_index: int, world_pos: Vector3, cost_paid: int)
signal objectives_spawned(summary: Dictionary)
signal boss_portal_discovered(world_pos: Vector3)
signal boss_summon_requested(world_pos: Vector3)
signal stage_extract_requested()
signal boss_curse_activated(world_pos: Vector3)
signal greed_shrine_activated(world_pos: Vector3)
signal moai_shrine_activated(world_pos: Vector3)
signal shady_guy_activated(vendor_idx: int, vendor_rarity: int, world_pos: Vector3)
signal magnet_shrine_activated(world_pos: Vector3)
signal challenge_shrine_activated(world_pos: Vector3)
signal microwave_activated(microwave_idx: int, rarity: int, uses_left: int, world_pos: Vector3)

enum PortalState { HIDDEN, DISCOVERED, BOSS_ACTIVE, PORTAL_OPEN_OVERTIME }

enum ExtraKind {
	GREED = 0,
	MOAI = 1,
	SHADY_GUY = 2,
	MAGNET = 3,
	CHALLENGE = 4,
	MICROWAVE = 5,
}

const SHRINE_RING_SHADER_PATH: String = "res://scripts/shaders/shrine_ring.gdshader"
const SHRINE_GLTF_PATH: String = "res://assets/models/world/props/BookStand.gltf"
const CHEST_GLTF_PATH: String = "res://assets/models/world/props/Chest_Wood.gltf"

const SHRINE_COLOR_BEACON := Color(0.25, 0.95, 1.0, 0.44)
const SHRINE_COLOR_CRYSTAL_ON := Color(0.25, 0.95, 1.0, 1.0)
const SHRINE_COLOR_CRYSTAL_OFF := Color(1.0, 0.84, 0.18, 1.0)
const CURSE_COLOR_CRYSTAL_ON := Color(1.0, 0.16, 0.22, 1.0)
const PORTAL_COLOR_HIDDEN := Color(0.86, 0.16, 0.20, 0.30)
const PORTAL_COLOR_DISCOVERED := Color(0.98, 0.24, 0.22, 0.48)
const PORTAL_COLOR_BOSS := Color(1.0, 0.16, 0.18, 0.62)
const PORTAL_COLOR_OVERTIME := Color(0.34, 0.98, 0.88, 0.68)
const CHEST_COLOR_AFFORD := Color(1.0, 0.88, 0.28, 1.0)
const CHEST_COLOR_LOCKED := Color(1.0, 0.48, 0.42, 1.0)

const EXTRA_COLOR_GREED := Color(1.0, 0.84, 0.18, 1.0)
const EXTRA_COLOR_MOAI := Color(0.22, 0.95, 0.48, 1.0)
const EXTRA_COLOR_SHADY := Color(0.76, 0.32, 1.0, 1.0)
const EXTRA_COLOR_MAGNET := Color(0.25, 0.55, 1.0, 1.0)
const EXTRA_COLOR_CHALLENGE := Color(0.98, 0.28, 0.90, 1.0)
const EXTRA_COLOR_MICROWAVE := Color(1.0, 0.48, 0.12, 1.0)

const EXTRA_PILLAR_TINT_GREED := Color(0.95, 0.64, 0.38, 1.0)
const EXTRA_PILLAR_TINT_MOAI := Color(0.62, 0.84, 0.82, 1.0)
const EXTRA_PILLAR_TINT_SHADY := Color(0.96, 0.90, 0.68, 1.0)
const EXTRA_PILLAR_TINT_MAGNET := Color(0.58, 0.90, 0.98, 1.0)
const EXTRA_PILLAR_TINT_CHALLENGE := Color(0.88, 0.46, 0.82, 1.0)
const EXTRA_PILLAR_TINT_MICROWAVE := Color(0.68, 0.92, 0.54, 1.0)

const GREED_SHRINE_COUNT: int = 8
const MOAI_SHRINE_COUNT: int = 3
const SHADY_GUY_COUNT: int = 3
const MAGNET_SHRINE_COUNT: int = 3
const CHALLENGE_SHRINE_COUNT: int = 2
const MICROWAVE_COUNT: int = 2
const EXTRA_INTERACT_DIST: float = 6.5

const PORTAL_HIDDEN_LABEL: String = "???"
const PORTAL_DORMANT_LABEL: String = "Boss Portal — Ready"
const PORTAL_ACTIVE_LABEL: String = "ELDER BARK SUMMONED"
const PORTAL_OVERTIME_LABEL: String = "EXTRACTION PORTAL — READY"

const PORTAL_HIDDEN_BEACON_DIST: float = 75.0
const PORTAL_DISCOVER_DIST: float = 48.0
const PORTAL_INTERACT_DIST: float = 7.5
const BOSS_CURSE_SHRINE_COUNT: int = 2
const CURSE_INTERACT_DIST: float = 6.5

const SHRINE_DOME_RADIUS: float = 9.0
const SHRINE_LEAVE_GRACE_SEC: float = 2.5
const SHRINE_GENTLE_DECAY_RATE: float = 0.15
const SHRINE_MOMENTUM_SPEED: float = 15.0
const SHRINE_MOMENTUM_BONUS: float = 1.25

var spawner := ObjectiveSpawner.new()
var _rng := RandomNumberGenerator.new()

var _shrines: Array[Dictionary] = []
var _curse_shrines: Array[Dictionary] = []
var _chests: Array[Dictionary] = []
var _extras: Array[Dictionary] = []
var _boss_portal: Dictionary = {}
var _portal_state: int = PortalState.HIDDEN
var _chests_opened: int = 0
var _active_shrine_idx: int = -1
var _elapsed: float = 0.0
var _last_reported_progress: float = -1.0
var _last_reported_active: bool = false

# Shared low-draw-call materials (zero dynamic OmniLight3Ds).
var _stone_mat: Material
var _beacon_mat: ShaderMaterial
var _portal_beacon_mat: ShaderMaterial
var _curse_crystal_mat: StandardMaterial3D
var _extra_icon_mat: StandardMaterial3D
var _burst_ring_mat: StandardMaterial3D
var _chest_wood_mat: Material
var _chest_gleam_mat: StandardMaterial3D
var _portal_veil_mat: StandardMaterial3D
var _shrine_ring_shader: Shader

var _shrine_stone_mesh: ArrayMesh
var _curse_pillar_mesh: ArrayMesh
var _curse_diamond_mesh: ArrayMesh
var _extra_pedestal_mesh: ArrayMesh
var _extra_icon_mesh: ArrayMesh
var _beacon_mesh: ArrayMesh
var _ring_quad_mesh: PlaneMesh
var _chest_base_mesh: ArrayMesh
var _chest_lid_mesh: ArrayMesh
var _portal_arch_mesh: ArrayMesh
var _portal_veil_mesh: PlaneMesh
var _burst_mesh: ArrayMesh

var _shrine_gltf_mesh: ArrayMesh
var _chest_gltf_mesh: ArrayMesh
var _spawned_root: Node3D
var _extra_icon_mm: MultiMesh = null
var _chest_base_mm: MultiMesh = null
var _burst_effects: Array[Dictionary] = []
var _shrine_pillar_xforms: Array[Transform3D] = []
var _curse_pillar_xforms: Array[Transform3D] = []
var _chest_base_xforms: Array[Transform3D] = []
var _extra_pillar_xforms: Array[Transform3D] = []
var _extra_pillar_colors: Array[Color] = []
var _extra_icon_colors: Array[Color] = []


func _ready() -> void:
	_build_shared_assets()


func _build_shared_assets() -> void:
	if _stone_mat != null:
		return

	_stone_mat = Ps1PropMeshes.get_shared_material()
	_chest_wood_mat = _stone_mat

	var beacon_shader := Shader.new()
	beacon_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform vec4 beacon_color : source_color = vec4(0.24, 1.0, 0.90, 0.62);

void fragment() {
	ALBEDO = beacon_color.rgb * COLOR.rgb * 1.35;
	ALPHA = clamp(beacon_color.a * COLOR.a * 1.25, 0.0, 1.0);
}
"""
	_beacon_mat = ShaderMaterial.new()
	_beacon_mat.shader = beacon_shader
	_beacon_mat.set_shader_parameter("beacon_color", Color(0.18, 1.0, 0.86, 0.64))

	_portal_beacon_mat = ShaderMaterial.new()
	_portal_beacon_mat.shader = beacon_shader
	_portal_beacon_mat.set_shader_parameter("beacon_color", Color(0.95, 0.28, 0.24, 0.22))

	_curse_crystal_mat = StandardMaterial3D.new()
	_curse_crystal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_curse_crystal_mat.albedo_color = CURSE_COLOR_CRYSTAL_ON

	_extra_icon_mat = StandardMaterial3D.new()
	_extra_icon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_extra_icon_mat.vertex_color_use_as_albedo = true
	_extra_icon_mat.albedo_color = Color(1.0, 1.0, 1.0)

	_chest_gleam_mat = StandardMaterial3D.new()
	_chest_gleam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_chest_gleam_mat.albedo_color = Color(1.25, 0.92, 0.22)

	_portal_veil_mat = StandardMaterial3D.new()
	_portal_veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_portal_veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_portal_veil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_portal_veil_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_portal_veil_mat.albedo_color = Color(1.0, 0.20, 0.20, 0.46)

	_shrine_ring_shader = load(SHRINE_RING_SHADER_PATH) as Shader

	_shrine_gltf_mesh = _load_prop_gltf_mesh(SHRINE_GLTF_PATH, 2.4)
	_chest_gltf_mesh = _load_prop_gltf_mesh(CHEST_GLTF_PATH, 1.15)

	_shrine_stone_mesh = _shrine_gltf_mesh if _shrine_gltf_mesh != null else _build_shrine_pillar_mesh()
	_curse_pillar_mesh = _shrine_gltf_mesh if _shrine_gltf_mesh != null else _build_curse_pillar_mesh()
	_curse_diamond_mesh = _build_diamond_mesh(0.38, 0.70)
	_extra_pedestal_mesh = _shrine_gltf_mesh if _shrine_gltf_mesh != null else _build_extra_pedestal_mesh()
	_extra_icon_mesh = _build_diamond_mesh(0.46, 0.78)
	_beacon_mesh = _build_beacon_mesh()
	_ring_quad_mesh = PlaneMesh.new()
	_ring_quad_mesh.size = Vector2(ObjectiveConfig.SHRINE_RADIUS * 2.0, ObjectiveConfig.SHRINE_RADIUS * 2.0)

	_chest_base_mesh = _chest_gltf_mesh if _chest_gltf_mesh != null else _build_chest_base_mesh()
	_chest_lid_mesh = _build_chest_lid_mesh()

	_portal_arch_mesh = _build_portal_arch_mesh()
	_portal_veil_mesh = PlaneMesh.new()
	_portal_veil_mesh.size = Vector2(3.4, 4.7)
	_portal_veil_mesh.orientation = PlaneMesh.FACE_Z

	_burst_mesh = _build_burst_ring_mesh()
	_burst_ring_mat = StandardMaterial3D.new()
	_burst_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_burst_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_burst_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_burst_ring_mat.albedo_color = Color(0.20, 1.0, 0.92, 0.95)


func _load_prop_gltf_mesh(gltf_path: String, target_height: float) -> ArrayMesh:
	if not ResourceLoader.exists(gltf_path):
		return null
	var packed := load(gltf_path) as PackedScene
	if packed == null:
		return null
	var temp_root := packed.instantiate() as Node3D
	if temp_root == null:
		return null

	var entries: Array[Dictionary] = []
	_collect_gltf_meshes(temp_root, Transform3D.IDENTITY, entries)
	if entries.is_empty():
		temp_root.free()
		return null

	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var surface_batches: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var mi: MeshInstance3D = entry["mi"] as MeshInstance3D
		var xform: Transform3D = entry["xform"] as Transform3D
		var src_mesh: Mesh = mi.mesh
		if src_mesh == null:
			continue
		var surf_count: int = src_mesh.get_surface_count()
		for s: int in range(surf_count):
			var arrays: Array = src_mesh.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			for v: Vector3 in verts:
				var wv: Vector3 = xform * v
				min_v = min_v.min(wv)
				max_v = max_v.max(wv)
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				mat = src_mesh.surface_get_material(s)
			surface_batches.append({
				"arrays": arrays,
				"xform": xform,
				"mat": mat,
			})

	temp_root.free()
	if surface_batches.is_empty() or not min_v.is_finite() or not max_v.is_finite():
		return null

	var size_y: float = maxf(max_v.y - min_v.y, 0.001)
	var uni_scale: float = target_height / size_y
	var center_x: float = (min_v.x + max_v.x) * 0.5
	var center_z: float = (min_v.z + max_v.z) * 0.5
	var shift := Vector3(-center_x, -min_v.y, -center_z)

	var groups: Dictionary = {}
	var group_order: Array[String] = []
	for batch: Dictionary in surface_batches:
		var src_mat: Material = batch["mat"] as Material
		var base_mat: BaseMaterial3D = src_mat as BaseMaterial3D
		var tex: Texture2D = base_mat.albedo_texture if base_mat != null else null
		var src_col: Color = base_mat.albedo_color if base_mat != null else Color.WHITE
		var group_key: String
		if tex != null:
			group_key = "tex:%s" % (tex.resource_path if not tex.resource_path.is_empty() else str(tex.get_instance_id()))
		else:
			group_key = "notex"

		if not groups.has(group_key):
			var baked_mat: Material = null
			if src_mat != null:
				baked_mat = src_mat.duplicate() as Material
				if baked_mat is BaseMaterial3D:
					var bmat := baked_mat as BaseMaterial3D
					bmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
					bmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					bmat.normal_enabled = false
					bmat.normal_texture = null
					bmat.roughness_texture = null
					bmat.metallic_texture = null
					bmat.ao_enabled = false
					bmat.ao_texture = null
					bmat.metallic = 0.0
					bmat.roughness = 1.0
					bmat.vertex_color_use_as_albedo = true
					bmat.albedo_color = Color.WHITE
			groups[group_key] = {
				"mat": baked_mat,
				"verts": PackedVector3Array(),
				"norms": PackedVector3Array(),
				"uvs": PackedVector2Array(),
				"cols": PackedColorArray(),
				"indices": PackedInt32Array(),
				"has_uv": false,
			}
			group_order.append(group_key)

		var grp: Dictionary = groups[group_key] as Dictionary
		var g_verts: PackedVector3Array = grp["verts"]
		var g_norms: PackedVector3Array = grp["norms"]
		var g_uvs: PackedVector2Array = grp["uvs"]
		var g_cols: PackedColorArray = grp["cols"]
		var g_indices: PackedInt32Array = grp["indices"]
		var vert_offset: int = g_verts.size()

		var arrays: Array = batch["arrays"] as Array
		var xform: Transform3D = batch["xform"] as Transform3D
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var vcount: int = verts.size()
		if vcount == 0:
			continue

		var normal_basis: Basis = xform.basis.inverse().transposed()
		var has_norms: bool = (arrays.size() > Mesh.ARRAY_NORMAL and arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array and (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == vcount)
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if has_norms else PackedVector3Array()
		var has_uvs: bool = (arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array and (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == vcount)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if has_uvs else PackedVector2Array()
		var has_cols: bool = (arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] is PackedColorArray and (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size() == vcount)
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if has_cols else PackedColorArray()
		if has_uvs:
			grp["has_uv"] = true

		g_verts.resize(vert_offset + vcount)
		g_norms.resize(vert_offset + vcount)
		g_uvs.resize(vert_offset + vcount)
		g_cols.resize(vert_offset + vcount)
		for i: int in range(vcount):
			var dst_i: int = vert_offset + i
			g_verts[dst_i] = ((xform * verts[i]) + shift) * uni_scale
			g_norms[dst_i] = (normal_basis * norms[i]).normalized() if has_norms else Vector3.UP
			g_uvs[dst_i] = uvs[i] if has_uvs else Vector2.ZERO
			g_cols[dst_i] = (cols[i] * src_col) if has_cols else src_col

		var idx_start: int = g_indices.size()
		if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			var src_idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			g_indices.resize(idx_start + src_idx.size())
			for j: int in range(src_idx.size()):
				g_indices[idx_start + j] = src_idx[j] + vert_offset
		else:
			g_indices.resize(idx_start + vcount)
			for j: int in range(vcount):
				g_indices[idx_start + j] = vert_offset + j

		grp["verts"] = g_verts
		grp["norms"] = g_norms
		grp["uvs"] = g_uvs
		grp["cols"] = g_cols
		grp["indices"] = g_indices

	var out_mesh := ArrayMesh.new()
	for key: String in group_order:
		var grp: Dictionary = groups[key] as Dictionary
		var g_verts: PackedVector3Array = grp["verts"]
		if g_verts.is_empty():
			continue
		var merged_arrays: Array = []
		merged_arrays.resize(Mesh.ARRAY_MAX)
		merged_arrays[Mesh.ARRAY_VERTEX] = g_verts
		merged_arrays[Mesh.ARRAY_NORMAL] = grp["norms"]
		if bool(grp["has_uv"]):
			merged_arrays[Mesh.ARRAY_TEX_UV] = grp["uvs"]
		merged_arrays[Mesh.ARRAY_COLOR] = grp["cols"]
		merged_arrays[Mesh.ARRAY_INDEX] = grp["indices"]

		var surf_idx: int = out_mesh.get_surface_count()
		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merged_arrays)
		var baked_mat: Material = grp["mat"] as Material
		if baked_mat != null:
			out_mesh.surface_set_material(surf_idx, baked_mat)

	return out_mesh


func _collect_gltf_meshes(node: Node, parent_xform: Transform3D, out: Array[Dictionary]) -> void:
	var cur_xform: Transform3D = parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		out.append({"mi": node, "xform": cur_xform})
	for child: Node in node.get_children():
		_collect_gltf_meshes(child, cur_xform, out)


func spawn_all(arena: Node3D, player_spawn: Vector3, seed_val: int = 0) -> Dictionary:
	_build_shared_assets()
	_clear_spawned()

	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()

	_chests_opened = 0
	_portal_state = PortalState.HIDDEN
	_active_shrine_idx = -1
	_last_reported_progress = -1.0
	_last_reported_active = false
	spawner.reset_diagnostics()

	_spawned_root = Node3D.new()
	_spawned_root.name = "SpawnedObjectives"
	add_child(_spawned_root)

	var space_state: PhysicsDirectSpaceState3D = null
	var world: World3D = get_world_3d()
	if world != null:
		space_state = world.direct_space_state

	var all_placed_2d: Array[Vector2] = []

	# 1) Spawn Boss Portal FIRST on high-tier (T3-T4) flat plateau >= 155m from spawn.
	var portal_hits: Array[Dictionary] = spawner.sample_positions(
		space_state,
		arena,
		player_spawn,
		ObjectiveConfig.BOSS_PORTAL_COUNT,
		all_placed_2d,
		_rng,
		{
			"min_dist_from_spawn": ObjectiveConfig.PORTAL_MIN_DIST_FROM_SPAWN,
			"min_dist_between": ObjectiveConfig.MIN_DIST_BETWEEN_OBJECTIVES,
			"clearance_radius": ObjectiveConfig.PORTAL_CLEARANCE_RADIUS,
			"footprint_radius": ObjectiveConfig.PORTAL_FOOTPRINT_RADIUS,
			"prefer_highest": true,
			"highest_pool_size": 48,
			"require_flat_tile": true,
			"min_tier": 3,
			"cliff_margin": 6.5,
			"avoid_ramp_apron": true,
			"max_attempts": 4800,
		}
	)
	if not portal_hits.is_empty():
		var ph: Dictionary = portal_hits[0]
		var ppos: Vector3 = ph["position"]
		all_placed_2d.append(Vector2(ppos.x, ppos.z))
		_spawn_boss_portal(ppos, player_spawn)

	# 2) Spawn 10 Charge Shrines spaced cleanly across the 504m arena on flat non-ramp tiles.
	var shrine_hits: Array[Dictionary] = spawner.sample_positions(
		space_state,
		arena,
		player_spawn,
		ObjectiveConfig.CHARGE_SHRINE_COUNT,
		all_placed_2d,
		_rng,
		{
			"min_dist_from_spawn": ObjectiveConfig.MIN_DIST_FROM_SPAWN,
			"min_dist_between": ObjectiveConfig.MIN_DIST_BETWEEN_OBJECTIVES + 4.0,
			"clearance_radius": ObjectiveConfig.SHRINE_CLEARANCE_RADIUS,
			"footprint_radius": ObjectiveConfig.SHRINE_FOOTPRINT_RADIUS,
			"require_flat_tile": true,
			"cliff_margin": 6.5,
			"avoid_ramp_apron": true,
			"max_attempts": 4200,
		}
	)
	for si: int in range(shrine_hits.size()):
		var sh: Dictionary = shrine_hits[si]
		var spos: Vector3 = sh["position"]
		all_placed_2d.append(Vector2(spos.x, spos.z))
		_spawn_shrine(si, spos)

	# 2b) Spawn 2 Boss Curse Shrines on flat non-ramp tiles.
	var curse_hits: Array[Dictionary] = spawner.sample_positions(
		space_state,
		arena,
		player_spawn,
		BOSS_CURSE_SHRINE_COUNT,
		all_placed_2d,
		_rng,
		{
			"min_dist_from_spawn": 38.0,
			"min_dist_between": 40.0,
			"clearance_radius": ObjectiveConfig.SHRINE_CLEARANCE_RADIUS,
			"footprint_radius": ObjectiveConfig.SHRINE_FOOTPRINT_RADIUS,
			"require_flat_tile": true,
			"cliff_margin": 5.5,
			"avoid_ramp_apron": true,
			"max_attempts": 4200,
		}
	)
	for ki: int in range(curse_hits.size()):
		var kh: Dictionary = curse_hits[ki]
		var kpos: Vector3 = kh["position"]
		all_placed_2d.append(Vector2(kpos.x, kpos.z))
		_spawn_curse_shrine(ki, kpos)

	# 3) Spawn 18 Gold Chests spaced cleanly across the 504m arena on flat non-ramp tiles.
	var chest_hits: Array[Dictionary] = spawner.sample_positions(
		space_state,
		arena,
		player_spawn,
		ObjectiveConfig.GOLD_CHEST_COUNT,
		all_placed_2d,
		_rng,
		{
			"min_dist_from_spawn": 28.0,
			"min_dist_between": 30.0,
			"clearance_radius": ObjectiveConfig.CHEST_CLEARANCE_RADIUS,
			"footprint_radius": ObjectiveConfig.CHEST_FOOTPRINT_RADIUS,
			"require_flat_tile": true,
			"cliff_margin": 4.2,
			"avoid_ramp_apron": true,
			"max_attempts": 4200,
		}
	)
	for ci: int in range(chest_hits.size()):
		var ch: Dictionary = chest_hits[ci]
		var cpos: Vector3 = ch["position"]
		all_placed_2d.append(Vector2(cpos.x, cpos.z))
		_spawn_chest(ci, cpos, player_spawn)

	var chest_mat: Material = null if _chest_gltf_mesh != null else _chest_wood_mat
	if _shrine_gltf_mesh == null:
		_build_static_batch("ShrinePillars", _shrine_stone_mesh, _stone_mat, _shrine_pillar_xforms)
		_build_static_batch("CurseShrinePillars", _curse_pillar_mesh, _stone_mat, _curse_pillar_xforms)
	_chest_base_mm = _build_static_batch("ChestBases", _chest_base_mesh, chest_mat, _chest_base_xforms)

	# 4) Spawn remaining Forest Stage 1 interactables batched into 2 shared MultiMeshes (+2 draw calls total).
	_spawn_extra_type(space_state, arena, player_spawn, all_placed_2d, GREED_SHRINE_COUNT, ExtraKind.GREED, 26.0, 26.0)
	_spawn_extra_type(space_state, arena, player_spawn, all_placed_2d, MOAI_SHRINE_COUNT, ExtraKind.MOAI, 34.0, 42.0)
	_spawn_extra_type(space_state, arena, player_spawn, all_placed_2d, SHADY_GUY_COUNT, ExtraKind.SHADY_GUY, 32.0, 40.0)
	_spawn_extra_type(space_state, arena, player_spawn, all_placed_2d, MAGNET_SHRINE_COUNT, ExtraKind.MAGNET, 30.0, 40.0)
	_spawn_extra_type(space_state, arena, player_spawn, all_placed_2d, CHALLENGE_SHRINE_COUNT, ExtraKind.CHALLENGE, 38.0, 48.0)
	_spawn_extra_type(space_state, arena, player_spawn, all_placed_2d, MICROWAVE_COUNT, ExtraKind.MICROWAVE, 36.0, 46.0)
	_build_extra_batches()

	var summary: Dictionary = {
		"shrine_count": _shrines.size(),
		"shrine_positions": get_shrine_positions(),
		"curse_shrine_count": _curse_shrines.size(),
		"curse_shrine_positions": get_curse_shrine_positions(),
		"chest_count": _chests.size(),
		"chest_positions": get_chest_positions(),
		"extra_count": _extras.size(),
		"portal_count": 1 if not _boss_portal.is_empty() else 0,
		"portal_position": get_boss_portal_position(),
		"ray_hits": spawner.last_ray_hit_count,
		"slope_rejects": spawner.last_slope_rejects,
		"obstacle_rejects": spawner.last_obstacle_rejects,
		"footprint_rejects": spawner.last_footprint_rejects,
		"used_fallback": spawner.last_fallback_used,
	}
	objectives_spawned.emit(summary)
	return summary


func _spawn_extra_type(
	space_state: PhysicsDirectSpaceState3D,
	arena: Node3D,
	player_spawn: Vector3,
	all_placed_2d: Array[Vector2],
	count: int,
	kind: int,
	min_from_spawn: float,
	min_between: float
) -> void:
	var hits: Array[Dictionary] = spawner.sample_positions(
		space_state,
		arena,
		player_spawn,
		count,
		all_placed_2d,
		_rng,
		{
			"min_dist_from_spawn": min_from_spawn,
			"min_dist_between": min_between,
			"clearance_radius": ObjectiveConfig.SHRINE_CLEARANCE_RADIUS,
			"footprint_radius": ObjectiveConfig.CHEST_FOOTPRINT_RADIUS,
			"require_flat_tile": true,
			"cliff_margin": 4.5,
			"avoid_ramp_apron": true,
			"max_attempts": 3600,
		}
	)
	for i: int in range(hits.size()):
		var pos: Vector3 = hits[i]["position"]
		all_placed_2d.append(Vector2(pos.x, pos.z))
		_register_extra(kind, i, pos)


func _register_extra(kind: int, sub_idx: int, pos: Vector3) -> void:
	var rarity: int = BuildTypes.Rarity.COMMON
	var uses_left: int = 1
	var p_tint := Color.WHITE
	var i_col := Color.WHITE
	match kind:
		ExtraKind.GREED:
			p_tint = EXTRA_PILLAR_TINT_GREED
			i_col = EXTRA_COLOR_GREED
		ExtraKind.MOAI:
			p_tint = EXTRA_PILLAR_TINT_MOAI
			i_col = EXTRA_COLOR_MOAI
		ExtraKind.SHADY_GUY:
			rarity = _roll_shady_guy_rarity()
			p_tint = EXTRA_PILLAR_TINT_SHADY
			i_col = EXTRA_COLOR_SHADY
		ExtraKind.MAGNET:
			p_tint = EXTRA_PILLAR_TINT_MAGNET
			i_col = EXTRA_COLOR_MAGNET
		ExtraKind.CHALLENGE:
			p_tint = EXTRA_PILLAR_TINT_CHALLENGE
			i_col = EXTRA_COLOR_CHALLENGE
		ExtraKind.MICROWAVE:
			var spec: Vector2i = _roll_microwave_spec()
			rarity = spec.x
			uses_left = spec.y
			p_tint = EXTRA_PILLAR_TINT_MICROWAVE
			i_col = EXTRA_COLOR_MICROWAVE
	_extras.append({
		"kind": kind,
		"sub_idx": sub_idx,
		"position": pos,
		"used": false,
		"rarity": rarity,
		"uses_left": uses_left,
		"offers": [],
		"phase": _rng.randf_range(0.0, TAU),
	})
	_extra_pillar_xforms.append(Transform3D(Basis.IDENTITY, pos))
	_extra_pillar_colors.append(p_tint)
	_extra_icon_colors.append(i_col)


func _roll_shady_guy_rarity() -> int:
	# 53.3% C / 26.7% R / 13.3% E / 6.7% L
	var r: float = _rng.randf()
	if r < 0.533:
		return BuildTypes.Rarity.COMMON
	if r < 0.800:
		return BuildTypes.Rarity.RARE
	if r < 0.933:
		return BuildTypes.Rarity.EPIC
	return BuildTypes.Rarity.LEGENDARY


func _roll_microwave_spec() -> Vector2i:
	# 75% C [3 uses] / 15% R [2] / 7.5% E [2] / 2.5% L [1]
	var r: float = _rng.randf()
	if r < 0.750:
		return Vector2i(BuildTypes.Rarity.COMMON, 3)
	if r < 0.900:
		return Vector2i(BuildTypes.Rarity.RARE, 2)
	if r < 0.975:
		return Vector2i(BuildTypes.Rarity.EPIC, 2)
	return Vector2i(BuildTypes.Rarity.LEGENDARY, 1)


func _build_extra_batches() -> void:
	if _spawned_root == null:
		return
	var n: int = _extra_pillar_xforms.size()

	# Batch 1: ONE shared static pedestal MultiMesh (+1 draw call for all 7 shrine types when glTF is loaded).
	if _shrine_gltf_mesh != null:
		var all_xforms: Array[Transform3D] = []
		all_xforms.append_array(_shrine_pillar_xforms)
		all_xforms.append_array(_curse_pillar_xforms)
		all_xforms.append_array(_extra_pillar_xforms)
		_build_static_batch("AllShrinePillars", _shrine_gltf_mesh, null, all_xforms)
	elif n > 0:
		var pmm := MultiMesh.new()
		pmm.transform_format = MultiMesh.TRANSFORM_3D
		pmm.use_colors = true
		pmm.mesh = _extra_pedestal_mesh
		pmm.instance_count = n
		var local_aabb: AABB = _extra_pedestal_mesh.get_aabb()
		var min_p := Vector3(INF, INF, INF)
		var max_p := Vector3(-INF, -INF, -INF)
		for i: int in range(n):
			var xf: Transform3D = _extra_pillar_xforms[i]
			pmm.set_instance_transform(i, xf)
			var pcol: Color = _extra_pillar_colors[i]
			pmm.set_instance_color(i, Color(
				clampf(pcol.r * 1.12, 0.0, 1.25),
				clampf(pcol.g * 1.12, 0.0, 1.25),
				clampf(pcol.b * 1.12, 0.0, 1.25),
				pcol.a
			))
			for ix: int in range(2):
				for iy: int in range(2):
					for iz: int in range(2):
						var corner := Vector3(
							local_aabb.position.x + local_aabb.size.x * float(ix),
							local_aabb.position.y + local_aabb.size.y * float(iy),
							local_aabb.position.z + local_aabb.size.z * float(iz)
						)
						var wp: Vector3 = xf * corner
						min_p = min_p.min(wp)
						max_p = max_p.max(wp)
		var tight_aabb := AABB(min_p, max_p - min_p)
		pmm.custom_aabb = tight_aabb
		var pmmi := MultiMeshInstance3D.new()
		pmmi.name = "ExtraInteractablePillars"
		pmmi.multimesh = pmm
		pmmi.material_override = _stone_mat
		pmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		pmmi.custom_aabb = tight_aabb
		_spawned_root.add_child(pmmi)

	if n == 0:
		return

	# Batch 2: ONE shared tintable floating-icon MultiMesh (+1 draw call).
	var imm := MultiMesh.new()
	imm.transform_format = MultiMesh.TRANSFORM_3D
	imm.use_colors = true
	imm.mesh = _extra_icon_mesh
	imm.instance_count = n
	var icon_min := Vector3(INF, INF, INF)
	var icon_max := Vector3(-INF, -INF, -INF)
	for i: int in range(n):
		var pos: Vector3 = _extras[i]["position"] as Vector3
		var ipos := Vector3(pos.x, pos.y + 2.85, pos.z)
		imm.set_instance_transform(i, Transform3D(Basis.IDENTITY, ipos))
		imm.set_instance_color(i, _extra_icon_colors[i])
		icon_min = icon_min.min(ipos)
		icon_max = icon_max.max(ipos)
	var icon_aabb := AABB(icon_min, icon_max - icon_min).grow(4.0)
	imm.custom_aabb = icon_aabb
	var immi := MultiMeshInstance3D.new()
	immi.name = "ExtraInteractableIcons"
	immi.multimesh = imm
	immi.material_override = _extra_icon_mat
	immi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	immi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	immi.custom_aabb = icon_aabb
	_spawned_root.add_child(immi)
	_extra_icon_mm = imm


func _build_static_batch(node_name: String, mesh: ArrayMesh, mat: Material, xforms: Array[Transform3D]) -> MultiMesh:
	if xforms.is_empty() or mesh == null:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = (mat != null)
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	var local_aabb: AABB = mesh.get_aabb()
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	for i: int in range(xforms.size()):
		var xf: Transform3D = xforms[i]
		mm.set_instance_transform(i, xf)
		if mat != null:
			mm.set_instance_color(i, Color.WHITE)
		for ix: int in range(2):
			for iy: int in range(2):
				for iz: int in range(2):
					var corner := Vector3(
						local_aabb.position.x + local_aabb.size.x * float(ix),
						local_aabb.position.y + local_aabb.size.y * float(iy),
						local_aabb.position.z + local_aabb.size.z * float(iz)
					)
					var wp: Vector3 = xf * corner
					min_p = min_p.min(wp)
					max_p = max_p.max(wp)
	var tight_aabb := AABB(min_p, max_p - min_p)
	mm.custom_aabb = tight_aabb

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mmi.custom_aabb = tight_aabb
	_spawned_root.add_child(mmi)
	return mm


func _clear_spawned() -> void:
	_shrines.clear()
	_curse_shrines.clear()
	_chests.clear()
	_extras.clear()
	_boss_portal.clear()
	_portal_state = PortalState.HIDDEN
	_burst_effects.clear()
	_shrine_pillar_xforms.clear()
	_curse_pillar_xforms.clear()
	_chest_base_xforms.clear()
	_extra_pillar_xforms.clear()
	_extra_pillar_colors.clear()
	_extra_icon_colors.clear()
	_extra_icon_mm = null
	_chest_base_mm = null
	if _spawned_root != null:
		_spawned_root.queue_free()
		_spawned_root = null


func reset_state() -> void:
	_clear_spawned()
	_chests_opened = 0
	_active_shrine_idx = -1
	_last_reported_progress = -1.0
	_last_reported_active = false
	_elapsed = 0.0


func get_shrine_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s: Dictionary in _shrines:
		out.append(s["position"] as Vector3)
	return out


func get_curse_shrine_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k: Dictionary in _curse_shrines:
		out.append(k["position"] as Vector3)
	return out


func get_curse_shrine_state(index: int) -> Dictionary:
	if index < 0 or index >= _curse_shrines.size():
		return {}
	return {
		"position": _curse_shrines[index]["position"],
		"used": bool(_curse_shrines[index]["used"]),
	}


func get_chest_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c: Dictionary in _chests:
		out.append(c["position"] as Vector3)
	return out


func get_boss_portal_position() -> Vector3:
	if _boss_portal.is_empty():
		return Vector3.ZERO
	return _boss_portal["position"] as Vector3


func is_boss_portal_discovered() -> bool:
	return (not _boss_portal.is_empty()) and _portal_state != PortalState.HIDDEN


func get_portal_state() -> int:
	return _portal_state


func get_current_chest_cost() -> int:
	return ObjectiveConfig.get_chest_cost(_chests_opened)


func get_chests_opened() -> int:
	return _chests_opened


func get_shrine_state(index: int) -> Dictionary:
	if index < 0 or index >= _shrines.size():
		return {}
	return {
		"position": _shrines[index]["position"],
		"progress": float(_shrines[index]["progress"]),
		"completed": bool(_shrines[index]["completed"]),
		"beacon_visible": (_shrines[index]["beacon"] as Node3D).visible,
	}


func get_chest_state(index: int) -> Dictionary:
	if index < 0 or index >= _chests.size():
		return {}
	return {
		"position": _chests[index]["position"],
		"opened": bool(_chests[index]["opened"]),
		"lock_timer": float(_chests[index]["lock_timer"]),
		"cost": get_current_chest_cost(),
	}


func _apply_portal_visual_state() -> void:
	if _boss_portal.is_empty():
		return
	var lbl: Label3D = _boss_portal.get("label") as Label3D
	var veil: MeshInstance3D = _boss_portal.get("veil") as MeshInstance3D
	var beacon: MeshInstance3D = _boss_portal.get("beacon") as MeshInstance3D
	var text: String = PORTAL_HIDDEN_LABEL
	var lcol := Color(1.0, 0.56, 0.48, 0.90)
	var vcol := Color(0.88, 0.24, 0.24, 0.28)
	var bcol := Color(0.95, 0.28, 0.24, 0.22)
	match _portal_state:
		PortalState.HIDDEN:
			text = PORTAL_HIDDEN_LABEL
			lcol = Color(1.0, 0.56, 0.48, 0.90)
			vcol = Color(0.88, 0.24, 0.24, 0.28)
			bcol = Color(0.95, 0.28, 0.24, 0.22)
		PortalState.DISCOVERED:
			text = PORTAL_DORMANT_LABEL
			lcol = Color(1.0, 0.52, 0.34, 1.0)
			vcol = Color(1.0, 0.30, 0.18, 0.46)
			bcol = Color(1.0, 0.34, 0.16, 0.42)
		PortalState.BOSS_ACTIVE:
			text = PORTAL_ACTIVE_LABEL
			lcol = Color(1.0, 0.24, 0.20, 1.0)
			vcol = Color(1.15, 0.14, 0.14, 0.68)
			bcol = Color(1.25, 0.18, 0.12, 0.72)
		PortalState.PORTAL_OPEN_OVERTIME:
			text = PORTAL_OVERTIME_LABEL
			lcol = Color(0.45, 1.0, 0.90, 1.0)
			vcol = Color(0.28, 1.15, 0.92, 0.72)
			bcol = Color(0.48, 1.18, 0.82, 0.78)
	if lbl != null:
		lbl.text = text
		lbl.modulate = lcol
	if veil != null and veil.material_override is StandardMaterial3D:
		(veil.material_override as StandardMaterial3D).albedo_color = vcol
	if _portal_beacon_mat != null:
		_portal_beacon_mat.set_shader_parameter("beacon_color", bcol)
	if beacon != null and _portal_state != PortalState.HIDDEN:
		beacon.visible = true


func force_discover_portal() -> void:
	if _boss_portal.is_empty() or _portal_state != PortalState.HIDDEN:
		return
	_portal_state = PortalState.DISCOVERED
	_boss_portal["active"] = false
	_apply_portal_visual_state()
	var ppos: Vector3 = _boss_portal["position"] as Vector3
	_spawn_burst_ring(ppos, Color(1.0, 0.32, 0.28, 0.85), 9.0)
	boss_portal_discovered.emit(ppos)


func open_extraction_portal() -> void:
	if _boss_portal.is_empty():
		return
	_portal_state = PortalState.PORTAL_OPEN_OVERTIME
	_boss_portal["active"] = true
	_apply_portal_visual_state()
	var ppos: Vector3 = _boss_portal["position"] as Vector3
	_spawn_burst_ring(ppos, Color(0.32, 0.98, 0.88, 0.92), 12.0)


func interact_boss_portal() -> bool:
	if _boss_portal.is_empty():
		return false
	var ppos: Vector3 = _boss_portal["position"] as Vector3
	if _portal_state == PortalState.HIDDEN:
		force_discover_portal()
	if _portal_state == PortalState.DISCOVERED:
		_portal_state = PortalState.BOSS_ACTIVE
		_boss_portal["active"] = true
		_apply_portal_visual_state()
		_spawn_burst_ring(ppos, Color(1.0, 0.20, 0.22, 0.95), 14.0)
		boss_summon_requested.emit(ppos)
		return true
	if _portal_state == PortalState.PORTAL_OPEN_OVERTIME:
		_spawn_burst_ring(ppos, Color(0.32, 0.98, 0.88, 0.95), 10.0)
		stage_extract_requested.emit()
		return true
	return false


func set_boss_portal_active(active: bool) -> void:
	if _boss_portal.is_empty():
		return
	_boss_portal["active"] = active
	if active:
		if _portal_state < PortalState.BOSS_ACTIVE:
			_portal_state = PortalState.BOSS_ACTIVE
	elif _portal_state == PortalState.BOSS_ACTIVE:
		_portal_state = PortalState.DISCOVERED
	_apply_portal_visual_state()


func get_active_interact_prompt(player_pos: Vector3) -> Dictionary:
	if not _boss_portal.is_empty():
		var ppos: Vector3 = _boss_portal["position"] as Vector3
		var pd_sq: float = Vector2(player_pos.x - ppos.x, player_pos.z - ppos.z).length_squared()
		if pd_sq <= (PORTAL_INTERACT_DIST * PORTAL_INTERACT_DIST):
			if _portal_state == PortalState.DISCOVERED:
				return {
					"active": true,
					"label": "SUMMON ELDER BARK",
					"kind": "boss_portal",
					"accent_color": Color(1.0, 0.28, 0.24, 1.0),
				}
			if _portal_state == PortalState.PORTAL_OPEN_OVERTIME:
				return {
					"active": true,
					"label": "EXTRACT — STAGE CLEAR",
					"kind": "extract_portal",
					"accent_color": Color(0.30, 0.98, 0.88, 1.0),
				}
	for k: Dictionary in _curse_shrines:
		if bool(k["used"]):
			continue
		var kpos: Vector3 = k["position"] as Vector3
		var kd_sq: float = Vector2(player_pos.x - kpos.x, player_pos.z - kpos.z).length_squared()
		if kd_sq <= (CURSE_INTERACT_DIST * CURSE_INTERACT_DIST):
			return {
				"active": true,
				"label": "CURSE BOSS (+1 BOSS / +3 FREE CHESTS)",
				"kind": "boss_curse",
				"accent_color": Color(1.0, 0.22, 0.26, 1.0),
			}
	var ex_r_sq: float = EXTRA_INTERACT_DIST * EXTRA_INTERACT_DIST
	for ex: Dictionary in _extras:
		if bool(ex["used"]):
			continue
		var epos: Vector3 = ex["position"] as Vector3
		var ed_sq: float = Vector2(player_pos.x - epos.x, player_pos.z - epos.z).length_squared()
		if ed_sq <= ex_r_sq:
			var kind: int = int(ex["kind"])
			match kind:
				ExtraKind.GREED:
					return {
						"active": true,
						"label": "GREED SHRINE (+5%% DIFF / +%dG)" % maxi(1, roundi(float(get_current_chest_cost()) * 0.10)),
						"kind": "greed",
						"accent_color": EXTRA_COLOR_GREED,
					}
				ExtraKind.MOAI:
					return {
						"active": true,
						"label": "MOAI SHRINE (FREE ITEM)",
						"kind": "moai",
						"accent_color": EXTRA_COLOR_MOAI,
					}
				ExtraKind.SHADY_GUY:
					var vr: int = int(ex["rarity"])
					return {
						"active": true,
						"label": "SHADY GUY (%s • %dG+)" % [BuildTypes.get_rarity_name(vr).to_upper(), get_shady_guy_price(vr)],
						"kind": "shady_guy",
						"accent_color": EXTRA_COLOR_SHADY,
					}
				ExtraKind.MAGNET:
					return {
						"active": true,
						"label": "SHRINE OF SUCC (MAGNET ALL XP)",
						"kind": "magnet",
						"accent_color": EXTRA_COLOR_MAGNET,
					}
				ExtraKind.CHALLENGE:
					return {
						"active": true,
						"label": "CHALLENGE SHRINE (5 MOBS → FREE CHEST)",
						"kind": "challenge",
						"accent_color": EXTRA_COLOR_CHALLENGE,
					}
				ExtraKind.MICROWAVE:
					var mr: int = int(ex["rarity"])
					var uses: int = int(ex["uses_left"])
					return {
						"active": true,
						"label": "MICROWAVE (%s • %d USES • %dG)" % [BuildTypes.get_rarity_name(mr).to_upper(), uses, get_current_chest_cost()],
						"kind": "microwave",
						"accent_color": EXTRA_COLOR_MICROWAVE,
					}
	return {
		"active": false,
		"label": "",
		"kind": "",
		"accent_color": Color.WHITE,
	}


func trigger_active_interact(player_pos: Vector3) -> bool:
	if not _boss_portal.is_empty():
		var ppos: Vector3 = _boss_portal["position"] as Vector3
		var pd_sq: float = Vector2(player_pos.x - ppos.x, player_pos.z - ppos.z).length_squared()
		if pd_sq <= (PORTAL_INTERACT_DIST * PORTAL_INTERACT_DIST):
			if _portal_state == PortalState.DISCOVERED or _portal_state == PortalState.PORTAL_OPEN_OVERTIME:
				return interact_boss_portal()
	for k: Dictionary in _curse_shrines:
		if bool(k["used"]):
			continue
		var kpos: Vector3 = k["position"] as Vector3
		var kd_sq: float = Vector2(player_pos.x - kpos.x, player_pos.z - kpos.z).length_squared()
		if kd_sq <= (CURSE_INTERACT_DIST * CURSE_INTERACT_DIST):
			k["used"] = true
			var crystal: MeshInstance3D = k.get("crystal") as MeshInstance3D
			if crystal != null:
				crystal.visible = false
			_spawn_burst_ring(kpos, Color(1.0, 0.22, 0.26, 0.92), 8.5)
			boss_curse_activated.emit(kpos)
			return true
	var ex_r_sq: float = EXTRA_INTERACT_DIST * EXTRA_INTERACT_DIST
	for ex: Dictionary in _extras:
		if bool(ex["used"]):
			continue
		var epos: Vector3 = ex["position"] as Vector3
		var ed_sq: float = Vector2(player_pos.x - epos.x, player_pos.z - epos.z).length_squared()
		if ed_sq <= ex_r_sq:
			var kind: int = int(ex["kind"])
			var sub_idx: int = int(ex["sub_idx"])
			match kind:
				ExtraKind.GREED:
					ex["used"] = true
					_spawn_burst_ring(epos, EXTRA_COLOR_GREED, 7.0)
					greed_shrine_activated.emit(epos)
					return true
				ExtraKind.MOAI:
					ex["used"] = true
					_spawn_burst_ring(epos, EXTRA_COLOR_MOAI, 7.5)
					moai_shrine_activated.emit(epos)
					return true
				ExtraKind.SHADY_GUY:
					shady_guy_activated.emit(sub_idx, int(ex["rarity"]), epos)
					return true
				ExtraKind.MAGNET:
					ex["used"] = true
					_spawn_burst_ring(epos, EXTRA_COLOR_MAGNET, 11.0)
					magnet_shrine_activated.emit(epos)
					return true
				ExtraKind.CHALLENGE:
					ex["used"] = true
					_spawn_burst_ring(epos, EXTRA_COLOR_CHALLENGE, 9.0)
					challenge_shrine_activated.emit(epos)
					return true
				ExtraKind.MICROWAVE:
					microwave_activated.emit(sub_idx, int(ex["rarity"]), int(ex["uses_left"]), epos)
					return true
	return false


func get_shady_guy_base_price() -> int:
	return roundi(30.0 * pow(1.22, 0.65 * float(_chests_opened)))


func get_shady_guy_price(vendor_rarity: int) -> int:
	var mult: float = 1.0
	match vendor_rarity:
		BuildTypes.Rarity.RARE: mult = 2.0
		BuildTypes.Rarity.EPIC: mult = 4.0
		BuildTypes.Rarity.LEGENDARY: mult = 8.0
		BuildTypes.Rarity.UNCOMMON: mult = 1.5
		_: mult = 1.0
	return roundi(float(get_shady_guy_base_price()) * mult)


func get_vendor_state(vendor_idx: int) -> Dictionary:
	for ex: Dictionary in _extras:
		if int(ex["kind"]) == ExtraKind.SHADY_GUY and int(ex["sub_idx"]) == vendor_idx:
			return ex
	return {}


func set_vendor_offers(vendor_idx: int, offers: Array[Dictionary]) -> void:
	for ex: Dictionary in _extras:
		if int(ex["kind"]) == ExtraKind.SHADY_GUY and int(ex["sub_idx"]) == vendor_idx:
			ex["offers"] = offers
			return


func mark_vendor_card_sold(vendor_idx: int, offer_idx: int) -> void:
	for ex: Dictionary in _extras:
		if int(ex["kind"]) == ExtraKind.SHADY_GUY and int(ex["sub_idx"]) == vendor_idx:
			var offers: Array = ex.get("offers", [])
			if offer_idx >= 0 and offer_idx < offers.size():
				var entry: Dictionary = offers[offer_idx]
				entry["sold"] = true
			var any_left: bool = false
			for o_var: Variant in offers:
				if not bool((o_var as Dictionary).get("sold", false)):
					any_left = true
					break
			if not any_left:
				ex["used"] = true
			return


func get_microwave_uses(microwave_idx: int) -> int:
	for ex: Dictionary in _extras:
		if int(ex["kind"]) == ExtraKind.MICROWAVE and int(ex["sub_idx"]) == microwave_idx:
			return int(ex["uses_left"])
	return 0


func consume_microwave_use(microwave_idx: int) -> int:
	for ex: Dictionary in _extras:
		if int(ex["kind"]) == ExtraKind.MICROWAVE and int(ex["sub_idx"]) == microwave_idx:
			var left: int = maxi(int(ex["uses_left"]) - 1, 0)
			ex["uses_left"] = left
			if left <= 0:
				ex["used"] = true
				_spawn_burst_ring(ex["position"] as Vector3, EXTRA_COLOR_MICROWAVE, 7.0)
			return left
	return 0


func get_extra_pois(out_pos: PackedVector3Array, out_kind: PackedByteArray) -> int:
	var cap: int = mini(out_pos.size(), out_kind.size())
	var n: int = 0
	for ex: Dictionary in _extras:
		if bool(ex["used"]):
			continue
		if n >= cap:
			break
		out_pos[n] = ex["position"] as Vector3
		out_kind[n] = int(ex["kind"])
		n += 1
	return n


func get_all_extra_positions_2d() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for ex: Dictionary in _extras:
		var p: Vector3 = ex["position"] as Vector3
		out.append(Vector2(p.x, p.z))
	return out


func _spawn_curse_shrine(idx: int, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "BossCurseShrine_%d" % idx
	root.position = pos
	_spawned_root.add_child(root)

	var pillar_yaw: float = _rng.randf_range(0.0, TAU)
	_curse_pillar_xforms.append(Transform3D(Basis.from_euler(Vector3(0.0, pillar_yaw, 0.0)), pos))

	var crystal_y: float = 2.85 if _shrine_gltf_mesh != null else 4.35
	var crystal := MeshInstance3D.new()
	crystal.name = "CurseCrystal"
	crystal.mesh = _curse_diamond_mesh
	crystal.material_override = _curse_crystal_mat
	crystal.position = Vector3(0.0, crystal_y, 0.0)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(crystal)

	_curse_shrines.append({
		"index": idx,
		"node": root,
		"position": pos,
		"crystal": crystal,
		"base_y": crystal_y,
		"used": false,
		"phase": float(idx) * 2.1,
	})


func _spawn_shrine(idx: int, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ChargeShrine_%d" % idx
	root.position = pos
	_spawned_root.add_child(root)

	var pillar_yaw: float = _rng.randf_range(0.0, TAU)
	_shrine_pillar_xforms.append(Transform3D(Basis.from_euler(Vector3(0.0, pillar_yaw, 0.0)), pos))

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crystal_mat.albedo_color = SHRINE_COLOR_CRYSTAL_ON

	var crystal_y: float = 2.85 if _shrine_gltf_mesh != null else 3.85
	var crystal := MeshInstance3D.new()
	crystal.name = "Crystal"
	crystal.mesh = _build_diamond_mesh(0.32, 0.58)
	crystal.material_override = crystal_mat
	crystal.position = Vector3(0.0, crystal_y, 0.0)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(crystal)

	var beacon := MeshInstance3D.new()
	beacon.name = "LightBeacon"
	beacon.mesh = _beacon_mesh
	beacon.material_override = _beacon_mat
	beacon.position = Vector3(0.0, 1.8, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beacon)

	var ring := MeshInstance3D.new()
	ring.name = "ChargeRing"
	ring.mesh = _ring_quad_mesh
	var ring_scale_f: float = SHRINE_DOME_RADIUS / maxf(ObjectiveConfig.SHRINE_RADIUS, 0.1)
	ring.scale = Vector3(ring_scale_f, 1.0, ring_scale_f)
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var ring_mat: ShaderMaterial = null
	if _shrine_ring_shader != null:
		ring_mat = ShaderMaterial.new()
		ring_mat.shader = _shrine_ring_shader
		ring_mat.set_shader_parameter("progress", 0.0)
		ring_mat.set_shader_parameter("pulse_time", float(idx) * 1.3)
		ring.material_override = ring_mat
	else:
		ring.material_override = _beacon_mat
	root.add_child(ring)

	_shrines.append({
		"index": idx,
		"node": root,
		"position": pos,
		"beacon": beacon,
		"crystal": crystal,
		"crystal_mat": crystal_mat,
		"base_y": crystal_y,
		"ring": ring,
		"ring_mat": ring_mat,
		"progress": 0.0,
		"grace_timer": 0.0,
		"completed": false,
		"phase": float(idx) * 1.4,
	})


func _spawn_chest(idx: int, pos: Vector3, player_spawn: Vector3) -> void:
	var root := Node3D.new()
	root.name = "GoldChest_%d" % idx
	root.position = pos
	var face_yaw: float = atan2(player_spawn.x - pos.x, player_spawn.z - pos.z)
	root.rotation.y = face_yaw
	_spawned_root.add_child(root)

	var base_xf := Transform3D(Basis.from_euler(Vector3(0.0, face_yaw, 0.0)), pos)
	_chest_base_xforms.append(base_xf)

	var use_gltf: bool = (_chest_gltf_mesh != null)
	var gleam := MeshInstance3D.new()
	gleam.name = "LockGleam"
	if use_gltf:
		gleam.mesh = _build_diamond_mesh(0.14, 0.24)
		gleam.position = Vector3(0.0, 1.42, 0.0)
	else:
		var gleam_box := BoxMesh.new()
		gleam_box.size = Vector3(0.24, 0.24, 0.08)
		gleam.mesh = gleam_box
		gleam.position = Vector3(0.0, 0.44, 0.45)
	gleam.material_override = _chest_gleam_mat
	gleam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gleam)

	var lid_pivot: Node3D = null
	if not use_gltf:
		lid_pivot = Node3D.new()
		lid_pivot.name = "LidPivot"
		lid_pivot.position = Vector3(0.0, 0.54, -0.40)
		root.add_child(lid_pivot)

		var lid_mi := MeshInstance3D.new()
		lid_mi.name = "Lid"
		lid_mi.mesh = _chest_lid_mesh
		lid_mi.material_override = _chest_wood_mat
		lid_mi.position = Vector3(0.0, 0.0, 0.40)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lid_pivot.add_child(lid_mi)

	var lbl := Label3D.new()
	lbl.name = "PriceLabel"
	lbl.text = "%dG" % get_current_chest_cost()
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.pixel_size = 0.011
	lbl.modulate = CHEST_COLOR_AFFORD
	lbl.outline_modulate = Color(0.06, 0.04, 0.02, 0.94)
	lbl.position = Vector3(0.0, 1.85 if use_gltf else 1.55, 0.0)
	lbl.visible = false
	root.add_child(lbl)

	_chests.append({
		"index": idx,
		"node": root,
		"position": pos,
		"base_xf": base_xf,
		"lid_pivot": lid_pivot,
		"gleam": gleam,
		"label": lbl,
		"opened": false,
		"lock_timer": 0.0,
		"lid_angle": 0.0,
		"open_anim": 0.0,
	})


func _spawn_boss_portal(pos: Vector3, player_spawn: Vector3) -> void:
	var root := Node3D.new()
	root.name = "BossPortal"
	root.position = pos
	# Face toward the arena center / spawn so the silhouette reads dramatically from afar.
	root.rotation.y = atan2(player_spawn.x - pos.x, player_spawn.z - pos.z)
	_spawned_root.add_child(root)

	var arch := MeshInstance3D.new()
	arch.name = "PortalArch"
	arch.mesh = _portal_arch_mesh
	arch.material_override = _stone_mat
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(arch)

	var veil := MeshInstance3D.new()
	veil.name = "PortalVeil"
	veil.mesh = _portal_veil_mesh
	veil.material_override = _portal_veil_mat
	veil.position = Vector3(0.0, 2.75, 0.0)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(veil)

	var beacon := MeshInstance3D.new()
	beacon.name = "PortalBeacon"
	beacon.mesh = _beacon_mesh
	beacon.material_override = _portal_beacon_mat
	beacon.position = Vector3(0.0, 0.5, 0.0)
	beacon.scale = Vector3(1.6, 1.2, 1.6)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beacon)

	var lbl := Label3D.new()
	lbl.name = "PortalLabel"
	lbl.text = PORTAL_HIDDEN_LABEL
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 38
	lbl.outline_size = 9
	lbl.pixel_size = 0.012
	lbl.modulate = Color(0.95, 0.48, 0.44, 0.85)
	lbl.outline_modulate = Color(0.04, 0.03, 0.08, 0.92)
	lbl.position = Vector3(0.0, 6.45, 0.0)
	root.add_child(lbl)

	_boss_portal = {
		"node": root,
		"position": pos,
		"veil": veil,
		"beacon": beacon,
		"label": lbl,
		"active": false,
	}
	_apply_portal_visual_state()


func step_objectives(
	dt: float,
	player_pos: Vector3,
	run_gold: int,
	player_alive: bool = true,
	player_horiz_speed: float = 0.0,
	charge_speed_mult: float = 1.0,
	free_chest_chance: float = 0.0
) -> void:
	_elapsed += dt
	_step_shrines(dt, player_pos, player_alive, player_horiz_speed, charge_speed_mult)
	_step_curse_shrines()
	_step_extra_icons()
	_step_chests(dt, player_pos, run_gold, player_alive, free_chest_chance)
	_step_portal(dt, player_pos)
	_step_bursts(dt)


func _step_extra_icons() -> void:
	if _extra_icon_mm == null or _extras.is_empty():
		return
	var count: int = mini(_extras.size(), _extra_icon_mm.instance_count)
	for i: int in range(count):
		var ex: Dictionary = _extras[i]
		if bool(ex["used"]):
			_extra_icon_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var pos: Vector3 = ex["position"] as Vector3
		var ph: float = float(ex["phase"])
		var b := Basis.from_euler(Vector3(0.0, _elapsed * 1.65 + ph, 0.0))
		_extra_icon_mm.set_instance_transform(i, Transform3D(b, Vector3(pos.x, pos.y + 2.85 + sin(_elapsed * 2.6 + ph) * 0.20, pos.z)))


func _step_curse_shrines() -> void:
	for k: Dictionary in _curse_shrines:
		if bool(k["used"]):
			continue
		var crystal: MeshInstance3D = k.get("crystal") as MeshInstance3D
		if crystal != null and crystal.visible:
			var ph: float = float(k["phase"])
			var base_y: float = float(k.get("base_y", 2.85))
			crystal.position.y = base_y + sin(_elapsed * 2.8 + ph) * 0.20
			crystal.rotation.y = _elapsed * 1.6 + ph


func _step_shrines(
	dt: float,
	player_pos: Vector3,
	player_alive: bool,
	player_horiz_speed: float = 0.0,
	charge_speed_mult: float = 1.0
) -> void:
	var shrine_r_sq: float = SHRINE_DOME_RADIUS * SHRINE_DOME_RADIUS
	var charge_rate: float = 1.0 / ObjectiveConfig.SHRINE_CHARGE_TIME
	var ui_active: bool = false
	var ui_progress: float = 0.0
	var completed_idx: int = -1
	var completed_pos := Vector3.ZERO

	for i: int in range(_shrines.size()):
		var s: Dictionary = _shrines[i]
		var crystal: MeshInstance3D = s["crystal"] as MeshInstance3D
		var phase: float = float(s["phase"]) + dt
		s["phase"] = phase
		if crystal != null:
			var done: bool = bool(s["completed"])
			var base_y: float = float(s.get("base_y", 2.85))
			crystal.rotation.y += dt * (0.35 if done else 1.65)
			crystal.position.y = base_y + sin(phase * 2.2) * (0.04 if done else 0.14)

		if bool(s["completed"]):
			continue

		var ring_mat: ShaderMaterial = s["ring_mat"] as ShaderMaterial
		if ring_mat != null:
			ring_mat.set_shader_parameter("pulse_time", phase)

		var spos: Vector3 = s["position"]
		var dx: float = player_pos.x - spos.x
		var dz: float = player_pos.z - spos.z
		var dy: float = absf(player_pos.y - spos.y)
		var inside: bool = player_alive and (dx * dx + dz * dz) <= shrine_r_sq and dy <= 5.5
		var prog: float = float(s["progress"])

		if inside:
			s["grace_timer"] = SHRINE_LEAVE_GRACE_SEC
			var speed_mult: float = SHRINE_MOMENTUM_BONUS if player_horiz_speed > SHRINE_MOMENTUM_SPEED else 1.0
			prog = minf(prog + charge_rate * speed_mult * maxf(charge_speed_mult, 0.1) * dt, 1.0)
			ui_active = true
			ui_progress = maxf(ui_progress, prog)
			_active_shrine_idx = i
		elif prog > 0.0:
			var grace: float = float(s.get("grace_timer", 0.0))
			if grace > 0.0:
				s["grace_timer"] = maxf(grace - dt, 0.0)
			else:
				prog = maxf(prog - SHRINE_GENTLE_DECAY_RATE * dt, 0.0)
			if i == _active_shrine_idx and prog > 0.01:
				ui_active = true
				ui_progress = maxf(ui_progress, prog)

		s["progress"] = prog
		if ring_mat != null:
			ring_mat.set_shader_parameter("progress", prog)

		if prog >= 1.0:
			s["completed"] = true
			(s["beacon"] as Node3D).visible = false
			(s["ring"] as Node3D).visible = false
			var cmat: StandardMaterial3D = s["crystal_mat"] as StandardMaterial3D
			if cmat != null:
				cmat.albedo_color = SHRINE_COLOR_CRYSTAL_OFF
			_spawn_burst_ring(spos, SHRINE_COLOR_CRYSTAL_OFF, SHRINE_DOME_RADIUS)
			completed_idx = i
			completed_pos = spos

	if not ui_active:
		_active_shrine_idx = -1

	if ui_active != _last_reported_active or absf(ui_progress - _last_reported_progress) > 0.01:
		_last_reported_active = ui_active
		_last_reported_progress = ui_progress
		shrine_progress_changed.emit(ui_active, ui_progress)

	if completed_idx >= 0:
		shrine_completed.emit(completed_idx, completed_pos)


func _step_chests(dt: float, player_pos: Vector3, run_gold: int, player_alive: bool, free_chest_chance: float = 0.0) -> void:
	var cost: int = get_current_chest_cost()
	var interact_r_sq: float = ObjectiveConfig.CHEST_INTERACT_RADIUS * ObjectiveConfig.CHEST_INTERACT_RADIUS
	var label_r_sq: float = ObjectiveConfig.CHEST_LABEL_RANGE * ObjectiveConfig.CHEST_LABEL_RANGE

	for i: int in range(_chests.size()):
		var c: Dictionary = _chests[i]
		if bool(c["opened"]):
			var lid_pivot: Node3D = c.get("lid_pivot") as Node3D
			if lid_pivot != null:
				var lid_a: float = float(c["lid_angle"])
				if lid_a < 1.85:
					lid_a = minf(lid_a + dt * 7.5, 1.85)
					c["lid_angle"] = lid_a
					lid_pivot.rotation.x = -lid_a
			elif _chest_base_mm != null and i < _chest_base_mm.instance_count:
				var anim: float = float(c.get("open_anim", 0.0))
				if anim < 1.0:
					anim = minf(anim + dt * 4.2, 1.0)
					c["open_anim"] = anim
					var base_xf: Transform3D = c["base_xf"] as Transform3D
					var pop: float = sin(anim * PI) * 0.22
					var scale_xz: float = lerpf(1.0 + pop * 0.5, 0.94, anim)
					var scale_y: float = lerpf(1.0 + pop, 0.62, anim)
					var open_basis: Basis = base_xf.basis.scaled_local(Vector3(scale_xz, scale_y, scale_xz))
					_chest_base_mm.set_instance_transform(i, Transform3D(open_basis, base_xf.origin))
			continue

		var cpos: Vector3 = c["position"]
		var dx: float = player_pos.x - cpos.x
		var dz: float = player_pos.z - cpos.z
		var dist_sq: float = dx * dx + dz * dz
		var lbl: Label3D = c["label"] as Label3D
		var can_afford: bool = run_gold >= cost

		if lbl != null:
			var show_lbl: bool = dist_sq <= label_r_sq
			lbl.visible = show_lbl
			if show_lbl:
				lbl.text = "%dG" % cost
				lbl.modulate = CHEST_COLOR_AFFORD if can_afford else CHEST_COLOR_LOCKED

		var lock_t: float = float(c["lock_timer"])
		if player_alive and can_afford and dist_sq <= interact_r_sq and absf(player_pos.y - cpos.y) <= 2.4:
			lock_t += dt
			var chest_node: Node3D = c["node"] as Node3D
			var pulse: float = 1.0 + sin(lock_t * 36.0) * 0.06
			var scale_y_p: float = 1.0 + (lock_t / ObjectiveConfig.CHEST_LOCK_IN_TIME) * 0.12
			chest_node.scale = Vector3(pulse, scale_y_p, pulse)
			if _chest_base_mm != null and i < _chest_base_mm.instance_count:
				var base_xf_p: Transform3D = c["base_xf"] as Transform3D
				_chest_base_mm.set_instance_transform(i, Transform3D(base_xf_p.basis.scaled_local(Vector3(pulse, scale_y_p, pulse)), base_xf_p.origin))
			if lock_t >= ObjectiveConfig.CHEST_LOCK_IN_TIME:
				c["opened"] = true
				c["lock_timer"] = 0.0
				chest_node.scale = Vector3.ONE
				if _chest_base_mm != null and i < _chest_base_mm.instance_count:
					_chest_base_mm.set_instance_transform(i, c["base_xf"] as Transform3D)
				if lbl != null:
					lbl.visible = false
				(c["gleam"] as Node3D).visible = false
				var cost_paid: int = cost
				if free_chest_chance > 0.0 and _rng.randf() < clampf(free_chest_chance, 0.0, 0.99):
					cost_paid = 0
				else:
					_chests_opened += 1
				_spawn_burst_ring(cpos, Color(1.0, 0.86, 0.28, 0.92), 4.0)
				chest_opened.emit(i, cpos, cost_paid)
				# Refresh cost immediately for any remaining chests.
				cost = get_current_chest_cost()
				continue
		else:
			if lock_t > 0.0:
				lock_t = 0.0
				(c["node"] as Node3D).scale = Vector3.ONE
				if _chest_base_mm != null and i < _chest_base_mm.instance_count:
					_chest_base_mm.set_instance_transform(i, c["base_xf"] as Transform3D)

		c["lock_timer"] = lock_t


func _step_portal(_dt: float, player_pos: Vector3) -> void:
	if _boss_portal.is_empty():
		return
	var ppos: Vector3 = _boss_portal["position"] as Vector3
	var d_sq: float = Vector2(player_pos.x - ppos.x, player_pos.z - ppos.z).length_squared()
	if _portal_state == PortalState.HIDDEN and d_sq <= (PORTAL_DISCOVER_DIST * PORTAL_DISCOVER_DIST):
		force_discover_portal()

	var veil: MeshInstance3D = _boss_portal.get("veil") as MeshInstance3D
	var beacon: MeshInstance3D = _boss_portal.get("beacon") as MeshInstance3D
	var base_col: Color = PORTAL_COLOR_HIDDEN
	var pulse_spd: float = 1.6
	match _portal_state:
		PortalState.HIDDEN:
			base_col = PORTAL_COLOR_HIDDEN
			pulse_spd = 1.6
		PortalState.DISCOVERED:
			base_col = PORTAL_COLOR_DISCOVERED
			pulse_spd = 2.6
		PortalState.BOSS_ACTIVE:
			base_col = PORTAL_COLOR_BOSS
			pulse_spd = 4.5
		PortalState.PORTAL_OPEN_OVERTIME:
			base_col = PORTAL_COLOR_OVERTIME
			pulse_spd = 5.2

	var pulse: float = 0.80 + 0.20 * sin(_elapsed * pulse_spd)
	if veil != null and veil.material_override is StandardMaterial3D:
		(veil.material_override as StandardMaterial3D).albedo_color = Color(base_col.r, base_col.g, base_col.b, base_col.a * pulse)
	if beacon != null:
		beacon.visible = (_portal_state != PortalState.HIDDEN) or (d_sq <= (PORTAL_HIDDEN_BEACON_DIST * PORTAL_HIDDEN_BEACON_DIST))
	if _portal_beacon_mat != null:
		_portal_beacon_mat.set_shader_parameter("beacon_color", Color(base_col.r, base_col.g, base_col.b, base_col.a * pulse))

	var lbl: Label3D = _boss_portal.get("label") as Label3D
	if lbl != null:
		lbl.visible = (_portal_state >= PortalState.BOSS_ACTIVE) or (d_sq <= (PORTAL_DISCOVER_DIST * PORTAL_DISCOVER_DIST))


func _spawn_burst_ring(world_pos: Vector3, color: Color, max_radius: float) -> void:
	if _spawned_root == null:
		return
	var mat := _burst_ring_mat.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	var mi := MeshInstance3D.new()
	mi.mesh = _burst_mesh
	mi.material_override = mat
	mi.position = world_pos + Vector3(0.0, 0.18, 0.0)
	mi.scale = Vector3(0.6, 1.0, 0.6)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spawned_root.add_child(mi)
	_burst_effects.append({
		"node": mi,
		"mat": mat,
		"color": color,
		"age": 0.0,
		"duration": 0.45,
		"max_radius": max_radius,
	})


func _step_bursts(dt: float) -> void:
	var i: int = _burst_effects.size() - 1
	while i >= 0:
		var fx: Dictionary = _burst_effects[i]
		var age: float = float(fx["age"]) + dt
		var dur: float = float(fx["duration"])
		if age >= dur:
			(fx["node"] as Node3D).queue_free()
			_burst_effects.remove_at(i)
			i -= 1
			continue
		fx["age"] = age
		var t: float = age / dur
		var eased: float = 1.0 - pow(1.0 - t, 2.2)
		var r: float = lerpf(0.7, float(fx["max_radius"]), eased)
		var mi: MeshInstance3D = fx["node"] as MeshInstance3D
		mi.scale = Vector3(r, 1.0, r)
		var c: Color = fx["color"]
		(fx["mat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, c.a * (1.0 - t))
		i -= 1


# --- Low-poly PS1 procedural meshes ---

func _build_extra_pedestal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.SHRINE_CARVED_STONE)
	var rune_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUNE_ACCENT)

	var col_dark := Color(0.68, 0.70, 0.74)
	var col_mid := Color(0.88, 0.90, 0.94)
	var col_top := Color(1.0, 1.0, 1.0)

	# Compact low-poly stepped altar/booth pedestal tinted per instance color.
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(1.92, 0.26, 1.92), stone_uv2, col_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.26, 0.0), Vector3(1.36, 0.24, 1.36), stone_uv2, col_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.50, 0.0), Vector3(0.92, 1.96, 0.92), stone_uv2, col_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 1.24, 0.48), Vector3(0.28, 0.62, 0.08), rune_uv2, col_top)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 1.24, -0.48), Vector3(0.28, 0.62, 0.08), rune_uv2, col_top)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.48, 1.24, 0.0), Vector3(0.08, 0.62, 0.28), rune_uv2, col_top)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-0.48, 1.24, 0.0), Vector3(0.08, 0.62, 0.28), rune_uv2, col_top)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 2.46, 0.0), Vector3(1.18, 0.22, 1.18), stone_uv2, col_top)

	return st.commit()


func _build_shrine_pillar_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.SHRINE_CARVED_STONE)
	var moss_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)
	var rune_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUNE_ACCENT)

	var stone_dark := Color(0.68, 0.72, 0.78)
	var stone_mid := Color(0.86, 0.90, 0.95)
	var stone_light := Color(1.02, 1.04, 1.06)
	var moss := Color(0.76, 0.94, 0.72)
	var rune := Color(0.45, 1.0, 1.08)

	# Stepped plinth + obelisk shaft + subtle glowing rune inlays.
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(2.24, 0.28, 2.24), stone_uv2, stone_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.28, 0.0), Vector3(1.68, 0.26, 1.68), stone_uv2, stone_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-0.78, 0.28, 0.62), Vector3(0.56, 0.14, 0.48), moss_uv2, moss)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.68, 0.28, -0.58), Vector3(0.52, 0.12, 0.56), moss_uv2, moss)

	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.54, 0.0), Vector3(1.00, 2.38, 1.00), stone_uv2, stone_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 1.38, 0.51), Vector3(0.28, 0.72, 0.08), rune_uv2, rune)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 1.38, -0.51), Vector3(0.28, 0.72, 0.08), rune_uv2, rune)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.51, 1.38, 0.0), Vector3(0.08, 0.72, 0.28), rune_uv2, rune)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-0.51, 1.38, 0.0), Vector3(0.08, 0.72, 0.28), rune_uv2, rune)

	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 2.92, 0.0), Vector3(1.32, 0.28, 1.32), stone_uv2, stone_light)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 3.20, 0.0), Vector3(0.84, 0.16, 0.84), stone_uv2, stone_dark)

	return st.commit()


func _build_curse_pillar_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.SHRINE_CARVED_STONE)
	var rune_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUNE_ACCENT)

	var crimson_dark := Color(0.56, 0.18, 0.18)
	var crimson_mid := Color(0.76, 0.26, 0.24)
	var crimson_light := Color(0.92, 0.36, 0.32)
	var rune_hot := Color(1.08, 0.22, 0.22)

	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(2.16, 0.30, 2.16), stone_uv2, crimson_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.30, 0.0), Vector3(1.60, 0.28, 1.60), stone_uv2, crimson_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.58, 0.0), Vector3(0.94, 2.72, 0.94), stone_uv2, crimson_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 1.56, 0.48), Vector3(0.26, 0.96, 0.08), rune_uv2, rune_hot)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 1.56, -0.48), Vector3(0.26, 0.96, 0.08), rune_uv2, rune_hot)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.48, 1.56, 0.0), Vector3(0.08, 0.96, 0.26), rune_uv2, rune_hot)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-0.48, 1.56, 0.0), Vector3(0.08, 0.96, 0.26), rune_uv2, rune_hot)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 3.30, 0.0), Vector3(1.26, 0.28, 1.26), stone_uv2, crimson_light)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 3.58, 0.0), Vector3(0.76, 0.18, 0.76), stone_uv2, crimson_dark)

	return st.commit()


func _build_diamond_mesh(radius: float, half_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, half_h, 0.0)
	var bot := Vector3(0.0, -half_h, 0.0)
	var p0 := Vector3(radius, 0.0, 0.0)
	var p1 := Vector3(0.0, 0.0, radius)
	var p2 := Vector3(-radius, 0.0, 0.0)
	var p3 := Vector3(0.0, 0.0, -radius)
	var c_hi := Color(1.0, 1.0, 1.0)
	var c_lo := Color(0.75, 0.75, 0.75)
	_add_tri(st, top, p1, p0, c_hi)
	_add_tri(st, top, p2, p1, c_lo)
	_add_tri(st, top, p3, p2, c_hi)
	_add_tri(st, top, p0, p3, c_lo)
	_add_tri(st, bot, p0, p1, c_lo)
	_add_tri(st, bot, p1, p2, c_hi)
	_add_tri(st, bot, p2, p3, c_lo)
	_add_tri(st, bot, p3, p0, c_hi)
	return st.commit()


func _build_beacon_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 8
	var r_bot: float = 0.78
	var r_top: float = 0.30
	var h: float = 48.0
	var c_bot := Color(1.0, 1.0, 1.0, 1.0)
	var c_top := Color(1.0, 1.0, 1.0, 0.0)
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var b0 := Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1 := Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0 := Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		var t1 := Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		_add_tri_cols(st, t0, b0, b1, c_top, c_bot, c_bot)
		_add_tri_cols(st, t0, b1, t1, c_top, c_bot, c_top)
	return st.commit()


func _build_chest_base_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.WATCHTOWER_TIMBER)
	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.SHRINE_CARVED_STONE)
	var wood_main := Color(0.92, 0.80, 0.68)
	var wood_dark := Color(0.72, 0.60, 0.50)
	var iron := Color(0.55, 0.58, 0.65)
	var gold_trim := Color(1.06, 0.94, 0.54)

	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(1.24, 0.54, 0.84), wood_uv2, wood_main)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-0.52, 0.0, 0.0), Vector3(0.22, 0.56, 0.88), stone_uv2, iron)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.52, 0.0, 0.0), Vector3(0.22, 0.56, 0.88), stone_uv2, iron)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(1.30, 0.12, 0.88), wood_uv2, wood_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.46, 0.0), Vector3(1.28, 0.08, 0.86), stone_uv2, gold_trim)
	return st.commit()


func _build_chest_lid_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.WATCHTOWER_TIMBER)
	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.SHRINE_CARVED_STONE)
	var wood_lid := Color(0.96, 0.84, 0.72)
	var iron := Color(0.55, 0.58, 0.65)
	var gold_trim := Color(1.06, 0.94, 0.54)

	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(1.28, 0.24, 0.84), wood_uv2, wood_lid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.24, 0.0), Vector3(1.12, 0.14, 0.60), wood_uv2, wood_lid.lightened(0.08))
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-0.52, 0.0, 0.0), Vector3(0.24, 0.28, 0.88), stone_uv2, iron)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.52, 0.0, 0.0), Vector3(0.24, 0.28, 0.88), stone_uv2, iron)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.42), Vector3(0.32, 0.14, 0.10), stone_uv2, gold_trim)
	return st.commit()


func _build_portal_arch_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUIN_ASHLAR_STONE)
	var moss_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.BUSH_FOLIAGE)
	var rune_uv2: Vector2 = AtlasCells.get_uv2(AtlasCells.RUNE_ACCENT)
	var stone_dark := Color(0.64, 0.66, 0.74)
	var stone_mid := Color(0.80, 0.82, 0.90)
	var stone_light := Color(0.96, 0.98, 1.04)
	var moss := Color(0.74, 0.92, 0.70)
	var rune := Color(0.76, 0.56, 1.08)

	# Broad stepped stone dais.
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.0, 0.0), Vector3(6.90, 0.34, 3.70), stone_uv2, stone_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 0.34, 0.0), Vector3(5.90, 0.24, 2.80), stone_uv2, stone_mid)

	# Left & right monolith pillars.
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-2.15, 0.58, 0.0), Vector3(1.16, 4.45, 1.36), stone_uv2, stone_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(2.15, 0.58, 0.0), Vector3(1.16, 4.45, 1.36), stone_uv2, stone_mid)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-2.15, 0.58, 0.0), Vector3(1.44, 0.72, 1.60), stone_uv2, stone_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(2.15, 0.58, 0.0), Vector3(1.44, 0.72, 1.60), stone_uv2, stone_dark)

	# Subtle dormant purple rune strips on pillars.
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-1.56, 2.25, 0.0), Vector3(0.12, 1.65, 0.32), rune_uv2, rune)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(1.56, 2.25, 0.0), Vector3(0.12, 1.65, 0.32), rune_uv2, rune)

	# Heavy lintel & carved keystone crown.
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 5.03, 0.0), Vector3(5.96, 0.64, 1.60), stone_uv2, stone_light)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(0.0, 5.67, 0.0), Vector3(1.72, 0.44, 1.76), stone_uv2, stone_dark)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(-2.25, 5.67, 0.25), Vector3(0.88, 0.22, 0.84), moss_uv2, moss)
	Ps1PropMeshes.add_colored_atlas_box(st, Vector3(2.05, 5.67, -0.22), Vector3(1.04, 0.20, 0.88), moss_uv2, moss)

	return st.commit()


func _build_burst_ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 24
	var inner_r: float = 0.72
	var outer_r: float = 1.0
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var i0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var o0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var o1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var i1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		_add_quad(st, i0, o0, o1, i1, Color.WHITE)
	return st.commit()


func _add_box(st: SurfaceTool, base_center: Vector3, half_ext_h: Vector3, color: Color) -> void:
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
	_add_quad(st, t01, t11, b11, b01, color)
	_add_quad(st, t10, t00, b00, b10, color)
	_add_quad(st, t11, t10, b10, b11, color.darkened(0.08))
	_add_quad(st, t00, t01, b01, b00, color.darkened(0.08))
	_add_quad(st, t00, t10, t11, t01, color.lightened(0.10))


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_add_tri(st, a, b, c, color)
	_add_tri(st, a, c, d, color)


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(color)
	st.add_vertex(c)


func _add_tri_cols(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	ca: Color,
	cb: Color,
	cc: Color
) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(cc)
	st.add_vertex(c)
