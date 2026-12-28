@tool
extends SceneTree
# Deterministic PS1 64x64 -> padded 1024x1024 forest atlas baker.
# Run headless: godot --headless --path . --script res://scripts/tools/ps1_atlas_baker.gd
# Output: res://assets/textures/forest_atlas.png (RGB8, 8x8 cells, 128px stride, 32px border).

const OUTPUT_PATH: String = "res://assets/textures/forest_atlas.png"
const ATLAS_SIZE: int = AtlasCells.ATLAS_SIZE
const CELL_STRIDE: int = AtlasCells.CELL_STRIDE
const T: int = AtlasCells.TILE_SIZE
const PAD: int = AtlasCells.PAD_SIZE


const BLOB_SHADOW_PATH: String = "res://assets/textures/blob_shadow.png"
const BLOB_SHADOW_SIZE: int = 64


func _init() -> void:
	var err: Error = bake_atlas(OUTPUT_PATH)
	if err != OK:
		push_error("PS1AtlasBaker failed with error %d" % err)
		quit(1)
		return
	var blob_err: Error = bake_blob_shadow(BLOB_SHADOW_PATH)
	if blob_err != OK:
		push_error("PS1AtlasBaker blob shadow failed with error %d" % blob_err)
		quit(1)
		return
	print("PS1AtlasBaker: wrote %s (%dx%d, 8x8 cells, %dpx border) and %s (%dx%d)" % [OUTPUT_PATH, ATLAS_SIZE, ATLAS_SIZE, PAD, BLOB_SHADOW_PATH, BLOB_SHADOW_SIZE, BLOB_SHADOW_SIZE])
	quit(0)


static func bake_blob_shadow(output_path: String = BLOB_SHADOW_PATH) -> Error:
	var dir_path: String = output_path.get_base_dir()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
		if mk_err != OK:
			return mk_err

	var img := Image.create(BLOB_SHADOW_SIZE, BLOB_SHADOW_SIZE, false, Image.FORMAT_RGBA8)
	var center: float = (float(BLOB_SHADOW_SIZE) - 1.0) * 0.5
	var max_r: float = float(BLOB_SHADOW_SIZE) * 0.5
	var indigo := Color(0.06, 0.08, 0.16, 1.0)
	for y: int in range(BLOB_SHADOW_SIZE):
		for x: int in range(BLOB_SHADOW_SIZE):
			var dx: float = (float(x) - center) / max_r
			var dy: float = (float(y) - center) / max_r
			var dist: float = sqrt(dx * dx + dy * dy)
			var falloff: float = clampf(1.0 - dist, 0.0, 1.0)
			var alpha: float = falloff * falloff * (3.0 - 2.0 * falloff)
			img.set_pixel(x, y, Color(indigo.r, indigo.g, indigo.b, alpha))
	return img.save_png(ProjectSettings.globalize_path(output_path))


static func bake_atlas(output_path: String = OUTPUT_PATH) -> Error:
	var dir_path: String = output_path.get_base_dir()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
		if mk_err != OK:
			return mk_err

	var atlas := Image.create(ATLAS_SIZE, ATLAS_SIZE, false, Image.FORMAT_RGB8)
	# Neutral opaque slate fill for unused cells to prevent extreme ETC2 block deltas.
	atlas.fill(Color.html("#3A3631"))

	_blit_tile(atlas, AtlasCells.GRASS_TOP, _tile_grass_top(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.GRASS_VARIANT, _tile_grass_variant(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.DIRT_TRAIL, _tile_dirt_trail(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.RAMP_STONE, _tile_ramp_stone(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.CLIFF_ROCK, _tile_cliff_rock(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.MOSSY_CLIFF_RIM, _tile_mossy_cliff_rim(), AtlasCells.WRAP_PERIODIC_X_CLAMP_Y)
	_blit_tile(atlas, AtlasCells.PINE_BARK, _tile_pine_bark(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.OAK_BARK, _tile_oak_bark(), AtlasCells.WRAP_PERIODIC)

	_blit_tile(atlas, AtlasCells.PINE_NEEDLES, _tile_pine_needles(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.OAK_LEAVES, _tile_oak_leaves(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.BUSH_FOLIAGE, _tile_bush_foliage(), AtlasCells.WRAP_PERIODIC)
	_blit_tile(atlas, AtlasCells.MOSSY_BOULDER, _tile_mossy_boulder(), AtlasCells.WRAP_CLAMP)
	_blit_tile(atlas, AtlasCells.RUIN_ASHLAR_STONE, _tile_ruin_ashlar(), AtlasCells.WRAP_CLAMP)
	_blit_tile(atlas, AtlasCells.WATCHTOWER_TIMBER, _tile_watchtower_timber(), AtlasCells.WRAP_CLAMP)
	_blit_tile(atlas, AtlasCells.SHRINE_CARVED_STONE, _tile_shrine_carved(), AtlasCells.WRAP_CLAMP)
	_blit_tile(atlas, AtlasCells.TERRACOTTA_POT, _tile_terracotta_pot(), AtlasCells.WRAP_CLAMP)

	_blit_tile(atlas, AtlasCells.RUNE_ACCENT, _tile_rune_accent(), AtlasCells.WRAP_CLAMP)

	return atlas.save_png(ProjectSettings.globalize_path(output_path))


# ==============================================================================
# Padding & Deterministic Noise Helpers
# ==============================================================================

static func _blit_tile(atlas: Image, cell: Vector2i, tile: Image, wrap_mode: int) -> void:
	var ox: int = cell.x * CELL_STRIDE
	var oy: int = cell.y * CELL_STRIDE
	for dy: int in range(CELL_STRIDE):
		var raw_y: int = dy - PAD
		var sy: int
		if wrap_mode == AtlasCells.WRAP_PERIODIC:
			sy = posmod(raw_y, T)
		else:
			sy = clampi(raw_y, 0, T - 1)
		for dx: int in range(CELL_STRIDE):
			var raw_x: int = dx - PAD
			var sx: int
			if wrap_mode == AtlasCells.WRAP_CLAMP:
				sx = clampi(raw_x, 0, T - 1)
			else:
				sx = posmod(raw_x, T)
			atlas.set_pixel(ox + dx, oy + dy, tile.get_pixel(sx, sy))


static func _hash2(x: int, y: int, seed_val: int) -> int:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return (n ^ (n >> 16)) & 0x7FFFFFFF


static func _hashf(x: int, y: int, seed_val: int) -> float:
	return float(_hash2(x, y, seed_val) & 0xFFFF) / 65535.0


static func _grid_to_image(grid: PackedInt32Array, palette: Array[Color], jitter_amp: float, seed_val: int) -> Image:
	var img := Image.create(T, T, false, Image.FORMAT_RGB8)
	for py: int in range(T):
		for px: int in range(T):
			var c: Color = palette[clampi(grid[py * T + px], 0, palette.size() - 1)]
			var j: float = 1.0 + (_hashf(px, py, seed_val) - 0.5) * jitter_amp
			img.set_pixel(px, py, Color(
				clampf(c.r * j, 0.0, 1.0),
				clampf(c.g * j, 0.0, 1.0),
				clampf(c.b * j, 0.0, 1.0)
			))
	return img


static func _stamp_blob(
	grid: PackedInt32Array,
	cx: int, cy: int,
	rx: int, ry: int,
	color_idx: int,
	seed_val: int,
	wrap_x: bool = true,
	wrap_y: bool = true
) -> void:
	for dy: int in range(-ry, ry + 1):
		var wy: int = posmod(cy + dy, T) if wrap_y else (cy + dy)
		if wy < 0 or wy >= T:
			continue
		var ny: float = float(dy) / maxf(float(ry), 1.0)
		for dx: int in range(-rx, rx + 1):
			var wx: int = posmod(cx + dx, T) if wrap_x else (cx + dx)
			if wx < 0 or wx >= T:
				continue
			var nx: float = float(dx) / maxf(float(rx), 1.0)
			var wobble: float = (_hashf(wx, wy, seed_val) - 0.5) * 0.42
			if nx * nx + ny * ny + wobble <= 1.0:
				grid[wy * T + wx] = color_idx


static func _new_grid(fill_idx: int = 0) -> PackedInt32Array:
	var g := PackedInt32Array()
	g.resize(T * T)
	g.fill(fill_idx)
	return g


# ==============================================================================
# Row 0 — Core Terrain, Cliffs & Bark (64x64)
# ==============================================================================

static func _tile_grass_top() -> Image:
	# Calm olive-sage meadow (low-frequency dappled clusters to prevent moire strobing).
	var pal: Array[Color] = [
		Color.html("#6A8849"), # 0: olive-sage base
		Color.html("#739151"), # 1: sunlit sage
		Color.html("#617D42"), # 2: shaded olive
		Color.html("#7C9A59"), # 3: warm highlight
		Color.html("#58733B"), # 4: deep turf tuft
	]
	var g := _new_grid(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150101
	for i: int in range(22):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(6, 12), rng.randi_range(5, 11), 2, 100 + i)
	for i: int in range(22):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(5, 10), rng.randi_range(5, 9), 1, 200 + i)
	for i: int in range(12):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 7), rng.randi_range(4, 7), 3, 300 + i)
	# Chunky 2px turf strokes instead of harsh 1px salt-and-pepper noise.
	for i: int in range(28):
		var x: int = rng.randi_range(0, T - 1)
		var y: int = rng.randi_range(0, T - 1)
		var ci: int = 4 if (i % 3 == 0) else 3
		g[y * T + x] = ci
		g[posmod(y + 1, T) * T + x] = ci if (i % 2 == 0) else 1
	return _grid_to_image(g, pal, 0.05, 1009)


static func _tile_grass_variant() -> Image:
	# Slightly warmer clover & wildflower-flecked meadow variant.
	var pal: Array[Color] = [
		Color.html("#6E8C4B"), # 0: warm olive base
		Color.html("#789655"), # 1: bright sage
		Color.html("#637F42"), # 2: shaded clover patch
		Color.html("#83A05E"), # 3: sunlit patch
		Color.html("#59733A"), # 4: dark moss tuft
		Color.html("#CFC582"), # 5: muted buttercup fleck
		Color.html("#E3DAC0"), # 6: muted daisy fleck
	]
	var g := _new_grid(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150102
	for i: int in range(20):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(6, 12), rng.randi_range(6, 10), 2, 400 + i)
	for i: int in range(20):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(5, 10), rng.randi_range(5, 9), 1, 500 + i)
	for i: int in range(14):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 7), rng.randi_range(4, 7), 3, 600 + i)
	for i: int in range(16):
		var fx: int = rng.randi_range(0, T - 1)
		var fy: int = rng.randi_range(0, T - 1)
		g[fy * T + fx] = 4
		g[posmod(fy - 1, T) * T + fx] = 5 if (i % 3 != 0) else 6
	return _grid_to_image(g, pal, 0.05, 1013)


static func _tile_dirt_trail() -> Image:
	# Packed warm forest trail with embedded smooth pebbles.
	var pal: Array[Color] = [
		Color.html("#8B6745"), # 0: packed dirt base
		Color.html("#9C7752"), # 1: dry dusty highlight
		Color.html("#775536"), # 2: damp soil patch
		Color.html("#62442A"), # 3: deep soil crease
		Color.html("#85796B"), # 4: pebble midtone
		Color.html("#9B9082"), # 5: pebble highlight
	]
	var g := _new_grid(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150103
	for i: int in range(24):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(5, 11), rng.randi_range(4, 9), 2, 700 + i)
	for i: int in range(18):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 9), rng.randi_range(4, 8), 1, 800 + i)
	for i: int in range(10):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(3, 6), rng.randi_range(2, 4), 3, 900 + i)
	for i: int in range(12):
		var px: int = rng.randi_range(0, T - 1)
		var py: int = rng.randi_range(0, T - 1)
		_stamp_blob(g, px, py, 2, 2, 4, 950 + i)
		g[posmod(py - 1, T) * T + px] = 5
	return _grid_to_image(g, pal, 0.06, 1021)


static func _tile_ramp_stone() -> Image:
	# Chunky worn flagstone/cobblestone paving for ramps.
	# Broad, low-contrast stones prevent moire strobing during high-speed slides.
	var pal: Array[Color] = [
		Color.html("#8D8576"), # 0: warm sandstone base
		Color.html("#9E9585"), # 1: sunlit worn top
		Color.html("#797163"), # 2: shaded slab
		Color.html("#615A4D"), # 3: soft mortar groove
		Color.html("#5C7843"), # 4: moss tucked in joint
		Color.html("#A8A090"), # 5: bevel edge highlight
	]
	var g := _new_grid(3)
	var row_h: int = 16 # 4 clean courses per 64px tile (1m tall courses at 16 PPM)
	var offsets: Array[int] = [0, 16, 8, 24]
	var slab_widths: Array = [
		[22, 20, 22],
		[20, 24, 20],
		[24, 18, 22],
		[22, 22, 20],
	]
	for r: int in range(4):
		var y0: int = r * row_h
		var widths: Array = slab_widths[r]
		var cx: int = offsets[r]
		for si: int in range(widths.size()):
			var w: int = int(widths[si])
			var base_ci: int = 0 if ((r + si) % 3 == 0) else (1 if ((r + si) % 3 == 1) else 2)
			for dy: int in range(2, row_h - 1):
				var wy: int = posmod(y0 + dy, T)
				for dx: int in range(2, w - 1):
					var wx: int = posmod(cx + dx, T)
					var ci: int = base_ci
					if dy == 2:
						ci = 5 if _hashf(wx, wy, 1100 + r) > 0.35 else 1
					elif dy == row_h - 2 or dx == w - 2:
						ci = 2
					elif _hashf(wx, wy, 1150 + r) > 0.80:
						ci = 1 if base_ci != 1 else 0
					g[wy * T + wx] = ci
			# Soft rounded corner chamfers for chunky hand-laid feel
			g[posmod(y0 + 2, T) * T + posmod(cx + 2, T)] = 3
			g[posmod(y0 + 2, T) * T + posmod(cx + w - 2, T)] = 3
			g[posmod(y0 + row_h - 2, T) * T + posmod(cx + 2, T)] = 3
			g[posmod(y0 + row_h - 2, T) * T + posmod(cx + w - 2, T)] = 3
			cx += w

	# Subtle moss tufts tucked into mortar joints
	var rng := RandomNumberGenerator.new()
	rng.seed = 150104
	for i: int in range(18):
		var r: int = rng.randi_range(0, 3)
		var mx: int = rng.randi_range(0, T - 1)
		var my: int = posmod(r * row_h + rng.randi_range(0, 1), T)
		g[my * T + mx] = 4
		if rng.randf() > 0.45:
			g[my * T + posmod(mx + 1, T)] = 4
	return _grid_to_image(g, pal, 0.05, 1031)


static func _paint_cliff_strata(g: PackedInt32Array, seed_base: int) -> void:
	# Shared seamless wavy sedimentary earth strata + embedded stones for cliff rock & mossy rim.
	for py: int in range(T):
		for px: int in range(T):
			var u: float = float(px) * TAU / float(T)
			var warp: float = (
				sin(u * 2.0 + 0.4) * 3.0
				+ cos(u * 3.0 - 1.1) * 1.8
				+ sin(u * 5.0 + 2.3) * 0.8
			)
			var wy: float = fposmod(float(py) + warp, float(T))
			var band: float = sin(wy * TAU / 16.0) + 0.42 * cos(wy * TAU / 8.0 + sin(u * 2.0) * 0.7)
			var noise: float = (_hashf(px, py, seed_base) - 0.5) * 0.30
			var s: float = band + noise
			if s > 0.72:
				g[py * T + px] = 1
			elif s > -0.25:
				g[py * T + px] = 0
			elif s > -0.92:
				g[py * T + px] = 2
			else:
				g[py * T + px] = 3

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base + 17
	for i: int in range(20):
		var ci: int = 2 if (i % 3 != 0) else 1
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 8), rng.randi_range(2, 4), ci, seed_base + 100 + i)

	# Wavy dark soil crevices
	for i: int in range(10):
		var sx: int = rng.randi_range(0, T - 1)
		var cur_y: int = rng.randi_range(0, T - 1)
		var seg_len: int = rng.randi_range(6, 14)
		for step: int in range(seg_len):
			var wx: int = posmod(sx + step, T)
			var wy: int = posmod(cur_y, T)
			g[wy * T + wx] = 3 if (step % 3 == 0) else 4
			var drift: float = _hashf(step, i, seed_base + 220)
			if drift < 0.22:
				cur_y -= 1
			elif drift > 0.78:
				cur_y += 1

	# Embedded chunky boulders with highlight top & shadow underside
	for i: int in range(14):
		var cx: int = rng.randi_range(0, T - 1)
		var cy: int = rng.randi_range(0, T - 1)
		var rx: int = rng.randi_range(3, 5)
		var ry: int = rng.randi_range(2, 4)
		_stamp_blob(g, cx, posmod(cy + 1, T), rx, ry, 4, seed_base + 300 + i)
		_stamp_blob(g, cx, cy, rx, ry, 5, seed_base + 350 + i)
		for dx: int in range(-rx + 1, rx):
			var hx: int = posmod(cx + dx, T)
			var hy: int = posmod(cy - ry + 1, T)
			if g[hy * T + hx] == 5:
				g[hy * T + hx] = 6


static func _tile_cliff_rock() -> Image:
	var pal: Array[Color] = [
		Color.html("#7D5638"), # 0: warm canyon dirt
		Color.html("#926846"), # 1: ochre band
		Color.html("#66442B"), # 2: shaded earth
		Color.html("#4D321E"), # 3: soil seam
		Color.html("#3A2416"), # 4: deep crevice
		Color.html("#6F6459"), # 5: embedded stone
		Color.html("#85796C"), # 6: stone highlight
		Color.html("#4C753A"), # 7: moss fleck
	]
	var g := _new_grid(0)
	_paint_cliff_strata(g, 150105)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150999
	for i: int in range(8):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 3), 1, 7, 151000 + i)
	return _grid_to_image(g, pal, 0.08, 1039)


static func _tile_mossy_cliff_rim() -> Image:
	# Top 4m cliff band: seamless rock continuation below, periodic overhanging olive-sage grass rim at top.
	var pal: Array[Color] = [
		Color.html("#7D5638"), # 0: warm canyon dirt
		Color.html("#926846"), # 1: ochre band
		Color.html("#66442B"), # 2: shaded earth
		Color.html("#4D321E"), # 3: soil seam
		Color.html("#3A2416"), # 4: deep crevice
		Color.html("#6F6459"), # 5: embedded stone
		Color.html("#85796C"), # 6: stone highlight
		Color.html("#6A8849"), # 7: matching grass top olive-sage
		Color.html("#59743D"), # 8: shaded overhang turf
		Color.html("#445B2E"), # 9: grass lip rim shadow
		Color.html("#789655"), # 10: sunlit turf edge
	]
	var g := _new_grid(0)
	_paint_cliff_strata(g, 150105) # Identical strata seed aligns seamlessly with CLIFF_ROCK below!

	for px: int in range(T):
		var u: float = float(px) * TAU / float(T)
		var wave: float = (
			sin(u * 2.0) * 3.5
			+ sin(u * 4.0 + 1.1) * 2.2
			+ cos(u * 3.0 - 0.5) * 2.5
		)
		var tooth: float = (_hashf(px >> 1, 7, 150200) - 0.5) * 6.0
		var drip: int = clampi(int(round(16.0 + wave + tooth)), 9, 26)
		# Drop shadow on cliff rock just beneath the grass overhang.
		for sy: int in range(drip, mini(drip + 4, T)):
			g[sy * T + px] = 4 if sy < drip + 2 else 3
		for py: int in range(drip):
			if py >= drip - 2:
				g[py * T + px] = 9
			elif py >= drip - 5:
				g[py * T + px] = 8
			elif py < 5:
				g[py * T + px] = 7 if _hashf(px, py, 150211) > 0.35 else 10
			else:
				var r: float = _hashf(px, py, 150221)
				g[py * T + px] = 10 if r > 0.78 else (7 if r > 0.30 else 8)
	return _grid_to_image(g, pal, 0.06, 1049)


static func _tile_pine_bark() -> Image:
	var pal: Array[Color] = [
		Color.html("#5B3E2B"), # 0: warm pine bark base
		Color.html("#6E4D36"), # 1: raised ridge
		Color.html("#483021"), # 2: shaded bark
		Color.html("#352217"), # 3: deep vertical furrow
		Color.html("#7D5A40"), # 4: sunlit flake
	]
	var g := _new_grid(0)
	for px: int in range(T):
		var col_ridge: float = sin(float(px) * TAU / 8.0) + 0.45 * cos(float(px) * TAU / 16.0 + 0.8)
		for py: int in range(T):
			var v: float = float(py) * TAU / float(T)
			var warp: float = sin(v * 2.0 + float(px) * 0.4) * 0.45
			var s: float = col_ridge + warp + (_hashf(px, py >> 1, 150301) - 0.5) * 0.5
			if s < -0.65:
				g[py * T + px] = 3
			elif s < -0.15:
				g[py * T + px] = 2
			elif s < 0.55:
				g[py * T + px] = 0
			elif s < 1.05:
				g[py * T + px] = 1
			else:
				g[py * T + px] = 4
	return _grid_to_image(g, pal, 0.07, 1051)


static func _tile_oak_bark() -> Image:
	var pal: Array[Color] = [
		Color.html("#655342"), # 0: grey-brown oak base
		Color.html("#786552"), # 1: weathered ridge
		Color.html("#514133"), # 2: shaded furrow
		Color.html("#3B2F25"), # 3: deep fissure
		Color.html("#6E845E"), # 4: lichen fleck
	]
	var g := _new_grid(0)
	for px: int in range(T):
		for py: int in range(T):
			var u: float = float(px) * TAU / float(T)
			var v: float = float(py) * TAU / float(T)
			var furrow: float = sin(u * 5.0 + sin(v * 2.0) * 1.1) + 0.5 * cos(u * 9.0 + v * 1.0)
			var n: float = (_hashf(px >> 1, py >> 2, 150401) - 0.5) * 0.55
			var s: float = furrow + n
			if s < -0.75:
				g[py * T + px] = 3
			elif s < -0.10:
				g[py * T + px] = 2
			elif s < 0.60:
				g[py * T + px] = 0
			else:
				g[py * T + px] = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 150402
	for i: int in range(9):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 3), rng.randi_range(2, 4), 4, 150420 + i)
	return _grid_to_image(g, pal, 0.06, 1061)


# ==============================================================================
# Row 1 — Foliage & Environmental Props (64x64)
# ==============================================================================

static func _tile_pine_needles() -> Image:
	var pal: Array[Color] = [
		Color.html("#2D5232"), # 0: evergreen midtone
		Color.html("#3A653E"), # 1: sunlit needle cluster
		Color.html("#224026"), # 2: shaded pine bough
		Color.html("#48774A"), # 3: bright tip
		Color.html("#19301C"), # 4: deep interior shadow
	]
	var g := _new_grid(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150501
	for i: int in range(42):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 7), rng.randi_range(3, 6), 2, 150510 + i)
	for i: int in range(38):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(3, 6), rng.randi_range(3, 5), 0, 150560 + i)
	for i: int in range(30):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 5), rng.randi_range(2, 4), 1, 150610 + i)
	for i: int in range(18):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 3), rng.randi_range(1, 2), 3, 150660 + i)
	return _grid_to_image(g, pal, 0.06, 1069)


static func _tile_oak_leaves() -> Image:
	var pal: Array[Color] = [
		Color.html("#4D7838"), # 0: mid green canopy
		Color.html("#5F8E44"), # 1: warm sunlit leaf cluster
		Color.html("#3C602B"), # 2: shaded underside
		Color.html("#72A253"), # 3: bright crown highlight
		Color.html("#2C4820"), # 4: deep gap shadow
	]
	var g := _new_grid(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150701
	for i: int in range(36):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(5, 8), rng.randi_range(4, 7), 2, 150710 + i)
	for i: int in range(34):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 7), rng.randi_range(4, 6), 0, 150760 + i)
	for i: int in range(28):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(3, 6), rng.randi_range(3, 5), 1, 150810 + i)
	for i: int in range(18):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 4), rng.randi_range(2, 3), 3, 150860 + i)
	return _grid_to_image(g, pal, 0.06, 1087)


static func _tile_bush_foliage() -> Image:
	var pal: Array[Color] = [
		Color.html("#3F6B32"), # 0: shrub leaf base
		Color.html("#50803E"), # 1: sunlit leaf
		Color.html("#2E5024"), # 2: dark leaf
		Color.html("#64954D"), # 3: highlight leaf
		Color.html("#223B1B"), # 4: deep crevice
		Color.html("#A84B47"), # 5: muted wild berry
	]
	var g := _new_grid(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 150901
	for i: int in range(34):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(4, 7), rng.randi_range(4, 7), 2, 150910 + i)
	for i: int in range(30):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(3, 6), rng.randi_range(3, 6), 0, 150960 + i)
	for i: int in range(22):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 5), rng.randi_range(2, 4), 1, 151010 + i)
	for i: int in range(14):
		_stamp_blob(g, rng.randi_range(0, T - 1), rng.randi_range(0, T - 1), rng.randi_range(2, 3), rng.randi_range(2, 3), 3, 151060 + i)
	for _i: int in range(10):
		var bx: int = rng.randi_range(0, T - 1)
		var by: int = rng.randi_range(0, T - 1)
		g[by * T + bx] = 5
		g[by * T + posmod(bx + 1, T)] = 5
	return _grid_to_image(g, pal, 0.06, 1091)


static func _tile_mossy_boulder() -> Image:
	var pal: Array[Color] = [
		Color.html("#70736E"), # 0: granite base
		Color.html("#858982"), # 1: chisel facet light
		Color.html("#585B56"), # 2: shaded facet
		Color.html("#414440"), # 3: crack / base shadow
		Color.html("#5A7E41"), # 4: moss cap mid
		Color.html("#6D944F"), # 5: moss highlight
	]
	var g := _new_grid(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 151101
	for i: int in range(20):
		_stamp_blob(g, rng.randi_range(4, T - 5), rng.randi_range(8, T - 5), rng.randi_range(5, 11), rng.randi_range(4, 9), 2 if (i % 2 == 0) else 1, 151110 + i, false, false)
	# Subtle bevel cracks
	for i: int in range(6):
		var sx: int = rng.randi_range(6, T - 10)
		var sy: int = rng.randi_range(18, T - 14)
		for step: int in range(rng.randi_range(8, 18)):
			var wx: int = clampi(sx + step, 0, T - 1)
			var wy: int = clampi(sy + int(sin(float(step) * 0.6) * 2.0), 0, T - 1)
			g[wy * T + wx] = 3
	# Mossy top cap (clamped non-tiling prop tile)
	for px: int in range(T):
		var drip: int = clampi(int(round(12.0 + sin(float(px) * 0.25) * 4.0 + (_hashf(px >> 1, 3, 151180) - 0.5) * 5.0)), 6, 22)
		for py: int in range(drip):
			g[py * T + px] = 5 if py < drip - 5 and _hashf(px, py, 151190) > 0.4 else 4
	# Darkened bottom rim grounding
	for py: int in range(T - 6, T):
		for px: int in range(T):
			if py >= T - 3 or _hashf(px, py, 151195) > 0.45:
				g[py * T + px] = 3
	return _grid_to_image(g, pal, 0.07, 1093)


static func _tile_ruin_ashlar() -> Image:
	var pal: Array[Color] = [
		Color.html("#8D8A81"), # 0: dressed stone base
		Color.html("#A29F95"), # 1: warm top highlight
		Color.html("#747169"), # 2: shaded face
		Color.html("#55524C"), # 3: carved mortar seam
		Color.html("#587640"), # 4: moss in seam
		Color.html("#B0ADA2"), # 5: bevel lip
	]
	var g := _new_grid(3)
	var row_h: int = 16
	for r: int in range(4):
		var y0: int = r * row_h
		var offset: int = 0 if (r % 2 == 0) else 16
		for bi: int in range(3):
			var x0: int = offset + bi * 32 - 32
			for dy: int in range(1, row_h - 1):
				var wy: int = y0 + dy
				for dx: int in range(1, 31):
					var wx: int = x0 + dx
					if wx < 0 or wx >= T:
						continue
					var ci: int = 0 if ((r + bi) % 2 == 0) else 2
					if dy == 1 or dx == 1:
						ci = 5
					elif dy == row_h - 2 or dx == 30:
						ci = 2
					elif _hashf(wx, wy, 151200 + r) > 0.85:
						ci = 1
					g[wy * T + wx] = ci
	# Moss creep along lower joints and cracks
	var rng := RandomNumberGenerator.new()
	rng.seed = 151205
	for i: int in range(16):
		var mx: int = rng.randi_range(2, T - 4)
		var my: int = clampi(rng.randi_range(1, 3) * row_h, 0, T - 1)
		_stamp_blob(g, mx, my, rng.randi_range(2, 4), 1, 4, 151220 + i, false, false)
	return _grid_to_image(g, pal, 0.05, 1097)


static func _tile_watchtower_timber() -> Image:
	var pal: Array[Color] = [
		Color.html("#7D5434"), # 0: timber plank mid
		Color.html("#916542"), # 1: lit grain
		Color.html("#664328"), # 2: shaded grain
		Color.html("#4A2F1B"), # 3: plank seam / knot
		Color.html("#3A3D42"), # 4: iron nail head
	]
	var g := _new_grid(3)
	var plank_h: int = 16
	for p: int in range(4):
		var y0: int = p * plank_h
		for dy: int in range(1, plank_h - 1):
			var wy: int = y0 + dy
			for px: int in range(T):
				var wave: float = sin(float(px) * 0.14 + float(p) * 1.9 + float(dy) * 0.45)
				var ci: int = 0
				if dy == 1:
					ci = 1
				elif dy == plank_h - 2:
					ci = 2
				elif wave > 0.65:
					ci = 1
				elif wave < -0.60:
					ci = 2
				g[wy * T + px] = ci
		# Vertical plank end joint + iron nails
		var jx: int = 14 if (p % 2 == 0) else 44
		for dy: int in range(1, plank_h - 1):
			g[(y0 + dy) * T + jx] = 3
		for nx: int in [jx - 3, jx + 3]:
			for ny: int in [y0 + 3, y0 + plank_h - 4]:
				if nx >= 0 and nx < T:
					g[ny * T + nx] = 4
	return _grid_to_image(g, pal, 0.06, 1103)


static func _tile_shrine_carved() -> Image:
	var pal: Array[Color] = [
		Color.html("#7E8488"), # 0: carved altar slate
		Color.html("#969CA0"), # 1: raised bevel
		Color.html("#64696D"), # 2: recessed face
		Color.html("#474C50"), # 3: deep carved groove
		Color.html("#A6BDC7"), # 4: subtle inlaid trim
	]
	var g := _new_grid(0)
	for py: int in range(T):
		for px: int in range(T):
			var edge: int = mini(mini(px, T - 1 - px), mini(py, T - 1 - py))
			if edge == 0 or edge == 1:
				g[py * T + px] = 3
			elif edge < 5:
				g[py * T + px] = 1
			elif edge == 5 or edge == 6:
				g[py * T + px] = 3
			elif edge == 7 or edge == 8:
				g[py * T + px] = 4
			elif edge < 12:
				g[py * T + px] = 2
			else:
				g[py * T + px] = 0 if _hashf(px >> 1, py >> 1, 151301) > 0.3 else 2
	# Centered geometric diamond sigil
	var c: int = 31
	for py: int in range(16, 48):
		for px: int in range(16, 48):
			var man: int = absi(px - c) + absi(py - c)
			if man == 12 or man == 13:
				g[py * T + px] = 3
			elif man == 10 or man == 11:
				g[py * T + px] = 4
			elif man <= 4:
				g[py * T + px] = 1
	return _grid_to_image(g, pal, 0.05, 1109)


static func _tile_terracotta_pot() -> Image:
	var pal: Array[Color] = [
		Color.html("#B4633E"), # 0: baked clay mid
		Color.html("#C8774F"), # 1: warm sunlit clay
		Color.html("#964D2E"), # 2: shaded clay
		Color.html("#723820"), # 3: deep rim shadow
		Color.html("#D9A36C"), # 4: painted ochre band
	]
	var g := _new_grid(0)
	for py: int in range(T):
		for px: int in range(T):
			var ci: int = 0
			if py < 6:
				ci = 1 if py < 3 else 3
			elif py >= 16 and py <= 22:
				ci = 4 if ((px >> 2) + (py >> 1)) % 2 == 0 else 3
			elif py >= 23 and py <= 25:
				ci = 3
			elif py >= 48 and py <= 52:
				ci = 4
			elif py >= 56:
				ci = 2 if py < 60 else 3
			else:
				var stripe: float = sin(float(py) * 0.45) + (_hashf(px, py, 151401) - 0.5) * 0.5
				ci = 1 if stripe > 0.55 else (2 if stripe < -0.55 else 0)
			g[py * T + px] = ci
	return _grid_to_image(g, pal, 0.05, 1117)


static func _tile_rune_accent() -> Image:
	# Clamped cyan-teal glowing rune accent tile for shrine/prop inlays.
	var pal: Array[Color] = [
		Color.html("#2C3740"), # 0: dark slate backing
		Color.html("#3A4952"), # 1: slate bevel
		Color.html("#288A9C"), # 2: outer glow halo
		Color.html("#4CD4E0"), # 3: rune mid glow
		Color.html("#94F5FA"), # 4: bright rune core
	]
	var g := _new_grid(0)
	for py: int in range(T):
		for px: int in range(T):
			var edge: int = mini(mini(px, T - 1 - px), mini(py, T - 1 - py))
			if edge < 4:
				g[py * T + px] = 1
	# Crisp vertical diamond + crossbars glyph
	for py: int in range(10, 54):
		var dy: int = absi(py - 31)
		for px: int in range(14, 50):
			var dx: int = absi(px - 31)
			var on_diamond: bool = absi(dx + dy - 16) <= 1
			var on_spine: bool = dx <= 1 and dy <= 20
			var on_bar: bool = absi(py - 31) <= 1 and dx <= 12
			var near_glyph: bool = absi(dx + dy - 16) <= 3 or (dx <= 3 and dy <= 22) or (absi(py - 31) <= 3 and dx <= 14)
			if on_spine or (on_diamond and absi(dx + dy - 16) == 0):
				g[py * T + px] = 4
			elif on_diamond or on_bar:
				g[py * T + px] = 3
			elif near_glyph:
				g[py * T + px] = 2
	return _grid_to_image(g, pal, 0.03, 1123)
