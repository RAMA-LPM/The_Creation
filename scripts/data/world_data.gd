extends Resource
class_name WorldData

## Data resource representing a world displayed in the Primordial Void.
## Preview fields populate Layer 2 visualization and prepare for Layer 3 World Creation.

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

@export_group("Void Placement")
@export var void_position: Vector2 = Vector2.ZERO
@export var orbit_bob_amplitude: float = 6.0
@export var orbit_bob_speed: float = 0.75
@export var phase_offset: float = 0.0

@export_group("Status & Preview Stats")
@export var development_status: String = "Dormant"
@export var temperature_label: String = "Moderate"
@export var water_label: String = "Medium"
@export var fertility_label: String = "High"
@export var world_age: int = 0
@export var population: int = 0
@export var is_preview: bool = true
