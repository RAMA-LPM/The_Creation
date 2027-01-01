extends RefCounted
class_name CivilizationSystem

## Autonomous 7-era civilization formation, expansion, diplomacy/war, and history system (Layer 7).
## Only sentient races (is_sentient_race == true) can found kingdoms; wild Fauna cannot.

const MIN_POP_TO_FOUND := 12
const MIN_REFOUND_POP := 18
const MIN_INT_TO_FOUND := 18.0
const MIN_ADAPTATION_TO_FOUND := 0.45
const REFOUND_COOLDOWN_TICKS := 40
const MAX_COLLAPSED_ARCHIVE := 6
const MIN_CAPITAL_SPACING := 28.0
const MAX_ENERGY_MILESTONE := 9.0
const MAX_CIV_STAT := 9999.0

const NAME_BY_ARCH: Dictionary = {
	"Human": ["Aurelian Crown", "Valen Republic", "Solis Kingdom"],
	"Elf": ["Sylvan Spire", "Lunari Grove", "Thalassia Court"],
	"Dwarf": ["Ironhold", "Deepforge Clan", "Stonecrest"],
	"Orc": ["Redfang Horde", "Grimtooth Pact", "Kargath Warband"],
	"Demon": ["Obsidian Dominion", "Ashveil Throne", "Pyre Empire"],
	"Dragon": ["Draconic Ascendancy", "Sunwyrm Conclave", "Amber Sovereignty"],
	"Verdan": ["Emerald League", "Greenveil Realm", "Meadowhold"],
	"Sylvan": ["Canopy Concord", "Leafsong Order", "Elderwood"],
	"Emberling": ["Dune Covenant", "Sunforge Sultanate", "Ochre Bastion"],
	"Frostkin": ["Glacier Hold", "Boreal Keep", "Frostspire"],
	"Aquari": ["Coral Dynasty", "Tidecrest League", "Pearl Atoll"],
}


static func process_world_tick(world: WorldData, tick_number: int) -> float:
	if world == null:
		return 0.0
	var energy_bonus := 0.0

	# 1. Check eligible sentient races for founding a new kingdom
	for sp in world.species:
		if sp == null or not sp.is_sentient_race or sp.population < MIN_POP_TO_FOUND:
			continue
		if sp.intelligence < MIN_INT_TO_FOUND:
			continue
		if _has_active_civ_for_species(world, sp.species_id):
			continue
		if sp.health < 40.0:
			continue
		if not _can_refound_for_species(world, sp, tick_number):
			continue
		_found_civilization(world, sp, tick_number)

	# 2. Tick existing active civilizations (stats, 7-era tech advancement, expansion)
	var active_civs: Array[CivilizationData] = []
	for civ in world.civilizations:
		if civ == null or civ.collapsed:
			continue
		if tick_number > 0 and civ.last_processed_tick >= tick_number:
			active_civs.append(civ)
			continue
		civ.last_processed_tick = tick_number

		var sp := world.get_species(civ.species_id)
		var sp_b: SpeciesData = null
		if civ.is_hybrid and civ.parent_civ_ids.size() >= 2:
			var p_b := world.get_civ(civ.parent_civ_ids[1])
			if p_b != null:
				sp_b = world.get_species(p_b.species_id)

		var alive_a := sp != null and sp.population > 0
		var alive_b := sp_b != null and sp_b.population > 0
		if (not civ.is_hybrid and not alive_a) or (civ.is_hybrid and not alive_a and not alive_b):
			civ.collapsed = true
			civ.population = 0
			civ.stability = 0.0
			civ.status = "Collapsed"
			civ.at_war_with.clear()
			world.civ_map_dirty = true
			world.log_civ_event("Yr %d — Civilization Collapsed: %s" % [tick_number, civ.civ_name])
			continue

		var active_sp: SpeciesData = sp if alive_a else sp_b
		if civ.is_hybrid and alive_a and alive_b:
			civ.population = int(round(float(sp.population + sp_b.population) * 0.5))
			civ.intelligence = maxf(sp.intelligence, sp_b.intelligence) + 4.0
		else:
			civ.population = active_sp.population
			civ.intelligence = active_sp.intelligence

		var path_mods := CivPathSystem.get_mods(civ.civ_path)
		var health_regen := float(path_mods["health_regen"])
		if health_regen > 0.0:
			active_sp.health = minf(100.0, active_sp.health + health_regen)
		var evo_bonus := float(path_mods["evo_bonus"])
		if evo_bonus > 0.0 and active_sp.is_sentient_race and active_sp.evolution_level < EvolutionSystem.MAX_EVOLUTION_LEVEL:
			active_sp.evolution_progress += evo_bonus

		var has_disaster := not world.active_disasters.is_empty()
		var mineral_bonus := clampf(float(world.resources.get("minerals", 0.0)) / 140.0, 0.2, 1.5)
		var food_ratio := clampf(float(world.resources.get("food", 0.0)) / 120.0, 0.25, 1.35)
		var pop_scale := clampf(sqrt(float(maxi(1, civ.population))) * 0.42, 0.6, 4.0)

		var stab_delta := (active_sp.health - 65.0) * 0.08 + (food_ratio - 0.6) * 2.5 + float(path_mods["stab_bonus"])
		if civ.guidance == "Agriculture":
			stab_delta += 2.2
		if has_disaster:
			stab_delta -= 4.5
		if active_sp.cursed_ticks > 0:
			stab_delta -= 1.5 if civ.civ_path in ["Magic", "Arcane Cultivation"] else 3.5
		if not civ.at_war_with.is_empty():
			stab_delta -= 2.2
		civ.stability = clampf(civ.stability + stab_delta, 10.0, 100.0)

		var stab_mult := clampf(civ.stability / 80.0, 0.45, 1.25)
		var know_mult := (1.40 if civ.guidance == "Research" else 1.0) * float(path_mods["know_mult"])
		var tech_mult := (1.40 if civ.guidance == "Tech" else 1.0) * float(path_mods["tech_mult"])
		var econ_mult := (1.35 if (civ.guidance == "Agriculture" or civ.guidance == "Exploration") else 1.0) * float(path_mods["econ_mult"])
		var mil_mult := (1.35 if civ.guidance == "Military" else 1.0) * float(path_mods["mil_mult"])
		var cult_mult := float(path_mods["culture_mult"])
		var know_gain := (0.45 + civ.intelligence / 52.0) * pop_scale * stab_mult * know_mult
		var tech_gain := (0.45 + civ.intelligence / 48.0 + float(active_sp.evolution_level - 1) * 0.18) * mineral_bonus * stab_mult * tech_mult
		var cult_gain := (0.38 + active_sp.lifespan / 160.0) * stab_mult * cult_mult
		var econ_gain := (0.42 + food_ratio * 0.65 + mineral_bonus * 0.45) * stab_mult * econ_mult
		# Functional City Districts grant tangible bonuses every tick!
		var d_farm := civ.count_district("farm")
		var d_mine := civ.count_district("mine")
		var d_market := civ.count_district("market")
		var d_barracks := civ.count_district("barracks")
		var d_dock := civ.count_district("dock")
		var d_tower := civ.count_district("watchtower")
		if d_farm > 0:
			var f_cap := ResourceManager.get_world_resource_cap(world, "food")
			world.resources["food"] = minf(f_cap, float(world.resources.get("food", 0.0)) + float(d_farm) * 0.9)
		if d_mine > 0:
			var m_cap := ResourceManager.get_world_resource_cap(world, "minerals")
			world.resources["minerals"] = minf(m_cap, float(world.resources.get("minerals", 0.0)) + float(d_mine) * 0.75)
			tech_gain += float(d_mine) * 0.25
		if d_market > 0:
			econ_gain += float(d_market) * 0.55
		if d_dock > 0:
			econ_gain += float(d_dock) * 0.45
			know_gain += float(d_dock) * 0.30
		if d_tower > 0:
			civ.stability = clampf(civ.stability + float(d_tower) * 0.35, 10.0, 100.0)
		civ.knowledge = _soft_add_stat(civ.knowledge, know_gain)
		civ.technology = _soft_add_stat(civ.technology, tech_gain)
		civ.culture = _soft_add_stat(civ.culture, cult_gain)
		civ.economy = _soft_add_stat(civ.economy, econ_gain)
		civ.military_strength = roundf((float(civ.population) * (0.45 + active_sp.strength / 65.0) + float(civ.era) * 8.0 + float(d_barracks) * 5.0) * mil_mult * 10.0) / 10.0

		# Advance through 7 Eras (Stone -> Tribal -> Bronze -> Medieval -> Industrial -> Quantum -> Cosmic)
		var prev_era := civ.era
		while civ.era < CivilizationData.MAX_ERA and civ.technology >= CivilizationData.ERA_TECH_THRESHOLDS[civ.era + 1]:
			civ.era += 1
			civ.territory_radius = 10 + civ.era * 3
			world.civ_map_dirty = true
			var milestone_e := minf(MAX_ENERGY_MILESTONE + 3.0, 2.5 + float(civ.era) * 1.1 + float(path_mods["energy_bonus"]))
			milestone_e = roundf(milestone_e * 10.0) / 10.0
			energy_bonus += milestone_e
			var pinnacle := civ.get_era_pinnacle_note()
			var era_label := ("%s — %s" % [civ.get_era_name(), pinnacle]) if not pinnacle.is_empty() else civ.get_era_name()
			world.log_civ_event("Yr %d — Tech Discovered: %s entered %s (Era %d) (+%.1f E)" % [
				tick_number,
				civ.civ_name,
				era_label,
				civ.era,
				milestone_e,
			])
		if civ.era > prev_era:
			_try_expand_settlement(world, civ, tick_number)

		# Autonomous settlement expansion based on era, path, economy & map size
		var max_settle := world.get_max_settlements()
		var desired_settlements := mini(max_settle, 1 + int(civ.era / 2) + (1 if civ.economy > 90.0 else 0) + (2 if max_settle >= 9 and civ.era >= 4 else 0))
		var base_thresh := float(path_mods["settlement_thresh"])
		var exp_thresh := minf(base_thresh, 18.0) if civ.guidance == "Exploration" else base_thresh
		if civ.settlements.size() < desired_settlements and civ.economy >= float(civ.settlements.size()) * exp_thresh:
			_try_expand_settlement(world, civ, tick_number)

		# Autonomous Living City District construction (farm, mine, market, barracks, dock, watchtower)
		var max_districts := clampi(world.get_max_settlements() + 2, 6, 16)
		var desired_districts := mini(max_districts, 1 + civ.era + int(civ.settlements.size() / 2))
		if civ.districts.size() < desired_districts and tick_number % 4 == 0 and civ.economy >= 8.0 + float(civ.districts.size()) * 6.0:
			_try_build_district(world, civ, tick_number)

		# Refresh territory gently with population growth (wider empires on Larger/Titanic worlds)
		var max_rad := clampi(int(round(32.0 * clampf(world.get_size_multiplier(), 1.0, 1.45))), 32, 46)
		var target_rad := clampi(10 + civ.era * 3 + int(civ.population / 45), 11, max_rad)
		if target_rad != civ.territory_radius:
			civ.territory_radius = target_rad
			world.civ_map_dirty = true

		# Clear invalid war references
		for w_i in range(civ.at_war_with.size() - 1, -1, -1):
			var enemy := world.get_civ(civ.at_war_with[w_i])
			if enemy == null or enemy.collapsed:
				civ.at_war_with.remove_at(w_i)

		if not civ.at_war_with.is_empty():
			civ.status = "At War"
		elif civ.stability < 40.0:
			civ.status = "Declining"
		else:
			civ.status = "Active"

		active_civs.append(civ)

	# 3. Diplomacy & autonomous conflicts between rival kingdoms
	if active_civs.size() >= 2:
		_process_wars(world, active_civs, tick_number)

	# 4. Update world's macro development status
	var highest_era := 0
	for c in active_civs:
		highest_era = maxi(highest_era, c.era)
	if highest_era >= 7:
		world.development_status = "Cosmic"
	elif highest_era >= 1:
		world.development_status = "Era %d" % highest_era
	else:
		world.development_status = "Living" if world.population > 0 else "Barren"

	# 5. Keep collapsed ruins archive bounded so long sessions & saves never bloat
	_prune_collapsed_archive(world)

	return energy_bonus


static func _can_refound_for_species(world: WorldData, sp: SpeciesData, tick_number: int) -> bool:
	var adapt := PopulationSystem.compute_adaptation(sp, world)
	if adapt < MIN_ADAPTATION_TO_FOUND:
		return false
	var last_collapse_tick := -1
	for c in world.civilizations:
		if c != null and c.collapsed and not c.is_hybrid and c.species_id == sp.species_id:
			last_collapse_tick = maxi(last_collapse_tick, c.last_processed_tick)
	if last_collapse_tick >= 0:
		if tick_number >= last_collapse_tick and (tick_number - last_collapse_tick) < REFOUND_COOLDOWN_TICKS:
			return false
		if sp.population < MIN_REFOUND_POP:
			return false
	return true


static func _prune_collapsed_archive(world: WorldData) -> void:
	var protected_ids := {}
	var collapsed_list: Array[CivilizationData] = []
	for c in world.civilizations:
		if c == null:
			continue
		if not c.collapsed:
			if c.is_hybrid:
				for pid in c.parent_civ_ids:
					protected_ids[pid] = true
		else:
			collapsed_list.append(c)
	if collapsed_list.size() <= MAX_COLLAPSED_ARCHIVE:
		return

	# Oldest collapsed first; keep newest MAX_COLLAPSED_ARCHIVE plus any active-hybrid parents
	var removable: Array[CivilizationData] = []
	for c in collapsed_list:
		if not protected_ids.has(c.civ_id):
			removable.append(c)
	removable.sort_custom(func(a: CivilizationData, b: CivilizationData) -> bool:
		return a.last_processed_tick < b.last_processed_tick
	)
	var excess := collapsed_list.size() - MAX_COLLAPSED_ARCHIVE
	var removed_any := false
	for i in range(mini(excess, removable.size())):
		world.civilizations.erase(removable[i])
		removed_any = true
	if removed_any:
		world.civ_map_dirty = true


static func _soft_add_stat(current: float, gain: float) -> float:
	if current >= MAX_CIV_STAT or gain <= 0.0:
		return minf(MAX_CIV_STAT, current)
	var damp := clampf(1.0 - (current / MAX_CIV_STAT) * 0.88, 0.06, 1.0)
	return minf(MAX_CIV_STAT, current + gain * damp)


static func _found_civilization(world: WorldData, sp: SpeciesData, tick_number: int) -> CivilizationData:
	var capital := _find_capital_cell(world, sp)
	var civ := CivilizationData.new()
	civ.civ_id = world.allocate_civ_id()
	civ.world_id = world.world_id
	civ.species_id = sp.species_id
	civ.species_name = sp.species_name
	civ.archetype = sp.archetype
	civ.banner_color = sp.color
	civ.civ_name = _pick_civ_name(world, sp)
	civ.era = 1
	civ.founded_tick = tick_number
	civ.capital_cell = capital
	civ.settlements = [capital]
	civ.territory_radius = 12
	civ.population = sp.population
	civ.intelligence = sp.intelligence
	civ.knowledge = 5.0
	civ.technology = 2.0
	civ.culture = 5.0
	civ.stability = 80.0
	civ.military_strength = roundf(float(sp.population) * (0.45 + sp.strength / 65.0) * 10.0) / 10.0
	civ.economy = 12.0
	civ.status = "Active"
	civ.last_processed_tick = tick_number

	world.civilizations.append(civ)
	world.civ_map_dirty = true
	world.log_civ_event("Yr %d — Civilization Founded: %s (%s, Stone Age)" % [tick_number, civ.civ_name, sp.species_name])
	return civ


static func _process_wars(world: WorldData, active_civs: Array[CivilizationData], tick_number: int) -> void:
	# Step active wars & end them via peace treaty once timer expires
	var handled_pairs := {}
	for civ in active_civs:
		if civ.at_war_with.is_empty():
			continue
		civ.war_ticks_remaining -= 1
		var enemy_id: String = civ.at_war_with[0]
		var pair_key := (civ.civ_id + "|" + enemy_id) if civ.civ_id < enemy_id else (enemy_id + "|" + civ.civ_id)
		if handled_pairs.has(pair_key):
			continue
		handled_pairs[pair_key] = true

		var enemy := world.get_civ(enemy_id)
		if enemy == null or enemy.collapsed:
			civ.at_war_with.erase(enemy_id)
			continue

		var sp_a := world.get_species(civ.species_id)
		var sp_b := world.get_species(enemy.species_id)
		if sp_a != null and sp_b != null and sp_a.population > 0 and sp_b.population > 0:
			var loss_a_mult := float(CivPathSystem.get_mods(civ.civ_path)["war_loss_mult"])
			var loss_b_mult := float(CivPathSystem.get_mods(enemy.civ_path)["war_loss_mult"])
			var base_a := 1 if civ.military_strength >= enemy.military_strength else 2
			var base_b := 1 if enemy.military_strength >= civ.military_strength else 2
			var loss_a := mini(maxi(0, int(round(float(base_a) * loss_a_mult))), sp_a.population)
			var loss_b := mini(maxi(0, int(round(float(base_b) * loss_b_mult))), sp_b.population)
			sp_a.population = maxi(0, sp_a.population - loss_a)
			sp_b.population = maxi(0, sp_b.population - loss_b)
			sp_a.total_deaths += loss_a
			sp_b.total_deaths += loss_b
			world.recalculate_population()

		if civ.war_ticks_remaining <= 0:
			civ.at_war_with.erase(enemy_id)
			enemy.at_war_with.erase(civ.civ_id)
			civ.status = "Active"
			enemy.status = "Active"
			world.log_civ_event("Yr %d — Peace Treaty: %s & %s" % [tick_number, civ.civ_name, enemy.civ_name])

	# Autonomous rivalry wars between kingdoms (can escalate to total collapse!)
	if tick_number >= 20 and tick_number % 18 == 0:
		for i in range(active_civs.size()):
			var a := active_civs[i]
			if not a.at_war_with.is_empty():
				continue
			for j in range(i + 1, active_civs.size()):
				var b := active_civs[j]
				if not b.at_war_with.is_empty():
					continue
				var aggressive := a.archetype in ["Orc", "Demon"] or b.archetype in ["Orc", "Demon"]
				if aggressive or a.stability < 65.0 or b.stability < 65.0 or tick_number % 36 == 0:
					a.at_war_with.append(b.civ_id)
					b.at_war_with.append(a.civ_id)
					a.war_ticks_remaining = 6
					b.war_ticks_remaining = 6
					a.status = "At War"
					b.status = "At War"
					world.log_civ_event("Yr %d — War Started: %s vs %s" % [tick_number, a.civ_name, b.civ_name])
					return


static func _try_build_district(world: WorldData, civ: CivilizationData, tick_number: int) -> void:
	var map := world.map_data
	if map == null or civ.settlements.is_empty():
		return
	var dims := world.get_map_dims()
	var rng := RandomNumberGenerator.new()
	rng.seed = world.surface_seed + tick_number * 131 + civ.districts.size() * 353 + civ.civ_name.hash()

	# Priority order ensures every city grows varied functional districts
	var order := ["farm", "market", "mine", "barracks", "watchtower", "dock"]
	var chosen_type := ""
	var best_count := 999
	for dt in order:
		var cnt := civ.count_district(dt)
		if dt == "dock" and cnt >= 2:
			continue
		if cnt < best_count:
			best_count = cnt
			chosen_type = dt
	if chosen_type.is_empty():
		return

	var anchor: Vector2i = civ.capital_cell if (civ.districts.size() % 2 == 0 or civ.settlements.size() == 1) else civ.settlements[rng.randi_range(0, civ.settlements.size() - 1)]
	var min_r := 6.0
	var max_r := 15.0 if chosen_type != "watchtower" else 19.0
	for _attempt in range(36):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(min_r, max_r)
		var nx := clampi(int(round(float(anchor.x) + cos(ang) * dist)), 6, dims.x - 7)
		var ny := clampi(int(round(float(anchor.y) + sin(ang) * dist)), 6, dims.y - 7)
		var t := map.get_terrain(nx, ny)
		if WorldMapData.is_water(t) or t == WorldMapData.Terrain.MOUNTAIN or t == WorldMapData.Terrain.LAVA:
			continue
		if chosen_type == "dock" and not _adjacent_to_water(map, nx, ny):
			continue
		var cand := Vector2i(nx, ny)
		if _district_cell_occupied(civ, cand):
			continue
		civ.districts.append({"type": chosen_type, "cell": cand, "built_era": civ.era})
		world.civ_map_dirty = true
		world.log_civ_event("Yr %d — Built %s in %s" % [tick_number, chosen_type.capitalize(), civ.civ_name])
		return


static func _adjacent_to_water(map: WorldMapData, cx: int, cy: int) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if WorldMapData.is_water(map.get_terrain(cx + dx, cy + dy)):
				return true
	return false


static func _district_cell_occupied(civ: CivilizationData, cell: Vector2i) -> bool:
	if cell.distance_to(civ.capital_cell) < 5.5:
		return true
	for s in civ.settlements:
		if cell.distance_to(s) < 4.5:
			return true
	for d in civ.districts:
		var dc: Vector2i = d.get("cell", Vector2i(-99, -99))
		if cell.distance_to(dc) < 4.5:
			return true
	return false


static func _try_expand_settlement(world: WorldData, civ: CivilizationData, tick_number: int) -> void:
	if civ.settlements.size() >= world.get_max_settlements():
		return
	var map := world.map_data
	if map == null:
		return
	var dims := world.get_map_dims()
	var rng := RandomNumberGenerator.new()
	rng.seed = world.surface_seed + tick_number * 73 + civ.settlements.size() * 911
	var max_dist := lerpf(32.0, 58.0, clampf((float(dims.x) - float(WorldMapData.MAP_W)) / 288.0, 0.0, 1.0))

	for _attempt in range(42):
		var angle := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(14.0, max_dist)
		var nx := clampi(int(round(civ.capital_cell.x + cos(angle) * dist)), 10, dims.x - 11)
		var ny := clampi(int(round(civ.capital_cell.y + sin(angle) * dist)), 10, dims.y - 11)
		if not _is_buildable_cell(map, nx, ny, civ.archetype == "Aquari"):
			continue
		var too_close := false
		for s in civ.settlements:
			if s.distance_to(Vector2i(nx, ny)) < 13.0:
				too_close = true
				break
		if too_close:
			continue
		civ.settlements.append(Vector2i(nx, ny))
		world.civ_map_dirty = true
		world.log_civ_event("Yr %d — New Settlement founded by %s" % [tick_number, civ.civ_name])
		return


static func _find_capital_cell(world: WorldData, sp: SpeciesData) -> Vector2i:
	var dims := world.get_map_dims()
	var map := world.map_data
	if map == null:
		var slot := world.civilizations.size()
		return Vector2i(clampi(74 + slot * 42, 30, dims.x - 30), clampi(58 + (slot % 2) * 20, 24, dims.y - 24))
	var aquatic := sp.archetype == "Aquari"
	if not sp.spawn_anchors.is_empty():
		var a := sp.spawn_anchors[0]
		if _is_buildable_cell(map, a.x, a.y, aquatic) and _clear_of_other_capitals(world, a):
			return a

	var rng := RandomNumberGenerator.new()
	rng.seed = world.surface_seed + sp.species_name.hash() + world.civilizations.size() * 577
	for _attempt in range(80):
		var rx := rng.randi_range(24, dims.x - 25)
		var ry := rng.randi_range(20, dims.y - 21)
		if _is_buildable_cell(map, rx, ry, aquatic) and _clear_of_other_capitals(world, Vector2i(rx, ry)):
			return Vector2i(rx, ry)
	return Vector2i(dims.x / 2, dims.y / 2)


static func _clear_of_other_capitals(world: WorldData, cell: Vector2i) -> bool:
	var spacing := MIN_CAPITAL_SPACING * clampf(world.get_size_multiplier(), 1.0, 2.2)
	for c in world.civilizations:
		if c != null and not c.collapsed and c.capital_cell.distance_to(cell) < spacing:
			return false
	return true


static func _is_buildable_cell(map: WorldMapData, x: int, y: int, aquatic: bool) -> bool:
	var t := map.get_terrain(x, y)
	if t == WorldMapData.Terrain.LAVA or t == WorldMapData.Terrain.SNOW:
		return false
	if aquatic:
		return t == WorldMapData.Terrain.SAND or t == WorldMapData.Terrain.PLAINS or t == WorldMapData.Terrain.SHALLOW_WATER
	return not WorldMapData.is_water(t) and t != WorldMapData.Terrain.MOUNTAIN


static func _has_active_civ_for_species(world: WorldData, sp_id: String) -> bool:
	for c in world.civilizations:
		if c != null and not c.collapsed and c.species_id == sp_id:
			return true
	return false


static func _pick_civ_name(world: WorldData, sp: SpeciesData) -> String:
	var pool: Array = NAME_BY_ARCH.get(sp.archetype, ["%s Realm" % sp.species_name])
	# Prefer names unused across ALL worlds first
	for candidate in pool:
		var cand_str := String(candidate)
		var taken_global := false
		for w in WorldManager.get_all_worlds():
			for c in w.civilizations:
				if c != null and c.civ_name == cand_str:
					taken_global = true
					break
			if taken_global:
				break
		if not taken_global:
			return cand_str
	for candidate in pool:
		var taken := false
		for c in world.civilizations:
			if c != null and c.civ_name == String(candidate):
				taken = true
				break
		if not taken:
			return String(candidate)
	return "%s Kingdom %d" % [sp.species_name, world.civilizations.size() + 1]
