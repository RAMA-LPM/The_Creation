extends PanelContainer

## Single row prefab in the World List Panel.

signal selected(world_id: String)

var world_id: String = ""

@onready var select_button: Button = $HBoxContainer/SelectButton
@onready var color_swatch: ColorRect = $HBoxContainer/ColorSwatch
@onready var name_label: Label = $HBoxContainer/TextColumn/NameLabel
@onready var env_label: Label = $HBoxContainer/TextColumn/EnvLabel


func _ready() -> void:
	select_button.pressed.connect(_on_select_pressed)


func setup(data: WorldData, is_active: bool) -> void:
	world_id = data.world_id
	color_swatch.color = data.atmosphere_color
	name_label.text = data.world_name
	env_label.text = data.environment_type
	select_button.text = "Active" if is_active else "View"
	select_button.disabled = is_active


func _on_select_pressed() -> void:
	selected.emit(world_id)
