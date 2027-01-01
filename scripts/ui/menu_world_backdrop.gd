extends Control
class_name MenuWorldBackdrop

## Live sunlit pixel-art archipelago title backdrop powered by the real WorldMapRenderer,
## animated surf foam, drifting cloud shadows, flying birds, coastal sparkles, a living village
## castle, and wandering 16x16 pixel-art villagers & fauna.
## Zero impact on WorldManager or player saves.

const ZOOM := 2.0  # Integer 2x of 896x544 => 1792x1088 filling 1280x720 with gentle drift room!
const FOAM_INTERVAL := 0.55
const DEMO_SEED := 1041

var _map_data: WorldMapData
var _renderer: WorldMapRenderer = WorldMapRenderer.new()
var _world_root: Node2D
var _terrain_sprite: Sprite2D
var _foam_sprite: Sprite2D
var _props_sprite: Sprite2D
var _actors_layer: Node2D
var _ambient_layer: Node2D

var _t: float = 0.0
var _foam_timer: float = 0.0
var _foam_phase: bool = false
var _rng := RandomNumberGenerator.new()
var _actors: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _sprites: Dictionary = {}
var _castle_pos: Vector2 = Vector2(440.0, 268.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = DEMO_SEED + 77

	_map_data = WorldMapData.new()
	_map_data.generate(DEMO_SEED, "Grassland")
	_renderer.render_all(_map_data)

	_world_root = Node2D.new()
	_world_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_root.scale = Vector2(ZOOM, ZOOM)
	add_child(_world_root)

	_terrain_sprite = _make_sprite(_renderer.terrain_texture)
	_foam_sprite = _make_sprite(_renderer.foam_texture_a)
	_props_sprite = _make_sprite(_renderer.props_texture)

	_actors_layer = Node2D.new()
	_actors_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_actors_layer.draw.connect(_draw_actors)
	_world_root.add_child(_actors_layer)

	_ambient_layer = Node2D.new()
	_ambient_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ambient_layer.draw.connect(_draw_ambient)
	_world_root.add_child(_ambient_layer)

	_preload_sprites()
	_pick_castle_and_spawn_actors()
	_spawn_ambient()
	_apply_camera_drift()


func _make_sprite(tex: Texture2D) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.texture = tex
	_world_root.add_child(sp)
	return sp


func _preload_sprites() -> void:
	var wanted := {
		"Human": "res://assets/sprites/creatures/human.png",
		"Elf": "res://assets/sprites/creatures/elf.png",
		"Dwarf": "res://assets/sprites/creatures/dwarf.png",
		"Sheep": "res://assets/sprites/creatures/sheep.png",
		"Deer": "res://assets/sprites/creatures/deer.png",
		"Crab": "res://assets/sprites/creatures/crab.png",
		"Dragon": "res://assets/sprites/creatures/dragon.png",
		"Unicorn": "res://assets/sprites/creatures/unicorn.png",
	}
	for k in wanted.keys():
		if ResourceLoader.exists(wanted[k]):
			_sprites[k] = load(wanted[k]) as Texture2D


func _is_walkable_land(cx: int, cy: int) -> bool:
	if not _map_data.in_bounds(cx, cy):
		return false
	var t := _map_data.get_terrain(cx, cy)
	return (
		t == WorldMapData.Terrain.PLAINS
		or t == WorldMapData.Terrain.FOREST_FLOOR
		or t == WorldMapData.Terrain.SAND
		or t == WorldMapData.Terrain.HILLS
	)


func _pick_castle_and_spawn_actors() -> void:
	# Place the landmark castle in the scenic open left-center meadow so buttons never cover it!
	var best_cell := Vector2i(74, 68)
	var found := false
	for r in range(0, 22):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var cx := 74 + dx
				var cy := 66 + dy
				if _map_data.in_bounds(cx, cy) and _map_data.get_terrain(cx, cy) == WorldMapData.Terrain.PLAINS:
					best_cell = Vector2i(cx, cy)
					found = true
					break
			if found:
				break
		if found:
			break
	_castle_pos = Vector2((float(best_cell.x) + 0.5) * WorldMapData.CELL_PX, (float(best_cell.y) + 0.5) * WorldMapData.CELL_PX)

	var roster := [
		"Human", "Human", "Human", "Human", "Human",
		"Elf", "Elf", "Elf", "Dwarf", "Dwarf",
		"Sheep", "Sheep", "Sheep", "Sheep", "Deer", "Deer",
		"Crab", "Crab", "Crab", "Unicorn", "Dragon",
	]
	for kind in roster:
		var cell := best_cell
		if kind == "Dragon":
			cell = Vector2i(142, 46)
		else:
			for _a in range(40):
				var nx := clampi(best_cell.x + _rng.randi_range(-20, 46), 22, WorldMapData.MAP_W - 22)
				var ny := clampi(best_cell.y + _rng.randi_range(-18, 22), 18, WorldMapData.MAP_H - 18)
				if kind == "Crab" and _map_data.get_terrain(nx, ny) == WorldMapData.Terrain.SAND:
					cell = Vector2i(nx, ny)
					break
				elif _is_walkable_land(nx, ny):
					cell = Vector2i(nx, ny)
					break
		var pos := Vector2((float(cell.x) + 0.5) * WorldMapData.CELL_PX, (float(cell.y) + 0.5) * WorldMapData.CELL_PX)
		_actors.append({
			"kind": kind,
			"pos": pos,
			"target": pos,
			"speed": 22.0 if kind == "Dragon" else _rng.randf_range(9.0, 14.5),
			"wait": _rng.randf_range(0.0, 1.8),
			"phase": _rng.randf_range(0.0, TAU),
			"facing": 1.0 if _rng.randf() < 0.5 else -1.0,
		})


func _spawn_ambient() -> void:
	for _i in range(6):
		_clouds.append({
			"x": _rng.randf_range(0.0, float(WorldMapData.ART_W)),
			"y": _rng.randf_range(40.0, float(WorldMapData.ART_H) - 40.0),
			"w": _rng.randf_range(76.0, 148.0),
			"h": _rng.randf_range(26.0, 48.0),
			"spd": _rng.randf_range(6.0, 11.5),
		})
	for _i in range(4):
		_birds.append({
			"x": _rng.randf_range(40.0, float(WorldMapData.ART_W) - 40.0),
			"y": _rng.randf_range(50.0, float(WorldMapData.ART_H) - 60.0),
			"spd": _rng.randf_range(16.0, 24.0),
			"phase": _rng.randf_range(0.0, TAU),
		})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_foam_timer += delta
	if _foam_timer >= FOAM_INTERVAL:
		_foam_timer -= FOAM_INTERVAL
		_foam_phase = not _foam_phase
		_foam_sprite.texture = _renderer.foam_texture_b if _foam_phase else _renderer.foam_texture_a

	for ag in _actors:
		ag["wait"] = float(ag["wait"]) - delta
		if float(ag["wait"]) <= 0.0:
			var p: Vector2 = ag["pos"]
			var cc := Vector2i(int(p.x / WorldMapData.CELL_PX), int(p.y / WorldMapData.CELL_PX))
			var kind: String = String(ag["kind"])
			for _k in range(10):
				var nx := clampi(cc.x + _rng.randi_range(-10, 10), 20, WorldMapData.MAP_W - 20)
				var ny := clampi(cc.y + _rng.randi_range(-8, 8), 16, WorldMapData.MAP_H - 16)
				if kind == "Dragon" or _is_walkable_land(nx, ny):
					ag["target"] = Vector2((float(nx) + 0.5) * WorldMapData.CELL_PX, (float(ny) + 0.5) * WorldMapData.CELL_PX)
					ag["wait"] = _rng.randf_range(1.8, 4.2)
					break
			if float(ag["wait"]) <= 0.0:
				ag["wait"] = 1.6

		var pos: Vector2 = ag["pos"]
		var tgt: Vector2 = ag["target"]
		var diff := tgt - pos
		var dist := diff.length()
		if dist > 0.6:
			pos += diff / dist * minf(dist, float(ag["speed"]) * delta)
			ag["pos"] = pos
			ag["facing"] = -1.0 if diff.x < -0.1 else 1.0
			ag["phase"] = float(ag["phase"]) + delta * 6.5
		else:
			ag["phase"] = float(ag["phase"]) + delta * 1.4

	for cl in _clouds:
		cl["x"] = float(cl["x"]) + float(cl["spd"]) * delta
		if float(cl["x"]) - float(cl["w"]) > float(WorldMapData.ART_W):
			cl["x"] = -float(cl["w"])
	for bd in _birds:
		bd["x"] = float(bd["x"]) + float(bd["spd"]) * delta
		bd["phase"] = float(bd["phase"]) + delta * 7.2
		if float(bd["x"]) > float(WorldMapData.ART_W) + 30.0:
			bd["x"] = -30.0
			bd["y"] = _rng.randf_range(60.0, float(WorldMapData.ART_H) - 80.0)

	_apply_camera_drift()
	_actors_layer.queue_redraw()
	_ambient_layer.queue_redraw()


func _apply_camera_drift() -> void:
	if _world_root == null:
		return
	var vp := size
	if vp.x <= 1.0:
		vp = Vector2(1280.0, 720.0)
	var scaled_w := float(WorldMapData.ART_W) * ZOOM
	var scaled_h := float(WorldMapData.ART_H) * ZOOM
	var base := (vp - Vector2(scaled_w, scaled_h)) * 0.5
	var drift := Vector2(sin(_t * 0.14) * 56.0, cos(_t * 0.10) * 28.0) if not SettingsManager.reduce_motion else Vector2.ZERO
	_world_root.position = (base + drift).round()


func _draw_actors() -> void:
	# Subtle stone keep castle on the central island clearing with waving banner & chimney smoke
	var cx := int(round(_castle_pos.x))
	var cy := int(round(_castle_pos.y))
	_actors_layer.draw_rect(Rect2(cx - 12, cy - 2, 26, 6), Color(0.08, 0.14, 0.10, 0.42))
	_actors_layer.draw_rect(Rect2(cx - 11, cy - 16, 22, 16), Color("#5f6b78"))
	_actors_layer.draw_rect(Rect2(cx - 11, cy - 16, 10, 16), Color("#84919e"))
	_actors_layer.draw_rect(Rect2(cx - 13, cy - 22, 7, 22), Color("#7a8896"))
	_actors_layer.draw_rect(Rect2(cx + 6, cy - 22, 7, 22), Color("#5a6674"))
	_actors_layer.draw_rect(Rect2(cx - 14, cy - 26, 9, 4), Color("#9c3234"))
	_actors_layer.draw_rect(Rect2(cx + 5, cy - 26, 9, 4), Color("#782226"))
	_actors_layer.draw_rect(Rect2(cx - 4, cy - 28, 8, 12), Color("#84919e"))
	_actors_layer.draw_rect(Rect2(cx - 5, cy - 31, 10, 3), Color("#b43c38"))
	# Warm wooden gate & lit windows
	_actors_layer.draw_rect(Rect2(cx - 3, cy - 7, 6, 7), Color("#3d2518"))
	_actors_layer.draw_rect(Rect2(cx - 10, cy - 18, 2, 3), Color("#ffe488"))
	_actors_layer.draw_rect(Rect2(cx + 8, cy - 18, 2, 3), Color("#ffe488"))
	# Waving golden banner
	_actors_layer.draw_rect(Rect2(cx, cy - 38, 1, 7), Color("#3b2618"))
	var sway := 1 if sin(_t * 4.5) > 0.0 else 0
	_actors_layer.draw_rect(Rect2(cx + 1, cy - 38, 6, 3), Color("#e8a832"))
	_actors_layer.draw_rect(Rect2(cx + 6, cy - 37 + sway, 2, 2), Color("#fae06e"))
	# Drifting pixel chimney smoke puffs
	for s in range(3):
		var u := fmod(_t * 0.45 + float(s) * 0.33, 1.0)
		var sx := cx + 8 + int(round(u * 10.0))
		var sy := cy - 27 - int(round(u * 18.0))
		var sz := 2 + int(u * 3.0)
		_actors_layer.draw_rect(Rect2(sx, sy, sz, sz), Color(0.96, 0.94, 0.90, (1.0 - u) * 0.65))

	# Y-sorted living sprites
	var ordered := _actors.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["pos"].y) < float(b["pos"].y)
	)
	for ag in ordered:
		var kind: String = String(ag["kind"])
		var tex: Texture2D = _sprites.get(kind, null)
		if tex == null:
			continue
		var p: Vector2 = ag["pos"]
		var px := int(round(p.x))
		var py := int(round(p.y))
		var ph := float(ag["phase"])
		var facing := -1.0 if float(ag["facing"]) < 0.0 else 1.0
		var is_moving := p.distance_to(ag["target"]) > 0.6
		var frame_idx := 0
		if kind == "Dragon":
			frame_idx = int(floor(ph * 0.9)) % 4
		elif is_moving:
			frame_idx = [2, 0, 3, 1][int(floor(ph)) % 4]
		else:
			frame_idx = 1 if sin(ph) > 0.4 else 0

		_actors_layer.draw_rect(Rect2(px - 3, py - 1, 7, 2), Color(0.06, 0.11, 0.09, 0.36))
		_actors_layer.draw_set_transform(Vector2(float(px), float(py)), 0.0, Vector2(facing, 1.0))
		_actors_layer.draw_texture_rect_region(tex, Rect2(-8.0, -14.0, 16.0, 16.0), Rect2(float(frame_idx * 16), 0.0, 16.0, 16.0), Color.WHITE, false)
		_actors_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ambient() -> void:
	for cl in _clouds:
		var x := int(round(float(cl["x"])))
		var y := int(round(float(cl["y"])))
		var w := int(round(float(cl["w"])))
		var h := int(round(float(cl["h"])))
		_ambient_layer.draw_rect(Rect2(x, y, w, h), Color(0.06, 0.14, 0.22, 0.12))
		_ambient_layer.draw_rect(Rect2(x + 12, y - 8, w - 24, 10), Color(0.06, 0.14, 0.22, 0.10))

	for bd in _birds:
		var bx := int(round(float(bd["x"])))
		var by := int(round(float(bd["y"])))
		var flap := 1 if sin(float(bd["phase"])) > 0.0 else -1
		for k in range(3):
			var ox := bx - k * 9
			var oy := by + (k % 2) * 5
			_ambient_layer.draw_line(Vector2(ox - 3, oy - flap), Vector2(ox, oy + 1), Color(0.98, 0.96, 0.90, 0.85), 1.0, false)
			_ambient_layer.draw_line(Vector2(ox, oy + 1), Vector2(ox + 3, oy - flap), Color(0.98, 0.96, 0.90, 0.85), 1.0, false)
