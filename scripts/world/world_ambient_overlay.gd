extends Node2D
class_name WorldAmbientOverlay

## Lightweight atmosphere & living-world layer inside MapRoot:
##   - Drifting soft cloud shadows across continents
##   - Small flapping bird flocks gliding over land & coasts
##   - Twinkling coastal water glints
##   - Biome-tuned drifting motes (pollen, snow, sand, sea spray, mist)
## Purely visual; zero gameplay state mutation.

const ART_W := float(WorldMapData.ART_W)
const ART_H := float(WorldMapData.ART_H)

var _world: WorldData = null
var _clouds: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _sparkles: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind_world(data: WorldData) -> void:
	_world = data
	_clouds.clear()
	_birds.clear()
	_sparkles.clear()
	_motes.clear()
	if data == null:
		queue_redraw()
		return

	_rng.seed = data.surface_seed + 919

	# 1. Soft drifting cloud shadows (always present for spatial depth)
	for i in range(5):
		_clouds.append({
			"pos": Vector2(_rng.randf_range(0.0, ART_W), _rng.randf_range(16.0, ART_H - 16.0)),
			"w": _rng.randf_range(38.0, 68.0),
			"h": _rng.randf_range(16.0, 26.0),
			"speed": _rng.randf_range(4.2, 8.8),
			"alpha": _rng.randf_range(0.075, 0.115),
		})

	# 2. Small ambient bird flocks (skip frozen barren? keep 2 soft white gulls there!)
	var flock_count := 3 if data.environment_type == "Frozen Land" else 5
	for i in range(flock_count):
		var start_x := _rng.randf_range(0.0, ART_W)
		var start_y := _rng.randf_range(18.0, ART_H - 22.0)
		_birds.append({
			"pos": Vector2(start_x, start_y),
			"vx": _rng.randf_range(10.0, 17.0),
			"bob_phase": _rng.randf_range(0.0, TAU),
			"flap_spd": _rng.randf_range(6.5, 9.5),
			"count": _rng.randi_range(2, 4),
		})

	# 3. Deterministic coastal water glints along actual shallow water tiles
	if data.map_data != null:
		var tries := 0
		while _sparkles.size() < 18 and tries < 220:
			tries += 1
			var cx := _rng.randi_range(6, WorldMapData.MAP_W - 7)
			var cy := _rng.randi_range(6, WorldMapData.MAP_H - 7)
			if data.map_data.get_terrain(cx, cy) == WorldMapData.Terrain.SHALLOW_WATER:
				_sparkles.append({
					"pos": Vector2(float(cx) * WorldMapData.CELL_PX + 1.0, float(cy) * WorldMapData.CELL_PX + 1.0),
					"phase": _rng.randf_range(0.0, TAU),
					"speed": _rng.randf_range(1.6, 3.2),
				})

	# 4. Biome-tuned ambient floating motes
	var mote_col := _biome_mote_color(data.environment_type)
	for i in range(18):
		_motes.append({
			"pos": Vector2(_rng.randf_range(0.0, ART_W), _rng.randf_range(0.0, ART_H)),
			"vx": _rng.randf_range(3.0, 8.0) * (1.6 if data.environment_type == "Desert" else 1.0),
			"vy": _rng.randf_range(4.0, 11.0) if data.environment_type == "Frozen Land" else _rng.randf_range(-2.5, 2.5),
			"phase": _rng.randf_range(0.0, TAU),
			"color": mote_col,
		})

	queue_redraw()


func _process(delta: float) -> void:
	if _world == null or not is_visible_in_tree():
		return
	_t += delta
	var speed_scale := 0.35 if SimulationManager.is_paused() else clampf(float(SimulationManager.get_speed_multiplier()) * 0.65, 0.7, 1.8)
	var step := delta * speed_scale

	for cl in _clouds:
		var p: Vector2 = cl["pos"]
		p.x += float(cl["speed"]) * step
		if p.x - float(cl["w"]) > ART_W:
			p.x = -float(cl["w"])
			p.y = _rng.randf_range(16.0, ART_H - 16.0)
		cl["pos"] = p

	for b in _birds:
		var bp: Vector2 = b["pos"]
		bp.x += float(b["vx"]) * step
		bp.y += sin(_t * 0.8 + float(b["bob_phase"])) * 2.4 * step
		if bp.x > ART_W + 16.0:
			bp.x = -16.0
			bp.y = _rng.randf_range(18.0, ART_H - 22.0)
		b["pos"] = bp

	for m in _motes:
		var mp: Vector2 = m["pos"]
		mp.x += float(m["vx"]) * step
		mp.y += float(m["vy"]) * step
		if mp.x > ART_W + 4.0:
			mp.x = -4.0
		if mp.y > ART_H + 4.0:
			mp.y = -4.0
		elif mp.y < -4.0:
			mp.y = ART_H + 4.0
		m["pos"] = mp

	queue_redraw()


func _draw() -> void:
	if _world == null:
		return

	# 1. Soft coastal water shimmer sparkles
	for sp in _sparkles:
		var s_val := sin(_t * float(sp["speed"]) + float(sp["phase"]))
		if s_val > 0.35:
			var a := (s_val - 0.35) / 0.65 * 0.72
			var p: Vector2 = sp["pos"]
			draw_rect(Rect2(p.x, p.y, 2.0, 1.0), Color(0.84, 0.96, 1.0, a))
			if s_val > 0.78:
				draw_rect(Rect2(p.x, p.y - 1.0, 1.0, 3.0), Color(1.0, 1.0, 1.0, a * 0.7))

	# 2. Biome motes (pollen / snow / sand / spray)
	for m in _motes:
		var a := 0.25 + 0.30 * absf(sin(_t * 1.8 + float(m["phase"])))
		var col: Color = m["color"]
		col.a = a
		var p: Vector2 = m["pos"]
		draw_rect(Rect2(p.x, p.y, 1.5, 1.5), col)

	# 3. Drifting cloud shadows (pixel-stepped 2-layer rounded blotch)
	for cl in _clouds:
		var cp: Vector2 = cl["pos"]
		var w := float(cl["w"])
		var h := float(cl["h"])
		var sh := Color(0.03, 0.05, 0.10, float(cl["alpha"]))
		draw_rect(Rect2(cp.x - w * 0.5, cp.y - h * 0.32, w, h * 0.64), sh)
		draw_rect(Rect2(cp.x - w * 0.34, cp.y - h * 0.5, w * 0.68, h), sh)

	# 4. Tiny gliding ambient bird flocks
	var bird_col := Color(0.95, 0.96, 0.98, 0.85) if _world.environment_type != "Frozen Land" else Color(0.82, 0.94, 1.0, 0.85)
	for b in _birds:
		var bp: Vector2 = b["pos"]
		var cnt := int(b["count"])
		var flap := 1.0 if sin(_t * float(b["flap_spd"]) + float(b["bob_phase"])) > 0.0 else -0.5
		for k in range(cnt):
			var ox := bp.x - float(k) * 5.0
			var oy := bp.y + float((k % 2) * 3 - 1)
			draw_line(Vector2(ox - 2.0, oy - flap), Vector2(ox, oy + 0.5), bird_col, 1.0, false)
			draw_line(Vector2(ox, oy + 0.5), Vector2(ox + 2.0, oy - flap), bird_col, 1.0, false)


func _biome_mote_color(env_name: String) -> Color:
	match env_name:
		"Frozen Land":
			return Color(0.92, 0.97, 1.0)
		"Desert":
			return Color(0.96, 0.82, 0.56)
		"Ocean":
			return Color(0.76, 0.94, 1.0)
		"Mountain":
			return Color(0.86, 0.90, 0.96)
		"Forest":
			return Color(0.82, 0.98, 0.62)
		_:
			return Color(1.0, 0.95, 0.68)
