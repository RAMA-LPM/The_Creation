extends Node2D
class_name CivilizationOverlay

## Renders WorldBox-style kingdom borders, Era-evolving roads & ley conduits,
## distinctive 7-Era pixel-art capitals & settlements, orbiting drones/starships,
## smoking ruins for collapsed empires, war clash FX, and Layer 9 path auras.

const BLOCK := 4  # Logical map cells per territory tile (4x4 cells -> 16x16 art px)
const ART_BLOCK := BLOCK * WorldMapData.CELL_PX  # 16
const CAP_CELL := 32
const MINI_CELL := 18
const WONDER_W := 24
const WONDER_H := 28
const MINI_TYPES: Array[String] = ["set", "farm", "mine", "market", "barracks", "dock", "watchtower"]
const MODULAR_PATH_COLS: Dictionary = {
	"": 0,
	"Magic": 1,
	"Cultivation": 2,
	"Martial Arts": 3,
	"Technology": 4,
	"Steampunk": 5,
	"Biology": 6,
	"Magitech": 7,
	"Spiritual Evolution": 8,
	"Biomechanical": 9,
	"Cyber Martial Arts": 10,
	"Arcane Cultivation": 11,
}
const ARCH_TO_RACE_KEY: Dictionary = {
	"Human": "human",
	"Verdan": "human",
	"Elf": "elf",
	"Sylvan": "elf",
	"Aquari": "elf",
	"Dwarf": "dwarf",
	"Frostkin": "dwarf",
	"Orc": "orc",
	"Demon": "demon",
	"Dragon": "dragon",
	"Emberling": "dragon",
}

var _grid_w: int = WorldMapData.MAP_W / BLOCK
var _grid_h: int = WorldMapData.MAP_H / BLOCK
var _world: WorldData = null
var _owner_grid: PackedInt32Array = PackedInt32Array()
var _anim_t: float = 0.0
var _bld_tex: Dictionary = {}
var _cap_atlases: Dictionary = {}
var _mini_atlases: Dictionary = {}
var _wonder_atlases: Dictionary = {}
var _ruin_cap_tex: Dictionary = {}
var _ruin_minor_tex: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_owner_grid.resize(_grid_w * _grid_h)
	_owner_grid.fill(-1)
	_preload_buildings()


func _preload_buildings() -> void:
	for e in range(1, 8):
		for prefix in ["cap_era", "set_era"]:
			var key := "%s%d" % [prefix, e]
			var path := "res://assets/sprites/buildings/%s.png" % key
			if ResourceLoader.exists(path):
				_bld_tex[key] = load(path) as Texture2D
	for rkey in ["ruin_cap", "ruin_minor"]:
		var rpath := "res://assets/sprites/buildings/%s.png" % rkey
		if ResourceLoader.exists(rpath):
			_bld_tex[rkey] = load(rpath) as Texture2D
	for race_key in ["human", "elf", "dwarf", "orc", "demon", "dragon"]:
		var mpath := "res://assets/sprites/buildings/modular/cap_%s.png" % race_key
		if ResourceLoader.exists(mpath):
			_cap_atlases[race_key] = load(mpath) as Texture2D
		for btype in MINI_TYPES:
			var akey := "%s_%s" % [btype, race_key]
			var dpath := "res://assets/sprites/buildings/modular/%s.png" % akey
			if ResourceLoader.exists(dpath):
				_mini_atlases[akey] = load(dpath) as Texture2D
		var wpath := "res://assets/sprites/buildings/modular/wonder_%s.png" % race_key
		if ResourceLoader.exists(wpath):
			_wonder_atlases[race_key] = load(wpath) as Texture2D
		var rcp := "res://assets/sprites/buildings/modular/ruin_cap_%s.png" % race_key
		if ResourceLoader.exists(rcp):
			_ruin_cap_tex[race_key] = load(rcp) as Texture2D
		var rmp := "res://assets/sprites/buildings/modular/ruin_minor_%s.png" % race_key
		if ResourceLoader.exists(rmp):
			_ruin_minor_tex[race_key] = load(rmp) as Texture2D


static func resolve_race_key(archetype: String) -> String:
	return String(ARCH_TO_RACE_KEY.get(archetype, "human"))


static func resolve_path_col(civ_path: String) -> int:
	return int(MODULAR_PATH_COLS.get(civ_path, 0))


func get_loaded_modular_race_count() -> int:
	if _cap_atlases.is_empty():
		_preload_buildings()
	return _cap_atlases.size()


func get_loaded_modular_atlas_count() -> int:
	if _cap_atlases.is_empty() or _mini_atlases.is_empty():
		_preload_buildings()
	return _cap_atlases.size() + _mini_atlases.size() + _wonder_atlases.size() + _ruin_cap_tex.size() + _ruin_minor_tex.size()


func bind_world(data: WorldData) -> void:
	_world = data
	rebuild_territory()
	queue_redraw()


func rebuild_territory() -> void:
	if _world != null:
		var dims := _world.get_map_dims()
		var target_gw := maxi(1, dims.x / BLOCK)
		var target_gh := maxi(1, dims.y / BLOCK)
		if target_gw != _grid_w or target_gh != _grid_h or _owner_grid.size() != target_gw * target_gh:
			_grid_w = target_gw
			_grid_h = target_gh
			_owner_grid.resize(_grid_w * _grid_h)
	_owner_grid.fill(-1)
	if _world == null or _world.map_data == null or _world.civilizations.is_empty():
		return

	var map := _world.map_data
	for gy in range(_grid_h):
		var cy := gy * BLOCK + 2
		for gx in range(_grid_w):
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
			_owner_grid[gy * _grid_w + gx] = best_idx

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
	for gy in range(_grid_h):
		for gx in range(_grid_w):
			var idx := _owner_grid[gy * _grid_w + gx]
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
			if gy == 0 or _owner_grid[(gy - 1) * _grid_w + gx] != idx:
				draw_rect(Rect2(px, py, ART_BLOCK, 1), border_col)
			if gy == _grid_h - 1 or _owner_grid[(gy + 1) * _grid_w + gx] != idx:
				draw_rect(Rect2(px, py + ART_BLOCK - 1, ART_BLOCK, 1), border_col)
			if gx == 0 or _owner_grid[gy * _grid_w + (gx - 1)] != idx:
				draw_rect(Rect2(px, py, 1, ART_BLOCK), border_col)
			if gx == _grid_w - 1 or _owner_grid[gy * _grid_w + (gx + 1)] != idx:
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

	# 5. Smoking ancient ruins for fallen/collapsed empires (race-specific modular sprites!)
	for civ in _world.civilizations:
		if civ == null or not civ.collapsed:
			continue
		for s_i in range(civ.settlements.size()):
			var cell := civ.settlements[s_i]
			var rpx := int(round(cell.x * WorldMapData.CELL_PX))
			var rpy := int(round(cell.y * WorldMapData.CELL_PX))
			_draw_ruin(rpx, rpy, s_i == 0, civ.era, civ.archetype)
		for d_item in civ.districts:
			var dc: Vector2i = d_item.get("cell", Vector2i(-1, -1))
			if dc.x >= 0 and dc.y >= 0:
				_draw_ruin(int(round(dc.x * WorldMapData.CELL_PX)), int(round(dc.y * WorldMapData.CELL_PX)), false, civ.era, civ.archetype)

	# 6. Active 7-Era pixel-art capitals, settlements, Layer 9 auras, drones/starships & Era pip crests
	var pulse := int(sin(_anim_t * 4.5) > 0.0)
	var beat := sin(_anim_t * 3.0)
	for civ in _world.civilizations:
		if civ == null or civ.collapsed:
			continue
		for d_item in civ.districts:
			var dc: Vector2i = d_item.get("cell", Vector2i(-1, -1))
			if dc.x < 0 or dc.y < 0:
				continue
			var d_type := String(d_item.get("type", "farm"))
			var dpx := int(round(dc.x * WorldMapData.CELL_PX))
			var dpy := int(round(dc.y * WorldMapData.CELL_PX))
			_draw_district(dpx, dpy, d_type, civ.era, civ.archetype, civ.civ_path)
		for s_i in range(1, civ.settlements.size()):
			var sc := civ.settlements[s_i]
			var spx := int(round(sc.x * WorldMapData.CELL_PX))
			var spy := int(round(sc.y * WorldMapData.CELL_PX))
			_draw_minor_settlement(spx, spy, civ.era, civ.banner_color, pulse, civ.archetype, civ.civ_path)
		var c_px := int(round(civ.capital_cell.x * WorldMapData.CELL_PX))
		var c_py := int(round(civ.capital_cell.y * WorldMapData.CELL_PX))
		_draw_era_capital(c_px, c_py, civ.era, civ.banner_color, pulse, beat, civ.archetype, civ.civ_path)
		if civ.era >= 3 or not civ.civ_path.is_empty():
			var side_dir := 1 if (civ.civ_id.hash() % 2 == 0) else -1
			_draw_wonder(c_px + side_dir * 26, c_py, civ.archetype, civ.civ_path, civ.banner_color, civ.is_hybrid, pulse)
		_draw_era_pip_crest(c_px, c_py + 4, civ.era, civ.banner_color)
		if civ.era >= 6:
			_draw_orbital_craft(c_px, c_py - 4, civ.era, civ.banner_color)
		if not civ.civ_path.is_empty():
			_draw_path_aura(c_px, c_py - 6, civ.civ_path, civ.is_hybrid, pulse)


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


func _draw_wonder(px: int, py: int, archetype: String, civ_path: String, col: Color, is_hybrid: bool, pulse: int) -> void:
	if _wonder_atlases.is_empty():
		_preload_buildings()
	var race_key := resolve_race_key(archetype)
	var atlas: Texture2D = _wonder_atlases.get(race_key, null)
	if atlas == null:
		return
	var pcol_idx := resolve_path_col(civ_path)
	draw_rect(Rect2(px - 8, py + 2, 16, 3), Color(0.04, 0.06, 0.10, 0.42))
	if is_hybrid:
		var glow_c := CivPathSystem.get_path_color(civ_path)
		glow_c.a = 0.28 + 0.14 * float(pulse)
		draw_arc(Vector2(px, py - 8), 13.0, 0.0, TAU, 20, glow_c, 1.2, false)
	var src := Rect2(float(pcol_idx * WONDER_W), 0.0, float(WONDER_W), float(WONDER_H))
	draw_texture_rect_region(atlas, Rect2(float(px - 12), float(py - 22), float(WONDER_W), float(WONDER_H)), src, Color.WHITE, false)
	# Crisp kingdom banner-color crest on plinth front!
	draw_rect(Rect2(px - 4, py + 1, 8, 2), col)


func _draw_ruin(px: int, py: int, is_capital: bool, old_era: int, archetype: String = "Human") -> void:
	if _bld_tex.is_empty() or _ruin_cap_tex.is_empty():
		_preload_buildings()
	var race_key := resolve_race_key(archetype)
	var tex: Texture2D = (_ruin_cap_tex.get(race_key, null) if is_capital else _ruin_minor_tex.get(race_key, null)) as Texture2D
	if tex == null:
		tex = _bld_tex.get("ruin_cap" if is_capital else "ruin_minor", null) as Texture2D
	if is_capital:
		draw_rect(Rect2(px - 12, py + 4, 24, 4), Color(0.08, 0.08, 0.10, 0.42))
		if tex != null:
			draw_texture(tex, Vector2(px - 16, py - 22))
		if old_era >= 6:
			draw_rect(Rect2(px + 6, py, 2, 2), Color(0.28, 0.68, 0.78, 0.65))
		var sm_y := int(fmod(_anim_t * 6.0 + float(px), 12.0))
		draw_rect(Rect2(px - 8 + int(sin(_anim_t * 1.4) * 2.0), py - 12 - sm_y, 3, 2), Color(0.62, 0.62, 0.66, 0.48))
	else:
		draw_rect(Rect2(px - 6, py + 3, 12, 3), Color(0.08, 0.08, 0.10, 0.36))
		if tex != null:
			draw_texture(tex, Vector2(px - 9, py - 12))


func _draw_district(px: int, py: int, btype: String, era: int, archetype: String, civ_path: String) -> void:
	if _mini_atlases.is_empty():
		_preload_buildings()
	var clamped_e := clampi(era, 1, 7)
	var akey := "%s_%s" % [btype, resolve_race_key(archetype)]
	var atlas: Texture2D = _mini_atlases.get(akey, null)
	if atlas == null:
		return
	var pcol := resolve_path_col(civ_path)
	draw_rect(Rect2(px - 6, py + 2, 12, 3), Color(0.05, 0.08, 0.10, 0.34))
	var src := Rect2(float(pcol * MINI_CELL), float((clamped_e - 1) * MINI_CELL), float(MINI_CELL), float(MINI_CELL))
	draw_texture_rect_region(atlas, Rect2(float(px - 9), float(py - 12), float(MINI_CELL), float(MINI_CELL)), src, Color.WHITE, false)


func _draw_minor_settlement(px: int, py: int, era: int, col: Color, pulse: int, archetype: String = "Human", civ_path: String = "") -> void:
	if _bld_tex.is_empty() or _mini_atlases.is_empty():
		_preload_buildings()
	var clamped_e := clampi(era, 1, 7)
	var akey := "set_%s" % resolve_race_key(archetype)
	var atlas: Texture2D = _mini_atlases.get(akey, null)
	draw_rect(Rect2(px - 7, py + 3, 14, 3), Color(0.05, 0.08, 0.10, 0.40))
	if atlas != null:
		var pcol := resolve_path_col(civ_path)
		var src := Rect2(float(pcol * MINI_CELL), float((clamped_e - 1) * MINI_CELL), float(MINI_CELL), float(MINI_CELL))
		draw_texture_rect_region(atlas, Rect2(float(px - 9), float(py - 12), float(MINI_CELL), float(MINI_CELL)), src, Color.WHITE, false)
	else:
		var tex: Texture2D = _bld_tex.get("set_era%d" % clamped_e, null)
		if tex != null:
			draw_texture(tex, Vector2(px - 9, py - 9))
	# Crisp tiny faction pennant so kingdoms stay readable at a glance
	draw_rect(Rect2(px + 5, py - 9, 1, 5), Color(0.24, 0.16, 0.12))
	draw_rect(Rect2(px + 6, py - 9 + (1 if pulse == 1 else 0), 4, 2), col)


func _draw_era_capital(px: int, py: int, era: int, col: Color, pulse: int, beat: float, archetype: String = "Human", civ_path: String = "") -> void:
	if _bld_tex.is_empty() or _cap_atlases.is_empty():
		_preload_buildings()
	var clamped_e := clampi(era, 1, 7)
	var race_key := resolve_race_key(archetype)
	var path_col := resolve_path_col(civ_path)
	var atlas: Texture2D = _cap_atlases.get(race_key, null)
	var lift := int(round(beat * 1.5)) if clamped_e >= 7 else 0

	# Grounded contact shadow beneath the 32x32 capital (FOOT_Y=26 aligns cleanly with py+4!)
	draw_rect(Rect2(px - 14, py + 4, 28, 4), Color(0.04, 0.06, 0.10, 0.46))

	if clamped_e >= 7:
		# Luminous zenith beam behind the floating cosmic star-citadel
		draw_rect(Rect2(px - 2, py - 42, 4, 34), Color(0.45, 0.96, 1.0, 0.20 + 0.12 * float(pulse)))
		draw_rect(Rect2(px - 1, py - 46, 2, 38), Color(1.0, 0.96, 0.72, 0.65))
		draw_arc(Vector2(px, py - 6 + lift), 19.0 + float(pulse), 0.0, TAU, 28, Color(1.0, 0.88, 0.38, 0.72), 1.2, false)

	if atlas != null:
		var src := Rect2(float(path_col * CAP_CELL), float((clamped_e - 1) * CAP_CELL), float(CAP_CELL), float(CAP_CELL))
		draw_texture_rect_region(atlas, Rect2(float(px - 16), float(py - 22 + lift), float(CAP_CELL), float(CAP_CELL)), src, Color.WHITE, false)
	else:
		var tex: Texture2D = _bld_tex.get("cap_era%d" % clamped_e, null)
		if tex != null:
			draw_texture(tex, Vector2(px - 16, py - 18 + lift))

	# Strong kingdom banner-color crest bar along foundation so same-race kingdoms pop apart!
	draw_rect(Rect2(px - 9, py + 3 + lift, 18, 3), Color(0.08, 0.06, 0.08, 0.85))
	draw_rect(Rect2(px - 8, py + 4 + lift, 16, 2), col)
	draw_rect(Rect2(px - 8, py + 4 + lift, 5, 1), col.lightened(0.28))

	# Live animated faction flag + atmospheric touches matching each era!
	match clamped_e:
		1:
			var sm1 := int(fmod(_anim_t * 6.0, 10.0))
			draw_rect(Rect2(px - 1, py - 2 - sm1, 3, 2), Color(0.88, 0.86, 0.82, 0.48))
		2, 3, 4:
			var pole_y := py - (19 if clamped_e == 2 else (21 if clamped_e == 3 else 27))
			draw_rect(Rect2(px, pole_y, 1, 7), Color(0.28, 0.18, 0.12))
			draw_rect(Rect2(px + 1, pole_y, 6, 3), col)
			draw_rect(Rect2(px + 6, pole_y + (1 if pulse == 1 else 0), 2, 2), col.lightened(0.24))
		5:
			var dr := int(fmod(_anim_t * 8.0, 12.0))
			draw_rect(Rect2(px + 7 - dr / 2, py - 20 - dr / 2, 4, 3), Color(0.86, 0.88, 0.90, 0.56))
			draw_rect(Rect2(px + 1 - dr / 2, py - 18 - dr / 2, 3, 2), Color(0.80, 0.82, 0.86, 0.46))
			draw_rect(Rect2(px - 13, py - 20, 6, 3), col)
		6:
			var arc_col := Color(0.35, 0.96, 1.0, 0.62 + 0.24 * float(pulse))
			draw_arc(Vector2(px, py - 4), 18.0, PI, TAU, 24, arc_col, 1.2, false)
			draw_rect(Rect2(px - 14, py + 4, 28, 2), col)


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
