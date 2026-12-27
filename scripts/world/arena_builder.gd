class_name ArenaBuilder
extends Node3D

const TREE_COUNT: int = 128
const MIN_TREE_SPACING: float = 11.2
const ROCK_COUNT: int = 110
const BUSH_COUNT: int = 40
const LOG_COUNT: int = 23
const STUMP_COUNT: int = 12
const LANDMARK_MIN_COUNT: int = 14
const LANDMARK_MAX_COUNT: int = 18
const GRASS_TUFT_COUNT: int = 80
const SPAWN_CLEARING_RADIUS: float = 22.0
const POCKET_CLEARING_RADIUS: float = 14.0
const CLUTTER_VIS_RANGE_END: float = 65.0
const CLUTTER_VIS_RANGE_MARGIN: float = 8.0
const LIP_OUTWARD_OFFSET: float = 0.05
const LIP_MAX_DEPTH: float = 1.25
const GRASS_UV_METERS: float = 6.5
const CLIFF_UV_METERS_U: float = 5.5
const CLIFF_UV_METERS_V: float = 4.2
const LIP_UV_METERS_U: float = 5.5
const WALL_EPS: float = 0.005
const RIM_RING_COUNT: int = 2
const PERIMETER_WALL_THICKNESS: float = 4.0
const PERIMETER_WALL_TOP_PAD: float = 48.0

const TREE_DITHER_SHADER_PATH: String = "res://scripts/shaders/tree_dither.gdshader"

var _grass_mat: StandardMaterial3D
var _cliff_mat: StandardMaterial3D
var _lip_mat: StandardMaterial3D
var _tree_mat: ShaderMaterial
var _terrain_mesh: ArrayMesh
var _ground_collider: StaticBody3D
var _obstacle_collider: StaticBody3D
var _tree_positions: Array[Vector2] = []
var _ruin_positions: Array[Vector2] = []
var _obstacle_records: Array[Dictionary] = []
var _tile_collider_count: int = 0
var _prop_counts: Dictionary = {}


func _ready() -> void:
	TerrainMath.ensure_initialized()
	_build_environment()
	_build_terrain()
	_build_landmarks()
	_build_props()
	_build_grass_tufts()
	_build_terrain_colliders()


func rebuild_for_seed(new_seed: int) -> void:
	TerrainMath.regenerate(new_seed)
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_tree_positions.clear()
	_ruin_positions.clear()
	_obstacle_records.clear()
	_tile_collider_count = 0
	_prop_counts.clear()
	_terrain_mesh = null
	_ground_collider = null
	_obstacle_collider = null
	_build_environment()
	_build_terrain()
	_build_landmarks()
	_build_props()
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
	return TerrainMath.ARENA_RADIUS - 10.0


func get_playable_bounds() -> Rect2:
	var r: float = get_playable_radius()
	return Rect2(Vector2(-r, -r), Vector2(r * 2.0, r * 2.0))


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color.html("#52A2DE")
	sky_mat.sky_horizon_color = Color.html("#84C6E6")
	sky_mat.sky_curve = 0.16
	sky_mat.ground_horizon_color = Color.html("#74B8DC")
	sky_mat.ground_bottom_color = Color.html("#4C88AA")
	sky_mat.ground_curve = 0.25
	sky_mat.sun_angle_max = 32.0
	sky_mat.sun_curve = 0.16

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color.html("#98CAE0")
	env.ambient_light_sky_contribution = 0.56
	env.ambient_light_energy = 0.96
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color.html("#74B8DC")
	env.fog_depth_begin = 46.0
	env.fog_depth_end = 195.0
	env.fog_depth_curve = 1.05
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


func _corner_top_ao(gx: int, gz: int, corner_du: int, corner_dv: int, h: float) -> float:
	# Gentle corner AO where flat/ramp decks touch taller neighboring cliff faces.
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
	return 1.0 - minf(float(taller) * 0.08, 0.18)


func _rim_hash01(gx: int, gz: int) -> float:
	var s: int = TerrainMath.get_seed()
	var n: int = (gx * 374761393 + gz * 668265263 + s * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


func _get_cell_corners_with_rim(gx: int, gz: int, gs: int) -> Vector4:
	# Playable interior grid [0..gs-1, 0..gs-1].
	if gx >= 0 and gx < gs and gz >= 0 and gz < gs:
		return TerrainMath.get_tile_corners(gx, gz)

	# Non-playable outer 2-ring enclosed canyon rim (20m-36m above border tiles).
	var bx: int = clampi(gx, 0, gs - 1)
	var bz: int = clampi(gz, 0, gs - 1)
	var border_base: float = TerrainMath.get_tile_base_height(bx, bz)
	var ring: int = maxi(maxi(-gx, gx - (gs - 1)), maxi(-gz, gz - (gs - 1)))
	var h_noise: float = _rim_hash01(gx, gz)
	var wave: float = 0.5 + 0.5 * sin(float(gx) * 0.65 + float(gz) * 0.45 + float(TerrainMath.get_seed() % 97) * 0.37)
	var blend_n: float = clampf(h_noise * 0.62 + wave * 0.38, 0.0, 1.0)
	var rise: float
	if ring == 1:
		rise = lerpf(20.0, 28.0, blend_n)
	else:
		rise = lerpf(28.0, 36.0, blend_n)
	var rim_y: float = border_base + rise
	return Vector4(rim_y, rim_y, rim_y, rim_y)


func _grass_corner_tint(wx: float, wz: float, h: float, low_y: float, span_y: float, is_ramp: bool) -> Color:
	var ht: float = clampf((h - low_y) / maxf(span_y, 0.001), 0.0, 1.0)
	var und_n: float = clampf(TerrainMath.get_undulation_at(wx, wz) / TerrainMath.UNDULATION_AMP * 0.5 + 0.5, 0.0, 1.0)
	var blend: float = clampf(ht * 0.80 + und_n * 0.20, 0.0, 1.0)
	# Gentle, calm olive-sage elevation shading so Gladius & enemies read crisply everywhere.
	var valley_col := Color(0.88, 0.93, 0.85, 1.0)
	var ridge_col := Color(1.08, 1.09, 0.97, 1.0)
	var c: Color = valley_col.lerp(ridge_col, blend)
	if is_ramp:
		c = Color(
			clampf(c.r * 1.05, 0.0, 1.15),
			clampf(c.g * 1.03, 0.0, 1.15),
			clampf(c.b * 0.92, 0.0, 1.15),
			1.0
		)
	return c


func _build_terrain() -> void:
	var st_top := SurfaceTool.new()
	st_top.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_wall := SurfaceTool.new()
	st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_lip := SurfaceTool.new()
	st_lip.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gs: int = TerrainMath.GRID_SIZE
	var ts: float = TerrainMath.TILE_SIZE
	var skirt_y: float = TerrainMath.get_skirt_y()
	var low_y: float = TerrainMath.get_lowest_y()
	var span_y: float = maxf(TerrainMath.get_highest_y() - low_y, 1.0)
	var outer_min: int = -RIM_RING_COUNT
	var outer_max: int = gs + RIM_RING_COUNT - 1

	var wall_top_tint := Color(1.04, 1.00, 0.94)
	var wall_bot_tint := Color(0.72, 0.66, 0.62)
	var rim_top_tint := Color(0.78, 0.88, 0.80, 1.0)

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

			var col_nw: Color
			var col_ne: Color
			var col_se: Color
			var col_sw: Color

			if is_playable:
				var is_ramp: bool = TerrainMath.get_ramp_dir(gx, gz) != TerrainMath.RAMP_FLAT
				col_nw = _grass_corner_tint(x0, z0, h_nw, low_y, span_y, is_ramp) * _corner_top_ao(gx, gz, 0, 0, h_nw)
				col_ne = _grass_corner_tint(x1, z0, h_ne, low_y, span_y, is_ramp) * _corner_top_ao(gx, gz, 1, 0, h_ne)
				col_se = _grass_corner_tint(x1, z1, h_se, low_y, span_y, is_ramp) * _corner_top_ao(gx, gz, 1, 1, h_se)
				col_sw = _grass_corner_tint(x0, z1, h_sw, low_y, span_y, is_ramp) * _corner_top_ao(gx, gz, 0, 1, h_sw)
			else:
				var rim_shade: float = lerpf(0.86, 1.06, _rim_hash01(gx + 19, gz - 11))
				var rc := Color(rim_top_tint.r * rim_shade, rim_top_tint.g * rim_shade, rim_top_tint.b * rim_shade, 1.0)
				col_nw = rc
				col_ne = rc
				col_se = rc
				col_sw = rc
			col_nw.a = 1.0
			col_ne.a = 1.0
			col_se.a = 1.0
			col_sw.a = 1.0

			# Surface 0: world-meter UV tiled grass top / slideable ramp deck / canyon rim crest.
			var u_x0: float = x0 / GRASS_UV_METERS
			var u_x1: float = x1 / GRASS_UV_METERS
			var v_z0: float = z0 / GRASS_UV_METERS
			var v_z1: float = z1 / GRASS_UV_METERS
			_add_uv_quad(
				st_top,
				p_nw, p_ne, p_se, p_sw,
				Vector2(u_x0, v_z0), Vector2(u_x1, v_z0), Vector2(u_x1, v_z1), Vector2(u_x0, v_z1),
				col_nw, col_ne, col_se, col_sw
			)

			# Surface 1 (cliff walls & ramp side wedges) + Surface 2 (hanging grass overhang lips).
			# +X edge (East neighbor gx+1, gz)
			var e_in: bool = (gx + 1 <= outer_max)
			var e_nc: Vector4 = _get_cell_corners_with_rim(gx + 1, gz, gs) if e_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall_and_lip(
				st_wall, st_lip,
				x1, z1, h_se, e_nc.z,
				x1, z0, h_ne, e_nc.x,
				z1, z0,
				Vector3.RIGHT,
				wall_top_tint, wall_bot_tint
			)

			# -X edge (West neighbor gx-1, gz)
			var w_in: bool = (gx - 1 >= outer_min)
			var w_nc: Vector4 = _get_cell_corners_with_rim(gx - 1, gz, gs) if w_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall_and_lip(
				st_wall, st_lip,
				x0, z0, h_nw, w_nc.y,
				x0, z1, h_sw, w_nc.w,
				z0, z1,
				Vector3.LEFT,
				wall_top_tint, wall_bot_tint
			)

			# +Z edge (South neighbor gx, gz+1)
			var s_in: bool = (gz + 1 <= outer_max)
			var s_nc: Vector4 = _get_cell_corners_with_rim(gx, gz + 1, gs) if s_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall_and_lip(
				st_wall, st_lip,
				x0, z1, h_sw, s_nc.x,
				x1, z1, h_se, s_nc.y,
				x0, x1,
				Vector3.BACK,
				wall_top_tint, wall_bot_tint
			)

			# -Z edge (North neighbor gx, gz-1)
			var n_in: bool = (gz - 1 >= outer_min)
			var n_nc: Vector4 = _get_cell_corners_with_rim(gx, gz - 1, gs) if n_in else Vector4(skirt_y, skirt_y, skirt_y, skirt_y)
			_emit_wall_and_lip(
				st_wall, st_lip,
				x1, z0, h_ne, n_nc.w,
				x0, z0, h_nw, n_nc.z,
				x1, x0,
				Vector3.FORWARD,
				wall_top_tint, wall_bot_tint
			)

	st_top.index()
	st_wall.index()
	st_lip.index()

	# 1 single batched ArrayMesh with 3 clean surfaces (3 draw calls for entire terrain + towering canyon rim).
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


func _cardinal_face_shade(normal: Vector3) -> float:
	if normal.z > 0.5:
		return 1.00 # +Z South (sun-facing)
	if normal.x < -0.5:
		return 0.94 # -X West (sun-glancing)
	if normal.x > 0.5:
		return 0.91 # +X East (cool sky fill)
	return 0.88 # -Z North (cool sky fill, never pitch-black)


func _emit_wall_and_lip(
	st_wall: SurfaceTool,
	st_lip: SurfaceTool,
	x0: float, z0: float, h0: float, nh0: float,
	x1: float, z1: float, h1: float, nh1: float,
	edge_coord0: float, edge_coord1: float,
	normal: Vector3,
	top_tint: Color,
	bot_tint: Color
) -> void:
	var d0: float = h0 - nh0
	var d1: float = h1 - nh1
	if d0 <= WALL_EPS and d1 <= WALL_EPS:
		return

	# Handle general edge crossings (e.g. opposing ramps) cleanly with zero diagonal fins or gaps.
	var sx0: float = x0
	var sz0: float = z0
	var sh0: float = h0
	var snh0: float = nh0
	var ec0: float = edge_coord0
	var sx1: float = x1
	var sz1: float = z1
	var sh1: float = h1
	var snh1: float = nh1
	var ec1: float = edge_coord1

	if d0 > WALL_EPS and d1 < -WALL_EPS:
		var t: float = clampf(d0 / (d0 - d1), 0.0, 1.0)
		sx1 = lerpf(x0, x1, t)
		sz1 = lerpf(z0, z1, t)
		sh1 = lerpf(h0, h1, t)
		snh1 = sh1
		ec1 = lerpf(edge_coord0, edge_coord1, t)
		d1 = 0.0
	elif d0 < -WALL_EPS and d1 > WALL_EPS:
		var t: float = clampf(-d0 / (d1 - d0), 0.0, 1.0)
		sx0 = lerpf(x0, x1, t)
		sz0 = lerpf(z0, z1, t)
		sh0 = lerpf(h0, h1, t)
		snh0 = sh0
		ec0 = lerpf(edge_coord0, edge_coord1, t)
		d0 = 0.0

	# Snap flush zero-height wedge endpoints so ramp-side right triangles meet corners cleanly.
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

	var face_shade: float = _cardinal_face_shade(normal)
	var tc := Color(top_tint.r * face_shade, top_tint.g * face_shade, top_tint.b * face_shade, 1.0)
	var bc := Color(bot_tint.r * face_shade, bot_tint.g * face_shade, bot_tint.b * face_shade, 1.0)

	var a := Vector3(sx0, sh0, sz0)
	var b := Vector3(sx1, sh1, sz1)
	var c := Vector3(sx1, snh1, sz1)
	var d := Vector3(sx0, snh0, sz0)

	var u0: float = ec0 / CLIFF_UV_METERS_U
	var u1: float = ec1 / CLIFF_UV_METERS_U
	var uv_a := Vector2(u0, -sh0 / CLIFF_UV_METERS_V)
	var uv_b := Vector2(u1, -sh1 / CLIFF_UV_METERS_V)
	var uv_c := Vector2(u1, -snh1 / CLIFF_UV_METERS_V)
	var uv_d := Vector2(u0, -snh0 / CLIFF_UV_METERS_V)

	if d0 > WALL_EPS and d1 > WALL_EPS:
		_add_wall_tri(st_wall, a, b, c, normal, uv_a, uv_b, uv_c, tc, tc, bc)
		_add_wall_tri(st_wall, a, c, d, normal, uv_a, uv_c, uv_d, tc, bc, bc)
	elif d0 > WALL_EPS:
		_add_wall_tri(st_wall, a, b, d, normal, uv_a, uv_b, uv_d, tc, tc, bc)
	else:
		_add_wall_tri(st_wall, a, b, c, normal, uv_a, uv_b, uv_c, tc, tc, bc)

	# Surface 2: hanging pixel-art grass rim lip slightly offset outward along cliff normal.
	if d0 > 0.12 or d1 > 0.12:
		var lip_d0: float = minf(d0, LIP_MAX_DEPTH)
		var lip_d1: float = minf(d1, LIP_MAX_DEPTH)
		var off: Vector3 = normal * LIP_OUTWARD_OFFSET
		var la := a + off + Vector3(0.0, 0.015, 0.0)
		var lb := b + off + Vector3(0.0, 0.015, 0.0)
		var lc := b + off - Vector3(0.0, lip_d1, 0.0)
		var ld := a + off - Vector3(0.0, lip_d0, 0.0)
		var lip_col := Color(face_shade, face_shade, face_shade, 1.0)
		var lu0: float = ec0 / LIP_UV_METERS_U
		var lu1: float = ec1 / LIP_UV_METERS_U
		var luv_a := Vector2(lu0, 0.0)
		var luv_b := Vector2(lu1, 0.0)
		var luv_c := Vector2(lu1, clampf(lip_d1 / LIP_MAX_DEPTH, 0.0, 1.0))
		var luv_d := Vector2(lu0, clampf(lip_d0 / LIP_MAX_DEPTH, 0.0, 1.0))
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
	var geo: Vector3 = (c - a).cross(b - a)
	if geo.length_squared() < 1e-10:
		return
	# Guarantee strict Godot CW front-face winding aligned with outward cardinal normal.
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

	st.set_normal(normal)
	st.set_uv(uv_a)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(normal)
	st.set_uv(uvb)
	st.set_color(cb)
	st.add_vertex(vb)

	st.set_normal(normal)
	st.set_uv(uvc)
	st.set_color(cc)
	st.add_vertex(vc)


func _add_uv_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2,
	col_a: Color, col_b: Color, col_c: Color, col_d: Color
) -> void:
	# Exact NW->SE diagonal matching TerrainMath.get_height_at and 2-prism colliders:
	# Triangle 0: (NW=a, NE=b, SE=c), Triangle 1: (NW=a, SE=c, SW=d).
	var n0: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n0)
	st.set_uv(uv_a)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(n0)
	st.set_uv(uv_b)
	st.set_color(col_b)
	st.add_vertex(b)

	st.set_normal(n0)
	st.set_uv(uv_c)
	st.set_color(col_c)
	st.add_vertex(c)

	var n1: Vector3 = (d - a).cross(c - a).normalized()
	st.set_normal(n1)
	st.set_uv(uv_a)
	st.set_color(col_a)
	st.add_vertex(a)

	st.set_normal(n1)
	st.set_uv(uv_c)
	st.set_color(col_c)
	st.add_vertex(c)

	st.set_normal(n1)
	st.set_uv(uv_d)
	st.set_color(col_d)
	st.add_vertex(d)


# ==============================================================================
# PS1 Megabonk-Style Props & Landmarks (Batched MultiMesh)
# ==============================================================================

func _collect_prop_tiles(require_clear_ramp_lane: bool = true) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var max_r: float = TerrainMath.ARENA_RADIUS - 3.5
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


func _is_cliff_edge_tile(gx: int, gz: int) -> bool:
	var t: int = TerrainMath.get_tile_tier(gx, gz)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var nx: int = gx + d.x
		var nz: int = gz + d.y
		if nx < 0 or nx >= TerrainMath.GRID_SIZE or nz < 0 or nz >= TerrainMath.GRID_SIZE:
			return true
		if TerrainMath.get_tile_tier(nx, nz) != t:
			return true
	return false


func _is_cliff_base_tile(gx: int, gz: int) -> bool:
	var t: int = TerrainMath.get_tile_tier(gx, gz)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var nx: int = gx + d.x
		var nz: int = gz + d.y
		if nx < 0 or nx >= TerrainMath.GRID_SIZE or nz < 0 or nz >= TerrainMath.GRID_SIZE:
			return true
		if TerrainMath.get_tile_tier(nx, nz) > t:
			return true
	return false


func _is_in_clearing_zone(pos2: Vector2, pad: float = 0.0) -> bool:
	if pos2.length() < SPAWN_CLEARING_RADIUS + pad:
		return true
	var centers: Array[Vector2] = TerrainMath.get_clearing_centers()
	for ci: int in range(1, centers.size()):
		if pos2.distance_to(centers[ci]) < POCKET_CLEARING_RADIUS + pad:
			return true
	return false


func _is_on_valid_flat_spot(pos2: Vector2, max_r: float) -> bool:
	if pos2.length() > max_r:
		return false
	if absf(pos2.x) > TerrainMath.HALF_WORLD - 3.0 or absf(pos2.y) > TerrainMath.HALF_WORLD - 3.0:
		return false
	var gx: int = TerrainMath.world_to_tile_x(pos2.x)
	var gz: int = TerrainMath.world_to_tile_z(pos2.y)
	if not TerrainMath.is_flat_prop_tile(gx, gz):
		return false
	if TerrainMath.is_clearing_tile(gx, gz):
		return false
	# Keep ALL surfable valley bowls, ski-runs, and ramp lanes 100% open and unobstructed.
	if TerrainMath.is_valley_bowl_tile(gx, gz):
		return false
	if TerrainMath.is_near_ramp_lane(gx, gz):
		return false
	return true


func _pick_near_cliff_point(
	tile: Vector2i,
	rng: RandomNumberGenerator,
	want_base: bool,
	edge_margin: float
) -> Vector2:
	var gx: int = tile.x
	var gz: int = tile.y
	var t: int = TerrainMath.get_tile_tier(gx, gz)
	var c: Vector2 = TerrainMath.tile_center(gx, gz)
	var half_t: float = TerrainMath.TILE_SIZE * 0.5
	var edge_dirs: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		var nx: int = gx + d.x
		var nz: int = gz + d.y
		var out_of_grid: bool = (nx < 0 or nx >= TerrainMath.GRID_SIZE or nz < 0 or nz >= TerrainMath.GRID_SIZE)
		if out_of_grid:
			edge_dirs.append(d)
			continue
		var nt: int = TerrainMath.get_tile_tier(nx, nz)
		if want_base and nt > t:
			edge_dirs.append(d)
		elif not want_base and nt != t:
			edge_dirs.append(d)
	if edge_dirs.is_empty():
		return Vector2(
			c.x + rng.randf_range(-half_t + 2.2, half_t - 2.2),
			c.y + rng.randf_range(-half_t + 2.2, half_t - 2.2)
		)
	var chosen: Vector2i = edge_dirs[rng.randi_range(0, edge_dirs.size() - 1)]
	var off: float = rng.randf_range(half_t - edge_margin, half_t - 2.0)
	var tang: float = rng.randf_range(-half_t + 2.2, half_t - 2.2)
	if chosen.x != 0:
		return Vector2(c.x + float(chosen.x) * off, c.y + tang)
	return Vector2(c.x + tang, c.y + float(chosen.y) * off)


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x51A9F3

	var flat_tiles: Array[Vector2i] = _collect_prop_tiles(true)
	var edge_tiles: Array[Vector2i] = []
	var cliff_base_tiles: Array[Vector2i] = []
	for tile: Vector2i in flat_tiles:
		if TerrainMath.is_clearing_tile(tile.x, tile.y) or TerrainMath.is_valley_bowl_tile(tile.x, tile.y):
			continue
		if _is_cliff_edge_tile(tile.x, tile.y):
			edge_tiles.append(tile)
		if _is_cliff_base_tile(tile.x, tile.y):
			cliff_base_tiles.append(tile)

	var placed_trees: Array[Vector2] = []
	var placed_rocks: Array[Vector2] = []
	var placed_logs: Array[Vector2] = []
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5
	var max_r: float = TerrainMath.ARENA_RADIUS - 4.0

	# 1) Well-spaced Megabonk Trees (target 128, strict >= 11.2m pairwise spacing, NEVER relaxed).
	# Organized into small organic 2-4 tree rim pockets near cliff edges and ruin landmarks,
	# keeping all surfable valley bowls, ramp lanes, and broad center paths completely open.
	var tree_transforms: Array[Transform3D] = []
	var tree_colors: Array[Color] = []

	var pocket_anchors: Array[Vector2] = []
	# Seed pockets near ruins first so ruins sit framed by airy 2-4 tree clusters.
	for rp: Vector2 in _ruin_positions:
		pocket_anchors.append(rp)
	# Shuffle cliff-edge tiles and pick rim pocket anchors across the entire 360m arena.
	var shuffled_edges: Array[Vector2i] = edge_tiles.duplicate()
	for i: int in range(shuffled_edges.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2i = shuffled_edges[i]
		shuffled_edges[i] = shuffled_edges[j]
		shuffled_edges[j] = tmp
	for et: Vector2i in shuffled_edges:
		var ec: Vector2 = TerrainMath.tile_center(et.x, et.y)
		if not _is_in_clearing_zone(ec, 0.0) and not _is_too_close(ec, pocket_anchors, 22.0):
			pocket_anchors.append(ec)

	# Pass A: Populate small 2-4 tree pockets around rim & ruin anchors.
	for anchor: Vector2 in pocket_anchors:
		if tree_transforms.size() >= TREE_COUNT:
			break
		var pocket_target: int = rng.randi_range(2, 4)
		var pocket_added: int = 0
		var p_attempts: int = 0
		var is_ruin_anchor: bool = _is_too_close(anchor, _ruin_positions, 1.0)
		while pocket_added < pocket_target and tree_transforms.size() < TREE_COUNT and p_attempts < 60:
			p_attempts += 1
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(10.5, 24.0) if is_ruin_anchor else rng.randf_range(3.0, 20.0)
			var pos2: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
			if _is_in_clearing_zone(pos2, 0.5):
				continue
			if not _is_on_valid_flat_spot(pos2, max_r):
				continue
			if _is_too_close(pos2, _ruin_positions, 6.8):
				continue
			if _is_too_close(pos2, placed_trees, MIN_TREE_SPACING):
				continue
			_record_tree(pos2, rng, placed_trees, tree_transforms, tree_colors)
			pocket_added += 1

	# Pass B: Fill remaining trees up to TREE_COUNT while maintaining strict >= 11.2m Poisson spacing.
	var attempts: int = 0
	var fill_pool: Array[Vector2i] = flat_tiles
	if fill_pool.is_empty():
		fill_pool = _collect_prop_tiles(false)
	while tree_transforms.size() < TREE_COUNT and attempts < 40000 and not fill_pool.is_empty():
		attempts += 1
		var pos2: Vector2
		if attempts < 24000 and not edge_tiles.is_empty() and rng.randf() < 0.72:
			var et: Vector2i = edge_tiles[rng.randi_range(0, edge_tiles.size() - 1)]
			pos2 = _pick_near_cliff_point(et, rng, false, 6.5)
		else:
			var ft: Vector2i = fill_pool[rng.randi_range(0, fill_pool.size() - 1)]
			var c: Vector2 = TerrainMath.tile_center(ft.x, ft.y)
			pos2 = Vector2(
				c.x + rng.randf_range(-ts_half + 2.2, ts_half - 2.2),
				c.y + rng.randf_range(-ts_half + 2.2, ts_half - 2.2)
			)

		if _is_in_clearing_zone(pos2, 0.5):
			continue
		if not _is_on_valid_flat_spot(pos2, max_r):
			continue
		if _is_too_close(pos2, _ruin_positions, 6.8):
			continue
		if _is_too_close(pos2, placed_trees, MIN_TREE_SPACING):
			continue
		_record_tree(pos2, rng, placed_trees, tree_transforms, tree_colors)

	# 2) Jagged Boulders (~110 instances; 1.8m-4.6m tall) clustered at cliff bases & pockets.
	var rock_transforms: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	attempts = 0
	var min_rock_dist: float = 4.2
	while rock_transforms.size() < ROCK_COUNT and attempts < 26000 and not flat_tiles.is_empty():
		attempts += 1
		if attempts == 14000:
			min_rock_dist = 3.2

		var pos2: Vector2
		var mode: float = rng.randf()
		if mode < 0.56 and not cliff_base_tiles.is_empty():
			var bt: Vector2i = cliff_base_tiles[rng.randi_range(0, cliff_base_tiles.size() - 1)]
			pos2 = _pick_near_cliff_point(bt, rng, true, 5.2)
		elif mode < 0.85 and not placed_trees.is_empty():
			var anchor: Vector2 = placed_trees[rng.randi_range(0, placed_trees.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(2.8, 6.2)
			pos2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		else:
			var ft: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
			var c: Vector2 = TerrainMath.tile_center(ft.x, ft.y)
			pos2 = Vector2(
				c.x + rng.randf_range(-ts_half + 2.0, ts_half - 2.0),
				c.y + rng.randf_range(-ts_half + 2.0, ts_half - 2.0)
			)

		if _is_in_clearing_zone(pos2, -0.5):
			continue
		if not _is_on_valid_flat_spot(pos2, max_r):
			continue
		if _is_too_close(pos2, _ruin_positions, 5.2):
			continue
		if _is_too_close(pos2, placed_trees, 2.6):
			continue
		if _is_too_close(pos2, placed_rocks, min_rock_dist):
			continue

		placed_rocks.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s_y: float = rng.randf_range(0.48, 1.21)
		var s_xz: float = rng.randf_range(0.68, 1.26)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))).scaled(
			Vector3(s_xz * rng.randf_range(0.86, 1.20), s_y, s_xz * rng.randf_range(0.86, 1.20))
		)
		rock_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.24 * s_y, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 1.42 * s_xz, "height": 3.4 * s_y})

		var shade: float = rng.randf_range(0.84, 1.07)
		rock_colors.append(Color(shade * 0.98, shade, shade * 1.02))

	# 3) Sparse Low-Poly Bushes (40 instances; 40 bushes + 80 tufts = 120 clutter, visibility_range_end = 65m).
	var bush_transforms: Array[Transform3D] = []
	var bush_colors: Array[Color] = []
	attempts = 0
	while bush_transforms.size() < BUSH_COUNT and attempts < 8000 and not flat_tiles.is_empty():
		attempts += 1
		var pos2: Vector2
		var mode: float = rng.randf()
		if mode < 0.50 and not placed_trees.is_empty():
			var anchor: Vector2 = placed_trees[rng.randi_range(0, placed_trees.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(1.8, 4.5)
			pos2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		elif mode < 0.85 and not placed_rocks.is_empty():
			var anchor: Vector2 = placed_rocks[rng.randi_range(0, placed_rocks.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(1.8, 4.0)
			pos2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		elif not cliff_base_tiles.is_empty():
			var bt: Vector2i = cliff_base_tiles[rng.randi_range(0, cliff_base_tiles.size() - 1)]
			pos2 = _pick_near_cliff_point(bt, rng, true, 4.5)
		else:
			var ft: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
			pos2 = TerrainMath.tile_center(ft.x, ft.y)

		if not _is_on_valid_flat_spot(pos2, max_r):
			continue
		if _is_in_clearing_zone(pos2, -3.0):
			continue
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.76, 1.32)
		var sy: float = s * rng.randf_range(0.78, 1.20)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		bush_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.08, pos2.y)))
		var bc: Color = Color.html("#4D6E37").lerp(Color.html("#6D8F4B"), rng.randf())
		var bshade: float = rng.randf_range(0.90, 1.06)
		bush_colors.append(Color(clampf(bc.r * bshade, 0.0, 1.0), clampf(bc.g * bshade, 0.0, 1.0), clampf(bc.b * bshade, 0.0, 1.0)))

	# 4) Mossy Fallen Logs (23) & Stumps (12) = 35 instances tucked around rim tree pockets.
	var log_transforms: Array[Transform3D] = []
	var log_colors: Array[Color] = []
	attempts = 0
	while log_transforms.size() < LOG_COUNT and attempts < 10000 and not placed_trees.is_empty():
		attempts += 1
		var anchor: Vector2 = placed_trees[rng.randi_range(0, placed_trees.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(2.8, 7.6)
		var pos2: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if _is_in_clearing_zone(pos2, 0.5):
			continue
		if not _is_on_valid_flat_spot(pos2, max_r - 1.5):
			continue
		if _is_too_close(pos2, _ruin_positions, 4.8):
			continue
		if _is_too_close(pos2, placed_trees, 2.5):
			continue
		if _is_too_close(pos2, placed_rocks, 2.8):
			continue
		if _is_too_close(pos2, placed_logs, 5.5):
			continue
		placed_logs.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.82, 1.24)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
		log_transforms.append(Transform3D(basis, Vector3(pos2.x, h + 0.32 * s, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 1.65 * s, "height": 1.35 * s})
		var lshade: float = rng.randf_range(0.86, 1.06)
		log_colors.append(Color(lshade, lshade * 0.98, lshade * 0.95))

	var stump_transforms: Array[Transform3D] = []
	var stump_colors: Array[Color] = []
	attempts = 0
	while stump_transforms.size() < STUMP_COUNT and attempts < 8000 and not placed_trees.is_empty():
		attempts += 1
		var anchor: Vector2 = placed_trees[rng.randi_range(0, placed_trees.size() - 1)]
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(2.6, 6.8)
		var pos2: Vector2 = anchor + Vector2(cos(ang) * rad, sin(ang) * rad)
		if _is_in_clearing_zone(pos2, 0.5):
			continue
		if not _is_on_valid_flat_spot(pos2, max_r - 1.0):
			continue
		if _is_too_close(pos2, _ruin_positions, 4.2):
			continue
		if _is_too_close(pos2, placed_trees, 2.2):
			continue
		if _is_too_close(pos2, placed_rocks, 2.2):
			continue
		if _is_too_close(pos2, placed_logs, 3.8):
			continue
		placed_logs.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var s: float = rng.randf_range(0.80, 1.28)
		var sy: float = rng.randf_range(0.78, 1.24)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		stump_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.08, pos2.y)))
		_obstacle_records.append({"pos": pos2, "y": h, "radius": 0.92 * s, "height": 1.15 * sy})
		var sshade: float = rng.randf_range(0.86, 1.06)
		stump_colors.append(Color(sshade, sshade * 0.98, sshade * 0.94))

	var prop_mat := StandardMaterial3D.new()
	prop_mat.vertex_color_use_as_albedo = true
	prop_mat.roughness = 1.0
	prop_mat.metallic = 0.0
	prop_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	# Keep existing camera-to-player Bayer dither shader active on the slim Megabonk trees.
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
	_add_multimesh("Bushes", _build_bush_mesh(), prop_mat, bush_transforms, bush_colors, CLUTTER_VIS_RANGE_END)
	_add_multimesh("FallenLogs", _build_fallen_log_mesh(), prop_mat, log_transforms, log_colors)
	_add_multimesh("TreeStumps", _build_stump_mesh(), prop_mat, stump_transforms, stump_colors)

	_prop_counts["trees"] = tree_transforms.size()
	_prop_counts["rocks"] = rock_transforms.size()
	_prop_counts["bushes"] = bush_transforms.size()
	_prop_counts["logs"] = log_transforms.size() + stump_transforms.size()
	_prop_counts["fallen_logs"] = log_transforms.size()
	_prop_counts["stumps"] = stump_transforms.size()


func _record_tree(
	pos2: Vector2,
	rng: RandomNumberGenerator,
	placed_trees: Array[Vector2],
	tree_transforms: Array[Transform3D],
	tree_colors: Array[Color]
) -> void:
	placed_trees.append(pos2)
	_tree_positions.append(pos2)
	var h: float = TerrainMath.get_height(pos2.x, pos2.y)
	var s: float = rng.randf_range(0.84, 1.16)
	var sy: float = rng.randf_range(0.82, 1.18) # base ~10.4m -> 8.5m..12.3m tall airy silhouette
	var yaw: float = rng.randf_range(0.0, TAU)
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
	tree_transforms.append(Transform3D(basis, Vector3(pos2.x, h - 0.18, pos2.y)))
	# Slim trunk-only collider matching redesigned tree mesh.
	_obstacle_records.append({"pos": pos2, "y": h, "radius": 0.48 * s, "height": 7.2 * sy})
	var tint: float = rng.randf_range(0.88, 1.07)
	tree_colors.append(Color(tint * rng.randf_range(0.93, 1.03), tint, tint * rng.randf_range(0.88, 1.00)))


func _build_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x909137

	var target_count: int = rng.randi_range(LANDMARK_MIN_COUNT, LANDMARK_MAX_COUNT)
	var prop_tiles: Array[Vector2i] = _collect_prop_tiles(true)
	var placed: Array[Vector2] = []

	var arch_transforms: Array[Transform3D] = []
	var arch_colors: Array[Color] = []
	var pillar_transforms: Array[Transform3D] = []
	var pillar_colors: Array[Color] = []
	var tower_transforms: Array[Transform3D] = []
	var tower_colors: Array[Color] = []

	var attempts: int = 0
	var total_placed: int = 0
	var min_ruin_dist: float = 28.0
	while total_placed < target_count and attempts < 14000 and not prop_tiles.is_empty():
		attempts += 1
		if attempts == 6000:
			min_ruin_dist = 20.0
		elif attempts == 10000:
			min_ruin_dist = 14.0

		var tile: Vector2i = prop_tiles[rng.randi_range(0, prop_tiles.size() - 1)]
		if TerrainMath.is_clearing_tile(tile.x, tile.y) or TerrainMath.is_valley_bowl_tile(tile.x, tile.y):
			continue
		var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
		var pos2: Vector2 = c + Vector2(rng.randf_range(-4.2, 4.2), rng.randf_range(-4.2, 4.2))
		if pos2.length() < 30.0 or pos2.length() > get_playable_radius() - 4.0:
			continue
		if not _is_on_valid_flat_spot(pos2, get_playable_radius() - 3.0):
			continue
		if _is_too_close(pos2, placed, min_ruin_dist):
			continue
		placed.append(pos2)
		_ruin_positions.append(pos2)
		var h: float = TerrainMath.get_height(pos2.x, pos2.y)
		var yaw: float = rng.randf_range(0.0, TAU)
		var s: float = rng.randf_range(0.84, 1.18)
		var sy: float = rng.randf_range(0.82, 1.24)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, sy, s))
		var xform := Transform3D(basis, Vector3(pos2.x, h - 0.25, pos2.y))
		var shade: float = rng.randf_range(0.88, 1.06)
		var col := Color(shade, shade, shade * 0.98)

		var kind: int = total_placed % 3
		if kind == 0:
			arch_transforms.append(xform)
			arch_colors.append(col)
			# Twin pillar colliders so Gladius runs cleanly underneath the towering archway.
			var right_dir := Vector2(cos(yaw), -sin(yaw))
			var half_span: float = 3.25 * s
			_obstacle_records.append({"pos": pos2 - right_dir * half_span, "y": h, "radius": 1.05 * s, "height": 9.2 * sy})
			_obstacle_records.append({"pos": pos2 + right_dir * half_span, "y": h, "radius": 1.05 * s, "height": 9.2 * sy})
		elif kind == 1:
			pillar_transforms.append(xform)
			pillar_colors.append(col)
			_obstacle_records.append({"pos": pos2, "y": h, "radius": 1.55 * s, "height": 9.2 * sy})
		else:
			tower_transforms.append(xform)
			tower_colors.append(col)
			_obstacle_records.append({"pos": pos2, "y": h, "radius": 3.1 * s, "height": 9.5 * sy})
		total_placed += 1

	var landmark_mat := StandardMaterial3D.new()
	landmark_mat.vertex_color_use_as_albedo = true
	landmark_mat.roughness = 1.0
	landmark_mat.metallic = 0.0
	landmark_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_add_multimesh("RuinArches", _build_mossy_ruin_arch_mesh(), landmark_mat, arch_transforms, arch_colors)
	_add_multimesh("RuinPillars", _build_mossy_pillar_mesh(), landmark_mat, pillar_transforms, pillar_colors)
	_add_multimesh("RuinTowers", _build_broken_tower_mesh(), landmark_mat, tower_transforms, tower_colors)
	_prop_counts["ruins"] = total_placed


func _build_grass_tufts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TerrainMath.get_seed() ^ 0x808135

	var flat_tiles: Array[Vector2i] = _collect_prop_tiles(true)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var ts_half: float = TerrainMath.TILE_SIZE * 0.5
	var max_r_sq: float = (TerrainMath.ARENA_RADIUS - 4.0) * (TerrainMath.ARENA_RADIUS - 4.0)
	var attempts: int = 0
	while transforms.size() < GRASS_TUFT_COUNT and attempts < 8000 and not flat_tiles.is_empty():
		attempts += 1
		var px: float
		var pz: float
		if rng.randf() < 0.72 and not _tree_positions.is_empty():
			var anchor: Vector2 = _tree_positions[rng.randi_range(0, _tree_positions.size() - 1)]
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(1.6, 5.8)
			px = anchor.x + cos(ang) * rad
			pz = anchor.y + sin(ang) * rad
		else:
			var tile: Vector2i = flat_tiles[rng.randi_range(0, flat_tiles.size() - 1)]
			var c: Vector2 = TerrainMath.tile_center(tile.x, tile.y)
			px = c.x + rng.randf_range(-ts_half * 0.85, ts_half * 0.85)
			pz = c.y + rng.randf_range(-ts_half * 0.85, ts_half * 0.85)
		if px * px + pz * pz > max_r_sq:
			continue
		if absf(px) > TerrainMath.HALF_WORLD - 3.0 or absf(pz) > TerrainMath.HALF_WORLD - 3.0:
			continue
		var gx: int = TerrainMath.world_to_tile_x(px)
		var gz: int = TerrainMath.world_to_tile_z(pz)
		if not TerrainMath.is_flat_tile(gx, gz) or TerrainMath.is_valley_bowl_tile(gx, gz):
			continue
		var h: float = TerrainMath.get_height(px, pz)
		var s: float = rng.randf_range(0.85, 1.45)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s * rng.randf_range(0.90, 1.32), s))
		transforms.append(Transform3D(basis, Vector3(px, h - 0.04, pz)))
		var base_col := Color.html("#58763F").lerp(Color.html("#749252"), rng.randf())
		var shade: float = rng.randf_range(0.92, 1.06)
		colors.append(Color(clampf(base_col.r * shade, 0.0, 1.0), clampf(base_col.g * shade, 0.0, 1.0), clampf(base_col.b * shade, 0.0, 1.0)))

	var grass_mat := StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.roughness = 1.0
	grass_mat.metallic = 0.0
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	_add_multimesh("GrassTufts", _build_grass_tuft_mesh(), grass_mat, transforms, colors, CLUTTER_VIS_RANGE_END)
	_prop_counts["tufts"] = transforms.size()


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


func _build_round_canopy_tree_mesh() -> ArrayMesh:
	# Lighter Megabonk-style tree silhouette (~10.4m base height; 8.5m-12.3m scaled).
	# Slimmer, slightly crooked brown trunk + 2 branch stubs + 3 compact distinct blocky leafy puffs.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bark_dark := Color.html("#4A2E1B")
	var bark_mid := Color.html("#6A4529")
	var bark_hi := Color.html("#7A5233")

	# Slight natural crook in trunk using 3 tapered oriented segments.
	var p0 := Vector3(0.0, 0.0, 0.0)
	var p1 := Vector3(0.22, 2.35, 0.10)
	var p2 := Vector3(-0.24, 5.10, -0.14)
	var p3 := Vector3(0.14, 7.65, 0.08)
	_add_oriented_cylinder(st, p0, p1, 0.54, 0.41, 6, bark_dark)
	_add_oriented_cylinder(st, p1 - Vector3(0.0, 0.12, 0.0), p2, 0.41, 0.31, 6, bark_mid)
	_add_oriented_cylinder(st, p2 - Vector3(0.0, 0.12, 0.0), p3, 0.31, 0.22, 6, bark_hi)

	# Two short angled branch stubs supporting distinct lower side puffs.
	_add_oriented_cylinder(st, Vector3(-0.08, 5.05, -0.05), Vector3(1.52, 6.72, 0.56), 0.20, 0.13, 5, bark_mid)
	_add_oriented_cylinder(st, Vector3(-0.18, 5.45, -0.09), Vector3(-1.42, 6.90, -0.48), 0.18, 0.12, 5, bark_mid)

	# 3 compact, distinct blocky leafy canopy puffs (calm forest greens harmonized with meadow).
	_add_blocky_canopy_lobe(st, Vector3(0.16, 8.85, 0.10), Vector3(2.15, 1.55, 2.05), Color.html("#316A31"), Color.html("#5C9E4C"))
	_add_blocky_canopy_lobe(st, Vector3(1.75, 7.12, 0.66), Vector3(1.38, 1.08, 1.32), Color.html("#2A5B2C"), Color.html("#528F44"))
	_add_blocky_canopy_lobe(st, Vector3(-1.62, 7.28, -0.56), Vector3(1.30, 1.02, 1.25), Color.html("#367435"), Color.html("#64A651"))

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
		var b0: Vector3 = p_start + d0 * r_start
		var b1: Vector3 = p_start + d1 * r_start
		var t0: Vector3 = p_end + d0 * r_end
		var t1: Vector3 = p_end + d1 * r_end
		_add_flat_quad(st, t0, b0, b1, t1, color, false)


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
	var half_len: float = 2.60
	var r0: float = 0.56
	var r1: float = 0.46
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

	# Blocky moss patches clinging to the top of the fallen log.
	_add_box_prism(st, Vector3(-0.85, 0.42, 0.06), Vector3(0.72, 0.14, 0.34), moss)
	_add_box_prism(st, Vector3(1.05, 0.38, -0.08), Vector3(0.56, 0.13, 0.30), moss.lightened(0.08))
	return st.commit()


func _build_bush_mesh() -> ArrayMesh:
	# Chunky low-poly PS1 bush / fern cluster (non-colliding lush forest floor cover).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blocky_canopy_lobe(st, Vector3(0.0, 0.58, 0.0), Vector3(0.92, 0.68, 0.90), Color(0.58, 0.68, 0.56), Color(1.0, 1.0, 0.96))
	_add_blocky_canopy_lobe(st, Vector3(0.58, 0.40, 0.28), Vector3(0.58, 0.46, 0.56), Color(0.52, 0.62, 0.50), Color(0.92, 0.96, 0.88))
	_add_blocky_canopy_lobe(st, Vector3(-0.52, 0.44, -0.26), Vector3(0.62, 0.48, 0.58), Color(0.54, 0.64, 0.52), Color(0.96, 1.0, 0.92))
	return st.commit()


func _build_stump_mesh() -> ArrayMesh:
	# Chunky mossy tree stump (~1.15m tall).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bark_dark := Color.html("#472C1A")
	var bark_mid := Color.html("#674227")
	var wood_top := Color.html("#AC875B")
	var moss := Color.html("#458436")

	_add_cylinder_prism(st, 0.0, 0.38, 1.08, 0.82, 7, bark_dark)
	_add_cylinder_prism(st, 0.36, 1.12, 0.82, 0.72, 7, bark_mid)
	var sides: int = 7
	var center_top := Vector3(0.0, 1.12, 0.0)
	for i: int in range(sides):
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var p0 := Vector3(cos(a0) * 0.72, 1.12, sin(a0) * 0.72)
		var p1 := Vector3(cos(a1) * 0.72, 1.12, sin(a1) * 0.72)
		_add_flat_tri(st, center_top, p1, p0, wood_top)
	_add_box_prism(st, Vector3(0.45, 0.0, 0.42), Vector3(0.32, 0.24, 0.28), moss)
	_add_box_prism(st, Vector3(-0.32, 1.08, -0.22), Vector3(0.28, 0.12, 0.26), moss.lightened(0.08))
	return st.commit()


func _build_rock_mesh() -> ArrayMesh:
	# Giant jagged angular boulder (3.8m base height -> 2.5m..5.5m scaled).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sides: int = 7
	var base_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	var top_center := Vector3(0.18, 3.80, -0.12)

	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		var r_base: float = 2.05 + 0.42 * sin(float(i) * 2.3 + 0.6)
		var r_mid: float = 1.85 + 0.34 * cos(float(i) * 1.9 - 0.4)
		var r_top: float = 1.05 + 0.28 * sin(float(i) * 2.9 + 0.8)
		var h_mid: float = 1.65 + 0.45 * sin(float(i) * 3.1 + 1.2)
		var h_top: float = 2.95 + 0.48 * cos(float(i) * 2.4 - 0.5)
		base_pts.append(Vector3(cos(a) * r_base, 0.0, sin(a) * r_base))
		mid_pts.append(Vector3(cos(a + 0.08) * r_mid, h_mid, sin(a + 0.08) * r_mid))
		top_pts.append(Vector3(cos(a + 0.20) * r_top, h_top, sin(a + 0.20) * r_top))

	var base_col := Color.html("#4C5057")
	var mid_col := Color.html("#6A6F76")
	var top_col := Color.html("#777C82").lerp(Color.html("#49823A"), 0.38)

	for i: int in range(sides):
		var ni: int = (i + 1) % sides
		var shade_lo: Color = base_col.lerp(mid_col, fposmod(float(i) * 0.37, 0.7))
		var shade_hi: Color = mid_col.lerp(Color.html("#828890"), fposmod(float(i) * 0.53, 0.8))
		_add_flat_quad(st, mid_pts[i], base_pts[i], base_pts[ni], mid_pts[ni], shade_lo, false)
		_add_flat_quad(st, top_pts[i], mid_pts[i], mid_pts[ni], top_pts[ni], shade_hi, false)
		_add_flat_tri(st, top_center, top_pts[i], top_pts[ni], top_col)

	return st.commit()


func _build_mossy_ruin_arch_mesh() -> ArrayMesh:
	# Towering twin-pillar mossy ruin arch (~9.5m base height; 7.6m-11.8m scaled).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#626468")
	var stone_dark := Color.html("#494B4F")
	var stone_light := Color.html("#787A7E")
	var moss_cap := Color.html("#467F38")

	# Twin stepped stone pillars spaced wide so Gladius runs cleanly underneath.
	_add_box_prism(st, Vector3(-3.25, 0.0, 0.0), Vector3(1.12, 0.95, 1.12), stone_dark)
	_add_box_prism(st, Vector3(-3.25, 0.95, 0.0), Vector3(0.86, 5.90, 0.86), stone_main)
	_add_box_prism(st, Vector3(-3.25, 6.85, 0.0), Vector3(1.06, 0.65, 1.06), stone_light)

	_add_box_prism(st, Vector3(3.25, 0.0, 0.0), Vector3(1.12, 0.95, 1.12), stone_dark)
	_add_box_prism(st, Vector3(3.25, 0.95, 0.0), Vector3(0.86, 5.90, 0.86), stone_main)
	_add_box_prism(st, Vector3(3.25, 6.85, 0.0), Vector3(1.06, 0.65, 1.06), stone_light)

	# Heavy lintel beam & carved keystone crown.
	_add_box_prism(st, Vector3(0.0, 7.50, 0.0), Vector3(4.35, 1.15, 0.98), stone_main)
	_add_box_prism(st, Vector3(0.0, 8.65, 0.0), Vector3(1.10, 0.68, 1.10), stone_light)

	# Moss overhang caps + tumbled broken stone block beside base.
	_add_box_prism(st, Vector3(-2.85, 8.65, 0.24), Vector3(1.30, 0.34, 0.80), moss_cap)
	_add_box_prism(st, Vector3(2.55, 8.65, -0.20), Vector3(1.42, 0.32, 0.82), moss_cap.darkened(0.06))
	_add_box_prism(st, Vector3(0.0, 9.33, 0.0), Vector3(0.92, 0.28, 0.90), moss_cap)
	_add_box_prism(st, Vector3(4.75, 0.0, 1.05), Vector3(0.82, 1.28, 0.72), stone_dark)
	_add_box_prism(st, Vector3(4.75, 1.28, 1.05), Vector3(0.76, 0.26, 0.66), moss_cap)

	return st.commit()


func _build_mossy_pillar_mesh() -> ArrayMesh:
	# Oversized mossy monolith pillar (~9.2m base height; 7.4m-11.4m scaled).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#64666B")
	var stone_dark := Color.html("#4A4C52")
	var stone_light := Color.html("#7A7C82")
	var moss_cap := Color.html("#457E37")

	_add_box_prism(st, Vector3(0.0, 0.0, 0.0), Vector3(1.85, 0.88, 1.85), stone_dark)
	_add_box_prism(st, Vector3(0.0, 0.88, 0.0), Vector3(1.42, 0.62, 1.42), stone_main)
	_add_cylinder_prism(st, 1.50, 7.60, 1.18, 0.96, 8, stone_main)
	_add_box_prism(st, Vector3(0.0, 7.60, 0.0), Vector3(1.38, 0.72, 1.38), stone_light)
	_add_box_prism(st, Vector3(-0.32, 8.32, 0.18), Vector3(0.86, 0.56, 0.82), stone_dark)
	_add_box_prism(st, Vector3(-0.32, 8.88, 0.18), Vector3(0.82, 0.28, 0.78), moss_cap)
	_add_box_prism(st, Vector3(0.88, 8.32, -0.45), Vector3(0.54, 0.26, 0.58), moss_cap.darkened(0.08))
	_add_box_prism(st, Vector3(2.25, 0.0, 0.65), Vector3(0.85, 0.95, 0.78), stone_dark)
	_add_box_prism(st, Vector3(2.25, 0.95, 0.65), Vector3(0.76, 0.24, 0.70), moss_cap)

	return st.commit()


func _build_broken_tower_mesh() -> ArrayMesh:
	# Broken circular mossy stone tower section (~9.5m base height; 7.6m-11.8m scaled).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_main := Color.html("#5F6267")
	var stone_dark := Color.html("#46484E")
	var stone_light := Color.html("#76787F")
	var moss_cap := Color.html("#467E39")

	var segs: int = 7
	var inner_r: float = 2.35
	var outer_r: float = 3.25
	var start_a: float = -0.35
	var arc_span: float = PI * 1.28

	# Stepped circular arc blocks with jagged broken skyline.
	var heights: Array[float] = [6.2, 8.6, 9.2, 7.8, 9.5, 6.8, 4.9]
	for i: int in range(segs):
		var a0: float = start_a + arc_span * float(i) / float(segs)
		var a1: float = start_a + arc_span * float(i + 1) / float(segs)
		var h: float = heights[i % heights.size()]
		var col: Color = stone_main if (i % 2 == 0) else stone_dark

		var ob0 := Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var ob1 := Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var ot0 := Vector3(cos(a0) * outer_r, h, sin(a0) * outer_r)
		var ot1 := Vector3(cos(a1) * outer_r, h, sin(a1) * outer_r)

		var ib0 := Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var ib1 := Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		var it0 := Vector3(cos(a0) * inner_r, h, sin(a0) * inner_r)
		var it1 := Vector3(cos(a1) * inner_r, h, sin(a1) * inner_r)

		# Outer wall, inner wall, top ledge, and end caps.
		_add_flat_quad(st, ot0, ob0, ob1, ot1, col, false)
		_add_flat_quad(st, it1, ib1, ib0, it0, col.darkened(0.08), false)
		_add_flat_quad(st, ot0, ot1, it1, it0, stone_light, false)
		if i == 0:
			_add_flat_quad(st, it0, ib0, ob0, ot0, stone_dark, false)
		if i == segs - 1:
			_add_flat_quad(st, ot1, ob1, ib1, it1, stone_dark, false)

		# Moss patch crowning every other turret section.
		if i % 2 == 0:
			var amid: float = (a0 + a1) * 0.5
			var mr: float = (inner_r + outer_r) * 0.5
			_add_box_prism(st, Vector3(cos(amid) * mr, h, sin(amid) * mr), Vector3(0.75, 0.28, 0.75), moss_cap)

	# Heavy mossy rubble pile inside the broken doorway.
	_add_box_prism(st, Vector3(-1.45, 0.0, -1.85), Vector3(0.82, 0.92, 0.72), stone_dark)
	_add_box_prism(st, Vector3(-1.45, 0.92, -1.85), Vector3(0.74, 0.24, 0.64), moss_cap)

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
	var bottom_y: float = TerrainMath.get_skirt_y() # lowest_y - 12.0
	var wall_top_y: float = TerrainMath.get_highest_y() + PERIMETER_WALL_TOP_PAD
	_tile_collider_count = 0

	# 1) Two solid full-depth 6-vertex ConvexPolygonShape3D triangular prisms per grid cell
	# matching the exact NW->SE visual mesh diagonal: (NW, NE, SE) and (NW, SE, SW).
	for gz: int in range(gs):
		var z0: float = TerrainMath.tile_min_z(gz)
		var z1: float = z0 + ts
		for gx: int in range(gs):
			var x0: float = TerrainMath.tile_min_x(gx)
			var x1: float = x0 + ts
			var ch: Vector4 = TerrainMath.get_tile_corners(gx, gz) # (h_nw, h_ne, h_sw, h_se)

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
