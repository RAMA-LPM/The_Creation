extends Control

## Species Information Panel displaying live population, health, growth, mortality,
## reproduction, adaptation, and Primordial Energy harvested per species (Layer 5).

signal create_species_requested(world: WorldData)
signal closed

var _world: WorldData = null

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var world_summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/WorldSummaryLabel
@onready var species_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/SpeciesList
@onready var empty_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/SpeciesList/EmptyLabel
@onready var create_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CreateSpeciesButton
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)
	create_btn.pressed.connect(func() -> void:
		if _world != null:
			visible = false
			create_species_requested.emit(_world)
	)
	WorldManager.species_changed.connect(func(wid: String) -> void:
		if visible and _world != null and _world.world_id == wid:
			refresh()
	)


func open_for_world(world: WorldData) -> void:
	_world = world
	if world == null:
		return
	refresh()
	visible = true
	close_btn.grab_focus()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	if _world == null:
		return
	title_label.text = "Species — %s" % _world.world_name
	var cap := PopulationSystem.get_world_carrying_capacity(_world)
	var crowd_pct := int(round((float(_world.population) / float(maxi(1, cap))) * 100.0))
	world_summary_label.text = "Pop: %d / %d (%d%% capacity)   •   Food: %.0f   •   Water: %.0f" % [
		_world.population,
		cap,
		crowd_pct,
		float(_world.resources.get("food", 0.0)),
		float(_world.resources.get("water", 0.0)),
	]

	for child in species_list.get_children():
		if child != empty_label:
			child.queue_free()

	empty_label.visible = _world.species.is_empty()
	if _world.species.is_empty():
		return

	for sp in _world.species:
		if sp == null:
			continue
		species_list.add_child(_build_species_card(sp))


func _build_species_card(sp: SpeciesData) -> PanelContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = Color(0.28, 0.40, 0.62, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	# Header: Swatch + Name/Archetype + Status Badge
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(18, 18)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.color = sp.color
	header.add_child(swatch)

	var title := Label.new()
	title.text = "%s  (%s • Evo %d)" % [sp.species_name, sp.archetype, sp.evolution_level]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	header.add_child(title)

	var status := Label.new()
	status.text = sp.status_note
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", _status_color(sp.status_note))
	header.add_child(status)

	# 2-column telemetry grid
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	vbox.add_child(grid)

	var sign_g := "+" if sp.last_growth_delta > 0 else ""
	_add_kv(grid, "Population", "%d (%s%d)" % [sp.population, sign_g, sp.last_growth_delta], Color(0.90, 0.95, 1.0))
	_add_kv(grid, "Health", "%.0f%%" % sp.health, Color(0.56, 0.88, 0.64) if sp.health >= 65.0 else Color(0.98, 0.56, 0.50))
	_add_kv(grid, "Births / Deaths", "+%d / -%d" % [sp.last_births, sp.last_deaths], Color(0.78, 0.86, 0.98))
	_add_kv(grid, "Adaptation", "%d%%" % int(round(sp.last_adaptation_score * 100.0)), Color(0.52, 0.84, 0.98))
	_add_kv(grid, "Repro Rate", "%.0f%%" % (sp.reproduction_rate * 100.0), Color(0.84, 0.88, 0.96))
	_add_kv(grid, "Lifespan", "%.0f yr" % sp.lifespan, Color(0.84, 0.88, 0.96))
	_add_kv(grid, "Strength / Int", "%.0f / %.0f" % [sp.strength, sp.intelligence], Color(0.96, 0.78, 0.48))
	_add_kv(grid, "Energy Yield", "+%.1f E" % sp.total_energy_harvested, Color(0.96, 0.84, 0.44))

	return card


func _add_kv(grid: GridContainer, key: String, val: String, val_col: Color) -> void:
	var k := Label.new()
	k.text = key
	k.add_theme_font_size_override("font_size", 11)
	k.add_theme_color_override("font_color", Color(0.60, 0.70, 0.84, 1.0))
	grid.add_child(k)

	var v := Label.new()
	v.text = val
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 11)
	v.add_theme_color_override("font_color", val_col)
	grid.add_child(v)


func _status_color(note: String) -> Color:
	match note:
		"Thriving", "Growing":
			return Color(0.55, 0.88, 0.63, 1.0)
		"Hungry", "Overpopulated", "Harsh Climate", "Extinct":
			return Color(0.98, 0.52, 0.48, 1.0)
		_:
			return Color(0.96, 0.84, 0.44, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
