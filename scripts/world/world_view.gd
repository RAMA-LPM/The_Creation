extends Control

## Dedicated World View displaying a focused preview of the selected planet.

signal return_to_void_requested

const PLANET_SHADER := preload("res://assets/shaders/planet_surface.gdshader")

var active_world: WorldData
var _planet_material: ShaderMaterial

@onready var planet_preview: ColorRect = $CenterLayout/PlanetStage/PlanetPreview
@onready var halo_rect: ColorRect = $BackgroundTint
@onready var title_label: Label = $CenterLayout/InfoCard/VBoxContainer/TitleLabel
@onready var status_label: Label = $CenterLayout/InfoCard/VBoxContainer/MetaRow/StatusLabel
@onready var env_label: Label = $CenterLayout/InfoCard/VBoxContainer/MetaRow/EnvLabel
@onready var desc_label: Label = $CenterLayout/InfoCard/VBoxContainer/DescriptionLabel
@onready var temp_value: Label = $CenterLayout/InfoCard/VBoxContainer/StatsGrid/TempValue
@onready var water_value: Label = $CenterLayout/InfoCard/VBoxContainer/StatsGrid/WaterValue
@onready var fertility_value: Label = $CenterLayout/InfoCard/VBoxContainer/StatsGrid/FertilityValue
@onready var size_value: Label = $CenterLayout/InfoCard/VBoxContainer/StatsGrid/SizeValue
@onready var age_value: Label = $CenterLayout/InfoCard/VBoxContainer/StatsGrid/AgeValue
@onready var pop_value: Label = $CenterLayout/InfoCard/VBoxContainer/StatsGrid/PopValue
@onready var return_button: Button = $CenterLayout/InfoCard/VBoxContainer/ReturnButton


func _ready() -> void:
	return_button.pressed.connect(_on_return_pressed)
	_planet_material = ShaderMaterial.new()
	_planet_material.shader = PLANET_SHADER
	_planet_material.set_shader_parameter("light_dir", Vector2(-0.55, -0.45))
	_planet_material.set_shader_parameter("spin_speed", 0.05)
	_planet_material.set_shader_parameter("atmosphere_strength", 0.85)
	planet_preview.material = _planet_material


func display_world(data: WorldData) -> void:
	active_world = data
	if data == null:
		return

	_planet_material.set_shader_parameter("primary_color", data.primary_color)
	_planet_material.set_shader_parameter("secondary_color", data.secondary_color)
	_planet_material.set_shader_parameter("atmosphere_color", data.atmosphere_color)
	_planet_material.set_shader_parameter("seed_offset", data.seed_offset)

	var tint := data.atmosphere_color.darkened(0.84)
	tint.a = 1.0
	halo_rect.color = tint

	title_label.text = data.world_name
	status_label.text = "Status: %s" % data.development_status
	env_label.text = data.environment_type
	desc_label.text = data.description
	temp_value.text = data.temperature_label
	water_value.text = data.water_label
	fertility_value.text = data.fertility_label
	size_value.text = "%d u" % int(round(data.radius))
	age_value.text = "%d yr" % data.world_age
	pop_value.text = str(data.population)


func _on_return_pressed() -> void:
	return_to_void_requested.emit()
