extends RefCounted
class_name WorldConnectionSystem

## Layer 10 — Interworld Portal Connections & Interactions.
## Connects two distinct worlds once Energy (80 E) and Era 3+ civilization requirements are met.
## Runs all 6 bounded interactions autonomously each tick:
##   Trade, Knowledge Exchange, Technology Exchange, Migration, Cultural Exchange, Conflict.

const CONNECT_COST := 80.0
const MIN_ERA_REQUIRED := 3
const MAX_LINKS_PER_WORLD := 4
const MAX_TRADE_TRANSFER := 12.0
const MAX_KNOWLEDGE_TRANSFER := 6.0
const MAX_TECH_TRANSFER := 5.0
const MAX_MIGRANTS_PER_TICK := 3

const LINK_MODES: Array[String] = [
	"Auto",
	"Trade",
	"Knowledge",
	"Migration",
	"Conflict",
]

const INTERACTION_COLORS: Dictionary = {
	"Trade": Color("#f5d76e"),
	"Knowledge": Color("#54c8ff"),
	"Technology": Color("#64a4ff"),
	"Migration": Color("#6ee89e"),
	"Culture": Color("#c48cff"),
	"Conflict": Color("#ff5c54"),
	"Link": Color("#9ec4f5"),
}


static func get_world_highest_era(world: WorldData) -> int:
	var best := 0
	if world == null:
		return 0
	for c in world.civilizations:
		if c != null and not c.collapsed:
			best = maxi(best, c.era)
	return best


static func get_active_civ_count(world: WorldData) -> int:
	var count := 0
	if world == null:
		return 0
	for c in world.civilizations:
		if c != null and not c.collapsed:
			count += 1
	return count


static func get_primary_civ(world: WorldData) -> CivilizationData:
	var best: CivilizationData = null
	if world == null:
		return null
	for c in world.civilizations:
		if c == null or c.collapsed:
			continue
		if best == null or c.era > best.era or (c.era == best.era and c.technology > best.technology):
			best = c
	return best


static func get_link_count_for_world(links: Array[Dictionary], world_id: String) -> int:
	var cnt := 0
	for lk in links:
		if String(lk.get("world_a", "")) == world_id or String(lk.get("world_b", "")) == world_id:
			cnt += 1
	return cnt


static func find_link_index(links: Array[Dictionary], world_a_id: String, world_b_id: String) -> int:
	for i in range(links.size()):
		var a := String(links[i].get("world_a", ""))
		var b := String(links[i].get("world_b", ""))
		if (a == world_a_id and b == world_b_id) or (a == world_b_id and b == world_a_id):
			return i
	return -1


static func check_connect_requirement(
	world_a: WorldData,
	world_b: WorldData,
	links: Array[Dictionary]
) -> Dictionary:
	if world_a == null or world_b == null:
		return {"ok": false, "reason": "Select two worlds."}
	if world_a.world_id == world_b.world_id:
		return {"ok": false, "reason": "Cannot link a world to itself."}
	if find_link_index(links, world_a.world_id, world_b.world_id) >= 0:
		return {"ok": false, "reason": "Worlds are already connected."}
	if get_link_count_for_world(links, world_a.world_id) >= MAX_LINKS_PER_WORLD:
		return {"ok": false, "reason": "%s reached max %d links." % [world_a.world_name, MAX_LINKS_PER_WORLD]}
	if get_link_count_for_world(links, world_b.world_id) >= MAX_LINKS_PER_WORLD:
		return {"ok": false, "reason": "%s reached max %d links." % [world_b.world_name, MAX_LINKS_PER_WORLD]}
	var best_era := maxi(get_world_highest_era(world_a), get_world_highest_era(world_b))
	if best_era < MIN_ERA_REQUIRED:
		return {"ok": false, "reason": "Requires an active Era %d+ civilization on either world." % MIN_ERA_REQUIRED}
	if not ResourceManager.can_afford(CONNECT_COST):
		return {"ok": false, "reason": "Need %.0f Primordial Energy." % CONNECT_COST}
	return {"ok": true, "reason": "Ready to open portal (%.0f E)." % CONNECT_COST}


static func get_interaction_color(kind: String) -> Color:
	return INTERACTION_COLORS.get(kind, Color("#9ec4f5"))


static func process_all_links(links: Array[Dictionary], tick_number: int) -> float:
	var energy_yield := 0.0
	for lk in links:
		if int(lk.get("last_tick", -1)) >= tick_number and tick_number > 0:
			continue
		var wa := WorldManager.get_world(String(lk.get("world_a", "")))
		var wb := WorldManager.get_world(String(lk.get("world_b", "")))
		if wa == null or wb == null:
			continue
		lk["last_tick"] = tick_number
		lk["age_ticks"] = int(lk.get("age_ticks", 0)) + 1

		var mode := String(lk.get("mode", "Auto"))
		var kind := _choose_interaction(mode, wa, wb, tick_number, lk)
		var summary := ""
		match kind:
			"Trade":
				summary = _do_trade(wa, wb, tick_number)
			"Knowledge":
				summary = _do_knowledge_exchange(wa, wb, tick_number)
			"Technology":
				summary = _do_tech_exchange(wa, wb, tick_number)
			"Migration":
				summary = _do_migration(wa, wb, tick_number)
			"Culture":
				summary = _do_cultural_exchange(wa, wb, tick_number)
			"Conflict":
				summary = _do_conflict(wa, wb, tick_number)
				if not summary.is_empty():
					energy_yield += 1.0
		if summary.is_empty():
			# Fallback lightweight trade keeps links meaningful
			kind = "Trade"
			summary = _do_trade(wa, wb, tick_number)
			if summary.is_empty():
				kind = "Culture"
				summary = _do_cultural_exchange(wa, wb, tick_number)

		if not summary.is_empty():
			lk["last_kind"] = kind
			lk["last_summary"] = summary
			lk["event_count"] = int(lk.get("event_count", 0)) + 1
			WorldManager.log_network_event("Yr %d — [%s] %s" % [tick_number, kind, summary])

	return minf(5.0, energy_yield)


static func _choose_interaction(mode: String, wa: WorldData, wb: WorldData, tick_number: int, lk: Dictionary) -> String:
	if mode == "Trade":
		return "Trade"
	if mode == "Knowledge":
		return "Technology" if tick_number % 2 == 0 else "Knowledge"
	if mode == "Migration":
		return "Migration"
	if mode == "Conflict":
		return "Conflict"

	# Auto mode cycles dynamically based on world state & tension
	var ca := get_primary_civ(wa)
	var cb := get_primary_civ(wb)
	var agg_a := ca != null and (ca.archetype in ["Orc", "Demon"] or ca.civ_path in ["Martial Arts", "Cyber Martial Arts"] or ca.stability < 55.0)
	var agg_b := cb != null and (cb.archetype in ["Orc", "Demon"] or cb.civ_path in ["Martial Arts", "Cyber Martial Arts"] or cb.stability < 55.0)
	var cycle := (int(lk.get("age_ticks", 1)) + wa.world_id.hash()) % 6
	if (agg_a or agg_b) and cycle == 5:
		return "Conflict"
	match cycle:
		0: return "Trade"
		1: return "Knowledge"
		2: return "Technology"
		3: return "Migration"
		4: return "Culture"
		_: return "Trade"


static func _do_trade(wa: WorldData, wb: WorldData, _tick_number: int) -> String:
	var best_key := ""
	var best_diff := 0.0
	var donor: WorldData = null
	var recv: WorldData = null

	for key in ResourceManager.RESOURCE_KEYS:
		var va := float(wa.resources.get(key, 0.0))
		var vb := float(wb.resources.get(key, 0.0))
		var diff := absf(va - vb)
		if diff > best_diff:
			best_diff = diff
			best_key = key
			if va > vb:
				donor = wa
				recv = wb
			else:
				donor = wb
				recv = wa

	if best_key.is_empty() or best_diff < 4.0 or donor == null or recv == null:
		return ""

	var r_cap := ResourceManager.get_world_resource_cap(recv, best_key)
	var room := maxf(0.0, r_cap - float(recv.resources.get(best_key, 0.0)))
	var amount := minf(minf(MAX_TRADE_TRANSFER, best_diff * 0.25), room)
	if amount < 1.0:
		return ""
	amount = roundf(amount * 10.0) / 10.0
	donor.resources[best_key] = roundf(maxf(0.0, float(donor.resources[best_key]) - amount) * 10.0) / 10.0
	recv.resources[best_key] = roundf(minf(r_cap, float(recv.resources[best_key]) + amount) * 10.0) / 10.0
	return "%s traded %.1f %s -> %s" % [donor.world_name, amount, best_key, recv.world_name]


static func _do_knowledge_exchange(wa: WorldData, wb: WorldData, _tick_number: int) -> String:
	var ca := get_primary_civ(wa)
	var cb := get_primary_civ(wb)
	if ca == null or cb == null:
		return ""
	var donor := ca if ca.knowledge >= cb.knowledge else cb
	var recv := cb if ca.knowledge >= cb.knowledge else ca
	var gap := donor.knowledge - recv.knowledge
	var gain := clampf(gap * 0.15, 1.5, MAX_KNOWLEDGE_TRANSFER)
	gain = roundf(gain * 10.0) / 10.0
	recv.knowledge += gain
	donor.knowledge += roundf(gain * 0.25 * 10.0) / 10.0
	return "%s shared +%.1f knowledge with %s" % [wa.world_name if donor == ca else wb.world_name, gain, wb.world_name if recv == cb else wa.world_name]


static func _do_tech_exchange(wa: WorldData, wb: WorldData, tick_number: int) -> String:
	var ca := get_primary_civ(wa)
	var cb := get_primary_civ(wb)
	if ca == null or cb == null:
		return ""
	var donor := ca if ca.technology >= cb.technology else cb
	var recv := cb if ca.technology >= cb.technology else ca
	var recv_world := wb if recv == cb else wa
	var gap := maxf(0.0, donor.technology - recv.technology)
	var gain := clampf(gap * 0.18 + 1.0, 1.5, MAX_TECH_TRANSFER)
	gain = roundf(gain * 10.0) / 10.0
	recv.technology += gain
	recv_world.log_civ_event("Yr %d — Portal Tech Exchange: %s gained +%.1f Tech" % [tick_number, recv.civ_name, gain])
	return "%s sent +%.1f tech -> %s" % [wa.world_name if donor == ca else wb.world_name, gain, recv_world.world_name]


static func _do_migration(wa: WorldData, wb: WorldData, tick_number: int) -> String:
	if wa.species.is_empty() and wb.species.is_empty():
		return ""
	var cap_a := maxf(1.0, float(PopulationSystem.get_world_carrying_capacity(wa)))
	var cap_b := maxf(1.0, float(PopulationSystem.get_world_carrying_capacity(wb)))
	var ratio_a := float(wa.population) / cap_a
	var ratio_b := float(wb.population) / cap_b
	var src := wa if ratio_a >= ratio_b else wb
	var dst := wb if ratio_a >= ratio_b else wa
	var dst_cap := PopulationSystem.get_world_carrying_capacity(dst)
	var dst_room := maxi(0, dst_cap - dst.population)
	if src.population < 8 or dst_room <= 0:
		return ""

	var migrant_sp: SpeciesData = null
	for sp in src.species:
		if sp != null and sp.is_sentient_race and sp.population >= 6:
			if migrant_sp == null or sp.population > migrant_sp.population:
				migrant_sp = sp
	if migrant_sp == null:
		return ""

	var moved := mini(MAX_MIGRANTS_PER_TICK, mini(dst_room, migrant_sp.population - 3))
	if moved <= 0:
		return ""
	migrant_sp.population -= moved
	src.recalculate_population()

	var target_sp: SpeciesData = null
	for sp2 in dst.species:
		if sp2 != null and sp2.archetype == migrant_sp.archetype:
			target_sp = sp2
			break
	if target_sp == null:
		target_sp = SpeciesData.new()
		target_sp.species_id = "%s_mig_%d_%d" % [dst.world_id, dst.species.size() + 1, tick_number]
		target_sp.species_name = migrant_sp.species_name
		target_sp.archetype = migrant_sp.archetype
		target_sp.color = migrant_sp.color
		target_sp.is_sentient_race = true
		target_sp.population = moved
		target_sp.health = migrant_sp.health
		target_sp.lifespan = migrant_sp.lifespan
		target_sp.intelligence = migrant_sp.intelligence
		target_sp.strength = migrant_sp.strength
		target_sp.adaptability = migrant_sp.adaptability
		target_sp.reproduction_rate = migrant_sp.reproduction_rate
		target_sp.preferred_env = migrant_sp.preferred_env
		dst.species.append(target_sp)
		dst.log_evolution("Yr %d — %s migrants arrived from %s (%d pop)" % [tick_number, target_sp.species_name, src.world_name, moved])
	else:
		target_sp.population += moved
	dst.recalculate_population()
	return "%d %s migrated %s -> %s" % [moved, migrant_sp.species_name, src.world_name, dst.world_name]


static func _do_cultural_exchange(wa: WorldData, wb: WorldData, _tick_number: int) -> String:
	var ca := get_primary_civ(wa)
	var cb := get_primary_civ(wb)
	if ca == null and cb == null:
		return ""
	if ca != null:
		ca.culture += 2.5
		ca.stability = minf(100.0, ca.stability + 1.0)
	if cb != null:
		cb.culture += 2.5
		cb.stability = minf(100.0, cb.stability + 1.0)
	return "Cultural festival between %s & %s (+2.5 Culture)" % [wa.world_name, wb.world_name]


static func _do_conflict(wa: WorldData, wb: WorldData, tick_number: int) -> String:
	var ca := get_primary_civ(wa)
	var cb := get_primary_civ(wb)
	if ca == null or cb == null:
		return ""
	var spa := wa.get_species(ca.species_id)
	var spb := wb.get_species(cb.species_id)
	if spa == null or spb == null or spa.population <= 3 or spb.population <= 3:
		return ""
	var loss_a := mini(1 if ca.military_strength >= cb.military_strength else 2, spa.population - 2)
	var loss_b := mini(1 if cb.military_strength >= ca.military_strength else 2, spb.population - 2)
	spa.population -= loss_a
	spb.population -= loss_b
	spa.total_deaths += loss_a
	spb.total_deaths += loss_b
	wa.recalculate_population()
	wb.recalculate_population()
	ca.stability = maxf(10.0, ca.stability - 2.0)
	cb.stability = maxf(10.0, cb.stability - 2.0)
	wa.log_civ_event("Yr %d — Interworld Conflict vs %s (-%d pop)" % [tick_number, cb.civ_name, loss_a])
	wb.log_civ_event("Yr %d — Interworld Conflict vs %s (-%d pop)" % [tick_number, ca.civ_name, loss_b])
	return "Border clash %s (-%d) vs %s (-%d)" % [wa.world_name, loss_a, wb.world_name, loss_b]
