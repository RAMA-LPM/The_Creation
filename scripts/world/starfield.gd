extends Node2D

## Deterministic layered cosmic starfield with subtle twinkling and parallax.

@export var star_count: int = 620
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
		var size := 1.0
		var base_alpha := 0.35
		if depth_roll > 0.90:
			size = 2.4
			base_alpha = 0.85
		elif depth_roll > 0.60:
			size = 1.6
			base_alpha = 0.58

		var tint_roll := rng.randf()
		var color := Color(0.86, 0.92, 1.0, 1.0)
		if tint_roll > 0.78:
			color = Color(0.72, 0.84, 1.0, 1.0)
		elif tint_roll < 0.14:
			color = Color(1.0, 0.92, 0.78, 1.0)

		_stars.append({
			"pos": Vector2(
				rng.randf_range(-field_radius.x, field_radius.x),
				rng.randf_range(-field_radius.y, field_radius.y)
			),
			"size": size,
			"alpha": base_alpha,
			"color": color,
			"speed": rng.randf_range(0.6, 2.2),
			"phase": rng.randf_range(0.0, TAU),
		})


func _draw() -> void:
	for star in _stars:
		var twinkle := 0.72 + 0.28 * sin(_time * float(star["speed"]) + float(star["phase"]))
		var col: Color = star["color"]
		col.a = float(star["alpha"]) * twinkle
		var pos: Vector2 = star["pos"]
		var r: float = float(star["size"])
		draw_circle(pos, r, col)
