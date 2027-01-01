extends Control
class_name SplashIntroOverlay

## Hand-crafted pixel-art intro splash for Aporla Studio.
## Features a warm espresso-plum backdrop, our bespoke golden pixel compass & wordmark PNG,
## rising ember sparks, crisp Pixelify Sans "mempersembahkan", and a stepped pixel-curtain
## reveal straight into the sunlit living island title screen.

signal finished

const TOTAL_DURATION := 3.45
const LOGO_TEX: Texture2D = preload("res://assets/ui/aporla_logo.png")
const PIXEL_FONT: Font = preload("res://assets/fonts/PixelifySans.ttf")

var _t: float = 0.0
var _playing: bool = false
var _emitted: bool = false
var _sparks: Array[Dictionary] = []
var _logo_rect: TextureRect
var _presents_lbl: Label
var _skip_lbl: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)
	set_process_input(false)

	var rng := RandomNumberGenerator.new()
	rng.seed = 44019
	for _i in range(32):
		_sparks.append({
			"nx": rng.randf_range(0.18, 0.82),
			"ny": rng.randf_range(0.32, 0.78),
			"spd": rng.randf_range(0.06, 0.16),
			"sz": 2.0 if rng.randf() < 0.7 else 4.0,
			"delay": rng.randf_range(0.15, 1.35),
			"col": Color("#fae06e") if rng.randf() < 0.6 else Color("#ff9c42"),
		})

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vb)

	_logo_rect = TextureRect.new()
	_logo_rect.texture = LOGO_TEX
	_logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_logo_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_logo_rect.custom_minimum_size = Vector2(388, 176)  # Exact integer 2x of 194x88!
	_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_logo_rect)

	_presents_lbl = Label.new()
	_presents_lbl.text = "mempersembahkan"
	_presents_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_presents_lbl.add_theme_font_override("font", PIXEL_FONT)
	_presents_lbl.add_theme_font_size_override("font_size", 22)
	_presents_lbl.add_theme_color_override("font_color", Color("#f2e4c4"))
	_presents_lbl.add_theme_color_override("font_shadow_color", Color("#140b0e"))
	_presents_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_presents_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_presents_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_presents_lbl)

	_skip_lbl = Label.new()
	_skip_lbl.text = "Klik untuk lewati"
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_skip_lbl.offset_top = -34.0
	_skip_lbl.offset_bottom = -12.0
	_skip_lbl.add_theme_font_override("font", PIXEL_FONT)
	_skip_lbl.add_theme_font_size_override("font_size", 13)
	_skip_lbl.add_theme_color_override("font_color", Color(0.76, 0.66, 0.56, 0.72))
	_skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_skip_lbl)


func play_intro() -> void:
	if DisplayServer.get_name() == "headless":
		_finish_now()
		return
	_t = 0.0
	_playing = true
	_emitted = false
	visible = true
	modulate = Color(1, 1, 1, 1)
	set_process(true)
	set_process_input(true)
	_apply_timeline()
	queue_redraw()


func seek_for_preview(seconds: float) -> void:
	_t = clampf(seconds, 0.0, TOTAL_DURATION)
	visible = true
	_apply_timeline()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not _playing or _t < 0.25:
		return
	if event is InputEventMouseButton and event.pressed:
		_finish_now()
	elif event is InputEventKey and event.pressed and not event.echo:
		_finish_now()


func _process(delta: float) -> void:
	if not _playing:
		return
	_t += delta
	if _t >= TOTAL_DURATION:
		_finish_now()
		return
	_apply_timeline()
	queue_redraw()


func _apply_timeline() -> void:
	var logo_a := smoothstep(0.18, 0.72, _t)
	var logo_out := 1.0 - smoothstep(2.40, 2.75, _t)
	var p_a := smoothstep(0.85, 1.35, _t)
	_logo_rect.modulate.a = logo_a * logo_out
	_presents_lbl.modulate.a = p_a * logo_out
	_skip_lbl.modulate.a = smoothstep(0.45, 0.90, _t) * logo_out * 0.75


func _finish_now() -> void:
	if _emitted:
		return
	_emitted = true
	_playing = false
	visible = false
	set_process(false)
	set_process_input(false)
	finished.emit()


func _draw() -> void:
	var sz := size
	if sz.x <= 1.0:
		return
	# Warm espresso-plum base (NOT cliché #050810 midnight navy!)
	var exit_u := smoothstep(2.55, TOTAL_DURATION, _t)
	var bg_col := Color("#1c1419")
	if exit_u <= 0.001:
		draw_rect(Rect2(Vector2.ZERO, sz), bg_col)
	else:
		# Stepped pixel-tile wipe opening outward like a sunlit curtain into the living archipelago!
		var tile := 32.0
		var cols := int(ceil(sz.x / tile))
		var rows := int(ceil(sz.y / tile))
		var ctr := Vector2(cols * 0.5, rows * 0.5)
		var max_d := ctr.length()
		for r in range(rows):
			for c in range(cols):
				var dn := Vector2(float(c) + 0.5, float(r) + 0.5).distance_to(ctr) / max_d
				if dn >= exit_u * 1.15 - 0.12:
					draw_rect(Rect2(float(c) * tile, float(r) * tile, tile, tile), bg_col)

	if exit_u < 0.35:
		# Rising warm ember pixel sparks around the logo
		var fade_sp := 1.0 - smoothstep(2.25, 2.65, _t)
		for sp in _sparks:
			var lt := _t - float(sp["delay"])
			if lt <= 0.0:
				continue
			var x := float(sp["nx"]) * sz.x
			var y := (float(sp["ny"]) - lt * float(sp["spd"])) * sz.y
			var a := clampf(sin(clampf(lt / 1.4, 0.0, 1.0) * PI), 0.0, 1.0) * fade_sp * 0.88
			var col: Color = sp["col"]
			col.a = a
			var pxsz := float(sp["sz"])
			draw_rect(Rect2(roundf(x), roundf(y), pxsz, pxsz), col)
