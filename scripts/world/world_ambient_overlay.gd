extends Node2D
class_name WorldAmbientOverlay

## Lightweight atmosphere & living-world layer inside MapRoot:
##   - Drifting soft cloud shadows across continents
##   - Small flapping bird flocks gliding over land & coasts
##   - Twinkling coastal water glints
##   - Biome-tuned drifting motes (pollen, snow, sand, sea spray, mist)
## Purely visual; zero gameplay state mutation.

var _map_w: int = WorldMapData.MAP_W
var _map_h: int = WorldMapData.MAP_H
var _art_w: float = float(WorldMapData.ART_W)
var _art_h: float = float(WorldMapData.ART_H)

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

	var dims := data.get_map_dims()
	_map_w = dims.x
	_map_h = dims.y
	_art_w = float(_map_w * WorldMapData.CELL_PX)
	_art_h = float(_map_h * WorldMapData.CELL_PX)
	var area_scale := clampf(float(_map_w * _map_h) / float(WorldMapData.MAP_W * WorldMapData.MAP_H), 1.0, 2.5)
	_rng.seed = data.surface_seed + 919

	var cloud_count := int(round(5.0 * clampf(sqrt(area_scale), 1.0, 2.2)))
	for i in range(cloud_count):
		_clouds.append({
			"pos": Vector2(_rng.randf_range(0.0, _art_w), _rng.randf_range(32.0, _art_h - 32.0)),
			"w": _rng.randf_range(76.0, 148.0),
			"h": _rng.randf_range(32.0, 56.0),
			"speed": _rng.randf_range(8.4, 17.6),
			"alpha": _rng.randf_range(0.075, 0.115),
		})

	var base_flocks := 3.0 if data.environment_type == "Frozen Land" else 5.0
	var flock_count := int(round(base_flocks * clampf(sqrt(area_scale), 1.0, 2.0)))
	for i in range(flock_count):
		var start_x := _rng.randf_range(0.0, _art_w)
		var start_y := _rng.randf_range(36.0, _art_h - 44.0)
		_birds.append({
			"pos": Vector2(start_x, start_y),
			"vx": _rng.randf_range(20.0, 34.0),
			"bob_phase": _rng.randf_range(0.0, TAU),
			"flap_spd": _rng.randf_range(6.5, 9.5),
			"count": _rng.randi_range(2, 4),
		})

	# 3. Deterministic coastal water glints along actual shallow water tiles
	if data.map_data != null:
		var target_sparkles := int(round(18.0 * area_scale))
		var tries := 0
		var max_tries := int(round(220.0 * area_scale))
		while _sparkles.size() < target_sparkles and tries < max_tries:
			tries += 1
			var cx := _rng.randi_range(6, _map_w - 7)
			var cy := _rng.randi_range(6, _map_h - 7)
			if data.map_data.get_terrain(cx, cy) == WorldMapData.Terrain.SHALLOW_WATER:
				_sparkles.append({
					"pos": Vector2(float(cx) * WorldMapData.CELL_PX + 1.0, float(cy) * WorldMapData.CELL_PX + 1.0),
					"phase": _rng.randf_range(0.0, TAU),
					"speed": _rng.randf_range(1.6, 3.2),
				})

	# 4. Biome-tuned ambient floating motes
	var mote_col := _biome_mote_color(data.environment_type)
	var mote_count := int(round(18.0 * area_scale))
	for i in range(mote_count):
		_motes.append({
			"pos": Vector2(_rng.randf_range(0.0, _art_w), _rng.randf_range(0.0, _art_h)),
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
		if p.x - float(cl["w"]) > _art_w:
			p.x = -float(cl["w"])
			p.y = _rng.randf_range(16.0, _art_h - 16.0)
		cl["pos"] = p

	for b in _birds:
		var bp: Vector2 = b["pos"]
		bp.x += float(b["vx"]) * step
		bp.y += sin(_t * 0.8 + float(b["bob_phase"])) * 2.4 * step
		if bp.x > _art_w + 16.0:
			bp.x = -16.0
			bp.y = _rng.randf_range(18.0, _art_h - 22.0)
		b["pos"] = bp

	for m in _motes:
		var mp: Vector2 = m["pos"]
		mp.x += float(m["vx"]) * step
		mp.y += float(m["vy"]) * step
		if mp.x > _art_w + 4.0:
			mp.x = -4.0
		if mp.y > _art_h + 4.0:
			mp.y = -4.0
		elif mp.y < -4.0:
			mp.y = _art_h + 4.0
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
			var ox := bp.x - float(k) * 9.0
			var oy := bp.y + float((k % 2) * 5 - 2)
			draw_line(Vector2(ox - 3.5, oy - flap * 1.8), Vector2(ox, oy + 1.0), bird_col, 1.5, false)
			draw_line(Vector2(ox, oy + 1.0), Vector2(ox + 3.5, oy - flap * 1.8), bird_col, 1.5, false)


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
