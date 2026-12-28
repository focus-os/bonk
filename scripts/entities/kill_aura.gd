class_name KillAura
extends RefCounted

# Megabonk-style clean pixelated icy-blue Kill Aura:
# - 128x128 nearest-neighbor pixel ring texture (transparent center, zero interior runes/clutter)
# - Chunky jagged outer ring (#5EB5FF) with crisp ice-white (#D6F2FF) edge pixels
# - Thinner dashed/segmented inner ring (~0.76x outer radius) with 3 clean arc gaps
# - Lightweight short flared translucent ring mesh for the subtle icy perimeter halo (~0.35m)

const TEX_SIZE: int = 128
const CENTER: float = 63.5
const INNER_RING_RATIO: float = 0.76
const INNER_ARC_GAPS: int = 3
const WISPY_RIM_SHADER_PATH: String = "res://scripts/shaders/kill_aura_wispy.gdshader"

const COLOR_ICY_BLUE := Color(0.3686, 0.7098, 1.0, 1.0)  # #5EB5FF
const COLOR_ICE_WHITE := Color(0.8392, 0.9490, 1.0, 1.0) # #D6F2FF
const COLOR_WISPY_BLUE := Color(0.3686, 0.7098, 1.0, 1.0) # #5EB5FF


static func build_pixel_ring_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var outer_r: float = 56.5
	var inner_r: float = outer_r * INNER_RING_RATIO # ~42.94 px

	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var dx: float = (float(x) + 0.5) - 64.0
			var dy: float = (float(y) + 0.5) - 64.0
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)

			# Completely clear center so enemies and terrain stay 100% readable.
			if r < inner_r - 3.5:
				continue

			# 1) Thick, chunky jagged pixelated outer ring in #5EB5FF icy-blue with #D6F2FF edge pixels.
			var jag: float = _outer_jag_offset(ang, x, y)
			var outer_dist: float = absf(r - (outer_r + jag))
			if outer_dist <= 3.15:
				var is_edge_chip: bool = ((x * 17 + y * 31) & 15) == 0 and outer_dist > 2.1
				if not is_edge_chip:
					var col: Color
					var alpha: float
					if outer_dist <= 0.72:
						# Thin crisp ice-white core pixel highlight without blowing out the chunky ring.
						col = COLOR_ICE_WHITE
						alpha = 0.90
					elif outer_dist <= 2.25:
						var hi_pick: bool = (sin(ang * 9.0) > 0.55) or (((x ^ y) & 15) == 0)
						col = COLOR_ICY_BLUE.lerp(COLOR_ICE_WHITE, 0.30 if hi_pick else 0.0)
						alpha = 0.86
					else:
						col = COLOR_ICY_BLUE
						alpha = 0.58
					img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
				continue

			# Subtle outer frost halo hugging the chunky pixel edge (1-2px).
			if r > outer_r + jag and outer_dist <= 4.9:
				var halo_t: float = 1.0 - (outer_dist - 3.15) / 1.75
				if ((x + y) & 1) == 0 or halo_t > 0.55:
					img.set_pixel(x, y, Color(COLOR_ICY_BLUE.r, COLOR_ICY_BLUE.g, COLOR_ICY_BLUE.b, halo_t * 0.22))
				continue

			# 2) Thinner segmented/dashed pixelated inner ring (~0.76x outer radius) with 3 clean arc gaps.
			var inner_dist: float = absf(r - inner_r)
			if inner_dist <= 1.45:
				var sector_u: float = fposmod((ang + PI) / TAU * float(INNER_ARC_GAPS), 1.0)
				# Each 120° sector has an open gap (~22%) and segmented dashes inside the active arc.
				var in_active_arc: bool = sector_u >= 0.11 and sector_u <= 0.89
				var dash_u: float = fposmod((sector_u - 0.11) / 0.78 * 5.0, 1.0)
				var in_dash: bool = in_active_arc and dash_u < 0.76
				if in_dash:
					var ic: Color = COLOR_ICE_WHITE if inner_dist <= 0.50 else COLOR_ICY_BLUE
					var ia: float = 0.82 if inner_dist <= 0.85 else 0.44
					img.set_pixel(x, y, Color(ic.r, ic.g, ic.b, ia))

	return ImageTexture.create_from_image(img)


static func _outer_jag_offset(ang: float, x: int, y: int) -> float:
	# Quantized jagged silhouette so the ring looks authentically chunky and pixelated.
	var wave: float = sin(ang * 12.0) * 0.85 + cos(ang * 20.0 + 1.1) * 0.55
	var hash_n: float = float(((x * 37 + y * 17) ^ (x * 13 - y * 29)) & 7) / 7.0 - 0.5
	return round((wave + hash_n * 0.9) * 1.0) * 0.9


static func build_circle_quad_mesh() -> ArrayMesh:
	# Unit-radius (diameter 2.0m) XZ plane quad facing +Y, UVs [0..1].
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP

	var p00 := Vector3(-1.0, 0.0, -1.0)
	var p10 := Vector3(1.0, 0.0, -1.0)
	var p11 := Vector3(1.0, 0.0, 1.0)
	var p01 := Vector3(-1.0, 0.0, 1.0)

	st.set_normal(up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p00)
	st.set_normal(up); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p10)
	st.set_normal(up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p11)

	st.set_normal(up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p00)
	st.set_normal(up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p11)
	st.set_normal(up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p01)

	return st.commit()


static func build_wispy_rim_mesh() -> ArrayMesh:
	# Lightweight open tapered flared ring right along the outer perimeter (y = 0.0 .. 0.35m).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs: int = 36
	var r_bot: float = 0.87
	var r_top: float = 0.94
	var h: float = 0.35

	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = u0 * TAU
		var a1: float = u1 * TAU
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)

		var b0 := Vector3(c0 * r_bot, -0.02, s0 * r_bot)
		var b1 := Vector3(c1 * r_bot, -0.02, s1 * r_bot)
		var t0 := Vector3(c0 * r_top, h, s0 * r_top)
		var t1 := Vector3(c1 * r_top, h, s1 * r_top)
		var n0 := Vector3(c0, 0.15, s0).normalized()
		var n1 := Vector3(c1, 0.15, s1).normalized()

		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(b0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(b1)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(t1)

		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(b0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(t1)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(t0)

	return st.commit()


static func build_wispy_rim_material() -> ShaderMaterial:
	var shader: Shader = load(WISPY_RIM_SHADER_PATH)
	var mat := ShaderMaterial.new()
	if shader != null:
		mat.shader = shader
		mat.set_shader_parameter("wisp_color", COLOR_WISPY_BLUE)
		mat.set_shader_parameter("highlight_color", COLOR_ICE_WHITE)
		mat.set_shader_parameter("pulse_boost", 0.0)
		mat.set_shader_parameter("alpha_scale", 0.24)
		mat.set_shader_parameter("scroll_speed", 1.65)
	return mat
