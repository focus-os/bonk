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
