class_name TabletControls
extends CanvasLayer

signal move_changed(direction: Vector2)
signal jump_pressed()
signal spawn_burst_requested()
signal restart_requested()

const STICK_ZONE_RATIO: float = 0.45
const STICK_RADIUS: float = 68.0
const STICK_NUB_RADIUS: float = 28.0
const STICK_DEADZONE: float = 0.12

const JUMP_RADIUS: float = 56.0
const JUMP_HIT_PADDING: float = 18.0
const JUMP_MARGIN_RIGHT: float = 54.0
const JUMP_MARGIN_BOTTOM: float = 46.0

const HUD_UPDATE_INTERVAL: float = 0.2
const DAMAGE_FLASH_DURATION: float = 0.28

var _stick_finger_id: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_current: Vector2 = Vector2.ZERO
var _stick_output: Vector2 = Vector2.ZERO

var _jump_finger_id: int = -1
var _jump_flash_timer: float = 0.0
var _damage_flash_timer: float = 0.0

var _last_emitted_move: Vector2 = Vector2.ZERO
var _hud_timer: float = 0.0

var _enemy_count: int = 0
var _kills: int = 0
var _hp: float = 100.0
var _max_hp: float = 100.0
var _game_over_active: bool = false

var _overlay: _ControlsOverlay
var _stats_panel: PanelContainer
var _stats_label: Label

var _top_center_box: VBoxContainer
var _hp_bar_bg: ColorRect
var _hp_bar_fill: ColorRect
var _hp_label: Label
var _kills_label: Label

var _burst_button: Button

var _game_over_root: Control
var _game_over_kills_label: Label
var _restart_button: Button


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
	_build_top_center_hud()
	_build_burst_button()
	_build_game_over_overlay()

	_layout_hud()
	_update_stats_text()
	_update_health_visual()
	_update_kills_text()

	var vp: Viewport = get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)


func _on_viewport_size_changed() -> void:
	_layout_hud()
	if _overlay != null:
		_overlay.queue_redraw()


func set_hud_stats(enemy_count: int, kills: int) -> void:
	_enemy_count = enemy_count
	if kills != _kills:
		_kills = kills
		_update_kills_text()


func set_health(current_hp: float, max_hp_value: float) -> void:
	_hp = maxf(current_hp, 0.0)
	_max_hp = maxf(max_hp_value, 1.0)
	_update_health_visual()


func set_kills(kills: int) -> void:
	_kills = kills
	_update_kills_text()


func trigger_damage_flash() -> void:
	_damage_flash_timer = DAMAGE_FLASH_DURATION
	if _overlay != null:
		_overlay.queue_redraw()


func show_game_over(final_kills: int) -> void:
	_game_over_active = true
	_kills = final_kills
	_stick_finger_id = -1
	_jump_finger_id = -1
	_stick_output = Vector2.ZERO
	_emit_move_if_changed(Vector2.ZERO)

	if _game_over_kills_label != null:
		_game_over_kills_label.text = "Kills: %d" % final_kills
	if _game_over_root != null:
		_game_over_root.visible = true
	if _burst_button != null:
		_burst_button.disabled = true
	if _overlay != null:
		_overlay.queue_redraw()


func hide_game_over() -> void:
	_game_over_active = false
	_damage_flash_timer = 0.0
	if _game_over_root != null:
		_game_over_root.visible = false
	if _burst_button != null:
		_burst_button.disabled = false
	if _overlay != null:
		_overlay.queue_redraw()


func _build_stats_badge() -> void:
	_stats_panel = PanelContainer.new()
	_stats_panel.name = "StatsBadge"
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.13, 0.68)
	style.set_corner_radius_all(10)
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


func _build_top_center_hud() -> void:
	_top_center_box = VBoxContainer.new()
	_top_center_box.name = "TopCenterHud"
	_top_center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_center_box.add_theme_constant_override("separation", 6)

	var bar_holder := PanelContainer.new()
	bar_holder.name = "HpBarContainer"
	bar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_holder.custom_minimum_size = Vector2(260.0, 26.0)

	var holder_style := StyleBoxFlat.new()
	holder_style.bg_color = Color(0.06, 0.09, 0.13, 0.78)
	holder_style.set_corner_radius_all(12)
	holder_style.border_color = Color(1.0, 1.0, 1.0, 0.24)
	holder_style.set_border_width_all(1)
	holder_style.content_margin_left = 4.0
	holder_style.content_margin_right = 4.0
	holder_style.content_margin_top = 4.0
	holder_style.content_margin_bottom = 4.0
	bar_holder.add_theme_stylebox_override("panel", holder_style)

	var bar_inner := Control.new()
	bar_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_inner.custom_minimum_size = Vector2(252.0, 18.0)

	_hp_bar_bg = ColorRect.new()
	_hp_bar_bg.color = Color(0.18, 0.08, 0.10, 0.85)
	_hp_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_inner.add_child(_hp_bar_bg)

	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.color = Color(0.24, 0.84, 0.42, 0.96)
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_fill.anchor_left = 0.0
	_hp_bar_fill.anchor_top = 0.0
	_hp_bar_fill.anchor_right = 1.0
	_hp_bar_fill.anchor_bottom = 1.0
	bar_inner.add_child(_hp_bar_fill)

	_hp_label = Label.new()
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.96))
	_hp_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	_hp_label.add_theme_constant_override("shadow_offset_x", 1)
	_hp_label.add_theme_constant_override("shadow_offset_y", 1)
	bar_inner.add_child(_hp_label)

	bar_holder.add_child(bar_inner)
	_top_center_box.add_child(bar_holder)

	_kills_label = Label.new()
	_kills_label.name = "KillsLabel"
	_kills_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kills_label.add_theme_font_size_override("font_size", 18)
	_kills_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86, 0.96))
	_kills_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.06, 0.10, 0.82))
	_kills_label.add_theme_constant_override("shadow_offset_x", 1)
	_kills_label.add_theme_constant_override("shadow_offset_y", 1)
	_top_center_box.add_child(_kills_label)

	add_child(_top_center_box)


func _build_burst_button() -> void:
	_burst_button = Button.new()
	_burst_button.name = "SpawnBurstButton"
	_burst_button.text = "+50"
	_burst_button.focus_mode = Control.FOCUS_NONE
	_burst_button.custom_minimum_size = Vector2(78.0, 46.0)
	_burst_button.add_theme_font_size_override("font_size", 18)
	_burst_button.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.96))

	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color(0.08, 0.11, 0.16, 0.72)
	normal_style.set_corner_radius_all(12)
	normal_style.border_color = Color(1.0, 0.62, 0.28, 0.65)
	normal_style.set_border_width_all(2)

	var pressed_style := StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.96, 0.44, 0.20, 0.85)
	pressed_style.set_corner_radius_all(12)
	pressed_style.border_color = Color(1.0, 0.94, 0.82, 0.92)
	pressed_style.set_border_width_all(2)

	_burst_button.add_theme_stylebox_override("normal", normal_style)
	_burst_button.add_theme_stylebox_override("hover", normal_style)
	_burst_button.add_theme_stylebox_override("pressed", pressed_style)
	_burst_button.pressed.connect(func() -> void:
		if not _game_over_active:
			spawn_burst_requested.emit()
	)
	add_child(_burst_button)


func _build_game_over_overlay() -> void:
	_game_over_root = Control.new()
	_game_over_root.name = "GameOverOverlay"
	_game_over_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_root.visible = false

	var scrim := ColorRect.new()
	scrim.color = Color(0.04, 0.05, 0.08, 0.68)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_root.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360.0, 230.0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.09, 0.12, 0.17, 0.94)
	card_style.set_corner_radius_all(18)
	card_style.border_color = Color(1.0, 0.42, 0.28, 0.72)
	card_style.set_border_width_all(2)
	card_style.content_margin_left = 28.0
	card_style.content_margin_right = 28.0
	card_style.content_margin_top = 26.0
	card_style.content_margin_bottom = 26.0
	card.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)

	var title := Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.40, 0.28, 1.0))
	vbox.add_child(title)

	_game_over_kills_label = Label.new()
	_game_over_kills_label.text = "Kills: 0"
	_game_over_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_kills_label.add_theme_font_size_override("font_size", 24)
	_game_over_kills_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	vbox.add_child(_game_over_kills_label)

	_restart_button = Button.new()
	_restart_button.name = "RestartButton"
	_restart_button.text = "RESTART"
	_restart_button.focus_mode = Control.FOCUS_NONE
	_restart_button.custom_minimum_size = Vector2(240.0, 68.0)
	_restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restart_button.add_theme_font_size_override("font_size", 24)
	_restart_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.96, 0.42, 0.20, 0.95)
	btn_normal.set_corner_radius_all(14)
	var btn_pressed := StyleBoxFlat.new()
	btn_pressed.bg_color = Color(1.0, 0.56, 0.28, 1.0)
	btn_pressed.set_corner_radius_all(14)
	_restart_button.add_theme_stylebox_override("normal", btn_normal)
	_restart_button.add_theme_stylebox_override("hover", btn_normal)
	_restart_button.add_theme_stylebox_override("pressed", btn_pressed)
	_restart_button.pressed.connect(func() -> void:
		restart_requested.emit()
	)
	vbox.add_child(_restart_button)

	card.add_child(vbox)
	center.add_child(card)
	add_child(_game_over_root)


func _layout_hud() -> void:
	var vp_size: Vector2 = _get_viewport_size()
	var insets: Vector4 = _get_safe_insets()

	if _stats_panel != null:
		_stats_panel.position = Vector2(insets.x + 18.0, insets.y + 16.0)

	if _top_center_box != null:
		var box_w: float = 260.0
		_top_center_box.position = Vector2((vp_size.x - box_w) * 0.5, insets.y + 14.0)
		_top_center_box.size = Vector2(box_w, 60.0)

	if _burst_button != null:
		var btn_size: Vector2 = _burst_button.custom_minimum_size
		_burst_button.position = Vector2(
			vp_size.x - insets.z - btn_size.x - 18.0,
			insets.y + 14.0
		)
		_burst_button.size = btn_size


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_stick_finger_id = -1
		_jump_finger_id = -1
		_stick_output = Vector2.ZERO
		_emit_move_if_changed(Vector2.ZERO)
		if _overlay != null:
			_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if _game_over_active:
		return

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


func _is_over_burst_button(pos: Vector2) -> bool:
	if _burst_button == null or not _burst_button.visible:
		return false
	return Rect2(_burst_button.position, _burst_button.size).grow(8.0).has_point(pos)


func _handle_touch_down(finger_id: int, pos: Vector2) -> void:
	if _is_over_burst_button(pos):
		return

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
	var needs_redraw: bool = false
	if _jump_flash_timer > 0.0:
		_jump_flash_timer = maxf(_jump_flash_timer - delta, 0.0)
		needs_redraw = true

	if _damage_flash_timer > 0.0:
		_damage_flash_timer = maxf(_damage_flash_timer - delta, 0.0)
		needs_redraw = true

	if needs_redraw and _overlay != null:
		_overlay.queue_redraw()

	if not _game_over_active and _stick_finger_id == -1:
		_emit_move_if_changed(_read_keyboard_move())

	_hud_timer += delta
	if _hud_timer >= HUD_UPDATE_INTERVAL:
		_hud_timer = 0.0
		_layout_hud()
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
	if _stats_label == null:
		return
	var fps: int = int(Engine.get_frames_per_second())
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_stats_label.text = "%d FPS  |  %d Draws  |  %d Enemies" % [fps, draws, _enemy_count]


func _update_health_visual() -> void:
	var ratio: float = clampf(_hp / _max_hp, 0.0, 1.0)
	if _hp_bar_fill != null:
		_hp_bar_fill.anchor_right = ratio
		if ratio > 0.55:
			_hp_bar_fill.color = Color(0.24, 0.84, 0.42, 0.96)
		elif ratio > 0.28:
			_hp_bar_fill.color = Color(0.98, 0.72, 0.18, 0.96)
		else:
			_hp_bar_fill.color = Color(0.96, 0.24, 0.20, 0.96)
	if _hp_label != null:
		_hp_label.text = "%d / %d" % [int(ceil(_hp)), int(round(_max_hp))]


func _update_kills_text() -> void:
	if _kills_label != null:
		_kills_label.text = "Kills: %d" % _kills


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

	# Translucent red edge vignette flash on player damage.
	if _damage_flash_timer > 0.0:
		var t: float = _damage_flash_timer / DAMAGE_FLASH_DURATION
		var alpha: float = 0.42 * t
		var edge: float = 42.0
		var flash_col := Color(0.95, 0.10, 0.08, alpha)
		canvas.draw_rect(Rect2(0.0, 0.0, vp_size.x, edge), flash_col)
		canvas.draw_rect(Rect2(0.0, vp_size.y - edge, vp_size.x, edge), flash_col)
		canvas.draw_rect(Rect2(0.0, edge, edge, maxf(vp_size.y - edge * 2.0, 0.0)), flash_col)
		canvas.draw_rect(Rect2(vp_size.x - edge, edge, edge, maxf(vp_size.y - edge * 2.0, 0.0)), flash_col)

	if _game_over_active:
		return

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
