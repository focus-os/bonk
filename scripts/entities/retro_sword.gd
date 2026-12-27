class_name RetroSword
extends RefCounted

# Procedural slender PS1 retro knight sword sized in Gladius's mixamorigRightHand
# local bone space (where ~1.0 unit ≈ 1.91m world after character height scaling).
# Blade axis points along +Z, cutting edge spans ±Y, flat bevels face ±X.

const TEX_SIZE: int = 64

# Grip centered inside the clenched palm channel (verified from Gladius finger bones).
const GRIP_OFFSET_LOCAL := Vector3(-0.018, 0.056, -0.006)
# Slight yaw rotation in hand-local space angles the blade outward/forward during Sprint
# so it never clips across Gladius's chest or disappears behind his torso.
const GRIP_ROT_DEG := Vector3(0.0, 45.0, 0.0)

# UV atlas rows (3 horizontal bands inside the 64x64 pixel-grain texture):
#   [0.00..0.50] weathered silver-grey steel blade
#   [0.50..0.75] muted antique gold/brass crossguard & pommel
#   [0.75..1.00] dark brown leather-wrapped grip
const UV_STEEL_CENTER := Vector2(0.5, 0.25)
const UV_STEEL_EDGE := Vector2(0.86, 0.25)
const UV_STEEL_RIDGE := Vector2(0.14, 0.25)
const UV_GOLD := Vector2(0.5, 0.625)
const UV_GOLD_DARK := Vector2(0.18, 0.625)
const UV_LEATHER := Vector2(0.5, 0.875)

static var _cached_mesh: ArrayMesh
static var _cached_tex: ImageTexture


static func build_sword_instance(rim_shader: Shader = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "GladiusRetroSword"
	mi.mesh = get_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = GRIP_OFFSET_LOCAL
	mi.rotation_degrees = GRIP_ROT_DEG

	var tex: ImageTexture = get_texture()
	if rim_shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = rim_shader
		smat.set_shader_parameter("albedo_tex", tex)
		smat.set_shader_parameter("albedo_pivot", 0.24)
		smat.set_shader_parameter("albedo_contrast", 1.12)
		smat.set_shader_parameter("albedo_lift", 0.06)
		smat.set_shader_parameter("silhouette_darken", 0.10)
		smat.set_shader_parameter("rim_color", Color(0.28, 0.95, 1.0))
		smat.set_shader_parameter("rim_power", 2.9)
		smat.set_shader_parameter("rim_strength", 0.72)
		smat.set_shader_parameter("use_normal_map", 0.0)
		smat.set_shader_parameter("hit_flash", 0.0)
		mi.material_override = smat
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 0.94
		mat.metallic = 0.0
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mi.material_override = mat

	return mi


static func get_mesh() -> ArrayMesh:
	if _cached_mesh != null:
		return _cached_mesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1) Small faceted gold/brass pommel (-0.090 .. -0.068)
	var p_tip := Vector3(0.0, 0.0, -0.092)
	var p_mid_z: float = -0.078
	var p_end_z: float = -0.066
	var p_ry: float = 0.0155
	var p_rx: float = 0.0115
	var p_end_ry: float = 0.010
	var p_end_rx: float = 0.0085
	var p_ring: Array[Vector3] = [
		Vector3(0.0, p_ry, p_mid_z),
		Vector3(p_rx, 0.0, p_mid_z),
		Vector3(0.0, -p_ry, p_mid_z),
		Vector3(-p_rx, 0.0, p_mid_z),
	]
	var p_end: Array[Vector3] = [
		Vector3(0.0, p_end_ry, p_end_z),
		Vector3(p_end_rx, 0.0, p_end_z),
		Vector3(0.0, -p_end_ry, p_end_z),
		Vector3(-p_end_rx, 0.0, p_end_z),
	]
	for i: int in range(4):
		var ni: int = (i + 1) % 4
		_add_tri(st, p_tip, p_ring[i], p_ring[ni], UV_GOLD_DARK, UV_GOLD, UV_GOLD)
		_add_quad(st, p_ring[i], p_end[i], p_end[ni], p_ring[ni], UV_GOLD, UV_GOLD_DARK, UV_GOLD_DARK, UV_GOLD)

	# 2) Slender brown leather-wrapped grip (-0.066 .. +0.036)
	var g_z0: float = -0.066
	var g_z1: float = 0.036
	var g_segs: int = 6
	var g_rx: float = 0.0076
	var g_ry: float = 0.0108
	for i: int in range(g_segs):
		var a0: float = float(i) / float(g_segs) * TAU
		var a1: float = float(i + 1) / float(g_segs) * TAU
		var u0: float = float(i) / float(g_segs)
		var u1: float = float(i + 1) / float(g_segs)
		var b0 := Vector3(cos(a0) * g_rx, sin(a0) * g_ry, g_z0)
		var b1 := Vector3(cos(a1) * g_rx, sin(a1) * g_ry, g_z0)
		var t0 := Vector3(cos(a0) * g_rx * 1.05, sin(a0) * g_ry * 1.08, g_z1)
		var t1 := Vector3(cos(a1) * g_rx * 1.05, sin(a1) * g_ry * 1.08, g_z1)
		_add_quad(
			st, b0, t0, t1, b1,
			Vector2(u0, 0.77), Vector2(u0, 0.98), Vector2(u1, 0.98), Vector2(u1, 0.77)
		)

	# 3) Slim, neat gold/brass rectangular crossguard (+0.036 .. +0.052)
	_add_box(st, Vector3(0.0, 0.0, 0.044), Vector3(0.020, 0.146, 0.016), UV_GOLD, UV_GOLD_DARK)
	# Small central collar lip wrapping into blade base.
	_add_box(st, Vector3(0.0, 0.0, 0.055), Vector3(0.014, 0.036, 0.008), UV_GOLD_DARK, UV_GOLD)

	# 4) Flat diamond-beveled weathered silver-grey steel blade (+0.052 .. +0.492)
	# Widened slightly (~0.090m world base width at 1.91 scale) for crisp camera readability.
	# Profile stations: [z, half_width_y, half_thick_x, v_coord]
	var stations: Array[Vector4] = [
		Vector4(0.052, 0.0235, 0.0068, 0.02),
		Vector4(0.200, 0.0210, 0.0060, 0.20),
		Vector4(0.395, 0.0168, 0.0048, 0.40),
	]
	var blade_tip := Vector3(0.0, 0.0, 0.492)

	for s: int in range(stations.size() - 1):
		var a: Vector4 = stations[s]
		var b: Vector4 = stations[s + 1]
		_add_diamond_blade_band(st, a.x, a.y, a.z, a.w, b.x, b.y, b.z, b.w)

	# Tapered diamond spearpoint tip.
	var last: Vector4 = stations[stations.size() - 1]
	var lz: float = last.x
	var lw: float = last.y
	var lt: float = last.z
	var lv: float = last.w
	var top_e := Vector3(0.0, lw, lz)
	var bot_e := Vector3(0.0, -lw, lz)
	var r_pos := Vector3(lt, 0.0, lz)
	var r_neg := Vector3(-lt, 0.0, lz)

	var uv_tip := Vector2(0.50, 0.48)
	var uv_r := Vector2(0.18, lv)
	var uv_et := Vector2(0.84, lv)
	var uv_eb := Vector2(0.84, lv)
	_add_tri(st, r_pos, top_e, blade_tip, uv_r, uv_et, uv_tip)
	_add_tri(st, r_pos, blade_tip, bot_e, uv_r, uv_tip, uv_eb)
	_add_tri(st, r_neg, blade_tip, top_e, uv_r, uv_tip, uv_et)
	_add_tri(st, r_neg, bot_e, blade_tip, uv_r, uv_eb, uv_tip)

	_cached_mesh = st.commit()
	return _cached_mesh


static func _add_diamond_blade_band(
	st: SurfaceTool,
	z0: float, w0: float, t0: float, v0: float,
	z1: float, w1: float, t1: float, v1: float
) -> void:
	var a_top := Vector3(0.0, w0, z0)
	var a_bot := Vector3(0.0, -w0, z0)
	var a_rp := Vector3(t0, 0.0, z0)
	var a_rn := Vector3(-t0, 0.0, z0)

	var b_top := Vector3(0.0, w1, z1)
	var b_bot := Vector3(0.0, -w1, z1)
	var b_rp := Vector3(t1, 0.0, z1)
	var b_rn := Vector3(-t1, 0.0, z1)

	var u_r: float = 0.18
	var u_e: float = 0.84
	# Four crisp flat-shaded diamond bevel faces per band -> iconic central ridge highlight.
	_add_quad(st, a_rp, a_top, b_top, b_rp, Vector2(u_r, v0), Vector2(u_e, v0), Vector2(u_e, v1), Vector2(u_r, v1))
	_add_quad(st, a_rp, b_rp, b_bot, a_bot, Vector2(u_r, v0), Vector2(u_r, v1), Vector2(u_e, v1), Vector2(u_e, v0))
	_add_quad(st, a_rn, b_rn, b_top, a_top, Vector2(u_r, v0), Vector2(u_r, v1), Vector2(u_e, v1), Vector2(u_e, v0))
	_add_quad(st, a_rn, a_bot, b_bot, b_rn, Vector2(u_r, v0), Vector2(u_e, v0), Vector2(u_e, v1), Vector2(u_r, v1))


static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, uv_main: Vector2, uv_side: Vector2) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var p000 := center + Vector3(-hx, -hy, -hz)
	var p100 := center + Vector3(hx, -hy, -hz)
	var p110 := center + Vector3(hx, hy, -hz)
	var p010 := center + Vector3(-hx, hy, -hz)
	var p001 := center + Vector3(-hx, -hy, hz)
	var p101 := center + Vector3(hx, -hy, hz)
	var p111 := center + Vector3(hx, hy, hz)
	var p011 := center + Vector3(-hx, hy, hz)

	# +X / -X wide faces
	_add_quad(st, p100, p110, p111, p101, uv_main, uv_main, uv_main, uv_main)
	_add_quad(st, p001, p011, p010, p000, uv_main, uv_main, uv_main, uv_main)
	# +Y / -Y end caps
	_add_quad(st, p010, p011, p111, p110, uv_side, uv_side, uv_side, uv_side)
	_add_quad(st, p001, p000, p100, p101, uv_side, uv_side, uv_side, uv_side)
	# +Z / -Z thin faces
	_add_quad(st, p001, p101, p111, p011, uv_main, uv_side, uv_side, uv_main)
	_add_quad(st, p100, p000, p010, p110, uv_main, uv_side, uv_side, uv_main)


static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.set_uv(ua)
	st.add_vertex(a)

	st.set_normal(n)
	st.set_uv(ub)
	st.add_vertex(b)

	st.set_normal(n)
	st.set_uv(uc)
	st.add_vertex(c)


static func _add_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2
) -> void:
	_add_tri(st, a, b, c, ua, ub, uc)
	_add_tri(st, a, c, d, ua, uc, ud)


static func get_texture() -> ImageTexture:
	if _cached_tex != null:
		return _cached_tex

	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 401850

	var steel_dark := Color.html("#56606D")
	var steel_mid := Color.html("#9CA8B6")
	var steel_edge := Color.html("#E6EEF7")
	var gold_base := Color.html("#B5913A")
	var gold_dark := Color.html("#7D6122")
	var leather_base := Color.html("#4A3020")
	var leather_dark := Color.html("#2E1C12")

	for y: int in range(TEX_SIZE):
		var v: float = float(y) / float(TEX_SIZE)
		for x: int in range(TEX_SIZE):
			var u: float = float(x) / float(TEX_SIZE)
			var grain: float = rng.randf_range(-0.05, 0.05)
			var col: Color
			if v < 0.50:
				# Weathered silver-grey steel: darker ridge (low u), crisp bright bevel edge (high u).
				if u < 0.28:
					col = steel_dark.lerp(steel_mid, u / 0.28)
				elif u > 0.62:
					col = steel_mid.lerp(steel_edge, (u - 0.62) / 0.38)
				else:
					col = steel_mid
				# Subtle pixel-wear nicks & forged grain matching Gladius's armor.
				var wear: float = 0.0
				if (x + y * 3) % 19 == 0:
					wear = -0.07
				elif (x * 7 + y) % 29 == 0:
					wear = 0.06
				col = Color(
					clampf(col.r + grain + wear, 0.0, 1.0),
					clampf(col.g + grain + wear, 0.0, 1.0),
					clampf(col.b + grain + wear, 0.0, 1.0),
					1.0
				)
			elif v < 0.75:
				# Muted antique gold/brass patina.
				var t: float = clampf((u - 0.15) / 0.7, 0.0, 1.0)
				col = gold_dark.lerp(gold_base, t)
				col = Color(
					clampf(col.r + grain * 0.8, 0.0, 1.0),
					clampf(col.g + grain * 0.8, 0.0, 1.0),
					clampf(col.b + grain * 0.6, 0.0, 1.0),
					1.0
				)
			else:
				# Wrapped dark brown leather hilt with alternating strap seams.
				var strap_band: int = int(floor((v - 0.75) * 44.0))
				col = leather_dark if (strap_band & 1) == 0 else leather_base
				col = Color(
					clampf(col.r + grain * 0.5, 0.0, 1.0),
					clampf(col.g + grain * 0.5, 0.0, 1.0),
					clampf(col.b + grain * 0.5, 0.0, 1.0),
					1.0
				)
			img.set_pixel(x, y, col)

	img.generate_mipmaps()
	_cached_tex = ImageTexture.create_from_image(img)
	return _cached_tex
