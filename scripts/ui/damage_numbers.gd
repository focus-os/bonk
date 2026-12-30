class_name DamageNumbers
extends Control

const MAX_NUMBERS: int = 45
const DURATION: float = 0.55
const WORLD_DRIFT_HEIGHT: float = 1.65

# Pre-baked retro pixel-art digit sprite sheet (digits 0..9 in 10x12 padded cells).
# Interior glyph is 5x7 crisp bitmap pixels with a 1px 8-neighbor black outline baked in.
const CELL_W: int = 9
const CELL_H: int = 11
const GLYPH_W: int = 5
const GLYPH_H: int = 7
const REGULAR_SCALE: float = 3.4
const HEAVY_SCALE: float = 4.4
const POP_DURATION: float = 0.10
const POP_START_MULT: float = 1.45
const DIGIT_ADVANCE_PX: float = 7.0

const COLOR_REGULAR := Color(1.0, 1.0, 1.0)
const COLOR_HEAVY := Color(1.0, 0.80, 0.18)
const COLOR_HEAVY_HOT := Color(1.0, 0.38, 0.16)
const COLOR_CRIT := Color(1.0, 0.86, 0.16)
const COLOR_OVERCRIT := Color(1.0, 0.24, 0.62)
const COLOR_OUTLINE := Color(0.03, 0.04, 0.06, 1.0)

# Bold 5x7 pixel-font bitmaps for digits 0-9.
const DIGIT_BITMAPS: Array[Array] = [
	[".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."], # 0
	["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."], # 1
	[".###.", "#...#", "....#", "..##.", ".#...", "#....", "#####"], # 2
	[".###.", "#...#", "....#", ".###.", "....#", "#...#", ".###."], # 3
	["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."], # 4
	["#####", "#....", "####.", "....#", "....#", "#...#", ".###."], # 5
	[".###.", "#...#", "#....", "####.", "#...#", "#...#", ".###."], # 6
	["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."], # 7
	[".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."], # 8
	[".###.", "#...#", "#...#", ".####", "....#", "#...#", ".###."], # 9
]

var paused: bool = false

var _camera: Camera3D
var _digit_atlas: ImageTexture
var _wx: PackedFloat32Array = PackedFloat32Array()
var _wy: PackedFloat32Array = PackedFloat32Array()
var _wz: PackedFloat32Array = PackedFloat32Array()
var _jitter_x: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _is_heavy: PackedByteArray = PackedByteArray()
var _crit_count: PackedByteArray = PackedByteArray()
var _active: PackedByteArray = PackedByteArray()
var _values: PackedInt32Array = PackedInt32Array()

var _head_idx: int = 0
var _active_count: int = 0
var _had_active: bool = false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wx.resize(MAX_NUMBERS)
	_wy.resize(MAX_NUMBERS)
	_wz.resize(MAX_NUMBERS)
	_jitter_x.resize(MAX_NUMBERS)
	_age.resize(MAX_NUMBERS)
	_is_heavy.resize(MAX_NUMBERS)
	_crit_count.resize(MAX_NUMBERS)
	_active.resize(MAX_NUMBERS)
	_values.resize(MAX_NUMBERS)
	_digit_atlas = _bake_digit_atlas()


func _ready() -> void:
	_rng.seed = 80813
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)


func get_digit_atlas() -> ImageTexture:
	return _digit_atlas


static func _bake_digit_atlas() -> ImageTexture:
	var atlas_w: int = CELL_W * 10
	var atlas_h: int = CELL_H
	var img: Image = Image.create(atlas_w, atlas_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	for d: int in range(10):
		var rows: Array = DIGIT_BITMAPS[d]
		var ox: int = d * CELL_W + 2
		var oy: int = 2

		# Pass 1: thick 8-neighbor dark outline baked straight into the atlas.
		for gy: int in range(GLYPH_H):
			var row_str: String = rows[gy]
			for gx: int in range(GLYPH_W):
				if row_str[gx] != "#":
					continue
				for ndy: int in range(-1, 2):
					for ndx: int in range(-1, 2):
						if ndx == 0 and ndy == 0:
							continue
						img.set_pixel(ox + gx + ndx, oy + gy + ndy, COLOR_OUTLINE)

		# Pass 2: crisp pure-white digit core so modulate tints cleanly (white or gold).
		for gy: int in range(GLYPH_H):
			var row_str: String = rows[gy]
			for gx: int in range(GLYPH_W):
				if row_str[gx] == "#":
					img.set_pixel(ox + gx, oy + gy, Color.WHITE)

	return ImageTexture.create_from_image(img)


func set_camera(cam: Camera3D) -> void:
	_camera = cam


func get_active_count() -> int:
	return _active_count


func spawn_number(world_pos: Vector3, amount: int, is_heavy: bool = false, crit_count: int = 0) -> void:
	var idx: int = _head_idx
	_head_idx = (_head_idx + 1) % MAX_NUMBERS

	if _active[idx] == 0:
		_active[idx] = 1
		_active_count += 1

	_wx[idx] = world_pos.x
	_wy[idx] = world_pos.y + 0.55
	_wz[idx] = world_pos.z
	_jitter_x[idx] = _rng.randf_range(-16.0, 16.0)
	_age[idx] = 0.0
	_is_heavy[idx] = 1 if is_heavy else 0
	_crit_count[idx] = clampi(crit_count, 0, 255)
	_values[idx] = maxi(amount, 0)
	_had_active = true
	queue_redraw()


func clear_all() -> void:
	for i: int in range(MAX_NUMBERS):
		_active[i] = 0
		_age[i] = 0.0
	_head_idx = 0
	_active_count = 0
	_had_active = false
	queue_redraw()


func _process(delta: float) -> void:
	if paused or _active_count == 0:
		if _had_active and _active_count == 0:
			_had_active = false
			queue_redraw()
		return

	var dt: float = minf(delta, 0.05)
	for i: int in range(MAX_NUMBERS):
		if _active[i] == 0:
			continue
		var next_age: float = _age[i] + dt
		if next_age >= DURATION:
			_active[i] = 0
			_active_count -= 1
		else:
			_age[i] = next_age

	queue_redraw()


func _draw() -> void:
	if _active_count == 0 or _camera == null or _digit_atlas == null:
		return

	# Batch all active floating digits into 1 single draw call via draw_texture_rect_region.
	for i: int in range(MAX_NUMBERS):
		if _active[i] == 0:
			continue

		var t: float = clampf(_age[i] / DURATION, 0.0, 1.0)
		var world_p := Vector3(_wx[i], _wy[i] + WORLD_DRIFT_HEIGHT * (1.0 - pow(1.0 - t, 2.0)), _wz[i])
		if _camera.is_position_behind(world_p):
			continue

		var screen_p: Vector2 = _camera.unproject_position(world_p)
		var heavy: bool = _is_heavy[i] == 1
		var cc: int = _crit_count[i]
		var pop_mult: float = 1.0
		if _age[i] < POP_DURATION:
			var pop_t: float = clampf(_age[i] / POP_DURATION, 0.0, 1.0)
			pop_mult = lerpf(POP_START_MULT, 1.0, 1.0 - pow(1.0 - pop_t, 2.0))
		var base_scale: float = REGULAR_SCALE
		var base_col: Color = COLOR_REGULAR
		if cc >= 2:
			base_col = COLOR_OVERCRIT
			base_scale = REGULAR_SCALE * 1.4
		elif cc == 1 or heavy:
			base_col = COLOR_CRIT
			base_scale = REGULAR_SCALE * 1.2
		var scale_f: float = base_scale * pop_mult
		var alpha: float = 1.0 - pow(t, 2.2)
		var tint := Color(base_col.r, base_col.g, base_col.b, alpha)

		var text: String = str(_values[i])
		var digit_count: int = text.length()
		var cell_draw_w: float = float(CELL_W) * scale_f
		var cell_draw_h: float = float(CELL_H) * scale_f
		var adv_x: float = DIGIT_ADVANCE_PX * scale_f
		var total_w: float = float(digit_count - 1) * adv_x + cell_draw_w

		var start_x: float = floor(screen_p.x + _jitter_x[i] - total_w * 0.5)
		var draw_y: float = floor(screen_p.y - t * 20.0 - cell_draw_h * 0.5)

		for ci: int in range(digit_count):
			var d_code: int = text.unicode_at(ci) - 48
			if d_code < 0 or d_code > 9:
				continue
			var src_rect := Rect2(float(d_code * CELL_W), 0.0, float(CELL_W), float(CELL_H))
			var dst_rect := Rect2(start_x + float(ci) * adv_x, draw_y, cell_draw_w, cell_draw_h)
			draw_texture_rect_region(_digit_atlas, dst_rect, src_rect, tint)
