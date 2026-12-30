extends Node2D

## Subtle animated astral rings framing the central Primordial Core orb.

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# Inner slow rotating broken ring
	var inner_col := Color(0.68, 0.85, 1.0, 0.34)
	for i in range(3):
		var a := float(i) * (TAU / 3.0) + _time * 0.25
		draw_arc(Vector2.ZERO, 66.0, a, a + 1.35, 24, inner_col, 1.6, true)

	# Outer counter-rotating fine ring
	var outer_col := Color(0.52, 0.72, 0.98, 0.20)
	draw_arc(Vector2.ZERO, 88.0, 0.0, TAU, 72, outer_col, 1.0, true)
	for j in range(6):
		var b := float(j) * (TAU / 6.0) - _time * 0.12
		var p1 := Vector2(cos(b), sin(b)) * 84.0
		var p2 := Vector2(cos(b), sin(b)) * 94.0
		draw_line(p1, p2, Color(0.75, 0.88, 1.0, 0.35), 1.4, true)
