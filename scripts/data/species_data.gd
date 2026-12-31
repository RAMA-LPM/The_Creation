extends Resource
class_name SpeciesData

## Data resource for a living species residing in a specific world (Layer 5).
## Tracks biological traits, population telemetry, adaptation score, and
## anti-duplicate death-energy tick guards.

const STARTER_RACE_IDS: Array[String] = ["Human", "Orc", "Elf", "Dwarf", "Demon", "Dragon"]
const FAUNA_IDS: Array[String] = ["Sheep", "Rabbit", "Deer", "Crab", "Wolf", "Bear"]

const FAUNA_PRESETS: Dictionary = {
	"Sheep": {
		"color": Color("#f0efe6"),
		"preferred_env": "Grassland",
		"role": "herbivore",
		"health": 65.0,
		"lifespan": 26.0,
		"intelligence": 5.0,
		"strength": 10.0,
		"adaptability": 58.0,
		"reproduction_rate": 0.18,
		"rarity": 0.8,
		"creation_cost": 8.0,
		"starter_pop": 8,
		"desc": "Gentle flock animal that enriches local food supplies.",
	},
	"Rabbit": {
		"color": Color("#d8c2a8"),
		"preferred_env": "Grassland",
		"role": "herbivore",
		"health": 50.0,
		"lifespan": 18.0,
		"intelligence": 6.0,
		"strength": 6.0,
		"adaptability": 64.0,
		"reproduction_rate": 0.24,
		"rarity": 0.7,
		"creation_cost": 6.0,
		"starter_pop": 10,
		"desc": "Fast-breeding meadow fauna that sustains ecosystem food webs.",
	},
	"Deer": {
		"color": Color("#b87c4b"),
		"preferred_env": "Forest",
		"role": "herbivore",
		"health": 72.0,
		"lifespan": 30.0,
		"intelligence": 8.0,
		"strength": 18.0,
		"adaptability": 62.0,
		"reproduction_rate": 0.15,
		"rarity": 0.9,
		"creation_cost": 10.0,
		"starter_pop": 7,
		"desc": "Swift woodland grazers enriching forest biodiversity.",
	},
	"Crab": {
		"color": Color("#e05e42"),
		"preferred_env": "Ocean",
		"role": "herbivore",
		"health": 60.0,
		"lifespan": 24.0,
		"intelligence": 4.0,
		"strength": 14.0,
		"adaptability": 68.0,
		"reproduction_rate": 0.16,
		"rarity": 0.85,
		"creation_cost": 8.0,
		"starter_pop": 8,
		"desc": "Hardy coastal scavengers along beaches and shallow reefs.",
	},
	"Wolf": {
		"color": Color("#7c8794"),
		"preferred_env": "Forest",
		"role": "predator",
		"health": 78.0,
		"lifespan": 28.0,
		"intelligence": 12.0,
		"strength": 42.0,
		"adaptability": 68.0,
		"reproduction_rate": 0.12,
		"rarity": 1.15,
		"creation_cost": 16.0,
		"starter_pop": 5,
		"desc": "Pack predator applying light hunting pressure & yielding extra Energy.",
	},
	"Bear": {
		"color": Color("#6e472b"),
		"preferred_env": "Mountain",
		"role": "predator",
		"health": 92.0,
		"lifespan": 36.0,
		"intelligence": 10.0,
		"strength": 58.0,
		"adaptability": 74.0,
		"reproduction_rate": 0.09,
		"rarity": 1.3,
		"creation_cost": 20.0,
		"starter_pop": 4,
		"desc": "Apex wild beast prowling highlands and deep forests.",
	},
}

const ARCHETYPE_PRESETS: Dictionary = {
	"Human": {
		"color": Color("#e8c49e"),
		"preferred_env": "Grassland",
		"health": 84.0,
		"lifespan": 60.0,
		"intelligence": 30.0,
		"strength": 30.0,
		"adaptability": 64.0,
		"reproduction_rate": 0.14,
		"rarity": 1.0,
		"creation_cost": 25.0,
		"starter_pop": 12,
		"desc": "Adaptable builders and explorers who thrive across temperate realms.",
	},
	"Orc": {
		"color": Color("#6fa84e"),
		"preferred_env": "Desert",
		"health": 92.0,
		"lifespan": 48.0,
		"intelligence": 18.0,
		"strength": 48.0,
		"adaptability": 66.0,
		"reproduction_rate": 0.16,
		"rarity": 1.15,
		"creation_cost": 35.0,
		"starter_pop": 14,
		"desc": "Fierce, fast-breeding clans forged for rugged frontiers and conflict.",
	},
	"Elf": {
		"color": Color("#80e8c8"),
		"preferred_env": "Forest",
		"health": 80.0,
		"lifespan": 95.0,
		"intelligence": 42.0,
		"strength": 28.0,
		"adaptability": 62.0,
		"reproduction_rate": 0.11,
		"rarity": 1.25,
		"creation_cost": 45.0,
		"starter_pop": 10,
		"desc": "Graceful long-lived scholars attuned to ancient forests and wisdom.",
	},
	"Dwarf": {
		"color": Color("#c9a06b"),
		"preferred_env": "Mountain",
		"health": 98.0,
		"lifespan": 82.0,
		"intelligence": 32.0,
		"strength": 46.0,
		"adaptability": 70.0,
		"reproduction_rate": 0.10,
		"rarity": 1.25,
		"creation_cost": 45.0,
		"starter_pop": 10,
		"desc": "Stout mountain artisans resilient to cold heights and rich in craft.",
	},
	"Demon": {
		"color": Color("#e04848"),
		"preferred_env": "Desert",
		"health": 96.0,
		"lifespan": 90.0,
		"intelligence": 38.0,
		"strength": 68.0,
		"adaptability": 82.0,
		"reproduction_rate": 0.12,
		"rarity": 1.65,
		"creation_cost": 85.0,
		"starter_pop": 8,
		"desc": "Horned infernal sovereigns built for extreme climates and dominion.",
	},
	"Dragon": {
		"color": Color("#f5b82e"),
		"preferred_env": "Mountain",
		"health": 100.0,
		"lifespan": 180.0,
		"intelligence": 65.0,
		"strength": 90.0,
		"adaptability": 90.0,
		"reproduction_rate": 0.06,
		"rarity": 2.2,
		"creation_cost": 140.0,
		"starter_pop": 4,
		"desc": "Apex mythical wyrms of immense power, longevity, and Primordial worth.",
	},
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
		"starter_pop": 10,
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
		"starter_pop": 10,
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
		"starter_pop": 10,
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
		"starter_pop": 10,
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
		"starter_pop": 10,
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
@export var is_sentient_race: bool = true
@export var fauna_role: String = ""  # "", "herbivore", "predator"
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
@export var evolution_progress: float = 0.0
@export var last_evo_tick: int = -1
@export var food_efficiency: float = 0.0
@export var cursed_ticks: int = 0
@export var last_mutation_note: String = ""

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


static func get_fauna_preset(fauna_name: String) -> Dictionary:
	if FAUNA_PRESETS.has(fauna_name):
		return FAUNA_PRESETS[fauna_name]
	return FAUNA_PRESETS["Sheep"]


static func create_fauna(new_id: String, target_world_id: String, fauna_name: String, initial_pop: int = -1) -> SpeciesData:
	var preset := get_fauna_preset(fauna_name)
	var sp := SpeciesData.new()
	sp.species_id = new_id
	sp.world_id = target_world_id
	sp.species_name = fauna_name
	sp.archetype = fauna_name if FAUNA_PRESETS.has(fauna_name) else "Sheep"
	sp.is_sentient_race = false
	sp.fauna_role = String(preset.get("role", "herbivore"))
	sp.color = preset["color"]
	sp.preferred_env = String(preset["preferred_env"])
	sp.population = initial_pop if initial_pop >= 0 else int(preset["starter_pop"])
	sp.health = float(preset["health"])
	sp.lifespan = float(preset["lifespan"])
	sp.intelligence = float(preset["intelligence"])
	sp.strength = float(preset["strength"])
	sp.adaptability = float(preset["adaptability"])
	sp.reproduction_rate = float(preset["reproduction_rate"])
	sp.rarity = float(preset["rarity"])
	sp.creation_cost = float(preset["creation_cost"])
	sp.evolution_level = 1
	sp.status_note = "Wild"
	return sp


static func compute_edit_stats_cost(
	sp: SpeciesData,
	new_health: float,
	new_lifespan: float,
	new_str: float,
	new_int: float,
	new_adp: float,
	new_repro: float
) -> float:
	if sp == null:
		return 0.0
	var cost := 0.0
	cost += maxf(0.0, new_health - sp.health) * 0.4
	cost += maxf(0.0, new_lifespan - sp.lifespan) * 0.25
	cost += maxf(0.0, new_str - sp.strength) * 0.7
	cost += maxf(0.0, new_int - sp.intelligence) * 0.8
	cost += maxf(0.0, new_adp - sp.adaptability) * 0.6
	cost += maxf(0.0, new_repro - sp.reproduction_rate) * 220.0
	return ceilf(cost)


static func get_preset(arch_name: String) -> Dictionary:
	if ARCHETYPE_PRESETS.has(arch_name):
		return ARCHETYPE_PRESETS[arch_name]
	return ARCHETYPE_PRESETS["Human"]


static func get_starter_race_cost(arch_name: String) -> float:
	if not ARCHETYPE_PRESETS.has(arch_name):
		return 0.0
	return float(ARCHETYPE_PRESETS[arch_name]["creation_cost"])


static func get_starter_race_pop(arch_name: String) -> int:
	if not ARCHETYPE_PRESETS.has(arch_name):
		return 10
	return int(ARCHETYPE_PRESETS[arch_name].get("starter_pop", 10))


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
	repro_override: float = -1.0,
	health_override: float = -1.0,
	lifespan_override: float = -1.0
) -> SpeciesData:
	var preset := get_preset(arch_name)
	var sp := SpeciesData.new()
	sp.species_id = new_id
	sp.world_id = target_world_id
	sp.species_name = clean_name
	sp.archetype = arch_name if ARCHETYPE_PRESETS.has(arch_name) else "Human"
	sp.is_sentient_race = true
	sp.color = custom_color
	sp.preferred_env = String(preset["preferred_env"])
	sp.population = maxi(0, initial_pop)
	sp.health = clampf(health_override if health_override >= 0.0 else float(preset["health"]), 20.0, 100.0)
	sp.lifespan = clampf(lifespan_override if lifespan_override >= 0.0 else float(preset["lifespan"]), 15.0, 300.0)
	sp.intelligence = clampf(intelligence_override if intelligence_override >= 0.0 else float(preset["intelligence"]), 1.0, 100.0)
	sp.strength = clampf(strength_override if strength_override >= 0.0 else float(preset["strength"]), 1.0, 100.0)
	sp.adaptability = clampf(adaptability_override if adaptability_override >= 0.0 else float(preset["adaptability"]), 1.0, 100.0)
	sp.reproduction_rate = clampf(repro_override if repro_override >= 0.0 else float(preset["reproduction_rate"]), 0.02, 0.30)

	# Derive rarity & cost transparently from trait budget so strong/rare species cannot be farmed cheaply
	var base_cost := float(preset["creation_cost"])
	var preset_trait_sum := float(preset["strength"]) + float(preset["intelligence"]) + float(preset["adaptability"])
	var trait_sum := sp.strength + sp.intelligence + sp.adaptability
	var extra_rarity := clampf((trait_sum - preset_trait_sum) / 140.0, 0.0, 0.6)
	sp.rarity = roundf((float(preset["rarity"]) + extra_rarity) * 100.0) / 100.0
	sp.creation_cost = roundf(base_cost + maxf(0.0, trait_sum - preset_trait_sum) * 0.45)
	sp.evolution_level = 1
	sp.last_processed_tick = -1
	sp.status_note = "Settling"
	return sp
