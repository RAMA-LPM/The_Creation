extends RefCounted
class_name EvolutionSystem

## Accumulates evolutionary pressure from climate, disasters, scarcity, and generations.
## Mutates real species traits, awards bounded Primordial Energy, and records Evolution History (Layer 6).

const MAX_EVOLUTION_LEVEL := 10
const EVO_THRESHOLD := 100.0
const MAX_ENERGY_BONUS := 10.0


static func process_world_tick(world: WorldData, tick_number: int) -> float:
	if world == null:
		return 0.0

	var has_cold := EnvironmentSystem.has_disaster(world, "cold_snap")
	var has_drought := EnvironmentSystem.has_disaster(world, "drought")
	var has_plague := EnvironmentSystem.has_disaster(world, "plague")
	var has_volcano := EnvironmentSystem.has_disaster(world, "volcano")
	var has_curse := EnvironmentSystem.has_disaster(world, "curse")
	var total_bonus := 0.0

	for sp in world.species:
		if sp == null or sp.population <= 0 or not sp.is_sentient_race:
			continue
		if sp.evolution_level >= MAX_EVOLUTION_LEVEL:
			continue
		if tick_number > 0 and sp.last_evo_tick >= tick_number:
			continue
		sp.last_evo_tick = tick_number

		# Pressure builds faster under stress & active disasters, gently during peaceful generations
		var gain := 4.5 + clampf(sp.intelligence / 28.0, 0.5, 4.0)
		var adapt_gap := maxf(0.0, 0.90 - sp.last_adaptation_score)
		gain += adapt_gap * 24.0
		if sp.last_starved > 0:
			gain += 10.0
		if not world.active_disasters.is_empty():
			gain += 11.0 * float(mini(2, world.active_disasters.size()))
		if sp.cursed_ticks > 0:
			gain += 8.0

		sp.evolution_progress += gain
		if sp.evolution_progress >= EVO_THRESHOLD:
			sp.evolution_progress -= EVO_THRESHOLD
			sp.evolution_level += 1
			var mutation_text := _apply_mutation(sp, tick_number, has_cold, has_drought, has_plague, has_volcano, has_curse)
			sp.last_mutation_note = mutation_text
			var bonus := minf(MAX_ENERGY_BONUS, 3.0 + float(sp.evolution_level) * 0.8 + sp.rarity * 1.2)
			bonus = roundf(bonus * 10.0) / 10.0
			sp.total_energy_harvested += bonus
			total_bonus += bonus
			world.log_evolution("Yr %d — %s evolved to Evo %d: %s (+%.1f E)" % [
				tick_number,
				sp.species_name,
				sp.evolution_level,
				mutation_text,
				bonus,
			])

	return total_bonus


static func resolve_pending_evolutions(world: WorldData, tick_number: int) -> float:
	if world == null:
		return 0.0

	var has_cold := EnvironmentSystem.has_disaster(world, "cold_snap")
	var has_drought := EnvironmentSystem.has_disaster(world, "drought")
	var has_plague := EnvironmentSystem.has_disaster(world, "plague")
	var has_volcano := EnvironmentSystem.has_disaster(world, "volcano")
	var has_curse := EnvironmentSystem.has_disaster(world, "curse")
	var total_bonus := 0.0

	for sp in world.species:
		if sp == null or sp.population <= 0 or not sp.is_sentient_race:
			continue
		while sp.evolution_level < MAX_EVOLUTION_LEVEL and sp.evolution_progress >= EVO_THRESHOLD:
			sp.evolution_progress -= EVO_THRESHOLD
			sp.evolution_level += 1
			var mutation_text := _apply_mutation(sp, tick_number, has_cold, has_drought, has_plague, has_volcano, has_curse)
			sp.last_mutation_note = mutation_text
			var bonus := minf(MAX_ENERGY_BONUS, 3.0 + float(sp.evolution_level) * 0.8 + sp.rarity * 1.2)
			bonus = roundf(bonus * 10.0) / 10.0
			sp.total_energy_harvested += bonus
			total_bonus += bonus
			world.log_evolution("Yr %d — %s evolved to Evo %d: %s (+%.1f E)" % [
				tick_number,
				sp.species_name,
				sp.evolution_level,
				mutation_text,
				bonus,
			])

	return total_bonus


static func _apply_mutation(
	sp: SpeciesData,
	tick_number: int,
	has_cold: bool,
	has_drought: bool,
	has_plague: bool,
	has_volcano: bool,
	has_curse: bool
) -> String:
	if has_cold or has_volcano or sp.last_adaptation_score < 0.72:
		sp.adaptability = minf(100.0, sp.adaptability + 8.0)
		var tag := "Cold Snap" if has_cold else ("Volcanic Ash" if has_volcano else "harsh climate")
		return "adapted to %s (+8 Adaptability)" % tag
	if has_drought or sp.last_starved > 0:
		sp.food_efficiency = minf(0.45, sp.food_efficiency + 0.08)
		sp.adaptability = minf(100.0, sp.adaptability + 4.0)
		return "improved food efficiency (-8% need, +4 Adaptability)"
	if has_plague or has_curse:
		sp.health = minf(100.0, sp.health + 12.0)
		sp.lifespan = minf(300.0, sp.lifespan + 8.0)
		return "built stronger immunity (+12 Health, +8 yr Lifespan)"

	# Peaceful generational mutation rotates cleanly across core traits
	var roll := (tick_number + sp.evolution_level + sp.species_name.length()) % 3
	if roll == 0:
		sp.intelligence = minf(100.0, sp.intelligence + 6.0)
		return "higher intelligence (+6 Int)"
	elif roll == 1:
		sp.strength = minf(100.0, sp.strength + 5.0)
		return "stronger physique (+5 Str)"
	else:
		sp.lifespan = minf(300.0, sp.lifespan + 10.0)
		return "greater longevity (+10 yr Lifespan)"
