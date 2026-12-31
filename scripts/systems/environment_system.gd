extends RefCounted
class_name EnvironmentSystem

## Manages dynamic environmental drift, active WorldBox-style disasters/curses,
## and finite-duration climate recovery for each world (Layer 6).

const DISASTER_DEFS: Dictionary = {
	"drought": {
		"label": "Drought",
		"short": "Dry",
		"color": Color("#e8a848"),
		"cost": 16.0,
		"duration": 8,
		"temp_delta": 18.0,
		"water_delta": -24.0,
		"fertility_delta": -18.0,
		"tip": "Heat spikes, dries food & water for 8 yr",
	},
	"flood": {
		"label": "Flood",
		"short": "Flood",
		"color": Color("#3c8ed6"),
		"cost": 18.0,
		"duration": 7,
		"temp_delta": -4.0,
		"water_delta": 26.0,
		"fertility_delta": -6.0,
		"tip": "Floods target basin & swells water for 7 yr",
	},
	"volcano": {
		"label": "Volcano",
		"short": "Lava",
		"color": Color("#ff621f"),
		"cost": 30.0,
		"duration": 9,
		"temp_delta": 12.0,
		"water_delta": -8.0,
		"fertility_delta": -10.0,
		"tip": "Carves lava crater & ash peak, hurts nearby pop",
	},
	"cold_snap": {
		"label": "Cold Snap",
		"short": "Cold",
		"color": Color("#7ecdf2"),
		"cost": 14.0,
		"duration": 8,
		"temp_delta": -24.0,
		"water_delta": 0.0,
		"fertility_delta": -14.0,
		"tip": "Freezing storm tests cold adaptation for 8 yr",
	},
	"plague": {
		"label": "Plague",
		"short": "Plag",
		"color": Color("#9c58cc"),
		"cost": 22.0,
		"duration": 8,
		"temp_delta": 0.0,
		"water_delta": 0.0,
		"fertility_delta": -8.0,
		"tip": "Spreads disease, lowers health for 8 yr",
	},
	"curse": {
		"label": "Curse",
		"short": "Curse",
		"color": Color("#cc3852"),
		"cost": 12.0,
		"duration": 10,
		"temp_delta": 0.0,
		"water_delta": 0.0,
		"fertility_delta": 0.0,
		"tip": "Curses sentient races (-health & -strength, 10 yr)",
	},
}

const DISASTER_ORDER: Array[String] = ["drought", "flood", "volcano", "cold_snap", "plague", "curse"]


static func get_cost(kind: String) -> float:
	if DISASTER_DEFS.has(kind):
		return float(DISASTER_DEFS[kind]["cost"])
	return 15.0


static func get_label(kind: String) -> String:
	if DISASTER_DEFS.has(kind):
		return String(DISASTER_DEFS[kind]["label"])
	return kind.capitalize()


static func trigger_disaster(world: WorldData, kind: String, tick_number: int, cell: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var result := {"ok": false, "dirty": Rect2i()}
	if world == null or not DISASTER_DEFS.has(kind):
		return result
	var def: Dictionary = DISASTER_DEFS[kind]

	# Avoid stacking identical disaster infinitely: refresh duration if already active
	var refreshed := false
	for entry in world.active_disasters:
		if String(entry.get("kind", "")) == kind:
			entry["remaining"] = maxi(int(entry.get("remaining", 0)), int(def["duration"]))
			entry["cell"] = cell
			refreshed = true
			break
	if not refreshed:
		world.active_disasters.append({
			"kind": kind,
			"label": String(def["label"]),
			"remaining": int(def["duration"]),
			"started_tick": tick_number,
			"cell": cell,
		})

	# Immediate tactile world impact
	match kind:
		"drought":
			world.resources["food"] = maxf(0.0, float(world.resources.get("food", 0.0)) * 0.72)
			world.resources["water"] = maxf(0.0, float(world.resources.get("water", 0.0)) * 0.65)
		"flood":
			var cap_w := ResourceManager.get_world_resource_cap(world, "water")
			world.resources["water"] = minf(cap_w, float(world.resources.get("water", 0.0)) + 28.0)
			if world.map_data != null and cell.x >= 0 and cell.y >= 0:
				var fres: Dictionary = world.map_data.stamp_flood_pool(cell.x, cell.y, 6)
				result["dirty"] = fres["dirty"]
			_apply_casualties(world, 0.08, tick_number)
		"volcano":
			if world.map_data != null and cell.x >= 0 and cell.y >= 0:
				var vres: Dictionary = world.map_data.stamp_volcano_crater(cell.x, cell.y, 5)
				result["dirty"] = vres["dirty"]
			_apply_casualties(world, 0.14, tick_number)
			world.resources["minerals"] = minf(
				ResourceManager.get_world_resource_cap(world, "minerals"),
				float(world.resources.get("minerals", 0.0)) + 18.0
			)
		"cold_snap":
			world.resources["food"] = maxf(0.0, float(world.resources.get("food", 0.0)) * 0.82)
		"plague":
			for sp in world.species:
				if sp != null and sp.population > 0:
					sp.health = maxf(10.0, sp.health - 12.0)
		"curse":
			for sp in world.species:
				if sp != null and sp.population > 0 and sp.is_sentient_race:
					sp.cursed_ticks = maxi(sp.cursed_ticks, int(def["duration"]))
					sp.health = maxf(10.0, sp.health - 10.0)

	_recompute_offsets(world, tick_number)
	world.log_evolution("Yr %d — Disaster struck: %s" % [tick_number, String(def["label"])])
	result["ok"] = true
	return result


static func process_world_tick(world: WorldData, tick_number: int) -> void:
	if world == null:
		return

	# Tick down active disasters and remove expired ones so simulation always recovers cleanly
	for i in range(world.active_disasters.size() - 1, -1, -1):
		var entry: Dictionary = world.active_disasters[i]
		entry["remaining"] = int(entry.get("remaining", 0)) - 1
		var kind := String(entry.get("kind", ""))
		if kind == "drought":
			world.resources["water"] = maxf(0.0, float(world.resources.get("water", 0.0)) - 4.0)
			world.resources["food"] = maxf(0.0, float(world.resources.get("food", 0.0)) - 3.0)
		elif kind == "plague":
			for sp in world.species:
				if sp != null and sp.population > 0:
					sp.health = maxf(8.0, sp.health - 4.0)

		if int(entry["remaining"]) <= 0:
			world.active_disasters.remove_at(i)
			world.log_evolution("Yr %d — %s subsided" % [tick_number, String(entry.get("label", kind))])

	for sp in world.species:
		if sp != null and sp.cursed_ticks > 0:
			sp.cursed_ticks = maxi(0, sp.cursed_ticks - 1)

	_recompute_offsets(world, tick_number)


static func has_disaster(world: WorldData, kind: String) -> bool:
	if world == null:
		return false
	for entry in world.active_disasters:
		if String(entry.get("kind", "")) == kind:
			return true
	return false


static func get_primary_disaster_tint(world: WorldData) -> Color:
	if world == null or world.active_disasters.is_empty():
		return Color(0, 0, 0, 0)
	var kind := String(world.active_disasters[0].get("kind", ""))
	match kind:
		"drought":
			return Color(0.95, 0.62, 0.18, 0.16)
		"flood":
			return Color(0.18, 0.48, 0.85, 0.18)
		"volcano":
			return Color(0.95, 0.28, 0.10, 0.16)
		"cold_snap":
			return Color(0.55, 0.84, 1.0, 0.20)
		"plague":
			return Color(0.58, 0.24, 0.72, 0.18)
		"curse":
			return Color(0.76, 0.12, 0.24, 0.16)
		_:
			return Color(0, 0, 0, 0)


static func get_active_summary(world: WorldData) -> String:
	if world == null or world.active_disasters.is_empty():
		return ""
	var parts := PackedStringArray()
	for entry in world.active_disasters:
		parts.append("%s (%dyr)" % [String(entry.get("label", "")), int(entry.get("remaining", 0))])
	return ", ".join(parts)


static func _recompute_offsets(world: WorldData, tick_number: int) -> void:
	# Gentle seasonal oscillation (-2.5..+2.5°C) + finite disaster offsets
	var t_off := sin(float(tick_number) * 0.18) * 2.5
	var w_off := 0.0
	var f_off := 0.0
	for entry in world.active_disasters:
		var kind := String(entry.get("kind", ""))
		if not DISASTER_DEFS.has(kind):
			continue
		var def: Dictionary = DISASTER_DEFS[kind]
		t_off += float(def["temp_delta"])
		w_off += float(def["water_delta"])
		f_off += float(def["fertility_delta"])
	world.temp_offset_c = t_off
	world.water_offset = w_off
	world.fertility_offset = f_off


static func _apply_casualties(world: WorldData, fraction: float, tick_number: int) -> void:
	var total_e := 0.0
	var total_d := 0
	for sp in world.species:
		if sp == null or sp.population <= 0:
			continue
		var loss := maxi(1, int(floor(float(sp.population) * fraction)))
		loss = mini(loss, sp.population)
		sp.population -= loss
		sp.total_deaths += loss
		sp.last_deaths += loss
		sp.health = maxf(8.0, sp.health - 6.0)
		var ey := PopulationSystem.compute_death_energy(sp, loss)
		total_e += ey
		total_d += loss
		sp.total_energy_harvested += ey
		sp.last_energy_yield += ey
		if sp.population <= 0:
			sp.status_note = "Extinct"
	world.recalculate_population()
	if total_e > 0.001:
		ResourceManager.add_energy(total_e, "Disaster losses (%s: %d deaths)" % [world.world_name, total_d], tick_number)
