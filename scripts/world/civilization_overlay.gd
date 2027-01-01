extends Node2D
class_name CivilizationOverlay

## Renders WorldBox-style kingdom borders, Era-evolving roads & ley conduits,
## distinctive 7-Era pixel-art capitals & settlements, orbiting drones/starships,
## smoking ruins for collapsed empires, war clash FX, and Layer 9 path auras.

const BLOCK := 4  # Logical map cells per territory tile (56x34 coarse grid -> 8x8 art px)
const GRID_W := WorldMapData.MAP_W / BLOCK  # 56
const GRID_H := WorldMapData.MAP_H / BLOCK  # 34
const ART_BLOCK := BLOCK * WorldMapData.CELL_PX  # 8

var _world: WorldData = null
var _owner_grid: PackedInt32Array = PackedInt32Array()
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_owner_grid.resize(GRID_W * GRID_H)
	_owner_grid.fill(-1)


func bind_world(data: WorldData) -> void:
	_world = data
	rebuild_territory()
	queue_redraw()


func rebuild_territory() -> void:
	_owner_grid.fill(-1)
	if _world == null or _world.map_data == null or _world.civilizations.is_empty():
		return

	var map := _world.map_data
	for gy in range(GRID_H):
		var cy := gy * BLOCK + 2
		for gx in range(GRID_W):
			var cx := gx * BLOCK + 2
			var t := map.get_terrain(cx, cy)
			if WorldMapData.is_water(t) or t == WorldMapData.Terrain.LAVA:
				continue

			var best_idx := -1
			var best_dist := 99999.0
			for ci in range(_world.civilizations.size()):
				var civ: CivilizationData = _world.civilizations[ci]
				if civ == null or civ.collapsed:
					continue
				var rad := float(civ.territory_radius)
				for s in civ.settlements:
					var d := Vector2(float(cx - s.x), float(cy - s.y)).length()
					if d <= rad and d < best_dist:
						best_dist = d
						best_idx = ci
			_owner_grid[gy * GRID_W + gx] = best_idx

	_world.civ_map_dirty = false


func _process(delta: float) -> void:
	if _world == null or not is_visible_in_tree():
		return
	if _world.civ_map_dirty:
		rebuild_territory()
		queue_redraw()
	if not _world.civilizations.is_empty():
		_anim_t += delta
		if int(_anim_t * 8.0) != int((_anim_t - delta) * 8.0):
			queue_redraw()


func _draw() -> void:
	if _world == null or _world.civilizations.is_empty():
		return

	# 1. Translucent kingdom territory fills + crisp borders
	for gy in range(GRID_H):
		for gx in range(GRID_W):
			var idx := _owner_grid[gy * GRID_W + gx]
			if idx < 0 or idx >= _world.civilizations.size():
				continue
			var civ: CivilizationData = _world.civilizations[idx]
			var px := gx * ART_BLOCK
			var py := gy * ART_BLOCK
			var fill_col := civ.banner_color
			fill_col.a = 0.17
			draw_rect(Rect2(px, py, ART_BLOCK, ART_BLOCK), fill_col)

			var border_col := civ.banner_color.lightened(0.24)
			border_col.a = 0.88
			if gy == 0 or _owner_grid[(gy - 1) * GRID_W + gx] != idx:
				draw_rect(Rect2(px, py, ART_BLOCK, 1), border_col)
			if gy == GRID_H - 1 or _owner_grid[(gy + 1) * GRID_W + gx] != idx:
				draw_rect(Rect2(px, py + ART_BLOCK - 1, ART_BLOCK, 1), border_col)
			if gx == 0 or _owner_grid[gy * GRID_W + (gx - 1)] != idx:
				draw_rect(Rect2(px, py, 1, ART_BLOCK), border_col)
			if gx == GRID_W - 1 or _owner_grid[gy * GRID_W + (gx + 1)] != idx:
				draw_rect(Rect2(px + ART_BLOCK - 1, py, 1, ART_BLOCK), border_col)

	# 2. Era-evolving roads / rails / energy ley conduits connecting settlements to capital
	for civ in _world.civilizations:
		if civ == null or civ.collapsed or civ.era < 2 or civ.settlements.size() < 2:
			continue
		var cap_p := Vector2(civ.capital_cell.x * WorldMapData.CELL_PX, civ.capital_cell.y * WorldMapData.CELL_PX)
		for s_i in range(1, civ.settlements.size()):
			var sp := Vector2(civ.settlements[s_i].x * WorldMapData.CELL_PX, civ.settlements[s_i].y * WorldMapData.CELL_PX)
			_draw_era_road(cap_p, sp, civ.era, civ.banner_color)

	# 3. War clash frontline + midpoint battle sparks between warring capitals
	var drawn_pairs := {}
	for civ in _world.civilizations:
		if civ == null or civ.collapsed or civ.at_war_with.is_empty():
			continue
		for eid in civ.at_war_with:
			var pair_key := (civ.civ_id + "|" + eid) if civ.civ_id < eid else (eid + "|" + civ.civ_id)
			if drawn_pairs.has(pair_key):
				continue
			drawn_pairs[pair_key] = true
			var enemy := _world.get_civ(eid)
			if enemy == null or enemy.collapsed:
				continue
			var pa := Vector2(civ.capital_cell.x * WorldMapData.CELL_PX, civ.capital_cell.y * WorldMapData.CELL_PX)
			var pb := Vector2(enemy.capital_cell.x * WorldMapData.CELL_PX, enemy.capital_cell.y * WorldMapData.CELL_PX)
			var war_a := 0.45 + 0.35 * sin(_anim_t * 6.0)
			draw_line(pa, pb, Color(0.98, 0.25, 0.22, war_a), 1.2, false)
			var mid := pa.lerp(pb, 0.5 + 0.14 * sin(_anim_t * 3.8))
			var sp_r := 2.0 + 1.5 * absf(sin(_anim_t * 9.0))
			draw_rect(Rect2(mid.x - sp_r, mid.y, sp_r * 2.0 + 1.0, 1.0), Color(1.0, 0.88, 0.35, 0.92))
			draw_rect(Rect2(mid.x, mid.y - sp_r, 1.0, sp_r * 2.0 + 1.0), Color(1.0, 0.45, 0.18, 0.92))
			draw_rect(Rect2(mid.x, mid.y, 1.5, 1.5), Color(1.0, 1.0, 0.92, 0.98))

	# 4. Lineage lines from Hybrid capitals to parent capitals
	for civ in _world.civilizations:
		if civ == null or civ.collapsed or not civ.is_hybrid:
			continue
		var hp := Vector2(civ.capital_cell.x * WorldMapData.CELL_PX, civ.capital_cell.y * WorldMapData.CELL_PX)
		for pid in civ.parent_civ_ids:
			var parent_civ := _world.get_civ(pid)
			if parent_civ == null or parent_civ.collapsed:
				continue
			var pp := Vector2(parent_civ.capital_cell.x * WorldMapData.CELL_PX, parent_civ.capital_cell.y * WorldMapData.CELL_PX)
			var lc := CivPathSystem.get_path_color(civ.civ_path)
			lc.a = 0.40 + 0.22 * sin(_anim_t * 3.0)
			draw_line(hp, pp, lc, 1.0, false)

	# 5. Smoking ancient ruins for fallen/collapsed empires
	for civ in _world.civilizations:
		if civ == null or not civ.collapsed:
			continue
		for s_i in range(civ.settlements.size()):
			var cell := civ.settlements[s_i]
			var rpx := float(cell.x * WorldMapData.CELL_PX)
			var rpy := float(cell.y * WorldMapData.CELL_PX)
			draw_set_transform(Vector2(rpx, rpy), 0.0, Vector2(1.8, 1.8))
			_draw_ruin(0, 0, s_i == 0, civ.era)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Active 7-Era pixel-art capitals, settlements, Layer 9 auras, drones/starships & Era pip crests
	var pulse := int(sin(_anim_t * 4.5) > 0.0)
	var beat := sin(_anim_t * 3.0)
	for civ in _world.civilizations:
		if civ == null or civ.collapsed:
			continue
		for s_i in range(1, civ.settlements.size()):
			var sc := civ.settlements[s_i]
			draw_set_transform(Vector2(sc.x * WorldMapData.CELL_PX, sc.y * WorldMapData.CELL_PX), 0.0, Vector2(1.8, 1.8))
			_draw_minor_settlement(0, 0, civ.era, civ.banner_color, pulse)
		var c_px := civ.capital_cell.x * WorldMapData.CELL_PX
		var c_py := civ.capital_cell.y * WorldMapData.CELL_PX
		draw_set_transform(Vector2(c_px, c_py), 0.0, Vector2(1.9, 1.9))
		_draw_era_capital(0, 0, civ.era, civ.banner_color, pulse, beat)
		_draw_era_pip_crest(0, 0, civ.era, civ.banner_color)
		if civ.era >= 6:
			_draw_orbital_craft(0, 0, civ.era, civ.banner_color)
		if not civ.civ_path.is_empty():
			_draw_path_aura(0, 0, civ.civ_path, civ.is_hybrid, pulse)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_era_road(pa: Vector2, pb: Vector2, era: int, col: Color) -> void:
	if era == 2:
		draw_line(pa, pb, Color(0.58, 0.44, 0.28, 0.50), 1.0, false)
	elif era <= 4:
		draw_line(pa, pb, Color(0.76, 0.74, 0.66, 0.68), 1.2, false)
	elif era == 5:
		draw_line(pa, pb, Color(0.24, 0.26, 0.30, 0.85), 1.5, false)
		var steps := maxi(3, int(pa.distance_to(pb) / 5.0))
		for k in range(1, steps):
			var p := pa.lerp(pb, float(k) / float(steps))
			draw_rect(Rect2(p.x - 0.5, p.y - 0.5, 1.5, 1.5), Color(0.68, 0.56, 0.40, 0.85))
	else:
		var glow := Color(0.35, 0.94, 1.0, 0.52) if era == 6 else Color(1.0, 0.88, 0.42, 0.62)
		draw_line(pa, pb, Color(col.r, col.g, col.b, 0.35), 2.0, false)
		draw_line(pa, pb, glow, 1.0, false)
		# Animated energy pulse packet gliding along the conduit
		var t_pkt := fmod(_anim_t * (0.45 if era == 6 else 0.75), 1.0)
		var pkt := pa.lerp(pb, t_pkt)
		draw_rect(Rect2(pkt.x - 1.0, pkt.y - 1.0, 2.5, 2.5), Color(1.0, 1.0, 0.96, 0.95))


func _draw_ruin(px: int, py: int, is_capital: bool, old_era: int) -> void:
	var rubble := Color(0.38, 0.38, 0.40, 0.92)
	var ash := Color(0.18, 0.16, 0.18, 0.82)
	var moss := Color(0.28, 0.42, 0.26, 0.80)
	draw_rect(Rect2(px - 5, py + 2, 10, 2), ash)
	if is_capital:
		# Broken tower stub + fallen walls + slow rising smoke puff
		draw_rect(Rect2(px - 5, py - 2, 3, 5), rubble)
		draw_rect(Rect2(px - 4, py - 4, 2, 2), Color(0.46, 0.46, 0.48, 0.90))
		draw_rect(Rect2(px - 1, py + 1, 5, 2), ash)
		draw_rect(Rect2(px + 2, py - 1, 3, 4), rubble)
		draw_rect(Rect2(px - 3, py + 1, 2, 2), moss)
		if old_era >= 6:
			draw_rect(Rect2(px + 3, py, 1, 1), Color(0.28, 0.68, 0.78, 0.55))
		var sm_y := int(fmod(_anim_t * 3.0 + float(px), 6.0))
		draw_rect(Rect2(px - 3 + int(sin(_anim_t * 1.4) * 1.0), py - 5 - sm_y, 2, 1), Color(0.55, 0.55, 0.58, 0.48))
	else:
		draw_rect(Rect2(px - 2, py, 5, 2), rubble)
		draw_rect(Rect2(px - 1, py - 1, 2, 1), ash)


func _draw_minor_settlement(px: int, py: int, era: int, col: Color, pulse: int) -> void:
	var roof := col.darkened(0.14)
	var shadow := Color(0.05, 0.07, 0.12, 0.68)
	draw_rect(Rect2(px - 3, py + 2, 7, 2), shadow)
	match era:
		1:  # Small hide tent + ember
			draw_rect(Rect2(px - 2, py - 1, 4, 3), Color(0.72, 0.58, 0.40))
			draw_rect(Rect2(px - 1, py - 2, 2, 1), roof)
			draw_rect(Rect2(px + 2, py + 1, 1, 1), Color(1.0, 0.52, 0.18))
		2:  # Timber hut + wheat strip
			draw_rect(Rect2(px - 4, py + 1, 3, 2), Color(0.84, 0.70, 0.26))
			draw_rect(Rect2(px - 1, py - 1, 4, 3), Color(0.58, 0.40, 0.22))
			draw_rect(Rect2(px - 2, py - 2, 6, 1), roof)
		3:  # Stone house + banner dot
			draw_rect(Rect2(px - 3, py - 2, 6, 4), Color(0.74, 0.70, 0.60))
			draw_rect(Rect2(px - 3, py - 3, 6, 1), roof)
			draw_rect(Rect2(px, py - 5, 1, 2), roof)
		4:  # Fortified manor + tiny watchtower
			draw_rect(Rect2(px - 3, py - 2, 5, 4), Color(0.74, 0.76, 0.82))
			draw_rect(Rect2(px - 4, py - 3, 7, 1), roof)
			draw_rect(Rect2(px + 2, py - 4, 2, 6), Color(0.58, 0.62, 0.70))
			draw_rect(Rect2(px + 2, py - 5, 2, 1), roof)
		5:  # Brick workshop + smokestack puff
			draw_rect(Rect2(px - 3, py - 2, 6, 4), Color(0.68, 0.40, 0.32))
			draw_rect(Rect2(px - 3, py - 3, 6, 1), Color(0.30, 0.34, 0.40))
			draw_rect(Rect2(px + 1, py - 6, 2, 3), Color(0.38, 0.40, 0.46))
			draw_rect(Rect2(px + 1 - pulse, py - 7, 2, 1), Color(0.84, 0.88, 0.92, 0.8))
		6:  # Steel dome + cyan strip
			draw_rect(Rect2(px - 3, py - 2, 6, 4), Color(0.46, 0.58, 0.72))
			draw_rect(Rect2(px - 2, py - 4, 4, 2), Color(0.74, 0.88, 0.98))
			draw_rect(Rect2(px - 1, py - 5, 2, 1), Color(0.38, 0.96, 1.0))
		_:  # Era 7: glowing pylon spire
			draw_rect(Rect2(px - 3, py, 6, 2), Color(0.32, 0.40, 0.58))
			draw_rect(Rect2(px - 2, py - 4, 4, 4), Color(0.78, 0.90, 1.0))
			draw_rect(Rect2(px - 1, py - 6, 2, 2), Color(1.0, 0.92, 0.46) if pulse == 0 else Color(0.42, 0.98, 1.0))


func _draw_era_capital(px: int, py: int, era: int, col: Color, pulse: int, beat: float) -> void:
	var shadow := Color(0.04, 0.06, 0.10, 0.76)
	var roof := col
	var dark := col.darkened(0.36)
	var glow := Color(1.0, 0.92, 0.45)

	draw_rect(Rect2(px - 9, py + 4, 18, 3), shadow)

	match era:
		1:  # Stone Age: campfire ring + 3 hide tents + flickering ember smoke
			draw_rect(Rect2(px - 8, py, 5, 4), Color(0.76, 0.62, 0.44))
			draw_rect(Rect2(px - 7, py - 2, 3, 2), roof)
			draw_rect(Rect2(px + 3, py, 5, 4), Color(0.70, 0.56, 0.38))
			draw_rect(Rect2(px + 4, py - 2, 3, 2), roof)
			draw_rect(Rect2(px - 2, py - 4, 4, 4), Color(0.80, 0.66, 0.48))
			draw_rect(Rect2(px - 1, py - 5, 2, 1), roof)
			# Campfire center
			draw_rect(Rect2(px - 2, py + 2, 4, 2), Color(0.45, 0.30, 0.18))
			draw_rect(Rect2(px - 1, py + 1, 2, 2), Color(1.0, 0.48 + 0.25 * float(pulse), 0.10))
			draw_rect(Rect2(px, py, 1, 1), Color(1.0, 0.90, 0.36))
			var sm := int(fmod(_anim_t * 4.0, 5.0))
			draw_rect(Rect2(px - 1, py - 2 - sm, 2, 1), Color(0.82, 0.80, 0.78, 0.45))

		2:  # Tribal Age: wooden palisade + timber longhouse + golden wheat patches
			draw_rect(Rect2(px - 10, py + 1, 6, 3), Color(0.86, 0.72, 0.26))
			draw_rect(Rect2(px + 5, py + 1, 5, 3), Color(0.86, 0.72, 0.26))
			# Palisade stakes
			for sx in range(-8, 9, 2):
				draw_rect(Rect2(px + sx, py - 1, 1, 5), Color(0.48, 0.34, 0.20))
			# Longhouse
			draw_rect(Rect2(px - 5, py - 3, 10, 6), Color(0.60, 0.42, 0.22))
			draw_rect(Rect2(px - 6, py - 5, 12, 2), roof)
			draw_rect(Rect2(px - 4, py - 6, 8, 1), dark)
			draw_rect(Rect2(px - 1, py, 2, 3), Color(0.24, 0.16, 0.10))
			draw_rect(Rect2(px - 3, py - 1, 1, 1), Color(1.0, 0.82, 0.34))
			draw_rect(Rect2(px + 2, py - 1, 1, 1), Color(1.0, 0.82, 0.34))

		3:  # Bronze Age: stepped sandstone ziggurat + bronze watchtower + banner
			draw_rect(Rect2(px - 8, py + 2, 16, 3), Color(0.64, 0.60, 0.50))
			draw_rect(Rect2(px - 7, py - 1, 11, 5), Color(0.78, 0.72, 0.58))
			draw_rect(Rect2(px - 5, py - 4, 7, 3), Color(0.84, 0.78, 0.64))
			draw_rect(Rect2(px - 6, py - 5, 9, 1), roof)
			draw_rect(Rect2(px + 3, py - 7, 4, 11), Color(0.66, 0.64, 0.58))
			draw_rect(Rect2(px + 3, py - 8, 4, 1), Color(0.90, 0.76, 0.34))
			draw_rect(Rect2(px + 4, py - 10, 2, 2), Color(1.0, 0.56 + 0.22 * float(pulse), 0.18))
			draw_rect(Rect2(px - 2, py - 9, 1, 4), Color(0.92, 0.92, 0.94))
			draw_rect(Rect2(px - 1, py - 9, 3, 2), roof)

		4:  # Medieval Age: grand castle keep, twin turrets, gatehouse & golden farms
			draw_rect(Rect2(px - 11, py + 2, 4, 3), Color(0.88, 0.76, 0.30))
			draw_rect(Rect2(px + 8, py + 2, 4, 3), Color(0.88, 0.76, 0.30))
			# Keep body & wall
			draw_rect(Rect2(px - 7, py - 5, 14, 9), Color(0.68, 0.72, 0.78))
			draw_rect(Rect2(px - 9, py - 8, 4, 12), Color(0.56, 0.60, 0.68))
			draw_rect(Rect2(px + 5, py - 8, 4, 12), Color(0.56, 0.60, 0.68))
			draw_rect(Rect2(px - 9, py - 10, 4, 2), roof)
			draw_rect(Rect2(px + 5, py - 10, 4, 2), roof)
			draw_rect(Rect2(px - 3, py - 9, 6, 4), Color(0.76, 0.80, 0.86))
			draw_rect(Rect2(px - 4, py - 10, 8, 1), dark)
			# Gate & lit windows
			draw_rect(Rect2(px - 2, py, 4, 4), Color(0.18, 0.16, 0.22))
			draw_rect(Rect2(px - 7, py - 4, 1, 2), glow)
			draw_rect(Rect2(px + 6, py - 4, 1, 2), glow)
			# Fluttering banner
			draw_rect(Rect2(px, py - 14, 1, 4), Color(0.96, 0.96, 1.0))
			draw_rect(Rect2(px + 1, py - 14 + (1 if pulse == 1 else 0), 4, 2), roof)

		5:  # Industrial Age: brick factory hall, twin smokestacks & glass observatory dome
			draw_rect(Rect2(px - 8, py - 4, 10, 8), Color(0.68, 0.38, 0.30))
			draw_rect(Rect2(px - 9, py - 5, 12, 1), Color(0.28, 0.32, 0.38))
			# Twin smokestacks with drifting smoke
			draw_rect(Rect2(px - 7, py - 10, 2, 5), Color(0.38, 0.40, 0.46))
			draw_rect(Rect2(px - 3, py - 9, 2, 4), Color(0.38, 0.40, 0.46))
			var drift := int(fmod(_anim_t * 5.0, 6.0))
			draw_rect(Rect2(px - 7 - drift / 2, py - 11 - drift / 2, 3, 2), Color(0.84, 0.86, 0.90, 0.65))
			draw_rect(Rect2(px - 3 - drift / 2, py - 10 - drift / 2, 2, 2), Color(0.76, 0.80, 0.86, 0.55))
			# Observatory dome + warm factory windows
			draw_rect(Rect2(px + 2, py - 3, 6, 7), Color(0.76, 0.80, 0.86))
			draw_rect(Rect2(px + 2, py - 7, 6, 4), Color(0.42, 0.72, 0.92))
			draw_rect(Rect2(px + 3, py - 8, 4, 1), Color(0.86, 0.94, 1.0))
			draw_rect(Rect2(px - 6, py - 1, 2, 2), glow)
			draw_rect(Rect2(px - 2, py - 1, 2, 2), glow)
			draw_rect(Rect2(px - 9, py + 3, 18, 1), Color(0.22, 0.24, 0.28))

		6:  # Quantum Age: sleek chrome arcology + glowing plasma spire + pulsing beacons
			var arc_col := Color(0.35, 0.96, 1.0, 0.65 + 0.25 * float(pulse))
			draw_arc(Vector2(px, py - 4), 10.5, PI, TAU, 18, arc_col, 1.0, false)
			draw_rect(Rect2(px - 8, py - 2, 16, 6), Color(0.34, 0.46, 0.60))
			draw_rect(Rect2(px - 6, py - 6, 12, 4), Color(0.56, 0.74, 0.90))
			draw_rect(Rect2(px - 3, py - 12, 6, 6), Color(0.76, 0.90, 1.0))
			draw_rect(Rect2(px - 1, py - 15, 2, 3), Color(0.38, 0.98, 1.0))
			draw_rect(Rect2(px - 6, py, 12, 1), Color(0.38, 0.98, 1.0) if pulse == 0 else glow)
			draw_rect(Rect2(px - 8, py + 2, 16, 1), roof)
			# Landing pad beacons
			draw_rect(Rect2(px - 9, py + 2, 1, 1), Color(1.0, 0.35, 0.78) if pulse == 0 else Color(0.35, 0.98, 1.0))
			draw_rect(Rect2(px + 9, py + 2, 1, 1), Color(0.35, 0.98, 1.0) if pulse == 0 else Color(1.0, 0.35, 0.78))

		_:  # Era 7 — Cosmic Age: floating obsidian-gold monolith citadel + dual halo rings + zenith beam!
			var lift := int(round(beat * 1.2))
			var gold_ring := Color(1.0, 0.88, 0.38, 0.92)
			var cyan_ring := Color(0.38, 0.96, 1.0, 0.88)
			# Vertical zenith star-beacon beam
			draw_rect(Rect2(px - 1, py - 24, 3, 18), Color(0.45, 0.96, 1.0, 0.22 + 0.14 * float(pulse)))
			draw_rect(Rect2(px, py - 26, 1, 20), Color(1.0, 0.96, 0.72, 0.72))
			# Dual halo rings
			draw_arc(Vector2(px, py - 5 + lift), 11.5 + float(pulse), 0.0, TAU, 24, gold_ring, 1.1, false)
			draw_arc(Vector2(px, py - 5 + lift), 8.5, 0.0, TAU, 20, cyan_ring, 0.9, false)
			# Ground base pad
			draw_rect(Rect2(px - 8, py + 2, 16, 3), Color(0.20, 0.26, 0.42))
			draw_rect(Rect2(px - 6, py + 2, 12, 1), gold_ring)
			# Floating citadel crystal monolith
			draw_rect(Rect2(px - 4, py - 10 + lift, 8, 9), Color(0.22, 0.28, 0.46))
			draw_rect(Rect2(px - 3, py - 12 + lift, 6, 10), Color(0.76, 0.90, 1.0))
			draw_rect(Rect2(px - 1, py - 15 + lift, 2, 12), glow)
			draw_rect(Rect2(px - 2, py - 7 + lift, 4, 2), Color(0.38, 0.98, 1.0))


func _draw_orbital_craft(px: int, py: int, era: int, col: Color) -> void:
	var count := 2 if era == 6 else 3
	var radius_x := 16.0 if era == 6 else 21.0
	var radius_y := 8.0 if era == 6 else 11.0
	var spd := 1.4 if era == 6 else 1.85
	for i in range(count):
		var ang := _anim_t * spd + float(i) * (TAU / float(count))
		var sx := int(round(float(px) + cos(ang) * radius_x))
		var sy := int(round(float(py - 5) + sin(ang) * radius_y))
		var craft_col := Color(0.92, 0.96, 1.0) if era == 6 else Color(1.0, 0.92, 0.56)
		var trail_col := Color(0.35, 0.95, 1.0, 0.72) if era == 6 else Color(col.r, col.g, col.b, 0.75)
		var tx := int(round(float(px) + cos(ang - 0.22) * radius_x))
		var ty := int(round(float(py - 5) + sin(ang - 0.22) * radius_y))
		draw_line(Vector2(tx, ty), Vector2(sx, sy), trail_col, 1.0, false)
		draw_rect(Rect2(sx - 1, sy - 1, 2, 2), craft_col)


func _draw_era_pip_crest(px: int, py: int, era: int, col: Color) -> void:
	# Compact pixel-crisp 1..7 Era pip bar underneath each capital (crystal clear even at 100% zoom!)
	var pip_w := 2
	var gap := 1
	var total_w := era * pip_w + (era - 1) * gap
	var start_x := px - total_w / 2
	var start_y := py + 7
	draw_rect(Rect2(start_x - 2, start_y - 1, total_w + 4, 4), Color(0.04, 0.05, 0.09, 0.85))
	var pip_col := col.lightened(0.28)
	if era >= 7:
		pip_col = Color(1.0, 0.90, 0.38)
	elif era == 6:
		pip_col = Color(0.38, 0.96, 1.0)
	for i in range(era):
		draw_rect(Rect2(start_x + i * (pip_w + gap), start_y, pip_w, 2), pip_col)


func _draw_path_aura(px: int, py: int, path_id: String, is_hybrid: bool, pulse: int) -> void:
	var pcol := CivPathSystem.get_path_color(path_id)
	var soft := Color(pcol.r, pcol.g, pcol.b, 0.88)
	if is_hybrid:
		var gold := Color(1.0, 0.92, 0.44, 0.95)
		draw_arc(Vector2(px, py - 4), 13.0 + float(pulse), 0.0, TAU, 22, soft, 1.1, false)
		draw_rect(Rect2(px - 3, py - 19 - pulse, 7, 1), gold)
		draw_rect(Rect2(px - 3, py - 21 - pulse, 1, 2), gold)
		draw_rect(Rect2(px, py - 22 - pulse, 1, 3), soft)
		draw_rect(Rect2(px + 3, py - 21 - pulse, 1, 2), gold)
		return

	match path_id:
		"Magic":
			var lift := py - 18 - pulse
			draw_rect(Rect2(px, lift - 2, 1, 5), pcol)
			draw_rect(Rect2(px - 2, lift, 5, 1), pcol)
			draw_rect(Rect2(px, lift, 1, 1), Color(1.0, 0.95, 1.0))
		"Cultivation":
			var ox := int(round(cos(_anim_t * 2.6) * 10.0))
			var oy := int(round(sin(_anim_t * 2.6) * 4.0))
			draw_arc(Vector2(px, py - 6), 9.0, 0.0, TAU, 18, Color(pcol.r, pcol.g, pcol.b, 0.55), 0.8, false)
			draw_rect(Rect2(px + ox - 1, py - 6 + oy - 1, 2, 2), Color(0.85, 1.0, 0.96))
		"Martial Arts":
			draw_line(Vector2(px - 4, py - 16), Vector2(px + 4, py - 21), pcol, 1.1, false)
			draw_line(Vector2(px + 4, py - 16), Vector2(px - 4, py - 21), pcol, 1.1, false)
			draw_rect(Rect2(px, py - 18, 1, 1), Color(1.0, 0.92, 0.72))
		"Technology":
			draw_arc(Vector2(px, py - 4), 12.5, 0.0, TAU, 18, Color(pcol.r, pcol.g, pcol.b, 0.70), 0.9, false)
			draw_rect(Rect2(px, py - 20, 1, 5), Color(0.70, 0.95, 1.0, 0.85))
		"Steampunk":
			draw_rect(Rect2(px - 3, py - 19, 6, 3), pcol)
			draw_rect(Rect2(px - 1, py - 21, 3, 6), pcol)
			draw_rect(Rect2(px, py - 18, 1, 1), Color(0.18, 0.14, 0.10))
		"Biology":
			var rad := 9.0 + float(pulse) * 1.5
			draw_rect(Rect2(px - int(rad), py - 6, 2, 2), pcol)
			draw_rect(Rect2(px + int(rad) - 1, py - 6, 2, 2), pcol)
			draw_rect(Rect2(px, py - 18 - pulse, 2, 2), Color(0.84, 1.0, 0.68))
