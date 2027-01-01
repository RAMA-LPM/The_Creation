extends Node2D

## Rotating stepped antique-brass pixel compass rings framing the Primordial Core.

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var brass_hi := Color(0.96, 0.82, 0.42, 0.56)
	var brass_mid := Color(0.80, 0.62, 0.30, 0.34)
	# Inner dotted brass ring
	for i in range(28):
		if i % 7 == 0:
			continue
		var a := float(i) * (TAU / 28.0) + _time * 0.14
		var px := roundf(cos(a) * 68.0 / 3.0) * 3.0
		var py := roundf(sin(a) * 68.0 / 3.0) * 3.0
		draw_rect(Rect2(px - 1.5, py - 1.5, 3.0, 3.0), brass_hi)

	# Outer counter-rotating compass ticks
	for j in range(12):
		var b := float(j) * (TAU / 12.0) - _time * 0.08
		var is_card := j % 3 == 0
		var rad := 90.0 if is_card else 86.0
		var sz := 6.0 if is_card else 3.0
		var px := roundf(cos(b) * rad / 3.0) * 3.0
		var py := roundf(sin(b) * rad / 3.0) * 3.0
		draw_rect(Rect2(px - sz * 0.5, py - sz * 0.5, sz, sz), brass_hi if is_card else brass_mid)
