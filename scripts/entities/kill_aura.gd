class_name KillAura
extends RefCounted

const TEX_SIZE: int = 256
const CENTER: float = 127.5
const SHARD_COUNT: int = 6

# Vibrant retro PS1 violet-magenta arcane palette.
const COLOR_VIOLET := Color(0.6588, 0.2196, 1.0, 1.0)        # #A838FF
const COLOR_MAGENTA := Color(1.0, 0.2314, 0.7843, 1.0)       # #FF3BC8
const COLOR_HIGHLIGHT := Color(1.0, 0.8392, 1.0, 1.0)        # #FFD6FF
const COLOR_DEEP_GLOW := Color(0.42, 0.08, 0.82, 1.0)


static func build_mana_circle_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# 1) Soft radial retro glow bands behind the outer ring and core geometry.
	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var dx: float = float(x) - CENTER
			var dy: float = float(y) - CENTER
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 125.0:
				continue
			var ang: float = atan2(dy, dx)
			var grad_t: float = 0.5 + 0.5 * sin(ang * 3.0 + r * 0.04)
			var tint: Color = COLOR_VIOLET.lerp(COLOR_MAGENTA, grad_t)

			var a: float = 0.0
			# Outer halo backing double rings.
			if r >= 96.0 and r <= 124.0:
				var d_outer: float = absf(r - 110.0) / 14.0
				a = maxf(a, (1.0 - d_outer * d_outer) * 0.22)
			# Rune band subtle tint.
			if r >= 77.0 and r <= 101.0:
				a = maxf(a, 0.14)
			# Faint central sigil sheen.
			if r <= 44.0:
				var core_t: float = r / 44.0
				a = maxf(a, (1.0 - core_t) * 0.18)

			if a > 0.005:
				# Crisp quantized alpha steps for authentic PS1 feel.
				var qa: float = round(a * 12.0) / 12.0
				img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, qa))

	# 2) Double concentric outer rings with crisp pixel borders and #FFD6FF highlights.
	_draw_ring(img, 118.5, 2.2, true, 0.0)
	_draw_ring(img, 102.0, 1.9, true, 1.2)
	# Subtle dotted perimeter track between outer rings.
	_draw_dashed_ring(img, 110.2, 1.1, 32, 0.42)

	# 3) Segmented arcane tick notches between outer rings (32 fine + 8 bold cardinal/diagonal).
	for i: int in range(32):
		var ang: float = (float(i) / 32.0) * TAU
		var is_major: bool = (i % 4) == 0
		var is_mid: bool = (i % 2) == 0
		var r0: float = 102.5 if is_major else (105.0 if is_mid else 107.0)
		var r1: float = 117.5 if is_major else (115.5 if is_mid else 113.5)
		var w: float = 2.0 if is_major else (1.1 if is_mid else 0.75)
		_draw_radial_seg(img, ang, r0, r1, w, is_major)

	# 4) Inner runic glyph ring (16 stylized pixel arcane symbols around perimeter).
	for g: int in range(16):
		var ang: float = (float(g) / 16.0) * TAU + (PI / 16.0)
		_draw_pixel_rune(img, ang, 91.0, g % 8)

	# 5) Framing inner ring directly inside the rune track.
	_draw_ring(img, 80.5, 1.7, true, 2.1)
	_draw_ring(img, 76.0, 1.0, false, 0.6)

	# 6) Inscribed overlapping rotated geometric star / octagram (two rotated squares at r=78).
	_draw_polygon(img, 4, 78.0, 0.0, 1.9, true)
	_draw_polygon(img, 4, 78.0, PI * 0.25, 1.9, true)

	# 7) Inscribed hexagon (r=75, rotated slightly for rich sacred geometry layering).
	_draw_polygon(img, 6, 75.0, PI / 6.0, 1.4, false)

	# 8) Inner sacred circle + central 8-point arcane compass star.
	_draw_ring(img, 44.0, 1.6, true, 3.0)
	_draw_ring(img, 24.0, 1.2, false, 1.7)
	_draw_polygon(img, 3, 43.0, -PI * 0.5, 1.15, false)
	_draw_polygon(img, 3, 43.0, PI * 0.5, 1.15, false)
	for s: int in range(8):
		var ang: float = (float(s) / 8.0) * TAU
		var r_tip: float = 23.0 if (s % 2) == 0 else 15.0
		_draw_radial_seg(img, ang, 4.0, r_tip, 1.25 if (s % 2) == 0 else 0.85, (s % 2) == 0)

	# 9) Glowing geometric corner nodes at octagram, hexagon, and outer cardinal points.
	for i: int in range(8):
		var ang: float = (float(i) / 8.0) * TAU
		_draw_corner_node(img, _polar(ang, 78.0), 5.2, true)
	for i: int in range(6):
		var ang: float = (float(i) / 6.0) * TAU + PI / 6.0
		_draw_corner_node(img, _polar(ang, 75.0), 4.0, false)
	for i: int in range(4):
		var ang: float = (float(i) / 4.0) * TAU
		_draw_corner_node(img, _polar(ang, 110.2), 5.8, true)
	_draw_corner_node(img, Vector2(CENTER, CENTER), 5.6, true)

	return ImageTexture.create_from_image(img)


static func build_rune_shard_mesh() -> ArrayMesh:
	# Compact 8-triangle octahedron crystal diamond for orbiting violet-magenta rune shards.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var top := Vector3(0.0, 0.34, 0.0)
	var bot := Vector3(0.0, -0.34, 0.0)
	var w: float = 0.16
	var pts: Array[Vector3] = [
		Vector3(w, 0.0, 0.0),
		Vector3(0.0, 0.0, w),
		Vector3(-w, 0.0, 0.0),
		Vector3(0.0, 0.0, -w),
	]

	for i: int in range(4):
		var ni: int = (i + 1) % 4
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[ni]
		var n_top: Vector3 = (p1 - top).cross(p0 - top).normalized()
		st.set_normal(n_top)
		st.set_color(COLOR_HIGHLIGHT)
		st.add_vertex(top)
		st.set_normal(n_top)
		st.set_color(Color.WHITE)
		st.add_vertex(p1)
		st.set_normal(n_top)
		st.set_color(Color.WHITE)
		st.add_vertex(p0)

		var n_bot: Vector3 = (p0 - bot).cross(p1 - bot).normalized()
		st.set_normal(n_bot)
		st.set_color(Color(0.82, 0.65, 1.0))
		st.add_vertex(bot)
		st.set_normal(n_bot)
		st.set_color(Color.WHITE)
		st.add_vertex(p0)
		st.set_normal(n_bot)
		st.set_color(Color.WHITE)
		st.add_vertex(p1)

	return st.commit()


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


static func _polar(ang: float, radius: float) -> Vector2:
	return Vector2(CENTER + cos(ang) * radius, CENTER + sin(ang) * radius)


static func _gradient_color(x: float, y: float, phase: float = 0.0) -> Color:
	var dx: float = x - CENTER
	var dy: float = y - CENTER
	var ang: float = atan2(dy, dx)
	var r: float = sqrt(dx * dx + dy * dy) / 120.0
	var t: float = 0.5 + 0.5 * sin(ang * 2.0 + r * 2.6 + phase)
	return COLOR_VIOLET.lerp(COLOR_MAGENTA, t)


static func _blend_pixel(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= TEX_SIZE or y < 0 or y >= TEX_SIZE or col.a <= 0.001:
		return
	var dst: Color = img.get_pixel(x, y)
	var out_a: float = col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.001:
		return
	# Screen-biased blend so bright #FFD6FF highlights always win over softer borders.
	var r: float = maxf(dst.r * dst.a * (1.0 - col.a) + col.r * col.a, col.r * col.a)
	var g: float = maxf(dst.g * dst.a * (1.0 - col.a) + col.g * col.a, col.g * col.a)
	var b: float = maxf(dst.b * dst.a * (1.0 - col.a) + col.b * col.a, col.b * col.a)
	img.set_pixel(x, y, Color(clampf(r / out_a, 0.0, 1.0), clampf(g / out_a, 0.0, 1.0), clampf(b / out_a, 0.0, 1.0), clampf(out_a, 0.0, 1.0)))


static func _draw_ring(img: Image, radius: float, half_w: float, bright_core: bool, phase: float) -> void:
	var r_min: int = maxi(int(floor(CENTER - radius - half_w - 2.0)), 0)
	var r_max: int = mini(int(ceil(CENTER + radius + half_w + 2.0)), TEX_SIZE - 1)
	for y: int in range(r_min, r_max + 1):
		for x: int in range(r_min, r_max + 1):
			var dx: float = float(x) - CENTER
			var dy: float = float(y) - CENTER
			var dist: float = absf(sqrt(dx * dx + dy * dy) - radius)
			if dist > half_w + 1.2:
				continue
			var base: Color = _gradient_color(float(x), float(y), phase)
			if dist <= half_w * 0.45 and bright_core:
				_blend_pixel(img, x, y, Color(COLOR_HIGHLIGHT.r, COLOR_HIGHLIGHT.g, COLOR_HIGHLIGHT.b, 0.98))
			elif dist <= half_w:
				var c: Color = base.lerp(COLOR_HIGHLIGHT, 0.28 if bright_core else 0.14)
				_blend_pixel(img, x, y, Color(c.r, c.g, c.b, 0.92))
			else:
				var fade: float = clampf(1.0 - (dist - half_w) / 1.2, 0.0, 1.0)
				_blend_pixel(img, x, y, Color(base.r, base.g, base.b, fade * 0.48))


static func _draw_dashed_ring(img: Image, radius: float, half_w: float, segments: int, duty: float) -> void:
	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var dx: float = float(x) - CENTER
			var dy: float = float(y) - CENTER
			var dist: float = absf(sqrt(dx * dx + dy * dy) - radius)
			if dist > half_w + 0.8:
				continue
			var u: float = fposmod((atan2(dy, dx) / TAU) * float(segments), 1.0)
			if u > duty:
				continue
			var base: Color = _gradient_color(float(x), float(y), 0.7)
			var a: float = 0.88 if dist <= half_w else 0.42
			_blend_pixel(img, x, y, Color(base.r, base.g, base.b, a))


static func _draw_radial_seg(img: Image, ang: float, r0: float, r1: float, half_w: float, bright_core: bool) -> void:
	_draw_line(img, _polar(ang, r0), _polar(ang, r1), half_w, bright_core)


static func _draw_polygon(img: Image, sides: int, radius: float, start_ang: float, half_w: float, bright_core: bool) -> void:
	for i: int in range(sides):
		var a0: float = start_ang + (float(i) / float(sides)) * TAU
		var a1: float = start_ang + (float(i + 1) / float(sides)) * TAU
		_draw_line(img, _polar(a0, radius), _polar(a1, radius), half_w, bright_core)


static func _draw_line(img: Image, a: Vector2, b: Vector2, half_w: float, bright_core: bool) -> void:
	var pad: float = half_w + 1.6
	var x0: int = maxi(int(floor(minf(a.x, b.x) - pad)), 0)
	var x1: int = mini(int(ceil(maxf(a.x, b.x) + pad)), TEX_SIZE - 1)
	var y0: int = maxi(int(floor(minf(a.y, b.y) - pad)), 0)
	var y1: int = mini(int(ceil(maxf(a.y, b.y) + pad)), TEX_SIZE - 1)
	var ab: Vector2 = b - a
	var ab_len_sq: float = maxf(ab.length_squared(), 0.0001)

	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var p := Vector2(float(x), float(y))
			var t: float = clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
			var closest: Vector2 = a + ab * t
			var dist: float = p.distance_to(closest)
			if dist > half_w + 1.1:
				continue
			var base: Color = _gradient_color(float(x), float(y), 1.4)
			if dist <= maxf(half_w * 0.48, 0.55) and bright_core:
				_blend_pixel(img, x, y, Color(COLOR_HIGHLIGHT.r, COLOR_HIGHLIGHT.g, COLOR_HIGHLIGHT.b, 0.98))
			elif dist <= half_w:
				var c: Color = base.lerp(COLOR_HIGHLIGHT, 0.30 if bright_core else 0.16)
				_blend_pixel(img, x, y, Color(c.r, c.g, c.b, 0.92))
			else:
				var fade: float = clampf(1.0 - (dist - half_w) / 1.1, 0.0, 1.0)
				_blend_pixel(img, x, y, Color(base.r, base.g, base.b, fade * 0.44))


static func _draw_corner_node(img: Image, pos: Vector2, radius: float, bright: bool) -> void:
	var x0: int = maxi(int(floor(pos.x - radius - 1.0)), 0)
	var x1: int = mini(int(ceil(pos.x + radius + 1.0)), TEX_SIZE - 1)
	var y0: int = maxi(int(floor(pos.y - radius - 1.0)), 0)
	var y1: int = mini(int(ceil(pos.y + radius + 1.0)), TEX_SIZE - 1)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var dx: float = absf(float(x) - pos.x)
			var dy: float = absf(float(y) - pos.y)
			# Crisp diamond star metric (Manhattan + soft radial).
			var manh: float = dx + dy
			if manh > radius + 1.0:
				continue
			if manh <= radius * (0.48 if bright else 0.38):
				_blend_pixel(img, x, y, COLOR_HIGHLIGHT)
			elif manh <= radius * 0.78:
				var c: Color = COLOR_MAGENTA.lerp(COLOR_HIGHLIGHT, 0.35 if bright else 0.15)
				_blend_pixel(img, x, y, Color(c.r, c.g, c.b, 0.94))
			else:
				var fade: float = clampf(1.0 - (manh - radius * 0.78) / (radius * 0.45 + 1.0), 0.0, 1.0)
				_blend_pixel(img, x, y, Color(COLOR_VIOLET.r, COLOR_VIOLET.g, COLOR_VIOLET.b, fade * 0.65))


static func _draw_pixel_rune(img: Image, ang: float, ring_r: float, glyph_id: int) -> void:
	# Compact 5x5 stylized arcane rune bitmaps oriented tangentially along the rune ring.
	var patterns: Array = [
		# 0: Diamond-cross
		[
			"00100",
			"01010",
			"10101",
			"01010",
			"00100",
		],
		# 1: Chevron-bar
		[
			"10001",
			"01010",
			"00100",
			"11111",
			"00100",
		],
		# 2: Trident
		[
			"10101",
			"10101",
			"01110",
			"00100",
			"00100",
		],
		# 3: Z-sigil
		[
			"11111",
			"00010",
			"00100",
			"01000",
			"11111",
		],
		# 4: Hourglass
		[
			"11111",
			"01010",
			"00100",
			"01010",
			"11111",
		],
		# 5: Twin-pillar
		[
			"01010",
			"11111",
			"01010",
			"11111",
			"01010",
		],
		# 6: Eye-diamond
		[
			"01110",
			"10001",
			"10101",
			"10001",
			"01110",
		],
		# 7: Spear-cross
		[
			"00100",
			"01110",
			"10101",
			"00100",
			"01010",
		],
	]

	var grid: Array = patterns[glyph_id % patterns.size()]
	var rad_dir := Vector2(cos(ang), sin(ang))
	var tan_dir := Vector2(-rad_dir.y, rad_dir.x)
	var base_pos: Vector2 = _polar(ang, ring_r)
	var step: float = 1.65

	for row: int in range(5):
		var line: String = grid[row]
		var r_off: float = float(2 - row) * step
		for col: int in range(5):
			if line[col] != "1":
				continue
			var t_off: float = float(col - 2) * step
			var p: Vector2 = base_pos + tan_dir * t_off + rad_dir * r_off
			var px: int = int(round(p.x))
			var py: int = int(round(p.y))
			var c: Color = _gradient_color(p.x, p.y, float(glyph_id) * 0.6).lerp(COLOR_HIGHLIGHT, 0.55)
			_blend_pixel(img, px, py, Color(c.r, c.g, c.b, 0.96))
			# Crisp 1-pixel violet halo around rune core.
			_blend_pixel(img, px + 1, py, Color(COLOR_MAGENTA.r, COLOR_MAGENTA.g, COLOR_MAGENTA.b, 0.35))
			_blend_pixel(img, px - 1, py, Color(COLOR_VIOLET.r, COLOR_VIOLET.g, COLOR_VIOLET.b, 0.35))
			_blend_pixel(img, px, py + 1, Color(COLOR_MAGENTA.r, COLOR_MAGENTA.g, COLOR_MAGENTA.b, 0.35))
			_blend_pixel(img, px, py - 1, Color(COLOR_VIOLET.r, COLOR_VIOLET.g, COLOR_VIOLET.b, 0.35))
