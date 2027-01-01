extends Control

## Modal popup for creating a new world in the Primordial Void (Layer 3).

signal world_created(world_data: WorldData)
signal cancelled

@onready var name_input: LineEdit = $CenterContainer/PanelContainer/VBoxContainer/NameRow/NameInput
@onready var random_name_button: Button = $CenterContainer/PanelContainer/VBoxContainer/NameRow/RandomNameButton
@onready var env_option: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/EnvRow/EnvOption
@onready var size_option: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/SizeRow/SizeOption
@onready var seed_input: LineEdit = $CenterContainer/PanelContainer/VBoxContainer/SeedRow/SeedInput
@onready var color_swatch: ColorRect = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/PreviewHeader/ColorSwatch
@onready var env_desc_label: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/PreviewHeader/EnvDescLabel
@onready var fertility_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/FertilityValue
@onready var water_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/WaterValue
@onready var temp_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/TempValue
@onready var minerals_value: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/AttrGrid/MineralsValue
@onready var race_grid: GridContainer = $CenterContainer/PanelContainer/VBoxContainer/RaceSection/RaceGrid
@onready var cost_label: Label = $CenterContainer/PanelContainer/VBoxContainer/CostNote

var _selected_races: Array[String] = []
var _race_buttons: Dictionary = {}
@onready var error_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ErrorLabel
@onready var cancel_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CancelButton
@onready var create_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CreateButton


func _ready() -> void:
	visible = false
	_populate_environments()
	_populate_sizes()
	env_option.item_selected.connect(_on_environment_selected)
	size_option.item_selected.connect(_on_size_selected)
	random_name_button.pressed.connect(_on_random_name_pressed)
	cancel_button.pressed.connect(_on_cancel_pressed)
	create_button.pressed.connect(_on_create_pressed)
	name_input.text_submitted.connect(_on_text_submitted)
	ResourceManager.energy_changed.connect(_on_energy_changed)
	_build_race_buttons()
	_refresh_preview()


func open_popup() -> void:
	name_input.text = WorldManager.generate_random_name()
	seed_input.text = ""
	error_label.text = ""
	_selected_races.clear()
	_sync_race_buttons()
	env_option.select(0)
	select_size_preset("Standard")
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


func _populate_sizes() -> void:
	size_option.clear()
	var names := WorldMapData.get_size_names()
	for i in range(names.size()):
		var pname := names[i]
		size_option.add_item(WorldMapData.get_size_label(pname), i)
		size_option.set_item_metadata(i, pname)
	select_size_preset("Standard")


func select_size_preset(preset_name: String) -> void:
	for i in range(size_option.item_count):
		if String(size_option.get_item_metadata(i)) == preset_name:
			size_option.select(i)
			_refresh_preview()
			return


func get_selected_size_preset() -> String:
	var idx := size_option.selected
	if idx < 0:
		return "Standard"
	var meta: Variant = size_option.get_item_metadata(idx)
	return String(meta) if meta != null else "Standard"


func _get_selected_environment() -> String:
	var idx := env_option.selected
	if idx < 0:
		return "Grassland"
	return env_option.get_item_text(idx)


func _refresh_preview() -> void:
	var env_name := _get_selected_environment()
	var size_name := get_selected_size_preset()
	var size_preset := WorldMapData.get_size_preset(size_name)
	var size_cost := WorldMapData.get_size_cost(size_name)
	size_option.tooltip_text = "%s — %s" % [String(size_preset["label"]), String(size_preset["desc"])]

	var preset := EnvironmentPresets.get_preset(env_name)
	color_swatch.color = preset["atmosphere_color"]
	env_desc_label.text = "%s  •  %s" % [String(preset["description"]), String(size_preset["desc"])]
	fertility_value.text = "%s (%d)" % [String(preset["fertility_label"]), int(preset["fertility"])]
	water_value.text = "%s (%d)" % [String(preset["water_label"]), int(preset["water_level"])]
	temp_value.text = "%s (%d°C)" % [String(preset["temperature_label"]), int(preset["temperature_c"])]
	minerals_value.text = str(int(preset["minerals"]))

	var world_cost := EnvironmentPresets.get_creation_cost(env_name)
	var race_cost := 0.0
	for arch in _selected_races:
		race_cost += SpeciesData.get_starter_race_cost(arch)
	var total_cost := world_cost + size_cost + race_cost
	var balance := ResourceManager.primordial_energy
	var affordable := ResourceManager.can_afford(total_cost)
	var parts: Array[String] = ["World: %.0f E" % world_cost]
	if size_cost > 0.0:
		parts.append("Size: %.0f E" % size_cost)
	if race_cost > 0.0:
		parts.append("Races: %.0f E" % race_cost)
	if parts.size() == 1:
		cost_label.text = "%s  •  Total: %.0f Energy  •  Balance: %.0f" % [parts[0], total_cost, balance]
	else:
		cost_label.text = "%s = %.0f Energy  •  Balance: %.0f" % [" + ".join(parts), total_cost, balance]
	cost_label.add_theme_color_override(
		"font_color",
		Color(0.96, 0.84, 0.44, 1.0) if affordable else Color(0.98, 0.52, 0.48, 1.0)
	)
	create_button.disabled = not affordable
	if not affordable:
		error_label.text = "Insufficient Primordial Energy (need %.0f, have %.0f)." % [total_cost, balance]
	elif error_label.text.begins_with("Insufficient"):
		error_label.text = ""


func get_selected_starter_races() -> Array[String]:
	return _selected_races.duplicate()


func toggle_starter_race(arch_name: String) -> void:
	if _selected_races.has(arch_name):
		_selected_races.erase(arch_name)
	else:
		_selected_races.append(arch_name)
	_sync_race_buttons()
	_refresh_preview()


func _build_race_buttons() -> void:
	for child in race_grid.get_children():
		child.queue_free()
	_race_buttons.clear()

	for arch in SpeciesData.STARTER_RACE_IDS:
		var preset := SpeciesData.get_preset(arch)
		var r_cost := SpeciesData.get_starter_race_cost(arch)
		var r_pop := SpeciesData.get_starter_race_pop(arch)

		var btn := Button.new()
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 34)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = "%s — Str %.0f, Int %.0f, Life %.0fyr, Pop %d (+%.0f E)\n%s" % [
			arch,
			float(preset["strength"]),
			float(preset["intelligence"]),
			float(preset["lifespan"]),
			r_pop,
			r_cost,
			String(preset["desc"]),
		]

		var sb_off := StyleBoxFlat.new()
		sb_off.bg_color = Color(0.08, 0.11, 0.18, 1.0)
		sb_off.border_color = Color(0.28, 0.38, 0.56, 0.9)
		sb_off.set_border_width_all(1)
		sb_off.set_corner_radius_all(5)

		var sb_on := StyleBoxFlat.new()
		sb_on.bg_color = Color(0.18, 0.28, 0.44, 1.0)
		sb_on.border_color = Color(0.96, 0.84, 0.44, 1.0)
		sb_on.set_border_width_all(2)
		sb_on.set_corner_radius_all(5)

		btn.add_theme_stylebox_override("normal", sb_off)
		btn.add_theme_stylebox_override("hover", sb_on)
		btn.add_theme_stylebox_override("pressed", sb_on)
		btn.add_theme_stylebox_override("focus", sb_on)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.offset_left = 8
		hbox.offset_right = -8
		hbox.add_theme_constant_override("separation", 6)

		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(12, 12)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.color = preset["color"]
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(sw)

		var name_lbl := Label.new()
		name_lbl.text = arch
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(name_lbl)

		var cost_lbl := Label.new()
		cost_lbl.text = "%.0fE" % r_cost
		cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cost_lbl.add_theme_font_size_override("font_size", 11)
		cost_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(cost_lbl)

		btn.add_child(hbox)
		var captured_arch := arch
		btn.pressed.connect(func() -> void: toggle_starter_race(captured_arch))
		race_grid.add_child(btn)
		_race_buttons[arch] = btn


func _sync_race_buttons() -> void:
	for arch in _race_buttons.keys():
		var btn: Button = _race_buttons[arch]
		btn.button_pressed = _selected_races.has(String(arch))


func _on_environment_selected(_idx: int) -> void:
	_refresh_preview()


func _on_size_selected(_idx: int) -> void:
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
	var size_name := get_selected_size_preset()
	var total_cost := WorldManager.get_total_creation_cost(env_name, _selected_races, size_name)
	if not ResourceManager.can_afford(total_cost):
		error_label.text = "Insufficient Primordial Energy (need %.0f, have %.0f)." % [total_cost, ResourceManager.primordial_energy]
		return

	var created := WorldManager.create_world(clean_name, env_name, custom_seed, _selected_races, size_name)
	if created == null:
		error_label.text = "Failed to create world. Check name and resources."
		return

	visible = false
	world_created.emit(created)


func _on_cancel_pressed() -> void:
	visible = false
	cancelled.emit()
