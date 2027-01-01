extends Control
class_name MenuCosmosBackdrop

## Live animated solar observatory vista for the asymmetric Main Menu.
## Renders a radiant Primordial Core on the right-center, rotating brass astrolabe rings,
## 4 living shaded miniature planets orbiting with subtle curved portal arcs, and drifting stars.

var _t: float = 0.0
var _stars: Array[Dictionary] = []
var _planets: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 202701
	for _i in range(95):
		_stars.append({
			"nx": _rng.randf(),
			"ny": _rng.randf(),
			"r": _rng.randf_range(0.8, 2.0),
			"phase": _rng.randf_range(0.0, TAU),
			"spd": _rng.randf_range(0.8, 2.4),
			"tint": Color(1.0, 0.94, 0.78) if _rng.randf() < 0.3 else Color(0.80, 0.90, 1.0),
		})

	_planets = [
		{
			"rx": 165.0, "ry": 74.0, "angle": 0.45, "spd": 0.16, "radius": 24.0,
			"base": Color("#2a8a68"), "lit": Color("#76d89e"), "atmo": Color("#6ee8c8"),
			"ring": false, "band": Color("#d4b85e"),
		},
		{
			"rx": 242.0, "ry": 112.0, "angle": 2.15, "spd": 0.105, "radius": 31.0,
			"base": Color("#225fa6"), "lit": Color("#54b4f0"), "atmo": Color("#68d6ff"),
			"ring": true, "band": Color("#e0f4ff"),
		},
		{
			"rx": 316.0, "ry": 146.0, "angle": 4.25, "spd": 0.072, "radius": 22.0,
			"base": Color("#9c4c24"), "lit": Color("#e8a254"), "atmo": Color("#f5b868"),
			"ring": false, "band": Color("#682c16"),
		},
		{
			"rx": 376.0, "ry": 176.0, "angle": 5.55, "spd": 0.052, "radius": 27.0,
			"base": Color("#46648c"), "lit": Color("#b4d6f8"), "atmo": Color("#a2d6ff"),
			"ring": true, "band": Color("#eef6ff"),
		},
	]


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	for p in _planets:
		p["angle"] = float(p["angle"]) + float(p["spd"]) * delta
	queue_redraw()


func _draw() -> void:
	var sz := size
	if sz.x <= 1.0:
		return
	var core_pos := Vector2(sz.x * 0.67, sz.y * 0.50)

	# 1. Twinkling deep-space starfield
	for st in _stars:
		var tw := 0.45 + 0.55 * sin(_t * float(st["spd"]) + float(st["phase"]))
		var c: Color = st["tint"]
		c.a = tw * 0.72
		draw_circle(Vector2(float(st["nx"]) * sz.x, float(st["ny"]) * sz.y), float(st["r"]), c)

	# 2. Tilted orbital brass rings & astrolabe compass ticks
	for p in _planets:
		_draw_ellipse(core_pos, float(p["rx"]), float(p["ry"]), Color(0.76, 0.62, 0.34, 0.16), 1.0)
	var ast_r := 112.0
	draw_arc(core_pos, ast_r, _t * 0.12, _t * 0.12 + TAU * 0.85, 64, Color(0.86, 0.70, 0.34, 0.32), 1.2, true)
	draw_arc(core_pos, ast_r + 18.0, -_t * 0.08, -_t * 0.08 + TAU * 0.65, 64, Color(0.56, 0.78, 0.98, 0.20), 1.0, true)
	for k in range(24):
		var a := _t * 0.06 + float(k) * (TAU / 24.0)
		var l := 8.0 if k % 6 == 0 else 4.0
		var p0 := core_pos + Vector2(cos(a), sin(a)) * (ast_r - l)
		var p1 := core_pos + Vector2(cos(a), sin(a)) * (ast_r + l * 0.5)
		draw_line(p0, p1, Color(0.92, 0.78, 0.42, 0.26), 1.0, true)

	# 3. Compute live planet positions & draw delicate curved portal arcs between them
	var positions: Array[Vector2] = []
	for p in _planets:
		var ang := float(p["angle"])
		positions.append(core_pos + Vector2(cos(ang) * float(p["rx"]), sin(ang) * float(p["ry"])))

	_draw_portal_arc(positions[0], positions[1], core_pos, Color(0.45, 0.88, 1.0, 0.34), 0.32)
	_draw_portal_arc(positions[1], positions[3], core_pos, Color(0.96, 0.82, 0.40, 0.28), 0.24)
	_draw_portal_arc(positions[0], positions[2], core_pos, Color(0.76, 0.56, 1.0, 0.24), 0.40)

	# 4. Sort planets & Primordial Core by Y so nearer planets cross in front naturally!
	var draw_list: Array[Dictionary] = []
	draw_list.append({"y": core_pos.y, "kind": "core"})
	for i in range(_planets.size()):
		draw_list.append({"y": positions[i].y, "kind": "planet", "pos": positions[i], "data": _planets[i]})
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["y"]) < float(b["y"])
	)

	for item in draw_list:
		if String(item["kind"]) == "core":
			_draw_core(core_pos)
		else:
			_draw_planet(item["pos"], item["data"])

	# 5. Subtle left-side dark vignette gradient so editorial menu text reads crisply
	for s in range(14):
		var frac := float(s) / 14.0
		var w := sz.x * 0.48 * (1.0 - frac * 0.65)
		draw_rect(Rect2(0.0, 0.0, w, sz.y), Color(0.015, 0.020, 0.036, 0.068))


func _draw_core(pos: Vector2) -> void:
	var pulse := 1.0 + 0.08 * sin(_t * 2.1)
	for i in range(6):
		var frac := float(6 - i) / 6.0
		var col := Color(0.56, 0.82, 1.0, 0.085 * (1.0 - frac * 0.55)) if i < 4 else Color(1.0, 0.94, 0.72, 0.26)
		draw_circle(pos, 72.0 * frac * pulse, col)
	draw_circle(pos, 26.0 * pulse, Color(0.88, 0.96, 1.0, 0.92))
	draw_circle(pos, 14.0 * pulse, Color(1.0, 1.0, 0.96, 1.0))


func _draw_planet(pos: Vector2, p: Dictionary) -> void:
	var r := float(p["radius"])
	var base: Color = p["base"]
	var lit: Color = p["lit"]
	var atmo: Color = p["atmo"]
	var band: Color = p["band"]
	var has_ring: bool = bool(p["ring"])

	if has_ring:
		_draw_ellipse(pos, r * 1.85, r * 0.48, Color(band.r, band.g, band.b, 0.24), 2.5)
	# Atmospheric halo
	draw_circle(pos, r * 1.28, Color(atmo.r, atmo.g, atmo.b, 0.14))
	draw_circle(pos, r * 1.12, Color(atmo.r, atmo.g, atmo.b, 0.18))
	# Shaded body + sunlit crescent
	draw_circle(pos, r, base.darkened(0.28))
	draw_circle(pos + Vector2(-r * 0.18, -r * 0.14), r * 0.82, base)
	draw_circle(pos + Vector2(-r * 0.28, -r * 0.24), r * 0.52, Color(lit.r, lit.g, lit.b, 0.65))
	# Soft organic continent/cloud streaks (rounded elliptical arcs inside sphere)
	var b1_col := Color(band.r, band.g, band.b, 0.28)
	var b2_col := Color(lit.r, lit.g, lit.b, 0.26)
	_draw_planet_band(pos + Vector2(-r * 0.14, -r * 0.12), r * 0.42, r * 0.11, b1_col)
	_draw_planet_band(pos + Vector2(r * 0.08, r * 0.26), r * 0.34, r * 0.085, b2_col)
	_draw_planet_band(pos + Vector2(-r * 0.22, -r * 0.42), r * 0.20, r * 0.055, Color(1.0, 1.0, 1.0, 0.24))
	if has_ring:
		_draw_ellipse_arc(pos, r * 1.85, r * 0.48, 0.0, PI, Color(band.r, band.g, band.b, 0.48), 2.0)


func _draw_planet_band(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(18):
		var a := float(i) * (TAU / 18.0)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_portal_arc(pa: Vector2, pb: Vector2, center: Vector2, col: Color, spd: float) -> void:
	var ctrl := (pa + pb) * 0.5 + ((pa + pb) * 0.5 - center).normalized() * -38.0
	var prev := pa
	for i in range(1, 21):
		var u := float(i) / 20.0
		var pt := (1.0 - u) * (1.0 - u) * pa + 2.0 * (1.0 - u) * u * ctrl + u * u * pb
		draw_line(prev, pt, col, 1.2, true)
		prev = pt
	var pu := fmod(_t * spd, 1.0)
	var pulse_pt := (1.0 - pu) * (1.0 - pu) * pa + 2.0 * (1.0 - pu) * pu * ctrl + pu * pu * pb
	draw_circle(pulse_pt, 2.8, Color(1.0, 0.98, 0.88, 0.88))


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	_draw_ellipse_arc(center, rx, ry, 0.0, TAU, col, width)


func _draw_ellipse_arc(center: Vector2, rx: float, ry: float, a0: float, a1: float, col: Color, width: float) -> void:
	var segs := 48
	var prev := center + Vector2(cos(a0) * rx, sin(a0) * ry)
	for i in range(1, segs + 1):
		var a := lerpf(a0, a1, float(i) / float(segs))
		var pt := center + Vector2(cos(a) * rx, sin(a) * ry)
		draw_line(prev, pt, col, width, true)
		prev = pt
