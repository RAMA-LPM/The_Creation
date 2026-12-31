extends Control

## Modal popup for creating a new living species inside a chosen world (Layer 5).

signal species_created(species: SpeciesData)
signal cancelled

const NAME_A: Array[String] = ["Verd", "Sylv", "Embr", "Frost", "Tide", "Moss", "Aether", "Stone", "Dawn", "Star"]
const NAME_B: Array[String] = ["an", "kin", "folk", "ling", "born", "walker", "weft", "crest", "bloom", "tide"]

var _target_world: WorldData = null
var _selected_color: Color = SpeciesData.SWATCH_COLORS[0]
var _swatch_buttons: Array[Button] = []
var _name_rng := RandomNumberGenerator.new()

@onready var subtitle_label: Label = $CenterContainer/PanelContainer/VBoxContainer/SubtitleLabel
@onready var name_input: LineEdit = $CenterContainer/PanelContainer/VBoxContainer/NameRow/NameInput
@onready var random_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/NameRow/RandomButton
@onready var arch_option: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/ArchRow/ArchOption
@onready var swatch_row: HBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ColorRow/SwatchRow
@onready var str_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/StrSlider
@onready var str_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/StrVal
@onready var int_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/IntSlider
@onready var int_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/IntVal
@onready var adp_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/AdpSlider
@onready var adp_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/AdpVal
@onready var rep_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/RepSlider
@onready var rep_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/RepVal
@onready var summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/SummaryLabel
@onready var desc_label: Label = $CenterContainer/PanelContainer/VBoxContainer/PreviewCard/VBoxContainer/DescLabel
@onready var cost_label: Label = $CenterContainer/PanelContainer/VBoxContainer/CostLabel
@onready var error_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ErrorLabel
@onready var cancel_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CancelButton
@onready var create_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CreateButton


func _ready() -> void:
	visible = false
	_name_rng.seed = 40507
	arch_option.clear()
	for arch in SpeciesData.get_archetype_names():
		arch_option.add_item(arch)
	arch_option.item_selected.connect(_on_archetype_selected)
	random_btn.pressed.connect(_on_random_name)
	cancel_btn.pressed.connect(_on_cancel)
	create_btn.pressed.connect(_on_create)
	name_input.text_submitted.connect(func(_t: String) -> void: _on_create())

	for s in [str_slider, int_slider, adp_slider, rep_slider]:
		s.value_changed.connect(func(_v: float) -> void: _refresh_preview())

	ResourceManager.energy_changed.connect(func(_b: float, _d: float, _r: String) -> void:
		if visible:
			_refresh_preview()
	)
	_build_swatches()


func open_for_world(world: WorldData) -> void:
	_target_world = world
	if world == null:
		return
	subtitle_label.text = "World: %s (%s)" % [world.world_name, world.environment_type]
	error_label.text = ""
	name_input.text = _generate_name()
	# Pick archetype matching biome by default when possible
	var names := SpeciesData.get_archetype_names()
	var pick_idx := 0
	for i in range(names.size()):
		var p := SpeciesData.get_preset(names[i])
		if String(p["preferred_env"]) == world.environment_type:
			pick_idx = i
			break
	arch_option.select(pick_idx)
	_apply_archetype_defaults(names[pick_idx])
	visible = true
	name_input.grab_focus()
	name_input.select_all()


func hide_popup() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		_on_cancel()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _build_swatches() -> void:
	for c in swatch_row.get_children():
		c.queue_free()
	_swatch_buttons.clear()

	for col in SpeciesData.SWATCH_COLORS:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(24, 24)
		btn.toggle_mode = true
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_color = Color(0.18, 0.22, 0.30, 1.0)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		var sb_on := sb.duplicate() as StyleBoxFlat
		sb_on.border_color = Color(1.0, 0.94, 0.62, 1.0)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb_on)
		btn.add_theme_stylebox_override("pressed", sb_on)
		var captured := col
		btn.pressed.connect(func() -> void:
			_selected_color = captured
			_sync_swatch_buttons()
		)
		swatch_row.add_child(btn)
		_swatch_buttons.append(btn)
	_sync_swatch_buttons()


func _sync_swatch_buttons() -> void:
	for i in range(_swatch_buttons.size()):
		_swatch_buttons[i].button_pressed = SpeciesData.SWATCH_COLORS[i].is_equal_approx(_selected_color)


func _on_archetype_selected(idx: int) -> void:
	_apply_archetype_defaults(arch_option.get_item_text(idx))


func _apply_archetype_defaults(arch_name: String) -> void:
	var preset := SpeciesData.get_preset(arch_name)
	_selected_color = preset["color"]
	_sync_swatch_buttons()
	str_slider.value = float(preset["strength"])
	int_slider.value = float(preset["intelligence"])
	adp_slider.value = float(preset["adaptability"])
	rep_slider.value = float(preset["reproduction_rate"]) * 100.0
	_refresh_preview()


func _build_preview_species() -> SpeciesData:
	var arch_name := arch_option.get_item_text(maxi(0, arch_option.selected))
	var wid := _target_world.world_id if _target_world != null else "preview"
	return SpeciesData.create_from_archetype(
		"preview_sp",
		wid,
		name_input.text.strip_edges(),
		arch_name,
		_selected_color,
		10,
		str_slider.value,
		int_slider.value,
		adp_slider.value,
		rep_slider.value / 100.0
	)


func _refresh_preview() -> void:
	str_val.text = "%.0f" % str_slider.value
	int_val.text = "%.0f" % int_slider.value
	adp_val.text = "%.0f" % adp_slider.value
	rep_val.text = "%.0f%%" % rep_slider.value

	var sp := _build_preview_species()
	var preset := SpeciesData.get_preset(sp.archetype)
	desc_label.text = String(preset["desc"])
	var fit_pct := 80
	if _target_world != null:
		fit_pct = int(round(PopulationSystem.compute_adaptation(sp, _target_world) * 100.0))
	summary_label.text = "Best Biome: %s  •  Rarity: %.2fx  •  World Fit: %d%%  •  Start Pop: 10" % [
		sp.preferred_env,
		sp.rarity,
		fit_pct,
	]

	var balance := ResourceManager.primordial_energy
	var affordable := ResourceManager.can_afford(sp.creation_cost)
	cost_label.text = "Cost: %.0f Energy  •  Balance: %.0f" % [sp.creation_cost, balance]
	cost_label.add_theme_color_override(
		"font_color",
		Color(0.96, 0.84, 0.44, 1.0) if affordable else Color(0.98, 0.52, 0.48, 1.0)
	)
	create_btn.disabled = not affordable
	if not affordable:
		error_label.text = "Insufficient Primordial Energy (need %.0f, have %.0f)." % [sp.creation_cost, balance]
	elif error_label.text.begins_with("Insufficient"):
		error_label.text = ""


func _generate_name() -> String:
	return NAME_A[_name_rng.randi_range(0, NAME_A.size() - 1)] + NAME_B[_name_rng.randi_range(0, NAME_B.size() - 1)]


func _on_random_name() -> void:
	name_input.text = _generate_name()
	error_label.text = ""


func _on_create() -> void:
	if _target_world == null:
		return
	var clean_name := WorldManager.validate_world_name(name_input.text)
	if clean_name.is_empty():
		error_label.text = "Please enter a valid species name."
		name_input.grab_focus()
		return

	var preview := _build_preview_species()
	if not ResourceManager.can_afford(preview.creation_cost):
		error_label.text = "Insufficient Primordial Energy (need %.0f, have %.0f)." % [preview.creation_cost, ResourceManager.primordial_energy]
		return

	var created := WorldManager.create_species(
		_target_world.world_id,
		clean_name,
		preview.archetype,
		_selected_color,
		10,
		str_slider.value,
		int_slider.value,
		adp_slider.value,
		rep_slider.value / 100.0
	)
	if created == null:
		error_label.text = "Failed to create species."
		return

	visible = false
	species_created.emit(created)


func _on_cancel() -> void:
	visible = false
	cancelled.emit()
