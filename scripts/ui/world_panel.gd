extends PanelContainer

## Side panel displaying details and preview statistics for the selected world.

signal focus_requested
signal enter_world_requested
signal rename_requested
signal close_requested

var active_world: WorldData

@onready var color_swatch: ColorRect = $VBoxContainer/HeaderRow/ColorSwatch
@onready var name_label: Label = $VBoxContainer/HeaderRow/TitleColumn/NameLabel
@onready var env_label: Label = $VBoxContainer/HeaderRow/TitleColumn/EnvLabel
@onready var status_label: Label = $VBoxContainer/StatusLabel
@onready var desc_label: Label = $VBoxContainer/DescriptionLabel
@onready var size_value: Label = $VBoxContainer/StatsGrid/SizeValue
@onready var temp_value: Label = $VBoxContainer/StatsGrid/TempValue
@onready var water_value: Label = $VBoxContainer/StatsGrid/WaterValue
@onready var fertility_value: Label = $VBoxContainer/StatsGrid/FertilityValue
@onready var age_value: Label = $VBoxContainer/StatsGrid/AgeValue
@onready var pop_value: Label = $VBoxContainer/StatsGrid/PopValue
@onready var seed_value: Label = $VBoxContainer/StatsGrid/SeedValue
@onready var food_value: Label = $VBoxContainer/ResourceGrid/FoodValue
@onready var water_res_value: Label = $VBoxContainer/ResourceGrid/WaterResValue
@onready var minerals_value: Label = $VBoxContainer/ResourceGrid/MineralsValue
@onready var bio_value: Label = $VBoxContainer/ResourceGrid/BioValue
@onready var focus_button: Button = $VBoxContainer/ButtonColumn/FocusButton
@onready var enter_button: Button = $VBoxContainer/ButtonColumn/EnterWorldButton
@onready var rename_button: Button = $VBoxContainer/ButtonColumn/RenameButton
@onready var close_button: Button = $VBoxContainer/ButtonColumn/CloseButton


func _ready() -> void:
	visible = false
	UIStyles.apply_primary_button(enter_button)
	UIStyles.apply_accent_button(focus_button, Color("#68bce8"))
	focus_button.pressed.connect(func() -> void: focus_requested.emit())
	enter_button.pressed.connect(func() -> void: enter_world_requested.emit())
	rename_button.pressed.connect(func() -> void: rename_requested.emit())
	close_button.pressed.connect(func() -> void: close_requested.emit())


func show_world(data: WorldData) -> void:
	active_world = data
	if data == null:
		hide_panel()
		return
	color_swatch.color = data.atmosphere_color
	name_label.text = data.world_name
	env_label.text = data.environment_type
	status_label.text = "Status: %s" % data.development_status
	status_label.add_theme_color_override("font_color", UIStyles.get_status_color(data.development_status))
	UIStyles.apply_card_accent(self, data.atmosphere_color, true, 16.0, 14.0)
	desc_label.text = data.description
	size_value.text = "%d u" % int(round(data.radius))
	temp_value.text = "%.0f°C" % data.get_effective_temperature_c()
	water_value.text = data.water_label
	fertility_value.text = data.fertility_label
	age_value.text = "%d yr" % data.world_age
	var cap := PopulationSystem.get_world_carrying_capacity(data)
	pop_value.text = "%d / %d" % [data.population, cap]
	seed_value.text = str(data.surface_seed)
	_update_resource_rows(data)
	visible = true


func refresh_active_world() -> void:
	if visible and active_world != null:
		status_label.text = "Status: %s" % active_world.development_status
		status_label.add_theme_color_override("font_color", UIStyles.get_status_color(active_world.development_status))
		temp_value.text = "%.0f°C" % active_world.get_effective_temperature_c()
		age_value.text = "%d yr" % active_world.world_age
		var cap := PopulationSystem.get_world_carrying_capacity(active_world)
		pop_value.text = "%d / %d" % [active_world.population, cap]
		_update_resource_rows(active_world)


func _update_resource_rows(data: WorldData) -> void:
	food_value.text = _format_res(data, "food")
	water_res_value.text = _format_res(data, "water")
	minerals_value.text = _format_res(data, "minerals")
	bio_value.text = _format_res(data, "biological")


func _format_res(data: WorldData, key: String) -> String:
	var val := float(data.resources.get(key, 0.0))
	var d := float(data.last_resource_deltas.get(key, 0.0))
	var cap := ResourceManager.get_world_resource_cap(data, key)
	if val >= cap - 0.05:
		return "%.0f (MAX)" % val
	if d > 0.0:
		return "%.0f (+%.1f)" % [val, d]
	return "%.0f" % val


func hide_panel() -> void:
	active_world = null
	visible = false
