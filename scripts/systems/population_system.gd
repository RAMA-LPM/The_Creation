extends RefCounted
class_name PopulationSystem

## Deterministic, bounded population simulation for Layer 5.
## Runs abstractly per world every simulation tick (even when viewing the Void or another world).
## Guards against double-counting death energy via SpeciesData.last_processed_tick.

const MAX_WORLD_POP_CAP := 400
const MIN_WORLD_POP_CAP := 20
const MAX_ENERGY_PER_SPECIES_TICK := 12.0
const FOOD_CONSUMPTION_PER_POP := 0.055
const WATER_CONSUMPTION_PER_POP := 0.040
const MAX_PENDING_SPARKS := 24

const SPAWN_COUNTS: Array[int] = [5, 10, 20]
const SPAWN_BASE_COSTS: Array[float] = [4.5, 8.5, 16.0]


static func get_spawn_energy_cost(sp: SpeciesData, size_idx: int) -> float:
	var idx := clampi(size_idx, 0, SPAWN_BASE_COSTS.size() - 1)
	if sp == null:
		return ceilf(SPAWN_BASE_COSTS[idx])
	# Scale spawn cost by rarity & strength so spawn-and-kill energy farming is never profitable
	var scale := sp.rarity * (0.95 + sp.strength / 250.0)
	return ceilf(SPAWN_BASE_COSTS[idx] * scale)


static func get_world_carrying_capacity(data: WorldData) -> int:
	if data == null:
		return MIN_WORLD_POP_CAP
	var size_mult := data.get_size_multiplier()
	var base_env := (data.get_effective_fertility() * 1.45 + data.get_effective_water_level() * 0.95) * size_mult
	var food_val := float(data.resources.get("food", 0.0))
	var water_val := float(data.resources.get("water", 0.0))
	var res_factor := clampf((food_val + water_val) / 340.0, 0.35, 1.35)
	return clampi(int(round(base_env * res_factor)), MIN_WORLD_POP_CAP, int(round(float(MAX_WORLD_POP_CAP) * size_mult)))


static func compute_adaptation(sp: SpeciesData, data: WorldData) -> float:
	if sp == null or data == null:
		return 0.5
	var env_match := 1.0 if sp.preferred_env == data.environment_type else 0.72
	# Harsh effective temperature or very low water hurts unadapted species more
	var temp_dist := absf(data.get_effective_temperature_c() - _preferred_temp(sp.preferred_env))
	var temp_penalty := clampf(temp_dist / 85.0, 0.0, 0.45)
	var water_need := 0.35 if sp.preferred_env == "Desert" else 0.55
	var water_norm := clampf(data.get_effective_water_level() / 100.0, 0.0, 1.0)
	var water_penalty := maxf(0.0, water_need - water_norm) * 0.45

	var adapt_mitigation := clampf(sp.adaptability / 120.0, 0.0, 0.78)
	var raw_fit := env_match - (temp_penalty + water_penalty) * (1.0 - adapt_mitigation)
	return clampf(raw_fit, 0.25, 1.0)


static func compute_death_energy(sp: SpeciesData, deaths: int) -> float:
	if sp == null or deaths <= 0:
		return 0.0
	var per_death := (
		0.32
		+ (sp.strength / 100.0) * 0.68
		+ float(maxi(0, sp.evolution_level - 1)) * 0.45
	) * sp.rarity
	return minf(MAX_ENERGY_PER_SPECIES_TICK, roundf(per_death * float(deaths) * 10.0) / 10.0)


static func process_world_tick(data: WorldData, tick_number: int) -> Dictionary:
	var summary := {
		"total_births": 0,
		"total_deaths": 0,
		"energy_yield": 0.0,
		"world_pop": 0,
		"death_events": [],
	}
	if data == null:
		return summary

	var world_cap := get_world_carrying_capacity(data)
	var total_living := 0
	for sp in data.species:
		if sp != null and sp.population > 0:
			total_living += sp.population

	var food := float(data.resources.get("food", 0.0))
	var water := float(data.resources.get("water", 0.0))
	var bio := float(data.resources.get("biological", 0.0))
	var food_cap := ResourceManager.get_world_resource_cap(data, "food")
	var bio_cap := ResourceManager.get_world_resource_cap(data, "biological")
	var crowding := float(total_living) / float(maxi(1, world_cap))

	# Ecosystem Fauna effects: herbivores gently enrich food/bio; predators apply mild hunting pressure
	var predator_pop := 0
	var has_sentient := false
	var total_fauna := 0
	var has_plague := EnvironmentSystem.has_disaster(data, "plague")
	for sp_ec in data.species:
		if sp_ec == null or sp_ec.population <= 0:
			continue
		if sp_ec.is_sentient_race:
			has_sentient = true
		else:
			total_fauna += sp_ec.population
		if sp_ec.fauna_role == "herbivore":
			food = minf(food_cap, food + float(sp_ec.population) * 0.09)
			bio = minf(bio_cap, bio + float(sp_ec.population) * 0.05)
		elif sp_ec.fauna_role == "predator":
			predator_pop += sp_ec.population
	var fauna_cap := int(round(float(world_cap) * 0.35)) if has_sentient else world_cap
	var predation_rate := clampf(float(predator_pop) * 0.0022, 0.0, 0.06)

	var new_total_pop := 0
	for sp in data.species:
		if sp == null:
			continue

		# Reset per-tick telemetry cleanly
		sp.last_births = 0
		sp.last_deaths = 0
		sp.last_starved = 0
		sp.last_growth_delta = 0
		sp.last_energy_yield = 0.0

		if sp.population <= 0:
			sp.health = maxf(0.0, sp.health)
			sp.status_note = "Extinct"
			continue

		# Hard idempotency guard: never process deaths/energy twice for the same simulation tick
		if tick_number > 0 and sp.last_processed_tick >= tick_number:
			new_total_pop += sp.population
			continue
		sp.last_processed_tick = tick_number

		var adaptation := compute_adaptation(sp, data)
		sp.last_adaptation_score = adaptation

		# Consume local food & water proportionally (evolved food_efficiency lowers demand)
		var eff_mult := clampf(1.0 - sp.food_efficiency, 0.50, 1.0)
		var food_need := float(sp.population) * FOOD_CONSUMPTION_PER_POP * eff_mult
		var water_need := float(sp.population) * WATER_CONSUMPTION_PER_POP * eff_mult
		if sp.fauna_role == "herbivore":
			food_need *= 0.45
		var food_ratio := 1.0 if food_need <= 0.01 else clampf(food / food_need, 0.0, 1.0)
		var water_ratio := 1.0 if water_need <= 0.01 else clampf(water / water_need, 0.0, 1.0)

		food = maxf(0.0, food - food_need)
		water = maxf(0.0, water - water_need)

		var supply_factor := minf(food_ratio, water_ratio)
		var starving := supply_factor < 0.78

		# Health drifts toward environmental/supply equilibrium (plague & curses drain health)
		var health_delta := (adaptation - 0.52) * 4.5 + (supply_factor - 0.72) * 14.0
		if crowding > 1.0:
			health_delta -= (crowding - 1.0) * 16.0
		if has_plague:
			health_delta -= 6.5
		if sp.cursed_ticks > 0:
			health_delta -= 4.5
		sp.health = clampf(sp.health + health_delta, 5.0, 100.0)

		# Birth calculation (suppressed by scarcity, low health, harsh climate, or crowding)
		var cap_brake := clampf(1.0 - maxf(0.0, crowding - 0.65) * 1.45, 0.05, 1.0)
		var health_factor := clampf(sp.health / 85.0, 0.15, 1.2)
		var birth_raw := float(sp.population) * sp.reproduction_rate * adaptation * supply_factor * health_factor * cap_brake
		sp.birth_accum += birth_raw
		var births := int(floor(sp.birth_accum))
		sp.birth_accum -= float(births)

		# Prevent unbounded explosion above 1.25x carrying capacity (and keep wild fauna bounded when sentient races exist)
		var hard_ceiling := int(round(float(world_cap) * 1.25))
		if new_total_pop + sp.population + births > hard_ceiling:
			births = maxi(0, hard_ceiling - (new_total_pop + sp.population))
		if not sp.is_sentient_race and has_sentient and total_fauna + births > fauna_cap:
			births = maxi(0, fauna_cap - total_fauna)

		# Mortality calculation: natural lifespan + starvation + overpopulation + climate + disaster + predation
		var natural_rate := 1.0 / maxf(14.0, sp.lifespan * (0.75 + sp.health / 220.0))
		var starve_rate := (1.0 - supply_factor) * 0.24 if starving else 0.0
		var crowd_rate := maxf(0.0, crowding - 1.0) * 0.18
		var climate_rate := maxf(0.0, 0.62 - adaptation) * 0.14
		if sp.is_sentient_race and sp.population <= 10 and supply_factor >= 0.6 and not has_plague:
			crowd_rate *= 0.4
			climate_rate *= 0.5
		var plague_rate := 0.08 if has_plague else 0.0
		var prey_rate := predation_rate if sp.fauna_role != "predator" else 0.0
		var curse_rate := 0.03 if sp.cursed_ticks > 0 else 0.0
		var total_rate := natural_rate + starve_rate + crowd_rate + climate_rate + plague_rate + prey_rate + curse_rate
		var death_raw := float(sp.population) * total_rate
		sp.death_accum += death_raw
		var deaths := int(floor(sp.death_accum))
		sp.death_accum -= float(deaths)
		deaths = clampi(deaths, 0, sp.population + births)

		var starved_count := 0
		if starving and deaths > 0:
			starved_count = mini(deaths, int(ceil(float(deaths) * (starve_rate / maxf(0.001, total_rate)))))

		sp.population = maxi(0, sp.population + births - deaths)
		sp.last_births = births
		sp.last_deaths = deaths
		sp.last_starved = starved_count
		sp.last_growth_delta = births - deaths
		sp.total_births += births
		sp.total_deaths += deaths

		# Death -> Primordial Energy yield (strictly capped & processed once per tick)
		var energy_gain := compute_death_energy(sp, deaths)
		if energy_gain > 0.0:
			sp.last_energy_yield = energy_gain
			sp.total_energy_harvested += energy_gain
			summary["death_events"].append({
				"species_id": sp.species_id,
				"species_name": sp.species_name,
				"deaths": deaths,
				"energy": energy_gain,
				"color": sp.color,
			})
			if data.pending_death_sparks.size() < MAX_PENDING_SPARKS:
				data.pending_death_sparks.append({
					"species_id": sp.species_id,
					"energy": energy_gain,
					"color": sp.color,
				})

		# Update clear status label for Species Inspector
		if sp.population <= 0:
			sp.status_note = "Extinct"
		elif sp.cursed_ticks > 0:
			sp.status_note = "Cursed"
		elif has_plague:
			sp.status_note = "Plagued"
		elif crowding > 1.05:
			sp.status_note = "Overpopulated"
		elif starving:
			sp.status_note = "Hungry"
		elif adaptation < 0.55:
			sp.status_note = "Harsh Climate"
		elif not sp.is_sentient_race:
			sp.status_note = "Wild"
		elif births > deaths and sp.health >= 70.0:
			sp.status_note = "Thriving"
		elif births > deaths:
			sp.status_note = "Growing"
		else:
			sp.status_note = "Stable"

		summary["total_births"] = int(summary["total_births"]) + births
		summary["total_deaths"] = int(summary["total_deaths"]) + deaths
		summary["energy_yield"] = float(summary["energy_yield"]) + energy_gain
		new_total_pop += sp.population

	# Persist consumed/enriched resources back into world
	data.resources["food"] = roundf(food * 10.0) / 10.0
	data.resources["water"] = roundf(water * 10.0) / 10.0
	data.resources["biological"] = roundf(bio * 10.0) / 10.0
	data.population = new_total_pop
	summary["world_pop"] = new_total_pop

	if new_total_pop > 0 and (data.development_status == "Dormant" or data.development_status == "Barren" or data.development_status == "Nascent"):
		data.development_status = "Living"
	elif new_total_pop == 0 and not data.species.is_empty():
		data.development_status = "Barren"

	return summary


static func _preferred_temp(env_name: String) -> float:
	match env_name:
		"Desert":
			return 34.0
		"Frozen Land":
			return -12.0
		"Mountain":
			return 8.0
		"Ocean":
			return 18.0
		"Forest":
			return 19.0
		_:
			return 20.0
