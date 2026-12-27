class_name TabletControls
extends CanvasLayer

signal move_changed(direction: Vector2)
signal jump_pressed()

const STICK_ZONE_RATIO: float = 0.45
const STICK_RADIUS: float = 68.0
const STICK_NUB_RADIUS: float = 28.0
const STICK_DEADZONE: float = 0.12

const JUMP_RADIUS: float = 56.0
const JUMP_HIT_PADDING: float = 18.0
const JUMP_MARGIN_RIGHT: float = 54.0
const JUMP_MARGIN_BOTTOM: float = 46.0

const HUD_UPDATE_INTERVAL: float = 0.2

var _stick_finger_id: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_current: Vector2 = Vector2.ZERO
var _stick_output: Vector2 = Vector2.ZERO

var _jump_finger_id: int = -1
var _jump_flash_timer: float = 0.0

var _last_emitted_move: Vector2 = Vector2.ZERO
var _hud_timer: float = 0.0

var _overlay: _ControlsOverlay
var _stats_panel: PanelContainer
var _stats_label: Label


class _ControlsOverlay extends Control:
	var host: TabletControls

	func _draw() -> void:
		if host != null:
			host._draw_overlay(self)


func _ready() -> void:
	layer = 10

	_overlay = _ControlsOverlay.new()
	_overlay.name = "TouchOverlay"
	_overlay.host = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	_build_stats_badge()
	_update_stats_text()

	var vp: Viewport = get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)


func _on_viewport_size_changed() -> void:
	_position_stats_badge()
	if _overlay != null:
		_overlay.queue_redraw()


func _build_stats_badge() -> void:
	_stats_panel = PanelContainer.new()
	_stats_panel.name = "StatsBadge"
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.13, 0.68)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	style.border_color = Color(1.0, 1.0, 1.0, 0.16)
	style.set_border_width_all(1)
	_stats_panel.add_theme_stylebox_override("panel", style)

	_stats_label = Label.new()
	_stats_label.name = "StatsLabel"
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_label.add_theme_font_size_override("font_size", 16)
	_stats_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.95))
	_stats_panel.add_child(_stats_label)

	add_child(_stats_panel)
	_position_stats_badge()


func _position_stats_badge() -> void:
	var insets: Vector4 = _get_safe_insets()
	_stats_panel.position = Vector2(insets.x + 18.0, insets.y + 16.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_stick_finger_id = -1
		_jump_finger_id = -1
		_stick_output = Vector2.ZERO
		_emit_move_if_changed(Vector2.ZERO)
		if _overlay != null:
			_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		_handle_touch_drag(drag.index, drag.position)
	elif event is InputEventKey:
		var key_ev: InputEventKey = event
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_SPACE or key_ev.physical_keycode == KEY_SPACE:
				_trigger_jump_visual()
				jump_pressed.emit()


func _handle_touch_down(finger_id: int, pos: Vector2) -> void:
	var vp_size: Vector2 = _get_viewport_size()
	var jump_center: Vector2 = _get_jump_center(vp_size)

	# Check jump button first so bottom-right presses register instantaneously.
	if _jump_finger_id == -1 and pos.distance_to(jump_center) <= (JUMP_RADIUS + JUMP_HIT_PADDING):
		_jump_finger_id = finger_id
		_trigger_jump_visual()
		jump_pressed.emit()
		_overlay.queue_redraw()
		return

	# Left 45% of screen spawns floating virtual thumbstick.
	if _stick_finger_id == -1 and pos.x <= vp_size.x * STICK_ZONE_RATIO:
		_stick_finger_id = finger_id
		_stick_origin = pos
		_stick_current = pos
		_stick_output = Vector2.ZERO
		_emit_move_if_changed(Vector2.ZERO)
		_overlay.queue_redraw()


func _handle_touch_drag(finger_id: int, pos: Vector2) -> void:
	if finger_id != _stick_finger_id:
		return

	var offset: Vector2 = pos - _stick_origin
	var dist: float = offset.length()
	if dist > STICK_RADIUS:
		offset = offset / dist * STICK_RADIUS
		dist = STICK_RADIUS

	_stick_current = _stick_origin + offset

	var norm_mag: float = dist / STICK_RADIUS
	if norm_mag <= STICK_DEADZONE:
		_stick_output = Vector2.ZERO
	else:
		var scaled: float = (norm_mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
		_stick_output = offset.normalized() * clampf(scaled, 0.0, 1.0)

	_emit_move_if_changed(_stick_output)
	_overlay.queue_redraw()


func _handle_touch_up(finger_id: int) -> void:
	if finger_id == _stick_finger_id:
		_stick_finger_id = -1
		_stick_output = Vector2.ZERO
		_emit_move_if_changed(Vector2.ZERO)
		_overlay.queue_redraw()
	elif finger_id == _jump_finger_id:
		_jump_finger_id = -1
		_overlay.queue_redraw()


func _process(delta: float) -> void:
	if _jump_flash_timer > 0.0:
		_jump_flash_timer = maxf(_jump_flash_timer - delta, 0.0)
		_overlay.queue_redraw()

	if _stick_finger_id == -1:
		_emit_move_if_changed(_read_keyboard_move())

	_hud_timer += delta
	if _hud_timer >= HUD_UPDATE_INTERVAL:
		_hud_timer = 0.0
		_position_stats_badge()
		_update_stats_text()


func _read_keyboard_move() -> Vector2:
	var x: float = 0.0
	var y: float = 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		y += 1.0

	var vec := Vector2(x, y)
	if vec.length_squared() > 1.0:
		vec = vec.normalized()
	return vec


func _emit_move_if_changed(vec: Vector2) -> void:
	if vec.distance_squared_to(_last_emitted_move) > 0.00001:
		_last_emitted_move = vec
		move_changed.emit(vec)


func _trigger_jump_visual() -> void:
	_jump_flash_timer = 0.14


func _update_stats_text() -> void:
	var fps: int = int(Engine.get_frames_per_second())
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_stats_label.text = "FPS: %d  |  Draws: %d" % [fps, draws]


func _get_viewport_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector2(1280.0, 800.0)
	return vp.get_visible_rect().size


func _get_safe_insets() -> Vector4:
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return Vector4.ZERO
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var vp_size: Vector2 = _get_viewport_size()
	if win_size.x <= 0 or win_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var sx: float = vp_size.x / float(win_size.x)
	var sy: float = vp_size.y / float(win_size.y)
	var left: float = maxf(0.0, float(safe.position.x) * sx)
	var top: float = maxf(0.0, float(safe.position.y) * sy)
	var right: float = maxf(0.0, float(win_size.x - (safe.position.x + safe.size.x)) * sx)
	var bottom: float = maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y)) * sy)
	return Vector4(left, top, right, bottom)


func _get_jump_center(vp_size: Vector2) -> Vector2:
	var insets: Vector4 = _get_safe_insets()
	return Vector2(
		vp_size.x - insets.z - JUMP_MARGIN_RIGHT - JUMP_RADIUS,
		vp_size.y - insets.w - JUMP_MARGIN_BOTTOM - JUMP_RADIUS
	)


func _draw_overlay(canvas: Control) -> void:
	var vp_size: Vector2 = _get_viewport_size()

	# Floating virtual thumbstick (shown only while left thumb is active).
	if _stick_finger_id != -1:
		canvas.draw_circle(_stick_origin, STICK_RADIUS, Color(0.06, 0.09, 0.14, 0.34))
		canvas.draw_arc(_stick_origin, STICK_RADIUS, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.42), 3.0, true)
		canvas.draw_circle(_stick_current, STICK_NUB_RADIUS, Color(1.0, 1.0, 1.0, 0.62))
		canvas.draw_arc(_stick_current, STICK_NUB_RADIUS, 0.0, TAU, 32, Color(0.08, 0.12, 0.18, 0.45), 2.0, true)

	# Bottom-right Jump button (~112px diameter).
	var jump_center: Vector2 = _get_jump_center(vp_size)
	var is_pressed: bool = _jump_finger_id != -1 or _jump_flash_timer > 0.0
	var draw_radius: float = JUMP_RADIUS * (0.93 if is_pressed else 1.0)
	var fill_color: Color = Color(0.98, 0.56, 0.24, 0.72) if is_pressed else Color(0.06, 0.09, 0.14, 0.46)
	var ring_color: Color = Color(1.0, 0.94, 0.82, 0.92) if is_pressed else Color(1.0, 1.0, 1.0, 0.58)

	canvas.draw_circle(jump_center, draw_radius, fill_color)
	canvas.draw_arc(jump_center, draw_radius, 0.0, TAU, 48, ring_color, 3.5, true)

	var font: Font = ThemeDB.fallback_font
	if font != null:
		var text: String = "JUMP"
		var font_size: int = 22
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size)
		var text_pos := Vector2(
			jump_center.x - text_size.x * 0.5,
			jump_center.y + text_size.y * 0.30
		)
		canvas.draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(1.0, 1.0, 1.0, 0.94))
