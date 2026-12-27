class_name ArenaBuilder
extends Node3D

# Pass 1 — Skyline & Valley Landmarks
const WATCHTOWER_TARGET: int = 6
const GATEWAY_TARGET: int = 9
const FORT_WALL_TARGET: int = 16

# Pass 2 — Noise-Masked Organic Forest Groves
const TREE_TARGET: int = 250
const TREE_MASK_CLEAR: float = 0.45
const TREE_MASK_GROVE: float = 0.55

# Pass 3 — Anchored Environmental Storytelling Clutter
const ROCK_COUNT: int = 150
const MONOLITH_TARGET: int = 11
const FENCE_COUNT: int = 40
const CRATE_BARREL_COUNT: int = 34
const CLAY_POT_COUNT: int = 22
const MUSHROOM_COUNT: int = 70
const BUSH_COUNT: int = 130
const LOG_COUNT: int = 45
const GRASS_TUFT_COUNT: int = 240

const SPAWN_CLEARING_RADIUS: float = 19.0
const CLUTTER_VIS_RANGE_END: float = 68.0
const CLUTTER_VIS_RANGE_MARGIN: float = 8.0
const PERIMETER_WALL_THICKNESS: float = 4.0
const PERIMETER_WALL_TOP_PAD: float = 48.0

const TREE_DITHER_SHADER_PATH: String = "res://scripts/shaders/tree_dither.gdshader"

var _terrain_mat: ShaderMaterial
var _tree_mat: ShaderMaterial
var _terrain_mesh: ArrayMesh
var _ground_collider: StaticBody3D
var _obstacle_collider: StaticBody3D

var _watchtower_positions: Array[Vector2] = []
var _gateway_records: Array[Dictionary] = [] # {pos: Vector2, yaw: float, scale: float, forward: Vector2}
var _wall_positions: Array[Vector2] = []
var _monolith_positions: Array[Vector2] = []
var _ruin_positions: Array[Vector2] = [] # union of watchtowers, gateways, fort walls
var _tree_positions: Array[Vector2] = []
var _rock_positions: Array[Vector2] = []
var _log_positions: Array[Vector2] = []
var _bush_positions: Array[Vector2] = []
var _obstacle_records: Array[Dictionary] = [] # {pos: Vector2, y: float, radius: float, height: float}
var _prop_counts: Dictionary = {}
var _static_draw_calls: int = 0


func _ready() -> void:
	TerrainMath.ensure_initialized()
	_build_all()


func rebuild_for_seed(new_seed: int) -> void:
	TerrainMath.regenerate(new_seed)
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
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
	_static_draw_calls = 0
	_terrain_mesh = null
	_ground_collider = null
	_obstacle_collider = null
	_build_all()


func _build_all() -> void:
	_build_environment()
	_build_terrain()
	# 3 ordered hierarchical placement passes
	_build_landmarks_pass1()
	_build_forest_pass2()
	_build_clutter_pass3()
	_build_terrain_colliders()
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


func get_watchtower_positions() -> Array[Vector2]:
	return _watchtower_positions


func get_gateway_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for rec: Dictionary in _gateway_records:
		out.append(rec["pos"] as Vector2)
	return out


func get_wall_positions() -> Array[Vector2]:
	return _wall_positions


func get_prop_counts() -> Dictionary:
	return _prop_counts.duplicate()


func get_static_draw_call_count() -> int:
	return _static_draw_calls


func get_playable_radius() -> float:
	return TerrainMath.ARENA_RADIUS - 10.0


func get_playable_bounds() -> Rect2:
	var r: float = get_playable_radius()
	return Rect2(Vector2(-r, -r), Vector2(r * 2.0, r * 2.0))


# ==============================================================================
# Environment & Sky-Blue Megabonk Atmosphere
# ==============================================================================

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color.html("#4D9EDB")
	sky_mat.sky_horizon_color = Color.html("#7EC2E3")
	sky_mat.sky_curve = 0.16
	sky_mat.ground_horizon_color = Color.html("#6CABCC")
	sky_mat.ground_bottom_color = Color.html("#4682A5")
	sky_mat.ground_curve = 0.25
	sky_mat.sun_angle_max = 32.0
	sky_mat.sun_curve = 0.16

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color.html("#96C8DE")
	env.ambient_light_sky_contribution = 0.56
	env.ambient_light_energy = 0.96
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color.html("#6CABCC")
	env.fog_depth_begin = 38.0
	env.fog_depth_end = 158.0
	env.fog_depth_curve = 1.08
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.shadow_enabled = false
	sun.light_color = Color.html("#FFF4DE")
	sun.light_energy = 1.06
	sun.rotation_degrees = Vector3(-44.0, -34.0, 0.0)
	add_child(sun)


# ==============================================================================
# Single-Surface Faceted PS1 Heightfield Terrain Mesh (NE->SW diagonal)
# ==============================================================================

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cells: int = TerrainMath.TOTAL_CELLS
	for iz: int in range(cells):
		var z0: float = TerrainMath.vertex_world_z(iz)
		var z1: float = TerrainMath.vertex_world_z(iz + 1)
		for ix: int in range(cells):
			var x0: float = TerrainMath.vertex_world_x(ix)
			var x1: float = TerrainMath.vertex_world_x(ix + 1)

			var h_nw: float = TerrainMath.get_vertex_height(ix, iz)
			var h_ne: float = TerrainMath.get_vertex_height(ix + 1, iz)
			var h_sw: float = TerrainMath.get_vertex_height(ix, iz + 1)
			var h_se: float = TerrainMath.get_vertex_height(ix + 1, iz + 1)

			var p_nw := Vector3(x0, h_nw, z0)
			var p_ne := Vector3(x1, h_ne, z0)
			var p_sw := Vector3(x0, h_sw, z1)
			var p_se := Vector3(x1, h_se, z1)

			# Exact NE->SW diagonal matching Godot 4.8 HeightMapShape3D:
			#   Triangle 0: (NW, NE, SW)
			#   Triangle 1: (NE, SE, SW)
			var n0: Vector3 = (p_sw - p_nw).cross(p_ne - p_nw).normalized()
			st.set_normal(n0)
			st.add_vertex(p_nw)
			st.set_normal(n0)
			st.add_vertex(p_ne)
			st.set_normal(n0)
			st.add_vertex(p_sw)

			var n1: Vector3 = (p_sw - p_ne).cross(p_se - p_ne).normalized()
			st.set_normal(n1)
			st.add_vertex(p_ne)
			st.set_normal(n1)
			st.add_vertex(p_se)
			st.set_normal(n1)
			st.add_vertex(p_sw)

	_terrain_mesh = st.commit()

	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = RetroTextures.get_terrain_shader()
	_terrain_mat.set_shader_parameter("grass_tex", RetroTextures.get_grass_texture())
	_terrain_mat.set_shader_parameter("cliff_tex", RetroTextures.get_cliff_texture())
	_terrain_mat.set_shader_parameter("low_y", TerrainMath.get_playable_lowest_y())
	_terrain_mat.set_shader_parameter(
		"span_y",
		maxf(TerrainMath.get_playable_highest_y() - TerrainMath.get_playable_lowest_y(), 1.0)
	)
	_terrain_mat.set_shader_parameter("rim_start_radius", TerrainMath.RIM_START_RADIUS)

	_terrain_mesh.surface_set_material(0, _terrain_mat)

	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = _terrain_mesh
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)


# ==============================================================================
# Pass 1 — Skyline & Valley Landmarks (Placed First by Terrain Rules)
# ==============================================================================

func _build_landmarks_pass1() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x909137

	var stone_mat: StandardMaterial3D = _make_vertex_mat()

	# 1A) 5-6 Mossy Ruined Watchtowers / "Lighthouse" Towers (14m-18m tall) on high ridge overlooks.
	var tower_transforms: Array[Transform3D] = []
	var tower_colors: Array[Color] = []
	var lantern_transforms: Array[Transform3D] = []
	var lantern_colors: Array[Color] = []

	var high_thresh: float = TerrainMath.get_height_percentile(0.62)
	var sector_count: int = WATCHTOWER_TARGET
	var sector_span: float = TAU / float(sector_count)
	var base_sector_ang: float = rng.randf_range(0.0, TAU)
	var min_tower_dist: float = 64.0

	for s_idx: int in range(sector_count):
		var best_pos := Vector2.ZERO
		var best_h: float = -1e9
		var found: bool = false
		var s_start: float = base_sector_ang + float(s_idx) * sector_span
		for attempt: int in range(420):
			var ang: float = s_start + rng.randf_range(0.08, 0.92) * sector_span
			var rad: float = rng.randf_range(50.0, 118.0)
			var p := Vector2(cos(ang) * rad, sin(ang) * rad)
			if _is_too_close(p, _watchtower_positions, min_tower_dist):
				continue
			var slope: float = TerrainMath.get_slope_degrees(p.x, p.y)
			if slope > 21.0:
				continue
			var h: float = TerrainMath.get_height(p.x, p.y)
			if h < high_thresh and attempt < 260:
				continue
			if h > best_h:
				best_h = h
				best_pos = p
				found = true
		if not found:
			# Fallback within broader angular window with gentler min spacing so 5-6 always spawn.
			for _attempt: int in range(500):
				var ang: float = rng.randf_range(0.0, TAU)
				var rad: float = rng.randf_range(44.0, 120.0)
				var p := Vector2(cos(ang) * rad, sin(ang) * rad)
				if _is_too_close(p, _watchtower_positions, 46.0):
					continue
				if TerrainMath.get_slope_degrees(p.x, p.y) > 22.0:
					continue
				var h: float = TerrainMath.get_height(p.x, p.y)
				if h > best_h:
					best_h = h
					best_pos = p
					found = true
		if found:
			_watchtower_positions.append(best_pos)
			_ruin_positions.append(best_pos)
			var sy: float = rng.randf_range(0.90, 1.14) # base 15.8m -> 14.2m..18.0m tall
			var sxz: float = rng.randf_range(0.94, 1.10)
			var yaw: float = rng.randf_range(0.0, TAU)
			var h: float = TerrainMath.get_height(best_pos.x, best_pos.y)
			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sy, sxz))
			tower_transforms.append(Transform3D(basis, Vector3(best_pos.x, h - 0.95, best_pos.y)))
			var shade: float = rng.randf_range(0.90, 1.06)
			tower_colors.append(Color(shade, shade, shade * 0.98))

			# Glowing cyan / amber lantern brazier crown at top of tower.
			var l_basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sxz, sxz, sxz))
			lantern_transforms.append(Transform3D(l_basis, Vector3(best_pos.x, h - 0.95 + 14.15 * sy, best_pos.y)))
			var is_cyan: bool = (s_idx % 2 == 0)
			var lcol: Color = Color.html("#4AF4FF") if is_cyan else Color.html("#FFB93E")
			lantern_colors.append(lcol)

			_obstacle_records.append({"pos": best_pos, "y": h - 0.5, "radius": 2.65 * sxz, "height": 15.5 * sy})

	# 1B) 8-10 Mossy Stone Ruin Archways / Gateways (9m-11m tall, wide clear opening straddling valley passes).
	var gate_transforms: Array[Transform3D] = []
	var gate_colors: Array[Color] = []
	var valley_max_h: float = TerrainMath.get_height_percentile(0.72)
	var gate_attempts: int = 0
	var min_gate_dist: float = 34.0
	while gate_transforms.size() < GATEWAY_TARGET and gate_attempts < 6000:
		gate_attempts += 1
		if gate_attempts == 3000:
			min_gate_dist = 26.0
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(26.0, 118.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() < 26.0 or p.length() > get_playable_radius() - 6.0:
			continue
		if _is_too_close(p, _watchtower_positions, 16.0):
			continue
		if _is_too_close(p, get_gateway_positions(), min_gate_dist):
			continue
		var slope: float = TerrainMath.get_slope_degrees(p.x, p.y)
		if slope > 18.0:
			continue
		var h: float = TerrainMath.get_height(p.x, p.y)
		if h > valley_max_h and gate_attempts < 2800:
			continue
		# Prefer gentle valley pass / sloped surf runs where Gladius can slide straight underneath.
		if gate_attempts < 2000 and slope < 4.5 and not TerrainMath.is_in_valley_trough(p.x, p.y):
			continue

		var down: Vector2 = TerrainMath.get_downhill_dir(p.x, p.y)
		# Local arch opening faces along +/-Z in mesh space, pillars sit at +/-X.
		var yaw: float = atan2(down.x, down.y) + rng.randf_range(-0.18, 0.18)
		var s: float = rng.randf_range(0.95, 1.12)
		var sy: float = rng.randf_range(0.94, 1.12) # base ~9.8m -> 9.2m..11.0m tall
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		gate_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.65, p.y)))
		var gshade: float = rng.randf_range(0.90, 1.06)
		gate_colors.append(Color(gshade, gshade, gshade * 0.98))

		var right_dir := Vector2(cos(yaw), -sin(yaw))
		var fwd_dir := Vector2(sin(yaw), cos(yaw))
		_gateway_records.append({"pos": p, "yaw": yaw, "scale": s, "forward": fwd_dir, "right": right_dir})
		_ruin_positions.append(p)

		# Twin pillar colliders ONLY so Gladius slides cleanly underneath the archway!
		var half_span: float = 3.85 * s
		_obstacle_records.append({"pos": p - right_dir * half_span, "y": h - 0.5, "radius": 1.02 * s, "height": 9.8 * sy})
		_obstacle_records.append({"pos": p + right_dir * half_span, "y": h - 0.5, "radius": 1.02 * s, "height": 9.8 * sy})

	# 1C) 14-18 Broken Medieval Fort Walls / L-Corners (4.5m-6.5m tall) crowning hilltops & framing watchtowers.
	var wall_transforms: Array[Transform3D] = []
	var wall_colors: Array[Color] = []
	var wall_attempts: int = 0
	var min_wall_dist: float = 17.5
	var wall_high_h: float = TerrainMath.get_height_percentile(0.54)
	while wall_transforms.size() < FORT_WALL_TARGET and wall_attempts < 8000:
		wall_attempts += 1
		if wall_attempts == 4500:
			min_wall_dist = 13.0
		var p: Vector2
		var yaw: float
		var framing_tower: bool = (wall_transforms.size() < mini(_watchtower_positions.size() * 2, 10)) and not _watchtower_positions.is_empty() and wall_attempts < 3200
		if framing_tower:
			var t_idx: int = wall_transforms.size() % _watchtower_positions.size()
			var tpos: Vector2 = _watchtower_positions[t_idx]
			var tang: float = rng.randf_range(0.0, TAU)
			var trad: float = rng.randf_range(11.5, 22.0)
			p = tpos + Vector2(cos(tang) * trad, sin(tang) * trad)
			yaw = tang + PI * 0.5 + rng.randf_range(-0.35, 0.35)
		else:
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(26.0, 122.0)
			p = Vector2(cos(ang) * rad, sin(ang) * rad)
			yaw = rng.randf_range(0.0, TAU)

		if p.length() < 24.0 or p.length() > get_playable_radius() - 6.0:
			continue
		if _is_too_close(p, _watchtower_positions, 9.5):
			continue
		if _is_too_close(p, get_gateway_positions(), 12.5):
			continue
		if _is_too_close(p, _wall_positions, min_wall_dist):
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 22.5:
			continue
		if not framing_tower and wall_attempts < 4200 and TerrainMath.get_height(p.x, p.y) < wall_high_h:
			continue

		var s: float = rng.randf_range(0.88, 1.16)
		var sy: float = rng.randf_range(0.86, 1.20) # base ~5.2m -> 4.5m..6.3m tall
		var h: float = TerrainMath.get_height(p.x, p.y)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		wall_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.72, p.y)))
		var wshade: float = rng.randf_range(0.88, 1.07)
		wall_colors.append(Color(wshade, wshade, wshade * 0.98))

		_wall_positions.append(p)
		_ruin_positions.append(p)
		# Compact solid collision posts approximating L-corner fort wall wings.
		var fwd := Vector2(sin(yaw), cos(yaw))
		var right := Vector2(cos(yaw), -sin(yaw))
		_obstacle_records.append({"pos": p, "y": h - 0.5, "radius": 1.35 * s, "height": 5.2 * sy})
		_obstacle_records.append({"pos": p + right * (2.6 * s), "y": h - 0.5, "radius": 1.25 * s, "height": 4.8 * sy})
		_obstacle_records.append({"pos": p + fwd * (2.3 * s), "y": h - 0.5, "radius": 1.25 * s, "height": 4.5 * sy})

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
# Pass 2 — Noise-Masked Organic Forest Groves (~235-260 Trees Total)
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
		# Clear wide slide/bhop corridor straight through every gateway opening!
		if along < 9.5 + extra_pad and across < 4.9 * s + extra_pad:
			return true
	return false


func _is_clear_for_tree(pos2: Vector2, density: float, existing: Array[Vector2], min_spacing: float) -> bool:
	var r: float = pos2.length()
	if r < SPAWN_CLEARING_RADIUS or r > TerrainMath.ARENA_RADIUS - 5.0:
		return false
	if absf(pos2.x) > TerrainMath.HALF_WORLD - 4.0 or absf(pos2.y) > TerrainMath.HALF_WORLD - 4.0:
		return false
	if density < TREE_MASK_CLEAR:
		return false
	if TerrainMath.get_slope_degrees(pos2.x, pos2.y) > 25.0:
		return false
	if TerrainMath.is_in_valley_trough(pos2.x, pos2.y):
		return false
	if _is_too_close(pos2, _watchtower_positions, 7.6):
		return false
	if _is_too_close(pos2, _wall_positions, 5.4):
		return false
	if _blocks_gateway_lane(pos2, 1.2):
		return false
	if _is_too_close(pos2, existing, min_spacing):
		return false
	return true


func _build_forest_pass2() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x51A9F3

	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []

	# Sub-pass A: Find organic grove seed centers inside high-density Perlin mask islands (> 0.62)
	# and pack tightly (4.5m-7.5m local spacing) so forests look lush and non-uniform!
	var grove_seeds: Array[Vector2] = []
	for _i: int in range(1800):
		if grove_seeds.size() >= 22:
			break
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 12.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() < SPAWN_CLEARING_RADIUS + 6.0:
			continue
		var d: float = TerrainMath.get_forest_density(p.x, p.y)
		if d < 0.60:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 23.0:
			continue
		if TerrainMath.is_in_valley_trough(p.x, p.y):
			continue
		if _is_too_close(p, grove_seeds, 18.0):
			continue
		grove_seeds.append(p)

	# Grow tight organic clusters around grove seeds.
	for seed_p: Vector2 in grove_seeds:
		if tree_transforms.size() >= TREE_TARGET:
			break
		var sd: float = TerrainMath.get_forest_density(seed_p.x, seed_p.y)
		if _is_clear_for_tree(seed_p, sd, _tree_positions, 4.6):
			_record_tree(seed_p, sd, rng, tree_transforms, tree_colors)

		var target_cluster: int = rng.randi_range(9, 15)
		var added: int = 0
		var tries: int = 0
		while added < target_cluster and tries < 95 and tree_transforms.size() < TREE_TARGET:
			tries += 1
			var base_p: Vector2 = seed_p
			if added > 0 and rng.randf() < 0.72:
				var idx: int = maxi(_tree_positions.size() - rng.randi_range(1, mini(added, _tree_positions.size())), 0)
				base_p = _tree_positions[idx]
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(4.6, 7.4)
			var p: Vector2 = base_p + Vector2(cos(ang) * dist, sin(ang) * dist)
			var d: float = TerrainMath.get_forest_density(p.x, p.y)
			if d < TREE_MASK_GROVE:
				continue
			var min_sp: float = 4.6 if d > 0.76 else (5.4 if d > 0.65 else 6.4)
			if _is_clear_for_tree(p, d, _tree_positions, min_sp):
				_record_tree(p, d, rng, tree_transforms, tree_colors)
				added += 1

	# Sub-pass B: Fill remaining trees strictly inside noise-masked groves (0 trees where mask < 0.45!).
	var attempts: int = 0
	while tree_transforms.size() < TREE_TARGET and attempts < 22000:
		attempts += 1
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = sqrt(rng.randf()) * (TerrainMath.ARENA_RADIUS - 6.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		var d: float = TerrainMath.get_forest_density(p.x, p.y)
		if d < TREE_MASK_CLEAR:
			continue
		var min_sp: float
		if d > 0.76:
			min_sp = 4.6
		elif d > 0.64:
			min_sp = 5.6
		elif d > TREE_MASK_GROVE:
			min_sp = 6.8
		else:
			# Soft edge transition (0.45..0.55) keeps sparse feathering trees only.
			if rng.randf() > 0.32:
				continue
			min_sp = 8.4
		if _is_clear_for_tree(p, d, _tree_positions, min_sp):
			_record_tree(p, d, rng, tree_transforms, tree_colors)

	var tree_shader: Shader = load(TREE_DITHER_SHADER_PATH)
	var tree_mat_override: Material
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
	# Tall adults inside dense groves, smaller trees near grove edges.
	var is_interior: bool = density > 0.70
	var s: float = rng.randf_range(0.84, 1.12) if is_interior else rng.randf_range(0.70, 0.96)
	var sy: float = rng.randf_range(0.98, 1.34) if is_interior else rng.randf_range(0.68, 0.98)
	var yaw: float = rng.randf_range(0.0, TAU)
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
	tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.38, pos2.y)))
	# Slim trunk-only collider.
	_obstacle_records.append({"pos": pos2, "y": h - 0.3, "radius": 0.42 * s, "height": 7.2 * sy})
	var tint: float = rng.randf_range(0.84, 1.07)
	tree_colors.append(Color(tint * rng.randf_range(0.92, 1.04), tint, tint * rng.randf_range(0.86, 1.00)))


# ==============================================================================
# Pass 3 — Anchored Environmental Storytelling Clutter
# ==============================================================================

func _build_clutter_pass3() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x808135

	var prop_mat: StandardMaterial3D = _make_vertex_mat()
	var max_r: float = TerrainMath.ARENA_RADIUS - 4.0

	# 3A) Jagged Boulders (~150): heavily clustered at bases of steep rocky slopes (>26 deg) & tree groves.
	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	var attempts: int = 0
	var min_rock_dist: float = 3.2
	while rock_transforms.size() < ROCK_COUNT and attempts < 28000:
		attempts += 1
		if attempts == 15000:
			min_rock_dist = 2.4
		var p: Vector2
		var mode: float = rng.randf()
		if mode < 0.56:
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = sqrt(rng.randf()) * max_r
			p = Vector2(cos(ang) * rad, sin(ang) * rad)
			if not TerrainMath.has_steep_slope_nearby(p.x, p.y, 7.5, 25.5):
				continue
		elif mode < 0.90 and not _tree_positions.is_empty():
			var anchor: Vector2 = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(2.2, 6.4)
		elif not _ruin_positions.is_empty():
			var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(4.5, 11.5)
		else:
			continue

		if p.length() < SPAWN_CLEARING_RADIUS - 2.0 or p.length() > max_r:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 31.0:
			continue
		if _blocks_gateway_lane(p, 0.8):
			continue
		if _is_too_close(p, _watchtower_positions, 4.8):
			continue
		if _is_too_close(p, _wall_positions, 3.2):
			continue
		if _is_too_close(p, _tree_positions, 2.0):
			continue
		if _is_too_close(p, _rock_positions, min_rock_dist):
			continue

		_rock_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s_y: float = rng.randf_range(0.42, 1.15)
		var s_xz: float = rng.randf_range(0.62, 1.24)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.10, 0.10), yaw, rng.randf_range(-0.10, 0.10))).scaled(
			Vector3(s_xz * rng.randf_range(0.84, 1.22), s_y, s_xz * rng.randf_range(0.84, 1.22))
		)
		rock_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.36 * s_y, p.y)))
		_obstacle_records.append({"pos": p, "y": h - 0.3, "radius": 1.32 * s_xz, "height": 3.0 * s_y})
		var shade: float = rng.randf_range(0.82, 1.07)
		rock_colors.append(Color(shade * 0.98, shade, shade * 1.03))

	# 3B) Carved Stone Monoliths / Quirky Ancient Stone Heads (~10-12) perched near towers, overlooks, ruins.
	var mono_transforms: Array[Transform3D] = []
	var mono_colors: Array[Color] = []
	var high_overlook_y: float = TerrainMath.get_height_percentile(0.66)
	attempts = 0
	while mono_transforms.size() < MONOLITH_TARGET and attempts < 5000:
		attempts += 1
		var p: Vector2
		var look_target := Vector2.ZERO
		if mono_transforms.size() < _watchtower_positions.size() and attempts < 2200:
			var tp: Vector2 = _watchtower_positions[mono_transforms.size()]
			var ang: float = rng.randf_range(0.0, TAU)
			p = tp + Vector2(cos(ang), sin(ang)) * rng.randf_range(9.5, 16.5)
			look_target = Vector2.ZERO
		elif not _ruin_positions.is_empty() and rng.randf() < 0.72:
			var rp: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			p = rp + Vector2(cos(ang), sin(ang)) * rng.randf_range(6.5, 13.5)
			look_target = rp
		else:
			var ang: float = rng.randf_range(0.0, TAU)
			p = Vector2(cos(ang), sin(ang)) * rng.randf_range(38.0, 118.0)
			if TerrainMath.get_height(p.x, p.y) < high_overlook_y:
				continue
			look_target = Vector2.ZERO

		if p.length() < 26.0 or p.length() > max_r - 2.0:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 21.0:
			continue
		if _blocks_gateway_lane(p, 1.5):
			continue
		if _is_too_close(p, _watchtower_positions, 6.2):
			continue
		if _is_too_close(p, _wall_positions, 4.0):
			continue
		if _is_too_close(p, _monolith_positions, 16.0):
			continue

		_monolith_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var to_look: Vector2 = (look_target - p)
		var yaw: float = atan2(to_look.x, to_look.y) + rng.randf_range(-0.45, 0.45)
		var s: float = rng.randf_range(0.88, 1.16)
		var sy: float = rng.randf_range(0.88, 1.22)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), yaw, rng.randf_range(-0.05, 0.05))).scaled(Vector3(s, sy, s))
		mono_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.35, p.y)))
		_obstacle_records.append({"pos": p, "y": h - 0.3, "radius": 1.05 * s, "height": 4.8 * sy})
		var mshade: float = rng.randf_range(0.88, 1.08)
		mono_colors.append(Color(mshade, mshade, mshade * 0.99))

	# 3C) Weathered Wooden Fence Segments (~40) near fort walls, gateways, and watchtower approaches.
	var fence_transforms: Array[Transform3D] = []
	var fence_colors: Array[Color] = []
	var placed_fences: Array[Vector2] = []
	attempts = 0
	while fence_transforms.size() < FENCE_COUNT and attempts < 6000 and not _ruin_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(5.8, 15.0)
		var p: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 22.0:
			continue
		if _blocks_gateway_lane(p, 0.2):
			continue
		if _is_too_close(p, _watchtower_positions, 4.6):
			continue
		if _is_too_close(p, _wall_positions, 3.0):
			continue
		if _is_too_close(p, placed_fences, 3.8):
			continue
		placed_fences.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var yaw: float = ang + PI * 0.5 + rng.randf_range(-0.22, 0.22)
		var s: float = rng.randf_range(0.88, 1.12)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		fence_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.14, p.y)))
		var fshade: float = rng.randf_range(0.86, 1.06)
		fence_colors.append(Color(fshade, fshade * 0.96, fshade * 0.92))

	# 3D) Stacked Wooden Crates/Barrels (~34) & Clay Pots (~22) strictly near watchtowers / ruin walls.
	var crate_transforms: Array[Transform3D] = []
	var crate_colors: Array[Color] = []
	var pot_transforms: Array[Transform3D] = []
	var pot_colors: Array[Color] = []
	var ruin_clutter_anchors: Array[Vector2] = []
	ruin_clutter_anchors.append_array(_watchtower_positions)
	ruin_clutter_anchors.append_array(_wall_positions)
	var placed_crates: Array[Vector2] = []

	attempts = 0
	while crate_transforms.size() < CRATE_BARREL_COUNT and attempts < 5000 and not ruin_clutter_anchors.is_empty():
		attempts += 1
		var anchor: Vector2 = ruin_clutter_anchors[rng.randi_range(0, ruin_clutter_anchors.size() - 1)]
		var is_tower: bool = _is_too_close(anchor, _watchtower_positions, 1.0)
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(3.8, 8.2) if is_tower else rng.randf_range(2.2, 6.2)
		var p: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() > max_r or TerrainMath.get_slope_degrees(p.x, p.y) > 22.0:
			continue
		if _blocks_gateway_lane(p, 0.5):
			continue
		if _is_too_close(p, _watchtower_positions, 3.2):
			continue
		if _is_too_close(p, placed_crates, 1.7):
			continue
		placed_crates.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.86, 1.18)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		crate_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.08, p.y)))
		var cshade: float = rng.randf_range(0.88, 1.08)
		crate_colors.append(Color(cshade, cshade * 0.96, cshade * 0.92))

	attempts = 0
	while pot_transforms.size() < CLAY_POT_COUNT and attempts < 4000 and not _ruin_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _ruin_positions[rng.randi_range(0, _ruin_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(3.4, 8.8)
		var p: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.length() > max_r or TerrainMath.get_slope_degrees(p.x, p.y) > 22.0:
			continue
		if _blocks_gateway_lane(p, 0.2):
			continue
		if _is_too_close(p, _watchtower_positions, 3.0):
			continue
		if _is_too_close(p, placed_crates, 1.15):
			continue
		placed_crates.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.85, 1.25)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(Vector3(s, s, s))
		pot_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.06, p.y)))
		var pshade: float = rng.randf_range(0.88, 1.08)
		pot_colors.append(Color(pshade, pshade * 0.94, pshade * 0.90))

	# 3E) Mossy Fallen Logs (~45) tucked around tree groves.
	var log_transforms: Array[Transform3D] = []
	var log_colors: Array[Color] = []
	attempts = 0
	while log_transforms.size() < LOG_COUNT and attempts < 12000 and not _tree_positions.is_empty():
		attempts += 1
		var anchor: Vector2 = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(2.6, 7.6)
		if p.length() < SPAWN_CLEARING_RADIUS or p.length() > max_r - 1.5:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 21.0 or TerrainMath.is_in_valley_trough(p.x, p.y):
			continue
		if _blocks_gateway_lane(p, 0.8):
			continue
		if _is_too_close(p, _ruin_positions, 4.8):
			continue
		if _is_too_close(p, _tree_positions, 2.2):
			continue
		if _is_too_close(p, _rock_positions, 2.4):
			continue
		if _is_too_close(p, _log_positions, 4.8):
			continue
		_log_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var n: Vector3 = TerrainMath.get_normal(p.x, p.y)
		var s: float = rng.randf_range(0.78, 1.18)
		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt_basis: Basis = _align_up(n, yaw).scaled(Vector3(s, s, s))
		log_transforms.append(Transform3D(tilt_basis, Vector3(p.x, h + 0.24 * s, p.y)))
		_obstacle_records.append({"pos": p, "y": h - 0.1, "radius": 1.45 * s, "height": 1.2 * s})
		var lshade: float = rng.randf_range(0.86, 1.06)
		log_colors.append(Color(lshade, lshade * 0.98, lshade * 0.95))

	# 3F) Giant Red-Cap Forest Toadstools / Mushrooms (~70) tucked around tree bases, logs & rocks.
	var mush_transforms: Array[Transform3D] = []
	var mush_colors: Array[Color] = []
	attempts = 0
	while mush_transforms.size() < MUSHROOM_COUNT and attempts < 9000 and not _tree_positions.is_empty():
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
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(1.4, 4.4)
		if p.length() < SPAWN_CLEARING_RADIUS - 3.0 or p.length() > max_r:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 25.0:
			continue
		if _blocks_gateway_lane(p, 0.2):
			continue
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.75, 1.38)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(Vector3(s, s * rng.randf_range(0.85, 1.22), s))
		mush_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.08, p.y)))
		var msh: float = rng.randf_range(0.90, 1.08)
		mush_colors.append(Color(msh, msh, msh))

	# 3G) Chunky Bushes (~130) tucked around tree bases, boulders & ruin walls.
	var bush_transforms: Array[Transform3D] = []
	var bush_colors: Array[Color] = []
	attempts = 0
	while bush_transforms.size() < BUSH_COUNT and attempts < 14000 and not _tree_positions.is_empty():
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
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(1.6, 4.8)
		if p.length() < SPAWN_CLEARING_RADIUS - 3.0 or p.length() > max_r:
			continue
		if TerrainMath.get_slope_degrees(p.x, p.y) > 26.0:
			continue
		if _blocks_gateway_lane(p, 0.4):
			continue
		_bush_positions.append(p)
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.72, 1.30)
		var sy: float = s * rng.randf_range(0.78, 1.22)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		bush_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.14, p.y)))
		var bc: Color = Color.html("#4A6E35").lerp(Color.html("#6D904A"), rng.randf())
		var bshade: float = rng.randf_range(0.88, 1.07)
		bush_colors.append(Color(clampf(bc.r * bshade, 0.0, 1.0), clampf(bc.g * bshade, 0.0, 1.0), clampf(bc.b * bshade, 0.0, 1.0)))

	# 3H) Grass Tufts (~240) anchored around trees, rocks, bushes, logs & ruins (never scattered on bare grass).
	var tuft_transforms: Array[Transform3D] = []
	var tuft_colors: Array[Color] = []
	attempts = 0
	while tuft_transforms.size() < GRASS_TUFT_COUNT and attempts < 14000:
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
		var p: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * rng.randf_range(1.1, 4.4)
		if p.length() > max_r or TerrainMath.get_slope_degrees(p.x, p.y) > 27.0:
			continue
		var h: float = TerrainMath.get_height(p.x, p.y)
		var s: float = rng.randf_range(0.84, 1.46)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.90, 1.32), s))
		tuft_transforms.append(Transform3D(basis, Vector3(p.x, h - 0.05, p.y)))
		var gcol: Color = Color.html("#55743D").lerp(Color.html("#749452"), rng.randf())
		var gshade: float = rng.randf_range(0.92, 1.06)
		tuft_colors.append(Color(clampf(gcol.r * gshade, 0.0, 1.0), clampf(gcol.g * gshade, 0.0, 1.0), clampf(gcol.b * gshade, 0.0, 1.0)))

	var grass_tuft_mat: StandardMaterial3D = _make_vertex_mat()
	grass_tuft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_add_multimesh("Rocks", _build_rock_mesh(), prop_mat, rock_transforms, rock_colors)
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


func _align_up(normal: Vector3, yaw: float) -> Basis:
	var up: Vector3 = normal.normalized()
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = up.cross(fwd)
	if right.length_squared() < 1e-5:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	fwd = right.cross(up).normalized()
	return Basis(right, up, fwd)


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
	return mmi


func _is_too_close(candidate: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for p: Vector2 in existing:
		if candidate.distance_squared_to(p) < min_sq:
			return true
	return false


# ==============================================================================
# Procedural Low-Poly PS1 Meshes
# ==============================================================================

func _build_watchtower_mesh() -> ArrayMesh:
	# Circular weathered mossy stone watchtower / "lighthouse" tower (~15.8m base height).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_dark := Color.html("#46494F")
	var stone_mid := Color.html("#61656B")
	var stone_hi := Color.html("#797C82")
	var moss := Color.html("#447C36")
	var wood_dark := Color.html("#4B311E")

	# Broad stepped foundation skirt so hillside seating always looks rock-solid.
	_add_cylinder_prism(st, -1.2, 1.8, 3.35, 2.85, 8, stone_dark)
	# Tapered main stone tower shaft.
	_add_cylinder_prism(st, 1.8, 11.4, 2.75, 2.15, 8, stone_mid)
	# Corbeled stone balcony ring near top.
	_add_cylinder_prism(st, 11.3, 12.15, 2.35, 2.88, 8, stone_dark)
	_add_cylinder_prism(st, 12.15, 12.85, 2.88, 2.88, 8, stone_hi)
	# Flat balcony deck cap.
	var deck_c := Vector3(0.0, 12.85, 0.0)
	for i: int in range(8):
		var a0: float = TAU * float(i) / 8.0
		var a1: float = TAU * float(i + 1) / 8.0
		_add_flat_tri(st, deck_c, Vector3(cos(a1) * 2.88, 12.85, sin(a1) * 2.88), Vector3(cos(a0) * 2.88, 12.85, sin(a0) * 2.88), stone_dark)

	# Broken crenellated battlements around rim (skipping a couple for ruined silhouette).
	var merlon_h: Array[float] = [1.45, 0.85, 1.60, 0.45, 1.50, 1.15, 0.65, 1.35]
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0 + 0.2
		var mx: float = cos(a) * 2.48
		var mz: float = sin(a) * 2.48
		var mh: float = merlon_h[i]
		_add_box_prism(st, Vector3(mx, 12.85, mz), Vector3(0.60, mh, 0.60), stone_mid if (i % 2 == 0) else stone_hi)
		if i % 2 == 0:
			_add_box_prism(st, Vector3(mx, 12.85 + mh, mz), Vector3(0.56, 0.26, 0.56), moss)

	# Recessed wooden doorway frame + lintel at ground level.
	_add_box_prism(st, Vector3(0.0, 0.6, 2.75), Vector3(0.95, 2.4, 0.35), wood_dark)
	_add_box_prism(st, Vector3(0.0, 3.0, 2.85), Vector3(1.25, 0.48, 0.50), stone_hi)

	# Lantern brazier stone cage struts & conical cap crown (flame sits at y = 14.15).
	_add_cylinder_prism(st, 12.85, 13.75, 1.18, 0.88, 6, stone_dark)
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0 + PI * 0.25
		_add_box_prism(st, Vector3(cos(a) * 0.92, 13.70, sin(a) * 0.92), Vector3(0.16, 1.72, 0.16), stone_dark)
	# Ruined stone roof cap hovering over brazier.
	_add_cylinder_prism(st, 15.35, 16.55, 1.55, 0.22, 6, stone_dark)
	_add_box_prism(st, Vector3(0.4, 15.95, -0.3), Vector3(0.45, 0.26, 0.45), moss)

	# Clinging moss patches on lower/mid shaft.
	_add_box_prism(st, Vector3(2.25, 4.2, 0.4), Vector3(0.42, 0.72, 0.65), moss)
	_add_box_prism(st, Vector3(-2.15, 7.6, -0.5), Vector3(0.40, 0.62, 0.60), moss.darkened(0.06))
	_add_box_prism(st, Vector3(0.6, 11.4, -2.55), Vector3(0.75, 0.36, 0.42), moss)
	return st.commit()


func _build_lantern_flame_mesh() -> ArrayMesh:
	# Glowing diamond brazier flame perched inside the watchtower lantern cage.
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
	# Towering mossy stone ruin archway (~9.8m tall, ~6.0m wide clear opening for clean slides/bhops).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#62656A")
	var stone_dark := Color.html("#484B50")
	var stone_light := Color.html("#7A7D82")
	var moss_cap := Color.html("#467F38")

	# Twin stepped stone pillars spaced wide at x = +/- 3.85m.
	for sx: float in [-3.85, 3.85]:
		_add_box_prism(st, Vector3(sx, -0.5, 0.0), Vector3(1.16, 1.65, 1.18), stone_dark)
		_add_box_prism(st, Vector3(sx, 1.15, 0.0), Vector3(0.88, 6.05, 0.90), stone_main)
		_add_box_prism(st, Vector3(sx, 7.20, 0.0), Vector3(1.10, 0.72, 1.10), stone_light)

	# Heavy carved lintel beam & keystone crown (7.92m clearance underneath!).
	_add_box_prism(st, Vector3(0.0, 7.92, 0.0), Vector3(5.05, 1.18, 1.02), stone_main)
	_add_box_prism(st, Vector3(0.0, 9.10, 0.0), Vector3(1.22, 0.74, 1.16), stone_light)
	_add_box_prism(st, Vector3(-2.6, 9.10, 0.16), Vector3(1.45, 0.34, 0.84), moss_cap)
	_add_box_prism(st, Vector3(2.8, 9.10, -0.18), Vector3(1.50, 0.32, 0.86), moss_cap.darkened(0.06))
	_add_box_prism(st, Vector3(0.0, 9.84, 0.0), Vector3(1.02, 0.28, 0.96), moss_cap)
	# Tumbled accent stone beside right pillar.
	_add_box_prism(st, Vector3(5.35, -0.2, 0.95), Vector3(0.80, 1.25, 0.72), stone_dark)
	_add_box_prism(st, Vector3(5.35, 1.05, 0.95), Vector3(0.74, 0.24, 0.66), moss_cap)
	return st.commit()


func _build_fort_wall_mesh() -> ArrayMesh:
	# Broken medieval fort wall L-corner (~5.2m base height; 4.5m..6.3m scaled).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#606368")
	var stone_dark := Color.html("#46494F")
	var stone_light := Color.html("#787B81")
	var moss_cap := Color.html("#457E37")

	# Corner buttress pier.
	_add_box_prism(st, Vector3(0.0, -0.6, 0.0), Vector3(1.38, 5.45, 1.38), stone_dark)
	_add_box_prism(st, Vector3(0.0, 4.85, 0.0), Vector3(1.48, 0.52, 1.48), stone_light)
	_add_box_prism(st, Vector3(0.0, 5.37, 0.0), Vector3(1.02, 0.26, 0.98), moss_cap)

	# Wing A extending along +X.
	_add_box_prism(st, Vector3(2.65, -0.6, 0.0), Vector3(1.75, 4.35, 0.96), stone_main)
	_add_box_prism(st, Vector3(2.10, 3.75, 0.0), Vector3(0.68, 0.96, 0.94), stone_light)
	_add_box_prism(st, Vector3(3.65, 3.75, 0.0), Vector3(0.62, 0.62, 0.92), stone_dark)
	_add_box_prism(st, Vector3(2.10, 4.71, 0.0), Vector3(0.62, 0.24, 0.86), moss_cap)
	_add_box_prism(st, Vector3(4.95, -0.6, 0.25), Vector3(0.85, 1.95, 0.82), stone_dark)

	# Wing B extending along +Z (broken shorter L-return).
	_add_box_prism(st, Vector3(0.0, -0.6, 2.35), Vector3(0.94, 3.90, 1.55), stone_main)
	_add_box_prism(st, Vector3(0.0, 3.30, 1.95), Vector3(0.90, 0.88, 0.62), stone_light)
	_add_box_prism(st, Vector3(0.0, 4.18, 1.95), Vector3(0.84, 0.24, 0.56), moss_cap.darkened(0.05))
	_add_box_prism(st, Vector3(-0.35, -0.6, 4.35), Vector3(0.75, 1.38, 0.72), stone_dark)
	return st.commit()


func _build_ancient_head_monolith_mesh() -> ArrayMesh:
	# Quirky carved ancient stone head / rune monolith (~4.8m tall).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_dark := Color.html("#4A4D53")
	var stone_mid := Color.html("#6A6E74")
	var stone_hi := Color.html("#82868D")
	var eye_shadow := Color.html("#272B30")
	var moss := Color.html("#468237")

	# Pedestal base.
	_add_box_prism(st, Vector3(0.0, -0.4, 0.0), Vector3(1.18, 0.95, 1.12), stone_dark)
	# Monolith torso/chin block tapering slightly backward.
	_add_box_prism(st, Vector3(0.0, 0.55, 0.0), Vector3(0.96, 1.25, 0.88), stone_mid)
	# Broad face block.
	_add_box_prism(st, Vector3(0.0, 1.80, 0.04), Vector3(1.04, 2.35, 0.96), stone_mid)
	# Heavy overhanging brow ridge.
	_add_box_prism(st, Vector3(0.0, 3.65, 0.34), Vector3(1.12, 0.52, 0.82), stone_hi)
	# Deep-set carved eye sockets (dark stone recesses).
	_add_box_prism(st, Vector3(-0.44, 3.05, 0.96), Vector3(0.24, 0.36, 0.14), eye_shadow)
	_add_box_prism(st, Vector3(0.44, 3.05, 0.96), Vector3(0.24, 0.36, 0.14), eye_shadow)
	# Prominent blocky Easter-Island-style nose!
	_add_box_prism(st, Vector3(0.0, 2.38, 1.06), Vector3(0.22, 1.02, 0.28), stone_hi)
	# Carved stern mouth slit.
	_add_box_prism(st, Vector3(0.0, 1.82, 0.96), Vector3(0.44, 0.14, 0.12), eye_shadow)
	# Stone ears/side lugs.
	_add_box_prism(st, Vector3(-1.12, 2.25, -0.05), Vector3(0.18, 1.08, 0.42), stone_dark)
	_add_box_prism(st, Vector3(1.12, 2.25, -0.05), Vector3(0.18, 1.08, 0.42), stone_dark)
	# Crown cap + lush moss toupee.
	_add_box_prism(st, Vector3(0.0, 4.15, 0.0), Vector3(0.92, 0.46, 0.86), stone_dark)
	_add_box_prism(st, Vector3(-0.18, 4.55, 0.18), Vector3(0.86, 0.28, 0.72), moss)
	_add_box_prism(st, Vector3(0.42, 4.15, 0.44), Vector3(0.38, 0.22, 0.42), moss.lightened(0.06))
	return st.commit()


func _build_wood_fence_mesh() -> ArrayMesh:
	# Weathered timber post-and-rail fence segment (~3.8m wide, ~1.4m tall).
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
	# Stacked wooden crate + side banded barrel cluster.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crate_dark := Color.html("#5C3D23")
	var crate_mid := Color.html("#855B34")
	var crate_trim := Color.html("#9E7043")
	var iron := Color.html("#3E434A")

	# Large bottom crate.
	_add_box_prism(st, Vector3(-0.35, 0.0, 0.0), Vector3(0.58, 1.02, 0.58), crate_mid)
	_add_box_prism(st, Vector3(-0.35, 0.90, 0.0), Vector3(0.62, 0.14, 0.62), crate_trim)
	_add_box_prism(st, Vector3(-0.35, 0.0, 0.0), Vector3(0.62, 0.14, 0.62), crate_dark)
	# Smaller upper tilted crate corner.
	_add_box_prism(st, Vector3(-0.22, 1.02, 0.05), Vector3(0.36, 0.68, 0.36), crate_trim)
	# Side wooden barrel with dark iron bands.
	_add_cylinder_prism_at(st, Vector3(0.66, 0.0, 0.24), 0.0, 1.12, 0.40, 0.42, 7, crate_dark)
	_add_cylinder_prism_at(st, Vector3(0.66, 0.0, 0.24), 0.16, 0.26, 0.44, 0.44, 7, iron)
	_add_cylinder_prism_at(st, Vector3(0.66, 0.0, 0.24), 0.82, 0.92, 0.44, 0.44, 7, iron)
	# Barrel top lid.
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
	# Pair of chunky terracotta PS1 amphora / clay pots.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clay_dark := Color.html("#8B472D")
	var clay_mid := Color.html("#B5633F")
	var clay_hi := Color.html("#CC7B52")
	var inner_dark := Color.html("#3A2016")

	# Tall pot.
	_add_cylinder_prism_at(st, Vector3(-0.22, 0.0, 0.0), 0.0, 0.46, 0.26, 0.42, 7, clay_dark)
	_add_cylinder_prism_at(st, Vector3(-0.22, 0.0, 0.0), 0.46, 0.82, 0.42, 0.24, 7, clay_mid)
	_add_cylinder_prism_at(st, Vector3(-0.22, 0.0, 0.0), 0.82, 0.98, 0.24, 0.30, 7, clay_hi)
	var c1 := Vector3(-0.22, 0.96, 0.0)
	for i: int in range(7):
		var a0: float = TAU * float(i) / 7.0
		var a1: float = TAU * float(i + 1) / 7.0
		_add_flat_tri(st, c1, c1 + Vector3(cos(a1) * 0.26, 0.0, sin(a1) * 0.26), c1 + Vector3(cos(a0) * 0.26, 0.0, sin(a0) * 0.26), inner_dark)

	# Squat companion pot.
	_add_cylinder_prism_at(st, Vector3(0.42, 0.0, 0.18), 0.0, 0.32, 0.22, 0.34, 6, clay_dark)
	_add_cylinder_prism_at(st, Vector3(0.42, 0.0, 0.18), 0.32, 0.56, 0.34, 0.22, 6, clay_mid)
	_add_cylinder_prism_at(st, Vector3(0.42, 0.0, 0.18), 0.56, 0.68, 0.22, 0.26, 6, clay_hi)
	return st.commit()


func _build_red_mushroom_mesh() -> ArrayMesh:
	# Giant stylized PS1 red-cap forest toadstool with cream spots (~1.6m tall).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stem_col := Color.html("#E8DEC6")
	var stem_shadow := Color.html("#C2B496")
	var cap_red := Color.html("#CC2E2B")
	var cap_hi := Color.html("#E64A3E")
	var spot_cream := Color.html("#F7F0DC")

	# Plump curved stem.
	_add_oriented_cylinder(st, Vector3(0.0, 0.0, 0.0), Vector3(0.08, 0.62, 0.04), 0.28, 0.22, 6, stem_shadow)
	_add_oriented_cylinder(st, Vector3(0.08, 0.58, 0.04), Vector3(0.0, 1.15, 0.0), 0.22, 0.20, 6, stem_col)

	# Oversized dome cap.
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

	# Chunky cream toadstool spots perched on cap dome.
	_add_box_prism(st, Vector3(0.38, 1.40, 0.30), Vector3(0.18, 0.12, 0.18), spot_cream)
	_add_box_prism(st, Vector3(-0.42, 1.36, 0.22), Vector3(0.16, 0.11, 0.16), spot_cream)
	_add_box_prism(st, Vector3(0.08, 1.38, -0.46), Vector3(0.17, 0.11, 0.17), spot_cream)
	_add_box_prism(st, Vector3(-0.18, 1.56, -0.08), Vector3(0.14, 0.10, 0.14), spot_cream)
	return st.commit()


func _build_round_canopy_tree_mesh() -> ArrayMesh:
	# Slimmer multi-puff PS1 Megabonk tree silhouette (~10.4m base height).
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

	# 3 compact, distinct blocky leafy canopy puffs.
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
# Exact HeightMapShape3D Terrain Collider + Invisible Perimeter Walls
# ==============================================================================

func _build_terrain_colliders() -> void:
	_ground_collider = StaticBody3D.new()
	_ground_collider.name = "TerrainCollider"
	_ground_collider.collision_layer = ObjectiveConfig.GROUND_COLLISION_LAYER_BIT
	_ground_collider.collision_mask = 0

	# 1) Single solid HeightMapShape3D matching the visual NE->SW mesh diagonal exactly!
	var hm := HeightMapShape3D.new()
	hm.map_width = TerrainMath.VERTS_PER_SIDE
	hm.map_depth = TerrainMath.VERTS_PER_SIDE
	hm.map_data = TerrainMath.get_heights_array().duplicate()

	var hm_cs := CollisionShape3D.new()
	hm_cs.name = "TerrainHeightMap"
	hm_cs.shape = hm
	hm_cs.scale = Vector3(TerrainMath.CELL_SIZE, 1.0, TerrainMath.CELL_SIZE)
	hm_cs.position = Vector3.ZERO
	_ground_collider.add_child(hm_cs)

	# 2) Invisible perimeter walls strictly outside [-HALF_WORLD, +HALF_WORLD] (+/-135.0m).
	var hw: float = TerrainMath.HALF_WORLD
	var t: float = PERIMETER_WALL_THICKNESS
	var bottom_y: float = TerrainMath.get_skirt_y()
	var wall_top_y: float = TerrainMath.get_highest_y() + PERIMETER_WALL_TOP_PAD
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
