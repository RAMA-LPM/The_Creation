extends Resource
class_name SpeciesData

## Data resource for a living species residing in a specific world (Layer 5).
## Tracks biological traits, population telemetry, adaptation score, and
## anti-duplicate death-energy tick guards.

const STARTER_RACE_IDS: Array[String] = ["Human", "Orc", "Elf", "Dwarf", "Demon", "Dragon"]
const FAUNA_TIERS: Array[String] = ["Natural", "Mythical", "Experimental"]
const FAUNA_IDS: Array[String] = [
	# Grassland
	"Sheep", "Rabbit", "Griffin", "Clockwork Hound",
	# Forest
	"Deer", "Wolf", "Unicorn", "Spore Chimera",
	# Desert
	"Camel", "Scorpion", "Phoenix", "Glass Beetle",
	# Mountain
	"Mountain Goat", "Bear", "Roc", "Core Golem",
	# Ocean
	"Crab", "Manta Ray", "Leviathan", "Aether Jelly",
	# Frozen Land
	"Arctic Fox", "Polar Bear", "Frost Wyrm", "Cryo-Simulacrum",
]

const FAUNA_PRESETS: Dictionary = {
	# --- GRASSLAND ---
	"Sheep": {
		"color": Color("#f0efe6"),
		"preferred_env": "Grassland",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "quadruped",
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
		"tier": "Natural",
		"role": "herbivore",
		"shape": "hopper",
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
	"Griffin": {
		"color": Color("#e8b84e"),
		"preferred_env": "Grassland",
		"tier": "Mythical",
		"role": "predator",
		"shape": "winged",
		"health": 92.0,
		"lifespan": 68.0,
		"intelligence": 16.0,
		"strength": 64.0,
		"adaptability": 78.0,
		"reproduction_rate": 0.08,
		"rarity": 1.65,
		"creation_cost": 28.0,
		"starter_pop": 4,
		"desc": "Golden lion-eagle guardian patrolling open plains from above.",
	},
	"Clockwork Hound": {
		"color": Color("#c89852"),
		"preferred_env": "Grassland",
		"tier": "Experimental",
		"role": "predator",
		"shape": "construct",
		"health": 88.0,
		"lifespan": 85.0,
		"intelligence": 14.0,
		"strength": 58.0,
		"adaptability": 86.0,
		"reproduction_rate": 0.07,
		"rarity": 1.85,
		"creation_cost": 34.0,
		"starter_pop": 4,
		"desc": "Escaped brass-gear hunting construct forged in high-era workshops.",
	},
	# --- FOREST ---
	"Deer": {
		"color": Color("#b87c4b"),
		"preferred_env": "Forest",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "antler",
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
	"Wolf": {
		"color": Color("#7c8794"),
		"preferred_env": "Forest",
		"tier": "Natural",
		"role": "predator",
		"shape": "quadruped",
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
	"Unicorn": {
		"color": Color("#eef0ff"),
		"preferred_env": "Forest",
		"tier": "Mythical",
		"role": "herbivore",
		"shape": "horned_mystic",
		"health": 94.0,
		"lifespan": 110.0,
		"intelligence": 22.0,
		"strength": 44.0,
		"adaptability": 80.0,
		"reproduction_rate": 0.07,
		"rarity": 1.75,
		"creation_cost": 30.0,
		"starter_pop": 3,
		"desc": "Radiant woodland stag whose presence gently mends local life.",
	},
	"Spore Chimera": {
		"color": Color("#7ee89c"),
		"preferred_env": "Forest",
		"tier": "Experimental",
		"role": "predator",
		"shape": "mutant",
		"health": 90.0,
		"lifespan": 54.0,
		"intelligence": 12.0,
		"strength": 60.0,
		"adaptability": 88.0,
		"reproduction_rate": 0.10,
		"rarity": 1.9,
		"creation_cost": 36.0,
		"starter_pop": 4,
		"desc": "Bioluminescent moss-beast mutated from plague and bio-labs.",
	},
	# --- DESERT ---
	"Camel": {
		"color": Color("#cfa468"),
		"preferred_env": "Desert",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "camel",
		"health": 78.0,
		"lifespan": 38.0,
		"intelligence": 7.0,
		"strength": 24.0,
		"adaptability": 78.0,
		"reproduction_rate": 0.12,
		"rarity": 0.9,
		"creation_cost": 10.0,
		"starter_pop": 6,
		"desc": "Drought-hardy dune strider built for sun-scorched basins.",
	},
	"Scorpion": {
		"color": Color("#b86e38"),
		"preferred_env": "Desert",
		"tier": "Natural",
		"role": "predator",
		"shape": "crab",
		"health": 68.0,
		"lifespan": 22.0,
		"intelligence": 5.0,
		"strength": 36.0,
		"adaptability": 80.0,
		"reproduction_rate": 0.14,
		"rarity": 1.0,
		"creation_cost": 12.0,
		"starter_pop": 6,
		"desc": "Armored sand stalker thriving in arid canyons.",
	},
	"Phoenix": {
		"color": Color("#ff7e2e"),
		"preferred_env": "Desert",
		"tier": "Mythical",
		"role": "predator",
		"shape": "winged",
		"health": 98.0,
		"lifespan": 130.0,
		"intelligence": 20.0,
		"strength": 70.0,
		"adaptability": 94.0,
		"reproduction_rate": 0.06,
		"rarity": 1.95,
		"creation_cost": 36.0,
		"starter_pop": 3,
		"desc": "Ember-winged solar bird reborn amidst intense heat and ash.",
	},
	"Glass Beetle": {
		"color": Color("#6ef2d8"),
		"preferred_env": "Desert",
		"tier": "Experimental",
		"role": "herbivore",
		"shape": "crystal",
		"health": 86.0,
		"lifespan": 72.0,
		"intelligence": 8.0,
		"strength": 34.0,
		"adaptability": 92.0,
		"reproduction_rate": 0.09,
		"rarity": 1.75,
		"creation_cost": 30.0,
		"starter_pop": 5,
		"desc": "Solar-refracting crystal scarab fused by volcanic and desert radiation.",
	},
	# --- MOUNTAIN ---
	"Mountain Goat": {
		"color": Color("#dcdad2"),
		"preferred_env": "Mountain",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "antler",
		"health": 76.0,
		"lifespan": 32.0,
		"intelligence": 7.0,
		"strength": 24.0,
		"adaptability": 78.0,
		"reproduction_rate": 0.13,
		"rarity": 0.9,
		"creation_cost": 10.0,
		"starter_pop": 6,
		"desc": "Sure-footed alpine grazer clinging to high mineral ridges.",
	},
	"Bear": {
		"color": Color("#6e472b"),
		"preferred_env": "Mountain",
		"tier": "Natural",
		"role": "predator",
		"shape": "bulky",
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
	"Roc": {
		"color": Color("#a4b8d8"),
		"preferred_env": "Mountain",
		"tier": "Mythical",
		"role": "predator",
		"shape": "winged",
		"health": 96.0,
		"lifespan": 90.0,
		"intelligence": 16.0,
		"strength": 72.0,
		"adaptability": 86.0,
		"reproduction_rate": 0.06,
		"rarity": 1.85,
		"creation_cost": 32.0,
		"starter_pop": 3,
		"desc": "Colossal storm-eagle soaring across jagged alpine peaks.",
	},
	"Core Golem": {
		"color": Color("#8ea2b8"),
		"preferred_env": "Mountain",
		"tier": "Experimental",
		"role": "herbivore",
		"shape": "construct",
		"health": 100.0,
		"lifespan": 150.0,
		"intelligence": 12.0,
		"strength": 66.0,
		"adaptability": 94.0,
		"reproduction_rate": 0.05,
		"rarity": 1.95,
		"creation_cost": 38.0,
		"starter_pop": 3,
		"desc": "Living rune-stone construct that slowly unearths extra minerals.",
	},
	# --- OCEAN ---
	"Crab": {
		"color": Color("#e05e42"),
		"preferred_env": "Ocean",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "crab",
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
	"Manta Ray": {
		"color": Color("#4a8ec2"),
		"preferred_env": "Ocean",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "glider",
		"health": 74.0,
		"lifespan": 42.0,
		"intelligence": 10.0,
		"strength": 22.0,
		"adaptability": 76.0,
		"reproduction_rate": 0.11,
		"rarity": 1.0,
		"creation_cost": 12.0,
		"starter_pop": 6,
		"desc": "Graceful pelagic glider sweeping warm shallow seas.",
	},
	"Leviathan": {
		"color": Color("#3868e8"),
		"preferred_env": "Ocean",
		"tier": "Mythical",
		"role": "predator",
		"shape": "serpent",
		"health": 100.0,
		"lifespan": 140.0,
		"intelligence": 18.0,
		"strength": 78.0,
		"adaptability": 88.0,
		"reproduction_rate": 0.05,
		"rarity": 2.0,
		"creation_cost": 38.0,
		"starter_pop": 3,
		"desc": "Deep-tide cobalt serpent ruling oceanic trenches.",
	},
	"Aether Jelly": {
		"color": Color("#a87cff"),
		"preferred_env": "Ocean",
		"tier": "Experimental",
		"role": "herbivore",
		"shape": "jelly",
		"health": 80.0,
		"lifespan": 78.0,
		"intelligence": 10.0,
		"strength": 26.0,
		"adaptability": 90.0,
		"reproduction_rate": 0.10,
		"rarity": 1.8,
		"creation_cost": 32.0,
		"starter_pop": 5,
		"desc": "Translucent plasma medusa born from arcane and quantum runoff.",
	},
	# --- FROZEN LAND ---
	"Arctic Fox": {
		"color": Color("#e8f2f8"),
		"preferred_env": "Frozen Land",
		"tier": "Natural",
		"role": "herbivore",
		"shape": "quadruped",
		"health": 68.0,
		"lifespan": 24.0,
		"intelligence": 9.0,
		"strength": 16.0,
		"adaptability": 82.0,
		"reproduction_rate": 0.15,
		"rarity": 0.9,
		"creation_cost": 10.0,
		"starter_pop": 7,
		"desc": "Nimble snow-coated scavenger adapted to polar winds.",
	},
	"Polar Bear": {
		"color": Color("#d6e4ee"),
		"preferred_env": "Frozen Land",
		"tier": "Natural",
		"role": "predator",
		"shape": "bulky",
		"health": 94.0,
		"lifespan": 38.0,
		"intelligence": 11.0,
		"strength": 62.0,
		"adaptability": 84.0,
		"reproduction_rate": 0.08,
		"rarity": 1.35,
		"creation_cost": 22.0,
		"starter_pop": 4,
		"desc": "Heavy tundra predator dominating frozen archipelagos.",
	},
	"Frost Wyrm": {
		"color": Color("#64e4ff"),
		"preferred_env": "Frozen Land",
		"tier": "Mythical",
		"role": "predator",
		"shape": "serpent",
		"health": 98.0,
		"lifespan": 120.0,
		"intelligence": 18.0,
		"strength": 74.0,
		"adaptability": 94.0,
		"reproduction_rate": 0.05,
		"rarity": 1.95,
		"creation_cost": 36.0,
		"starter_pop": 3,
		"desc": "Pale-cyan glacier serpent coiled inside ancient frost peaks.",
	},
	"Cryo-Simulacrum": {
		"color": Color("#b4f6ff"),
		"preferred_env": "Frozen Land",
		"tier": "Experimental",
		"role": "predator",
		"shape": "crystal",
		"health": 90.0,
		"lifespan": 95.0,
		"intelligence": 15.0,
		"strength": 64.0,
		"adaptability": 96.0,
		"reproduction_rate": 0.06,
		"rarity": 1.9,
		"creation_cost": 34.0,
		"starter_pop": 3,
		"desc": "Crystalline shard-beast coalesced from deep-freeze anomalies.",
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


static func get_fauna_tier(fauna_name: String) -> String:
	return String(get_fauna_preset(fauna_name).get("tier", "Natural"))


static func get_fauna_shape(fauna_name: String) -> String:
	return String(get_fauna_preset(fauna_name).get("shape", "quadruped"))


static func get_fauna_tier_color(tier: String) -> Color:
	match tier:
		"Mythical":
			return Color("#e6b85c")
		"Experimental":
			return Color("#68e6ff")
		_:
			return Color("#7ee098")


static func get_fauna_ids_for_tier(tier: String) -> Array[String]:
	var out: Array[String] = []
	for fname in FAUNA_IDS:
		if get_fauna_tier(fname) == tier:
			out.append(fname)
	return out


static func get_fauna_ids_for_env(env_name: String, tier_filter: String = "") -> Array[String]:
	var out: Array[String] = []
	for fname in FAUNA_IDS:
		var p := get_fauna_preset(fname)
		if String(p.get("preferred_env", "")) != env_name:
			continue
		if not tier_filter.is_empty() and String(p.get("tier", "Natural")) != tier_filter:
			continue
		out.append(fname)
	return out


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
