extends RefCounted
class_name CivPathSystem

## Layer 9 — Six Extreme Civilization Paths & Five Gameplay-Distinct Hybrid Civilizations.
## Base paths can be awakened once per kingdom (25 E). Hybrids fuse two qualifying Era 2+ kingdoms
## into a NEW hybrid civilization (65 E) without mutating or destroying either source kingdom.

const PATH_UNLOCK_COST := 25.0
const HYBRID_UNLOCK_COST := 65.0
const MIN_ERA_FOR_HYBRID := 2

const BASE_PATH_ORDER: Array[String] = [
	"Magic",
	"Cultivation",
	"Martial Arts",
	"Technology",
	"Steampunk",
	"Biology",
]

const PATH_DEFS: Dictionary = {
	"Magic": {
		"label": "Magic",
		"color": Color("#b27cff"),
		"pinnacle": "God of Magic",
		"tip": "+50% Knowledge, +20% Tech, Curse-resistant, +1.5E era bonus",
		"know_mult": 1.50,
		"tech_mult": 1.20,
		"culture_mult": 1.15,
		"econ_mult": 1.0,
		"mil_mult": 1.15,
		"stab_bonus": 1.0,
		"settlement_thresh": 24.0,
		"evo_bonus": 0.0,
		"health_regen": 0.0,
		"war_loss_mult": 1.0,
		"energy_bonus": 1.5,
		"is_hybrid": false,
	},
	"Cultivation": {
		"label": "Cultivation",
		"color": Color("#54e6d2"),
		"pinnacle": "Immortal Ascendant",
		"tip": "+40% Culture, +2.2 Stability, +3 Health/tick, +1.0E era bonus",
		"know_mult": 1.20,
		"tech_mult": 1.05,
		"culture_mult": 1.40,
		"econ_mult": 1.0,
		"mil_mult": 1.20,
		"stab_bonus": 2.2,
		"settlement_thresh": 24.0,
		"evo_bonus": 2.0,
		"health_regen": 3.0,
		"war_loss_mult": 0.9,
		"energy_bonus": 1.0,
		"is_hybrid": false,
	},
	"Martial Arts": {
		"label": "Martial Arts",
		"color": Color("#ff6854"),
		"pinnacle": "World-Breaker",
		"tip": "+55% Military, -35% War Losses, +1.2 Stability",
		"know_mult": 1.0,
		"tech_mult": 1.0,
		"culture_mult": 1.15,
		"econ_mult": 1.0,
		"mil_mult": 1.55,
		"stab_bonus": 1.2,
		"settlement_thresh": 23.0,
		"evo_bonus": 1.5,
		"health_regen": 1.0,
		"war_loss_mult": 0.65,
		"energy_bonus": 0.5,
		"is_hybrid": false,
	},
	"Technology": {
		"label": "Technology",
		"color": Color("#54b4ff"),
		"pinnacle": "Star-Destroyer",
		"tip": "+50% Tech, +25% Economy, +25% Military",
		"know_mult": 1.20,
		"tech_mult": 1.50,
		"culture_mult": 0.95,
		"econ_mult": 1.25,
		"mil_mult": 1.25,
		"stab_bonus": 0.5,
		"settlement_thresh": 22.0,
		"evo_bonus": 0.0,
		"health_regen": 0.0,
		"war_loss_mult": 0.9,
		"energy_bonus": 1.0,
		"is_hybrid": false,
	},
	"Steampunk": {
		"label": "Steampunk",
		"color": Color("#f0a848"),
		"pinnacle": "Sky-Citadel",
		"tip": "+45% Economy, +30% Tech, Cheaper Settlements (18)",
		"know_mult": 1.05,
		"tech_mult": 1.30,
		"culture_mult": 1.0,
		"econ_mult": 1.45,
		"mil_mult": 1.15,
		"stab_bonus": 0.8,
		"settlement_thresh": 18.0,
		"evo_bonus": 0.0,
		"health_regen": 0.0,
		"war_loss_mult": 0.95,
		"energy_bonus": 0.8,
		"is_hybrid": false,
	},
	"Biology": {
		"label": "Biology",
		"color": Color("#6ee878"),
		"pinnacle": "Apex Bio-Monster",
		"tip": "+6 Evo Progress/tick, +4 Health/tick, +35% Military",
		"know_mult": 1.05,
		"tech_mult": 1.10,
		"culture_mult": 1.05,
		"econ_mult": 1.15,
		"mil_mult": 1.35,
		"stab_bonus": 1.4,
		"settlement_thresh": 21.0,
		"evo_bonus": 6.0,
		"health_regen": 4.0,
		"war_loss_mult": 0.8,
		"energy_bonus": 0.8,
		"is_hybrid": false,
	},
	# --- 5 Official Hybrid Civilizations ---
	"Magitech": {
		"label": "Magitech",
		"color": Color("#8ca8ff"),
		"pinnacle": "Arcane Star-Engine",
		"tip": "+55% Tech, +50% Knowledge, +25% Military, +2.0E era bonus",
		"know_mult": 1.50,
		"tech_mult": 1.55,
		"culture_mult": 1.20,
		"econ_mult": 1.30,
		"mil_mult": 1.25,
		"stab_bonus": 1.5,
		"settlement_thresh": 20.0,
		"evo_bonus": 1.0,
		"health_regen": 1.0,
		"war_loss_mult": 0.85,
		"energy_bonus": 2.0,
		"is_hybrid": true,
	},
	"Spiritual Evolution": {
		"label": "Spiritual Evolution",
		"color": Color("#54f2b0"),
		"pinnacle": "Primordial Deity-Beast",
		"tip": "+45% Culture, +10 Evo Progress/tick, +5 Health/tick, +2.5 Stab",
		"know_mult": 1.25,
		"tech_mult": 1.15,
		"culture_mult": 1.45,
		"econ_mult": 1.20,
		"mil_mult": 1.40,
		"stab_bonus": 2.5,
		"settlement_thresh": 21.0,
		"evo_bonus": 10.0,
		"health_regen": 5.0,
		"war_loss_mult": 0.75,
		"energy_bonus": 1.8,
		"is_hybrid": true,
	},
	"Biomechanical": {
		"label": "Biomechanical",
		"color": Color("#a8d85c"),
		"pinnacle": "Living Sky-Titan",
		"tip": "+50% Economy, +40% Tech & Mil, Settlements (16), +4 Evo/tick",
		"know_mult": 1.15,
		"tech_mult": 1.40,
		"culture_mult": 1.05,
		"econ_mult": 1.50,
		"mil_mult": 1.40,
		"stab_bonus": 1.8,
		"settlement_thresh": 16.0,
		"evo_bonus": 4.0,
		"health_regen": 2.5,
		"war_loss_mult": 0.75,
		"energy_bonus": 1.6,
		"is_hybrid": true,
	},
	"Cyber Martial Arts": {
		"label": "Cyber Martial Arts",
		"color": Color("#ff8a66"),
		"pinnacle": "Nova-Blade Sovereign",
		"tip": "+75% Military, +35% Tech, -50% War Losses, +1.5 Stability",
		"know_mult": 1.15,
		"tech_mult": 1.35,
		"culture_mult": 1.15,
		"econ_mult": 1.20,
		"mil_mult": 1.75,
		"stab_bonus": 1.5,
		"settlement_thresh": 21.0,
		"evo_bonus": 2.0,
		"health_regen": 1.0,
		"war_loss_mult": 0.50,
		"energy_bonus": 1.5,
		"is_hybrid": true,
	},
	"Arcane Cultivation": {
		"label": "Arcane Cultivation",
		"color": Color("#a89cff"),
		"pinnacle": "Celestial Arch-Immortal",
		"tip": "+60% Know & Culture, +3.0 Stab, +4 Health/tick, +3.0E era bonus",
		"know_mult": 1.60,
		"tech_mult": 1.25,
		"culture_mult": 1.60,
		"econ_mult": 1.10,
		"mil_mult": 1.30,
		"stab_bonus": 3.0,
		"settlement_thresh": 22.0,
		"evo_bonus": 3.0,
		"health_regen": 4.0,
		"war_loss_mult": 0.75,
		"energy_bonus": 3.0,
		"is_hybrid": true,
	},
}

const HYBRID_RECIPES: Array[Dictionary] = [
	{"path_a": "Magic", "path_b": "Technology", "result": "Magitech"},
	{"path_a": "Cultivation", "path_b": "Biology", "result": "Spiritual Evolution"},
	{"path_a": "Steampunk", "path_b": "Biology", "result": "Biomechanical"},
	{"path_a": "Martial Arts", "path_b": "Technology", "result": "Cyber Martial Arts"},
	{"path_a": "Magic", "path_b": "Cultivation", "result": "Arcane Cultivation"},
]


static func get_mods(path_id: String) -> Dictionary:
	if PATH_DEFS.has(path_id):
		return PATH_DEFS[path_id]
	return {
		"label": "Unaligned",
		"color": Color("#94aac9"),
		"pinnacle": "Cosmic Sovereign",
		"tip": "Balanced unawakened civilization",
		"know_mult": 1.0,
		"tech_mult": 1.0,
		"culture_mult": 1.0,
		"econ_mult": 1.0,
		"mil_mult": 1.0,
		"stab_bonus": 0.0,
		"settlement_thresh": 24.0,
		"evo_bonus": 0.0,
		"health_regen": 0.0,
		"war_loss_mult": 1.0,
		"energy_bonus": 0.0,
		"is_hybrid": false,
	}


static func get_path_color(path_id: String) -> Color:
	return get_mods(path_id)["color"]


static func get_pinnacle_title(path_id: String) -> String:
	return String(get_mods(path_id)["pinnacle"])


static func find_hybrid_result(path_a: String, path_b: String) -> String:
	for r in HYBRID_RECIPES:
		var ra: String = String(r["path_a"])
		var rb: String = String(r["path_b"])
		if (path_a == ra and path_b == rb) or (path_a == rb and path_b == ra):
			return String(r["result"])
	return ""


static func find_recipe_pair_in_world(world: WorldData, recipe: Dictionary) -> Array[CivilizationData]:
	var pair: Array[CivilizationData] = []
	if world == null:
		return pair
	var need_a := String(recipe["path_a"])
	var need_b := String(recipe["path_b"])
	var civ_a: CivilizationData = null
	var civ_b: CivilizationData = null
	for c in world.civilizations:
		if c == null or c.collapsed or c.is_hybrid or c.era < MIN_ERA_FOR_HYBRID:
			continue
		if civ_a == null and c.civ_path == need_a:
			civ_a = c
		elif civ_b == null and c.civ_path == need_b:
			civ_b = c
	if civ_a != null and civ_b != null:
		pair.append(civ_a)
		pair.append(civ_b)
	return pair


static func has_hybrid_already(world: WorldData, hybrid_path: String) -> bool:
	if world == null:
		return false
	for c in world.civilizations:
		if c != null and not c.collapsed and c.is_hybrid and c.civ_path == hybrid_path:
			return true
	return false


static func can_fuse_civs(world: WorldData, civ_a: CivilizationData, civ_b: CivilizationData) -> String:
	if world == null or civ_a == null or civ_b == null:
		return ""
	if civ_a.civ_id == civ_b.civ_id:
		return ""
	if civ_a.collapsed or civ_b.collapsed:
		return ""
	if civ_a.is_hybrid or civ_b.is_hybrid:
		return ""
	if civ_a.era < MIN_ERA_FOR_HYBRID or civ_b.era < MIN_ERA_FOR_HYBRID:
		return ""
	var result_path := find_hybrid_result(civ_a.civ_path, civ_b.civ_path)
	if result_path.is_empty() or has_hybrid_already(world, result_path):
		return ""
	return result_path


static func create_hybrid_civ(
	world: WorldData,
	civ_a: CivilizationData,
	civ_b: CivilizationData,
	tick_number: int
) -> CivilizationData:
	var result_path := can_fuse_civs(world, civ_a, civ_b)
	if result_path.is_empty():
		return null

	var mods := get_mods(result_path)
	var hybrid := CivilizationData.new()
	hybrid.civ_id = world.allocate_civ_id()
	hybrid.world_id = world.world_id
	hybrid.species_id = civ_a.species_id
	hybrid.species_name = "%s × %s" % [civ_a.species_name, civ_b.species_name]
	hybrid.archetype = civ_a.archetype
	hybrid.civ_path = result_path
	hybrid.is_hybrid = true
	hybrid.parent_civ_ids = [civ_a.civ_id, civ_b.civ_id]
	hybrid.parent_paths = [civ_a.civ_path, civ_b.civ_path]
	hybrid.banner_color = civ_a.banner_color.lerp(civ_b.banner_color, 0.5).lerp(mods["color"], 0.35)
	hybrid.civ_name = "%s Compact" % result_path
	hybrid.era = maxi(civ_a.era, civ_b.era)
	hybrid.founded_tick = tick_number
	hybrid.capital_cell = _find_hybrid_capital_cell(world, civ_a, civ_b)
	hybrid.settlements = [hybrid.capital_cell]
	hybrid.territory_radius = 12 + hybrid.era * 3

	hybrid.population = int(round(float(civ_a.population + civ_b.population) * 0.5))
	hybrid.intelligence = roundf(maxf(civ_a.intelligence, civ_b.intelligence) + 4.0)
	hybrid.knowledge = roundf((civ_a.knowledge + civ_b.knowledge) * 0.65)
	hybrid.technology = roundf(maxf(civ_a.technology, civ_b.technology) + 12.0)
	hybrid.culture = roundf((civ_a.culture + civ_b.culture) * 0.65)
	hybrid.stability = clampf((civ_a.stability + civ_b.stability) * 0.5 + 8.0, 50.0, 100.0)
	hybrid.economy = roundf((civ_a.economy + civ_b.economy) * 0.65)
	hybrid.military_strength = roundf((civ_a.military_strength + civ_b.military_strength) * 0.60 * 10.0) / 10.0
	hybrid.status = "Active"
	hybrid.last_processed_tick = tick_number

	world.civilizations.append(hybrid)
	world.civ_map_dirty = true
	world.log_civ_event("Yr %d — Hybrid Created: %s (%s + %s) from %s & %s" % [
		tick_number,
		hybrid.civ_name,
		civ_a.civ_path,
		civ_b.civ_path,
		civ_a.civ_name,
		civ_b.civ_name,
	])
	return hybrid


static func _find_hybrid_capital_cell(world: WorldData, civ_a: CivilizationData, civ_b: CivilizationData) -> Vector2i:
	var mid := Vector2i(
		(civ_a.capital_cell.x + civ_b.capital_cell.x) / 2,
		(civ_a.capital_cell.y + civ_b.capital_cell.y) / 2
	)
	var map := world.map_data
	if map == null:
		return Vector2i(clampi(mid.x + 12, 24, WorldMapData.MAP_W - 25), clampi(mid.y + 10, 20, WorldMapData.MAP_H - 21))

	for r in range(0, 32, 2):
		for angle_i in range(12):
			var ang := TAU * float(angle_i) / 12.0
			var cx := clampi(int(round(mid.x + cos(ang) * float(r))), 18, WorldMapData.MAP_W - 19)
			var cy := clampi(int(round(mid.y + sin(ang) * float(r))), 16, WorldMapData.MAP_H - 17)
			var t := map.get_terrain(cx, cy)
			if WorldMapData.is_water(t) or t == WorldMapData.Terrain.MOUNTAIN or t == WorldMapData.Terrain.LAVA or t == WorldMapData.Terrain.SNOW:
				continue
			var clear := true
			for c in world.civilizations:
				if c != null and not c.collapsed and c.capital_cell.distance_to(Vector2i(cx, cy)) < 16.0:
					clear = false
					break
			if clear:
				return Vector2i(cx, cy)
	return mid
