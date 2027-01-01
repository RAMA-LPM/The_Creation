extends Node

## Manages world creation, unique IDs, non-overlapping Void placement, and renaming.
## Uses isolated WorldData copies so worlds never share mutable state.

signal world_created(world_data: WorldData)
signal world_renamed(world_id: String, new_name: String)
signal species_changed(world_id: String)
signal links_changed

const MAX_WORLD_NAME_LENGTH := 24
const MIN_PLANET_CLEARANCE := 156.0
const STARTER_WORLD_PATHS: Array[String] = [
	"res://resources/worlds/aurelia.tres",
	"res://resources/worlds/thalassa.tres",
	"res://resources/worlds/solisara.tres",
	"res://resources/worlds/borealis.tres",
]

const NAME_PREFIXES: Array[String] = [
	"Aer", "Cal", "Ely", "Kael", "Lum", "Myr", "Nor", "Ori", "Sel", "Vael", "Zeph", "Thal",
]
const NAME_SUFFIXES: Array[String] = [
	"ia", "on", "ara", "is", "en", "os", "ea", "ora", "eth", "um", "a", "iel",
]

var _worlds: Array[WorldData] = []
var _worlds_by_id: Dictionary = {}
var _next_world_number: int = 1
var _name_rng := RandomNumberGenerator.new()

## Layer 10 interworld portal connections & network chronicle.
var world_links: Array[Dictionary] = []
var network_log: Array[String] = []
const MAX_NETWORK_LOG := 50


func _ready() -> void:
	_name_rng.seed = 90421
	load_starter_worlds()


func load_starter_worlds() -> void:
	_worlds.clear()
	_worlds_by_id.clear()
	world_links.clear()
	network_log.clear()
	_next_world_number = 1

	var starter_seeds := [1041, 2089, 3163, 4217]
	for i in range(STARTER_WORLD_PATHS.size()):
		var path := STARTER_WORLD_PATHS[i]
		if not ResourceLoader.exists(path):
			continue
		var template := load(path) as WorldData
		if template == null:
			continue
		var copy := template.duplicate(true) as WorldData
		copy.resources = template.resources.duplicate(true)
		copy.last_resource_deltas = {"food": 0.0, "water": 0.0, "minerals": 0.0, "biological": 0.0}
		copy.surface_seed = starter_seeds[i] if i < starter_seeds.size() else (1000 + i * 111)
		copy.species = []
		copy.pending_death_sparks = []
		copy.active_disasters = []
		copy.temp_offset_c = 0.0
		copy.water_offset = 0.0
		copy.fertility_offset = 0.0
		copy.evolution_history = []
		copy.civilizations = []
		copy.civ_history = []
		copy.civ_map_dirty = true
		copy._next_civ_number = 1
		copy.map_size_preset = "Classic"
		copy.map_data = null
		_register_world(copy)


func reset_to_empty() -> void:
	_worlds.clear()
	_worlds_by_id.clear()
	world_links.clear()
	network_log.clear()
	_next_world_number = 1


func get_all_worlds() -> Array[WorldData]:
	return _worlds.duplicate()


func get_world(world_id: String) -> WorldData:
	if _worlds_by_id.has(world_id):
		return _worlds_by_id[world_id]
	return null


func get_world_count() -> int:
	return _worlds.size()


func validate_world_name(raw_name: String) -> String:
	return raw_name.strip_edges().left(MAX_WORLD_NAME_LENGTH)


func get_total_creation_cost(env_type: String, starter_races: Array[String] = [], map_size_preset: String = "Classic") -> float:
	var total := EnvironmentPresets.get_creation_cost(env_type) + WorldMapData.get_size_cost(map_size_preset)
	for arch in starter_races:
		total += SpeciesData.get_starter_race_cost(arch)
	return total


func validate_creation_cost(env_type: String, starter_races: Array[String] = [], map_size_preset: String = "Classic") -> bool:
	var cost := get_total_creation_cost(env_type, starter_races, map_size_preset)
	return ResourceManager.can_afford(cost)


func advance_world_ages(years: int = 1) -> void:
	if years <= 0:
		return
	for data in _worlds:
		if data != null:
			data.world_age += years


func generate_random_name() -> String:
	var p := NAME_PREFIXES[_name_rng.randi_range(0, NAME_PREFIXES.size() - 1)]
	var s := NAME_SUFFIXES[_name_rng.randi_range(0, NAME_SUFFIXES.size() - 1)]
	return p + s


func create_world(
	raw_name: String,
	env_type: String,
	custom_seed: int = -1,
	starter_races: Array[String] = [],
	map_size_preset: String = "Classic"
) -> WorldData:
	var clean_name := validate_world_name(raw_name)
	if clean_name.is_empty():
		push_warning("WorldManager: Cannot create world with empty name.")
		return null

	var chosen_env := env_type if EnvironmentPresets.PRESETS.has(env_type) else "Grassland"
	if not EnvironmentPresets.PRESETS.has(env_type):
		push_warning("WorldManager: Unknown environment '%s', falling back to Grassland." % env_type)
	var chosen_size := map_size_preset if WorldMapData.SIZE_PRESETS.has(map_size_preset) else "Classic"
	var unique_races: Array[String] = []
	for arch in starter_races:
		if SpeciesData.ARCHETYPE_PRESETS.has(arch) and not unique_races.has(arch):
			unique_races.append(arch)

	var total_cost := get_total_creation_cost(chosen_env, unique_races, chosen_size)
	if not ResourceManager.can_afford(total_cost):
		push_warning("WorldManager: Insufficient energy to create world.")
		return null

	var world_cost := EnvironmentPresets.get_creation_cost(chosen_env) + WorldMapData.get_size_cost(chosen_size)
	var cost_label := "Created world: %s (%s)" % [clean_name, chosen_env] if chosen_size == "Classic" else "Created world: %s (%s, %s)" % [clean_name, chosen_env, chosen_size]
	if not ResourceManager.spend_energy(world_cost, cost_label):
		push_warning("WorldManager: Failed to spend %.0f energy for world creation." % world_cost)
		return null

	var preset := EnvironmentPresets.get_preset(chosen_env)

	var new_id := _allocate_unique_id()
	var seed_val := custom_seed
	if seed_val < 0:
		seed_val = 10000 + _next_world_number * 1777 + clean_name.hash()
		seed_val = absi(seed_val) % 999999

	var radius_range: Vector2 = preset["radius_range"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var data := WorldData.new()
	data.world_id = new_id
	data.world_name = clean_name
	data.environment_type = chosen_env
	data.description = String(preset["description"])
	data.primary_color = preset["primary_color"]
	data.secondary_color = preset["secondary_color"]
	data.atmosphere_color = preset["atmosphere_color"]
	data.radius = rng.randf_range(radius_range.x, radius_range.y)
	data.has_ring = bool(preset["has_ring"])
	data.ring_color = preset["ring_color"]
	data.seed_offset = rng.randf_range(0.0, 90.0)
	data.surface_seed = seed_val
	data.void_position = _find_open_void_position(data.radius)
	data.orbit_bob_amplitude = rng.randf_range(4.5, 7.5)
	data.orbit_bob_speed = rng.randf_range(0.58, 0.88)
	data.phase_offset = rng.randf_range(0.0, TAU)
	data.development_status = "Dormant"
	data.temperature_label = String(preset["temperature_label"])
	data.water_label = String(preset["water_label"])
	data.fertility_label = String(preset["fertility_label"])
	data.temperature_c = float(preset["temperature_c"])
	data.water_level = float(preset["water_level"])
	data.fertility = float(preset["fertility"])
	data.resources = {
		"food": float(preset["food"]),
		"water": float(preset["water_level"]) * 2.0,
		"minerals": float(preset["minerals"]),
		"biological": float(preset["biological"]),
	}
	data.last_resource_deltas = {"food": 0.0, "water": 0.0, "minerals": 0.0, "biological": 0.0}
	data.world_age = 0
	data.population = 0
	data.is_preview = false
	data.map_size_preset = chosen_size

	_register_world(data)
	# Seed selected mythical/starter races immediately on day 1 (paid by Primordial Energy!)
	for arch in unique_races:
		var race_preset := SpeciesData.get_preset(arch)
		var r_pop := SpeciesData.get_starter_race_pop(arch)
		create_species(data.world_id, arch, arch, race_preset["color"], r_pop)

	world_created.emit(data)
	return data


func rename_world(world_id: String, raw_new_name: String) -> bool:
	if not _worlds_by_id.has(world_id):
		return false
	var clean_name := validate_world_name(raw_new_name)
	if clean_name.is_empty():
		return false
	var data: WorldData = _worlds_by_id[world_id]
	data.world_name = clean_name
	world_renamed.emit(world_id, clean_name)
	return true


func create_species(
	world_id: String,
	raw_name: String,
	archetype: String,
	custom_color: Color,
	initial_pop: int = 10,
	strength_val: float = -1.0,
	intel_val: float = -1.0,
	adapt_val: float = -1.0,
	repro_val: float = -1.0
) -> SpeciesData:
	var world := get_world(world_id)
	if world == null:
		push_warning("WorldManager: Target world not found for species creation.")
		return null
	var clean_name := validate_world_name(raw_name)
	if clean_name.is_empty():
		push_warning("WorldManager: Cannot create species with empty name.")
		return null

	var preview_id := world.allocate_species_id()
	var sp := SpeciesData.create_from_archetype(
		preview_id,
		world.world_id,
		clean_name,
		archetype,
		custom_color,
		initial_pop,
		strength_val,
		intel_val,
		adapt_val,
		repro_val
	)
	if not ResourceManager.can_afford(sp.creation_cost):
		push_warning("WorldManager: Insufficient energy (need %.0f) to create species." % sp.creation_cost)
		return null
	if not ResourceManager.spend_energy(sp.creation_cost, "Created species: %s (%s)" % [clean_name, world.world_name]):
		return null

	sp.last_adaptation_score = PopulationSystem.compute_adaptation(sp, world)
	world.species.append(sp)
	world.recalculate_population()
	if world.population > 0 and (world.development_status == "Dormant" or world.development_status == "Barren" or world.development_status == "Nascent"):
		world.development_status = "Living"
	species_changed.emit(world.world_id)
	return sp


func spawn_species_population(world_id: String, species_id: String, size_idx: int, cell: Vector2i) -> int:
	var world := get_world(world_id)
	if world == null:
		return 0
	var sp := world.get_species(species_id)
	if sp == null:
		return 0
	var idx := clampi(size_idx, 0, PopulationSystem.SPAWN_COUNTS.size() - 1)
	var count: int = PopulationSystem.SPAWN_COUNTS[idx]
	var cost: float = PopulationSystem.get_spawn_energy_cost(sp, idx)
	if not ResourceManager.can_afford(cost):
		return 0

	var world_cap := PopulationSystem.get_world_carrying_capacity(world)
	var hard_ceiling := int(round(float(world_cap) * 1.25))
	var allowed := mini(count, maxi(0, hard_ceiling - world.population))
	if allowed <= 0:
		return 0

	if not ResourceManager.spend_energy(cost, "Spawned +%d %s (%s)" % [allowed, sp.species_name, world.world_name]):
		return 0

	sp.population += allowed
	if sp.health < 55.0:
		sp.health = minf(100.0, sp.health + 8.0)
	if sp.status_note == "Extinct":
		sp.status_note = "Settling"
	if cell.x >= 0 and cell.y >= 0:
		sp.spawn_anchors.append(cell)
		while sp.spawn_anchors.size() > 24:
			sp.spawn_anchors.pop_front()
	world.recalculate_population()
	if world.population > 0:
		world.development_status = "Living"
	species_changed.emit(world.world_id)
	return allowed


func spawn_fauna(world_id: String, fauna_name: String, cell: Vector2i) -> SpeciesData:
	var world := get_world(world_id)
	if world == null or not SpeciesData.FAUNA_PRESETS.has(fauna_name):
		return null
	var cost := float(SpeciesData.FAUNA_PRESETS[fauna_name]["creation_cost"])
	if not ResourceManager.can_afford(cost):
		push_warning("WorldManager: Insufficient energy (need %.0f) to spawn %s." % [cost, fauna_name])
		return null
	var count := int(SpeciesData.FAUNA_PRESETS[fauna_name]["starter_pop"])
	var world_cap := PopulationSystem.get_world_carrying_capacity(world)
	var hard_ceiling := int(round(float(world_cap) * 1.25))
	var allowed := mini(count, maxi(0, hard_ceiling - world.population))
	if allowed <= 0:
		return null
	if not ResourceManager.spend_energy(cost, "Spawned fauna: %s (%s)" % [fauna_name, world.world_name]):
		return null

	# Merge into existing fauna entry of the same species so the list stays tidy
	var existing: SpeciesData = null
	for sp in world.species:
		if sp != null and not sp.is_sentient_race and sp.archetype == fauna_name:
			existing = sp
			break
	if existing != null:
		existing.population += allowed
		if existing.status_note == "Extinct":
			existing.status_note = "Wild"
		if cell.x >= 0 and cell.y >= 0:
			existing.spawn_anchors.append(cell)
			while existing.spawn_anchors.size() > 24:
				existing.spawn_anchors.pop_front()
		world.recalculate_population()
		if world.population > 0:
			world.development_status = "Living"
		species_changed.emit(world.world_id)
		return existing

	var sp_new := SpeciesData.create_fauna(world.allocate_species_id(), world.world_id, fauna_name, allowed)
	sp_new.last_adaptation_score = PopulationSystem.compute_adaptation(sp_new, world)
	if cell.x >= 0 and cell.y >= 0:
		sp_new.spawn_anchors.append(cell)
	world.species.append(sp_new)
	world.recalculate_population()
	if world.population > 0:
		world.development_status = "Living"
	species_changed.emit(world.world_id)
	return sp_new


func edit_species_stats(
	world_id: String,
	species_id: String,
	new_health: float,
	new_lifespan: float,
	new_str: float,
	new_int: float,
	new_adp: float,
	new_repro: float
) -> bool:
	var world := get_world(world_id)
	if world == null:
		return false
	var sp := world.get_species(species_id)
	if sp == null:
		return false
	var cost := SpeciesData.compute_edit_stats_cost(sp, new_health, new_lifespan, new_str, new_int, new_adp, new_repro)
	if cost > 0.0:
		if not ResourceManager.can_afford(cost):
			return false
		if not ResourceManager.spend_energy(cost, "Reshaped traits: %s (%s)" % [sp.species_name, world.world_name]):
			return false
	sp.health = clampf(new_health, 10.0, 100.0)
	sp.lifespan = clampf(new_lifespan, 15.0, 300.0)
	sp.strength = clampf(new_str, 1.0, 100.0)
	sp.intelligence = clampf(new_int, 1.0, 100.0)
	sp.adaptability = clampf(new_adp, 1.0, 100.0)
	sp.reproduction_rate = clampf(new_repro, 0.02, 0.30)
	sp.last_adaptation_score = PopulationSystem.compute_adaptation(sp, world)
	if cost > 0.0:
		world.log_evolution("Yr %d — Creator reshaped %s traits (-%.0f E)" % [SimulationManager.get_total_ticks(), sp.species_name, cost])
	species_changed.emit(world.world_id)
	return true


func trigger_disaster(world_id: String, kind: String, cell: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var res := {"ok": false, "dirty": Rect2i()}
	var world := get_world(world_id)
	if world == null or not EnvironmentSystem.DISASTER_DEFS.has(kind):
		return res
	var cost := EnvironmentSystem.get_cost(kind)
	if not ResourceManager.can_afford(cost):
		return res
	if not ResourceManager.spend_energy(cost, "Cast %s (%s)" % [EnvironmentSystem.get_label(kind), world.world_name]):
		return res
	res = EnvironmentSystem.trigger_disaster(world, kind, SimulationManager.get_total_ticks(), cell)
	if bool(res.get("ok", false)) and has_node("/root/AudioManager"):
		AudioManager.play_disaster()
	species_changed.emit(world.world_id)
	return res


func cast_divine_power(world_id: String, power_id: String, cell: Vector2i = Vector2i(-1, -1)) -> Dictionary:
	var res := {"ok": false, "dirty": Rect2i(), "summary": "", "color": Color("#f5d76e")}
	var world := get_world(world_id)
	if world == null or not DivinePowerSystem.POWER_DEFS.has(power_id):
		return res
	var cost := DivinePowerSystem.get_cast_cost(power_id)
	if not ResourceManager.can_afford(cost):
		return res
	var lv := SimulationManager.get_divine_level(power_id)
	if not ResourceManager.spend_energy(cost, "Divine %s (%s, Lv %d)" % [DivinePowerSystem.get_label(power_id), world.world_name, lv]):
		return res
	res = DivinePowerSystem.apply_power(world, power_id, lv, SimulationManager.get_total_ticks(), cell)
	if bool(res.get("ok", false)) and has_node("/root/AudioManager"):
		AudioManager.play_divine_power()
	SimulationManager.record_divine_action("Yr %d — %s (-%.0f E)" % [SimulationManager.get_total_ticks(), String(res.get("summary", "")), cost])
	species_changed.emit(world.world_id)
	return res


func set_civ_guidance(world_id: String, civ_id: String, mode: String) -> bool:
	var world := get_world(world_id)
	if world == null or not DivinePowerSystem.GUIDANCE_MODES.has(mode):
		return false
	var civ := world.get_civ(civ_id)
	if civ == null or civ.collapsed or civ.guidance == mode:
		return false
	var cost := 0.0 if mode == "Balanced" else DivinePowerSystem.GUIDANCE_CHANGE_COST
	if cost > 0.0:
		if not ResourceManager.can_afford(cost):
			return false
		if not ResourceManager.spend_energy(cost, "Guidance: %s -> %s" % [civ.civ_name, mode]):
			return false
	civ.guidance = mode
	world.log_civ_event("Yr %d — Divine Guidance: %s set to %s" % [SimulationManager.get_total_ticks(), civ.civ_name, mode])
	var cost_suffix := " (Free)" if cost <= 0.0 else " (-%.0f E)" % cost
	SimulationManager.record_divine_action("Yr %d — Guided %s to %s%s" % [SimulationManager.get_total_ticks(), civ.civ_name, mode, cost_suffix])
	return true


func unlock_civ_path(world_id: String, civ_id: String, path_id: String) -> bool:
	var world := get_world(world_id)
	if world == null or not CivPathSystem.BASE_PATH_ORDER.has(path_id):
		return false
	var civ := world.get_civ(civ_id)
	if civ == null or civ.collapsed or civ.is_hybrid or not civ.civ_path.is_empty():
		return false
	var cost := CivPathSystem.PATH_UNLOCK_COST
	if not ResourceManager.can_afford(cost):
		return false
	if not ResourceManager.spend_energy(cost, "Path Awakened: %s -> %s" % [civ.civ_name, path_id]):
		return false
	civ.civ_path = path_id
	var path_col := CivPathSystem.get_path_color(path_id)
	civ.banner_color = civ.banner_color.lerp(path_col, 0.25)
	world.civ_map_dirty = true
	world.log_civ_event("Yr %d — Path Awakened: %s embraced %s (-%.0f E)" % [SimulationManager.get_total_ticks(), civ.civ_name, path_id, cost])
	SimulationManager.record_divine_action("Yr %d — Awakened %s path on %s (-%.0f E)" % [SimulationManager.get_total_ticks(), path_id, civ.civ_name, cost])
	species_changed.emit(world.world_id)
	return true


func fuse_hybrid_civ(world_id: String, civ_a_id: String, civ_b_id: String) -> CivilizationData:
	var world := get_world(world_id)
	if world == null:
		return null
	var civ_a := world.get_civ(civ_a_id)
	var civ_b := world.get_civ(civ_b_id)
	var result_path := CivPathSystem.can_fuse_civs(world, civ_a, civ_b)
	if result_path.is_empty():
		return null
	var cost := CivPathSystem.HYBRID_UNLOCK_COST
	if not ResourceManager.can_afford(cost):
		return null
	if not ResourceManager.spend_energy(cost, "Hybrid Created: %s (%s + %s)" % [result_path, civ_a.civ_path, civ_b.civ_path]):
		return null
	var hybrid := CivPathSystem.create_hybrid_civ(world, civ_a, civ_b, SimulationManager.get_total_ticks())
	if hybrid != null:
		SimulationManager.record_divine_action("Yr %d — Fused %s + %s -> %s (-%.0f E)" % [SimulationManager.get_total_ticks(), civ_a.civ_name, civ_b.civ_name, hybrid.civ_name, cost])
		species_changed.emit(world.world_id)
	return hybrid


func log_network_event(entry: String) -> void:
	network_log.push_front(entry)
	while network_log.size() > MAX_NETWORK_LOG:
		network_log.pop_back()
	links_changed.emit()


func connect_worlds(world_a_id: String, world_b_id: String, mode: String = "Auto") -> Dictionary:
	var wa := get_world(world_a_id)
	var wb := get_world(world_b_id)
	var check := WorldConnectionSystem.check_connect_requirement(wa, wb, world_links)
	if not bool(check.get("ok", false)):
		return check
	var cost := WorldConnectionSystem.CONNECT_COST
	if not ResourceManager.spend_energy(cost, "Portal Link: %s <-> %s" % [wa.world_name, wb.world_name]):
		return {"ok": false, "reason": "Insufficient Primordial Energy."}
	var valid_mode := mode if WorldConnectionSystem.LINK_MODES.has(mode) else "Auto"
	var link := {
		"world_a": wa.world_id,
		"world_b": wb.world_id,
		"mode": valid_mode,
		"created_tick": SimulationManager.get_total_ticks(),
		"last_tick": -1,
		"age_ticks": 0,
		"event_count": 0,
		"last_kind": "Link",
		"last_summary": "Portal opened between %s & %s" % [wa.world_name, wb.world_name],
	}
	world_links.append(link)
	log_network_event("Yr %d — [Link] Opened portal %s <-> %s (%s, -%.0f E)" % [
		SimulationManager.get_total_ticks(),
		wa.world_name,
		wb.world_name,
		valid_mode,
		cost,
	])
	SimulationManager.record_divine_action("Yr %d — Linked %s <-> %s (-%.0f E)" % [SimulationManager.get_total_ticks(), wa.world_name, wb.world_name, cost])
	if has_node("/root/AudioManager"):
		AudioManager.play_milestone()
	links_changed.emit()
	return {"ok": true, "link": link}


func disconnect_worlds(world_a_id: String, world_b_id: String) -> bool:
	var idx := WorldConnectionSystem.find_link_index(world_links, world_a_id, world_b_id)
	if idx < 0:
		return false
	var wa := get_world(world_a_id)
	var wb := get_world(world_b_id)
	world_links.remove_at(idx)
	if wa != null and wb != null:
		log_network_event("Yr %d — [Link] Severed portal %s <-> %s" % [SimulationManager.get_total_ticks(), wa.world_name, wb.world_name])
	links_changed.emit()
	return true


func set_link_mode(world_a_id: String, world_b_id: String, mode: String) -> bool:
	if not WorldConnectionSystem.LINK_MODES.has(mode):
		return false
	var idx := WorldConnectionSystem.find_link_index(world_links, world_a_id, world_b_id)
	if idx < 0:
		return false
	world_links[idx]["mode"] = mode
	links_changed.emit()
	return true


func _allocate_unique_id() -> String:
	var candidate := "world_%04d" % _next_world_number
	while _worlds_by_id.has(candidate):
		_next_world_number += 1
		candidate = "world_%04d" % _next_world_number
	_next_world_number += 1
	return candidate


func _register_world(data: WorldData) -> void:
	if data.world_id.is_empty():
		data.world_id = _allocate_unique_id()
	if _worlds_by_id.has(data.world_id):
		return
	_worlds.append(data)
	_worlds_by_id[data.world_id] = data


func _find_open_void_position(new_radius: float) -> Vector2:
	# Prefer comfortable inner framing inside 1280x720 before expanding outward
	var preferred_slots: Array[Vector2] = [
		Vector2(0.0, -182.0),
		Vector2(475.0, 28.0),
		Vector2(0.0, 178.0),
		Vector2(490.0, -175.0),
		Vector2(500.0, 185.0),
		Vector2(-150.0, 200.0),
	]
	var min_dist := maxf(MIN_PLANET_CLEARANCE, new_radius * 2.8)
	for candidate in preferred_slots:
		var clear := true
		for existing in _worlds:
			if candidate.distance_to(existing.void_position) < min_dist:
				clear = false
				break
		if clear:
			return candidate

	var ring_radii: Array[float] = [440.0, 600.0, 760.0, 920.0]
	for rr in ring_radii:
		var slots := int(max(8, round(TAU * rr / 230.0)))
		for s in range(slots):
			var angle := (TAU * float(s) / float(slots)) - PI * 0.5
			var candidate := Vector2(cos(angle) * rr, sin(angle) * rr * 0.56)
			var clear := true
			for existing in _worlds:
				if candidate.distance_to(existing.void_position) < min_dist:
					clear = false
					break
			if clear:
				return candidate
	var fallback_angle := float(_worlds.size()) * 2.39996
	return Vector2(cos(fallback_angle) * 560.0, sin(fallback_angle) * 320.0)
