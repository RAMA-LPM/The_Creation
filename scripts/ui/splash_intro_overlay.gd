extends Control
class_name SplashIntroOverlay

## One-time cinematic opening splash: "APORLA STUDIO — MEMPERSEMBAHKAN".
## Golden spark ignites, brass astrolabe arcs draw around it, text rises with tracking,
## then smoothly dissolves into the live Main Menu. Click / Space / Enter / Esc skips anytime.

signal finished

var _elapsed: float = 0.0
var _active: bool = false
var _closing: bool = false
var _duration: float = 3.6
var _sparks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _title_lbl: Label = null
var _sub_lbl: Label = null
var _rule: ColorRect = null
var _skip_lbl: Label = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_rng.seed = 42077
	for _i in range(48):
		var ang := _rng.randf_range(0.0, TAU)
		_sparks.append({
			"ang": ang,
			"spd": _rng.randf_range(28.0, 125.0),
			"size": _rng.randf_range(1.2, 2.8),
			"delay": _rng.randf_range(0.10, 0.90),
			"col": Color(1.0, 0.90, 0.56) if _rng.randf() < 0.65 else Color(0.62, 0.88, 1.0),
		})

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "A P O R L A   S T U D I O"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 42)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62, 1.0))
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.95))
	_title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	_title_lbl.modulate.a = 0.0
	vbox.add_child(_title_lbl)

	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(rule_wrap)
	_rule = ColorRect.new()
	_rule.custom_minimum_size = Vector2(0.0, 2.0)
	_rule.color = Color(0.92, 0.76, 0.36, 0.92)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(_rule)

	_sub_lbl = Label.new()
	_sub_lbl.text = "M E M P E R S E M B A H K A N"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 15)
	_sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.96, 0.95))
	_sub_lbl.modulate.a = 0.0
	vbox.add_child(_sub_lbl)

	_skip_lbl = Label.new()
	_skip_lbl.text = "Click or press any key to skip"
	_skip_lbl.add_theme_font_size_override("font_size", 11)
	_skip_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.80, 0.55))
	_skip_lbl.anchor_left = 0.5
	_skip_lbl.anchor_right = 0.5
	_skip_lbl.anchor_top = 1.0
	_skip_lbl.anchor_bottom = 1.0
	_skip_lbl.offset_left = -120.0
	_skip_lbl.offset_right = 120.0
	_skip_lbl.offset_top = -34.0
	_skip_lbl.offset_bottom = -14.0
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_skip_lbl)


func play_intro() -> void:
	_elapsed = 0.0
	_active = true
	_closing = false
	modulate.a = 1.0
	visible = true
	_title_lbl.modulate.a = 0.0
	_sub_lbl.modulate.a = 0.0
	_rule.custom_minimum_size = Vector2(0.0, 2.0)
	queue_redraw()


func seek_for_preview(t: float) -> void:
	# Helper used strictly by visual screenshot verification
	_elapsed = t
	_active = true
	visible = true
	_apply_timeline(t)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _active or _closing:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_finish_now()
		accept_event()


func _input(event: InputEvent) -> void:
	if not _active or _closing:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		_finish_now()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _active or _closing:
		return
	_elapsed += delta
	_apply_timeline(_elapsed)
	queue_redraw()
	if _elapsed >= _duration:
		_finish_now()


func _apply_timeline(t: float) -> void:
	var title_a := clampf((t - 0.55) / 0.60, 0.0, 1.0)
	var sub_a := clampf((t - 1.15) / 0.55, 0.0, 1.0)
	var out_a := 1.0 - clampf((t - 2.95) / 0.65, 0.0, 1.0)
	_title_lbl.modulate.a = title_a * out_a
	_sub_lbl.modulate.a = sub_a * out_a
	var rule_p := clampf((t - 0.85) / 0.65, 0.0, 1.0)
	var rule_ease := 1.0 - pow(1.0 - rule_p, 3.0)
	_rule.custom_minimum_size = Vector2(310.0 * rule_ease, 2.0)
	_rule.modulate.a = out_a
	_skip_lbl.modulate.a = clampf((t - 0.6) / 0.4, 0.0, 1.0) * out_a


func _finish_now() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_active = false
		visible = false
		finished.emit()
	)


func _draw() -> void:
	if not visible:
		return
	var sz := size
	var center := sz * 0.5
	var fade_bg := 1.0 - clampf((_elapsed - 3.0) / 0.6, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.016, 0.020, 0.036, 1.0))

	# Expanding radial warm cosmic glow
	var glow_p := clampf(_elapsed / 1.1, 0.0, 1.0)
	var glow_r := lerpf(12.0, 260.0, 1.0 - pow(1.0 - glow_p, 3.0))
	for ring_i in range(6):
		var frac := float(ring_i + 1) / 6.0
		var col := Color(0.95, 0.78, 0.34, (1.0 - frac) * 0.10 * fade_bg * glow_p)
		draw_circle(center, glow_r * frac, col)

	# Drawing astrolabe brass arcs sweeping open
	var arc_p := clampf((_elapsed - 0.25) / 1.15, 0.0, 1.0)
	var arc_ease := 1.0 - pow(1.0 - arc_p, 3.0)
	var r1 := lerpf(40.0, 215.0, arc_ease)
	var r2 := lerpf(24.0, 152.0, arc_ease)
	var rot1 := _elapsed * 0.28
	var rot2 := -_elapsed * 0.42
	if arc_ease > 0.01:
		draw_arc(center, r1, rot1, rot1 + TAU * arc_ease * 0.82, 72, Color(0.86, 0.70, 0.34, 0.55 * fade_bg), 1.6, true)
		draw_arc(center, r2, rot2, rot2 + TAU * arc_ease * 0.72, 60, Color(0.54, 0.78, 0.98, 0.36 * fade_bg), 1.2, true)
		# Cardinal ticks on outer ring
		for k in range(12):
			var a := rot1 + float(k) * (TAU / 12.0)
			var p0 := center + Vector2(cos(a), sin(a)) * (r1 - 6.0)
			var p1 := center + Vector2(cos(a), sin(a)) * (r1 + 5.0)
			draw_line(p0, p1, Color(0.96, 0.84, 0.48, 0.48 * arc_ease * fade_bg), 1.2, true)

	# Star-dust ignition sparks radiating outward
	for sp in _sparks:
		var dt := _elapsed - float(sp["delay"])
		if dt <= 0.0:
			continue
		var dist := dt * float(sp["spd"])
		var life_a := clampf(1.0 - dt / 2.2, 0.0, 1.0) * fade_bg
		var pos := center + Vector2(cos(float(sp["ang"])), sin(float(sp["ang"]))) * dist
		var c: Color = sp["col"]
		c.a = life_a * 0.85
		draw_circle(pos, float(sp["size"]), c)

	# Central initial spark flash (0.0 -> 0.9s)
	if _elapsed < 1.1:
		var flash := sin(clampf(_elapsed / 1.1, 0.0, 1.0) * PI)
		draw_circle(center, 6.0 + 18.0 * flash, Color(1.0, 0.96, 0.76, 0.92 * flash))
		draw_line(center - Vector2(70.0 * flash, 0), center + Vector2(70.0 * flash, 0), Color(1.0, 0.92, 0.62, 0.72 * flash), 2.0, true)
		draw_line(center - Vector2(0, 42.0 * flash), center + Vector2(0, 42.0 * flash), Color(1.0, 0.92, 0.62, 0.72 * flash), 1.6, true)
