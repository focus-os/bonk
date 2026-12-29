class_name TouchLayoutManager
extends RefCounted

const CFG_PATH: String = "user://touch_layout.cfg"
const FALLBACK_DPI: float = 320.0
const MIN_TRUSTED_DPI: float = 120.0


static func get_dpi() -> float:
	var dpi: int = DisplayServer.screen_get_dpi()
	if float(dpi) >= MIN_TRUSTED_DPI:
		return float(dpi)
	return FALLBACK_DPI


static func get_canvas_pixels_per_mm(ci: CanvasItem) -> float:
	var dpi: float = get_dpi()
	var win_px_per_mm: float = dpi / 25.4
	if ci == null:
		return win_px_per_mm
	var vp: Viewport = ci.get_viewport()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if vp == null or win_size.x <= 0 or win_size.y <= 0:
		return win_px_per_mm
	var vp_size: Vector2 = vp.get_visible_rect().size
	if vp_size.y <= 0.0:
		return win_px_per_mm
	return win_px_per_mm * (vp_size.y / float(win_size.y))


static func get_safe_insets(ci: CanvasItem) -> Dictionary:
	var result := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if not (OS.has_feature("android") or OS.has_feature("ios")):
		return result
	if ci == null:
		return result
	var vp: Viewport = ci.get_viewport()
	if vp == null:
		return result
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var vp_size: Vector2 = vp.get_visible_rect().size
	if win_size.x <= 0 or win_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return result
	var sx: float = vp_size.x / float(win_size.x)
	var sy: float = vp_size.y / float(win_size.y)
	result["left"] = maxf(0.0, float(safe.position.x) * sx)
	result["top"] = maxf(0.0, float(safe.position.y) * sy)
	result["right"] = maxf(0.0, float(win_size.x - (safe.position.x + safe.size.x)) * sx)
	result["bottom"] = maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y)) * sy)
	return result


static func dp_clamped_cpx(ci: CanvasItem, dp: float, min_h_frac: float, max_h_frac: float) -> float:
	var vp_h: float = 720.0
	var win_h: float = 720.0
	if ci != null:
		var vp: Viewport = ci.get_viewport()
		if vp != null:
			var r: Rect2 = vp.get_visible_rect()
			if r.size.y > 0.0:
				vp_h = r.size.y
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.y > 0:
		win_h = float(win_size.y)
	var dpi: float = get_dpi()
	var px: float = dp * (dpi / 160.0)
	var cpx: float = px * (vp_h / maxf(win_h, 1.0))
	return clampf(cpx, vp_h * min_h_frac, vp_h * max_h_frac)


static func save_config_atomic(cfg: ConfigFile, path: String = CFG_PATH) -> Error:
	if cfg == null:
		return ERR_INVALID_PARAMETER
	var tmp_path: String = path + ".tmp"
	var err: Error = cfg.save(tmp_path)
	if err != OK:
		return err
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	err = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		DirAccess.remove_absolute(abs_tmp)
		return err
	return OK
