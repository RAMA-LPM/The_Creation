extends Node

## Manages world creation, unique IDs, non-overlapping Void placement, and renaming.
## Uses isolated WorldData copies so worlds never share mutable state.

signal world_created(world_data: WorldData)
signal world_renamed(world_id: String, new_name: String)
signal species_changed(world_id: String)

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


func _ready() -> void:
	_name_rng.seed = 90421
	load_starter_worlds()


func load_starter_worlds() -> void:
	_worlds.clear()
	_worlds_by_id.clear()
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
		copy.map_data = null
		_register_world(copy)


func reset_to_empty() -> void:
	_worlds.clear()
	_worlds_by_id.clear()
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


func get_total_creation_cost(env_type: String, starter_races: Array[String] = []) -> float:
	var total := EnvironmentPresets.get_creation_cost(env_type)
	for arch in starter_races:
		total += SpeciesData.get_starter_race_cost(arch)
	return total


func validate_creation_cost(env_type: String, starter_races: Array[String] = []) -> bool:
	var cost := get_total_creation_cost(env_type, starter_races)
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


func create_world(raw_name: String, env_type: String, custom_seed: int = -1, starter_races: Array[String] = []) -> WorldData:
	var clean_name := validate_world_name(raw_name)
	if clean_name.is_empty():
		push_warning("WorldManager: Cannot create world with empty name.")
		return null

	var chosen_env := env_type if EnvironmentPresets.PRESETS.has(env_type) else "Grassland"
	var unique_races: Array[String] = []
	for arch in starter_races:
		if SpeciesData.ARCHETYPE_PRESETS.has(arch) and not unique_races.has(arch):
			unique_races.append(arch)

	var total_cost := get_total_creation_cost(chosen_env, unique_races)
	if not ResourceManager.can_afford(total_cost):
		push_warning("WorldManager: Insufficient energy to create world.")
		return null

	var world_cost := EnvironmentPresets.get_creation_cost(chosen_env)
	if not ResourceManager.spend_energy(world_cost, "Created world: %s (%s)" % [clean_name, chosen_env]):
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
	var ring_radii: Array[float] = [330.0, 480.0, 640.0, 800.0, 960.0]
	var min_dist := maxf(MIN_PLANET_CLEARANCE, new_radius * 2.8)
	for rr in ring_radii:
		var slots := int(max(6, round(TAU * rr / 230.0)))
		for s in range(slots):
			var angle := (TAU * float(s) / float(slots)) + 0.35
			var candidate := Vector2(cos(angle) * rr, sin(angle) * rr * 0.72)
			var clear := true
			for existing in _worlds:
				if candidate.distance_to(existing.void_position) < min_dist:
					clear = false
					break
			if clear:
				return candidate
	# Fallback spiral slot guaranteed outside inner core
	var fallback_angle := float(_worlds.size()) * 2.39996
	return Vector2(cos(fallback_angle) * 560.0, sin(fallback_angle) * 420.0)
