extends RefCounted
class_name UIStyles

## Shared obsidian-and-antique-brass semantic UI style factory.
## Gives buttons, panels, biome cards, and 7-Era progress bars clear visual hierarchy.


static func apply_primary_button(btn: Button) -> void:
	if btn == null:
		return
	var normal := _make_box(Color(0.32, 0.24, 0.09, 0.98), Color(0.92, 0.76, 0.34, 0.98), 1, 2, 3)
	var hover := _make_box(Color(0.42, 0.32, 0.12, 1.0), Color(1.0, 0.88, 0.48, 1.0), 1, 2, 3)
	var pressed := _make_box(Color(0.24, 0.18, 0.07, 1.0), Color(0.96, 0.84, 0.44, 1.0), 1, 1, 3)
	var disabled := _make_box(Color(0.11, 0.10, 0.08, 0.7), Color(0.30, 0.27, 0.20, 0.55), 1, 1, 3)
	normal.shadow_color = Color(0.92, 0.72, 0.24, 0.16)
	normal.shadow_size = 4
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.92, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.98, 0.88, 0.50, 1.0))


static func apply_accent_button(btn: Button, accent: Color, pad_h: float = 12.0, pad_v: float = 7.0) -> void:
	if btn == null:
		return
	var base_bg := Color(accent.r * 0.20, accent.g * 0.22, accent.b * 0.28, 0.96).lerp(Color(0.075, 0.095, 0.145, 0.96), 0.35)
	var hov_bg := base_bg.lightened(0.16)
	var prs_bg := base_bg.darkened(0.18)
	var n_sb := _make_box(base_bg, accent.darkened(0.18), 1, 2, 3)
	n_sb.content_margin_left = pad_h; n_sb.content_margin_right = pad_h; n_sb.content_margin_top = pad_v; n_sb.content_margin_bottom = pad_v
	var h_sb := _make_box(hov_bg, accent.lightened(0.14), 1, 2, 3)
	h_sb.content_margin_left = pad_h; h_sb.content_margin_right = pad_h; h_sb.content_margin_top = pad_v; h_sb.content_margin_bottom = pad_v
	var p_sb := _make_box(prs_bg, accent, 1, 1, 3)
	p_sb.content_margin_left = pad_h; p_sb.content_margin_right = pad_h; p_sb.content_margin_top = pad_v; p_sb.content_margin_bottom = pad_v
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_color_override("font_color", accent.lightened(0.38))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.94, 1.0))


static func apply_danger_button(btn: Button) -> void:
	if btn == null:
		return
	apply_accent_button(btn, Color(0.92, 0.34, 0.30, 1.0))


static func apply_card_accent(panel: PanelContainer, accent: Color, active: bool = false, pad_h: float = 10.0, pad_v: float = 8.0) -> void:
	if panel == null:
		return
	var bg := Color(accent.r * 0.10, accent.g * 0.11, accent.b * 0.15, 0.96).lerp(Color(0.055, 0.068, 0.108, 0.96), 0.62 if active else 0.78)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = accent.lightened(0.12) if active else accent.darkened(0.28)
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_right = 2
	sb.corner_radius_bottom_left = 2
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 5
	panel.add_theme_stylebox_override("panel", sb)


static func get_era_color(era: int) -> Color:
	match clampi(era, 1, 7):
		1:
			return Color("#b58c5e")  # Stone
		2:
			return Color("#d6ae48")  # Tribal
		3:
			return Color("#e09848")  # Bronze
		4:
			return Color("#78a6e2")  # Medieval steel
		5:
			return Color("#e87246")  # Industrial copper
		6:
			return Color("#42e4ff")  # Quantum plasma
		_:
			return Color("#ffe066")  # Cosmic sovereign gold


static func get_status_color(status_txt: String) -> Color:
	if status_txt == "Cosmic":
		return Color("#ffe066")
	if status_txt.begins_with("Era "):
		return Color("#68d6ff")
	if status_txt == "Living":
		return Color("#72e098")
	if status_txt == "Barren":
		return Color("#c4786e")
	return Color("#8ea2be")


static func style_era_progress_bar(bar: ProgressBar, era: int, collapsed: bool) -> void:
	if bar == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.08, 0.95)
	bg.border_color = Color(0.24, 0.28, 0.38, 0.85)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.38, 0.20, 0.20, 0.85) if collapsed else get_era_color(era)
	fill.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func wire_button_motion(btn: Button) -> void:
	if btn == null or btn.has_meta(&"motion_wired"):
		return
	btn.set_meta(&"motion_wired", true)
	btn.mouse_entered.connect(func() -> void:
		if btn.disabled or not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		_replace_scale_tween(btn, Vector2(1.035, 1.035), 0.10, Tween.TRANS_QUAD, Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func() -> void:
		if not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		_replace_scale_tween(btn, Vector2.ONE, 0.12, Tween.TRANS_QUAD, Tween.EASE_OUT)
	)
	btn.button_down.connect(func() -> void:
		if btn.disabled or not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		_replace_scale_tween(btn, Vector2(0.965, 0.965), 0.06, Tween.TRANS_QUAD, Tween.EASE_OUT)
	)
	btn.button_up.connect(func() -> void:
		if not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		var target := Vector2(1.035, 1.035) if btn.is_hovered() and not btn.disabled else Vector2.ONE
		_replace_scale_tween(btn, target, 0.10, Tween.TRANS_BACK, Tween.EASE_OUT)
	)


static func animate_popup_in(ctrl: Control) -> void:
	if ctrl == null or not ctrl.is_inside_tree():
		return
	var target: Control = ctrl
	var inner_panel := ctrl.find_child("PanelContainer", true, false) as Control
	if inner_panel != null:
		target = inner_panel
	if target.has_meta(&"pop_tween"):
		var old_tw: Variant = target.get_meta(&"pop_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	target.pivot_offset = target.size * 0.5 if target.size.x > 1.0 else Vector2(220.0, 180.0)
	target.scale = Vector2(0.93, 0.93)
	ctrl.modulate.a = 0.0
	var tw := ctrl.create_tween().set_parallel(true)
	tw.tween_property(target, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	target.set_meta(&"pop_tween", tw)


static func _replace_scale_tween(ctrl: Control, target_scale: Vector2, dur: float, trans: Tween.TransitionType, ease_t: Tween.EaseType) -> void:
	if ctrl.has_meta(&"scale_tween"):
		var old_tw: Variant = ctrl.get_meta(&"scale_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var tw := ctrl.create_tween()
	tw.tween_property(ctrl, "scale", target_scale, dur).set_trans(trans).set_ease(ease_t)
	ctrl.set_meta(&"scale_tween", tw)


static func _make_box(bg: Color, border: Color, bw_side: int, bw_top: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw_side
	sb.border_width_top = bw_top
	sb.border_width_right = bw_side
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb
