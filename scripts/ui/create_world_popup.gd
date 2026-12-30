extends Control

## Modal popup for creating a new world in the Primordial Void (Layer 3).

signal world_created(world_data: WorldData)
signal cancelled

@onready var name_input: LineEdit = $CenterContainer/PanelContainer/VBoxContainer/NameRow/NameInput
@onready var random_name_button: Button = $CenterContainer/PanelContainer/VBoxContainer/NameRow/RandomNameButton
@onready var env_option: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/EnvRow/EnvOption
@onready var seed_input: LineEdit = $CenterContainer/PanelContainer/VBoxContainer/SeedRow/SeedInput
@onready var color_swatch: ColorRect = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/PreviewHeader/ColorSwatch
@onready var env_desc_label: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/PreviewHeader/EnvDescLabel
@onready var fertility_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/FertilityValue
@onready var water_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/WaterValue
@onready var temp_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/TempValue
@onready var minerals_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/MineralsValue
@onready var cost_label: Label = $CenterContainer/PanelContainer/VBoxContainer/CostNote
@onready var error_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ErrorLabel
@onready var cancel_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CancelButton
@onready var create_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CreateButton


func _ready() -> void:
	visible = false
	_populate_environments()
	env_option.item_selected.connect(_on_environment_selected)
	random_name_button.pressed.connect(_on_random_name_pressed)
	cancel_button.pressed.connect(_on_cancel_pressed)
	create_button.pressed.connect(_on_create_pressed)
	name_input.text_submitted.connect(_on_text_submitted)
	ResourceManager.energy_changed.connect(_on_energy_changed)
	_refresh_preview()


func open_popup() -> void:
	name_input.text = WorldManager.generate_random_name()
	seed_input.text = ""
	error_label.text = ""
	env_option.select(0)
	_refresh_preview()
	visible = true
	name_input.grab_focus()
	name_input.select_all()


func hide_popup() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		_on_cancel_pressed()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _populate_environments() -> void:
	env_option.clear()
	for env_name in EnvironmentPresets.get_environment_names():
		env_option.add_item(env_name)


func _get_selected_environment() -> String:
	var idx := env_option.selected
	if idx < 0:
		return "Grassland"
	return env_option.get_item_text(idx)


func _refresh_preview() -> void:
	var env_name := _get_selected_environment()
	var preset := EnvironmentPresets.get_preset(env_name)
	color_swatch.color = preset["atmosphere_color"]
	env_desc_label.text = String(preset["description"])
	fertility_value.text = "%s (%d)" % [String(preset["fertility_label"]), int(preset["fertility"])]
	water_value.text = "%s (%d)" % [String(preset["water_label"]), int(preset["water_level"])]
	temp_value.text = "%s (%d°C)" % [String(preset["temperature_label"]), int(preset["temperature_c"])]
	minerals_value.text = str(int(preset["minerals"]))

	var cost := EnvironmentPresets.get_creation_cost(env_name)
	var balance := ResourceManager.primordial_energy
	var affordable := ResourceManager.can_afford(cost)
	cost_label.text = "Cost: %.0f Energy  •  Balance: %.0f" % [cost, balance]
	cost_label.add_theme_color_override(
		"font_color",
		Color(0.96, 0.84, 0.44, 1.0) if affordable else Color(0.98, 0.52, 0.48, 1.0)
	)
	create_button.disabled = not affordable
	if not affordable:
		error_label.text = "Insufficient Primordial Energy (need %.0f, have %.0f)." % [cost, balance]
	elif error_label.text.begins_with("Insufficient"):
		error_label.text = ""


func _on_environment_selected(_idx: int) -> void:
	_refresh_preview()


func _on_energy_changed(_new_balance: float, _last_delta: float, _reason: String) -> void:
	if visible:
		_refresh_preview()


func _on_random_name_pressed() -> void:
	name_input.text = WorldManager.generate_random_name()
	error_label.text = ""


func _on_text_submitted(_new_text: String) -> void:
	_on_create_pressed()


func _on_create_pressed() -> void:
	var clean_name := WorldManager.validate_world_name(name_input.text)
	if clean_name.is_empty():
		error_label.text = "Please enter a valid world name."
		name_input.grab_focus()
		return

	var custom_seed := -1
	var seed_text := seed_input.text.strip_edges()
	if not seed_text.is_empty():
		if not seed_text.is_valid_int():
			error_label.text = "Seed must be a whole number (or leave blank)."
			seed_input.grab_focus()
			return
		custom_seed = absi(seed_text.to_int())

	var env_name := _get_selected_environment()
	var cost := EnvironmentPresets.get_creation_cost(env_name)
	if not ResourceManager.can_afford(cost):
		error_label.text = "Insufficient Primordial Energy (need %.0f, have %.0f)." % [cost, ResourceManager.primordial_energy]
		return

	var created := WorldManager.create_world(clean_name, env_name, custom_seed)
	if created == null:
		error_label.text = "Failed to create world. Check name and resources."
		return

	visible = false
	world_created.emit(created)


func _on_cancel_pressed() -> void:
	visible = false
	cancelled.emit()
