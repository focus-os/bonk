class_name MinimapBaker
extends RefCounted

const TIER_COLORS: Array[Color] = [
	Color8(40, 58, 42),
	Color8(62, 92, 58),
	Color8(90, 128, 76),
	Color8(126, 162, 98),
	Color8(168, 194, 130),
]
const CLIFF_COL: Color = Color8(16, 24, 18)
const RAMP_ARROW_COL: Color = Color8(224, 204, 136)
const ATLAS_SIZE: int = 64

# 64x64 UI icon atlas regions (nearest-filtered, 1 draw call for all minimap + edge icons).
const RECT_AURA := Rect2(0.0, 0.0, 32.0, 32.0)
const RECT_SHRINE_ACTIVE := Rect2(32.0, 0.0, 16.0, 16.0)
const RECT_SHRINE_DONE := Rect2(48.0, 0.0, 16.0, 16.0)
const RECT_CHEST := Rect2(32.0, 16.0, 16.0, 16.0)
const RECT_PORTAL := Rect2(48.0, 16.0, 16.0, 16.0)
const RECT_CHEVRON_UP := Rect2(0.0, 32.0, 16.0, 16.0)
const RECT_CHEVRON_DOWN := Rect2(16.0, 32.0, 16.0, 16.0)
const RECT_PLAYER_CONE := Rect2(32.0, 32.0, 16.0, 16.0)
const RECT_EDGE_ARROW := Rect2(48.0, 32.0, 16.0, 16.0)

static var _cached_icon_atlas: ImageTexture = null


static func bake_forest_texture(tex_size: int = 256) -> ImageTexture:
	TerrainMath.ensure_initialized()
	var img: Image = Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var grid_n: int = TerrainMath.GRID_SIZE
	var inv_size: float = 1.0 / float(tex_size)

	for py: int in range(tex_size):
		var gz_f: float = (float(py) + 0.5) * inv_size * float(grid_n)
		var gz: int = clampi(int(floor(gz_f)), 0, grid_n - 1)
		var lz: float = gz_f - float(gz)
		for px: int in range(tex_size):
			var gx_f: float = (float(px) + 0.5) * inv_size * float(grid_n)
			var gx: int = clampi(int(floor(gx_f)), 0, grid_n - 1)
			var lx: float = gx_f - float(gx)

			var tier: int = clampi(TerrainMath.get_tier(gx, gz), 0, TIER_COLORS.size() - 1)
			var ramp_dir: int = TerrainMath.get_ramp_dir(gx, gz)
			var col: Color = TIER_COLORS[tier]

			# Slight uphill ramp gradient tint for instant slope legibility.
			if ramp_dir != TerrainMath.RAMP_FLAT:
				var slope_t: float = 0.5
				if ramp_dir == TerrainMath.RAMP_N:
					slope_t = 1.0 - lz
				elif ramp_dir == TerrainMath.RAMP_S:
					slope_t = lz
				elif ramp_dir == TerrainMath.RAMP_E:
					slope_t = lx
				elif ramp_dir == TerrainMath.RAMP_W:
					slope_t = 1.0 - lx
				var hi_tier: int = clampi(tier + 1, 0, TIER_COLORS.size() - 1)
				col = TIER_COLORS[tier].lerp(TIER_COLORS[hi_tier], slope_t * 0.82)

			img.set_pixel(px, py, col)

	# 1-px per side CLIFF_COL dark rims (forms 2-px cliff outlines across tier changes).
	for gz: int in range(grid_n):
		var y0: int = clampi(int(round(float(gz) * float(tex_size) / float(grid_n))), 0, tex_size - 1)
		var y1: int = clampi(int(round(float(gz + 1) * float(tex_size) / float(grid_n))) - 1, 0, tex_size - 1)
		for gx: int in range(grid_n):
			var x0: int = clampi(int(round(float(gx) * float(tex_size) / float(grid_n))), 0, tex_size - 1)
			var x1: int = clampi(int(round(float(gx + 1) * float(tex_size) / float(grid_n))) - 1, 0, tex_size - 1)
			var my_t: int = TerrainMath.get_tier(gx, gz)
			var my_r: int = TerrainMath.get_ramp_dir(gx, gz)

			if gz > 0 and _is_cliff_edge(my_t, my_r, TerrainMath.get_tier(gx, gz - 1), TerrainMath.get_ramp_dir(gx, gz - 1), TerrainMath.RAMP_N):
				for x: int in range(x0, x1 + 1):
					img.set_pixel(x, y0, CLIFF_COL)
			if gz < grid_n - 1 and _is_cliff_edge(my_t, my_r, TerrainMath.get_tier(gx, gz + 1), TerrainMath.get_ramp_dir(gx, gz + 1), TerrainMath.RAMP_S):
				for x: int in range(x0, x1 + 1):
					img.set_pixel(x, y1, CLIFF_COL)
			if gx > 0 and _is_cliff_edge(my_t, my_r, TerrainMath.get_tier(gx - 1, gz), TerrainMath.get_ramp_dir(gx - 1, gz), TerrainMath.RAMP_W):
				for y: int in range(y0, y1 + 1):
					img.set_pixel(x0, y, CLIFF_COL)
			if gx < grid_n - 1 and _is_cliff_edge(my_t, my_r, TerrainMath.get_tier(gx + 1, gz), TerrainMath.get_ramp_dir(gx + 1, gz), TerrainMath.RAMP_E):
				for y: int in range(y0, y1 + 1):
					img.set_pixel(x1, y, CLIFF_COL)

			# Outer world boundary dark rim.
			if gz == 0:
				for x: int in range(x0, x1 + 1):
					img.set_pixel(x, y0, CLIFF_COL)
			if gz == grid_n - 1:
				for x: int in range(x0, x1 + 1):
					img.set_pixel(x, y1, CLIFF_COL)
			if gx == 0:
				for y: int in range(y0, y1 + 1):
					img.set_pixel(x0, y, CLIFF_COL)
			if gx == grid_n - 1:
				for y: int in range(y0, y1 + 1):
					img.set_pixel(x1, y, CLIFF_COL)

			if my_r != TerrainMath.RAMP_FLAT:
				_draw_ramp_chevron(img, x0, y0, x1, y1, my_r)

	return ImageTexture.create_from_image(img)


static func _is_cliff_edge(my_t: int, my_r: int, nb_t: int, nb_r: int, edge_dir: int) -> bool:
	if my_t == nb_t and my_r == TerrainMath.RAMP_FLAT and nb_r == TerrainMath.RAMP_FLAT:
		return false
	# Suppress rim on the connected low/high mouth of a ramp ascending along edge_dir.
	if my_r == edge_dir and nb_t == my_t + 1:
		return false
	if my_r == _opp_dir(edge_dir) and nb_t == my_t:
		return false
	if nb_r == _opp_dir(edge_dir) and my_t == nb_t + 1:
		return false
	if nb_r == edge_dir and my_t == nb_t:
		return false
	if my_r != TerrainMath.RAMP_FLAT and my_r == nb_r and my_t == nb_t:
		return false
	return true


static func _opp_dir(dir: int) -> int:
	if dir == TerrainMath.RAMP_N:
		return TerrainMath.RAMP_S
	if dir == TerrainMath.RAMP_S:
		return TerrainMath.RAMP_N
	if dir == TerrainMath.RAMP_E:
		return TerrainMath.RAMP_W
	if dir == TerrainMath.RAMP_W:
		return TerrainMath.RAMP_E
	return TerrainMath.RAMP_FLAT


static func _draw_ramp_chevron(img: Image, x0: int, y0: int, x1: int, y1: int, ramp_dir: int) -> void:
	var cx: int = (x0 + x1) >> 1
	var cy: int = (y0 + y1) >> 1
	var span: int = clampi(mini(x1 - x0, y1 - y0) / 3, 2, 5)
	for i: int in range(-span, span + 1):
		var back: int = absi(i)
		var px: int = cx
		var py: int = cy
		if ramp_dir == TerrainMath.RAMP_N:
			px = cx + i
			py = cy - (span >> 1) + back
		elif ramp_dir == TerrainMath.RAMP_S:
			px = cx + i
			py = cy + (span >> 1) - back
		elif ramp_dir == TerrainMath.RAMP_E:
			px = cx + (span >> 1) - back
			py = cy + i
		elif ramp_dir == TerrainMath.RAMP_W:
			px = cx - (span >> 1) + back
			py = cy + i
		_stamp_2px(img, px, py, RAMP_ARROW_COL, x0, y0, x1, y1)


static func _stamp_2px(img: Image, px: int, py: int, col: Color, x0: int, y0: int, x1: int, y1: int) -> void:
	if px >= x0 and px <= x1 and py >= y0 and py <= y1:
		img.set_pixel(px, py, col)
	if px + 1 >= x0 and px + 1 <= x1 and py >= y0 and py <= y1:
		img.set_pixel(px + 1, py, col)


static func bake_icon_atlas() -> ImageTexture:
	if _cached_icon_atlas != null:
		return _cached_icon_atlas
	var img: Image = Image.create(ATLAS_SIZE, ATLAS_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# 1. Kill Aura ring (0,0 32x32)
	for y: int in range(32):
		for x: int in range(32):
			var dx: float = (float(x) + 0.5) - 16.0
			var dy: float = (float(y) + 0.5) - 16.0
			var d: float = sqrt(dx * dx + dy * dy)
			if d >= 13.0 and d <= 15.2:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.92))
			elif d >= 12.0 and d < 13.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.30))

	var outline := Color(0.05, 0.07, 0.06, 0.96)
	var white := Color(1.0, 1.0, 1.0, 1.0)

	# 2. Active Shrine diamond (32,0 16x16)
	for y: int in range(16):
		for x: int in range(16):
			var manh: int = absi(x - 7) + absi(y - 7)
			if manh <= 4:
				img.set_pixel(32 + x, y, white)
			elif manh == 5 or manh == 6:
				img.set_pixel(32 + x, y, outline)

	# 3. Completed Shrine dot (48,0 16x16)
	for y: int in range(16):
		for x: int in range(16):
			var dx: float = float(x) - 7.5
			var dy: float = float(y) - 7.5
			var d: float = sqrt(dx * dx + dy * dy)
			if d <= 2.7:
				img.set_pixel(48 + x, y, Color(0.86, 0.92, 0.90, 0.95))
			elif d <= 3.9:
				img.set_pixel(48 + x, y, outline)

	# 4. Chest square (32,16 16x16)
	for y: int in range(3, 13):
		for x: int in range(3, 13):
			var is_border: bool = (x == 3 or x == 12 or y == 3 or y == 12)
			var is_latch: bool = (y == 7 and x >= 6 and x <= 9)
			if is_border:
				img.set_pixel(32 + x, 16 + y, outline)
			elif is_latch:
				img.set_pixel(32 + x, 16 + y, Color(0.45, 0.30, 0.12, 1.0))
			else:
				img.set_pixel(32 + x, 16 + y, white)

	# 5. Boss Portal star/ring (48,16 16x16)
	for y: int in range(16):
		for x: int in range(16):
			var dx: float = float(x) - 7.5
			var dy: float = float(y) - 7.5
			var d: float = sqrt(dx * dx + dy * dy)
			var on_ring: bool = (d >= 4.2 and d <= 6.2)
			var on_cross: bool = ((absf(dx) <= 1.1 and absf(dy) <= 7.0) or (absf(dy) <= 1.1 and absf(dx) <= 7.0))
			if on_ring or on_cross:
				img.set_pixel(48 + x, 16 + y, white)
			elif d >= 3.2 and d <= 7.3:
				img.set_pixel(48 + x, 16 + y, outline)

	# 6. Up chevron ▲ (0,32 16x16)
	for y: int in range(3, 13):
		var half_w: int = clampi((y - 3) / 1, 0, 5)
		if y >= 3 and y <= 9:
			for x: int in range(7 - half_w, 9 + half_w):
				var is_edge: bool = (x == 7 - half_w or x == 8 + half_w or y == 9)
				img.set_pixel(x, 32 + y, outline if is_edge and y == 9 and (x == 7 - half_w or x == 8 + half_w) else white)
	# Crisp dark shadow rim underneath ▲
	for x: int in range(2, 14):
		if x >= 1 and x <= 14:
			img.set_pixel(x, 32 + 10, outline)

	# 7. Down chevron ▼ (16,32 16x16)
	for y: int in range(5, 12):
		var half_w: int = clampi(11 - y, 0, 5)
		for x: int in range(7 - half_w, 9 + half_w):
			img.set_pixel(16 + x, 32 + y, white)
	for x: int in range(2, 14):
		img.set_pixel(16 + x, 32 + 4, outline)

	# 8. Player heading cone pointing UP (32,32 16x16)
	for y: int in range(1, 13):
		var dx_lim: int = int(floor(float(y - 1) * 0.45))
		for x: int in range(7 - dx_lim, 9 + dx_lim):
			if x >= 0 and x < 16:
				var is_rim: bool = (x == 7 - dx_lim or x == 8 + dx_lim or y == 12)
				img.set_pixel(32 + x, 32 + y, outline if is_rim else white)

	# 9. 3D Edge directional arrow pointing UP (48,32 16x16)
	for y: int in range(1, 15):
		var w: int
		if y <= 8:
			w = clampi(y - 1, 0, 6)
		else:
			w = 2
		for x: int in range(7 - w, 9 + w):
			if x >= 0 and x < 16:
				var is_outline: bool = (x == 7 - w or x == 8 + w or y == 1 or y == 14)
				img.set_pixel(48 + x, 32 + y, outline if is_outline else white)

	_cached_icon_atlas = ImageTexture.create_from_image(img)
	return _cached_icon_atlas
