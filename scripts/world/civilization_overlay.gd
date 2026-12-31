extends Node2D
class_name CivilizationOverlay

## Renders WorldBox-style translucent kingdom borders and evolving 7-era pixel-art settlements
## directly over the active World View map (Layer 7).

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
		if int(_anim_t * 3.0) != int((_anim_t - delta) * 3.0):
			queue_redraw()


func _draw() -> void:
	if _world == null or _world.civilizations.is_empty():
		return

	# 1. Translucent kingdom territory fills + bright outer border lines (WorldBox style)
	for gy in range(GRID_H):
		for gx in range(GRID_W):
			var idx := _owner_grid[gy * GRID_W + gx]
			if idx < 0 or idx >= _world.civilizations.size():
				continue
			var civ: CivilizationData = _world.civilizations[idx]
			var px := gx * ART_BLOCK
			var py := gy * ART_BLOCK
			var fill_col := civ.banner_color
			fill_col.a = 0.22
			draw_rect(Rect2(px, py, ART_BLOCK, ART_BLOCK), fill_col)

			var border_col := civ.banner_color.lightened(0.22)
			border_col.a = 0.85
			if gy == 0 or _owner_grid[(gy - 1) * GRID_W + gx] != idx:
				draw_rect(Rect2(px, py, ART_BLOCK, 1), border_col)
			if gy == GRID_H - 1 or _owner_grid[(gy + 1) * GRID_W + gx] != idx:
				draw_rect(Rect2(px, py + ART_BLOCK - 1, ART_BLOCK, 1), border_col)
			if gx == 0 or _owner_grid[gy * GRID_W + (gx - 1)] != idx:
				draw_rect(Rect2(px, py, 1, ART_BLOCK), border_col)
			if gx == GRID_W - 1 or _owner_grid[gy * GRID_W + (gx + 1)] != idx:
				draw_rect(Rect2(px + ART_BLOCK - 1, py, 1, ART_BLOCK), border_col)

	# 2. Draw war clash pulse line between warring capitals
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
			var war_a := 0.45 + 0.35 * sin(_anim_t * 5.0)
			draw_line(pa, pb, Color(0.98, 0.28, 0.24, war_a), 1.0, false)

	# 2b. Subtle lineage lines from Hybrid capitals to their parent capitals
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
			lc.a = 0.35 + 0.18 * sin(_anim_t * 3.0)
			draw_line(hp, pp, lc, 1.0, false)

	# 3. Draw 7-era pixel-art capitals, Layer 9 path insignia, & secondary settlements
	var pulse := int(sin(_anim_t * 4.0) > 0.0)
	for civ in _world.civilizations:
		if civ == null or civ.collapsed:
			continue
		for s_i in range(civ.settlements.size()):
			var cell := civ.settlements[s_i]
			var px := cell.x * WorldMapData.CELL_PX
			var py := cell.y * WorldMapData.CELL_PX
			if s_i == 0:
				_draw_era_capital(px, py, civ.era, civ.banner_color, pulse)
				if not civ.civ_path.is_empty():
					_draw_path_aura(px, py, civ.civ_path, civ.is_hybrid, pulse)
			else:
				_draw_minor_settlement(px, py, civ.era, civ.banner_color)


func _draw_minor_settlement(px: int, py: int, era: int, col: Color) -> void:
	var roof := col.darkened(0.18)
	var shadow := Color(0.06, 0.08, 0.12, 0.65)
	draw_rect(Rect2(px - 2, py + 2, 5, 1), shadow)
	if era <= 2:
		draw_rect(Rect2(px - 1, py, 3, 2), Color(0.68, 0.50, 0.30))
		draw_rect(Rect2(px - 2, py - 1, 5, 1), roof)
	elif era <= 5:
		draw_rect(Rect2(px - 2, py - 1, 4, 3), Color(0.76, 0.78, 0.84))
		draw_rect(Rect2(px - 2, py - 2, 4, 1), roof)
		draw_rect(Rect2(px, py, 1, 2), Color(0.28, 0.22, 0.18))
	else:
		draw_rect(Rect2(px - 2, py - 1, 4, 3), Color(0.68, 0.82, 0.94))
		draw_rect(Rect2(px - 1, py - 3, 2, 2), Color(0.45, 0.92, 1.0))


func _draw_era_capital(px: int, py: int, era: int, col: Color, pulse: int) -> void:
	var shadow := Color(0.05, 0.07, 0.12, 0.72)
	var roof := col
	var dark := col.darkened(0.35)
	var glow := Color(1.0, 0.92, 0.45)

	draw_rect(Rect2(px - 5, py + 3, 10, 2), shadow)

	match era:
		1:  # Stone Age: campfire + 2 hide tents
			draw_rect(Rect2(px - 4, py, 3, 3), Color(0.74, 0.60, 0.42))
			draw_rect(Rect2(px - 3, py - 1, 1, 1), roof)
			draw_rect(Rect2(px + 2, py, 3, 3), Color(0.68, 0.54, 0.38))
			draw_rect(Rect2(px + 3, py - 1, 1, 1), roof)
			draw_rect(Rect2(px, py + 1, 2, 2), Color(1.0, 0.45 + 0.25 * pulse, 0.12))
			draw_rect(Rect2(px, py, 1, 1), Color(1.0, 0.88, 0.32))
		2:  # Tribal Age: timber huts + crop patch
			draw_rect(Rect2(px - 5, py + 1, 4, 2), Color(0.84, 0.72, 0.28))
			draw_rect(Rect2(px - 1, py - 1, 5, 4), Color(0.58, 0.40, 0.22))
			draw_rect(Rect2(px - 2, py - 2, 7, 1), roof)
			draw_rect(Rect2(px - 1, py - 3, 5, 1), dark)
			draw_rect(Rect2(px + 1, py + 1, 1, 2), Color(0.22, 0.15, 0.10))
		3:  # Bronze Age: stone hall + watchtower + banner
			draw_rect(Rect2(px - 4, py - 2, 6, 5), Color(0.72, 0.70, 0.64))
			draw_rect(Rect2(px - 5, py - 3, 8, 1), roof)
			draw_rect(Rect2(px + 2, py - 4, 3, 7), Color(0.58, 0.60, 0.66))
			draw_rect(Rect2(px + 2, py - 5, 3, 1), Color(0.82, 0.74, 0.42))
			draw_rect(Rect2(px, py - 6, 1, 3), Color(0.88, 0.88, 0.90))
			draw_rect(Rect2(px + 1, py - 6, 2, 2), roof)
		4:  # Medieval Age: fortified castle keep + twin battlements
			draw_rect(Rect2(px - 5, py - 3, 10, 6), Color(0.66, 0.70, 0.76))
			draw_rect(Rect2(px - 6, py - 5, 3, 8), Color(0.56, 0.60, 0.68))
			draw_rect(Rect2(px + 3, py - 5, 3, 8), Color(0.56, 0.60, 0.68))
			draw_rect(Rect2(px - 6, py - 6, 3, 1), roof)
			draw_rect(Rect2(px + 3, py - 6, 3, 1), roof)
			draw_rect(Rect2(px - 2, py - 5, 4, 2), dark)
			draw_rect(Rect2(px - 1, py + 1, 2, 2), Color(0.18, 0.16, 0.22))
			draw_rect(Rect2(px, py - 8, 1, 3), Color(0.95, 0.95, 0.98))
			draw_rect(Rect2(px + 1, py - 8, 3, 2), roof)
		5:  # Industrial Age: brick hall, smokestack & observatory dome
			draw_rect(Rect2(px - 5, py - 3, 7, 6), Color(0.68, 0.42, 0.34))
			draw_rect(Rect2(px - 5, py - 4, 7, 1), Color(0.32, 0.36, 0.42))
			draw_rect(Rect2(px - 4, py - 7, 2, 3), Color(0.38, 0.40, 0.46))
			draw_rect(Rect2(px - 4 - pulse, py - 8, 2, 1), Color(0.84, 0.88, 0.92, 0.85))
			draw_rect(Rect2(px + 2, py - 2, 4, 5), Color(0.76, 0.80, 0.86))
			draw_rect(Rect2(px + 2, py - 4, 4, 2), Color(0.42, 0.72, 0.90))
			draw_rect(Rect2(px - 1, py - 2, 1, 2), glow)
		6:  # Quantum Age: sleek steel dome + glowing cyan plasma spire
			draw_rect(Rect2(px - 5, py - 2, 10, 5), Color(0.42, 0.56, 0.70))
			draw_rect(Rect2(px - 4, py - 4, 8, 2), Color(0.64, 0.80, 0.94))
			draw_rect(Rect2(px - 2, py - 8, 4, 4), Color(0.78, 0.90, 1.0))
			draw_rect(Rect2(px - 1, py - 10, 2, 2), Color(0.35, 0.95, 1.0))
			draw_rect(Rect2(px - 3, py, 6, 1), Color(0.35, 0.95, 1.0) if pulse == 0 else glow)
			draw_rect(Rect2(px - 6, py + 1, 12, 1), roof)
		_:  # Era 7 — Cosmic Age: radiant gold-cyan monolith citadel + pulsing halo ring!
			var halo_col := Color(0.98, 0.88, 0.42, 0.92) if pulse == 0 else Color(0.42, 0.96, 1.0, 0.92)
			draw_arc(Vector2(px, py - 4), 7.5 + float(pulse), 0.0, TAU, 16, halo_col, 1.0, false)
			draw_rect(Rect2(px - 5, py - 1, 10, 4), Color(0.28, 0.36, 0.56))
			draw_rect(Rect2(px - 3, py - 6, 6, 6), Color(0.78, 0.90, 1.0))
			draw_rect(Rect2(px - 1, py - 11, 2, 6), glow)
			draw_rect(Rect2(px - 2, py - 5, 4, 2), Color(0.38, 0.96, 1.0))
			draw_rect(Rect2(px - 4, py + 1, 8, 1), roof)


func _draw_path_aura(px: int, py: int, path_id: String, is_hybrid: bool, pulse: int) -> void:
	var pcol := CivPathSystem.get_path_color(path_id)
	var soft := Color(pcol.r, pcol.g, pcol.b, 0.85)
	if is_hybrid:
		# Dual concentric hybrid crest + golden sovereign crown apex
		var gold := Color(1.0, 0.92, 0.44, 0.95)
		draw_arc(Vector2(px, py - 3), 9.0 + float(pulse), 0.0, TAU, 20, soft, 1.1, false)
		draw_arc(Vector2(px, py - 3), 6.5, 0.0, TAU, 16, gold, 0.9, false)
		draw_rect(Rect2(px - 2, py - 13 - pulse, 5, 1), gold)
		draw_rect(Rect2(px - 2, py - 14 - pulse, 1, 1), gold)
		draw_rect(Rect2(px, py - 15 - pulse, 1, 2), soft)
		draw_rect(Rect2(px + 2, py - 14 - pulse, 1, 1), gold)
		return

	match path_id:
		"Magic":  # Floating violet arcane rune diamond
			var lift := py - 12 - pulse
			draw_rect(Rect2(px, lift - 2, 1, 5), pcol)
			draw_rect(Rect2(px - 2, lift, 5, 1), pcol)
			draw_rect(Rect2(px, lift, 1, 1), Color(1.0, 0.95, 1.0))
		"Cultivation":  # Orbiting jade-cyan spirit pearl halo
			var ox := int(round(cos(_anim_t * 2.6) * 6.0))
			var oy := int(round(sin(_anim_t * 2.6) * 3.0))
			draw_arc(Vector2(px, py - 5), 6.0, 0.0, TAU, 16, Color(pcol.r, pcol.g, pcol.b, 0.55), 0.8, false)
			draw_rect(Rect2(px + ox - 1, py - 5 + oy - 1, 2, 2), Color(0.85, 1.0, 0.96))
		"Martial Arts":  # Crossed crimson blade crest above capital
			draw_line(Vector2(px - 3, py - 10), Vector2(px + 3, py - 14), pcol, 1.0, false)
			draw_line(Vector2(px + 3, py - 10), Vector2(px - 3, py - 14), pcol, 1.0, false)
			draw_rect(Rect2(px, py - 12, 1, 1), Color(1.0, 0.92, 0.72))
		"Technology":  # Electric-blue orbital dish ring & vertical beam
			draw_arc(Vector2(px, py - 3), 7.5, 0.0, TAU, 16, Color(pcol.r, pcol.g, pcol.b, 0.70), 0.9, false)
			draw_rect(Rect2(px, py - 14, 1, 4), Color(0.70, 0.95, 1.0, 0.85))
		"Steampunk":  # Brass gear cog & billowing steam sparks
			draw_rect(Rect2(px - 2, py - 13, 5, 3), pcol)
			draw_rect(Rect2(px - 1, py - 14, 3, 5), pcol)
			draw_rect(Rect2(px, py - 12, 1, 1), Color(0.18, 0.14, 0.10))
		"Biology":  # Pulsing emerald bio-spore satellites
			var rad := 6.0 + float(pulse) * 1.5
			draw_rect(Rect2(px - int(rad), py - 5, 2, 2), pcol)
			draw_rect(Rect2(px + int(rad) - 1, py - 5, 2, 2), pcol)
			draw_rect(Rect2(px, py - 11 - pulse, 2, 2), Color(0.84, 1.0, 0.68))
