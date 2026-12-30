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
@onready var focus_button: Button = $VBoxContainer/ButtonColumn/FocusButton
@onready var enter_button: Button = $VBoxContainer/ButtonColumn/EnterWorldButton
@onready var rename_button: Button = $VBoxContainer/ButtonColumn/RenameButton
@onready var close_button: Button = $VBoxContainer/ButtonColumn/CloseButton


func _ready() -> void:
	visible = false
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
	desc_label.text = data.description
	size_value.text = "%d u" % int(round(data.radius))
	temp_value.text = data.temperature_label
	water_value.text = data.water_label
	fertility_value.text = data.fertility_label
	age_value.text = "%d yr" % data.world_age
	pop_value.text = str(data.population)
	seed_value.text = str(data.surface_seed)
	visible = true


func hide_panel() -> void:
	active_world = null
	visible = false
