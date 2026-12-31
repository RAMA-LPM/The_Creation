extends Node2D
class_name WorldLinksOverlay

## Renders glowing cosmic portal links and traveling pulse beads between linked planets
## inside the Primordial Void (Layer 10).

var _anim_t: float = 0.0


func _ready() -> void:
	WorldManager.links_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	if WorldManager.world_links.is_empty():
		return
	_anim_t += delta
	queue_redraw()


func _draw() -> void:
	var links := WorldManager.world_links
	if links.is_empty():
		return

	for lk in links:
		var wa := WorldManager.get_world(String(lk.get("world_a", "")))
		var wb := WorldManager.get_world(String(lk.get("world_b", "")))
		if wa == null or wb == null:
			continue

		var pa := wa.void_position
		var pb := wb.void_position
		var mid := (pa + pb) * 0.5
		var to_outer := mid.normalized() if mid.length() > 8.0 else Vector2(0, -1)
		var ctrl := mid + to_outer * 68.0

		var base_col := WorldConnectionSystem.get_interaction_color(String(lk.get("last_kind", "Link")))
		var glow_col := Color(base_col.r, base_col.g, base_col.b, 0.24)
		var core_col := Color(base_col.r, base_col.g, base_col.b, 0.78)

		var pts := PackedVector2Array()
		var segs := 28
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			pts.append(_quad_bezier(pa, ctrl, pb, t))

		draw_polyline(pts, glow_col, 7.0, true)
		draw_polyline(pts, core_col, 2.0, true)

		# Traveling bidirectional energy/trade pulse beads along the link
		var t1 := fmod(_anim_t * 0.34, 1.0)
		var t2 := fmod(1.0 - _anim_t * 0.28 + 10.0, 1.0)
		var b1 := _quad_bezier(pa, ctrl, pb, t1)
		var b2 := _quad_bezier(pa, ctrl, pb, t2)
		draw_circle(b1, 5.5, Color(base_col.r, base_col.g, base_col.b, 0.42))
		draw_circle(b1, 2.8, Color(1.0, 0.98, 0.90, 0.96))
		draw_circle(b2, 4.5, Color(base_col.r, base_col.g, base_col.b, 0.36))
		draw_circle(b2, 2.2, base_col.lightened(0.35))


func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)
