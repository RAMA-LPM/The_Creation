extends Resource
class_name SpeciesData

## Data resource for a living species residing in a specific world (Layer 5).
## Tracks biological traits, population telemetry, adaptation score, and
## anti-duplicate death-energy tick guards.

const ARCHETYPE_PRESETS: Dictionary = {
	"Verdan": {
		"color": Color("#7ce868"),
		"preferred_env": "Grassland",
		"health": 85.0,
		"lifespan": 50.0,
		"intelligence": 18.0,
		"strength": 30.0,
		"adaptability": 60.0,
		"reproduction_rate": 0.14,
		"rarity": 1.0,
		"creation_cost": 25.0,
		"desc": "Hardy meadow dwellers that thrive on open plains and balanced climates.",
	},
	"Sylvan": {
		"color": Color("#46c79c"),
		"preferred_env": "Forest",
		"health": 82.0,
		"lifespan": 62.0,
		"intelligence": 24.0,
		"strength": 28.0,
		"adaptability": 58.0,
		"reproduction_rate": 0.13,
		"rarity": 1.15,
		"creation_cost": 30.0,
		"desc": "Agile woodland folk attuned to dense canopies and rich flora.",
	},
	"Emberling": {
		"color": Color("#f58d4e"),
		"preferred_env": "Desert",
		"health": 88.0,
		"lifespan": 48.0,
		"intelligence": 16.0,
		"strength": 48.0,
		"adaptability": 66.0,
		"reproduction_rate": 0.11,
		"rarity": 1.25,
		"creation_cost": 35.0,
		"desc": "Heat-forged nomads resilient against arid dunes and scarcity.",
	},
	"Frostkin": {
		"color": Color("#8ce0fc"),
		"preferred_env": "Frozen Land",
		"health": 94.0,
		"lifespan": 68.0,
		"intelligence": 22.0,
		"strength": 46.0,
		"adaptability": 72.0,
		"reproduction_rate": 0.10,
		"rarity": 1.35,
		"creation_cost": 38.0,
		"desc": "Stout glacial survivors built for polar ridges and biting winds.",
	},
	"Aquari": {
		"color": Color("#5c9ef5"),
		"preferred_env": "Ocean",
		"health": 84.0,
		"lifespan": 58.0,
		"intelligence": 28.0,
		"strength": 34.0,
		"adaptability": 62.0,
		"reproduction_rate": 0.13,
		"rarity": 1.4,
		"creation_cost": 40.0,
		"desc": "Amphibious islanders comfortable along shallow coasts and reefs.",
	},
}

const SWATCH_COLORS: Array[Color] = [
	Color("#7ce868"),
	Color("#46c79c"),
	Color("#f58d4e"),
	Color("#8ce0fc"),
	Color("#5c9ef5"),
	Color("#f2d04e"),
	Color("#ea72a6"),
	Color("#b886f8"),
]

@export var species_id: String = ""
@export var species_name: String = "Unnamed Species"
@export var world_id: String = ""
@export var archetype: String = "Verdan"
@export var color: Color = Color("#7ce868")
@export var preferred_env: String = "Grassland"

@export_group("Core Biological Traits")
@export var population: int = 10
@export var health: float = 85.0
@export var lifespan: float = 50.0
@export var intelligence: float = 18.0
@export var strength: float = 30.0
@export var adaptability: float = 60.0
@export var reproduction_rate: float = 0.14
@export var rarity: float = 1.0
@export var evolution_level: int = 1
@export var creation_cost: float = 25.0

@export_group("Simulation Telemetry")
@export var last_births: int = 0
@export var last_deaths: int = 0
@export var last_starved: int = 0
@export var last_growth_delta: int = 0
@export var total_births: int = 0
@export var total_deaths: int = 0
@export var last_energy_yield: float = 0.0
@export var total_energy_harvested: float = 0.0
@export var last_adaptation_score: float = 0.8
@export var last_processed_tick: int = -1
@export var status_note: String = "Stable"

## Fractional carry-overs so small populations evolve smoothly over ticks.
var birth_accum: float = 0.0
var death_accum: float = 0.0
## Preferred starting map coordinates (logical 224x136 cells) where players dropped life.
var spawn_anchors: Array[Vector2i] = []


static func get_archetype_names() -> Array[String]:
	var names: Array[String] = []
	for key in ARCHETYPE_PRESETS.keys():
		names.append(String(key))
	return names


static func get_preset(arch_name: String) -> Dictionary:
	if ARCHETYPE_PRESETS.has(arch_name):
		return ARCHETYPE_PRESETS[arch_name]
	return ARCHETYPE_PRESETS["Verdan"]


static func create_from_archetype(
	new_id: String,
	target_world_id: String,
	clean_name: String,
	arch_name: String,
	custom_color: Color,
	initial_pop: int = 10,
	strength_override: float = -1.0,
	intelligence_override: float = -1.0,
	adaptability_override: float = -1.0,
	repro_override: float = -1.0
) -> SpeciesData:
	var preset := get_preset(arch_name)
	var sp := SpeciesData.new()
	sp.species_id = new_id
	sp.world_id = target_world_id
	sp.species_name = clean_name
	sp.archetype = arch_name if ARCHETYPE_PRESETS.has(arch_name) else "Verdan"
	sp.color = custom_color
	sp.preferred_env = String(preset["preferred_env"])
	sp.population = maxi(0, initial_pop)
	sp.health = float(preset["health"])
	sp.lifespan = float(preset["lifespan"])
	sp.intelligence = clampf(intelligence_override if intelligence_override >= 0.0 else float(preset["intelligence"]), 1.0, 100.0)
	sp.strength = clampf(strength_override if strength_override >= 0.0 else float(preset["strength"]), 1.0, 100.0)
	sp.adaptability = clampf(adaptability_override if adaptability_override >= 0.0 else float(preset["adaptability"]), 1.0, 100.0)
	sp.reproduction_rate = clampf(repro_override if repro_override >= 0.0 else float(preset["reproduction_rate"]), 0.02, 0.30)

	# Derive rarity & cost transparently from trait budget so strong/rare species cannot be farmed cheaply
	var base_cost := float(preset["creation_cost"])
	var trait_sum := sp.strength + sp.intelligence + sp.adaptability
	var extra_rarity := clampf((trait_sum - 108.0) / 140.0, 0.0, 0.7)
	sp.rarity = roundf((float(preset["rarity"]) + extra_rarity) * 100.0) / 100.0
	sp.creation_cost = roundf(base_cost + maxf(0.0, trait_sum - 110.0) * 0.25)
	sp.evolution_level = 1
	sp.last_processed_tick = -1
	sp.status_note = "Settling"
	return sp
