extends Node2D

## Dotted warm antique-brass pixel orbital guides centered on the Primordial Core.

const RING_RADII: Array[float] = [180.0, 325.0, 480.0]


func _draw() -> void:
	var col := Color(0.84, 0.68, 0.36, 0.22)
	for r in RING_RADII:
		var count := int(round(TAU * r / 22.0))
		for i in range(count):
			var a := TAU * float(i) / float(count)
			var px := roundf(cos(a) * r / 3.0) * 3.0
			var py := roundf(sin(a) * r / 3.0) * 3.0
			draw_rect(Rect2(px - 1.5, py - 1.5, 3.0, 3.0), col)
