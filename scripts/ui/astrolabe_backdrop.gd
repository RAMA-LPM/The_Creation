extends Control
class_name AstrolabeBackdrop

## Renders crisp slowly rotating brass-and-starlight astrolabe rings and star motes
## for the Main Menu observatory backdrop (Layer 11.5 anti-slop identity).

var _t: float = 0.0
var _stars: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	for _i in range(95):
		_stars.append({
			"nx": rng.randf(),
			"ny": rng.randf(),
			"r": rng.randf_range(0.7, 1.9),
			"phase": rng.randf_range(0.0, TAU),
			"spd": rng.randf_range(0.7, 2.2),
			"tint": Color(0.96, 0.90, 0.72) if rng.randf() > 0.65 else Color(0.72, 0.86, 1.0),
		})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var sz := size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var c := sz * 0.5

	# Twinkling starfield across the drifting nebula
	for st in _stars:
		var a := 0.30 + 0.55 * (0.5 + 0.5 * sin(_t * float(st["spd"]) + float(st["phase"])))
		var col: Color = st["tint"]
		col.a = a
		draw_circle(Vector2(float(st["nx"]) * sz.x, float(st["ny"]) * sz.y), float(st["r"]), col)

	# Delicate rotating brass astrolabe rings behind MenuPanel
	var brass := Color(0.84, 0.70, 0.38, 0.24)
	var brass_soft := Color(0.72, 0.62, 0.38, 0.14)
	var star_cyan := Color(0.56, 0.82, 0.98, 0.18)

	draw_arc(c, 276.0, 0.0, TAU, 96, brass_soft, 1.0, true)
	draw_arc(c, 316.0, _t * 0.05, _t * 0.05 + PI * 1.35, 72, brass, 1.4, true)
	draw_arc(c, 316.0, _t * 0.05 + PI * 1.5, _t * 0.05 + TAU * 0.95, 32, star_cyan, 1.2, true)
	draw_arc(c, 385.0, -_t * 0.03, -_t * 0.03 + PI * 0.75, 48, brass_soft, 1.0, true)
	draw_arc(c, 385.0, -_t * 0.03 + PI, -_t * 0.03 + PI * 1.75, 48, brass_soft, 1.0, true)

	# Crisp radial astrolabe degree ticks on the 296px meridian ring
	for i in range(48):
		var ang := float(i) * (TAU / 48.0) + _t * 0.02
		var dir := Vector2(cos(ang), sin(ang))
		var inner_r := 284.0 if i % 6 == 0 else 290.0
		var tick_col := brass if i % 6 == 0 else brass_soft
		draw_line(c + dir * inner_r, c + dir * 298.0, tick_col, 1.2 if i % 6 == 0 else 0.9, true)

	# Cardinal diamond nodes orbiting slowly
	for k in range(4):
		var a := float(k) * (PI * 0.5) + _t * 0.05
		var pos := c + Vector2(cos(a), sin(a)) * 316.0
		draw_circle(pos, 3.0, Color(0.96, 0.84, 0.48, 0.58))

	# Subtle celestial horizon rule lines left & right
	draw_line(Vector2(48, c.y), Vector2(c.x - 290, c.y), brass_soft, 1.0)
	draw_line(Vector2(c.x + 290, c.y), Vector2(sz.x - 48, c.y), brass_soft, 1.0)
