extends RefCounted
class_name EnvironmentPresets

## Defines the 6 base world environments from Layer 3 of the roadmap.
## Single source of truth for starting attributes, colors, and surface generation style.

const ENV_ORDER: Array[String] = [
	"Grassland",
	"Forest",
	"Desert",
	"Mountain",
	"Ocean",
	"Frozen Land",
]

const PRESETS := {
	"Grassland": {
		"description": "Temperate plains and rolling meadows ideal for early life and broad settlements.",
		"fertility": 80.0,
		"fertility_label": "High",
		"water_level": 55.0,
		"water_label": "Medium",
		"temperature_c": 20.0,
		"temperature_label": "Moderate",
		"minerals": 45.0,
		"food": 120.0,
		"biological": 80.0,
		"creation_cost": 100.0,
		"primary_color": Color(0.18, 0.50, 0.34, 1.0),
		"secondary_color": Color(0.66, 0.70, 0.32, 1.0),
		"atmosphere_color": Color(0.46, 0.86, 0.72, 1.0),
		"has_ring": false,
		"ring_color": Color(0.75, 0.86, 1.0, 0.0),
		"radius_range": Vector2(50.0, 58.0),
	},
	"Forest": {
		"description": "Dense woodland continents rich in moisture, timber, and biological potential.",
		"fertility": 85.0,
		"fertility_label": "High",
		"water_level": 75.0,
		"water_label": "High",
		"temperature_c": 16.0,
		"temperature_label": "Moderate",
		"minerals": 40.0,
		"food": 135.0,
		"biological": 115.0,
		"creation_cost": 100.0,
		"primary_color": Color(0.12, 0.36, 0.24, 1.0),
		"secondary_color": Color(0.32, 0.58, 0.28, 1.0),
		"atmosphere_color": Color(0.38, 0.82, 0.62, 1.0),
		"has_ring": false,
		"ring_color": Color(0.75, 0.86, 1.0, 0.0),
		"radius_range": Vector2(52.0, 60.0),
	},
	"Desert": {
		"description": "Sun-scorched dunes and sandstone canyons with scarce water but rich mineral veins.",
		"fertility": 20.0,
		"fertility_label": "Low",
		"water_level": 15.0,
		"water_label": "Very Low",
		"temperature_c": 40.0,
		"temperature_label": "High",
		"minerals": 85.0,
		"food": 40.0,
		"biological": 25.0,
		"creation_cost": 90.0,
		"primary_color": Color(0.56, 0.28, 0.16, 1.0),
		"secondary_color": Color(0.86, 0.62, 0.32, 1.0),
		"atmosphere_color": Color(0.96, 0.68, 0.38, 1.0),
		"has_ring": false,
		"ring_color": Color(0.92, 0.72, 0.48, 0.0),
		"radius_range": Vector2(46.0, 54.0),
	},
	"Mountain": {
		"description": "High crags and mineral-laden peaks with crisp alpine air and hidden valleys.",
		"fertility": 45.0,
		"fertility_label": "Medium",
		"water_level": 50.0,
		"water_label": "Medium",
		"temperature_c": 6.0,
		"temperature_label": "Low",
		"minerals": 115.0,
		"food": 65.0,
		"biological": 50.0,
		"creation_cost": 110.0,
		"primary_color": Color(0.32, 0.36, 0.42, 1.0),
		"secondary_color": Color(0.62, 0.66, 0.72, 1.0),
		"atmosphere_color": Color(0.68, 0.78, 0.92, 1.0),
		"has_ring": false,
		"ring_color": Color(0.76, 0.84, 0.96, 0.0),
		"radius_range": Vector2(48.0, 56.0),
	},
	"Ocean": {
		"description": "Deep global seas dotted with scattered archipelagos and radiant coastal reefs.",
		"fertility": 55.0,
		"fertility_label": "Medium",
		"water_level": 95.0,
		"water_label": "Very High",
		"temperature_c": 18.0,
		"temperature_label": "Moderate",
		"minerals": 35.0,
		"food": 95.0,
		"biological": 95.0,
		"creation_cost": 120.0,
		"primary_color": Color(0.08, 0.28, 0.56, 1.0),
		"secondary_color": Color(0.22, 0.64, 0.76, 1.0),
		"atmosphere_color": Color(0.45, 0.82, 1.0, 1.0),
		"has_ring": true,
		"ring_color": Color(0.62, 0.84, 1.0, 0.45),
		"radius_range": Vector2(56.0, 66.0),
	},
	"Frozen Land": {
		"description": "Glacial plains and ice shelves bathed in pale frost, testing any nascent species.",
		"fertility": 25.0,
		"fertility_label": "Low",
		"water_level": 55.0,
		"water_label": "Medium",
		"temperature_c": -18.0,
		"temperature_label": "Very Low",
		"minerals": 70.0,
		"food": 35.0,
		"biological": 30.0,
		"creation_cost": 95.0,
		"primary_color": Color(0.26, 0.38, 0.56, 1.0),
		"secondary_color": Color(0.76, 0.86, 0.96, 1.0),
		"atmosphere_color": Color(0.68, 0.84, 1.0, 1.0),
		"has_ring": true,
		"ring_color": Color(0.78, 0.88, 1.0, 0.36),
		"radius_range": Vector2(48.0, 56.0),
	},
}


static func get_preset(env_type: String) -> Dictionary:
	if PRESETS.has(env_type):
		return PRESETS[env_type]
	return PRESETS["Grassland"]


static func get_environment_names() -> Array[String]:
	return ENV_ORDER.duplicate()


static func get_creation_cost(env_type: String) -> float:
	var preset := get_preset(env_type)
	return float(preset.get("creation_cost", 100.0))
