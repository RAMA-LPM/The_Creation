extends RefCounted
class_name FaunaSystem

## Autonomous biome-tiered fauna emergence & subtle ecosystem auras.
## Spawns Natural real-world animals immediately on living biomes (tick 5+),
## Mythical beasts as worlds mature or turn arcane, and Experimental anomalies
## from disasters or Era 4+ / tech-bio civilizations — all costing 0 Primordial Energy.

const MAX_WILD_SPECIES_PER_WORLD := 6
const EMERGE_START_TICK := 5
const EMERGE_INTERVAL_TICKS := 6

const MYTHICAL_PATHS: Array[String] = [
	"Magic", "Cultivation", "Arcane Cultivation", "Spiritual Evolution", "Arcane Bio-Ascendancy",
]
const EXPERIMENTAL_PATHS: Array[String] = [
	"Technology", "Steampunk", "Biology", "Magitech",
	"Cyber Martial Arts", "Spiritual Evolution", "Arcane Bio-Ascendancy", "Clockwork Dominion",
]
const ANOMALY_DISASTERS: Array[String] = ["plague", "volcano", "cold_snap", "curse"]


static func process_world_tick(world: WorldData, tick_number: int) -> void:
	if world == null:
		return

	_apply_fauna_auras(world)

	if tick_number < EMERGE_START_TICK or tick_number % EMERGE_INTERVAL_TICKS != 0:
		return

	var active_wild_count := 0
	var existing_arch: Dictionary = {}
	for sp in world.species:
		if sp == null or sp.is_sentient_race:
			continue
		if sp.population > 0:
			active_wild_count += 1
			existing_arch[sp.archetype] = sp

	if active_wild_count >= MAX_WILD_SPECIES_PER_WORLD:
		return

	var food_val := float(world.resources.get("food", 0.0))
	var water_val := float(world.resources.get("water", 0.0))
	if food_val < 12.0 or water_val < 10.0:
		return

	# Check world maturity & unlocks
	var max_era := 0
	var max_evo := 1
	var has_mythic_path := false
	var has_exp_path := false
	for sp in world.species:
		if sp != null and sp.is_sentient_race and sp.population > 0:
			max_evo = maxi(max_evo, sp.evolution_level)
	for c in world.civilizations:
		if c != null and not c.collapsed:
			max_era = maxi(max_era, c.era)
			if c.civ_path in MYTHICAL_PATHS:
				has_mythic_path = true
			if c.civ_path in EXPERIMENTAL_PATHS:
				has_exp_path = true

	var has_anomaly_disaster := false
	for d in world.active_disasters:
		if String(d.get("kind", "")) in ANOMALY_DISASTERS:
			has_anomaly_disaster = true
			break

	var mythic_unlocked := world.world_age >= 35 or max_evo >= 3 or has_mythic_path
	var experimental_unlocked := max_era >= 4 or has_anomaly_disaster or has_exp_path

	# Prefer highest newly-unlocked missing tier so worlds evolve visually as eras & anomalies arrive
	var candidate_tiers: Array[String] = []
	if experimental_unlocked and (has_anomaly_disaster or tick_number % 12 == 0):
		candidate_tiers.append("Experimental")
	if mythic_unlocked:
		candidate_tiers.append("Mythical")
	candidate_tiers.append("Natural")
	if experimental_unlocked and not candidate_tiers.has("Experimental"):
		candidate_tiers.append("Experimental")

	var chosen := ""
	var chosen_tier := ""
	for tier in candidate_tiers:
		var pool := SpeciesData.get_fauna_ids_for_env(world.environment_type, tier)
		for fname in pool:
			if not existing_arch.has(fname):
				chosen = fname
				chosen_tier = tier
				break
		if not chosen.is_empty():
			break

	if chosen.is_empty():
		return

	var preset := SpeciesData.get_fauna_preset(chosen)
	var sp_new := _spawn_autonomous_fauna(world, chosen, preset, chosen_tier, tick_number)
	if sp_new != null:
		world.recalculate_population()
		if world.population > 0 and world.development_status in ["Dormant", "Barren", "Nascent"]:
			world.development_status = "Living"
		WorldManager.species_changed.emit(world.world_id)


static func _spawn_autonomous_fauna(
	world: WorldData,
	fauna_name: String,
	preset: Dictionary,
	tier: String,
	tick_number: int
) -> SpeciesData:
	# Revive extinct same-archetype entry if present so species list stays tidy
	var target: SpeciesData = null
	for sp in world.species:
		if sp != null and not sp.is_sentient_race and sp.archetype == fauna_name:
			target = sp
			break

	var pop_add := maxi(2, int(round(float(preset.get("starter_pop", 4)) * 0.75)))
	var world_cap := PopulationSystem.get_world_carrying_capacity(world)
	var has_sentient := false
	var fauna_pop := 0
	for s in world.species:
		if s == null or s.population <= 0:
			continue
		if s.is_sentient_race:
			has_sentient = true
		else:
			fauna_pop += s.population
	var fauna_cap := int(round(float(world_cap) * 0.35)) if has_sentient else int(round(float(world_cap) * 0.85))
	var allowed := mini(pop_add, maxi(0, fauna_cap - fauna_pop))
	if allowed <= 0:
		return null

	var anchor := _pick_biome_anchor(world, fauna_name, tick_number)
	if target != null:
		target.population = allowed
		target.health = float(preset.get("health", 75.0))
		target.status_note = "Wild"
		if anchor.x >= 0:
			target.spawn_anchors = [anchor]
	else:
		target = SpeciesData.create_fauna(world.allocate_species_id(), world.world_id, fauna_name, allowed)
		target.last_adaptation_score = PopulationSystem.compute_adaptation(target, world)
		if anchor.x >= 0:
			target.spawn_anchors.append(anchor)
		world.species.append(target)

	var verb := "Natural fauna emerged"
	if tier == "Mythical":
		verb = "Mythical beast awakened"
	elif tier == "Experimental":
		verb = "Experimental anomaly escaped"
	world.log_evolution("Yr %d — %s: %s settled %s." % [tick_number, verb, fauna_name, world.world_name])
	return target


static func _apply_fauna_auras(world: WorldData) -> void:
	var has_unicorn := false
	var has_golem := false
	for sp in world.species:
		if sp == null or sp.population <= 0 or sp.is_sentient_race:
			continue
		if sp.archetype == "Unicorn":
			has_unicorn = true
		elif sp.archetype == "Core Golem":
			has_golem = true
	if has_unicorn:
		for sp in world.species:
			if sp != null and sp.population > 0 and sp.is_sentient_race:
				sp.health = minf(100.0, sp.health + 0.45)
	if has_golem:
		var m_cap := ResourceManager.get_world_resource_cap(world, "minerals")
		world.resources["minerals"] = minf(m_cap, float(world.resources.get("minerals", 0.0)) + 0.45)


static func _pick_biome_anchor(world: WorldData, fauna_name: String, tick_number: int) -> Vector2i:
	if world.map_data == null:
		return Vector2i(-1, -1)
	var aquatic := String(SpeciesData.get_fauna_preset(fauna_name).get("preferred_env", "")) == "Ocean"
	var rng := RandomNumberGenerator.new()
	rng.seed = world.surface_seed + fauna_name.hash() + tick_number * 31
	var dims := world.get_map_dims()
	for _i in range(48):
		var rx := rng.randi_range(16, dims.x - 17)
		var ry := rng.randi_range(14, dims.y - 15)
		var t := world.map_data.get_terrain(rx, ry)
		if t == WorldMapData.Terrain.LAVA:
			continue
		if aquatic:
			if t == WorldMapData.Terrain.SHALLOW_WATER or t == WorldMapData.Terrain.SAND:
				return Vector2i(rx, ry)
		else:
			if not WorldMapData.is_water(t) and t != WorldMapData.Terrain.MOUNTAIN:
				return Vector2i(rx, ry)
	return Vector2i(-1, -1)
