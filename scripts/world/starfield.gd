extends Node2D

## Deterministic crisp pixel-art cosmic starfield (square motes + '+' cross-stars).

@export var star_count: int = 420
@export var field_radius: Vector2 = Vector2(1800.0, 1200.0)
@export var rng_seed: int = 20260402

var _stars: Array[Dictionary] = []
var _time: float = 0.0


func _ready() -> void:
	_generate_stars()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _generate_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	for _i in range(star_count):
		var depth_roll := rng.randf()
		var size := 2.0
		var base_alpha := 0.42
		var is_cross := false
		if depth_roll > 0.94:
			size = 4.0
			base_alpha = 0.90
			is_cross = true
		elif depth_roll > 0.65:
			size = 3.0
			base_alpha = 0.68

		var tint_roll := rng.randf()
		var color := Color("#fff2d2")
		if tint_roll > 0.72:
			color = Color("#9ad8f4")
		elif tint_roll > 0.45:
			color = Color("#fae072")

		_stars.append({
			"pos": Vector2(
				roundf(rng.randf_range(-field_radius.x, field_radius.x) / 3.0) * 3.0,
				roundf(rng.randf_range(-field_radius.y, field_radius.y) / 3.0) * 3.0
			),
			"size": size,
			"alpha": base_alpha,
			"cross": is_cross,
			"color": color,
			"speed": rng.randf_range(0.7, 2.2),
			"phase": rng.randf_range(0.0, TAU),
		})


func _draw() -> void:
	for star in _stars:
		var twinkle := 0.60 + 0.40 * sin(_time * float(star["speed"]) + float(star["phase"]))
		var col: Color = star["color"]
		col.a = float(star["alpha"]) * twinkle
		var pos: Vector2 = star["pos"]
		var s: float = float(star["size"])
		if bool(star["cross"]) and twinkle > 0.72:
			draw_rect(Rect2(pos.x - 4.0, pos.y - 1.0, 9.0, 3.0), col)
			draw_rect(Rect2(pos.x - 1.0, pos.y - 4.0, 3.0, 9.0), col)
			draw_rect(Rect2(pos.x - 1.0, pos.y - 1.0, 3.0, 3.0), Color(1.0, 0.99, 0.92, col.a))
		else:
			draw_rect(Rect2(pos.x - s * 0.5, pos.y - s * 0.5, s, s), col)
