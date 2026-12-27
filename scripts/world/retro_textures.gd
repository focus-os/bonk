class_name RetroTextures
extends RefCounted

const TEX_SIZE: int = 64

static var _grass_tex: ImageTexture
static var _cliff_tex: ImageTexture
static var _grass_lip_tex: ImageTexture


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
	# Vibrant retro PS1 dappled mossy grass palette (Megabonk highland greens).
	var palette: Array[Color] = [
		Color.html("#3E7B33"), # 0: vibrant meadow green base
		Color.html("#4F923D"), # 1: bright sunlit grass cluster
		Color.html("#2D5D28"), # 2: deep mossy shadow blotch
		Color.html("#64A442"), # 3: warm lime-moss highlight
		Color.html("#366C2D"), # 4: rich clover midtone
	]
	var grid := PackedInt32Array()
	grid.resize(TEX_SIZE * TEX_SIZE)
	grid.fill(0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 141001

	# Broad dappled shadow moss patches.
	for i: int in range(34):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(4, 9),
			rng.randi_range(4, 8),
			2,
			17 + i
		)

	# Midtone clover pockets for soft pixel breakup.
	for i: int in range(28):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(3, 7),
			rng.randi_range(3, 7),
			4,
			97 + i
		)

	# Brighter sunlit grass islands.
	for i: int in range(32):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(3, 7),
			rng.randi_range(3, 6),
			1,
			181 + i
		)

	# Sparse crisp lime highlights.
	for i: int in range(18):
		_stamp_wrapped_blob(
			grid,
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(0, TEX_SIZE - 1),
			rng.randi_range(2, 4),
			rng.randi_range(2, 4),
			3,
			281 + i
		)

	# Crisp single-pixel/2px grass blade flecks for authentic 64x64 PS1 crunch.
	for _i: int in range(140):
		var gx: int = rng.randi_range(0, TEX_SIZE - 1)
		var gy: int = rng.randi_range(0, TEX_SIZE - 1)
		var tip_col: int = 3 if rng.randf() < 0.48 else 1
		grid[gy * TEX_SIZE + gx] = tip_col
		grid[posmod(gy + 1, TEX_SIZE) * TEX_SIZE + gx] = 2

	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	for py: int in range(TEX_SIZE):
		for px: int in range(TEX_SIZE):
			var base_c: Color = palette[grid[py * TEX_SIZE + px]]
			var jitter: float = 0.93 + _hashf(px, py, 709) * 0.14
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
	# Warm earthy brown PS1 cliff strata with dark rock seams and soil speckles.
	var c_mid := Color.html("#7A5236")
	var c_warm := Color.html("#916240")
	var c_dark := Color.html("#4A301F")
	var c_deep := Color.html("#372317")
	var c_rock := Color.html("#645143")
	var tones: Array[Color] = [c_mid, c_warm, c_rock, c_dark]

	# Horizontal strata summing exactly to 64px (seamless vertical tiling).
	var row_heights: Array[int] = [10, 8, 12, 8, 10, 8, 8]
	var row_top: Array[int] = []
	var row_bot: Array[int] = []
	var acc: int = 0
	for rh: int in row_heights:
		row_top.append(acc)
		acc += rh
		row_bot.append(acc)

	var rng := RandomNumberGenerator.new()
	rng.seed = 141002

	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)

	for r_idx: int in range(row_heights.size()):
		var y0: int = row_top[r_idx]
		var y1: int = row_bot[r_idx]
		var rh: int = y1 - y0
		var num_blocks: int = 3 if (r_idx % 2 == 0) else 4
		var offset_x: int = (r_idx * 13) % TEX_SIZE
		var block_w: int = int(floor(float(TEX_SIZE) / float(num_blocks)))

		var block_colors: Array[Color] = []
		for _bi: int in range(num_blocks):
			var pick: float = rng.randf()
			if pick < 0.42:
				block_colors.append(tones[0])
			elif pick < 0.72:
				block_colors.append(tones[1])
			elif pick < 0.88:
				block_colors.append(tones[2])
			else:
				block_colors.append(tones[3])

		for py: int in range(y0, y1):
			var local_y: int = py - y0
			var is_bottom_seam: bool = (local_y == rh - 1)
			var is_top_bevel: bool = (local_y == 0)
			for px: int in range(TEX_SIZE):
				var sx: int = posmod(px + offset_x, TEX_SIZE)
				var bi: int = mini(sx / block_w, num_blocks - 1)
				var local_x: int = sx - bi * block_w
				var is_v_seam: bool = (local_x == 0)
				var wobble_seam: bool = (local_y >= rh - 2) and (_hashf(px >> 1, r_idx, 331) > 0.76)

				var col: Color
				if is_bottom_seam or wobble_seam:
					col = c_deep
				elif is_v_seam:
					col = c_dark
				else:
					col = block_colors[bi]
					if is_top_bevel:
						col = col.lightened(0.14)
					elif local_x == 1:
						col = col.lightened(0.06)
					elif local_x == block_w - 1:
						col = col.darkened(0.10)

					var rock_jitter: float = 0.91 + _hashf(px, py, 919 + r_idx) * 0.18
					col = Color(
						clampf(col.r * rock_jitter, 0.0, 1.0),
						clampf(col.g * rock_jitter, 0.0, 1.0),
						clampf(col.b * rock_jitter, 0.0, 1.0),
						1.0
					)

				img.set_pixel(px, py, col)

	# Small embedded earthy pebbles for crisp retro texture detail.
	for _i: int in range(42):
		var px: int = rng.randi_range(0, TEX_SIZE - 2)
		var py: int = rng.randi_range(0, TEX_SIZE - 2)
		var pebble: Color = c_rock.lightened(0.12) if rng.randf() < 0.5 else c_dark.lightened(0.08)
		img.set_pixel(px, py, pebble)
		img.set_pixel(px + 1, py, pebble.darkened(0.08))
		img.set_pixel(px, py + 1, pebble.darkened(0.16))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _bake_grass_lip() -> ImageTexture:
	# 64x64 pixel-art hanging grass rim overhang lip (opaque top dripping down into jagged blades,
	# dark pixel shadow rim underneath, transparent alpha below for crisp alpha-scissor rendering).
	var c_bright := Color.html("#5DA042")
	var c_mid := Color.html("#3E7B33")
	var c_dark := Color.html("#264D21")
	var c_shadow := Color.html("#192F16")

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
			var jitter: float = 0.94 + _hashf(px, py, 677) * 0.12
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
