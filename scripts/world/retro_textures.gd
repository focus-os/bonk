class_name RetroTextures
extends RefCounted

const TEX_SIZE: int = 128

static var _grass_tex: ImageTexture
static var _cliff_tex: ImageTexture


static func get_grass_texture() -> ImageTexture:
	if _grass_tex == null:
		_grass_tex = _bake_mossy_grass()
	return _grass_tex


static func get_cliff_texture() -> ImageTexture:
	if _cliff_tex == null:
		_cliff_tex = _bake_stratified_cliff()
	return _cliff_tex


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
			var wobble: float = (_hashf(posmod(cx + dx, TEX_SIZE) >> 1, wy >> 1, seed_val) - 0.5) * 0.42
			if d2 + wobble <= 1.0:
				var wx: int = posmod(cx + dx, TEX_SIZE)
				grid[wy * TEX_SIZE + wx] = color_idx


static func _bake_mossy_grass() -> ImageTexture:
	var palette: Array[Color] = [
		Color.html("#244726"), # 0: base rich dark forest green
		Color.html("#2F5B2E"), # 1: lighter mossy blotch
		Color.html("#1C391F"), # 2: deep shaded moss
		Color.html("#3A542C"), # 3: warm olive-moss accent
	]
	var grid := PackedInt32Array()
	grid.resize(TEX_SIZE * TEX_SIZE)
	grid.fill(0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 138001

	# Broad seamless deep-shadow moss patches (chunky 2px/4px painterly feel).
	for i: int in range(52):
		var cx: int = rng.randi_range(0, TEX_SIZE - 1)
		var cy: int = rng.randi_range(0, TEX_SIZE - 1)
		var rx: int = rng.randi_range(6, 15)
		var ry: int = rng.randi_range(5, 13)
		_stamp_wrapped_blob(grid, cx, cy, rx, ry, 2, 11 + i)

	# Lighter mossy islands so plateau tops have crisp stylized breakup.
	for i: int in range(44):
		var cx: int = rng.randi_range(0, TEX_SIZE - 1)
		var cy: int = rng.randi_range(0, TEX_SIZE - 1)
		var rx: int = rng.randi_range(4, 11)
		var ry: int = rng.randi_range(4, 10)
		_stamp_wrapped_blob(grid, cx, cy, rx, ry, 1, 101 + i)

	# Sparse warm olive-moss highlights.
	for i: int in range(22):
		var cx: int = rng.randi_range(0, TEX_SIZE - 1)
		var cy: int = rng.randi_range(0, TEX_SIZE - 1)
		var rx: int = rng.randi_range(3, 8)
		var ry: int = rng.randi_range(3, 7)
		_stamp_wrapped_blob(grid, cx, cy, rx, ry, 3, 211 + i)

	# Subtle chunky pixel-art grass blade flecks (2x4 clusters snapped to 2px grid).
	for i: int in range(180):
		var gx: int = rng.randi_range(0, (TEX_SIZE >> 1) - 1) * 2
		var gy: int = rng.randi_range(0, (TEX_SIZE >> 1) - 1) * 2
		var tip_col: int = 1 if rng.randf() < 0.65 else 3
		var root_col: int = 2
		for px: int in range(2):
			for py: int in range(2):
				grid[posmod(gy + py, TEX_SIZE) * TEX_SIZE + posmod(gx + px, TEX_SIZE)] = tip_col
		for px: int in range(2):
			grid[posmod(gy + 2, TEX_SIZE) * TEX_SIZE + posmod(gx + px, TEX_SIZE)] = root_col

	# Quantize gently onto 2x2 pixel blocks for ultra-crisp OpenBonk retro pixel readability.
	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	for by: int in range(0, TEX_SIZE, 2):
		for bx: int in range(0, TEX_SIZE, 2):
			var base_c: Color = palette[grid[by * TEX_SIZE + bx]]
			# Slight deterministic value jitter per 2x2 texel block keeps flat plateaus lively.
			var jitter: float = 0.94 + _hashf(bx >> 1, by >> 1, 777) * 0.12
			var c := Color(
				clampf(base_c.r * jitter, 0.0, 1.0),
				clampf(base_c.g * jitter, 0.0, 1.0),
				clampf(base_c.b * jitter, 0.0, 1.0),
				1.0
			)
			for py: int in range(2):
				for px: int in range(2):
					img.set_pixel(bx + px, by + py, c)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _bake_stratified_cliff() -> ImageTexture:
	var c_mid := Color.html("#5A402E")
	var c_light := Color.html("#6E5039")
	var c_dark := Color.html("#402C1F")
	var c_slate := Color.html("#4F4740")
	var tones: Array[Color] = [c_mid, c_light, c_dark, c_slate]

	# Chunky horizontal stratified rock courses totaling exactly 128px height (seamless V wrap).
	var row_heights: Array[int] = [18, 14, 20, 12, 16, 18, 14, 16]
	var row_top: Array[int] = []
	var row_bot: Array[int] = []
	var acc: int = 0
	for rh: int in row_heights:
		row_top.append(acc)
		acc += rh
		row_bot.append(acc)

	var rng := RandomNumberGenerator.new()
	rng.seed = 138002

	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)

	for r_idx: int in range(row_heights.size()):
		var y0: int = row_top[r_idx]
		var y1: int = row_bot[r_idx]
		var rh: int = y1 - y0
		var num_blocks: int = 3 if (r_idx % 2 == 0) else 4
		var offset_x: int = (r_idx * 22) % TEX_SIZE
		var block_w: int = int(floor(float(TEX_SIZE) / float(num_blocks)))

		# Pick a base tone for every stone block in this stratum.
		var block_colors: Array[Color] = []
		for bi: int in range(num_blocks):
			var pick: float = rng.randf()
			if pick < 0.42:
				block_colors.append(tones[0])
			elif pick < 0.72:
				block_colors.append(tones[1])
			elif pick < 0.88:
				block_colors.append(tones[3])
			else:
				block_colors.append(tones[2])

		for by: int in range(y0, y1, 2):
			var local_y: int = by - y0
			var is_bottom_seam: bool = (local_y >= rh - 2)
			var is_top_bevel: bool = (local_y < 2)
			for bx: int in range(0, TEX_SIZE, 2):
				var sx: int = posmod(bx + offset_x, TEX_SIZE)
				var bi: int = mini(sx / block_w, num_blocks - 1)
				var local_x: int = sx - bi * block_w
				var is_v_seam: bool = (local_x < 2)
				# Slight chunky step wobble on horizontal seams so strata feel hand-chiseled.
				var wobble_seam: bool = (local_y >= rh - 4) and (_hashf(bx >> 2, r_idx, 333) > 0.76)

				var col: Color
				if is_bottom_seam or wobble_seam:
					col = c_dark.darkened(0.18)
				elif is_v_seam:
					col = c_dark.darkened(0.10)
				else:
					col = block_colors[bi]
					if is_top_bevel:
						col = col.lightened(0.14)
					elif local_x < 4:
						col = col.lightened(0.06)
					elif local_x >= block_w - 4:
						col = col.darkened(0.08)

					var rock_jitter: float = 0.93 + _hashf(bx >> 1, by >> 1, 911 + r_idx) * 0.14
					col = Color(
						clampf(col.r * rock_jitter, 0.0, 1.0),
						clampf(col.g * rock_jitter, 0.0, 1.0),
						clampf(col.b * rock_jitter, 0.0, 1.0),
						1.0
					)

				for py: int in range(2):
					for px: int in range(2):
						img.set_pixel(bx + px, by + py, col)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
