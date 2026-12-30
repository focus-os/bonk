class_name TabletControls
extends CanvasLayer

signal move_changed(direction: Vector2)
signal jump_pressed()
signal slide_changed(held: bool)
signal look_delta(delta_yaw: float, delta_pitch: float)
signal spawn_burst_requested()
signal restart_requested()
signal upgrade_selected(upgrade_id: String)
signal shrine_buff_selected(buff_id: String)
signal level_up_refresh_pressed()
signal level_up_banish_selected(card_idx: int)
signal level_up_skip_pressed()
signal mute_toggled(muted: bool)
signal settings_closed()
signal interact_pressed()
signal continue_overtime_pressed()
signal modal_closed()
signal vendor_item_selected(card_idx: int)
signal microwave_item_selected(card_idx: int)
signal inspect_opened()
signal inspect_closed()
signal play_run_requested()
signal meta_hub_requested()
signal meta_hub_closed()
signal music_volume_changed(val: float)
signal sfx_volume_changed(val: float)
signal ui_sfx_requested(kind: StringName, param: int)

signal controls_scale_changed(scale: float)
signal jump_held_changed(held: bool)
signal motion_comfort_changed(tilt_scale: float)
signal dynamic_fov_changed(fov_boost_scale: float)
signal slide_mode_changed(sticky: bool)
signal auto_bhop_changed(enabled: bool)

const MODAL_TAP_LOCK_MS: int = 350

const SETTINGS_PATH: String = TouchLayoutManager.CFG_PATH
const LEGACY_SETTINGS_PATH: String = "user://settings.cfg"
const SETTINGS_SECTION: String = "controls"
const COMFORT_SECTION: String = "comfort"
const AUDIO_SECTION: String = "audio"
const SETTINGS_KEY_SCALE: String = "controls_scale"
const SETTINGS_KEY_MOTION_COMFORT: String = "motion_comfort_scale"
const SETTINGS_KEY_DYNAMIC_FOV: String = "dynamic_fov_scale"
const SETTINGS_KEY_STICKY_SLIDE: String = "sticky_slide_enabled"
const SETTINGS_KEY_AUTO_BHOP: String = "auto_bhop_enabled"
const SETTINGS_KEY_MINIMAP_NORTH_UP: String = "minimap_north_up"
const SETTINGS_KEY_SPEEDLINES: String = "speedlines_enabled"
const SETTINGS_KEY_CAM_DIST_SCALE: String = "camera_distance_scale"
const SETTINGS_KEY_MUSIC_VOL: String = "music_volume"
const SETTINGS_KEY_SFX_VOL: String = "sfx_volume"
const MUSIC_VOL_DEFAULT: float = 0.70
const SFX_VOL_DEFAULT: float = 0.85
const CAM_DIST_CLOSE: float = 0.85
const CAM_DIST_MED: float = 1.0
const CAM_DIST_FAR: float = 1.20
const CONTROLS_SCALE_MIN: float = 0.75
const CONTROLS_SCALE_MAX: float = 1.75
const CONTROLS_SCALE_STEP: float = 0.05
const CONTROLS_SCALE_DEFAULT: float = 1.0

const TABLET_BASE_SCALE: float = 1.0
const PHONE_BASE_SCALE: float = 1.32
const PHONE_ASPECT_THRESHOLD: float = 1.85
const PHONE_MAX_PHYSICAL_WIDTH_INCHES: float = 7.5
const MIN_TRUSTED_DPI: int = 140

const STICK_ZONE_RATIO: float = 0.48
const LOOK_ZONE_START_RATIO: float = 0.48
const JOY_DP: float = 132.0
const JOY_MIN_H_FRAC: float = 0.180
const JOY_MAX_H_FRAC: float = 0.300
const BASE_STICK_MARGIN_LEFT: float = 36.0
const BASE_STICK_MARGIN_BOTTOM: float = 30.0
const STICK_DEADZONE: float = 0.10
const XP_TOP_SAFE_PAD: float = 4.0

const JUMP_DP: float = 68.0
const JUMP_MIN_H_FRAC: float = 0.105
const JUMP_MAX_H_FRAC: float = 0.165
const BUTTON_HIT_MULT: float = 1.25
const BASE_JUMP_MARGIN_RIGHT: float = 30.0
const BASE_JUMP_MARGIN_BOTTOM: float = 28.0

const SLIDE_DP: float = 62.0
const SLIDE_MIN_H_FRAC: float = 0.095
const SLIDE_MAX_H_FRAC: float = 0.150
const BASE_SLIDE_OFFSET_DIR := Vector2(-0.906, -0.423)

const TAP_SLOP_MM_SQ: float = 0.40
const CARVE_BASE_DEG_PER_MM: float = 2.85
const CARVE_PITCH_SCALE: float = 0.65
const CARVE_ACCEL_MIN_MM_S: float = 90.0
const CARVE_ACCEL_MAX_MM_S: float = 300.0
const CARVE_ACCEL_MIN_MULT: float = 1.00
const CARVE_ACCEL_MAX_MULT: float = 1.85
const CARVE_SPIKE_LIMIT_MM_SQ: float = 225.0

const LOOK_YAW_SENS: float = 0.0062
const LOOK_PITCH_SENS: float = 0.0046
const KEY_LOOK_SPEED: float = 2.15

const HUD_UPDATE_INTERVAL: float = 0.2
const DAMAGE_FLASH_DURATION: float = 0.28
const TOAST_DURATION: float = 2.6
const XP_BAR_HEIGHT: float = 24.0
const FOOT_HP_WIDTH: float = 56.0
const FOOT_HP_HEIGHT: float = 7.0
const FOOT_HP_BORDER: float = 1.5
const FOOT_HP_WORLD_OFFSET := Vector3(0.0, -0.1, 0.0)

var _tracked_player: Node3D
var _tracked_camera: Camera3D

var _controls_scale: float = CONTROLS_SCALE_DEFAULT
var _device_base_scale: float = TABLET_BASE_SCALE
var _motion_comfort_scale: float = 1.0
var _dynamic_fov_scale: float = 1.0
var _sticky_slide_enabled: bool = true
var _auto_bhop_enabled: bool = true
var _minimap_north_up: bool = false
var _speedlines_enabled: bool = true
var _cam_dist_scale: float = CAM_DIST_MED
var _music_volume: float = MUSIC_VOL_DEFAULT
var _sfx_volume: float = SFX_VOL_DEFAULT
var _music_vol_slider: HSlider
var _music_vol_value_label: Label
var _sfx_vol_slider: HSlider
var _sfx_vol_value_label: Label
var _settings_open: bool = false
var _syncing_settings_ui: bool = false
var _last_spd_tenths: int = -1

var _joy_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_current: Vector2 = Vector2.ZERO
var _joy_output: Vector2 = Vector2.ZERO

var _cam_id: int = -1
var _cam_last_pos: Vector2 = Vector2.ZERO

var _jump_id: int = -1
var _jump_origin: Vector2 = Vector2.ZERO
var _jump_drag_mm: Vector2 = Vector2.ZERO
var _jump_slop_passed: bool = false
var _jump_flash_timer: float = 0.0

var _slide_id: int = -1
var _slide_origin: Vector2 = Vector2.ZERO
var _slide_drag_mm: Vector2 = Vector2.ZERO
var _slide_slop_passed: bool = false
var _sticky_slide_active: bool = false
var _slide_key_held: bool = false
var _last_emitted_slide: bool = false
var _damage_flash_timer: float = 0.0

var _last_emitted_move: Vector2 = Vector2.ZERO
var _hud_timer: float = 0.0

var _enemy_count: int = 0
var _kills: int = 0
var _run_time_sec: float = 0.0
var _gold: int = 0
var _hp: float = 100.0
var _max_hp: float = 100.0
var _level: int = 1
var _xp: int = 0
var _xp_to_next: int = 35
var _muted: bool = false
var _game_over_active: bool = false
var _stage_clear_active: bool = false
var _level_up_active: bool = false
var _modal_is_shrine: bool = false
var _modal_mode: String = "level_up"
var _modal_close_btn: Button
var _item_strip_panel: PanelContainer
var _item_strip_row: HBoxContainer
var _inspect_open: bool = false
var _inspect_root: Control
var _inspect_margin: MarginContainer
var _inspect_panel: PanelContainer
var _inspect_content_box: VBoxContainer
var _next_chest_cost: int = 30
var _chest_cost_label: Label
var _build_grid_panel: PanelContainer
var _build_slot_panels: Array[PanelContainer] = []
var _build_slot_styles: Array[StyleBoxFlat] = []
var _build_slot_tags: Array[Label] = []
var _build_slot_levels: Array[Label] = []
var _modal_open_ms: int = 0
var _modal_lock_active: bool = false
var _banish_mode_active: bool = false
var _action_refresh_cost: int = 0
var _action_banish_cost: int = 0
var _action_skip_cost: int = 0
var _level_up_actions_row: HBoxContainer
var _refresh_btn: Button
var _banish_btn: Button
var _skip_btn: Button
var _modal_card_buttons: Array[Button] = []
var _modal_card_borders: Array[StyleBoxFlat] = []
var _modal_card_rarity_colors: Array[Color] = []
var _modal_card_tap_labels: Array[Label] = []
var _toast_timer: float = 0.0
var _event_banner_timer: float = 0.0
var _interact_active: bool = false
var _interact_last_label: String = ""
var _interact_last_accent := Color(1.0, 0.36, 0.26, 1.0)

var _overlay: _ControlsOverlay
var _xp_bar_root: Control
var _xp_bar_fill: ColorRect
var _xp_level_badge: PanelContainer
var _xp_level_label: Label
var _xp_value_label: Label

var _stats_panel: PanelContainer
var _stats_label: Label

var _top_center_box: VBoxContainer
var _hp_bar_container: PanelContainer
var _hp_bar_inner: Control
var _hp_bar_bg: ColorRect
var _hp_bar_fill: ColorRect
var _hp_label: Label
var _meta_row: HBoxContainer
var _timer_label: Label
var _gold_label: Label
var _kills_label: Label
var _miniboss_bar_container: PanelContainer
var _miniboss_name_label: Label
var _miniboss_bar_inner: Control
var _miniboss_bar_fill: ColorRect
var _miniboss_shield_fill: ColorRect

var _shrine_bar_panel: PanelContainer
var _shrine_bar_fill: ColorRect
var _shrine_bar_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _event_banner_panel: PanelContainer
var _event_banner_label: Label
var _interact_button: Button
var _stage_clear_root: Control
var _stage_clear_stats_label: Label
var _stage_clear_continue_button: Button
var _stage_clear_replay_button: Button

var _top_right_row: HBoxContainer
var _mute_button: Button
var _burst_button: Button
var _settings_button: Button

var _settings_root: Control
var _settings_panel: PanelContainer
var _settings_scroll: ScrollContainer
var _controls_scale_slider: HSlider
var _controls_scale_value_label: Label
var _controls_minus_button: Button
var _controls_plus_button: Button
var _controls_reset_button: Button
var _resume_button: Button
var _comfort_btns: Array[Button] = []
var _fov_btns: Array[Button] = []
var _slide_sticky_btn: Button
var _slide_hold_btn: Button
var _bhop_auto_btn: Button
var _bhop_manual_btn: Button
var _minimap_heading_btn: Button
var _minimap_north_btn: Button
var _speedlines_on_btn: Button
var _speedlines_off_btn: Button
var _cam_dist_btns: Array[Button] = []

var _level_up_root: Control
var _level_up_margin: MarginContainer
var _level_up_header: Label
var _level_up_sub: Label
var _level_up_cards_box: HBoxContainer

var _game_over_root: Control
var _game_over_kills_label: Label
var _game_over_meta_label: Label
var _restart_button: Button
var _game_over_loadout_button: Button
var _stage_clear_meta_label: Label
var _stage_clear_loadout_button: Button
var _settings_loadout_button: Button

var _meta: MetaProgression = null
var _meta_hub_active: bool = false
var _meta_hub_is_pre_run: bool = true
var _meta_hub_can_close: bool = false
var _meta_hub_tab: int = 0
var _meta_hub_root: Control
var _meta_hub_margin: MarginContainer
var _meta_hub_panel: PanelContainer
var _meta_hub_tab_btns: Array[Button] = []
var _meta_hub_silver_lbl: Label
var _meta_hub_quests_lbl: Label
var _meta_hub_close_btn: Button
var _meta_hub_body_box: VBoxContainer
var _meta_hub_summary_lbl: Label
var _meta_hub_play_btn: Button
var _meta_toggler_notice: String = ""


class _ControlsOverlay extends Control:
	var host: TabletControls

	func _draw() -> void:
		if host != null:
			host._draw_overlay(self)


class _GearIcon extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var outer_r: float = minf(size.x, size.y) * 0.34
		var inner_r: float = outer_r * 0.72
		var hole_r: float = outer_r * 0.32
		var col := Color(0.94, 0.98, 1.0, 0.96)
		var hole_col := Color(0.08, 0.11, 0.16, 0.96)
		var teeth: int = 8
		for i: int in range(teeth):
			var angle: float = TAU * float(i) / float(teeth)
			var dir := Vector2(cos(angle), sin(angle))
			var perp := Vector2(-dir.y, dir.x)
			var w: float = outer_r * 0.24
			var base: float = inner_r * 0.72
			var tip: float = outer_r * 1.12
			var pts := PackedVector2Array([
				c + dir * base - perp * w,
				c + dir * tip - perp * (w * 0.78),
				c + dir * tip + perp * (w * 0.78),
				c + dir * base + perp * w,
			])
			draw_colored_polygon(pts, col)
		draw_circle(c, inner_r, col)
		draw_circle(c, hole_r, hole_col)


const SPD_TIER_CYAN: int = 18
const SPD_TIER_GOLD: int = 30
const SPD_TIER_MAG: int = 42
const SPD_POP_SCALE: float = 1.22
const SPD_POP_DECAY_RATE: float = 14.0
const SPD_COL_WHITE := Color(0.95, 0.97, 1.0, 0.98)
const SPD_COL_CYAN := Color(0.32, 0.95, 1.0, 1.0)
const SPD_COL_GOLD := Color(1.0, 0.84, 0.24, 1.0)
const SPD_COL_MAG := Color(1.0, 0.36, 0.72, 1.0)

var _speedline_ring: SpeedlineRing = null
var _minimap_overlay: MinimapOverlay = null
var _edge_indicator_overlay: EdgeIndicatorOverlay = null
var _spd_label: Label = null
var _last_spd_int: int = -1
var _spd_tier: int = 0
var _spd_pop_scale: float = 1.0
var _cached_horiz_spd: float = 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()

	_speedline_ring = SpeedlineRing.new()
	_speedline_ring.name = "SpeedlineRing"
	add_child(_speedline_ring)
	move_child(_speedline_ring, 0)

	_edge_indicator_overlay = EdgeIndicatorOverlay.new()
	_edge_indicator_overlay.name = "EdgeIndicatorOverlay"
	add_child(_edge_indicator_overlay)

	_overlay = _ControlsOverlay.new()
	_overlay.name = "TouchOverlay"
	_overlay.host = self
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	_build_xp_bar()
	_build_stats_badge()
	_build_top_center_hud()
	_build_shrine_and_toast_hud()
	_build_top_right_buttons()

	_minimap_overlay = MinimapOverlay.new()
	_minimap_overlay.name = "MinimapOverlay"
	_minimap_overlay.set_north_up(_minimap_north_up)
	add_child(_minimap_overlay)

	_build_settings_overlay()
	_build_level_up_overlay()
	_build_game_over_overlay()
	_build_stage_clear_overlay()
	_build_meta_hub_overlay()

	var hud_theme := Theme.new()
	var fredoka_font: Font = null
	if ResourceLoader.exists("res://assets/fonts/Fredoka-SemiBold.ttf"):
		fredoka_font = load("res://assets/fonts/Fredoka-SemiBold.ttf") as Font
	elif ResourceLoader.exists("res://assets/fonts/Fredoka-Bold.ttf"):
		fredoka_font = load("res://assets/fonts/Fredoka-Bold.ttf") as Font
	if fredoka_font != null:
		hud_theme.default_font = fredoka_font
	for child: Node in get_children():
		if child is Control:
			(child as Control).theme = hud_theme

	_layout_hud()
	_update_stats_text()
	_update_health_visual()
	_update_kills_text()
	_update_timer_text()
	_update_gold_text()
	_update_xp_visual()
	_sync_settings_ui()

	var vp: Viewport = get_viewport()
	if vp != null:
		vp.size_changed.connect(_on_viewport_size_changed)


func _exit_tree() -> void:
	if _settings_open and get_tree() != null:
		get_tree().paused = false
	_settings_open = false


func _on_viewport_size_changed() -> void:
	_layout_hud()
	if _overlay != null:
		_overlay.queue_redraw()


func set_player_ref(player_node: Node3D, cam: Camera3D) -> void:
	_tracked_player = player_node
	_tracked_camera = cam
	_apply_settings_to_player()
	_update_spd_text(true)
	if _overlay != null:
		_overlay.queue_redraw()


func on_sticky_slide_disarmed() -> void:
	if not _sticky_slide_active:
		return
	_sticky_slide_active = false
	_emit_slide_if_changed(_slide_key_held)
	if _overlay != null:
		_overlay.queue_redraw()


func _apply_settings_to_player() -> void:
	if _tracked_player == null:
		return
	if _tracked_player.has_method("get_camera_juice"):
		var juice: Variant = _tracked_player.call("get_camera_juice")
		if juice != null:
			juice.tilt_scale = _motion_comfort_scale
			juice.fov_boost_scale = _dynamic_fov_scale
	if _tracked_player.has_method("get_camera_rig"):
		var rig: Variant = _tracked_player.call("get_camera_rig")
		if rig != null and rig.has_method("set_distance_scale"):
			rig.call("set_distance_scale", _cam_dist_scale)
	if _tracked_player.has_method("set_sticky_slide_enabled"):
		_tracked_player.call("set_sticky_slide_enabled", _sticky_slide_enabled)
	if _tracked_player.has_method("set_auto_bhop_enabled"):
		_tracked_player.call("set_auto_bhop_enabled", _auto_bhop_enabled)


func load_settings() -> float:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		err = cfg.load(LEGACY_SETTINGS_PATH)
	if err == OK:
		var raw_val: Variant = cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_SCALE, CONTROLS_SCALE_DEFAULT)
		_controls_scale = _quantize_controls_scale(float(raw_val))
		_motion_comfort_scale = _quantize_pct_step(float(cfg.get_value(COMFORT_SECTION, SETTINGS_KEY_MOTION_COMFORT, 1.0)))
		_dynamic_fov_scale = _quantize_pct_step(float(cfg.get_value(COMFORT_SECTION, SETTINGS_KEY_DYNAMIC_FOV, 1.0)))
		_sticky_slide_enabled = bool(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_STICKY_SLIDE, true))
		_auto_bhop_enabled = bool(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_AUTO_BHOP, true))
		_minimap_north_up = bool(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_MINIMAP_NORTH_UP, false))
		_speedlines_enabled = bool(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_SPEEDLINES, true))
		_cam_dist_scale = clampf(float(cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_CAM_DIST_SCALE, CAM_DIST_MED)), 0.80, 1.30)
		_music_volume = clampf(float(cfg.get_value(AUDIO_SECTION, SETTINGS_KEY_MUSIC_VOL, MUSIC_VOL_DEFAULT)), 0.0, 1.0)
		_sfx_volume = clampf(float(cfg.get_value(AUDIO_SECTION, SETTINGS_KEY_SFX_VOL, SFX_VOL_DEFAULT)), 0.0, 1.0)
	else:
		_controls_scale = CONTROLS_SCALE_DEFAULT
		_motion_comfort_scale = 1.0
		_dynamic_fov_scale = 1.0
		_sticky_slide_enabled = true
		_auto_bhop_enabled = true
		_minimap_north_up = false
		_speedlines_enabled = true
		_cam_dist_scale = CAM_DIST_MED
		_music_volume = MUSIC_VOL_DEFAULT
		_sfx_volume = SFX_VOL_DEFAULT
	if _minimap_overlay != null:
		_minimap_overlay.set_north_up(_minimap_north_up)
	if _speedline_ring != null:
		_speedline_ring.set_enabled(_speedlines_enabled)
	_apply_settings_to_player()
	_sync_settings_ui()
	return _controls_scale


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	# Preserve any future keys in the same settings file.
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_SCALE, _controls_scale)
	cfg.set_value(COMFORT_SECTION, SETTINGS_KEY_MOTION_COMFORT, _motion_comfort_scale)
	cfg.set_value(COMFORT_SECTION, SETTINGS_KEY_DYNAMIC_FOV, _dynamic_fov_scale)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_STICKY_SLIDE, _sticky_slide_enabled)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_AUTO_BHOP, _auto_bhop_enabled)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_MINIMAP_NORTH_UP, _minimap_north_up)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_SPEEDLINES, _speedlines_enabled)
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_CAM_DIST_SCALE, _cam_dist_scale)
	cfg.set_value(AUDIO_SECTION, SETTINGS_KEY_MUSIC_VOL, _music_volume)
	cfg.set_value(AUDIO_SECTION, SETTINGS_KEY_SFX_VOL, _sfx_volume)
	return TouchLayoutManager.save_config_atomic(cfg, SETTINGS_PATH)


func get_music_volume() -> float:
	return _music_volume


func get_sfx_volume() -> float:
	return _sfx_volume


func set_music_volume(val: float, persist: bool = true) -> void:
	_music_volume = clampf(roundf(val * 100.0) / 100.0, 0.0, 1.0)
	_sync_settings_ui()
	music_volume_changed.emit(_music_volume)
	if persist:
		save_settings()


func set_sfx_volume(val: float, persist: bool = true) -> void:
	_sfx_volume = clampf(roundf(val * 100.0) / 100.0, 0.0, 1.0)
	_sync_settings_ui()
	sfx_volume_changed.emit(_sfx_volume)
	if persist:
		save_settings()


func _quantize_pct_step(value: float) -> float:
	if value <= 0.25:
		return 0.0
	if value <= 0.75:
		return 0.5
	return 1.0


func set_motion_comfort_scale(value: float, persist: bool = true) -> void:
	var q: float = _quantize_pct_step(value)
	_motion_comfort_scale = q
	if _tracked_player != null and _tracked_player.has_method("get_camera_juice"):
		var juice: Variant = _tracked_player.call("get_camera_juice")
		if juice != null:
			juice.tilt_scale = q
	if persist:
		save_settings()
	_sync_settings_ui()
	motion_comfort_changed.emit(q)


func set_dynamic_fov_scale(value: float, persist: bool = true) -> void:
	var q: float = _quantize_pct_step(value)
	_dynamic_fov_scale = q
	if _tracked_player != null and _tracked_player.has_method("get_camera_juice"):
		var juice: Variant = _tracked_player.call("get_camera_juice")
		if juice != null:
			juice.fov_boost_scale = q
	if persist:
		save_settings()
	_sync_settings_ui()
	dynamic_fov_changed.emit(q)


func set_sticky_slide_enabled(enabled: bool, persist: bool = true) -> void:
	_sticky_slide_enabled = enabled
	if not enabled and _sticky_slide_active:
		_sticky_slide_active = false
		_emit_slide_if_changed(_slide_id != -1 or _slide_key_held)
	if _tracked_player != null and _tracked_player.has_method("set_sticky_slide_enabled"):
		_tracked_player.call("set_sticky_slide_enabled", enabled)
	if persist:
		save_settings()
	_sync_settings_ui()
	slide_mode_changed.emit(enabled)
	if _overlay != null:
		_overlay.queue_redraw()


func set_auto_bhop_enabled(enabled: bool, persist: bool = true) -> void:
	_auto_bhop_enabled = enabled
	if _tracked_player != null and _tracked_player.has_method("set_auto_bhop_enabled"):
		_tracked_player.call("set_auto_bhop_enabled", enabled)
	if persist:
		save_settings()
	_sync_settings_ui()
	auto_bhop_changed.emit(enabled)


func set_minimap_north_up(north_up: bool, persist: bool = true) -> void:
	_minimap_north_up = north_up
	if _minimap_overlay != null:
		_minimap_overlay.set_north_up(north_up)
	if persist:
		save_settings()
	_sync_settings_ui()


func set_speedlines_enabled(enabled: bool, persist: bool = true) -> void:
	_speedlines_enabled = enabled
	if _speedline_ring != null:
		_speedline_ring.set_enabled(enabled)
	if persist:
		save_settings()
	_sync_settings_ui()


func set_camera_distance_scale(dist_scale: float, persist: bool = true) -> void:
	_cam_dist_scale = clampf(dist_scale, 0.80, 1.30)
	_apply_settings_to_player()
	if persist:
		save_settings()
	_sync_settings_ui()


func get_controls_scale() -> float:
	return _controls_scale


func set_controls_scale(value: float, persist: bool = true) -> void:
	var clamped: float = _quantize_controls_scale(value)
	var changed: bool = absf(clamped - _controls_scale) > 0.0001
	_controls_scale = clamped
	if persist:
		save_settings()
	_sync_settings_ui()
	_layout_hud()
	if _overlay != null:
		_overlay.queue_redraw()
	if changed:
		controls_scale_changed.emit(_controls_scale)


func get_device_base_scale() -> float:
	_device_base_scale = _compute_device_base_scale(_get_viewport_size())
	return _device_base_scale


func get_effective_scale() -> float:
	return _controls_scale


func get_stick_radius() -> float:
	return TouchLayoutManager.dp_clamped_cpx(_overlay, JOY_DP, JOY_MIN_H_FRAC, JOY_MAX_H_FRAC) * 0.5 * _controls_scale


func get_stick_nub_radius() -> float:
	return get_stick_radius() * (28.0 / 68.0)


func get_stick_home_center(vp_size: Vector2) -> Vector2:
	var insets: Vector4 = _get_safe_insets()
	var r: float = get_stick_radius()
	return Vector2(
		insets.x + BASE_STICK_MARGIN_LEFT + r,
		vp_size.y - insets.w - BASE_STICK_MARGIN_BOTTOM - r
	)


func get_stick_visual_rect(vp_size: Vector2) -> Rect2:
	var c: Vector2 = get_stick_home_center(vp_size)
	var r: float = get_stick_radius()
	return Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0)


func get_jump_radius() -> float:
	return TouchLayoutManager.dp_clamped_cpx(_overlay, JUMP_DP, JUMP_MIN_H_FRAC, JUMP_MAX_H_FRAC) * 0.5 * _controls_scale


func get_jump_hit_radius() -> float:
	return get_jump_radius() * BUTTON_HIT_MULT


func get_jump_center(vp_size: Vector2) -> Vector2:
	return _get_jump_center(vp_size)


func get_jump_visual_rect(vp_size: Vector2) -> Rect2:
	var c: Vector2 = _get_jump_center(vp_size)
	var r: float = get_jump_radius()
	return Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0)


func get_slide_radius() -> float:
	return TouchLayoutManager.dp_clamped_cpx(_overlay, SLIDE_DP, SLIDE_MIN_H_FRAC, SLIDE_MAX_H_FRAC) * 0.5 * _controls_scale


func get_slide_hit_radius() -> float:
	return get_slide_radius() * BUTTON_HIT_MULT


func get_slide_center(vp_size: Vector2) -> Vector2:
	return _get_slide_center(vp_size)


func get_slide_visual_rect(vp_size: Vector2) -> Rect2:
	var c: Vector2 = _get_slide_center(vp_size)
	var r: float = get_slide_radius()
	return Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0)


func is_settings_open() -> bool:
	return _settings_open


func open_settings() -> void:
	if _settings_open or _game_over_active or _stage_clear_active or _level_up_active or _meta_hub_active:
		return
	_settings_open = true
	reset_touch_state()
	if get_tree() != null:
		get_tree().paused = true
	if _burst_button != null:
		_burst_button.disabled = true
	_sync_settings_ui()
	_layout_hud()
	if _settings_root != null:
		_settings_root.visible = true
	if _overlay != null:
		_overlay.queue_redraw()


func close_settings() -> void:
	if not _settings_open:
		return
	_settings_open = false
	if _settings_root != null:
		_settings_root.visible = false
	if get_tree() != null:
		get_tree().paused = false
	if _burst_button != null and not _game_over_active and not _level_up_active:
		_burst_button.disabled = false
	settings_closed.emit()
	if _overlay != null:
		_overlay.queue_redraw()


func _quantize_controls_scale(value: float) -> float:
	var clamped: float = clampf(value, CONTROLS_SCALE_MIN, CONTROLS_SCALE_MAX)
	return snappedf(clamped, CONTROLS_SCALE_STEP)


func _compute_device_base_scale(vp_size: Vector2) -> float:
	var dpi: int = DisplayServer.screen_get_dpi()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if dpi >= MIN_TRUSTED_DPI and win_size.x > 0 and win_size.y > 0:
		var physical_width_in: float = float(maxi(win_size.x, win_size.y)) / float(dpi)
		return PHONE_BASE_SCALE if physical_width_in <= PHONE_MAX_PHYSICAL_WIDTH_INCHES else TABLET_BASE_SCALE
	var aspect: float = vp_size.x / maxf(vp_size.y, 1.0)
	return PHONE_BASE_SCALE if aspect >= PHONE_ASPECT_THRESHOLD else TABLET_BASE_SCALE


func set_hud_stats(enemy_count: int, kills: int) -> void:
	_enemy_count = enemy_count
	if kills != _kills:
		_kills = kills
		_update_kills_text()


func set_run_timer(elapsed_seconds: float) -> void:
	var clamped: float = maxf(elapsed_seconds, 0.0)
	if int(floor(clamped)) != int(floor(_run_time_sec)) or clamped == 0.0:
		_run_time_sec = clamped
		_update_timer_text()
	else:
		_run_time_sec = clamped


func set_gold(amount: int) -> void:
	var clamped: int = maxi(amount, 0)
	if clamped != _gold:
		_gold = clamped
		_update_gold_text()
		if _level_up_active and not _modal_is_shrine:
			_update_modal_action_buttons()


func set_next_chest_cost(cost: int) -> void:
	var clamped: int = maxi(cost, 0)
	if clamped != _next_chest_cost:
		_next_chest_cost = clamped
		_update_gold_text()


func set_shrine_progress(active: bool, progress: float) -> void:
	if _shrine_bar_panel == null:
		return
	_shrine_bar_panel.visible = active and not _game_over_active and not _stage_clear_active and not _level_up_active
	if active:
		var clamped: float = clampf(progress, 0.0, 1.0)
		if _shrine_bar_fill != null:
			_shrine_bar_fill.anchor_right = clamped
		if _shrine_bar_label != null:
			_shrine_bar_label.text = "CHARGING SHRINE  %d%%" % int(round(clamped * 100.0))


func show_toast(message: String, accent_color: Color = Color(1.0, 0.86, 0.28), duration: float = TOAST_DURATION) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	_toast_label.text = message
	_toast_label.add_theme_color_override("font_color", accent_color.lightened(0.28))
	var sb := _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.90)
	_toast_panel.visible = true
	_toast_timer = maxf(duration, 0.2)
	_layout_hud()


func hide_toast() -> void:
	_toast_timer = 0.0
	if _toast_panel != null:
		_toast_panel.visible = false


func show_event_banner(text: String, color: Color = Color(1.0, 0.36, 0.24), duration: float = 3.5) -> void:
	if _event_banner_panel == null or _event_banner_label == null:
		return
	_event_banner_label.text = text
	_event_banner_label.add_theme_color_override("font_color", color.lightened(0.32))
	var sb := _event_banner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = Color(color.r, color.g, color.b, 0.94)
		sb.bg_color = Color(color.r * 0.14, color.g * 0.10, color.b * 0.12, 0.92)
	_event_banner_panel.visible = not _game_over_active and not _stage_clear_active
	_event_banner_timer = maxf(duration, 0.3)
	_layout_hud()


func hide_event_banner() -> void:
	_event_banner_timer = 0.0
	if _event_banner_panel != null:
		_event_banner_panel.visible = false


func set_interact_prompt(active: bool, label: String = "", accent_color: Color = Color(1.0, 0.36, 0.26)) -> void:
	var show_btn: bool = active and (label != "") and not _game_over_active and not _stage_clear_active and not _level_up_active and not _settings_open
	var changed: bool = (show_btn != _interact_active) or (show_btn and label != _interact_last_label) or (show_btn and not accent_color.is_equal_approx(_interact_last_accent))
	if not changed:
		return
	_interact_active = show_btn
	_interact_last_label = label
	_interact_last_accent = accent_color
	if _interact_button == null:
		return
	_interact_button.visible = show_btn
	if show_btn:
		_interact_button.text = label
		var sb_n := _interact_button.get_theme_stylebox("normal") as StyleBoxFlat
		if sb_n != null:
			sb_n.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.96)
			sb_n.bg_color = Color(accent_color.r * 0.22 + 0.05, accent_color.g * 0.18 + 0.05, accent_color.b * 0.20 + 0.07, 0.92)
		var sb_p := _interact_button.get_theme_stylebox("pressed") as StyleBoxFlat
		if sb_p != null:
			sb_p.border_color = accent_color.lightened(0.28)
			sb_p.bg_color = Color(accent_color.r * 0.48 + 0.08, accent_color.g * 0.40 + 0.08, accent_color.b * 0.42 + 0.10, 0.98)
		_layout_hud()


const REAR_ARC_SEGMENTS: int = 9

var _shield: float = 0.0
var _max_shield: float = 0.0
var _overheal: float = 0.0
var _max_overheal: float = 0.0
var _overheal_bar_fill: ColorRect
var _shield_bar_fill: ColorRect
var _rear_threat_angles := PackedFloat32Array()
var _rear_threat_urgencies := PackedFloat32Array()
var _rear_threat_count: int = 0
var _rear_arc_pts := PackedVector2Array()


func set_health(current_hp: float, max_hp_value: float) -> void:
	_hp = maxf(current_hp, 0.0)
	_max_hp = maxf(max_hp_value, 1.0)
	_update_health_visual()


func set_overheal(current: float, max_val: float) -> void:
	_overheal = maxf(current, 0.0)
	_max_overheal = maxf(max_val, 0.0)
	_update_health_visual()


func set_shield(current: float, max_val: float) -> void:
	_shield = maxf(current, 0.0)
	_max_shield = maxf(max_val, 0.0)
	_update_health_visual()


func set_rear_threats(angles: PackedFloat32Array, urgencies: PackedFloat32Array, count: int) -> void:
	if _rear_threat_angles.size() < 4:
		_rear_threat_angles.resize(4)
		_rear_threat_urgencies.resize(4)
	if _rear_arc_pts.size() < REAR_ARC_SEGMENTS:
		_rear_arc_pts.resize(REAR_ARC_SEGMENTS)
	var clamped: int = mini(count, mini(4, mini(angles.size(), urgencies.size())))
	var changed: bool = clamped != _rear_threat_count
	_rear_threat_count = clamped
	for i: int in range(clamped):
		if absf(_rear_threat_angles[i] - angles[i]) > 0.01 or absf(_rear_threat_urgencies[i] - urgencies[i]) > 0.01:
			changed = true
		_rear_threat_angles[i] = angles[i]
		_rear_threat_urgencies[i] = urgencies[i]
	if (changed or clamped > 0) and _overlay != null:
		_overlay.queue_redraw()


func set_kills(kills: int) -> void:
	_kills = kills
	_update_kills_text()


func set_xp(level: int, current_xp: int, xp_to_next: int) -> void:
	_level = maxi(level, 1)
	_xp = maxi(current_xp, 0)
	_xp_to_next = maxi(xp_to_next, 1)
	_update_xp_visual()


func trigger_damage_flash() -> void:
	_damage_flash_timer = DAMAGE_FLASH_DURATION
	if _overlay != null:
		_overlay.queue_redraw()


func reset_touch_state() -> void:
	_joy_id = -1
	_cam_id = -1
	_jump_id = -1
	_jump_drag_mm = Vector2.ZERO
	_jump_slop_passed = false
	_slide_id = -1
	_slide_drag_mm = Vector2.ZERO
	_slide_slop_passed = false
	_sticky_slide_active = false
	_slide_key_held = false
	_joy_output = Vector2.ZERO
	_jump_flash_timer = 0.0
	_rear_threat_count = 0
	_emit_move_if_changed(Vector2.ZERO)
	_emit_slide_if_changed(false)
	jump_held_changed.emit(false)
	if _overlay != null:
		_overlay.queue_redraw()


func set_miniboss_bar(
	active: bool,
	boss_name: String,
	hp: float,
	max_hp: float,
	shield: float = 0.0,
	max_shield: float = 0.0
) -> void:
	if _miniboss_bar_container == null:
		return
	var show_bar: bool = active and (not _game_over_active) and (not _stage_clear_active)
	if _miniboss_bar_container.visible != show_bar:
		_miniboss_bar_container.visible = show_bar
	if not show_bar:
		return
	if _miniboss_name_label != null and _miniboss_name_label.text != boss_name:
		_miniboss_name_label.text = boss_name
	var hp_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	if _miniboss_bar_fill != null:
		_miniboss_bar_fill.anchor_right = hp_ratio
	if _miniboss_shield_fill != null:
		var has_sh: bool = max_shield > 0.0 and shield > 0.0
		_miniboss_shield_fill.visible = has_sh
		if has_sh:
			_miniboss_shield_fill.anchor_right = clampf(shield / max_shield, 0.0, 1.0)


func show_level_up(choices: Array[Dictionary], action_costs: Dictionary = {}) -> void:
	_action_refresh_cost = int(action_costs.get("refresh_cost", 0))
	_action_banish_cost = int(action_costs.get("banish_cost", 0))
	_action_skip_cost = int(action_costs.get("skip_cost", 0))
	if action_costs.has("gold"):
		_gold = maxi(int(action_costs["gold"]), 0)
	_open_card_modal(choices, false, "LEVEL UP!", "Choose an upgrade", Color(1.0, 0.88, 0.28, 1.0), "level_up")


func redeal_level_up_cards(choices: Array[Dictionary], action_costs: Dictionary = {}) -> void:
	if not _level_up_active or (_modal_mode != "level_up" and _modal_mode != "moai"):
		return
	if action_costs.has("refresh_cost"):
		_action_refresh_cost = int(action_costs["refresh_cost"])
	if action_costs.has("banish_cost"):
		_action_banish_cost = int(action_costs["banish_cost"])
	if action_costs.has("skip_cost"):
		_action_skip_cost = int(action_costs["skip_cost"])
	if action_costs.has("gold"):
		_gold = maxi(int(action_costs["gold"]), 0)
	_banish_mode_active = false
	_populate_modal_cards(choices, _modal_mode == "moai")
	_update_modal_action_buttons()
	_modal_open_ms = Time.get_ticks_msec()
	_modal_lock_active = true
	_apply_modal_card_borders(1.0)


func show_shrine_buff_modal(choices: Array[Dictionary]) -> void:
	_open_card_modal(choices, true, "SHRINE BLESSING!", "Choose a permanent run buff", Color(0.36, 0.94, 1.0, 1.0), "shrine")


func show_moai_modal(choices: Array[Dictionary], action_costs: Dictionary = {}, is_golden: bool = false) -> void:
	_action_refresh_cost = int(action_costs.get("refresh_cost", 0))
	_action_banish_cost = int(action_costs.get("banish_cost", 0))
	_action_skip_cost = int(action_costs.get("skip_cost", 0))
	if action_costs.has("gold"):
		_gold = maxi(int(action_costs["gold"]), 0)
	var title: String = "GOLDEN MOAI!" if is_golden else "MOAI SHRINE!"
	var sub: String = "Pick 1 FREE Legendary item" if is_golden else "Pick 1 FREE item"
	var col: Color = Color(1.0, 0.84, 0.24, 1.0) if is_golden else Color(0.24, 0.92, 0.82, 1.0)
	_open_card_modal(choices, true, title, sub, col, "moai")


func show_shady_guy_modal(choices: Array[Dictionary], vendor_rarity: int) -> void:
	var rname: String = BuildTypes.get_rarity_name(vendor_rarity).to_upper()
	_open_card_modal(choices, true, "SHADY GUY (%s)" % rname, "Gold: %dG  •  Buy items or close" % _gold, Color(1.0, 0.92, 0.62, 1.0), "shady_guy")


func show_microwave_modal(choices: Array[Dictionary], chest_cost: int, uses_left: int, rarity_name: String) -> void:
	var sub: String = "Cost: %dG  •  %d use%s left  •  Trades 1 other %s item" % [chest_cost, uses_left, "" if uses_left == 1 else "s", rarity_name]
	_open_card_modal(choices, true, "MICROWAVE (%s)" % rarity_name.to_upper(), sub, Color(0.56, 1.0, 0.26, 1.0), "microwave")


func _populate_modal_cards(choices: Array[Dictionary], is_shrine: bool) -> void:
	_modal_card_buttons.clear()
	_modal_card_borders.clear()
	_modal_card_rarity_colors.clear()
	_modal_card_tap_labels.clear()
	if _level_up_cards_box == null:
		return
	for child: Node in _level_up_cards_box.get_children():
		_level_up_cards_box.remove_child(child)
		child.queue_free()
	for i: int in range(choices.size()):
		var card: Control = _create_upgrade_card(choices[i], is_shrine, i)
		_level_up_cards_box.add_child(card)


func _open_card_modal(choices: Array[Dictionary], is_shrine: bool, title_text: String, sub_text: String, header_color: Color, mode: String = "") -> void:
	if _game_over_active or _stage_clear_active:
		return
	if _settings_open:
		close_settings()
	if _inspect_open:
		close_build_inspect()
	_level_up_active = true
	_modal_is_shrine = is_shrine
	_modal_mode = mode if mode != "" else ("shrine" if is_shrine else "level_up")
	_banish_mode_active = false
	set_interact_prompt(false)
	reset_touch_state()
	if _shrine_bar_panel != null:
		_shrine_bar_panel.visible = false
	if _burst_button != null:
		_burst_button.disabled = true
	if _settings_button != null:
		_settings_button.disabled = true
	if _level_up_header != null:
		_level_up_header.text = title_text
		_level_up_header.add_theme_color_override("font_color", header_color)
	if _level_up_sub != null:
		_level_up_sub.text = sub_text
	_populate_modal_cards(choices, is_shrine)
	if _level_up_actions_row != null:
		var show_row: bool = _modal_mode != "shrine"
		_level_up_actions_row.visible = show_row
		if _refresh_btn != null:
			_refresh_btn.visible = _modal_mode == "level_up" or _modal_mode == "moai"
		if _banish_btn != null:
			_banish_btn.visible = _modal_mode == "level_up"
		if _skip_btn != null:
			_skip_btn.visible = _modal_mode == "level_up" or _modal_mode == "moai"
		if _modal_close_btn != null:
			_modal_close_btn.visible = _modal_mode == "shady_guy" or _modal_mode == "microwave"
	if _modal_mode == "level_up" or _modal_mode == "moai":
		_update_modal_action_buttons()
	_modal_open_ms = Time.get_ticks_msec()
	_modal_lock_active = true
	_apply_modal_card_borders(1.0)
	if _level_up_root != null:
		_level_up_root.visible = true
	if _overlay != null:
		_overlay.queue_redraw()


func hide_level_up() -> void:
	_level_up_active = false
	_modal_is_shrine = false
	_modal_mode = "level_up"
	_banish_mode_active = false
	_modal_lock_active = false
	if _level_up_root != null:
		_level_up_root.visible = false
	if _burst_button != null and not _game_over_active and not _stage_clear_active and not _settings_open and not _inspect_open:
		_burst_button.disabled = false
	if _settings_button != null and not _game_over_active and not _stage_clear_active and not _inspect_open:
		_settings_button.disabled = false
	if _overlay != null:
		_overlay.queue_redraw()


func hide_shrine_buff_modal() -> void:
	hide_level_up()


func is_card_modal_open() -> bool:
	return _level_up_active or (_level_up_root != null and _level_up_root.visible)


func _format_meta_summary_text(meta_summary: Dictionary) -> String:
	if meta_summary.is_empty():
		return ""
	var lines: PackedStringArray = PackedStringArray()
	var silver_total: int = int(meta_summary.get("silver_earned", 0))
	var run_s: int = int(meta_summary.get("run_silver", 0))
	var quest_s: int = int(meta_summary.get("quest_silver", 0))
	var chal_m: float = float(meta_summary.get("challenge_mult", 1.0))
	lines.append("+%d Silver Earned  (Run %d + Quests %d  •  %.1f×)" % [silver_total, run_s, quest_s, chal_m])

	var new_q: Array = meta_summary.get("new_quests", [])
	if not new_q.is_empty():
		var q_names: PackedStringArray = PackedStringArray()
		for qid_v: Variant in new_q:
			var qid: StringName = StringName(str(qid_v))
			var qd: Dictionary = _meta.get_quest(qid) if _meta != null else {}
			q_names.append(str(qd.get("title", String(qid))))
		lines.append("Quests Completed: %s" % ", ".join(q_names))

	var unlock_parts: PackedStringArray = PackedStringArray()
	for hid_v: Variant in meta_summary.get("new_heroes", []):
		var hd: Dictionary = HeroCatalog.get_hero(StringName(str(hid_v)))
		unlock_parts.append("Hero: %s" % str(hd.get("display_name", str(hid_v))))
	for tid_v: Variant in meta_summary.get("new_tomes", []):
		var td: TomeData = BuildCatalog.get_tome(StringName(str(tid_v)))
		unlock_parts.append("Tome: %s" % (td.display_name if td != null else str(tid_v)))
	if not unlock_parts.is_empty():
		lines.append("New Unlocks: %s" % ", ".join(unlock_parts))
	return "\n".join(lines)


func show_game_over(final_kills: int, meta_summary: Dictionary = {}) -> void:
	if _settings_open:
		close_settings()
	_game_over_active = true
	_kills = final_kills
	hide_level_up()
	hide_toast()
	hide_event_banner()
	set_interact_prompt(false)
	if _shrine_bar_panel != null:
		_shrine_bar_panel.visible = false
	reset_touch_state()

	if _game_over_kills_label != null:
		_game_over_kills_label.text = "Level %d  •  %s  •  Kills: %d  •  %dG" % [
			_level,
			_format_time(_run_time_sec),
			final_kills,
			_gold,
		]
	if _game_over_meta_label != null:
		var m_txt: String = _format_meta_summary_text(meta_summary)
		_game_over_meta_label.text = m_txt
		_game_over_meta_label.visible = (m_txt != "")
	if _game_over_root != null:
		_game_over_root.visible = true
	if _burst_button != null:
		_burst_button.disabled = true
	if _settings_button != null:
		_settings_button.disabled = true
	if _overlay != null:
		_overlay.queue_redraw()


func hide_game_over() -> void:
	_game_over_active = false
	_damage_flash_timer = 0.0
	hide_toast()
	hide_event_banner()
	if _shrine_bar_panel != null:
		_shrine_bar_panel.visible = false
	if _game_over_root != null:
		_game_over_root.visible = false
	if _burst_button != null and not _level_up_active and not _stage_clear_active and not _settings_open and not _meta_hub_active:
		_burst_button.disabled = false
	if _settings_button != null and not _level_up_active and not _stage_clear_active and not _meta_hub_active:
		_settings_button.disabled = false
	if _overlay != null:
		_overlay.queue_redraw()


func show_stage_clear(stats: Dictionary) -> void:
	if _settings_open:
		close_settings()
	_stage_clear_active = true
	hide_level_up()
	hide_toast()
	hide_event_banner()
	set_interact_prompt(false)
	if _shrine_bar_panel != null:
		_shrine_bar_panel.visible = false
	if _miniboss_bar_container != null:
		_miniboss_bar_container.visible = false
	reset_touch_state()

	var time_s: float = float(stats.get("time_sec", _run_time_sec))
	var lv: int = int(stats.get("level", _level))
	var kills_v: int = int(stats.get("kills", _kills))
	var gold_v: int = int(stats.get("gold", _gold))
	var curses_v: int = int(stats.get("boss_curses", 0))
	if _stage_clear_stats_label != null:
		_stage_clear_stats_label.text = "Time: %s  •  Level %d\nKills: %d  •  Gold: %dG\nBoss Curses Cleared: %d" % [
			_format_time(time_s),
			lv,
			kills_v,
			gold_v,
			curses_v,
		]
	if _stage_clear_meta_label != null:
		var m_dict: Dictionary = stats.get("meta_summary", {})
		var m_txt: String = _format_meta_summary_text(m_dict)
		_stage_clear_meta_label.text = m_txt
		_stage_clear_meta_label.visible = (m_txt != "")
	if _stage_clear_root != null:
		_stage_clear_root.visible = true
	if _burst_button != null:
		_burst_button.disabled = true
	if _settings_button != null:
		_settings_button.disabled = true
	if _overlay != null:
		_overlay.queue_redraw()


func hide_stage_clear() -> void:
	_stage_clear_active = false
	if _stage_clear_root != null:
		_stage_clear_root.visible = false
	if _burst_button != null and not _game_over_active and not _level_up_active and not _settings_open and not _meta_hub_active:
		_burst_button.disabled = false
	if _settings_button != null and not _game_over_active and not _level_up_active and not _meta_hub_active:
		_settings_button.disabled = false
	if _overlay != null:
		_overlay.queue_redraw()


func _build_xp_bar() -> void:
	_xp_bar_root = Control.new()
	_xp_bar_root.name = "XpBarRoot"
	_xp_bar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.08, 0.13, 0.84)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_xp_bar_root.add_child(bg)

	_xp_bar_fill = ColorRect.new()
	_xp_bar_fill.color = Color(0.18, 0.86, 1.0, 0.94)
	_xp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar_fill.anchor_left = 0.0
	_xp_bar_fill.anchor_top = 0.0
	_xp_bar_fill.anchor_right = 0.0
	_xp_bar_fill.anchor_bottom = 1.0
	_xp_bar_root.add_child(_xp_bar_fill)

	var bottom_line := ColorRect.new()
	bottom_line.color = Color(1.0, 1.0, 1.0, 0.22)
	bottom_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_line.anchor_left = 0.0
	bottom_line.anchor_top = 1.0
	bottom_line.anchor_right = 1.0
	bottom_line.anchor_bottom = 1.0
	bottom_line.offset_top = -1.0
	_xp_bar_root.add_child(bottom_line)

	_xp_value_label = Label.new()
	_xp_value_label.name = "XpValueLabel"
	_xp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_value_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_xp_value_label.offset_top = 2.0
	_xp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_value_label.add_theme_font_size_override("font_size", 13)
	_xp_value_label.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 0.96))
	_xp_value_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.78))
	_xp_value_label.add_theme_constant_override("shadow_offset_x", 1)
	_xp_value_label.add_theme_constant_override("shadow_offset_y", 1)
	_xp_bar_root.add_child(_xp_value_label)

	_xp_level_badge = PanelContainer.new()
	_xp_level_badge.name = "LevelBadge"
	_xp_level_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.08, 0.14, 0.22, 0.96)
	badge_style.border_color = Color(0.32, 0.90, 1.0, 0.90)
	badge_style.border_width_right = 2
	badge_style.border_width_bottom = 1
	badge_style.content_margin_left = 14.0
	badge_style.content_margin_right = 14.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	_xp_level_badge.add_theme_stylebox_override("panel", badge_style)

	_xp_level_label = Label.new()
	_xp_level_label.text = "LV 1"
	_xp_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_level_label.add_theme_font_size_override("font_size", 14)
	_xp_level_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34, 1.0))
	_xp_level_badge.add_child(_xp_level_label)

	_xp_bar_root.add_child(_xp_level_badge)
	add_child(_xp_bar_root)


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

	var row := HBoxContainer.new()
	row.name = "StatsRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_stats_panel.add_child(row)

	_stats_label = Label.new()
	_stats_label.name = "StatsLabel"
	_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_label.add_theme_font_size_override("font_size", 16)
	_stats_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.95))
	row.add_child(_stats_label)

	_spd_label = Label.new()
	_spd_label.name = "SpdLabel"
	_spd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spd_label.custom_minimum_size = Vector2(74.0, 22.0)
	_spd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_spd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_spd_label.clip_text = true
	_spd_label.resize_font_to_fit = true
	_spd_label.minimum_font_size = 11
	_spd_label.maximum_font_size = 18
	_spd_label.add_theme_font_size_override("font_size", 16)
	_spd_label.add_theme_color_override("font_color", SPD_COL_WHITE)
	_spd_label.pivot_offset = Vector2(37.0, 11.0)
	_spd_label.text = "SPD 0"
	row.add_child(_spd_label)

	add_child(_stats_panel)
	_build_4x2_build_grid()


func _build_4x2_build_grid() -> void:
	_build_grid_panel = PanelContainer.new()
	_build_grid_panel.name = "BuildSlotsGrid"
	_build_grid_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var gstyle := StyleBoxFlat.new()
	gstyle.bg_color = Color(0.05, 0.08, 0.12, 0.56)
	gstyle.set_corner_radius_all(8)
	gstyle.border_color = Color(1.0, 1.0, 1.0, 0.12)
	gstyle.set_border_width_all(1)
	gstyle.content_margin_left = 5.0
	gstyle.content_margin_right = 5.0
	gstyle.content_margin_top = 4.0
	gstyle.content_margin_bottom = 4.0
	_build_grid_panel.add_theme_stylebox_override("panel", gstyle)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_build_grid_panel.add_child(grid)

	_build_slot_panels.clear()
	_build_slot_styles.clear()
	_build_slot_tags.clear()
	_build_slot_levels.clear()

	for idx: int in range(8):
		var slot := PanelContainer.new()
		slot.name = "BuildSlot_%d" % idx
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.custom_minimum_size = Vector2(46.0, 26.0)
		var ss := StyleBoxFlat.new()
		ss.bg_color = Color(0.10, 0.13, 0.18, 0.52)
		ss.set_corner_radius_all(5)
		ss.border_color = Color(1.0, 1.0, 1.0, 0.12)
		ss.set_border_width_all(1)
		ss.content_margin_left = 3.0
		ss.content_margin_right = 3.0
		ss.content_margin_top = 1.0
		ss.content_margin_bottom = 1.0
		slot.add_theme_stylebox_override("panel", ss)

		var svbox := VBoxContainer.new()
		svbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svbox.alignment = BoxContainer.ALIGNMENT_CENTER
		svbox.add_theme_constant_override("separation", -2)
		slot.add_child(svbox)

		var tag_lbl := Label.new()
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.add_theme_font_size_override("font_size", 9)
		tag_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.80, 0.45))
		tag_lbl.text = "—"
		svbox.add_child(tag_lbl)

		var lv_lbl := Label.new()
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv_lbl.add_theme_font_size_override("font_size", 8)
		lv_lbl.add_theme_color_override("font_color", Color(0.85, 0.90, 0.96, 0.40))
		lv_lbl.text = "W" if idx < 4 else "T"
		svbox.add_child(lv_lbl)

		grid.add_child(slot)
		_build_slot_panels.append(slot)
		_build_slot_styles.append(ss)
		_build_slot_tags.append(tag_lbl)
		_build_slot_levels.append(lv_lbl)

	add_child(_build_grid_panel)
	_build_item_strip()
	_build_inspect_drawer()


func _build_item_strip() -> void:
	_item_strip_panel = PanelContainer.new()
	_item_strip_panel.name = "ItemsStripPanel"
	_item_strip_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_item_strip_panel.clip_contents = true
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.05, 0.08, 0.12, 0.56)
	ps.set_corner_radius_all(7)
	ps.border_color = Color(1.0, 1.0, 1.0, 0.14)
	ps.set_border_width_all(1)
	ps.content_margin_left = 4.0
	ps.content_margin_right = 4.0
	ps.content_margin_top = 3.0
	ps.content_margin_bottom = 3.0
	_item_strip_panel.add_theme_stylebox_override("panel", ps)

	var strip_outer := HBoxContainer.new()
	strip_outer.name = "ItemsStripOuter"
	strip_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_outer.add_theme_constant_override("separation", 2)
	_item_strip_panel.add_child(strip_outer)

	var strip_clip := Control.new()
	strip_clip.name = "ItemsStripClip"
	strip_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_clip.clip_contents = true
	strip_outer.add_child(strip_clip)

	_item_strip_row = HBoxContainer.new()
	_item_strip_row.name = "ItemsStripRow"
	_item_strip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_strip_row.add_theme_constant_override("separation", 2)
	strip_clip.add_child(_item_strip_row)

	var more_chip := PanelContainer.new()
	more_chip.name = "ItemsStripMoreChip"
	more_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more_chip.visible = false
	var ms := StyleBoxFlat.new()
	ms.bg_color = Color(0.14, 0.18, 0.24, 0.92)
	ms.border_color = Color(0.76, 0.84, 0.96, 0.72)
	ms.set_border_width_all(1)
	ms.set_corner_radius_all(4)
	ms.content_margin_left = 3.0
	ms.content_margin_right = 3.0
	ms.content_margin_top = 1.0
	ms.content_margin_bottom = 1.0
	more_chip.add_theme_stylebox_override("panel", ms)
	var more_lbl := Label.new()
	more_lbl.name = "MoreLabel"
	more_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	more_lbl.add_theme_font_size_override("font_size", 8)
	more_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.94))
	more_chip.add_child(more_lbl)
	strip_outer.add_child(more_chip)

	var tap_btn := Button.new()
	tap_btn.name = "ItemsStripTapBtn"
	tap_btn.focus_mode = Control.FOCUS_NONE
	tap_btn.flat = true
	tap_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	tap_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	tap_btn.pressed.connect(func() -> void:
		if _game_over_active or _stage_clear_active or _level_up_active or _settings_open:
			return
		inspect_opened.emit()
	)
	_item_strip_panel.add_child(tap_btn)
	add_child(_item_strip_panel)
	set_items_strip([])


func set_items_strip(items: Array[Dictionary]) -> void:
	if _item_strip_row == null:
		return
	for child: Node in _item_strip_row.get_children():
		_item_strip_row.remove_child(child)
		child.queue_free()

	var more_chip: PanelContainer = _item_strip_panel.get_node_or_null("ItemsStripOuter/ItemsStripMoreChip") as PanelContainer if _item_strip_panel != null else null
	var more_lbl: Label = more_chip.get_node_or_null("MoreLabel") as Label if more_chip != null else null

	if items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_lbl.add_theme_font_size_override("font_size", 9)
		empty_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94, 0.70))
		empty_lbl.text = "ITEMS (0) • INSPECT"
		_item_strip_row.add_child(empty_lbl)
		if more_chip != null:
			more_chip.visible = false
		_layout_hud()
		return

	var sorted: Array[Dictionary] = items.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = int(a.get("count", 0))
		var cb: int = int(b.get("count", 0))
		if ca != cb:
			return ca > cb
		return int(a.get("rarity", 0)) > int(b.get("rarity", 0))
	)
	var shown: int = mini(sorted.size(), 6)
	for i: int in range(shown):
		var it: Dictionary = sorted[i]
		var col: Color = it.get("rarity_color", Color(0.72, 0.78, 0.86)) as Color
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(col.r * 0.20 + 0.04, col.g * 0.20 + 0.05, col.b * 0.20 + 0.07, 0.90)
		cs.border_color = Color(col.r, col.g, col.b, 0.92)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(4)
		cs.content_margin_left = 2.0
		cs.content_margin_right = 2.0
		cs.content_margin_top = 1.0
		cs.content_margin_bottom = 1.0
		chip.add_theme_stylebox_override("panel", cs)

		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", col.lightened(0.32))
		var tag: String = str(it.get("short_tag", ""))
		if tag == "":
			tag = _short_build_tag("", str(it.get("display_name", "?")))
		lbl.text = "%s×%d" % [tag, int(it.get("count", 1))]
		chip.add_child(lbl)
		_item_strip_row.add_child(chip)

	if sorted.size() > shown and more_chip != null and more_lbl != null:
		more_lbl.text = "+%d" % (sorted.size() - shown)
		more_chip.visible = true
	elif more_chip != null:
		more_chip.visible = false
	_layout_hud()


func _build_inspect_drawer() -> void:
	_inspect_root = Control.new()
	_inspect_root.name = "BuildInspectDrawer"
	_inspect_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inspect_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspect_root.visible = false

	var scrim := ColorRect.new()
	scrim.color = Color(0.03, 0.05, 0.09, 0.78)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspect_root.add_child(scrim)

	_inspect_margin = MarginContainer.new()
	_inspect_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inspect_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_inspect_root.add_child(_inspect_margin)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_inspect_margin.add_child(center)

	_inspect_panel = PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.06, 0.09, 0.14, 0.97)
	ps.border_color = Color(0.42, 0.80, 1.0, 0.78)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(14)
	ps.content_margin_left = 18.0
	ps.content_margin_right = 18.0
	ps.content_margin_top = 14.0
	ps.content_margin_bottom = 14.0
	_inspect_panel.add_theme_stylebox_override("panel", ps)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	_inspect_panel.add_child(root_vbox)

	var hdr_row := HBoxContainer.new()
	var title := Label.new()
	title.text = "BUILD INSPECT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.98))
	hdr_row.add_child(title)

	var close_btn := _create_modal_action_button("InspectCloseBtn", Color(0.36, 0.86, 1.0))
	close_btn.custom_minimum_size = Vector2(128.0, 38.0)
	close_btn.text = "Resume"
	close_btn.pressed.connect(func() -> void:
		close_build_inspect()
		inspect_closed.emit()
	)
	hdr_row.add_child(close_btn)
	root_vbox.add_child(hdr_row)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inspect_content_box = VBoxContainer.new()
	_inspect_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspect_content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_inspect_content_box)
	root_vbox.add_child(scroll)

	center.add_child(_inspect_panel)
	add_child(_inspect_root)


func is_inspect_open() -> bool:
	return _inspect_open


func open_build_inspect(snapshot: Dictionary) -> void:
	if _inspect_root == null or _inspect_content_box == null or _game_over_active or _stage_clear_active or _level_up_active:
		return
	if _settings_open:
		close_settings()
	_inspect_open = true
	reset_touch_state()
	set_interact_prompt(false)
	for child: Node in _inspect_content_box.get_children():
		_inspect_content_box.remove_child(child)
		child.queue_free()

	# Live stats summary.
	var st: Dictionary = snapshot.get("stats", {})
	var stat_lbl := Label.new()
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_lbl.add_theme_font_size_override("font_size", 14)
	stat_lbl.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0, 0.96))
	stat_lbl.text = "DMG %.0f%%  •  ASPD %.0f%%  •  CRIT %.0f%%  •  ARMOR DR %.0f%%  •  EVADE %.0f%%  •  LUCK %.1f%%  •  SPD %.0f%%" % [
		float(st.get("damage_pct", 100.0)),
		float(st.get("atk_spd_pct", 100.0)),
		float(st.get("crit_pct", 0.0)),
		float(st.get("armor_dr_pct", 0.0)),
		float(st.get("evasion_pct", 0.0)),
		float(st.get("luck_pct", 0.0)),
		float(st.get("move_spd_pct", 100.0)),
	]
	_inspect_content_box.add_child(stat_lbl)

	# Weapons + Ascensions.
	var w_list: Array = snapshot.get("weapons", [])
	var w_hdr := Label.new()
	w_hdr.text = "WEAPONS (%d)" % w_list.size()
	w_hdr.add_theme_font_size_override("font_size", 15)
	w_hdr.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	_inspect_content_box.add_child(w_hdr)
	for w_var: Variant in w_list:
		var w: Dictionary = w_var
		var wl := Label.new()
		wl.add_theme_font_size_override("font_size", 13)
		wl.add_theme_color_override("font_color", w.get("color", Color.WHITE) as Color)
		var asc_str: String = " [ASCENDED]" if bool(w.get("ascended", false)) else ""
		wl.text = "• %s  Lv%d%s" % [str(w.get("name", "?")), int(w.get("level", 1)), asc_str]
		_inspect_content_box.add_child(wl)

	# Tomes.
	var t_list: Array = snapshot.get("tomes", [])
	var t_hdr := Label.new()
	t_hdr.text = "TOMES (%d)" % t_list.size()
	t_hdr.add_theme_font_size_override("font_size", 15)
	t_hdr.add_theme_color_override("font_color", Color(0.46, 0.86, 1.0))
	_inspect_content_box.add_child(t_hdr)
	for t_var: Variant in t_list:
		var t: Dictionary = t_var
		var tl := Label.new()
		tl.add_theme_font_size_override("font_size", 13)
		tl.add_theme_color_override("font_color", t.get("color", Color.WHITE) as Color)
		tl.text = "• %s  Lv%d" % [str(t.get("name", "?")), int(t.get("level", 1))]
		_inspect_content_box.add_child(tl)

	# Items.
	var i_list: Array = snapshot.get("items", [])
	var i_hdr := Label.new()
	i_hdr.text = "ITEMS (%d)" % i_list.size()
	i_hdr.add_theme_font_size_override("font_size", 15)
	i_hdr.add_theme_color_override("font_color", Color(0.62, 1.0, 0.62))
	_inspect_content_box.add_child(i_hdr)
	for it_var: Variant in i_list:
		var it: Dictionary = it_var
		var col: Color = it.get("rarity_color", Color.WHITE) as Color
		var il := Label.new()
		il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		il.add_theme_font_size_override("font_size", 13)
		il.add_theme_color_override("font_color", col.lightened(0.18))
		il.text = "• %s ×%d (%s) — %s" % [
			str(it.get("display_name", "?")),
			int(it.get("count", 1)),
			str(it.get("rarity_name", "")),
			str(it.get("description", "")),
		]
		_inspect_content_box.add_child(il)

	_layout_hud()
	_inspect_root.visible = true
	if _burst_button != null:
		_burst_button.disabled = true
	if _settings_button != null:
		_settings_button.disabled = true


func close_build_inspect() -> void:
	_inspect_open = false
	if _inspect_root != null:
		_inspect_root.visible = false
	if _burst_button != null and not _game_over_active and not _stage_clear_active and not _settings_open and not _level_up_active:
		_burst_button.disabled = false
	if _settings_button != null and not _game_over_active and not _stage_clear_active and not _level_up_active:
		_settings_button.disabled = false


static func _short_build_tag(item_id: String, item_name: String) -> String:
	match item_id:
		"sword": return "SWD"
		"firestaff": return "FST"
		"bow": return "BOW"
		"chunkers": return "CHK"
		"aura": return "AUR"
		"flamewalker": return "FLM"
		"frostwalker": return "FRZ"
		"lightning_staff": return "LTG"
		"bone": return "BON"
		"revolver": return "REV"
	var cleaned: String = item_name.strip_edges().to_upper()
	if cleaned.length() >= 3:
		return cleaned.substr(0, 3)
	return cleaned if cleaned != "" else "?"


func set_build_slots(snapshot: Dictionary) -> void:
	if _build_slot_styles.size() < 8:
		return
	var w_list: Array = snapshot.get("weapons", [])
	var t_list: Array = snapshot.get("tomes", [])
	for i: int in range(4):
		_apply_build_slot_visual(i, w_list[i] if i < w_list.size() else {}, "W")
	for i: int in range(4):
		_apply_build_slot_visual(4 + i, t_list[i] if i < t_list.size() else {}, "T")
	_layout_hud()


func _apply_build_slot_visual(slot_idx: int, entry: Dictionary, empty_lbl: String) -> void:
	var ss: StyleBoxFlat = _build_slot_styles[slot_idx]
	var tag_lbl: Label = _build_slot_tags[slot_idx]
	var lv_lbl: Label = _build_slot_levels[slot_idx]
	if entry.is_empty():
		ss.bg_color = Color(0.10, 0.13, 0.18, 0.42)
		ss.border_color = Color(1.0, 1.0, 1.0, 0.10)
		tag_lbl.text = "—"
		tag_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.76, 0.36))
		lv_lbl.text = empty_lbl
		lv_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.76, 0.28))
		return
	var col: Color = entry.get("color", Color(0.42, 0.86, 1.0))
	var lv: int = int(entry.get("level", 1))
	ss.bg_color = Color(col.r * 0.18 + 0.04, col.g * 0.18 + 0.05, col.b * 0.18 + 0.07, 0.88)
	ss.border_color = Color(col.r, col.g, col.b, 0.88)
	tag_lbl.text = _short_build_tag(str(entry.get("id", "")), str(entry.get("name", "")))
	tag_lbl.add_theme_color_override("font_color", col.lightened(0.32))
	lv_lbl.text = "Lv%d" % lv
	lv_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.92))


func _build_top_center_hud() -> void:
	_top_center_box = VBoxContainer.new()
	_top_center_box.name = "TopCenterHud"
	_top_center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_center_box.add_theme_constant_override("separation", 8)

	_hp_bar_container = PanelContainer.new()
	_hp_bar_container.name = "HpBarContainer"
	_hp_bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hp_bar_container.custom_minimum_size = Vector2(260.0, 26.0)
	var bar_holder: PanelContainer = _hp_bar_container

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

	_hp_bar_inner = Control.new()
	_hp_bar_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_inner.custom_minimum_size = Vector2(252.0, 18.0)
	var bar_inner: Control = _hp_bar_inner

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

	_overheal_bar_fill = ColorRect.new()
	_overheal_bar_fill.name = "OverhealBarFill"
	_overheal_bar_fill.color = Color(0.98, 0.88, 0.18, 0.96)
	_overheal_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overheal_bar_fill.visible = false
	_overheal_bar_fill.anchor_left = 0.0
	_overheal_bar_fill.anchor_top = 0.70
	_overheal_bar_fill.anchor_right = 0.0
	_overheal_bar_fill.anchor_bottom = 1.0
	bar_inner.add_child(_overheal_bar_fill)

	_shield_bar_fill = ColorRect.new()
	_shield_bar_fill.name = "ShieldBarFill"
	_shield_bar_fill.color = Color(0.20, 0.76, 1.0, 0.98)
	_shield_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_bar_fill.visible = false
	_shield_bar_fill.anchor_left = 0.0
	_shield_bar_fill.anchor_top = 0.0
	_shield_bar_fill.anchor_right = 0.0
	_shield_bar_fill.anchor_bottom = 0.30
	bar_inner.add_child(_shield_bar_fill)

	_hp_label = Label.new()
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.96))
	_hp_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	_hp_label.add_theme_constant_override("outline_size", 1)
	_hp_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	_hp_label.add_theme_constant_override("shadow_offset_x", 1)
	_hp_label.add_theme_constant_override("shadow_offset_y", 1)
	bar_inner.add_child(_hp_label)

	bar_holder.add_child(bar_inner)
	_top_center_box.add_child(bar_holder)

	var meta_pill := PanelContainer.new()
	meta_pill.name = "TopMetaRowPill"
	meta_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var meta_style := StyleBoxFlat.new()
	meta_style.bg_color = Color(0.05, 0.07, 0.10, 0.72)
	meta_style.border_color = Color(1.0, 1.0, 1.0, 0.20)
	meta_style.set_border_width_all(1)
	meta_style.set_corner_radius_all(12)
	meta_style.content_margin_left = 12.0
	meta_style.content_margin_right = 12.0
	meta_style.content_margin_top = 4.0
	meta_style.content_margin_bottom = 4.0
	meta_pill.add_theme_stylebox_override("panel", meta_style)

	_meta_row = HBoxContainer.new()
	_meta_row.name = "TopMetaRow"
	_meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_meta_row.add_theme_constant_override("separation", 12)

	_timer_label = Label.new()
	_timer_label.name = "RunTimerLabel"
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 1.0))
	_timer_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	_timer_label.add_theme_constant_override("outline_size", 1)
	_timer_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.92))
	_timer_label.add_theme_constant_override("shadow_offset_x", 1)
	_timer_label.add_theme_constant_override("shadow_offset_y", 1)
	_meta_row.add_child(_timer_label)

	_gold_label = Label.new()
	_gold_label.name = "GoldLabel"
	_gold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_label.add_theme_font_size_override("font_size", 18)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32, 1.0))
	_gold_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	_gold_label.add_theme_constant_override("outline_size", 1)
	_gold_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.01, 0.92))
	_gold_label.add_theme_constant_override("shadow_offset_x", 1)
	_gold_label.add_theme_constant_override("shadow_offset_y", 1)
	_meta_row.add_child(_gold_label)

	_chest_cost_label = Label.new()
	_chest_cost_label.name = "NextChestCostLabel"
	_chest_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_cost_label.add_theme_font_size_override("font_size", 14)
	_chest_cost_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99, 0.95))
	_chest_cost_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	_chest_cost_label.add_theme_constant_override("outline_size", 1)
	_chest_cost_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.92))
	_chest_cost_label.add_theme_constant_override("shadow_offset_x", 1)
	_chest_cost_label.add_theme_constant_override("shadow_offset_y", 1)
	_chest_cost_label.text = "Chest: 30G"
	_meta_row.add_child(_chest_cost_label)

	_kills_label = Label.new()
	_kills_label.name = "KillsLabel"
	_kills_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kills_label.add_theme_font_size_override("font_size", 17)
	_kills_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90, 1.0))
	_kills_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	_kills_label.add_theme_constant_override("outline_size", 1)
	_kills_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.92))
	_kills_label.add_theme_constant_override("shadow_offset_x", 1)
	_kills_label.add_theme_constant_override("shadow_offset_y", 1)
	_meta_row.add_child(_kills_label)

	meta_pill.add_child(_meta_row)
	_top_center_box.add_child(meta_pill)

	_miniboss_bar_container = PanelContainer.new()
	_miniboss_bar_container.name = "MinibossBarContainer"
	_miniboss_bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miniboss_bar_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_miniboss_bar_container.visible = false
	_miniboss_bar_container.custom_minimum_size = Vector2(260.0, 22.0)

	var mb_style := StyleBoxFlat.new()
	mb_style.bg_color = Color(0.08, 0.03, 0.05, 0.86)
	mb_style.set_corner_radius_all(8)
	mb_style.border_color = Color(1.0, 0.24, 0.28, 0.72)
	mb_style.set_border_width_all(1)
	mb_style.content_margin_left = 3.0
	mb_style.content_margin_right = 3.0
	mb_style.content_margin_top = 3.0
	mb_style.content_margin_bottom = 3.0
	_miniboss_bar_container.add_theme_stylebox_override("panel", mb_style)

	_miniboss_bar_inner = Control.new()
	_miniboss_bar_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miniboss_bar_inner.custom_minimum_size = Vector2(254.0, 16.0)

	var mb_bg := ColorRect.new()
	mb_bg.color = Color(0.20, 0.05, 0.07, 0.92)
	mb_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mb_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_miniboss_bar_inner.add_child(mb_bg)

	_miniboss_bar_fill = ColorRect.new()
	_miniboss_bar_fill.color = Color(0.88, 0.16, 0.20, 0.96)
	_miniboss_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miniboss_bar_fill.anchor_left = 0.0
	_miniboss_bar_fill.anchor_top = 0.0
	_miniboss_bar_fill.anchor_right = 1.0
	_miniboss_bar_fill.anchor_bottom = 1.0
	_miniboss_bar_inner.add_child(_miniboss_bar_fill)

	_miniboss_shield_fill = ColorRect.new()
	_miniboss_shield_fill.color = Color(0.20, 0.92, 1.0, 0.94)
	_miniboss_shield_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miniboss_shield_fill.visible = false
	_miniboss_shield_fill.anchor_left = 0.0
	_miniboss_shield_fill.anchor_top = 0.0
	_miniboss_shield_fill.anchor_right = 0.0
	_miniboss_shield_fill.anchor_bottom = 0.28
	_miniboss_bar_inner.add_child(_miniboss_shield_fill)

	_miniboss_name_label = Label.new()
	_miniboss_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miniboss_name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_miniboss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_miniboss_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_miniboss_name_label.add_theme_font_size_override("font_size", 11)
	_miniboss_name_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.96, 0.98))
	_miniboss_name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	_miniboss_name_label.add_theme_constant_override("outline_size", 1)
	_miniboss_name_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_miniboss_name_label.add_theme_constant_override("shadow_offset_x", 1)
	_miniboss_name_label.add_theme_constant_override("shadow_offset_y", 1)
	_miniboss_bar_inner.add_child(_miniboss_name_label)

	_miniboss_bar_container.add_child(_miniboss_bar_inner)
	_top_center_box.add_child(_miniboss_bar_container)

	add_child(_top_center_box)


func _build_shrine_and_toast_hud() -> void:
	_shrine_bar_panel = PanelContainer.new()
	_shrine_bar_panel.name = "ShrineChargeBar"
	_shrine_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shrine_bar_panel.visible = false

	var s_style := StyleBoxFlat.new()
	s_style.bg_color = Color(0.05, 0.10, 0.16, 0.84)
	s_style.border_color = Color(0.32, 0.94, 1.0, 0.86)
	s_style.set_border_width_all(2)
	s_style.set_corner_radius_all(10)
	s_style.content_margin_left = 4.0
	s_style.content_margin_right = 4.0
	s_style.content_margin_top = 4.0
	s_style.content_margin_bottom = 4.0
	_shrine_bar_panel.add_theme_stylebox_override("panel", s_style)

	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.custom_minimum_size = Vector2(280.0, 22.0)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.08, 0.12, 0.90)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.add_child(bg)

	_shrine_bar_fill = ColorRect.new()
	_shrine_bar_fill.color = Color(0.28, 0.92, 1.0, 0.95)
	_shrine_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shrine_bar_fill.anchor_left = 0.0
	_shrine_bar_fill.anchor_top = 0.0
	_shrine_bar_fill.anchor_right = 0.0
	_shrine_bar_fill.anchor_bottom = 1.0
	inner.add_child(_shrine_bar_fill)

	_shrine_bar_label = Label.new()
	_shrine_bar_label.text = "CHARGING SHRINE  0%"
	_shrine_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shrine_bar_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shrine_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shrine_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shrine_bar_label.add_theme_font_size_override("font_size", 13)
	_shrine_bar_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.98))
	_shrine_bar_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_shrine_bar_label.add_theme_constant_override("shadow_offset_x", 1)
	_shrine_bar_label.add_theme_constant_override("shadow_offset_y", 1)
	inner.add_child(_shrine_bar_label)

	_shrine_bar_panel.add_child(inner)
	add_child(_shrine_bar_panel)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "RewardBanner"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false

	var t_style := StyleBoxFlat.new()
	t_style.bg_color = Color(0.08, 0.11, 0.16, 0.90)
	t_style.border_color = Color(1.0, 0.86, 0.28, 0.90)
	t_style.set_border_width_all(2)
	t_style.set_corner_radius_all(12)
	t_style.content_margin_left = 18.0
	t_style.content_margin_right = 18.0
	t_style.content_margin_top = 8.0
	t_style.content_margin_bottom = 8.0
	_toast_panel.add_theme_stylebox_override("panel", t_style)

	_toast_label = Label.new()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 18)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65, 1.0))
	_toast_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_toast_label.add_theme_constant_override("shadow_offset_x", 1)
	_toast_label.add_theme_constant_override("shadow_offset_y", 1)
	_toast_panel.add_child(_toast_label)

	add_child(_toast_panel)

	_event_banner_panel = PanelContainer.new()
	_event_banner_panel.name = "EventBanner"
	_event_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_banner_panel.visible = false

	var eb_style := StyleBoxFlat.new()
	eb_style.bg_color = Color(0.14, 0.06, 0.08, 0.92)
	eb_style.border_color = Color(1.0, 0.34, 0.24, 0.94)
	eb_style.set_border_width_all(2)
	eb_style.set_corner_radius_all(12)
	eb_style.content_margin_left = 22.0
	eb_style.content_margin_right = 22.0
	eb_style.content_margin_top = 8.0
	eb_style.content_margin_bottom = 8.0
	_event_banner_panel.add_theme_stylebox_override("panel", eb_style)

	_event_banner_label = Label.new()
	_event_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_banner_label.add_theme_font_size_override("font_size", 20)
	_event_banner_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.80, 1.0))
	_event_banner_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	_event_banner_label.add_theme_constant_override("shadow_offset_x", 1)
	_event_banner_label.add_theme_constant_override("shadow_offset_y", 1)
	_event_banner_panel.add_child(_event_banner_label)

	add_child(_event_banner_panel)

	_interact_button = Button.new()
	_interact_button.name = "InteractButton"
	_interact_button.text = "INTERACT"
	_interact_button.focus_mode = Control.FOCUS_NONE
	_interact_button.visible = false
	_interact_button.custom_minimum_size = Vector2(180.0, 52.0)
	_interact_button.add_theme_font_size_override("font_size", 15)
	_interact_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.98))
	_interact_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	_interact_button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))

	var ib_normal := StyleBoxFlat.new()
	ib_normal.bg_color = Color(0.24, 0.12, 0.14, 0.92)
	ib_normal.border_color = Color(1.0, 0.34, 0.26, 0.96)
	ib_normal.set_border_width_all(2)
	ib_normal.set_corner_radius_all(24)
	ib_normal.content_margin_left = 18.0
	ib_normal.content_margin_right = 18.0
	ib_normal.content_margin_top = 10.0
	ib_normal.content_margin_bottom = 10.0

	var ib_pressed := StyleBoxFlat.new()
	ib_pressed.bg_color = Color(0.56, 0.20, 0.22, 0.98)
	ib_pressed.border_color = Color(1.0, 0.62, 0.56, 1.0)
	ib_pressed.set_border_width_all(2)
	ib_pressed.set_corner_radius_all(24)
	ib_pressed.content_margin_left = 18.0
	ib_pressed.content_margin_right = 18.0
	ib_pressed.content_margin_top = 10.0
	ib_pressed.content_margin_bottom = 10.0

	_interact_button.add_theme_stylebox_override("normal", ib_normal)
	_interact_button.add_theme_stylebox_override("hover", ib_normal)
	_interact_button.add_theme_stylebox_override("pressed", ib_pressed)
	_interact_button.pressed.connect(func() -> void:
		interact_pressed.emit()
	)
	add_child(_interact_button)


func _build_top_right_buttons() -> void:
	_top_right_row = HBoxContainer.new()
	_top_right_row.name = "TopRightButtons"
	_top_right_row.add_theme_constant_override("separation", 10)

	_mute_button = Button.new()
	_mute_button.name = "MuteButton"
	_mute_button.text = "SFX ON"
	_mute_button.focus_mode = Control.FOCUS_NONE
	_mute_button.custom_minimum_size = Vector2(92.0, 46.0)
	_mute_button.add_theme_font_size_override("font_size", 15)
	_mute_button.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0, 0.96))

	var mute_style := StyleBoxFlat.new()
	mute_style.bg_color = Color(0.08, 0.11, 0.16, 0.72)
	mute_style.set_corner_radius_all(12)
	mute_style.border_color = Color(0.38, 0.88, 1.0, 0.60)
	mute_style.set_border_width_all(2)

	var mute_pressed := StyleBoxFlat.new()
	mute_pressed.bg_color = Color(0.20, 0.42, 0.56, 0.88)
	mute_pressed.set_corner_radius_all(12)
	mute_pressed.border_color = Color(1.0, 1.0, 1.0, 0.90)
	mute_pressed.set_border_width_all(2)

	_mute_button.add_theme_stylebox_override("normal", mute_style)
	_mute_button.add_theme_stylebox_override("hover", mute_style)
	_mute_button.add_theme_stylebox_override("pressed", mute_pressed)
	_mute_button.pressed.connect(func() -> void:
		_muted = not _muted
		_mute_button.text = "MUTE" if _muted else "SFX ON"
		mute_style.border_color = Color(0.75, 0.36, 0.36, 0.72) if _muted else Color(0.38, 0.88, 1.0, 0.60)
		mute_toggled.emit(_muted)
	)
	_top_right_row.add_child(_mute_button)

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
		if not _game_over_active and not _level_up_active:
			spawn_burst_requested.emit()
	)
	_top_right_row.add_child(_burst_button)

	var settings_spacer := Control.new()
	settings_spacer.name = "DebugSettingsSpacer"
	settings_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_spacer.custom_minimum_size = Vector2(24.0, 1.0)
	_top_right_row.add_child(settings_spacer)

	_settings_button = Button.new()
	_settings_button.name = "PauseSettingsButton"
	_settings_button.text = ""
	_settings_button.tooltip_text = "Settings"
	_settings_button.focus_mode = Control.FOCUS_NONE
	_settings_button.custom_minimum_size = Vector2(52.0, 48.0)

	var gear_normal := StyleBoxFlat.new()
	gear_normal.bg_color = Color(0.08, 0.11, 0.16, 0.78)
	gear_normal.set_corner_radius_all(12)
	gear_normal.border_color = Color(0.76, 0.86, 1.0, 0.62)
	gear_normal.set_border_width_all(2)

	var gear_pressed := StyleBoxFlat.new()
	gear_pressed.bg_color = Color(0.24, 0.36, 0.50, 0.92)
	gear_pressed.set_corner_radius_all(12)
	gear_pressed.border_color = Color(1.0, 1.0, 1.0, 0.92)
	gear_pressed.set_border_width_all(2)

	_settings_button.add_theme_stylebox_override("normal", gear_normal)
	_settings_button.add_theme_stylebox_override("hover", gear_normal)
	_settings_button.add_theme_stylebox_override("pressed", gear_pressed)

	var gear_icon := _GearIcon.new()
	gear_icon.name = "GearIcon"
	gear_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_button.add_child(gear_icon)

	_settings_button.pressed.connect(func() -> void:
		if _settings_open:
			close_settings()
		else:
			open_settings()
	)
	_top_right_row.add_child(_settings_button)

	add_child(_top_right_row)


func _make_slider_grabber_texture(diameter: int, fill_color: Color, ring_color: Color) -> ImageTexture:
	var img: Image = Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = float(diameter - 1) * 0.5
	var outer_r: float = c - 1.0
	var inner_r: float = outer_r - 2.4
	for y: int in range(diameter):
		for x: int in range(diameter):
			var d: float = Vector2(float(x) - c, float(y) - c).length()
			if d <= inner_r:
				img.set_pixel(x, y, fill_color)
			elif d <= outer_r:
				img.set_pixel(x, y, ring_color)
			elif d <= outer_r + 1.0:
				var aa: float = clampf(outer_r + 1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(ring_color.r, ring_color.g, ring_color.b, ring_color.a * aa))
	return ImageTexture.create_from_image(img)


func _make_settings_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _build_settings_overlay() -> void:
	_settings_root = Control.new()
	_settings_root.name = "SettingsOverlay"
	_settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_root.visible = false

	# Keep scrim light so joystick, JUMP, and SLIDE remain clearly visible behind/below for live preview.
	var scrim := ColorRect.new()
	scrim.name = "SettingsScrim"
	scrim.color = Color(0.02, 0.04, 0.07, 0.28)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_root.add_child(scrim)

	_settings_panel = PanelContainer.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.06, 0.09, 0.14, 0.94)
	card_style.set_corner_radius_all(14)
	card_style.border_color = Color(0.36, 0.86, 1.0, 0.82)
	card_style.set_border_width_all(2)
	card_style.content_margin_left = 20.0
	card_style.content_margin_right = 20.0
	card_style.content_margin_top = 16.0
	card_style.content_margin_bottom = 16.0
	_settings_panel.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.name = "SettingsTitle"
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34, 1.0))
	vbox.add_child(title)

	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "SettingsScroll"
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.follow_focus = true

	var content_vbox := VBoxContainer.new()
	content_vbox.name = "SettingsContentVBox"
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 7)
	_settings_scroll.add_child(content_vbox)
	vbox.add_child(_settings_scroll)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)

	var size_lbl := Label.new()
	size_lbl.text = "Controls Size"
	size_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_lbl.add_theme_font_size_override("font_size", 15)
	size_lbl.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 0.96))
	header_row.add_child(size_lbl)

	_controls_scale_value_label = Label.new()
	_controls_scale_value_label.name = "ControlsScaleValueLabel"
	_controls_scale_value_label.text = "100%"
	_controls_scale_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_controls_scale_value_label.custom_minimum_size = Vector2(54.0, 0.0)
	_controls_scale_value_label.add_theme_font_size_override("font_size", 16)
	_controls_scale_value_label.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0, 1.0))
	header_row.add_child(_controls_scale_value_label)
	content_vbox.add_child(header_row)

	var slider_row := HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 8)
	slider_row.alignment = BoxContainer.ALIGNMENT_CENTER

	var step_normal: StyleBoxFlat = _make_settings_button_style(Color(0.11, 0.16, 0.24, 0.95), Color(0.42, 0.78, 0.96, 0.70))
	var step_pressed: StyleBoxFlat = _make_settings_button_style(Color(0.20, 0.42, 0.58, 0.98), Color(1.0, 1.0, 1.0, 0.92))

	_controls_minus_button = Button.new()
	_controls_minus_button.name = "ControlsMinusButton"
	_controls_minus_button.text = "-"
	_controls_minus_button.focus_mode = Control.FOCUS_NONE
	_controls_minus_button.custom_minimum_size = Vector2(42.0, 40.0)
	_controls_minus_button.add_theme_font_size_override("font_size", 22)
	_controls_minus_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.96))
	_controls_minus_button.add_theme_stylebox_override("normal", step_normal)
	_controls_minus_button.add_theme_stylebox_override("hover", step_normal)
	_controls_minus_button.add_theme_stylebox_override("pressed", step_pressed)
	_controls_minus_button.pressed.connect(func() -> void:
		set_controls_scale(_controls_scale - CONTROLS_SCALE_STEP, true)
	)
	slider_row.add_child(_controls_minus_button)

	_controls_scale_slider = HSlider.new()
	_controls_scale_slider.name = "ControlsScaleSlider"
	_controls_scale_slider.min_value = CONTROLS_SCALE_MIN * 100.0
	_controls_scale_slider.max_value = CONTROLS_SCALE_MAX * 100.0
	_controls_scale_slider.step = CONTROLS_SCALE_STEP * 100.0
	_controls_scale_slider.value = _controls_scale * 100.0
	_controls_scale_slider.focus_mode = Control.FOCUS_NONE
	_controls_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_scale_slider.custom_minimum_size = Vector2(160.0, 40.0)

	var track_bg := StyleBoxFlat.new()
	track_bg.bg_color = Color(0.14, 0.20, 0.30, 0.96)
	track_bg.set_corner_radius_all(5)
	track_bg.content_margin_top = 5.0
	track_bg.content_margin_bottom = 5.0
	var track_fill := StyleBoxFlat.new()
	track_fill.bg_color = Color(0.24, 0.84, 1.0, 0.96)
	track_fill.set_corner_radius_all(5)
	track_fill.content_margin_top = 5.0
	track_fill.content_margin_bottom = 5.0
	var grabber_tex: ImageTexture = _make_slider_grabber_texture(24, Color(0.96, 0.99, 1.0, 1.0), Color(0.18, 0.78, 0.98, 1.0))
	var grabber_hi_tex: ImageTexture = _make_slider_grabber_texture(26, Color(1.0, 0.94, 0.56, 1.0), Color(1.0, 1.0, 1.0, 1.0))
	_controls_scale_slider.add_theme_stylebox_override("slider", track_bg)
	_controls_scale_slider.add_theme_stylebox_override("grabber_area", track_fill)
	_controls_scale_slider.add_theme_stylebox_override("grabber_area_highlight", track_fill)
	_controls_scale_slider.add_theme_icon_override("grabber", grabber_tex)
	_controls_scale_slider.add_theme_icon_override("grabber_highlight", grabber_hi_tex)

	_controls_scale_slider.value_changed.connect(func(pct: float) -> void:
		if _syncing_settings_ui:
			return
		set_controls_scale(pct / 100.0, true)
	)
	slider_row.add_child(_controls_scale_slider)

	_controls_plus_button = Button.new()
	_controls_plus_button.name = "ControlsPlusButton"
	_controls_plus_button.text = "+"
	_controls_plus_button.focus_mode = Control.FOCUS_NONE
	_controls_plus_button.custom_minimum_size = Vector2(42.0, 40.0)
	_controls_plus_button.add_theme_font_size_override("font_size", 22)
	_controls_plus_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.96))
	_controls_plus_button.add_theme_stylebox_override("normal", step_normal)
	_controls_plus_button.add_theme_stylebox_override("hover", step_normal)
	_controls_plus_button.add_theme_stylebox_override("pressed", step_pressed)
	_controls_plus_button.pressed.connect(func() -> void:
		set_controls_scale(_controls_scale + CONTROLS_SCALE_STEP, true)
	)
	slider_row.add_child(_controls_plus_button)
	content_vbox.add_child(slider_row)

	# Motion Comfort (100% / 50% / 0% -> CameraJuice.tilt_scale)
	var comfort_row := _make_option_row("Motion Comfort")
	_comfort_btns.clear()
	for entry: Array in [[1.0, "100%"], [0.5, "50%"], [0.0, "0%"]]:
		var scale_v: float = float(entry[0])
		var btn: Button = _make_toggle_chip(str(entry[1]), 64.0)
		btn.pressed.connect(func() -> void:
			set_motion_comfort_scale(scale_v, true)
		)
		comfort_row.add_child(btn)
		_comfort_btns.append(btn)
	content_vbox.add_child(comfort_row)

	# Dynamic FOV (100% / 50% / 0% -> CameraJuice.fov_boost_scale)
	var fov_row := _make_option_row("Dynamic FOV")
	_fov_btns.clear()
	for entry: Array in [[1.0, "100%"], [0.5, "50%"], [0.0, "0%"]]:
		var fov_v: float = float(entry[0])
		var btn: Button = _make_toggle_chip(str(entry[1]), 64.0)
		btn.pressed.connect(func() -> void:
			set_dynamic_fov_scale(fov_v, true)
		)
		fov_row.add_child(btn)
		_fov_btns.append(btn)
	content_vbox.add_child(fov_row)

	# Slide Mode (Sticky / Hold)
	var slide_row := _make_option_row("Slide Mode")
	_slide_sticky_btn = _make_toggle_chip("Sticky", 98.0)
	_slide_sticky_btn.pressed.connect(func() -> void:
		set_sticky_slide_enabled(true, true)
	)
	slide_row.add_child(_slide_sticky_btn)
	_slide_hold_btn = _make_toggle_chip("Hold", 98.0)
	_slide_hold_btn.pressed.connect(func() -> void:
		set_sticky_slide_enabled(false, true)
	)
	slide_row.add_child(_slide_hold_btn)
	content_vbox.add_child(slide_row)

	# B-Hop Mode (Hold Auto / Manual Tap)
	var bhop_row := _make_option_row("B-Hop Mode")
	_bhop_auto_btn = _make_toggle_chip("Hold Auto", 98.0)
	_bhop_auto_btn.pressed.connect(func() -> void:
		set_auto_bhop_enabled(true, true)
	)
	bhop_row.add_child(_bhop_auto_btn)
	_bhop_manual_btn = _make_toggle_chip("Manual Tap", 98.0)
	_bhop_manual_btn.pressed.connect(func() -> void:
		set_auto_bhop_enabled(false, true)
	)
	bhop_row.add_child(_bhop_manual_btn)
	content_vbox.add_child(bhop_row)

	# Minimap Mode (Heading-Up default / North-Up)
	var minimap_row := _make_option_row("Minimap")
	_minimap_heading_btn = _make_toggle_chip("Heading-Up", 98.0)
	_minimap_heading_btn.pressed.connect(func() -> void:
		set_minimap_north_up(false, true)
	)
	minimap_row.add_child(_minimap_heading_btn)
	_minimap_north_btn = _make_toggle_chip("North-Up", 98.0)
	_minimap_north_btn.pressed.connect(func() -> void:
		set_minimap_north_up(true, true)
	)
	minimap_row.add_child(_minimap_north_btn)
	content_vbox.add_child(minimap_row)

	# Speedlines (On default / Off -> SpeedlineRing.set_enabled)
	var speedlines_row := _make_option_row("Speedlines")
	_speedlines_on_btn = _make_toggle_chip("On", 64.0)
	_speedlines_on_btn.pressed.connect(func() -> void:
		set_speedlines_enabled(true, true)
	)
	speedlines_row.add_child(_speedlines_on_btn)
	_speedlines_off_btn = _make_toggle_chip("Off", 64.0)
	_speedlines_off_btn.pressed.connect(func() -> void:
		set_speedlines_enabled(false, true)
	)
	speedlines_row.add_child(_speedlines_off_btn)
	content_vbox.add_child(speedlines_row)

	# Cam Dist (Close 0.85 / Med 1.0 / Far 1.20 -> VerticalCameraRig.set_distance_scale)
	var cam_dist_row := _make_option_row("Cam Dist")
	_cam_dist_btns.clear()
	for entry: Array in [[CAM_DIST_CLOSE, "Close"], [CAM_DIST_MED, "Med"], [CAM_DIST_FAR, "Far"]]:
		var dist_v: float = float(entry[0])
		var btn: Button = _make_toggle_chip(str(entry[1]), 64.0)
		btn.pressed.connect(func() -> void:
			ui_sfx_requested.emit(&"click", 0)
			set_camera_distance_scale(dist_v, true)
		)
		cam_dist_row.add_child(btn)
		_cam_dist_btns.append(btn)
	content_vbox.add_child(cam_dist_row)

	# Music Volume (0%-100%, default 70%)
	var music_hdr := HBoxContainer.new()
	music_hdr.add_theme_constant_override("separation", 8)
	var music_lbl := Label.new()
	music_lbl.text = "Music Volume"
	music_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_lbl.add_theme_font_size_override("font_size", 14)
	music_lbl.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0, 0.95))
	music_hdr.add_child(music_lbl)
	_music_vol_value_label = Label.new()
	_music_vol_value_label.name = "MusicVolValueLabel"
	_music_vol_value_label.text = "%d%%" % int(round(_music_volume * 100.0))
	_music_vol_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_music_vol_value_label.custom_minimum_size = Vector2(54.0, 0.0)
	_music_vol_value_label.add_theme_font_size_override("font_size", 15)
	_music_vol_value_label.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0, 1.0))
	music_hdr.add_child(_music_vol_value_label)
	content_vbox.add_child(music_hdr)

	_music_vol_slider = HSlider.new()
	_music_vol_slider.name = "MusicVolSlider"
	_music_vol_slider.min_value = 0.0
	_music_vol_slider.max_value = 100.0
	_music_vol_slider.step = 1.0
	_music_vol_slider.value = roundf(_music_volume * 100.0)
	_music_vol_slider.focus_mode = Control.FOCUS_NONE
	_music_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_vol_slider.custom_minimum_size = Vector2(160.0, 34.0)
	_music_vol_slider.add_theme_stylebox_override("slider", track_bg)
	_music_vol_slider.add_theme_stylebox_override("grabber_area", track_fill)
	_music_vol_slider.add_theme_stylebox_override("grabber_area_highlight", track_fill)
	_music_vol_slider.add_theme_icon_override("grabber", grabber_tex)
	_music_vol_slider.add_theme_icon_override("grabber_highlight", grabber_hi_tex)
	_music_vol_slider.value_changed.connect(func(pct: float) -> void:
		if _syncing_settings_ui:
			return
		set_music_volume(pct / 100.0, true)
	)
	content_vbox.add_child(_music_vol_slider)

	# SFX Volume (0%-100%, default 85%)
	var sfx_hdr := HBoxContainer.new()
	sfx_hdr.add_theme_constant_override("separation", 8)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "SFX Volume"
	sfx_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_lbl.add_theme_font_size_override("font_size", 14)
	sfx_lbl.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0, 0.95))
	sfx_hdr.add_child(sfx_lbl)
	_sfx_vol_value_label = Label.new()
	_sfx_vol_value_label.name = "SfxVolValueLabel"
	_sfx_vol_value_label.text = "%d%%" % int(round(_sfx_volume * 100.0))
	_sfx_vol_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sfx_vol_value_label.custom_minimum_size = Vector2(54.0, 0.0)
	_sfx_vol_value_label.add_theme_font_size_override("font_size", 15)
	_sfx_vol_value_label.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0, 1.0))
	sfx_hdr.add_child(_sfx_vol_value_label)
	content_vbox.add_child(sfx_hdr)

	_sfx_vol_slider = HSlider.new()
	_sfx_vol_slider.name = "SfxVolSlider"
	_sfx_vol_slider.min_value = 0.0
	_sfx_vol_slider.max_value = 100.0
	_sfx_vol_slider.step = 1.0
	_sfx_vol_slider.value = roundf(_sfx_volume * 100.0)
	_sfx_vol_slider.focus_mode = Control.FOCUS_NONE
	_sfx_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_vol_slider.custom_minimum_size = Vector2(160.0, 34.0)
	_sfx_vol_slider.add_theme_stylebox_override("slider", track_bg)
	_sfx_vol_slider.add_theme_stylebox_override("grabber_area", track_fill)
	_sfx_vol_slider.add_theme_stylebox_override("grabber_area_highlight", track_fill)
	_sfx_vol_slider.add_theme_icon_override("grabber", grabber_tex)
	_sfx_vol_slider.add_theme_icon_override("grabber_highlight", grabber_hi_tex)
	_sfx_vol_slider.value_changed.connect(func(pct: float) -> void:
		if _syncing_settings_ui:
			return
		set_sfx_volume(pct / 100.0, true)
	)
	content_vbox.add_child(_sfx_vol_slider)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 10)
	actions_row.alignment = BoxContainer.ALIGNMENT_CENTER

	var reset_normal: StyleBoxFlat = _make_settings_button_style(Color(0.14, 0.17, 0.23, 0.95), Color(0.68, 0.76, 0.88, 0.62))
	var reset_pressed: StyleBoxFlat = _make_settings_button_style(Color(0.24, 0.30, 0.40, 0.98), Color(1.0, 1.0, 1.0, 0.92))
	_controls_reset_button = Button.new()
	_controls_reset_button.name = "ControlsResetButton"
	_controls_reset_button.text = "Reset"
	_controls_reset_button.focus_mode = Control.FOCUS_NONE
	_controls_reset_button.custom_minimum_size = Vector2(104.0, 42.0)
	_controls_reset_button.add_theme_font_size_override("font_size", 16)
	_controls_reset_button.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.96))
	_controls_reset_button.add_theme_stylebox_override("normal", reset_normal)
	_controls_reset_button.add_theme_stylebox_override("hover", reset_normal)
	_controls_reset_button.add_theme_stylebox_override("pressed", reset_pressed)
	_controls_reset_button.pressed.connect(func() -> void:
		ui_sfx_requested.emit(&"click", 0)
		set_controls_scale(CONTROLS_SCALE_DEFAULT, true)
		set_motion_comfort_scale(1.0, true)
		set_dynamic_fov_scale(1.0, true)
		set_sticky_slide_enabled(true, true)
		set_auto_bhop_enabled(true, true)
		set_minimap_north_up(false, true)
		set_speedlines_enabled(true, true)
		set_camera_distance_scale(CAM_DIST_MED, true)
		set_music_volume(MUSIC_VOL_DEFAULT, true)
		set_sfx_volume(SFX_VOL_DEFAULT, true)
	)
	actions_row.add_child(_controls_reset_button)

	var loadout_normal: StyleBoxFlat = _make_settings_button_style(Color(0.06, 0.06, 0.08, 0.96), Color(0.92, 0.94, 0.98, 0.72))
	var loadout_pressed: StyleBoxFlat = _make_settings_button_style(Color(0.18, 0.20, 0.24, 0.98), Color(1.0, 1.0, 1.0, 0.96))
	_settings_loadout_button = Button.new()
	_settings_loadout_button.name = "SettingsLoadoutButton"
	_settings_loadout_button.text = "LOADOUT / SHOP"
	_settings_loadout_button.focus_mode = Control.FOCUS_NONE
	_settings_loadout_button.custom_minimum_size = Vector2(138.0, 42.0)
	_settings_loadout_button.add_theme_font_size_override("font_size", 13)
	_settings_loadout_button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	_settings_loadout_button.add_theme_stylebox_override("normal", loadout_normal)
	_settings_loadout_button.add_theme_stylebox_override("hover", loadout_normal)
	_settings_loadout_button.add_theme_stylebox_override("pressed", loadout_pressed)
	_settings_loadout_button.pressed.connect(func() -> void:
		ui_sfx_requested.emit(&"click", 0)
		meta_hub_requested.emit()
	)
	actions_row.add_child(_settings_loadout_button)

	var resume_normal: StyleBoxFlat = _make_settings_button_style(Color(0.18, 0.68, 0.42, 0.96), Color(0.64, 1.0, 0.78, 0.92))
	var resume_pressed: StyleBoxFlat = _make_settings_button_style(Color(0.28, 0.84, 0.54, 1.0), Color(1.0, 1.0, 1.0, 0.96))
	_resume_button = Button.new()
	_resume_button.name = "ResumeButton"
	_resume_button.text = "Resume"
	_resume_button.focus_mode = Control.FOCUS_NONE
	_resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resume_button.custom_minimum_size = Vector2(140.0, 42.0)
	_resume_button.add_theme_font_size_override("font_size", 18)
	_resume_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_resume_button.add_theme_stylebox_override("normal", resume_normal)
	_resume_button.add_theme_stylebox_override("hover", resume_normal)
	_resume_button.add_theme_stylebox_override("pressed", resume_pressed)
	_resume_button.pressed.connect(func() -> void:
		ui_sfx_requested.emit(&"click", 0)
		close_settings()
	)
	actions_row.add_child(_resume_button)

	vbox.add_child(actions_row)
	_settings_panel.add_child(vbox)
	_settings_root.add_child(_settings_panel)
	add_child(_settings_root)


func _make_option_row(label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0, 0.95))
	row.add_child(lbl)
	return row


func _make_toggle_chip(text: String, min_w: float) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(min_w, 34.0)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0, 0.96))
	return btn


func _style_toggle_chip(btn: Button, active: bool) -> void:
	if btn == null:
		return
	var bg: Color = Color(0.16, 0.52, 0.72, 0.98) if active else Color(0.10, 0.14, 0.21, 0.94)
	var border: Color = Color(0.46, 0.94, 1.0, 0.98) if active else Color(0.38, 0.50, 0.64, 0.52)
	var st: StyleBoxFlat = _make_settings_button_style(bg, border)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.76, 0.84, 0.92, 0.90))


func _sync_settings_ui() -> void:
	_syncing_settings_ui = true
	var pct: int = int(round(_controls_scale * 100.0))
	if _controls_scale_value_label != null:
		_controls_scale_value_label.text = "%d%%" % pct
	if _controls_scale_slider != null:
		_controls_scale_slider.value = float(pct)
	if _controls_minus_button != null:
		_controls_minus_button.disabled = (_controls_scale <= CONTROLS_SCALE_MIN + 0.001)
	if _controls_plus_button != null:
		_controls_plus_button.disabled = (_controls_scale >= CONTROLS_SCALE_MAX - 0.001)
	var steps: Array[float] = [1.0, 0.5, 0.0]
	for i: int in range(mini(_comfort_btns.size(), steps.size())):
		_style_toggle_chip(_comfort_btns[i], absf(_motion_comfort_scale - steps[i]) < 0.05)
	for i: int in range(mini(_fov_btns.size(), steps.size())):
		_style_toggle_chip(_fov_btns[i], absf(_dynamic_fov_scale - steps[i]) < 0.05)
	_style_toggle_chip(_slide_sticky_btn, _sticky_slide_enabled)
	_style_toggle_chip(_slide_hold_btn, not _sticky_slide_enabled)
	_style_toggle_chip(_bhop_auto_btn, _auto_bhop_enabled)
	_style_toggle_chip(_bhop_manual_btn, not _auto_bhop_enabled)
	_style_toggle_chip(_minimap_heading_btn, not _minimap_north_up)
	_style_toggle_chip(_minimap_north_btn, _minimap_north_up)
	_style_toggle_chip(_speedlines_on_btn, _speedlines_enabled)
	_style_toggle_chip(_speedlines_off_btn, not _speedlines_enabled)
	var dist_steps: Array[float] = [CAM_DIST_CLOSE, CAM_DIST_MED, CAM_DIST_FAR]
	for i: int in range(mini(_cam_dist_btns.size(), dist_steps.size())):
		_style_toggle_chip(_cam_dist_btns[i], absf(_cam_dist_scale - dist_steps[i]) < 0.05)
	var music_pct: int = int(round(_music_volume * 100.0))
	if _music_vol_value_label != null:
		_music_vol_value_label.text = "%d%%" % music_pct
	if _music_vol_slider != null:
		_music_vol_slider.value = float(music_pct)
	var sfx_pct: int = int(round(_sfx_volume * 100.0))
	if _sfx_vol_value_label != null:
		_sfx_vol_value_label.text = "%d%%" % sfx_pct
	if _sfx_vol_slider != null:
		_sfx_vol_slider.value = float(sfx_pct)
	_syncing_settings_ui = false


func _build_level_up_overlay() -> void:
	_level_up_root = Control.new()
	_level_up_root.name = "LevelUpOverlay"
	_level_up_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_up_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_level_up_root.visible = false

	var scrim := ColorRect.new()
	scrim.color = Color(0.03, 0.05, 0.09, 0.76)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_level_up_root.add_child(scrim)

	_level_up_margin = MarginContainer.new()
	_level_up_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_up_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_up_root.add_child(_level_up_margin)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_level_up_margin.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)

	_level_up_header = Label.new()
	_level_up_header.text = "LEVEL UP!"
	_level_up_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_up_header.add_theme_font_size_override("font_size", 40)
	_level_up_header.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28, 1.0))
	_level_up_header.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_level_up_header.add_theme_constant_override("shadow_offset_x", 2)
	_level_up_header.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(_level_up_header)

	_level_up_sub = Label.new()
	_level_up_sub.text = "Choose an upgrade"
	_level_up_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_up_sub.add_theme_font_size_override("font_size", 19)
	_level_up_sub.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 0.90))
	vbox.add_child(_level_up_sub)

	_level_up_cards_box = HBoxContainer.new()
	_level_up_cards_box.name = "UpgradeCardsRow"
	_level_up_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_level_up_cards_box.add_theme_constant_override("separation", 20)
	vbox.add_child(_level_up_cards_box)

	_level_up_actions_row = HBoxContainer.new()
	_level_up_actions_row.name = "LevelUpActionsRow"
	_level_up_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_level_up_actions_row.add_theme_constant_override("separation", 18)

	_refresh_btn = _create_modal_action_button("RefreshBtn", Color(0.32, 0.72, 1.0))
	_refresh_btn.pressed.connect(func() -> void:
		if _is_modal_tap_locked():
			return
		ui_sfx_requested.emit(&"refresh", 0)
		level_up_refresh_pressed.emit()
	)
	_level_up_actions_row.add_child(_refresh_btn)

	_banish_btn = _create_modal_action_button("BanishBtn", Color(1.0, 0.34, 0.34))
	_banish_btn.pressed.connect(func() -> void:
		if _is_modal_tap_locked():
			return
		ui_sfx_requested.emit(&"click", 0)
		_banish_mode_active = not _banish_mode_active
		_update_modal_action_buttons()
		_apply_modal_card_borders(0.0)
	)
	_level_up_actions_row.add_child(_banish_btn)

	_skip_btn = _create_modal_action_button("SkipBtn", Color(0.36, 0.88, 0.48))
	_skip_btn.pressed.connect(func() -> void:
		if _is_modal_tap_locked():
			return
		ui_sfx_requested.emit(&"confirm", 0)
		level_up_skip_pressed.emit()
	)
	_level_up_actions_row.add_child(_skip_btn)

	_modal_close_btn = _create_modal_action_button("ModalCloseBtn", Color(0.76, 0.82, 0.90))
	_modal_close_btn.text = "Close"
	_modal_close_btn.visible = false
	_modal_close_btn.pressed.connect(func() -> void:
		if _is_modal_tap_locked():
			return
		ui_sfx_requested.emit(&"click", 0)
		hide_level_up()
		modal_closed.emit()
	)
	_level_up_actions_row.add_child(_modal_close_btn)

	vbox.add_child(_level_up_actions_row)

	center.add_child(vbox)
	add_child(_level_up_root)


func _create_modal_action_button(btn_name: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(204.0, 48.0)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.68, 0.65))

	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.08, 0.12, 0.18, 0.94)
	sb_n.set_corner_radius_all(12)
	sb_n.border_color = Color(accent.r, accent.g, accent.b, 0.82)
	sb_n.set_border_width_all(2)
	sb_n.content_margin_left = 14.0
	sb_n.content_margin_right = 14.0
	sb_n.content_margin_top = 8.0
	sb_n.content_margin_bottom = 8.0

	var sb_h := sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.14, 0.19, 0.28, 0.98)
	sb_h.border_color = accent

	var sb_p := sb_n.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(accent.r * 0.30, accent.g * 0.30, accent.b * 0.30, 0.98)
	sb_p.border_color = Color.WHITE

	var sb_d := sb_n.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color(0.06, 0.08, 0.12, 0.68)
	sb_d.border_color = Color(0.42, 0.46, 0.52, 0.42)

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)
	return btn


func _is_modal_tap_locked() -> bool:
	return _modal_lock_active and (Time.get_ticks_msec() - _modal_open_ms < MODAL_TAP_LOCK_MS)


func _update_modal_action_buttons() -> void:
	if _refresh_btn != null:
		_refresh_btn.text = "Refresh  FREE" if _action_refresh_cost <= 0 else "Refresh  %dG" % _action_refresh_cost
		_refresh_btn.disabled = _gold < _action_refresh_cost
	if _banish_btn != null:
		if _banish_mode_active:
			_banish_btn.text = "Cancel Banish"
			_banish_btn.disabled = false
		else:
			_banish_btn.text = "Banish  FREE" if _action_banish_cost <= 0 else "Banish  %dG" % _action_banish_cost
			_banish_btn.disabled = _gold < _action_banish_cost
	if _skip_btn != null:
		_skip_btn.text = "Skip +Heal  FREE" if _action_skip_cost <= 0 else "Skip +Heal  %dG" % _action_skip_cost
		_skip_btn.disabled = _gold < _action_skip_cost


func _apply_modal_card_borders(flash_t: float) -> void:
	var n: int = mini(_modal_card_borders.size(), _modal_card_rarity_colors.size())
	var banish_col := Color(1.0, 0.28, 0.28, 1.0)
	for i: int in range(n):
		var sb: StyleBoxFlat = _modal_card_borders[i]
		var base_col: Color = banish_col if _banish_mode_active else _modal_card_rarity_colors[i]
		if flash_t > 0.001:
			sb.border_color = base_col.lerp(Color.WHITE, flash_t * 0.85)
			sb.set_border_width_all(4 if flash_t > 0.35 else 3)
		else:
			sb.border_color = base_col
			sb.set_border_width_all(3 if _banish_mode_active else 2)
		if _modal_mode == "shady_guy" or _modal_mode == "microwave":
			continue
		if i < _modal_card_tap_labels.size() and _modal_card_tap_labels[i] != null:
			var tlbl: Label = _modal_card_tap_labels[i]
			if _banish_mode_active:
				tlbl.text = "TAP TO BANISH"
				tlbl.add_theme_color_override("font_color", banish_col)
			else:
				tlbl.text = "TAP TO PICK"
				tlbl.add_theme_color_override("font_color", Color(base_col.r, base_col.g, base_col.b, 0.94))


func _format_stat_roll(stat_id: int, val: float, mod_type: int = -1, is_flat_sec: bool = false) -> String:
	var sname: String = BuildTypes.get_stat_name(stat_id)
	if is_flat_sec:
		return "+%.2fs %s" % [val, sname]
	if BuildTypes.is_integer_stat(stat_id):
		return "+%d %s" % [int(round(val)), sname]
	if mod_type == BuildTypes.ModType.FLAT:
		if stat_id == BuildTypes.StatId.MAX_HP or stat_id == BuildTypes.StatId.HP_REGEN or stat_id == BuildTypes.StatId.SHIELD or stat_id == BuildTypes.StatId.THORNS:
			return "+%d %s" % [int(round(val)), sname]
		return "+%d%% %s" % [int(round(val * 100.0)), sname]
	if stat_id == BuildTypes.StatId.DAMAGE and mod_type == -1:
		return "+%.1f %s" % [val, sname]
	return "+%d%% %s" % [int(round(val * 100.0)), sname]


func _format_offer_description(choice: Dictionary) -> String:
	var explicit_desc: String = str(choice.get("description", ""))
	if explicit_desc != "":
		return explicit_desc
	var kind: String = str(choice.get("kind", ""))
	if kind == "weapon":
		if bool(choice.get("is_new", false)):
			var arch: int = int(choice.get("archetype", 0))
			var arch_names := ["Projectile", "Melee Arc", "Orbital", "Ground AoE", "Chain Beam", "Ricochet"]
			var arch_str: String = arch_names[clampi(arch, 0, arch_names.size() - 1)]
			return "Unlocks %s weapon slot\n(%s)" % [arch_str, arch_str]
		var rolls: Array = choice.get("rolls", [])
		var lines: PackedStringArray = PackedStringArray()
		for r_var: Variant in rolls:
			var r: Dictionary = r_var
			lines.append(_format_stat_roll(int(r["stat_id"]), float(r["value"]), -1, bool(r.get("is_flat_sec", false))))
		return "\n".join(lines) if not lines.is_empty() else "Weapon Upgrade"
	elif kind == "tome":
		return _format_stat_roll(int(choice.get("stat_id", 0)), float(choice.get("value", 0.0)), int(choice.get("mod_type", -1)))
	elif kind == "shrine" or kind == "stat" or kind == "chest":
		return _format_stat_roll(int(choice.get("stat_id", 0)), float(choice.get("value", 0.0)), int(choice.get("mod_type", -1)))
	return ""


func _create_upgrade_card(choice: Dictionary, is_shrine: bool = false, card_idx: int = 0) -> Button:
	var uid: String = str(choice.get("id", ""))
	var title_text: String = str(choice.get("title", ""))
	if title_text.is_empty():
		title_text = str(choice.get("display_name", ""))
	var kind: String = str(choice.get("kind", choice.get("category", "passive")))
	var rarity: int = int(choice.get("rarity", BuildTypes.Rarity.COMMON))
	var rarity_name: String = str(choice.get("rarity_name", BuildTypes.get_rarity_name(rarity))).to_upper()
	var rarity_col: Color = choice.get("rarity_color", BuildTypes.get_rarity_color(rarity))
	var accent: Color = choice.get("accent_color", rarity_col)
	var next_lv: int = int(choice.get("next_level", 1))
	var cur_lv: int = maxi(next_lv - 1, 0)
	var is_new: bool = bool(choice.get("is_new", cur_lv == 0))
	var desc_text: String = _format_offer_description(choice)

	var badge_text: String = str(choice.get("badge_text", ""))
	if badge_text == "":
		if kind == "weapon":
			badge_text = "NEW WEAPON" if is_new else "WEAPON LV %d → %d" % [cur_lv, next_lv]
		elif kind == "tome":
			badge_text = "NEW TOME" if is_new else "TOME LV %d → %d" % [cur_lv, next_lv]
		elif kind == "item":
			badge_text = "ITEM ×%d" % int(choice.get("next_count", 1))
		elif kind == "shrine":
			badge_text = "GOLDEN SHRINE" if bool(choice.get("is_golden_shrine", false)) else "SHRINE BLESSING"
		else:
			badge_text = "PASSIVE LV %d → %d" % [cur_lv, next_lv]

	var vp_size: Vector2 = _get_viewport_size()
	var insets: Vector4 = _get_safe_insets()
	var avail_w: float = maxf(vp_size.x - insets.x - insets.z - 88.0, 660.0)
	var card_w: float = clampf(floor((avail_w - 40.0) / 3.0), 220.0, 312.0)

	var btn := Button.new()
	btn.name = "UpgradeCard_%d_%s" % [card_idx, uid]
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(card_w, 276.0)
	btn.clip_contents = true

	var normal_style := StyleBoxFlat.new()
	normal_style.bg_color = Color(0.08, 0.12, 0.19, 0.96)
	normal_style.set_corner_radius_all(18)
	normal_style.border_color = rarity_col
	normal_style.set_border_width_all(2)

	var hover_style := StyleBoxFlat.new()
	hover_style.bg_color = Color(0.13, 0.19, 0.29, 0.98)
	hover_style.set_corner_radius_all(18)
	hover_style.border_color = rarity_col.lightened(0.18)
	hover_style.set_border_width_all(3)

	var pressed_style := StyleBoxFlat.new()
	pressed_style.bg_color = Color(rarity_col.r * 0.28, rarity_col.g * 0.28, rarity_col.b * 0.28, 0.98)
	pressed_style.set_corner_radius_all(18)
	pressed_style.border_color = Color(1.0, 1.0, 1.0, 0.96)
	pressed_style.set_border_width_all(3)

	btn.add_theme_stylebox_override("normal", normal_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", pressed_style)

	# Rarity top strip.
	var accent_bar := ColorRect.new()
	accent_bar.color = rarity_col
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent_bar.anchor_left = 0.0
	accent_bar.anchor_top = 0.0
	accent_bar.anchor_right = 1.0
	accent_bar.anchor_bottom = 0.0
	accent_bar.offset_bottom = 12.0
	btn.add_child(accent_bar)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 18)
	btn.add_child(pad)

	var inner := VBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 12)
	pad.add_child(inner)

	var pills_row := HBoxContainer.new()
	pills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pills_row.add_theme_constant_override("separation", 8)

	var rarity_panel := PanelContainer.new()
	rarity_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.24)
	rp_style.border_color = rarity_col
	rp_style.set_border_width_all(1)
	rp_style.set_corner_radius_all(6)
	rp_style.content_margin_left = 8.0
	rp_style.content_margin_right = 8.0
	rp_style.content_margin_top = 3.0
	rp_style.content_margin_bottom = 3.0
	rarity_panel.add_theme_stylebox_override("panel", rp_style)

	var rarity_lbl := Label.new()
	rarity_lbl.text = rarity_name
	rarity_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rarity_lbl.add_theme_font_size_override("font_size", 11)
	rarity_lbl.add_theme_color_override("font_color", rarity_col.lightened(0.28))
	rarity_panel.add_child(rarity_lbl)
	pills_row.add_child(rarity_panel)

	var badge_panel := PanelContainer.new()
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bp_style := StyleBoxFlat.new()
	bp_style.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
	bp_style.border_color = Color(accent.r, accent.g, accent.b, 0.65)
	bp_style.set_border_width_all(1)
	bp_style.set_corner_radius_all(6)
	bp_style.content_margin_left = 8.0
	bp_style.content_margin_right = 8.0
	bp_style.content_margin_top = 3.0
	bp_style.content_margin_bottom = 3.0
	badge_panel.add_theme_stylebox_override("panel", bp_style)

	var badge_lbl := Label.new()
	badge_lbl.text = badge_text
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_lbl.add_theme_font_size_override("font_size", 11)
	badge_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	badge_panel.add_child(badge_lbl)
	pills_row.add_child(badge_panel)
	inner.add_child(pills_row)

	var title_lbl := Label.new()
	title_lbl.text = title_text
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 26)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.98))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	title_lbl.add_theme_constant_override("outline_size", 2)
	inner.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = desc_text
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 18)
	desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 0.98, 0.94))
	inner.add_child(desc_lbl)

	var tap_lbl := Label.new()
	var card_price: int = int(choice.get("price_gold", -1))
	var card_sold: bool = bool(choice.get("sold", false))
	var card_disabled: bool = card_sold or (card_price > 0 and _gold < card_price)
	if card_sold:
		tap_lbl.text = "SOLD"
		tap_lbl.add_theme_color_override("font_color", Color(0.55, 0.60, 0.68, 0.72))
	elif card_price >= 0:
		tap_lbl.text = "FREE" if card_price == 0 else ("%dG" % card_price)
		tap_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28, 0.98) if not card_disabled else Color(1.0, 0.44, 0.40, 0.90))
	else:
		tap_lbl.text = "TAP TO PICK"
		tap_lbl.add_theme_color_override("font_color", Color(rarity_col.r, rarity_col.g, rarity_col.b, 0.94))
	tap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tap_lbl.add_theme_font_size_override("font_size", 13)
	inner.add_child(tap_lbl)
	if card_disabled:
		btn.disabled = true

	_modal_card_buttons.append(btn)
	_modal_card_borders.append(normal_style)
	_modal_card_rarity_colors.append(rarity_col)
	_modal_card_tap_labels.append(tap_lbl)

	btn.pressed.connect(func() -> void:
		if _is_modal_tap_locked():
			return
		var mode: String = _modal_mode
		if mode == "shady_guy":
			ui_sfx_requested.emit(&"rarity", rarity)
			vendor_item_selected.emit(card_idx)
			return
		if mode == "microwave":
			ui_sfx_requested.emit(&"rarity", rarity)
			microwave_item_selected.emit(card_idx)
			return
		if mode == "level_up" and _banish_mode_active:
			ui_sfx_requested.emit(&"banish", rarity)
			level_up_banish_selected.emit(card_idx)
			return
		ui_sfx_requested.emit(&"rarity", rarity)
		hide_level_up()
		if mode == "shrine" or mode == "moai":
			shrine_buff_selected.emit(uid)
		else:
			upgrade_selected.emit(uid)
	)
	return btn


func _build_game_over_overlay() -> void:
	_game_over_root = Control.new()
	_game_over_root.name = "GameOverOverlay"
	_game_over_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_root.visible = false

	var scrim := ColorRect.new()
	scrim.color = Color(0.04, 0.05, 0.08, 0.68)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_root.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460.0, 260.0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.09, 0.12, 0.17, 0.94)
	card_style.set_corner_radius_all(18)
	card_style.border_color = Color(1.0, 0.42, 0.28, 0.72)
	card_style.set_border_width_all(2)
	card_style.content_margin_left = 28.0
	card_style.content_margin_right = 28.0
	card_style.content_margin_top = 24.0
	card_style.content_margin_bottom = 24.0
	card.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)

	var title := Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.40, 0.28, 1.0))
	vbox.add_child(title)

	_game_over_kills_label = Label.new()
	_game_over_kills_label.text = "Level 1  •  Kills: 0"
	_game_over_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_kills_label.add_theme_font_size_override("font_size", 22)
	_game_over_kills_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	vbox.add_child(_game_over_kills_label)

	_game_over_meta_label = Label.new()
	_game_over_meta_label.name = "GameOverMetaLabel"
	_game_over_meta_label.text = ""
	_game_over_meta_label.visible = false
	_game_over_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_game_over_meta_label.custom_minimum_size = Vector2(380.0, 0.0)
	_game_over_meta_label.add_theme_font_size_override("font_size", 16)
	_game_over_meta_label.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0, 0.96))
	vbox.add_child(_game_over_meta_label)

	var go_btn_row := HBoxContainer.new()
	go_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	go_btn_row.add_theme_constant_override("separation", 14)

	_restart_button = Button.new()
	_restart_button.name = "RestartButton"
	_restart_button.text = "RESTART"
	_restart_button.focus_mode = Control.FOCUS_NONE
	_restart_button.custom_minimum_size = Vector2(200.0, 62.0)
	_restart_button.add_theme_font_size_override("font_size", 22)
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
	go_btn_row.add_child(_restart_button)

	_game_over_loadout_button = Button.new()
	_game_over_loadout_button.name = "GameOverLoadoutButton"
	_game_over_loadout_button.text = "LOADOUT / SHOP"
	_game_over_loadout_button.focus_mode = Control.FOCUS_NONE
	_game_over_loadout_button.custom_minimum_size = Vector2(200.0, 62.0)
	_game_over_loadout_button.add_theme_font_size_override("font_size", 17)
	_game_over_loadout_button.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0, 1.0))
	var go_shop_n: StyleBoxFlat = _make_amoled_box(Color(0.03, 0.03, 0.04, 0.98), Color(1.0, 1.0, 1.0, 0.78), 1, 14)
	var go_shop_p: StyleBoxFlat = _make_amoled_box(Color(0.16, 0.16, 0.20, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, 14)
	_game_over_loadout_button.add_theme_stylebox_override("normal", go_shop_n)
	_game_over_loadout_button.add_theme_stylebox_override("hover", go_shop_n)
	_game_over_loadout_button.add_theme_stylebox_override("pressed", go_shop_p)
	_game_over_loadout_button.pressed.connect(func() -> void:
		meta_hub_requested.emit()
	)
	go_btn_row.add_child(_game_over_loadout_button)

	vbox.add_child(go_btn_row)
	card.add_child(vbox)
	center.add_child(card)
	add_child(_game_over_root)


func _build_stage_clear_overlay() -> void:
	_stage_clear_root = Control.new()
	_stage_clear_root.name = "StageClearOverlay"
	_stage_clear_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_clear_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_clear_root.visible = false

	var scrim := ColorRect.new()
	scrim.color = Color(0.03, 0.06, 0.09, 0.72)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_clear_root.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_clear_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560.0, 290.0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.06, 0.11, 0.15, 0.96)
	card_style.set_corner_radius_all(18)
	card_style.border_color = Color(0.32, 0.98, 0.88, 0.92)
	card_style.set_border_width_all(2)
	card_style.content_margin_left = 28.0
	card_style.content_margin_right = 28.0
	card_style.content_margin_top = 24.0
	card_style.content_margin_bottom = 24.0
	card.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)

	var title := Label.new()
	title.text = "STAGE 1 CLEAR!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.36, 1.0, 0.88, 1.0))
	vbox.add_child(title)

	_stage_clear_stats_label = Label.new()
	_stage_clear_stats_label.text = "Time: 00:00  •  Level 1\nKills: 0  •  Gold: 0G\nBoss Curses Cleared: 0"
	_stage_clear_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_clear_stats_label.add_theme_font_size_override("font_size", 20)
	_stage_clear_stats_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	vbox.add_child(_stage_clear_stats_label)

	_stage_clear_meta_label = Label.new()
	_stage_clear_meta_label.name = "StageClearMetaLabel"
	_stage_clear_meta_label.text = ""
	_stage_clear_meta_label.visible = false
	_stage_clear_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_clear_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage_clear_meta_label.custom_minimum_size = Vector2(480.0, 0.0)
	_stage_clear_meta_label.add_theme_font_size_override("font_size", 16)
	_stage_clear_meta_label.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0, 0.96))
	vbox.add_child(_stage_clear_meta_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)

	_stage_clear_continue_button = Button.new()
	_stage_clear_continue_button.name = "ContinueOvertimeButton"
	_stage_clear_continue_button.text = "CONTINUE OVERTIME"
	_stage_clear_continue_button.focus_mode = Control.FOCUS_NONE
	_stage_clear_continue_button.custom_minimum_size = Vector2(190.0, 58.0)
	_stage_clear_continue_button.add_theme_font_size_override("font_size", 15)
	_stage_clear_continue_button.add_theme_color_override("font_color", Color(0.04, 0.10, 0.12, 1.0))
	var cont_normal := StyleBoxFlat.new()
	cont_normal.bg_color = Color(0.32, 0.96, 0.86, 0.96)
	cont_normal.set_corner_radius_all(12)
	var cont_pressed := StyleBoxFlat.new()
	cont_pressed.bg_color = Color(0.56, 1.0, 0.94, 1.0)
	cont_pressed.set_corner_radius_all(12)
	_stage_clear_continue_button.add_theme_stylebox_override("normal", cont_normal)
	_stage_clear_continue_button.add_theme_stylebox_override("hover", cont_normal)
	_stage_clear_continue_button.add_theme_stylebox_override("pressed", cont_pressed)
	_stage_clear_continue_button.pressed.connect(func() -> void:
		continue_overtime_pressed.emit()
	)
	btn_row.add_child(_stage_clear_continue_button)

	_stage_clear_loadout_button = Button.new()
	_stage_clear_loadout_button.name = "StageClearLoadoutButton"
	_stage_clear_loadout_button.text = "LOADOUT / SHOP"
	_stage_clear_loadout_button.focus_mode = Control.FOCUS_NONE
	_stage_clear_loadout_button.custom_minimum_size = Vector2(170.0, 58.0)
	_stage_clear_loadout_button.add_theme_font_size_override("font_size", 15)
	_stage_clear_loadout_button.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0, 1.0))
	var sc_shop_n: StyleBoxFlat = _make_amoled_box(Color(0.03, 0.03, 0.04, 0.98), Color(1.0, 1.0, 1.0, 0.78), 1, 12)
	var sc_shop_p: StyleBoxFlat = _make_amoled_box(Color(0.16, 0.16, 0.20, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, 12)
	_stage_clear_loadout_button.add_theme_stylebox_override("normal", sc_shop_n)
	_stage_clear_loadout_button.add_theme_stylebox_override("hover", sc_shop_n)
	_stage_clear_loadout_button.add_theme_stylebox_override("pressed", sc_shop_p)
	_stage_clear_loadout_button.pressed.connect(func() -> void:
		meta_hub_requested.emit()
	)
	btn_row.add_child(_stage_clear_loadout_button)

	_stage_clear_replay_button = Button.new()
	_stage_clear_replay_button.name = "PlayAgainButton"
	_stage_clear_replay_button.text = "PLAY AGAIN"
	_stage_clear_replay_button.focus_mode = Control.FOCUS_NONE
	_stage_clear_replay_button.custom_minimum_size = Vector2(150.0, 58.0)
	_stage_clear_replay_button.add_theme_font_size_override("font_size", 15)
	_stage_clear_replay_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	var rep_normal := StyleBoxFlat.new()
	rep_normal.bg_color = Color(0.96, 0.42, 0.20, 0.95)
	rep_normal.set_corner_radius_all(12)
	var rep_pressed := StyleBoxFlat.new()
	rep_pressed.bg_color = Color(1.0, 0.56, 0.28, 1.0)
	rep_pressed.set_corner_radius_all(12)
	_stage_clear_replay_button.add_theme_stylebox_override("normal", rep_normal)
	_stage_clear_replay_button.add_theme_stylebox_override("hover", rep_normal)
	_stage_clear_replay_button.add_theme_stylebox_override("pressed", rep_pressed)
	_stage_clear_replay_button.pressed.connect(func() -> void:
		restart_requested.emit()
	)
	btn_row.add_child(_stage_clear_replay_button)

	vbox.add_child(btn_row)
	card.add_child(vbox)
	center.add_child(card)
	add_child(_stage_clear_root)


func _make_amoled_box(bg: Color, border: Color, border_w: int = 1, radius: int = 8) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(radius)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	return st


func set_meta_progression(meta: MetaProgression) -> void:
	_meta = meta
	if _meta_hub_active:
		_refresh_meta_hub()


func is_meta_hub_open() -> bool:
	return _meta_hub_active


func open_meta_hub(is_pre_run: bool = true, can_close: bool = false, initial_tab: int = -1) -> void:
	if _settings_open:
		close_settings()
	_meta_hub_active = true
	_meta_hub_is_pre_run = is_pre_run
	_meta_hub_can_close = can_close
	_meta_toggler_notice = ""
	if initial_tab >= 0 and initial_tab < 4:
		_meta_hub_tab = initial_tab
	hide_level_up()
	hide_toast()
	hide_event_banner()
	set_interact_prompt(false)
	if _shrine_bar_panel != null:
		_shrine_bar_panel.visible = false
	if _game_over_root != null:
		_game_over_root.visible = false
	if _stage_clear_root != null:
		_stage_clear_root.visible = false
	reset_touch_state()
	if _burst_button != null:
		_burst_button.disabled = true
	if _settings_button != null:
		_settings_button.disabled = true
	_refresh_meta_hub()
	_layout_hud()
	if _meta_hub_root != null:
		_meta_hub_root.visible = true
	if _overlay != null:
		_overlay.queue_redraw()


func close_meta_hub() -> void:
	_meta_hub_active = false
	if _meta_hub_root != null:
		_meta_hub_root.visible = false
	if _burst_button != null and not _game_over_active and not _stage_clear_active and not _level_up_active and not _settings_open:
		_burst_button.disabled = false
	if _settings_button != null and not _game_over_active and not _stage_clear_active and not _level_up_active:
		_settings_button.disabled = false
	if _overlay != null:
		_overlay.queue_redraw()


func _build_meta_hub_overlay() -> void:
	_meta_hub_root = Control.new()
	_meta_hub_root.name = "MetaHubOverlay"
	_meta_hub_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_meta_hub_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_meta_hub_root.visible = false

	var scrim := ColorRect.new()
	scrim.name = "MetaHubScrim"
	scrim.color = Color(0.0, 0.0, 0.0, 0.94)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_meta_hub_root.add_child(scrim)

	_meta_hub_margin = MarginContainer.new()
	_meta_hub_margin.name = "MetaHubMargin"
	_meta_hub_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_meta_hub_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_meta_hub_margin.add_theme_constant_override("margin_left", 18)
	_meta_hub_margin.add_theme_constant_override("margin_right", 18)
	_meta_hub_margin.add_theme_constant_override("margin_top", 14)
	_meta_hub_margin.add_theme_constant_override("margin_bottom", 14)
	_meta_hub_root.add_child(_meta_hub_margin)

	_meta_hub_panel = PanelContainer.new()
	_meta_hub_panel.name = "MetaHubPanel"
	_meta_hub_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_hub_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_meta_hub_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_st: StyleBoxFlat = _make_amoled_box(Color(0.01, 0.01, 0.015, 0.99), Color(1.0, 1.0, 1.0, 0.36), 1, 10)
	panel_st.content_margin_left = 14.0
	panel_st.content_margin_right = 14.0
	panel_st.content_margin_top = 10.0
	panel_st.content_margin_bottom = 10.0
	_meta_hub_panel.add_theme_stylebox_override("panel", panel_st)
	_meta_hub_margin.add_child(_meta_hub_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 8)
	_meta_hub_panel.add_child(main_vbox)

	# Header bar: title, 4 tabs, Silver & Quest badges, optional close button.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	main_vbox.add_child(header)

	var hdr_title := Label.new()
	hdr_title.text = "RUN PREP"
	hdr_title.add_theme_font_size_override("font_size", 20)
	hdr_title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 1.0))
	header.add_child(hdr_title)

	var sep_l := Control.new()
	sep_l.custom_minimum_size = Vector2(10.0, 0.0)
	header.add_child(sep_l)

	_meta_hub_tab_btns.clear()
	var tab_names: Array[String] = ["HEROES", "SHOP", "TOGGLER", "QUESTS"]
	for ti: int in range(tab_names.size()):
		var tbtn := Button.new()
		tbtn.name = "MetaTab_%s" % tab_names[ti]
		tbtn.text = tab_names[ti]
		tbtn.focus_mode = Control.FOCUS_NONE
		tbtn.custom_minimum_size = Vector2(104.0, 36.0)
		tbtn.add_theme_font_size_override("font_size", 14)
		var captured_ti: int = ti
		tbtn.pressed.connect(func() -> void:
			ui_sfx_requested.emit(&"click", 0)
			_meta_hub_tab = captured_ti
			_meta_toggler_notice = ""
			_refresh_meta_hub()
		)
		header.add_child(tbtn)
		_meta_hub_tab_btns.append(tbtn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)

	_meta_hub_silver_lbl = Label.new()
	_meta_hub_silver_lbl.text = "◆ 0 Silver"
	_meta_hub_silver_lbl.add_theme_font_size_override("font_size", 16)
	_meta_hub_silver_lbl.add_theme_color_override("font_color", Color(0.86, 0.93, 1.0, 1.0))
	header.add_child(_meta_hub_silver_lbl)

	var sep_q := Control.new()
	sep_q.custom_minimum_size = Vector2(10.0, 0.0)
	header.add_child(sep_q)

	_meta_hub_quests_lbl = Label.new()
	_meta_hub_quests_lbl.text = "0/16 Q"
	_meta_hub_quests_lbl.add_theme_font_size_override("font_size", 14)
	_meta_hub_quests_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86, 1.0))
	header.add_child(_meta_hub_quests_lbl)

	_meta_hub_close_btn = Button.new()
	_meta_hub_close_btn.name = "MetaHubCloseBtn"
	_meta_hub_close_btn.text = "BACK"
	_meta_hub_close_btn.focus_mode = Control.FOCUS_NONE
	_meta_hub_close_btn.custom_minimum_size = Vector2(68.0, 34.0)
	_meta_hub_close_btn.add_theme_font_size_override("font_size", 13)
	var cls_st: StyleBoxFlat = _make_amoled_box(Color(0.06, 0.06, 0.08, 0.98), Color(1.0, 1.0, 1.0, 0.48), 1, 6)
	_meta_hub_close_btn.add_theme_stylebox_override("normal", cls_st)
	_meta_hub_close_btn.add_theme_stylebox_override("hover", cls_st)
	_meta_hub_close_btn.add_theme_stylebox_override("pressed", cls_st)
	_meta_hub_close_btn.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0))
	_meta_hub_close_btn.pressed.connect(func() -> void:
		ui_sfx_requested.emit(&"click", 0)
		close_meta_hub()
		meta_hub_closed.emit()
	)
	header.add_child(_meta_hub_close_btn)

	# Thin divider line.
	var div_top := ColorRect.new()
	div_top.color = Color(1.0, 1.0, 1.0, 0.18)
	div_top.custom_minimum_size = Vector2(0.0, 1.0)
	div_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(div_top)

	# Body container rebuilt per active tab.
	_meta_hub_body_box = VBoxContainer.new()
	_meta_hub_body_box.name = "MetaHubBody"
	_meta_hub_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_hub_body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_meta_hub_body_box.add_theme_constant_override("separation", 8)
	main_vbox.add_child(_meta_hub_body_box)

	var div_bot := ColorRect.new()
	div_bot.color = Color(1.0, 1.0, 1.0, 0.18)
	div_bot.custom_minimum_size = Vector2(0.0, 1.0)
	div_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(div_bot)

	# Footer bar: live loadout summary + big PLAY RUN button.
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	main_vbox.add_child(footer)

	_meta_hub_summary_lbl = Label.new()
	_meta_hub_summary_lbl.text = ""
	_meta_hub_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_meta_hub_summary_lbl.add_theme_font_size_override("font_size", 15)
	_meta_hub_summary_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92, 0.96))
	footer.add_child(_meta_hub_summary_lbl)

	_meta_hub_play_btn = Button.new()
	_meta_hub_play_btn.name = "PlayRunButton"
	_meta_hub_play_btn.text = "PLAY RUN"
	_meta_hub_play_btn.focus_mode = Control.FOCUS_NONE
	_meta_hub_play_btn.custom_minimum_size = Vector2(240.0, 50.0)
	_meta_hub_play_btn.add_theme_font_size_override("font_size", 21)
	_meta_hub_play_btn.add_theme_color_override("font_color", Color(0.02, 0.04, 0.03, 1.0))
	var play_n: StyleBoxFlat = _make_amoled_box(Color(0.32, 0.96, 0.64, 0.98), Color(1.0, 1.0, 1.0, 0.92), 1, 8)
	var play_p: StyleBoxFlat = _make_amoled_box(Color(0.56, 1.0, 0.78, 1.0), Color(1.0, 1.0, 1.0, 1.0), 2, 8)
	_meta_hub_play_btn.add_theme_stylebox_override("normal", play_n)
	_meta_hub_play_btn.add_theme_stylebox_override("hover", play_n)
	_meta_hub_play_btn.add_theme_stylebox_override("pressed", play_p)
	_meta_hub_play_btn.pressed.connect(func() -> void:
		ui_sfx_requested.emit(&"confirm", 0)
		play_run_requested.emit()
	)
	footer.add_child(_meta_hub_play_btn)

	add_child(_meta_hub_root)


func _refresh_meta_hub() -> void:
	if _meta_hub_body_box == null:
		return
	for ch: Node in _meta_hub_body_box.get_children():
		_meta_hub_body_box.remove_child(ch)
		ch.queue_free()

	for ti: int in range(_meta_hub_tab_btns.size()):
		var active: bool = (ti == _meta_hub_tab)
		var tb: Button = _meta_hub_tab_btns[ti]
		var st: StyleBoxFlat = _make_amoled_box(
			Color(0.14, 0.14, 0.17, 1.0) if active else Color(0.03, 0.03, 0.04, 0.96),
			Color(1.0, 1.0, 1.0, 0.96) if active else Color(1.0, 1.0, 1.0, 0.24),
			2 if active else 1,
			6
		)
		tb.add_theme_stylebox_override("normal", st)
		tb.add_theme_stylebox_override("hover", st)
		tb.add_theme_stylebox_override("pressed", st)
		tb.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.68, 0.70, 0.74, 1.0))

	if _meta_hub_close_btn != null:
		_meta_hub_close_btn.visible = _meta_hub_can_close

	if _meta == null:
		return

	if _meta_hub_silver_lbl != null:
		_meta_hub_silver_lbl.text = "◆ %d Silver" % _meta.silver
	if _meta_hub_quests_lbl != null:
		_meta_hub_quests_lbl.text = "%d/%d Q" % [_meta.get_completed_quest_count(), _meta.get_quest_count()]

	var sel_hero: Dictionary = HeroCatalog.get_hero(_meta.selected_hero)
	var starter_id: StringName = sel_hero.get("starter_weapon", &"sword") as StringName
	var starter_data: WeaponData = BuildCatalog.get_weapon(starter_id)
	var starter_name: String = starter_data.display_name if starter_data != null else String(starter_id)
	if _meta_hub_summary_lbl != null:
		_meta_hub_summary_lbl.text = "%s  •  %s  •  %s (%.1f× Silver)  •  Slots: %dW / %dT" % [
			str(sel_hero.get("display_name", "Sir Oofie")),
			starter_name,
			_meta.get_challenge_label(),
			_meta.get_challenge_silver_multiplier(),
			_meta.get_max_weapon_slots(),
			_meta.get_max_tome_slots(),
		]
	if _meta_hub_play_btn != null:
		_meta_hub_play_btn.text = "PLAY RUN" if _meta_hub_is_pre_run else "START NEW RUN"

	match _meta_hub_tab:
		0:
			_populate_meta_heroes_tab()
		1:
			_populate_meta_shop_tab()
		2:
			_populate_meta_toggler_tab()
		3:
			_populate_meta_quests_tab()


func _populate_meta_heroes_tab() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_meta_hub_body_box.add_child(grid)

	for hid: StringName in HeroCatalog.get_all_hero_ids():
		var h: Dictionary = HeroCatalog.get_hero(hid)
		var unlocked: bool = _meta.is_hero_unlocked(hid)
		var selected: bool = (_meta.selected_hero == hid)
		var accent: Color = h.get("accent_color", Color.WHITE) as Color
		var w_id: StringName = h.get("starter_weapon", &"sword") as StringName
		var wdata: WeaponData = BuildCatalog.get_weapon(w_id)
		var w_name: String = wdata.display_name if wdata != null else String(w_id)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var border_col: Color = accent if selected else (Color(1.0, 1.0, 1.0, 0.34) if unlocked else Color(1.0, 1.0, 1.0, 0.14))
		var bg_col: Color = Color(0.06, 0.06, 0.08, 0.99) if selected else (Color(0.03, 0.03, 0.04, 0.98) if unlocked else Color(0.015, 0.015, 0.02, 0.96))
		var cst: StyleBoxFlat = _make_amoled_box(bg_col, border_col, 2 if selected else 1, 8)
		card.add_theme_stylebox_override("panel", cst)

		var cv := VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var top_r := HBoxContainer.new()
		var badge_lbl := Label.new()
		badge_lbl.text = "[%s] %s" % [str(h.get("hud_badge", "H")), str(h.get("display_name", String(hid)))]
		badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_lbl.add_theme_font_size_override("font_size", 17)
		badge_lbl.add_theme_color_override("font_color", accent if unlocked else Color(0.55, 0.56, 0.60, 1.0))
		top_r.add_child(badge_lbl)

		var state_lbl := Label.new()
		state_lbl.text = "SELECTED" if selected else ("READY" if unlocked else "LOCKED")
		state_lbl.add_theme_font_size_override("font_size", 12)
		state_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.64) if selected else (Color(0.75, 0.78, 0.84) if unlocked else Color(0.60, 0.42, 0.42)))
		top_r.add_child(state_lbl)
		cv.add_child(top_r)

		var stats_lbl := Label.new()
		stats_lbl.text = "Starter: %s  •  HP %d / SHD %d" % [w_name, int(h.get("base_hp", 100.0)), int(h.get("base_shield", 15.0))]
		stats_lbl.add_theme_font_size_override("font_size", 13)
		stats_lbl.add_theme_color_override("font_color", Color(0.90, 0.92, 0.96) if unlocked else Color(0.52, 0.54, 0.58))
		cv.add_child(stats_lbl)

		var pass_lbl := Label.new()
		pass_lbl.text = "%s: %s" % [str(h.get("passive_title", "")), str(h.get("passive_desc", ""))]
		pass_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pass_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pass_lbl.add_theme_font_size_override("font_size", 12)
		pass_lbl.add_theme_color_override("font_color", Color(0.74, 0.77, 0.82) if unlocked else Color(0.45, 0.46, 0.50))
		cv.add_child(pass_lbl)

		var act_btn := Button.new()
		act_btn.focus_mode = Control.FOCUS_NONE
		act_btn.custom_minimum_size = Vector2(0.0, 32.0)
		act_btn.add_theme_font_size_override("font_size", 13)
		if unlocked:
			act_btn.text = "EQUIPPED" if selected else "SELECT HERO"
			act_btn.disabled = selected
			var bst: StyleBoxFlat = _make_amoled_box(
				Color(0.10, 0.24, 0.16, 0.98) if selected else Color(0.06, 0.06, 0.08, 0.98),
				Color(0.32, 0.96, 0.64, 0.92) if selected else Color(1.0, 1.0, 1.0, 0.45),
				1, 6
			)
			act_btn.add_theme_stylebox_override("normal", bst)
			act_btn.add_theme_stylebox_override("hover", bst)
			act_btn.add_theme_stylebox_override("disabled", bst)
			act_btn.add_theme_color_override("font_color", Color(0.98, 1.0, 0.98))
			act_btn.add_theme_color_override("font_disabled_color", Color(0.32, 0.96, 0.64))
			var captured_hid: StringName = hid
			act_btn.pressed.connect(func() -> void:
				_meta.select_hero(captured_hid)
				_refresh_meta_hub()
			)
		else:
			var qid: StringName = h.get("unlock_quest_id", &"") as StringName
			var qp: Dictionary = _meta.get_quest_progress(qid)
			var cur_i: int = int(roundf(float(qp.get("current", 0.0))))
			var tgt_i: int = int(roundf(float(qp.get("target", 1.0))))
			act_btn.text = "%s (%d/%d)" % [str(h.get("unlock_label", "Locked")), mini(cur_i, tgt_i), tgt_i]
			act_btn.disabled = true
			var lst: StyleBoxFlat = _make_amoled_box(Color(0.02, 0.02, 0.025, 0.96), Color(1.0, 1.0, 1.0, 0.16), 1, 6)
			act_btn.add_theme_stylebox_override("disabled", lst)
			act_btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.64, 0.68))
		cv.add_child(act_btn)
		grid.add_child(card)

	# Challenge Mode selector bar.
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	_meta_hub_body_box.add_child(mode_row)

	var mode_lbl := Label.new()
	mode_lbl.text = "MODE:"
	mode_lbl.add_theme_font_size_override("font_size", 14)
	mode_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92))
	mode_row.add_child(mode_lbl)

	var mode_specs: Array[Dictionary] = [
		{"mode": MetaProgression.CHALLENGE_NORMAL, "label": "Normal 1.0×", "note": "+0% Diff"},
		{"mode": MetaProgression.CHALLENGE_CHALLENGE, "label": "Challenge 1.5×", "note": "+25% Diff"},
		{"mode": MetaProgression.CHALLENGE_BRUTAL, "label": "Brutal 2.0×", "note": "+50% Diff"},
	]
	for ms: Dictionary in mode_specs:
		var m_id: int = int(ms["mode"])
		var m_active: bool = (_meta.challenge_mode == m_id)
		var m_btn := Button.new()
		m_btn.text = "%s (%s)" % [str(ms["label"]), str(ms["note"])]
		m_btn.focus_mode = Control.FOCUS_NONE
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_btn.custom_minimum_size = Vector2(0.0, 38.0)
		m_btn.add_theme_font_size_override("font_size", 14)
		var m_border: Color = Color(1.0, 0.82, 0.34, 0.95) if m_active else Color(1.0, 1.0, 1.0, 0.24)
		var m_bg: Color = Color(0.14, 0.11, 0.04, 0.99) if m_active else Color(0.03, 0.03, 0.04, 0.96)
		var mst: StyleBoxFlat = _make_amoled_box(m_bg, m_border, 2 if m_active else 1, 6)
		m_btn.add_theme_stylebox_override("normal", mst)
		m_btn.add_theme_stylebox_override("hover", mst)
		m_btn.add_theme_stylebox_override("pressed", mst)
		m_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56) if m_active else Color(0.76, 0.78, 0.84))
		m_btn.pressed.connect(func() -> void:
			_meta.set_challenge_mode(m_id)
			_refresh_meta_hub()
		)
		mode_row.add_child(m_btn)


func _populate_meta_shop_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_meta_hub_body_box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var q_done: int = _meta.get_completed_quest_count()
	var purchased_n: int = _meta.get_purchased_unlock_count()

	# 4th Weapon Slot
	list.add_child(_make_shop_unlock_row(
		"4th Weapon Slot",
		"Unlock a 4th active weapon slot (Req: %d quests)" % MetaProgression.WEAPON_SLOT_4_QUEST_REQ,
		_meta.weapon_slot_4,
		q_done >= MetaProgression.WEAPON_SLOT_4_QUEST_REQ,
		"%d/%d Q" % [q_done, MetaProgression.WEAPON_SLOT_4_QUEST_REQ],
		MetaProgression.WEAPON_SLOT_4_COST,
		_meta.can_buy_weapon_slot_4(),
		func() -> void:
			_meta.buy_weapon_slot_4()
			_refresh_meta_hub()
	))

	# 4th Tome Slot
	list.add_child(_make_shop_unlock_row(
		"4th Tome Slot",
		"Unlock a 4th active tome slot (Req: %d quests)" % MetaProgression.TOME_SLOT_4_QUEST_REQ,
		_meta.tome_slot_4,
		q_done >= MetaProgression.TOME_SLOT_4_QUEST_REQ,
		"%d/%d Q" % [q_done, MetaProgression.TOME_SLOT_4_QUEST_REQ],
		MetaProgression.TOME_SLOT_4_COST,
		_meta.can_buy_tome_slot_4(),
		func() -> void:
			_meta.buy_tome_slot_4()
			_refresh_meta_hub()
	))

	# Refundable ranks: Refresh / Skip / Banish
	var rank_specs: Array[Dictionary] = [
		{"key": &"refresh_rank", "title": "Refresh Rank", "rank": _meta.refresh_rank, "total": _meta.get_free_refresh_count()},
		{"key": &"skip_rank", "title": "Skip Rank", "rank": _meta.skip_rank, "total": _meta.get_free_skip_count()},
		{"key": &"banish_rank", "title": "Banish Rank", "rank": _meta.banish_rank, "total": _meta.get_free_banish_count()},
	]
	for rs: Dictionary in rank_specs:
		var rkey: StringName = rs["key"] as StringName
		var r_cur: int = int(rs["rank"])
		var r_total: int = int(rs["total"])
		var next_cost: int = _meta.get_rank_cost(r_cur)
		var prev_refund: int = MetaProgression.SHOP_RANK_COSTS[r_cur - 1] if r_cur > 0 else 0

		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", _make_amoled_box(Color(0.03, 0.03, 0.04, 0.98), Color(1.0, 1.0, 1.0, 0.24), 1, 8))
		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row_p.add_child(rh)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_lbl := Label.new()
		t_lbl.text = "%s  (%d/%d)" % [str(rs["title"]), r_cur, MetaProgression.MAX_SHOP_RANK]
		t_lbl.add_theme_font_size_override("font_size", 16)
		t_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
		info.add_child(t_lbl)
		var d_lbl := Label.new()
		d_lbl.text = "%d free uses per run  •  100%% refundable" % r_total
		d_lbl.add_theme_font_size_override("font_size", 12)
		d_lbl.add_theme_color_override("font_color", Color(0.70, 0.72, 0.78))
		info.add_child(d_lbl)
		rh.add_child(info)

		var ref_btn := Button.new()
		ref_btn.focus_mode = Control.FOCUS_NONE
		ref_btn.custom_minimum_size = Vector2(126.0, 40.0)
		ref_btn.add_theme_font_size_override("font_size", 13)
		ref_btn.text = ("- Refund (+%d◆)" % prev_refund) if r_cur > 0 else "- Refund"
		ref_btn.disabled = (r_cur <= 0)
		var ref_st: StyleBoxFlat = _make_amoled_box(Color(0.08, 0.04, 0.04, 0.96), Color(1.0, 0.56, 0.48, 0.75) if r_cur > 0 else Color(1.0, 1.0, 1.0, 0.16), 1, 6)
		ref_btn.add_theme_stylebox_override("normal", ref_st)
		ref_btn.add_theme_stylebox_override("hover", ref_st)
		ref_btn.add_theme_stylebox_override("disabled", ref_st)
		ref_btn.pressed.connect(func() -> void:
			_meta.refund_rank(rkey)
			_refresh_meta_hub()
		)
		rh.add_child(ref_btn)

		var buy_btn := Button.new()
		buy_btn.focus_mode = Control.FOCUS_NONE
		buy_btn.custom_minimum_size = Vector2(132.0, 40.0)
		buy_btn.add_theme_font_size_override("font_size", 13)
		var can_buy: bool = _meta.can_buy_rank(rkey)
		buy_btn.text = ("MAXED") if next_cost < 0 else ("+ Buy (-%d◆)" % next_cost)
		buy_btn.disabled = not can_buy
		var buy_st: StyleBoxFlat = _make_amoled_box(Color(0.05, 0.14, 0.09, 0.98) if can_buy else Color(0.025, 0.025, 0.03, 0.96), Color(0.32, 0.96, 0.64, 0.90) if can_buy else Color(1.0, 1.0, 1.0, 0.18), 1, 6)
		buy_btn.add_theme_stylebox_override("normal", buy_st)
		buy_btn.add_theme_stylebox_override("hover", buy_st)
		buy_btn.add_theme_stylebox_override("disabled", buy_st)
		buy_btn.pressed.connect(func() -> void:
			_meta.buy_rank(rkey)
			_refresh_meta_hub()
		)
		rh.add_child(buy_btn)
		list.add_child(row_p)

	# Toggler unlock
	list.add_child(_make_shop_unlock_row(
		"Pool Toggler",
		"Enable/disable Weapons, Tomes & Items (Req: %d shop unlocks)" % MetaProgression.TOGGLER_RANK_REQ,
		_meta.toggler_unlocked,
		purchased_n >= MetaProgression.TOGGLER_RANK_REQ,
		"%d/%d Unlocks" % [purchased_n, MetaProgression.TOGGLER_RANK_REQ],
		MetaProgression.TOGGLER_COST,
		_meta.can_buy_toggler(),
		func() -> void:
			_meta.buy_toggler()
			_refresh_meta_hub()
	))

	if _meta.refresh_rank > 0 or _meta.skip_rank > 0 or _meta.banish_rank > 0:
		var ref_all := Button.new()
		ref_all.text = "REFUND ALL RANKS"
		ref_all.focus_mode = Control.FOCUS_NONE
		ref_all.size_flags_horizontal = Control.SIZE_SHRINK_END
		ref_all.custom_minimum_size = Vector2(180.0, 34.0)
		ref_all.add_theme_font_size_override("font_size", 12)
		var rast: StyleBoxFlat = _make_amoled_box(Color(0.08, 0.04, 0.04, 0.96), Color(1.0, 0.56, 0.48, 0.72), 1, 6)
		ref_all.add_theme_stylebox_override("normal", rast)
		ref_all.add_theme_stylebox_override("hover", rast)
		ref_all.pressed.connect(func() -> void:
			_meta.refund_all_ranks()
			_refresh_meta_hub()
		)
		list.add_child(ref_all)


func _make_shop_unlock_row(title_txt: String, desc_txt: String, owned: bool, req_met: bool, req_txt: String, cost: int, can_buy: bool, on_buy: Callable) -> PanelContainer:
	var row_p := PanelContainer.new()
	row_p.add_theme_stylebox_override("panel", _make_amoled_box(Color(0.03, 0.03, 0.04, 0.98), Color(1.0, 1.0, 1.0, 0.28) if owned else Color(1.0, 1.0, 1.0, 0.20), 1, 8))
	var rh := HBoxContainer.new()
	rh.add_theme_constant_override("separation", 10)
	row_p.add_child(rh)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", 16)
	t_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	info.add_child(t_lbl)
	var d_lbl := Label.new()
	d_lbl.text = desc_txt
	d_lbl.add_theme_font_size_override("font_size", 12)
	d_lbl.add_theme_color_override("font_color", Color(0.70, 0.72, 0.78))
	info.add_child(d_lbl)
	rh.add_child(info)

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(168.0, 40.0)
	btn.add_theme_font_size_override("font_size", 13)
	if owned:
		btn.text = "OWNED"
		btn.disabled = true
	elif not req_met:
		btn.text = "LOCKED (%s)" % req_txt
		btn.disabled = true
	else:
		btn.text = "BUY (%d◆)" % cost
		btn.disabled = not can_buy
	var bst: StyleBoxFlat = _make_amoled_box(
		Color(0.05, 0.14, 0.09, 0.98) if can_buy else Color(0.025, 0.025, 0.03, 0.96),
		Color(0.32, 0.96, 0.64, 0.92) if (owned or can_buy) else Color(1.0, 1.0, 1.0, 0.18),
		1, 6
	)
	btn.add_theme_stylebox_override("normal", bst)
	btn.add_theme_stylebox_override("hover", bst)
	btn.add_theme_stylebox_override("disabled", bst)
	btn.add_theme_color_override("font_disabled_color", Color(0.32, 0.96, 0.64) if owned else Color(0.58, 0.60, 0.64))
	btn.pressed.connect(func() -> void:
		ui_sfx_requested.emit(&"confirm", 0)
		on_buy.call()
	)
	rh.add_child(btn)
	return row_p


func _populate_meta_toggler_tab() -> void:
	if not _meta.toggler_unlocked:
		var center := CenterContainer.new()
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 12)
		var l1 := Label.new()
		l1.text = "POOL TOGGLER LOCKED"
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l1.add_theme_font_size_override("font_size", 22)
		l1.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
		vb.add_child(l1)
		var l2 := Label.new()
		l2.text = "Unlock in Shop after %d shop unlocks for %d Silver.\nCurrently: %d/%d unlocks  •  %d Silver" % [
			MetaProgression.TOGGLER_RANK_REQ,
			MetaProgression.TOGGLER_COST,
			_meta.get_purchased_unlock_count(),
			MetaProgression.TOGGLER_RANK_REQ,
			_meta.silver,
		]
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l2.add_theme_font_size_override("font_size", 14)
		l2.add_theme_color_override("font_color", Color(0.70, 0.72, 0.78))
		vb.add_child(l2)
		var go_shop := Button.new()
		go_shop.text = "GO TO SHOP"
		go_shop.focus_mode = Control.FOCUS_NONE
		go_shop.custom_minimum_size = Vector2(180.0, 40.0)
		go_shop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var gst: StyleBoxFlat = _make_amoled_box(Color(0.06, 0.06, 0.08, 0.98), Color(1.0, 1.0, 1.0, 0.72), 1, 6)
		go_shop.add_theme_stylebox_override("normal", gst)
		go_shop.add_theme_stylebox_override("hover", gst)
		go_shop.pressed.connect(func() -> void:
			_meta_hub_tab = 1
			_refresh_meta_hub()
		)
		vb.add_child(go_shop)
		center.add_child(vb)
		_meta_hub_body_box.add_child(center)
		return

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	var all_w: Array[StringName] = BuildCatalog.get_all_weapon_ids()
	var all_t: Array[StringName] = BuildCatalog.get_all_tome_ids()
	var all_i: Array[int] = BuildCatalog.get_all_item_ids()
	var en_i: int = 0
	for iid: int in all_i:
		if _meta.is_item_enabled(iid):
			en_i += 1
	var count_lbl := Label.new()
	count_lbl.text = "Weapons: %d/%d (min 4)  •  Tomes: %d/%d (min 4)  •  Items: %d/%d" % [
		_meta.get_enabled_weapon_count(), all_w.size(),
		_meta.get_enabled_tome_count(), all_t.size(),
		en_i, all_i.size(),
	]
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_lbl.add_theme_font_size_override("font_size", 13)
	count_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	top_bar.add_child(count_lbl)

	var en_all := Button.new()
	en_all.text = "ENABLE ALL"
	en_all.focus_mode = Control.FOCUS_NONE
	en_all.custom_minimum_size = Vector2(118.0, 30.0)
	en_all.add_theme_font_size_override("font_size", 12)
	var est: StyleBoxFlat = _make_amoled_box(Color(0.05, 0.05, 0.07, 0.98), Color(1.0, 1.0, 1.0, 0.45), 1, 6)
	en_all.add_theme_stylebox_override("normal", est)
	en_all.add_theme_stylebox_override("hover", est)
	en_all.pressed.connect(func() -> void:
		_meta.reset_toggler()
		_meta_toggler_notice = ""
		_refresh_meta_hub()
	)
	top_bar.add_child(en_all)
	_meta_hub_body_box.add_child(top_bar)

	if _meta_toggler_notice != "":
		var notice := Label.new()
		notice.text = _meta_toggler_notice
		notice.add_theme_font_size_override("font_size", 12)
		notice.add_theme_color_override("font_color", Color(1.0, 0.68, 0.36))
		_meta_hub_body_box.add_child(notice)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_meta_hub_body_box.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)

	var wh := Label.new()
	wh.text = "WEAPONS"
	wh.add_theme_font_size_override("font_size", 13)
	wh.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	body.add_child(wh)
	var w_flow := HFlowContainer.new()
	w_flow.mouse_filter = Control.MOUSE_FILTER_PASS
	w_flow.add_theme_constant_override("h_separation", 6)
	w_flow.add_theme_constant_override("v_separation", 6)
	for wid: StringName in all_w:
		var wdata: WeaponData = BuildCatalog.get_weapon(wid)
		var is_on: bool = _meta.is_weapon_enabled(wid)
		var chip := _make_toggler_chip(wdata.display_name if wdata != null else String(wid), is_on, false)
		var cap_wid: StringName = wid
		chip.pressed.connect(func() -> void:
			var ok: bool = _meta.set_weapon_enabled(cap_wid, not _meta.is_weapon_enabled(cap_wid))
			_meta_toggler_notice = "" if ok else "Keep at least 4 Weapons enabled."
			_refresh_meta_hub()
		)
		w_flow.add_child(chip)
	body.add_child(w_flow)

	var th := Label.new()
	th.text = "TOMES"
	th.add_theme_font_size_override("font_size", 13)
	th.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	body.add_child(th)
	var t_flow := HFlowContainer.new()
	t_flow.mouse_filter = Control.MOUSE_FILTER_PASS
	t_flow.add_theme_constant_override("h_separation", 6)
	t_flow.add_theme_constant_override("v_separation", 6)
	for tid: StringName in all_t:
		var tdata: TomeData = BuildCatalog.get_tome(tid)
		var t_unlocked: bool = _meta.is_tome_unlocked(tid)
		var is_on: bool = _meta.is_tome_enabled(tid)
		var t_label: String = tdata.display_name if tdata != null else String(tid)
		var chip := _make_toggler_chip(t_label if t_unlocked else ("%s [LOCKED]" % t_label), is_on and t_unlocked, not t_unlocked)
		var cap_tid: StringName = tid
		chip.pressed.connect(func() -> void:
			var ok: bool = _meta.set_tome_enabled(cap_tid, not _meta.is_tome_enabled(cap_tid))
			_meta_toggler_notice = "" if ok else "Keep at least 4 unlocked Tomes enabled."
			_refresh_meta_hub()
		)
		t_flow.add_child(chip)
	body.add_child(t_flow)

	var ih := Label.new()
	ih.text = "ITEMS"
	ih.add_theme_font_size_override("font_size", 13)
	ih.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	body.add_child(ih)
	var i_flow := HFlowContainer.new()
	i_flow.mouse_filter = Control.MOUSE_FILTER_PASS
	i_flow.add_theme_constant_override("h_separation", 6)
	i_flow.add_theme_constant_override("v_separation", 6)
	for iid: int in all_i:
		var idata: ItemData = BuildCatalog.get_item(iid)
		var is_on: bool = _meta.is_item_enabled(iid)
		var chip := _make_toggler_chip(idata.display_name if idata != null else ("Item %d" % iid), is_on, false)
		var cap_iid: int = iid
		chip.pressed.connect(func() -> void:
			_meta.set_item_enabled(cap_iid, not _meta.is_item_enabled(cap_iid))
			_meta_toggler_notice = ""
			_refresh_meta_hub()
		)
		i_flow.add_child(chip)
	body.add_child(i_flow)


func _make_toggler_chip(label_text: String, enabled: bool, locked: bool) -> Button:
	var btn := Button.new()
	btn.text = label_text if locked else (("%s  ON" % label_text) if enabled else ("%s  OFF" % label_text))
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = locked
	btn.custom_minimum_size = Vector2(0.0, 32.0)
	btn.add_theme_font_size_override("font_size", 12)
	var bg: Color = Color(0.05, 0.14, 0.09, 0.96) if enabled else Color(0.04, 0.03, 0.035, 0.94)
	var brd: Color = Color(0.32, 0.96, 0.64, 0.85) if enabled else Color(1.0, 1.0, 1.0, 0.18)
	if locked:
		bg = Color(0.02, 0.02, 0.025, 0.92)
		brd = Color(1.0, 1.0, 1.0, 0.10)
	var st: StyleBoxFlat = _make_amoled_box(bg, brd, 1, 6)
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", st)
	btn.add_theme_stylebox_override("pressed", st)
	btn.add_theme_stylebox_override("disabled", st)
	btn.add_theme_color_override("font_color", Color(0.95, 1.0, 0.96) if enabled else Color(0.56, 0.56, 0.60))
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.44, 0.48))
	return btn


func _populate_meta_quests_tab() -> void:
	var summary := Label.new()
	summary.text = "Completed: %d / %d Quests" % [_meta.get_completed_quest_count(), _meta.get_quest_count()]
	summary.add_theme_font_size_override("font_size", 14)
	summary.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	_meta_hub_body_box.add_child(summary)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_meta_hub_body_box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for q: Dictionary in _meta.get_all_quests():
		var qid: StringName = q["id"] as StringName
		var qp: Dictionary = _meta.get_quest_progress(qid)
		var done: bool = bool(qp.get("completed", false))
		var cur_v: float = float(qp.get("current", 0.0))
		var tgt_v: float = float(qp.get("target", 1.0))
		var mode: StringName = q.get("mode", &"gte") as StringName

		var prog_txt: String = ""
		if mode == &"lte_positive":
			prog_txt = ("%s / %s" % [_format_time(cur_v), _format_time(tgt_v)]) if cur_v > 0.0 else ("— / %s" % _format_time(tgt_v))
		else:
			prog_txt = "%d / %d" % [mini(int(roundf(cur_v)), int(roundf(tgt_v))), int(roundf(tgt_v))]

		var unlock_txt: String = ""
		var uk: StringName = q.get("unlocks_kind", &"") as StringName
		var uid: StringName = q.get("unlocks_id", &"") as StringName
		if uk == &"hero":
			var hd: Dictionary = HeroCatalog.get_hero(uid)
			unlock_txt = "  •  Hero: %s" % str(hd.get("display_name", String(uid)))
		elif uk == &"tome":
			var td: TomeData = BuildCatalog.get_tome(uid)
			unlock_txt = "  •  Tome: %s" % (td.display_name if td != null else String(uid))

		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", _make_amoled_box(
			Color(0.03, 0.07, 0.045, 0.98) if done else Color(0.025, 0.025, 0.03, 0.98),
			Color(0.32, 0.96, 0.64, 0.65) if done else Color(1.0, 1.0, 1.0, 0.18),
			1, 6
		))
		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row_p.add_child(rh)

		var mark := Label.new()
		mark.text = "[✓]" if done else "[ ]"
		mark.custom_minimum_size = Vector2(30.0, 0.0)
		mark.add_theme_font_size_override("font_size", 15)
		mark.add_theme_color_override("font_color", Color(0.32, 0.96, 0.64) if done else Color(0.55, 0.56, 0.60))
		rh.add_child(mark)

		var mid := VBoxContainer.new()
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_lbl := Label.new()
		t_lbl.text = "%s — %s" % [str(q.get("title", "")), str(q.get("desc", ""))]
		t_lbl.add_theme_font_size_override("font_size", 14)
		t_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0) if done else Color(0.86, 0.88, 0.92))
		mid.add_child(t_lbl)
		var sub_lbl := Label.new()
		sub_lbl.text = "Reward: +%d Silver%s" % [int(q.get("reward_silver", 0)), unlock_txt]
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.38) if unlock_txt != "" else Color(0.70, 0.74, 0.80))
		mid.add_child(sub_lbl)
		rh.add_child(mid)

		var p_lbl := Label.new()
		p_lbl.text = "DONE" if done else prog_txt
		p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		p_lbl.custom_minimum_size = Vector2(110.0, 0.0)
		p_lbl.add_theme_font_size_override("font_size", 13)
		p_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.64) if done else Color(0.82, 0.86, 0.92))
		rh.add_child(p_lbl)

		list.add_child(row_p)


func _layout_hud() -> void:
	var vp_size: Vector2 = _get_viewport_size()
	var insets: Vector4 = _get_safe_insets()
	var avail_w: float = maxf(vp_size.x - insets.x - insets.z, 320.0)
	var xp_top: float = insets.y + XP_TOP_SAFE_PAD
	var top_bar_bottom: float = xp_top + XP_BAR_HEIGHT
	_device_base_scale = _compute_device_base_scale(vp_size)

	if _speedline_ring != null:
		_speedline_ring.sync_viewport_size(vp_size)

	if _edge_indicator_overlay != null:
		_edge_indicator_overlay.position = Vector2.ZERO
		_edge_indicator_overlay.size = vp_size

	if _xp_bar_root != null:
		_xp_bar_root.position = Vector2(insets.x, xp_top)
		_xp_bar_root.size = Vector2(avail_w, XP_BAR_HEIGHT)

	if _xp_level_badge != null:
		_xp_level_badge.position = Vector2.ZERO
		_xp_level_badge.size = Vector2(72.0, XP_BAR_HEIGHT)

	var stats_bottom: float = top_bar_bottom + 12.0
	if _stats_panel != null:
		_stats_panel.position = Vector2(insets.x + 18.0, top_bar_bottom + 12.0)
		var stats_sz: Vector2 = _stats_panel.get_combined_minimum_size()
		_stats_panel.size = stats_sz
		stats_bottom = _stats_panel.position.y + stats_sz.y
	if _build_grid_panel != null:
		_build_grid_panel.position = Vector2(insets.x + 18.0, stats_bottom + 6.0)
		var bg_sz: Vector2 = _build_grid_panel.get_combined_minimum_size()
		_build_grid_panel.size = bg_sz
		if _item_strip_panel != null:
			var strip_clip: Control = _item_strip_panel.get_node_or_null("ItemsStripOuter/ItemsStripClip") as Control
			var more_chip: PanelContainer = _item_strip_panel.get_node_or_null("ItemsStripOuter/ItemsStripMoreChip") as PanelContainer
			if strip_clip != null and _item_strip_row != null:
				var row_min: Vector2 = _item_strip_row.get_combined_minimum_size()
				var more_w: float = (more_chip.get_combined_minimum_size().x + 2.0) if (more_chip != null and more_chip.visible) else 0.0
				var max_row_w: float = maxf(bg_sz.x - 8.0 - more_w, 80.0)
				_item_strip_row.size = row_min
				strip_clip.custom_minimum_size = Vector2(minf(row_min.x, max_row_w), row_min.y)
			_item_strip_panel.position = Vector2(insets.x + 18.0, _build_grid_panel.position.y + bg_sz.y + 4.0)
			var is_sz: Vector2 = _item_strip_panel.get_combined_minimum_size()
			is_sz.x = minf(is_sz.x, bg_sz.x)
			_item_strip_panel.size = is_sz

	var center_bottom: float = top_bar_bottom + 84.0
	if _top_center_box != null:
		var box_w: float = clampf(avail_w * 0.24, 196.0, 260.0)
		if _hp_bar_container != null:
			_hp_bar_container.custom_minimum_size = Vector2(box_w, 26.0)
		if _hp_bar_inner != null:
			_hp_bar_inner.custom_minimum_size = Vector2(maxf(box_w - 8.0, 120.0), 18.0)
		if _miniboss_bar_container != null:
			_miniboss_bar_container.custom_minimum_size = Vector2(box_w, 22.0)
		if _miniboss_bar_inner != null:
			_miniboss_bar_inner.custom_minimum_size = Vector2(maxf(box_w - 6.0, 120.0), 16.0)
		var center_min: Vector2 = _top_center_box.get_combined_minimum_size()
		var center_w: float = maxf(box_w, center_min.x)
		var center_min_h: float = maxf(center_min.y, 66.0)
		var center_x: float = insets.x + (avail_w - center_w) * 0.5
		_top_center_box.position = Vector2(center_x, top_bar_bottom + 10.0)
		_top_center_box.size = Vector2(center_w, center_min_h)
		center_bottom = _top_center_box.position.y + _top_center_box.size.y

	var event_bottom: float = maxf(stats_bottom, center_bottom)
	if _event_banner_panel != null:
		var eb_size: Vector2 = _event_banner_panel.get_combined_minimum_size()
		var eb_x: float = insets.x + (avail_w - eb_size.x) * 0.5
		var eb_y: float = center_bottom + 8.0
		_event_banner_panel.position = Vector2(eb_x, eb_y)
		_event_banner_panel.size = eb_size
		if _event_banner_panel.visible:
			event_bottom = maxf(event_bottom, eb_y + eb_size.y)

	var shrine_bottom: float = event_bottom
	if _shrine_bar_panel != null:
		var s_size: Vector2 = _shrine_bar_panel.get_combined_minimum_size()
		var s_x: float = insets.x + (avail_w - s_size.x) * 0.5
		var s_y: float = event_bottom + 14.0
		_shrine_bar_panel.position = Vector2(s_x, s_y)
		_shrine_bar_panel.size = s_size
		shrine_bottom = s_y + s_size.y

	if _toast_panel != null:
		var t_size: Vector2 = _toast_panel.get_combined_minimum_size()
		var t_x: float = insets.x + (avail_w - t_size.x) * 0.5
		var t_y: float = shrine_bottom + 10.0
		_toast_panel.position = Vector2(t_x, t_y)
		_toast_panel.size = t_size

	var top_right_bottom: float = top_bar_bottom + 58.0
	if _top_right_row != null:
		var row_size: Vector2 = _top_right_row.get_combined_minimum_size()
		_top_right_row.position = Vector2(
			vp_size.x - insets.z - row_size.x - 18.0,
			top_bar_bottom + 10.0
		)
		_top_right_row.size = row_size
		top_right_bottom = _top_right_row.position.y + row_size.y

	var minimap_bottom: float = top_right_bottom + 20.0
	if _minimap_overlay != null:
		var mm_sz: float = TouchLayoutManager.dp_clamped_cpx(_overlay, 120.0, 0.22, 0.27)
		var mm_x: float = vp_size.x - insets.z - mm_sz - 14.0
		var mm_y: float = top_right_bottom + 20.0
		_minimap_overlay.position = Vector2(mm_x, mm_y)
		_minimap_overlay.size = Vector2(mm_sz, mm_sz)
		minimap_bottom = mm_y + mm_sz

	if _interact_button != null:
		var ib_sz: Vector2 = _interact_button.get_combined_minimum_size()
		var jump_c: Vector2 = _get_jump_center(vp_size)
		var slide_c: Vector2 = _get_slide_center(vp_size)
		var cluster_top_y: float = minf(jump_c.y - get_jump_radius(), slide_c.y - get_slide_radius())
		var ib_x: float = clampf(vp_size.x - insets.z - ib_sz.x - 24.0, vp_size.x * 0.50, vp_size.x - insets.z - ib_sz.x - 10.0)
		var ib_y: float = maxf(cluster_top_y - ib_sz.y - 22.0, minimap_bottom + 14.0)
		_interact_button.position = Vector2(ib_x, ib_y)
		_interact_button.size = ib_sz

	if _settings_panel != null:
		var panel_w: float = clampf(avail_w * 0.42, 360.0, 440.0)
		var panel_y: float = maxf(top_bar_bottom + 54.0, insets.y + 76.0)
		var max_panel_h: float = maxf(vp_size.y - panel_y - insets.w - 18.0, 220.0)
		if _settings_scroll != null and _settings_scroll.get_child_count() > 0:
			var content_ctrl: Control = _settings_scroll.get_child(0) as Control
			if content_ctrl != null:
				var content_h: float = content_ctrl.get_combined_minimum_size().y
				var max_scroll_h: float = maxf(max_panel_h - 132.0, 120.0)
				_settings_scroll.custom_minimum_size = Vector2(0.0, minf(content_h, max_scroll_h))
		_settings_panel.custom_minimum_size = Vector2(panel_w, 0.0)
		var panel_size: Vector2 = _settings_panel.get_combined_minimum_size()
		panel_size.x = maxf(panel_size.x, panel_w)
		panel_size.y = minf(panel_size.y, max_panel_h)
		var panel_x: float = insets.x + (avail_w - panel_size.x) * 0.5
		_settings_panel.position = Vector2(panel_x, panel_y)
		_settings_panel.size = panel_size

	if _level_up_margin != null:
		_level_up_margin.add_theme_constant_override("margin_left", int(ceil(insets.x)) + 16)
		_level_up_margin.add_theme_constant_override("margin_right", int(ceil(insets.z)) + 16)
		_level_up_margin.add_theme_constant_override("margin_top", int(ceil(insets.y)) + 16)
		_level_up_margin.add_theme_constant_override("margin_bottom", int(ceil(insets.w)) + 16)
	if _inspect_margin != null:
		_inspect_margin.add_theme_constant_override("margin_left", int(ceil(insets.x)) + 24)
		_inspect_margin.add_theme_constant_override("margin_right", int(ceil(insets.z)) + 24)
		_inspect_margin.add_theme_constant_override("margin_top", int(ceil(insets.y)) + 20)
		_inspect_margin.add_theme_constant_override("margin_bottom", int(ceil(insets.w)) + 20)
	if _inspect_panel != null:
		_inspect_panel.custom_minimum_size = Vector2(clampf(avail_w * 0.68, 520.0, 820.0), clampf(vp_size.y * 0.72, 340.0, 560.0))
	if _meta_hub_margin != null:
		_meta_hub_margin.add_theme_constant_override("margin_left", int(ceil(insets.x)) + 16)
		_meta_hub_margin.add_theme_constant_override("margin_right", int(ceil(insets.z)) + 16)
		_meta_hub_margin.add_theme_constant_override("margin_top", int(ceil(insets.y)) + 12)
		_meta_hub_margin.add_theme_constant_override("margin_bottom", int(ceil(insets.w)) + 12)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_touch_state()


func _input(event: InputEvent) -> void:
	if _meta_hub_active:
		if event is InputEventKey:
			var esc_m: InputEventKey = event
			if _meta_hub_can_close and not esc_m.echo and esc_m.pressed and (esc_m.keycode == KEY_ESCAPE or esc_m.physical_keycode == KEY_ESCAPE):
				close_meta_hub()
				meta_hub_closed.emit()
		return
	if _game_over_active or _stage_clear_active or _level_up_active:
		return

	if event is InputEventKey:
		var esc_ev: InputEventKey = event
		if not esc_ev.echo and esc_ev.pressed and (esc_ev.keycode == KEY_ESCAPE or esc_ev.physical_keycode == KEY_ESCAPE):
			if _settings_open:
				close_settings()
			else:
				open_settings()
			return

	if _settings_open:
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		_handle_touch_drag(drag)
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		# Ignore mouse events during gameplay routing; menus/overlays handle mouse clicks via Controls.
		return
	elif event is InputEventKey:
		var key_ev: InputEventKey = event
		if not key_ev.echo:
			if key_ev.keycode == KEY_SPACE or key_ev.physical_keycode == KEY_SPACE:
				if key_ev.pressed:
					_trigger_jump_visual()
					jump_pressed.emit()
				jump_held_changed.emit(key_ev.pressed)
			elif key_ev.keycode == KEY_SHIFT or key_ev.physical_keycode == KEY_SHIFT or key_ev.keycode == KEY_CTRL or key_ev.physical_keycode == KEY_CTRL:
				_slide_key_held = key_ev.pressed
				_emit_slide_if_changed(_slide_id != -1 or _sticky_slide_active or _slide_key_held)
				if _overlay != null:
					_overlay.queue_redraw()
			elif key_ev.pressed and (key_ev.keycode == KEY_F or key_ev.physical_keycode == KEY_F):
				if _interact_active:
					interact_pressed.emit()


func _is_over_top_right_buttons(pos: Vector2) -> bool:
	if _top_right_row == null or not _top_right_row.visible:
		return false
	return Rect2(_top_right_row.position, _top_right_row.size).grow(8.0).has_point(pos)


func _is_over_interact_button(pos: Vector2) -> bool:
	if _interact_button == null or not _interact_button.visible:
		return false
	return Rect2(_interact_button.position, _interact_button.size).grow(10.0).has_point(pos)


func _is_over_item_strip(pos: Vector2) -> bool:
	if _item_strip_panel == null or not _item_strip_panel.visible:
		return false
	return Rect2(_item_strip_panel.position, _item_strip_panel.size).grow(6.0).has_point(pos)


func _handle_touch_down(finger_id: int, pos: Vector2) -> void:
	if _inspect_open:
		return
	if _is_over_top_right_buttons(pos) or _is_over_interact_button(pos) or _is_over_item_strip(pos):
		return

	var vp_size: Vector2 = _get_viewport_size()
	var split_x: float = vp_size.x * STICK_ZONE_RATIO

	# Left half: floating virtual joystick.
	if pos.x < split_x:
		if _joy_id == -1:
			_joy_id = finger_id
			_joy_origin = pos
			_joy_current = pos
			_joy_output = Vector2.ZERO
			_emit_move_if_changed(Vector2.ZERO)
			if _overlay != null:
				_overlay.queue_redraw()
		return

	var jump_center: Vector2 = _get_jump_center(vp_size)
	var slide_center: Vector2 = _get_slide_center(vp_size)

	# Right half: check Jump & Slide buttons first (1.25x hit radius).
	if _jump_id == -1 and pos.distance_to(jump_center) <= get_jump_hit_radius():
		_jump_id = finger_id
		_jump_origin = pos
		_jump_drag_mm = Vector2.ZERO
		_jump_slop_passed = false
		_trigger_jump_visual()
		jump_pressed.emit()
		jump_held_changed.emit(true)
		if _overlay != null:
			_overlay.queue_redraw()
		return

	if _slide_id == -1 and pos.distance_to(slide_center) <= get_slide_hit_radius():
		_slide_id = finger_id
		_slide_origin = pos
		_slide_drag_mm = Vector2.ZERO
		_slide_slop_passed = false
		if _sticky_slide_enabled:
			_sticky_slide_active = not _sticky_slide_active
			_emit_slide_if_changed(_sticky_slide_active or _slide_key_held)
		else:
			_emit_slide_if_changed(true)
		if _overlay != null:
			_overlay.queue_redraw()
		return

	# Right half (off buttons): dedicated free-look camera carve slot.
	if _cam_id == -1:
		_cam_id = finger_id
		_cam_last_pos = pos


func _emit_carve_look(rel_mm: Vector2, speed_mm_s: float) -> void:
	var rel_sq: float = rel_mm.length_squared()
	if rel_sq <= 0.000001 or rel_sq > CARVE_SPIKE_LIMIT_MM_SQ:
		return
	var t: float = clampf((speed_mm_s - CARVE_ACCEL_MIN_MM_S) / (CARVE_ACCEL_MAX_MM_S - CARVE_ACCEL_MIN_MM_S), 0.0, 1.0)
	var smooth_t: float = t * t * (3.0 - 2.0 * t)
	var accel_mult: float = lerpf(CARVE_ACCEL_MIN_MULT, CARVE_ACCEL_MAX_MULT, smooth_t)
	var rad_per_mm: float = deg_to_rad(CARVE_BASE_DEG_PER_MM) * accel_mult
	look_delta.emit(-rel_mm.x * rad_per_mm, rel_mm.y * rad_per_mm * CARVE_PITCH_SCALE)


func _compute_drag_mm(drag: InputEventScreenDrag) -> Array[Variant]:
	var dpi: float = TouchLayoutManager.get_dpi()
	var win_px_per_mm: float = maxf(dpi / 25.4, 0.001)
	if drag.screen_relative.length_squared() > 0.00001:
		var rel_mm: Vector2 = drag.screen_relative / win_px_per_mm
		var vel_mm_s: float = (drag.screen_velocity / win_px_per_mm).length()
		return [rel_mm, vel_mm_s]
	var c_px_per_mm: float = maxf(TouchLayoutManager.get_canvas_pixels_per_mm(_overlay), 0.001)
	var fb_rel_mm: Vector2 = drag.relative / c_px_per_mm
	var fb_vel_mm_s: float = (drag.velocity / c_px_per_mm).length()
	return [fb_rel_mm, fb_vel_mm_s]


func _handle_touch_drag(drag: InputEventScreenDrag) -> void:
	var finger_id: int = drag.index
	if finger_id == _cam_id:
		_cam_last_pos = drag.position
		var data: Array[Variant] = _compute_drag_mm(drag)
		_emit_carve_look(data[0] as Vector2, float(data[1]))
		return

	# Drag-through camera orbiting from Jump or Slide finger whenever _cam_id == -1.
	if finger_id == _jump_id:
		if _cam_id == -1:
			var jdata: Array[Variant] = _compute_drag_mm(drag)
			var jrel_mm: Vector2 = jdata[0] as Vector2
			if jrel_mm.length_squared() <= CARVE_SPIKE_LIMIT_MM_SQ:
				if not _jump_slop_passed:
					_jump_drag_mm += jrel_mm
					if _jump_drag_mm.length_squared() >= TAP_SLOP_MM_SQ:
						_jump_slop_passed = true
				if _jump_slop_passed:
					_emit_carve_look(jrel_mm, float(jdata[1]))
		return

	if finger_id == _slide_id:
		if _cam_id == -1:
			var sdata: Array[Variant] = _compute_drag_mm(drag)
			var srel_mm: Vector2 = sdata[0] as Vector2
			if srel_mm.length_squared() <= CARVE_SPIKE_LIMIT_MM_SQ:
				if not _slide_slop_passed:
					_slide_drag_mm += srel_mm
					if _slide_drag_mm.length_squared() >= TAP_SLOP_MM_SQ:
						_slide_slop_passed = true
				if _slide_slop_passed:
					_emit_carve_look(srel_mm, float(sdata[1]))
		return

	if finger_id != _joy_id:
		return

	var stick_radius: float = maxf(get_stick_radius(), 1.0)
	var raw_rel: Vector2 = drag.position - _joy_origin
	var raw_dist: float = raw_rel.length()

	var offset: Vector2 = raw_rel
	var dist: float = raw_dist
	if dist > stick_radius:
		offset = offset / dist * stick_radius
		dist = stick_radius

	_joy_current = _joy_origin + offset

	var norm_mag: float = dist / stick_radius
	if norm_mag <= STICK_DEADZONE:
		_joy_output = Vector2.ZERO
	else:
		var scaled: float = (norm_mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
		_joy_output = offset.normalized() * clampf(scaled, 0.0, 1.0)

	_emit_move_if_changed(_joy_output)
	if _overlay != null:
		_overlay.queue_redraw()


func _handle_touch_up(finger_id: int) -> void:
	if finger_id == _joy_id:
		_joy_id = -1
		_joy_output = Vector2.ZERO
		_emit_move_if_changed(Vector2.ZERO)
		if _overlay != null:
			_overlay.queue_redraw()
	elif finger_id == _cam_id:
		_cam_id = -1
	elif finger_id == _jump_id:
		_jump_id = -1
		_jump_drag_mm = Vector2.ZERO
		_jump_slop_passed = false
		jump_held_changed.emit(false)
		if _overlay != null:
			_overlay.queue_redraw()
	elif finger_id == _slide_id:
		_slide_id = -1
		_slide_drag_mm = Vector2.ZERO
		_slide_slop_passed = false
		if not _sticky_slide_enabled:
			_emit_slide_if_changed(_slide_key_held)
		if _overlay != null:
			_overlay.queue_redraw()


func _process(delta: float) -> void:
	var needs_redraw: bool = false
	if not _settings_open:
		if _jump_flash_timer > 0.0:
			_jump_flash_timer = maxf(_jump_flash_timer - delta, 0.0)
			needs_redraw = true

		if _damage_flash_timer > 0.0:
			_damage_flash_timer = maxf(_damage_flash_timer - delta, 0.0)
			needs_redraw = true

		if _tracked_player != null and _tracked_camera != null and not _game_over_active and not _stage_clear_active and not _level_up_active:
			needs_redraw = true
			_update_spd_text(false)

		if not _game_over_active and not _stage_clear_active and not _level_up_active:
			if _joy_id == -1:
				var kb_move: Vector2 = _read_keyboard_move()
				_emit_move_if_changed(kb_move)
			var key_yaw: float = 0.0
			if Input.is_physical_key_pressed(KEY_Q):
				key_yaw += KEY_LOOK_SPEED * delta
			if Input.is_physical_key_pressed(KEY_E):
				key_yaw -= KEY_LOOK_SPEED * delta
			if absf(key_yaw) > 0.0001:
				look_delta.emit(key_yaw, 0.0)

		if _toast_timer > 0.0:
			_toast_timer = maxf(_toast_timer - delta, 0.0)
			if _toast_timer <= 0.0 and _toast_panel != null:
				_toast_panel.visible = false
		if _event_banner_timer > 0.0:
			_event_banner_timer = maxf(_event_banner_timer - delta, 0.0)
			if _event_banner_timer <= 0.0 and _event_banner_panel != null:
				_event_banner_panel.visible = false
				_layout_hud()
	elif _speedline_ring != null and _speedline_ring.visible:
		_speedline_ring.visible = false

	if _spd_label != null and _spd_pop_scale > 1.001:
		var dt: float = minf(delta, 0.05)
		_spd_pop_scale = lerpf(_spd_pop_scale, 1.0, 1.0 - exp(-SPD_POP_DECAY_RATE * dt))
		if _spd_pop_scale <= 1.001:
			_spd_pop_scale = 1.0
		_spd_label.scale = Vector2(_spd_pop_scale, _spd_pop_scale)

	if needs_redraw and _overlay != null:
		_overlay.queue_redraw()

	if _level_up_active and _modal_lock_active:
		var elapsed_ms: int = Time.get_ticks_msec() - _modal_open_ms
		if elapsed_ms >= MODAL_TAP_LOCK_MS:
			_modal_lock_active = false
			_apply_modal_card_borders(0.0)
		else:
			var flash_t: float = 1.0 - (float(elapsed_ms) / float(MODAL_TAP_LOCK_MS))
			_apply_modal_card_borders(flash_t)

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


func _emit_slide_if_changed(held: bool) -> void:
	if held != _last_emitted_slide:
		_last_emitted_slide = held
		slide_changed.emit(held)


func _trigger_jump_visual() -> void:
	_jump_flash_timer = 0.14


func _compute_spd_tenths() -> int:
	var spd: float = _cached_horiz_spd
	if _tracked_player != null and _tracked_player.has_method("get_horizontal_speed"):
		spd = maxf(float(_tracked_player.get_horizontal_speed()), 0.0)
	return int(round(spd * 10.0))


func set_speed_visuals(horiz_spd: float) -> void:
	var safe_spd: float = maxf(horiz_spd, 0.0)
	_cached_horiz_spd = safe_spd
	if _speedline_ring != null:
		if _settings_open or _game_over_active or _level_up_active or not _speedlines_enabled:
			_speedline_ring.visible = false
		else:
			_speedline_ring.set_speed(safe_spd)
	_update_spd_text(false)


func reset_speed_hud() -> void:
	_cached_horiz_spd = 0.0
	_last_spd_int = -1
	_last_spd_tenths = -1
	_spd_tier = 0
	_spd_pop_scale = 1.0
	if _speedline_ring != null:
		_speedline_ring.set_speed(0.0)
	if _spd_label != null:
		_spd_label.scale = Vector2.ONE
		_spd_label.add_theme_color_override("font_color", SPD_COL_WHITE)
		_spd_label.text = "SPD 0"
	_update_spd_text(true)


func set_minimap_texture(tex: Texture2D) -> void:
	if _minimap_overlay != null:
		_minimap_overlay.set_map_texture(tex)


func set_radar_frame_state(
	player_pos: Vector3,
	cam_yaw: float,
	horiz_spd: float,
	aura_radius_m: float,
	enemy_positions: PackedVector3Array,
	enemy_count: int,
	shrine_pos: PackedVector3Array,
	shrine_done: PackedByteArray,
	shrine_count: int,
	chest_pos: PackedVector3Array,
	chest_opened: PackedByteArray,
	chest_count: int,
	portal_pos: Vector3,
	portal_valid: bool,
	portal_active: bool,
	delta: float,
	miniboss_pos: Vector3 = Vector3.ZERO,
	miniboss_active: bool = false,
	super_gem_pos: PackedVector3Array = PackedVector3Array(),
	super_gem_count: int = 0,
	portal_state: int = -1
) -> void:
	var hide_hud: bool = _settings_open or _inspect_open or _game_over_active or _stage_clear_active or _level_up_active or _meta_hub_active
	if _interact_button != null:
		var want_ib: bool = _interact_active and not hide_hud
		if _interact_button.visible != want_ib:
			_interact_button.visible = want_ib
	if _edge_indicator_overlay != null:
		_edge_indicator_overlay.visible = not hide_hud
		if not hide_hud:
			_edge_indicator_overlay.set_frame_state(
				_tracked_camera,
				player_pos,
				shrine_pos,
				shrine_done,
				shrine_count,
				portal_pos,
				portal_valid,
				portal_active,
				miniboss_pos,
				miniboss_active,
				portal_state
			)
	if _minimap_overlay != null:
		_minimap_overlay.visible = not hide_hud
		if not hide_hud:
			_minimap_overlay.set_frame_state(
				player_pos,
				cam_yaw,
				horiz_spd,
				aura_radius_m,
				enemy_positions,
				enemy_count,
				shrine_pos,
				shrine_done,
				shrine_count,
				chest_pos,
				chest_opened,
				chest_count,
				portal_pos,
				portal_valid,
				portal_active,
				delta,
				miniboss_pos,
				miniboss_active,
				super_gem_pos,
				super_gem_count,
				portal_state
			)


func set_extra_pois(poi_pos: PackedVector3Array, poi_kind: PackedByteArray, poi_count: int) -> void:
	if _minimap_overlay != null:
		_minimap_overlay.set_extra_pois(poi_pos, poi_kind, poi_count)


var _last_stats_text: String = ""
var _last_spd_text: String = ""


func _update_stats_text() -> void:
	if _stats_label == null:
		return
	var fps: int = int(Engine.get_frames_per_second())
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var new_text: String = "%d FPS  |  %d Draws  |  %d Enemies" % [fps, draws, _enemy_count]
	var changed: bool = false
	if new_text != _last_stats_text or _stats_label.text != new_text:
		_last_stats_text = new_text
		_stats_label.text = new_text
		changed = true
	var spd_changed: bool = _update_spd_text(false)
	if (changed or spd_changed) and _stats_panel != null:
		_stats_panel.size = _stats_panel.get_combined_minimum_size()


func _update_spd_text(force: bool) -> bool:
	if _spd_label == null:
		return false
	var spd: float = _cached_horiz_spd
	if _tracked_player != null and _tracked_player.has_method("get_horizontal_speed"):
		spd = maxf(float(_tracked_player.get_horizontal_speed()), 0.0)
	var spd_int: int = int(round(spd))
	if not force and spd_int == _last_spd_int:
		return false
	_last_spd_int = spd_int
	_last_spd_tenths = spd_int * 10
	var spd_text: String = "SPD %d" % spd_int
	var text_changed: bool = false
	if spd_text != _last_spd_text or _spd_label.text != spd_text:
		_last_spd_text = spd_text
		_spd_label.text = spd_text
		text_changed = true

	var new_tier: int = 0
	var tier_col: Color = SPD_COL_WHITE
	if spd_int >= SPD_TIER_MAG:
		new_tier = 3
		tier_col = SPD_COL_MAG
	elif spd_int >= SPD_TIER_GOLD:
		new_tier = 2
		tier_col = SPD_COL_GOLD
	elif spd_int >= SPD_TIER_CYAN:
		new_tier = 1
		tier_col = SPD_COL_CYAN

	if new_tier != _spd_tier or force:
		_spd_label.add_theme_color_override("font_color", tier_col)
		if new_tier > _spd_tier and not force:
			_spd_pop_scale = SPD_POP_SCALE
			_spd_label.pivot_offset = _spd_label.size * 0.5
			_spd_label.scale = Vector2(_spd_pop_scale, _spd_pop_scale)
		_spd_tier = new_tier
	return text_changed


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
	if _overheal_bar_fill != null:
		var oh_ratio: float = clampf(_overheal / _max_overheal, 0.0, 1.0) if _max_overheal > 0.0 else 0.0
		_overheal_bar_fill.visible = oh_ratio > 0.001
		_overheal_bar_fill.anchor_right = oh_ratio
	if _shield_bar_fill != null:
		var s_ratio: float = clampf(_shield / _max_shield, 0.0, 1.0) if _max_shield > 0.0 else 0.0
		_shield_bar_fill.visible = s_ratio > 0.001
		_shield_bar_fill.anchor_right = s_ratio
	if _hp_label != null:
		var txt: String = "%d / %d" % [int(ceil(_hp)), int(round(_max_hp))]
		if _overheal >= 0.5:
			txt += "  +%d" % int(ceil(_overheal))
		if _shield >= 0.5:
			txt += "  S:%d" % int(ceil(_shield))
		_hp_label.text = txt


func _update_xp_visual() -> void:
	var ratio: float = clampf(float(_xp) / float(maxi(_xp_to_next, 1)), 0.0, 1.0)
	if _xp_bar_fill != null:
		_xp_bar_fill.anchor_right = ratio
	if _xp_level_label != null:
		_xp_level_label.text = "LV %d" % _level
	if _xp_value_label != null:
		_xp_value_label.text = "%d / %d XP" % [_xp, _xp_to_next]


func _update_kills_text() -> void:
	if _kills_label != null:
		_kills_label.text = "Kills: %d" % _kills


func _update_timer_text() -> void:
	if _timer_label != null:
		_timer_label.text = _format_time(_run_time_sec)


func _update_gold_text() -> void:
	if _gold_label != null:
		_gold_label.text = "%dG" % _gold
	if _chest_cost_label != null:
		if _next_chest_cost <= 0:
			_chest_cost_label.text = "Chest: FREE"
			_chest_cost_label.add_theme_color_override("font_color", Color(0.36, 0.96, 0.48, 0.98))
		else:
			_chest_cost_label.text = "Chest: %dG" % _next_chest_cost
			var affordable: bool = _gold >= _next_chest_cost
			_chest_cost_label.add_theme_color_override(
				"font_color",
				Color(0.36, 0.96, 0.48, 0.98) if affordable else Color(0.84, 0.88, 0.94, 0.72)
			)


func _format_time(elapsed_seconds: float) -> String:
	var total_sec: int = maxi(int(floor(elapsed_seconds)), 0)
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	return "%02d:%02d" % [mins, secs]


func _get_viewport_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector2(1280.0, 800.0)
	return vp.get_visible_rect().size


func _get_safe_insets() -> Vector4:
	var d: Dictionary = TouchLayoutManager.get_safe_insets(_overlay)
	return Vector4(
		float(d.get("left", 0.0)),
		float(d.get("top", 0.0)),
		float(d.get("right", 0.0)),
		float(d.get("bottom", 0.0))
	)


func _get_jump_center(vp_size: Vector2) -> Vector2:
	var insets: Vector4 = _get_safe_insets()
	var jump_r: float = get_jump_radius()
	return Vector2(
		vp_size.x - insets.z - BASE_JUMP_MARGIN_RIGHT - jump_r,
		vp_size.y - insets.w - BASE_JUMP_MARGIN_BOTTOM - jump_r
	)


func _get_slide_center(vp_size: Vector2) -> Vector2:
	var sep: float = (get_jump_radius() + get_slide_radius()) * 1.32
	return _get_jump_center(vp_size) + BASE_SLIDE_OFFSET_DIR * sep


func _draw_overlay(canvas: Control) -> void:
	var vp_size: Vector2 = _get_viewport_size()
	var eff_scale: float = get_effective_scale()
	var ring_scale: float = clampf(eff_scale, 0.85, 1.45)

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

	if _game_over_active or _level_up_active:
		return

	# Compact under-foot hero HP bar (~56x7px with dark outline) projected straight below feet.
	if _tracked_player != null and _tracked_camera != null:
		var foot_world: Vector3 = _tracked_player.global_position + FOOT_HP_WORLD_OFFSET
		if not _tracked_camera.is_position_behind(foot_world):
			var foot_screen: Vector2 = _tracked_camera.unproject_position(foot_world)
			var bar_x: float = floor(foot_screen.x - FOOT_HP_WIDTH * 0.5)
			var bar_y: float = floor(foot_screen.y + 8.0)
			var ratio: float = clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
			var outline_rect := Rect2(
				bar_x - FOOT_HP_BORDER,
				bar_y - FOOT_HP_BORDER,
				FOOT_HP_WIDTH + FOOT_HP_BORDER * 2.0,
				FOOT_HP_HEIGHT + FOOT_HP_BORDER * 2.0
			)
			var bg_rect := Rect2(bar_x, bar_y, FOOT_HP_WIDTH, FOOT_HP_HEIGHT)
			var fill_rect := Rect2(bar_x, bar_y, FOOT_HP_WIDTH * ratio, FOOT_HP_HEIGHT)
			var fill_col := Color(0.24, 0.90, 0.42, 0.98)
			if ratio <= 0.28:
				fill_col = Color(0.98, 0.26, 0.22, 0.98)
			elif ratio <= 0.55:
				fill_col = Color(0.98, 0.74, 0.18, 0.98)
			canvas.draw_rect(outline_rect, Color(0.03, 0.04, 0.06, 0.92))
			canvas.draw_rect(bg_rect, Color(0.32, 0.08, 0.10, 0.94))
			if ratio > 0.0:
				canvas.draw_rect(fill_rect, fill_col)

	# Rear Threat Arcs on a central ellipse (up to 4, zero center clutter, zero allocations).
	if not _settings_open and _rear_threat_count > 0 and _rear_arc_pts.size() >= REAR_ARC_SEGMENTS:
		var ec: Vector2 = vp_size * 0.5
		var erx: float = minf(vp_size.x * 0.24, 240.0)
		var ery: float = minf(vp_size.y * 0.28, 180.0)
		var pulse_wave: float = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.022)
		for ti: int in range(_rear_threat_count):
			var ang: float = _rear_threat_angles[ti] - PI * 0.5
			var urg: float = _rear_threat_urgencies[ti]
			var is_urgent: bool = urg >= 0.8
			var half_span: float = 0.26 if is_urgent else 0.20
			var seg_step: float = (half_span * 2.0) / float(REAR_ARC_SEGMENTS - 1)
			var start_ang: float = ang - half_span
			for si: int in range(REAR_ARC_SEGMENTS):
				var sa: float = start_ang + seg_step * float(si)
				_rear_arc_pts[si] = Vector2(ec.x + cos(sa) * erx, ec.y + sin(sa) * ery)
			var arc_col: Color
			var arc_w: float
			if is_urgent:
				arc_col = Color(1.0, 0.16, 0.18, 0.94 * pulse_wave)
				arc_w = 7.5 * ring_scale
			else:
				var a_val: float = 0.78 if urg >= 0.4 else 0.48
				arc_col = Color(1.0, 0.72, 0.16, a_val)
				arc_w = 5.5 * ring_scale
			canvas.draw_polyline(_rear_arc_pts, Color(0.04, 0.02, 0.03, 0.52 * arc_col.a), arc_w + 2.5 * ring_scale, true)
			canvas.draw_polyline(_rear_arc_pts, arc_col, arc_w, true)

	var font: Font = ThemeDB.fallback_font
	var stick_r: float = get_stick_radius()
	var nub_r: float = get_stick_nub_radius()
	# Floating virtual thumbstick when active; home anchor guide when idle or previewing scale in settings.
	if _joy_id != -1:
		canvas.draw_circle(_joy_origin, stick_r, Color(0.06, 0.09, 0.14, 0.34))
		canvas.draw_arc(_joy_origin, stick_r, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.46), 3.0 * ring_scale, true)
		canvas.draw_circle(_joy_current, nub_r, Color(1.0, 1.0, 1.0, 0.62))
		canvas.draw_arc(_joy_current, nub_r, 0.0, TAU, 32, Color(0.08, 0.12, 0.18, 0.45), 2.0 * ring_scale, true)
	else:
		var home_c: Vector2 = get_stick_home_center(vp_size)
		var bg_a: float = 0.34 if _settings_open else 0.16
		var ring_a: float = 0.64 if _settings_open else 0.28
		var nub_a: float = 0.56 if _settings_open else 0.24
		canvas.draw_circle(home_c, stick_r, Color(0.06, 0.09, 0.14, bg_a))
		canvas.draw_arc(home_c, stick_r, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, ring_a), 2.6 * ring_scale, true)
		canvas.draw_circle(home_c, nub_r, Color(1.0, 1.0, 1.0, nub_a))
		canvas.draw_arc(home_c, nub_r, 0.0, TAU, 32, Color(0.08, 0.12, 0.18, ring_a * 0.72), 2.0 * ring_scale, true)

	# Bottom-right Slide button, tucked in an inward arc upper-left of Jump.
	var slide_center: Vector2 = _get_slide_center(vp_size)
	var slide_r: float = get_slide_radius()
	var slide_pressed: bool = _slide_id != -1 or _slide_key_held or _sticky_slide_active
	var slide_draw_r: float = slide_r * (0.93 if slide_pressed else 1.0)
	var slide_fill: Color = Color(0.24, 0.78, 0.96, 0.68) if slide_pressed else Color(0.05, 0.08, 0.12, 0.44 if _settings_open else 0.36)
	var slide_ring: Color = Color(0.84, 0.96, 1.0, 0.92) if slide_pressed else Color(0.72, 0.92, 1.0, 0.76 if _settings_open else 0.56)

	canvas.draw_circle(slide_center, slide_draw_r, slide_fill)
	canvas.draw_arc(slide_center, slide_draw_r, 0.0, TAU, 44, slide_ring, 2.6 * ring_scale, true)
	if font != null:
		var s_text: String = "SLIDE"
		var s_size: int = clampi(int(round(16.0 * eff_scale)), 12, 34)
		var s_dim: Vector2 = font.get_string_size(s_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, s_size)
		canvas.draw_string(
			font,
			Vector2(slide_center.x - s_dim.x * 0.5, slide_center.y + s_dim.y * 0.30),
			s_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			s_size,
			Color(1.0, 1.0, 1.0, 0.94)
		)

	# Bottom-right Jump button, anchored tightly in the corner and expanding inward.
	var jump_center: Vector2 = _get_jump_center(vp_size)
	var jump_r: float = get_jump_radius()
	var is_pressed: bool = _jump_id != -1 or _jump_flash_timer > 0.0
	var draw_radius: float = jump_r * (0.93 if is_pressed else 1.0)
	var fill_color: Color = Color(0.98, 0.56, 0.24, 0.68) if is_pressed else Color(0.05, 0.08, 0.12, 0.46 if _settings_open else 0.38)
	var ring_color: Color = Color(1.0, 0.94, 0.82, 0.92) if is_pressed else Color(1.0, 1.0, 1.0, 0.80 if _settings_open else 0.60)

	canvas.draw_circle(jump_center, draw_radius, fill_color)
	canvas.draw_arc(jump_center, draw_radius, 0.0, TAU, 48, ring_color, 3.0 * ring_scale, true)

	if font != null:
		var text: String = "JUMP"
		var font_size: int = clampi(int(round(20.0 * eff_scale)), 14, 42)
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size)
		var text_pos := Vector2(
			jump_center.x - text_size.x * 0.5,
			jump_center.y + text_size.y * 0.30
		)
		canvas.draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(1.0, 1.0, 1.0, 0.95))
