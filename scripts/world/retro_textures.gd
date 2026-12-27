class_name RetroTextures
extends RefCounted

const TEX_SIZE: int = 64

static var _grass_tex: ImageTexture
static var _cliff_tex: ImageTexture
static var _grass_lip_tex: ImageTexture
static var _terrain_shader: Shader


static func get_grass_texture() -> ImageTexture:
	if _grass_tex == null:
		_grass_tex = _bake_mossy_grass()
	return _grass_tex


static func get_cliff_texture() -> ImageTexture:
	if _cliff_tex == null:
		_cliff_tex = _bake_earthy_cliff()
	return _cliff_tex


static func get_grass_lip_texture() -> ImageTexture:
	if _grass_lip_tex == null:
		_grass_lip_tex = _bake_grass_lip()
	return _grass_lip_tex


static func get_terrain_shader() -> Shader:
	if _terrain_shader == null:
		_terrain_shader = Shader.new()
		_terrain_shader.code = """shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform sampler2D grass_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float grass_uv_meters = 6.5;
uniform float cliff_uv_u_meters = 6.2;
uniform float cliff_uv_v_meters = 4.6;
uniform float low_y = 0.0;
uniform float span_y = 24.5;
uniform float rim_start_radius = 135.0;

// cos(28 deg) = 0.8829476, cos(30 deg) = 0.8660254
uniform float cliff_ny_low = 0.864;
uniform float cliff_ny_high = 0.885;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	float slope_ny = clamp(n.y, 0.0, 1.0);
	float cliff_mask = 1.0 - smoothstep(cliff_ny_low, cliff_ny_high, slope_ny);

	// Walkable olive-sage mossy grass with subtle valley-to-ridge elevation tint.
	vec2 grass_uv = v_world_pos.xz / grass_uv_meters;
	vec3 grass_sample = texture(grass_tex, grass_uv).rgb;
	float elev_t = clamp((v_world_pos.y - low_y) / max(span_y, 1.0), 0.0, 1.0);
	vec3 valley_tint = vec3(0.84, 0.91, 0.80);
	vec3 ridge_tint = vec3(1.13, 1.12, 0.96);
	vec3 grass_col = grass_sample * mix(valley_tint, ridge_tint, elev_t);

	// Steep outcrops & canyon rim faces: chunky natural earthy dirt & mossy rock cliff strata.
	// Dominant horizontal axis projection keeps vertical faces crisp with zero UV stretching.
	vec2 cliff_uv = (abs(n.x) > abs(n.z))
		? vec2(v_world_pos.z / cliff_uv_u_meters, -v_world_pos.y / cliff_uv_v_meters)
		: vec2(v_world_pos.x / cliff_uv_u_meters, -v_world_pos.y / cliff_uv_v_meters);
	vec3 cliff_sample = texture(cliff_tex, cliff_uv).rgb;

	// Gentle directional facet shading + subtle darkening near outer mountain rim crests.
	float rim_t = smoothstep(rim_start_radius, rim_start_radius + 32.0, length(v_world_pos.xz));
	float rim_shade = mix(1.0, 0.84, rim_t * 0.75);
	vec3 cliff_col = cliff_sample * mix(0.92, 1.06, clamp(n.z * 0.35 - n.x * 0.25 + 0.5, 0.0, 1.0));

	ALBEDO = mix(grass_col, cliff_col, cliff_mask) * rim_shade;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
"""
	return _terrain_shader



static func _hash2(x: int, y: int, seed_val: int) -> int:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 2147483647) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return (n ^ (n >> 16)) & 0x7FFFFFFF


static func _hashf(x: int, y: int, seed_val: int) -> float:
	return float(_hash2(x, y, seed_val) & 0xFFFF) / 65535.0


static func _stamp_wrapped_blob(
	grid: PackedInt32Array,
	cx: int,
	cy: int,
	rx: int,
	ry: int,
	color_idx: int,
	seed_val: int
) -> void:
	for dy: int in range(-ry, ry + 1):
		var wy: int = posmod(cy + dy, TEX_SIZE)
		var ny: float = float(dy) / maxf(float(ry), 1.0)
		for dx: int in range(-rx, rx + 1):
			var nx: float = float(dx) / maxf(float(rx), 1.0)
			var d2: float = nx * nx + ny * ny
			var wobble: float = (_hashf(posmod(cx + dx, TEX_SIZE), wy, seed_val) - 0.5) * 0.45
			if d2 + wobble <= 1.0:
				var wx: int = posmod(cx + dx, TEX_SIZE)
				grid[wy * TEX_SIZE + wx] = color_idx


static func _bake_mossy_grass() -> ImageTexture:
	# Calm, cohesive Megabonk olive-sage grass palette with subtle low-contrast grain
	# so Gladius, enemies, projectiles, and XP gems pop cleanly.
	var palette: Array[Color] = [
		Color.html("#6B894A"), # 0: calm olive-sage meadow base
		Color.html("#749252"), # 1: soft sunlit sage patch
		Color.html("#627E43"), # 2: gentle shaded olive patch
		Color.html("#7C9959"), # 3: subtle warm meadow highlight
		Color.html("#678447"), # 4: cohesive midtone blend
	]
	var grid := PackedInt32Array()
	grid.resize(TEX_SIZE * TEX_SIZE)
	grid.fill(0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 141001

	# Broad, gentle dappled olive patches (no harsh dark noise squares).
	for i: int in range(20):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(6, 12),
			rng.randi_range(6, 11),
			2,
			17 + i
		)

	# Soft midtone breakup.
	for i: int in range(22):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(5, 11),
			rng.randi_range(5, 10),
			4,
			97 + i
		)

	# Broad sunlit sage islands.
	for i: int in range(22):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(5, 10),
			rng.randi_range(5, 9),
			1,
			181 + i
		)

	# Very soft warm meadow highlights.
	for i: int in range(12):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(4, 7),
			rng.randi_range(4, 7),
			3,
			281 + i
		)

	# Subtle low-contrast 1px grass grain flecks (no harsh bright/dark checkerboard pairs).
	for _i: int in range(90):
		var gx: int = rng.randi_range(0, TEX_SIZE - 1)
		var gy: int = rng.randi_range(0, TEX_SIZE - 1)
		grid[gy * TEX_SIZE + gx] = 1 if rng.randf() < 0.52 else 4

	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	for py: int in range(TEX_SIZE):
		for px: int in range(TEX_SIZE):
			var base_c: Color = palette[grid[py * TEX_SIZE + px]]
			var jitter: float = 0.97 + _hashf(px, py, 709) * 0.06
			img.set_pixel(
				px,
				py,
				Color(
					clampf(base_c.r * jitter, 0.0, 1.0),
					clampf(base_c.g * jitter, 0.0, 1.0),
					clampf(base_c.b * jitter, 0.0, 1.0),
					1.0
				)
			)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _bake_earthy_cliff() -> ImageTexture:
	# Chunky 64x64 seamless PS1 natural canyon cliff texture:
	# layered warm dirt, wavy dark soil seams, and embedded mossy stones (zero brick mortar lines).
	var palette: Array[Color] = [
		Color.html("#7D5335"), # 0: warm canyon dirt base
		Color.html("#946642"), # 1: sunlit clay/ochre band
		Color.html("#644129"), # 2: shaded rich earth
		Color.html("#4A2F1D"), # 3: dark soil seam / crevice
		Color.html("#382316"), # 4: deep crevice shadow
		Color.html("#6A5B4E"), # 5: embedded stone midtone
		Color.html("#817162"), # 6: embedded stone highlight
		Color.html("#447435"), # 7: mossy stone tuft
		Color.html("#588E40"), # 8: bright moss fleck
	]
	var grid := PackedInt32Array()
	grid.resize(TEX_SIZE * TEX_SIZE)
	grid.fill(0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 141502

	# 1) Seamless wavy horizontal sedimentary earth strata (no straight horizontal lines).
	for py: int in range(TEX_SIZE):
		for px: int in range(TEX_SIZE):
			var u: float = float(px) * TAU / float(TEX_SIZE)
			var v: float = float(py) * TAU / float(TEX_SIZE)
			var warp: float = (
				sin(u * 2.0 + 0.4) * 3.2
				+ cos(u * 3.0 - 1.1) * 1.9
				+ sin(u * 5.0 + 2.3) * 0.9
			)
			var wy: float = fposmod(float(py) + warp, float(TEX_SIZE))
			var band_val: float = sin(wy * TAU / 16.0) + 0.45 * cos(wy * TAU / 8.0 + sin(u * 2.0) * 0.8)
			var noise: float = (_hashf(px, py, 211) - 0.5) * 0.35 + 0.25 * sin(u * 4.0 + v * 2.0)
			var s: float = band_val + noise
			var col_idx: int = 0
			if s > 0.72:
				col_idx = 1
			elif s > -0.25:
				col_idx = 0
			elif s > -0.92:
				col_idx = 2
			else:
				col_idx = 3
			grid[py * TEX_SIZE + px] = col_idx

	# 2) Organic dappled clay & dark soil patches breaking up horizontal bands.
	for i: int in range(26):
		var c_idx: int = 2 if (i % 3 != 0) else 1
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(3, 8),
			rng.randi_range(2, 4),
			c_idx,
			401 + i
		)

	# 3) Wavy dark soil/root seams (organic short crevices, never rectangular grids).
	for i: int in range(14):
		var sx: int = rng.randi_range(0, TEX_SIZE - 1)
		var sy: int = rng.randi_range(0, TEX_SIZE - 1)
		var length: int = rng.randi_range(6, 16)
		var cur_y: int = sy
		for step: int in range(length):
			var wx: int = posmod(sx + step, TEX_SIZE)
			var wy: int = posmod(cur_y, TEX_SIZE)
			grid[wy * TEX_SIZE + wx] = 4 if (step % 3 != 0) else 3
			if step % 2 == 1 and _hashf(wx, wy, 523 + i) > 0.55:
				grid[posmod(wy + 1, TEX_SIZE) * TEX_SIZE + wx] = 3
			var drift: float = _hashf(step, i, 541)
			if drift < 0.24:
				cur_y -= 1
			elif drift > 0.76:
				cur_y += 1

	# 4) Embedded chunky stones with subtle shadow bottom and highlight top + mossy cap flecks.
	for i: int in range(18):
		var cx: int = rng.randi_range(0, TEX_SIZE - 1)
		var cy: int = rng.randi_range(0, TEX_SIZE - 1)
		var rx: int = rng.randi_range(2, 5)
		var ry: int = rng.randi_range(2, 4)
		# Shadow lip below stone.
		_stamp_wrapped_blob(grid, cx, posmod(cy + 1, TEX_SIZE), rx, ry, 4, 601 + i)
		# Stone body.
		_stamp_wrapped_blob(grid, cx, cy, rx, ry, 5, 651 + i)
		# Sunlit upper rim of stone.
		for dx: int in range(-rx + 1, rx):
			if _hashf(posmod(cx + dx, TEX_SIZE), cy, 701 + i) > 0.25:
				var hx: int = posmod(cx + dx, TEX_SIZE)
				var hy: int = posmod(cy - ry + 1, TEX_SIZE)
				if grid[hy * TEX_SIZE + hx] == 5:
					grid[hy * TEX_SIZE + hx] = 6
		# Occasional moss tufts clinging to the upper edge of embedded stones.
		if rng.randf() < 0.58:
			var mrx: int = maxi(1, rx - 1)
			var mry: int = 1
			_stamp_wrapped_blob(grid, cx, posmod(cy - ry + 1, TEX_SIZE), mrx, mry, 7, 751 + i)
			if rng.randf() < 0.55:
				var mx: int = posmod(cx + rng.randi_range(-mrx, mrx), TEX_SIZE)
				var my: int = posmod(cy - ry + 1, TEX_SIZE)
				grid[my * TEX_SIZE + mx] = 8

	# 5) Loose cliff moss pockets tucked into soil seams.
	for i: int in range(10):
		var mx: int = rng.randi_range(0, TEX_SIZE - 1)
		var my: int = rng.randi_range(0, TEX_SIZE - 1)
		_stamp_wrapped_blob(grid, mx, my, rng.randi_range(1, 3), 1, 7, 811 + i)
		if rng.randf() < 0.6:
			grid[my * TEX_SIZE + mx] = 8

	# 6) Chunky PS1 grit & pebble flecks.
	for _i: int in range(95):
		var px: int = rng.randi_range(0, TEX_SIZE - 1)
		var py: int = rng.randi_range(0, TEX_SIZE - 1)
		var r: float = rng.randf()
		if r < 0.35:
			grid[py * TEX_SIZE + px] = 4
		elif r < 0.68:
			grid[py * TEX_SIZE + px] = 1
		else:
			grid[py * TEX_SIZE + px] = 6

	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	for py: int in range(TEX_SIZE):
		for px: int in range(TEX_SIZE):
			var base_c: Color = palette[grid[py * TEX_SIZE + px]]
			var jitter: float = 0.92 + _hashf(px, py, 919) * 0.16
			img.set_pixel(
				px,
				py,
				Color(
					clampf(base_c.r * jitter, 0.0, 1.0),
					clampf(base_c.g * jitter, 0.0, 1.0),
					clampf(base_c.b * jitter, 0.0, 1.0),
					1.0
				)
			)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _bake_grass_lip() -> ImageTexture:
	# 64x64 pixel-art hanging grass rim overhang lip harmonized with the calm olive-sage grass palette.
	var c_bright := Color.html("#799655")
	var c_mid := Color.html("#648144")
	var c_dark := Color.html("#4C6333")
	var c_shadow := Color.html("#354724")

	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Seamless periodic jagged drip profile across X (length in pixels out of 64).
	var drip_len := PackedInt32Array()
	drip_len.resize(TEX_SIZE)
	for px: int in range(TEX_SIZE):
		var wave: float = (
			sin(float(px) * TAU / 16.0) * 5.0
			+ sin(float(px) * TAU / 8.0 + 1.3) * 3.5
			+ cos(float(px) * TAU / 32.0 - 0.6) * 4.0
		)
		var tooth: float = (_hashf(px >> 1, 5, 503) - 0.5) * 14.0
		drip_len[px] = clampi(int(round(24.0 + wave + tooth)), 10, 52)

	for px: int in range(TEX_SIZE):
		var dlen: int = drip_len[px]
		for py: int in range(TEX_SIZE):
			if py >= dlen:
				continue
			var col: Color
			if py >= dlen - 4:
				col = c_shadow
			elif py >= dlen - 10:
				col = c_dark
			elif py < 8:
				col = c_bright if _hashf(px, py, 613) > 0.35 else c_mid
			else:
				var r: float = _hashf(px, py, 641)
				if r > 0.72:
					col = c_bright
				elif r > 0.25:
					col = c_mid
				else:
					col = c_dark
			var jitter: float = 0.96 + _hashf(px, py, 677) * 0.08
			img.set_pixel(
				px,
				py,
				Color(
					clampf(col.r * jitter, 0.0, 1.0),
					clampf(col.g * jitter, 0.0, 1.0),
					clampf(col.b * jitter, 0.0, 1.0),
					1.0
				)
			)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
