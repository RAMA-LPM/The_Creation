extends RefCounted
class_name DivinePowerSystem

## Divine Blessings, Interventions, Guidance definitions, and upgrade scaling (Layer 8).
## Pure logic & balance definitions; actual energy charges and logs go through ResourceManager/WorldManager.

const MAX_POWER_LEVEL := 5

const POWER_ORDER: Array[String] = [
	"rain_bless",
	"heal_bless",
	"growth_boom",
	"resource_bloom",
	"evo_spark",
	"calm_storm",
]

const POWER_DEFS: Dictionary = {
	"rain_bless": {
		"label": "Fertility Rain",
		"short": "Rain",
		"color": Color("#5cb6d6"),
		"cost": 12.0,
		"upgrade_base": 35.0,
		"tip": "Refills water/food & enriches soil fertility",
	},
	"heal_bless": {
		"label": "Purify & Heal",
		"short": "Heal",
		"color": Color("#6ee89e"),
		"cost": 14.0,
		"upgrade_base": 40.0,
		"tip": "Cures Curses & Plague, restores species Health",
	},
	"growth_boom": {
		"label": "Growth Boom",
		"short": "Grow",
		"color": Color("#f5d76e"),
		"cost": 16.0,
		"upgrade_base": 45.0,
		"tip": "Boosts population within carrying capacity",
	},
	"resource_bloom": {
		"label": "Resource Bloom",
		"short": "Bloom",
		"color": Color("#82d159"),
		"cost": 15.0,
		"upgrade_base": 40.0,
		"tip": "Restores local food, water, minerals & bio",
	},
	"evo_spark": {
		"label": "Evolution Spark",
		"short": "Evo",
		"color": Color("#c48cff"),
		"cost": 24.0,
		"upgrade_base": 55.0,
		"tip": "Accelerates evolution progress for sentient races",
	},
	"calm_storm": {
		"label": "Calm Disasters",
		"short": "Calm",
		"color": Color("#e3f4fc"),
		"cost": 20.0,
		"upgrade_base": 50.0,
		"tip": "Stops active disasters & restores climate stability",
	},
}

const GUIDANCE_MODES: Array[String] = [
	"Balanced",
	"Research",
	"Tech",
	"Agriculture",
	"Military",
	"Exploration",
]
const GUIDANCE_CHANGE_COST := 10.0


static func get_cast_cost(power_id: String) -> float:
	if POWER_DEFS.has(power_id):
		return float(POWER_DEFS[power_id]["cost"])
	return 15.0


static func get_label(power_id: String) -> String:
	if POWER_DEFS.has(power_id):
		return String(POWER_DEFS[power_id]["label"])
	return power_id.capitalize()


static func get_color(power_id: String) -> Color:
	if POWER_DEFS.has(power_id):
		return POWER_DEFS[power_id]["color"]
	return Color("#f5d76e")


static func get_upgrade_cost(power_id: String, current_level: int) -> float:
	if not POWER_DEFS.has(power_id) or current_level >= MAX_POWER_LEVEL:
		return 0.0
	var base := float(POWER_DEFS[power_id]["upgrade_base"])
	return roundf(base * pow(1.45, float(maxi(0, current_level - 1))))


static func get_effect_multiplier(level: int) -> float:
	return 1.0 + float(maxi(0, level - 1)) * 0.25


static func apply_power(world: WorldData, power_id: String, level: int, tick_number: int, cell: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var res := {"ok": false, "dirty": Rect2i(), "summary": "", "color": get_color(power_id)}
	if world == null or not POWER_DEFS.has(power_id):
		return res

	var mult := get_effect_multiplier(level)
	match power_id:
		"rain_bless":
			var w_cap := ResourceManager.get_world_resource_cap(world, "water")
			var f_cap := ResourceManager.get_world_resource_cap(world, "food")
			world.resources["water"] = minf(w_cap, float(world.resources.get("water", 0.0)) + 40.0 * mult)
			world.resources["food"] = minf(f_cap, float(world.resources.get("food", 0.0)) + 28.0 * mult)
			world.fertility_offset = maxf(world.fertility_offset, 10.0 * mult)
			if world.map_data != null and cell.x >= 0 and cell.y >= 0:
				var p_res: Dictionary = world.map_data.paint_circle(cell.x, cell.y, 4, WorldMapData.Terrain.FERTILE_GRASS)
				res["dirty"] = p_res["dirty"]
			res["summary"] = "Rain blessed %s (Water/Food +Fertility)" % world.world_name

		"heal_bless":
			var cured_plague := false
			for i in range(world.active_disasters.size() - 1, -1, -1):
				var k := String(world.active_disasters[i].get("kind", ""))
				if k == "plague" or k == "curse":
					world.active_disasters.remove_at(i)
					cured_plague = true
			for sp in world.species:
				if sp != null and sp.population > 0:
					sp.health = minf(100.0, sp.health + 22.0 * mult)
					sp.cursed_ticks = 0
			res["summary"] = "Healed %s%s" % [world.world_name, " (Cured Plague/Curse)" if cured_plague else ""]

		"growth_boom":
			var cap := PopulationSystem.get_world_carrying_capacity(world)
			var hard_ceiling := int(round(float(cap) * 1.25))
			var added_total := 0
			for sp in world.species:
				if sp != null and sp.population > 0:
					var room := maxi(0, hard_ceiling - world.population)
					if room <= 0:
						break
					var bonus := mini(room, maxi(2, int(round(float(sp.population) * 0.14 * mult))))
					sp.population += bonus
					world.recalculate_population()
					added_total += bonus
			res["summary"] = "Growth Boom on %s (+%d pop)" % [world.world_name, added_total]

		"resource_bloom":
			var f_gain := 32.0 * mult
			var w_gain := 30.0 * mult
			var m_gain := 26.0 * mult
			var b_gain := 30.0 * mult
			world.resources["food"] = minf(ResourceManager.get_world_resource_cap(world, "food"), float(world.resources.get("food", 0.0)) + f_gain)
			world.resources["water"] = minf(ResourceManager.get_world_resource_cap(world, "water"), float(world.resources.get("water", 0.0)) + w_gain)
			world.resources["minerals"] = minf(ResourceManager.get_world_resource_cap(world, "minerals"), float(world.resources.get("minerals", 0.0)) + m_gain)
			world.resources["biological"] = minf(ResourceManager.get_world_resource_cap(world, "biological"), float(world.resources.get("biological", 0.0)) + b_gain)
			if world.map_data != null and cell.x >= 0 and cell.y >= 0:
				var b_res: Dictionary = world.map_data.paint_circle(cell.x, cell.y, 4, WorldMapData.Terrain.FOREST_FLOOR)
				res["dirty"] = b_res["dirty"]
			res["summary"] = "Resource Bloom enriched %s" % world.world_name

		"evo_spark":
			var prog_gain := 42.0 * mult
			var boosted := 0
			for sp in world.species:
				if sp != null and sp.population > 0 and sp.is_sentient_race:
					sp.evolution_progress += prog_gain
					boosted += 1
			var evo_e := EvolutionSystem.resolve_pending_evolutions(world, tick_number)
			if evo_e > 0.0:
				ResourceManager.add_energy(evo_e, "Divine Evolution Spark (%s)" % world.world_name, tick_number)
			res["summary"] = "Evolution Spark energized %d race(s)" % boosted

		"calm_storm":
			var stopped := world.active_disasters.size()
			world.active_disasters.clear()
			world.temp_offset_c = 0.0
			world.water_offset = 0.0
			world.fertility_offset = maxf(0.0, world.fertility_offset)
			for sp in world.species:
				if sp != null:
					sp.cursed_ticks = 0
			res["summary"] = "Calmed %d active disaster(s) on %s" % [stopped, world.world_name]

	world.log_evolution("Yr %d — Divine Power: %s (Lv %d)" % [tick_number, String(res["summary"]), level])
	res["ok"] = true
	return res
