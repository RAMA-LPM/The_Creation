extends Resource
class_name CivilizationData

## Data resource for an autonomous kingdom/civilization progressing across 7 eras (Layer 7).
## From Era 1 (Stone Age) through Era 7 (Cosmic Age — ready for Layer 9 Paths & Layer 10 Portals).

const ERA_NAMES: Array[String] = [
	"",
	"Stone Age",
	"Tribal Age",
	"Bronze Age",
	"Medieval Age",
	"Industrial Age",
	"Quantum Age",
	"Cosmic Age",
]

const ERA_TECH_THRESHOLDS: Array[float] = [
	0.0,
	0.0,
	35.0,
	95.0,
	185.0,
	310.0,
	480.0,
	700.0,
]

const MAX_ERA := 7
const MAX_SETTLEMENTS := 5

@export var civ_id: String = ""
@export var civ_name: String = "Unnamed Kingdom"
@export var world_id: String = ""
@export var species_id: String = ""
@export var species_name: String = ""
@export var archetype: String = "Human"
@export var banner_color: Color = Color("#e8c49e")
@export var civ_path: String = ""  # Layer 9 base path or hybrid path
@export var is_hybrid: bool = false
@export var parent_civ_ids: Array[String] = []
@export var parent_paths: Array[String] = []
@export var guidance: String = "Balanced"  # Layer 8 Divine Guidance priority

@export_group("Progression")
@export var era: int = 1
@export var founded_tick: int = 0
@export var capital_cell: Vector2i = Vector2i(112, 68)
@export var settlements: Array[Vector2i] = []
## Living city districts: [{"type": "farm"|"mine"|"market"|"barracks"|"dock"|"watchtower", "cell": Vector2i, "built_era": int}]
@export var districts: Array[Dictionary] = []
@export var territory_radius: int = 11

@export_group("Core Statistics")
@export var population: int = 0
@export var intelligence: float = 20.0
@export var knowledge: float = 0.0
@export var technology: float = 0.0
@export var culture: float = 0.0
@export var stability: float = 78.0
@export var military_strength: float = 10.0
@export var economy: float = 10.0

@export_group("Diplomacy & State")
@export var at_war_with: Array[String] = []
@export var war_ticks_remaining: int = 0
@export var status: String = "Active"
@export var collapsed: bool = false
@export var last_processed_tick: int = -1


func get_era_name() -> String:
	return ERA_NAMES[clampi(era, 1, MAX_ERA)]


func count_district(district_type: String) -> int:
	var n := 0
	for d in districts:
		if String(d.get("type", "")) == district_type:
			n += 1
	return n


func get_path_display() -> String:
	if civ_path.is_empty():
		return "Unaligned"
	return "%s (Hybrid)" % civ_path if is_hybrid else civ_path


func get_era_pinnacle_note() -> String:
	if era >= MAX_ERA and not civ_path.is_empty():
		return CivPathSystem.get_pinnacle_title(civ_path)
	return ""


func get_next_era_threshold() -> float:
	if era >= MAX_ERA:
		return ERA_TECH_THRESHOLDS[MAX_ERA]
	return ERA_TECH_THRESHOLDS[era + 1]


func get_era_progress_ratio() -> float:
	if era >= MAX_ERA:
		return 1.0
	var cur_min := ERA_TECH_THRESHOLDS[era]
	var next_t := ERA_TECH_THRESHOLDS[era + 1]
	if next_t <= cur_min:
		return 1.0
	return clampf((technology - cur_min) / (next_t - cur_min), 0.0, 1.0)
