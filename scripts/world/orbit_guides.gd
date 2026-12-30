extends Node2D

## Subtle concentric orbital guides centered on the Primordial Core.

const RING_RADII: Array[float] = [180.0, 325.0, 480.0]


func _draw() -> void:
	var col := Color(0.45, 0.62, 0.86, 0.085)
	for r in RING_RADII:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, col, 1.0, true)
