class_name DamageNumbers
extends Control

const MAX_NUMBERS: int = 45
const DURATION: float = 0.55
const WORLD_DRIFT_HEIGHT: float = 1.65
const REGULAR_FONT_SIZE: int = 20
const HEAVY_FONT_SIZE: int = 26

const COLOR_REGULAR := Color(1.0, 1.0, 1.0)
const COLOR_HEAVY := Color(1.0, 0.85, 0.20)
const COLOR_OUTLINE := Color(0.05, 0.06, 0.09)

var paused: bool = false

var _camera: Camera3D
var _wx: PackedFloat32Array = PackedFloat32Array()
var _wy: PackedFloat32Array = PackedFloat32Array()
var _wz: PackedFloat32Array = PackedFloat32Array()
var _jitter_x: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _is_heavy: PackedByteArray = PackedByteArray()
var _active: PackedByteArray = PackedByteArray()
var _texts: PackedStringArray = PackedStringArray()

var _head_idx: int = 0
var _active_count: int = 0
var _had_active: bool = false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wx.resize(MAX_NUMBERS)
	_wy.resize(MAX_NUMBERS)
	_wz.resize(MAX_NUMBERS)
	_jitter_x.resize(MAX_NUMBERS)
	_age.resize(MAX_NUMBERS)
	_is_heavy.resize(MAX_NUMBERS)
	_active.resize(MAX_NUMBERS)
	_texts.resize(MAX_NUMBERS)


func _ready() -> void:
	_rng.seed = 80813
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func set_camera(cam: Camera3D) -> void:
	_camera = cam


func get_active_count() -> int:
	return _active_count


func spawn_number(world_pos: Vector3, amount: int, is_heavy: bool = false) -> void:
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
	_texts[idx] = str(amount)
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
	if _active_count == 0 or _camera == null:
		return

	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	for i: int in range(MAX_NUMBERS):
		if _active[i] == 0:
			continue

		var t: float = clampf(_age[i] / DURATION, 0.0, 1.0)
		var world_p := Vector3(_wx[i], _wy[i] + WORLD_DRIFT_HEIGHT * (1.0 - pow(1.0 - t, 2.0)), _wz[i])
		if _camera.is_position_behind(world_p):
			continue

		var screen_p: Vector2 = _camera.unproject_position(world_p)
		var heavy: bool = _is_heavy[i] == 1
		var font_size: int = HEAVY_FONT_SIZE if heavy else REGULAR_FONT_SIZE
		var alpha: float = 1.0 - pow(t, 2.2)

		var text: String = _texts[i]
		var approx_half_w: float = float(text.length()) * float(font_size) * 0.28
		var draw_pos := Vector2(screen_p.x + _jitter_x[i] - approx_half_w, screen_p.y - t * 18.0)

		var base_col: Color = COLOR_HEAVY if heavy else COLOR_REGULAR
		var fill_col := Color(base_col.r, base_col.g, base_col.b, alpha)
		var out_col := Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, alpha * 0.92)

		draw_string_outline(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 4, out_col)
		draw_string(font, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, fill_col)
