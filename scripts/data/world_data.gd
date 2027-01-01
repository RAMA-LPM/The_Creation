extends Resource
class_name WorldData

## Data resource representing a world displayed in the Primordial Void and World View.
## Extended in Layer 3 with numeric attributes, resources, and deterministic surface_seed.

@export var world_id: String = ""
@export var world_name: String = "Unnamed World"
@export var environment_type: String = "Grassland"
@export_multiline var description: String = ""

@export_group("Visual Identity")
@export var primary_color: Color = Color(0.22, 0.52, 0.42, 1.0)
@export var secondary_color: Color = Color(0.62, 0.68, 0.36, 1.0)
@export var atmosphere_color: Color = Color(0.45, 0.80, 0.96, 1.0)
@export var radius: float = 54.0
@export var has_ring: bool = false
@export var ring_color: Color = Color(0.75, 0.86, 1.0, 0.48)
@export var seed_offset: float = 0.0
@export var surface_seed: int = 1001

@export_group("Void Placement")
@export var void_position: Vector2 = Vector2.ZERO
@export var orbit_bob_amplitude: float = 6.0
@export var orbit_bob_speed: float = 0.75
@export var phase_offset: float = 0.0

@export_group("Attributes & Status")
@export var development_status: String = "Dormant"
@export var temperature_label: String = "Moderate"
@export var water_label: String = "Medium"
@export var fertility_label: String = "High"
@export var temperature_c: float = 20.0
@export var water_level: float = 55.0
@export var fertility: float = 80.0
@export var resources: Dictionary = {
	"food": 100.0,
	"water": 100.0,
	"minerals": 60.0,
	"biological": 50.0,
}
@export var last_resource_deltas: Dictionary = {
	"food": 0.0,
	"water": 0.0,
	"minerals": 0.0,
	"biological": 0.0,
}
@export var world_age: int = 0
@export var population: int = 0
@export var is_preview: bool = true
@export var map_size_preset: String = "Classic"

## Runtime-only sculpted surface map (WorldBox-style layered pixel grid), lazily created on open.
var map_data: WorldMapData = null
## Living species belonging exclusively to this world (Layer 5).
var species: Array[SpeciesData] = []
## Queued visual spark notifications when creatures die (drained by active WorldView overlay).
var pending_death_sparks: Array[Dictionary] = []
var _next_species_number: int = 1

## Dynamic environment & disaster state (Layer 6).
const MAX_EVOLUTION_HISTORY := 40
var active_disasters: Array[Dictionary] = []
var temp_offset_c: float = 0.0
var water_offset: float = 0.0
var fertility_offset: float = 0.0
var evolution_history: Array[String] = []

## Autonomous 7-era civilizations & chronicle (Layer 7).
const MAX_CIV_HISTORY := 50
var civilizations: Array[CivilizationData] = []
var civ_history: Array[String] = []
var civ_map_dirty: bool = true
var _next_civ_number: int = 1


func allocate_civ_id() -> String:
	var cid := "%s_civ_%02d" % [world_id, _next_civ_number]
	_next_civ_number += 1
	return cid


func get_civ(civ_id: String) -> CivilizationData:
	for c in civilizations:
		if c != null and c.civ_id == civ_id:
			return c
	return null


func log_civ_event(entry: String) -> void:
	civ_history.push_front(entry)
	while civ_history.size() > MAX_CIV_HISTORY:
		civ_history.pop_back()


func get_effective_temperature_c() -> float:
	return temperature_c + temp_offset_c


func get_effective_water_level() -> float:
	return clampf(water_level + water_offset, 5.0, 100.0)


func get_effective_fertility() -> float:
	return clampf(fertility + fertility_offset, 5.0, 100.0)


func log_evolution(entry: String) -> void:
	evolution_history.push_front(entry)
	while evolution_history.size() > MAX_EVOLUTION_HISTORY:
		evolution_history.pop_back()


func allocate_species_id() -> String:
	var cid := "%s_sp_%03d" % [world_id, _next_species_number]
	_next_species_number += 1
	return cid


func get_species(species_id: String) -> SpeciesData:
	for sp in species:
		if sp != null and sp.species_id == species_id:
			return sp
	return null


func recalculate_population() -> int:
	var total := 0
	for sp in species:
		if sp != null and sp.population > 0:
			total += sp.population
	population = total
	return total


func get_map_dims() -> Vector2i:
	if map_data != null and map_data.map_w > 0 and map_data.map_h > 0:
		return Vector2i(map_data.map_w, map_data.map_h)
	return WorldMapData.get_size_dims(map_size_preset)


func get_map_w() -> int:
	return get_map_dims().x


func get_map_h() -> int:
	return get_map_dims().y


func get_art_w() -> int:
	return get_map_w() * WorldMapData.CELL_PX


func get_art_h() -> int:
	return get_map_h() * WorldMapData.CELL_PX


func get_size_multiplier() -> float:
	var preset := WorldMapData.get_size_preset(map_size_preset)
	return float(preset.get("pop_mult", 1.0))


func get_max_settlements() -> int:
	var preset := WorldMapData.get_size_preset(map_size_preset)
	return int(preset.get("max_settlements", CivilizationData.MAX_SETTLEMENTS))


func get_max_visible_agents() -> int:
	var preset := WorldMapData.get_size_preset(map_size_preset)
	return int(preset.get("max_agents", 120))
