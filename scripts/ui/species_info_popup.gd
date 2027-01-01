extends Control

## Species & Evolution Inspector displaying live population, fauna badges, Edit Stats hook,
## active disasters summary, and per-world Evolution History log (Layers 5 & 6).

signal create_species_requested(world: WorldData)
signal edit_species_requested(world: WorldData, species: SpeciesData)
signal closed

enum Tab { SPECIES = 0, HISTORY = 1 }

var _world: WorldData = null
var _active_tab: int = Tab.SPECIES

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var world_summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/WorldSummaryLabel
@onready var tab_species_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabSpeciesButton
@onready var tab_history_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabHistoryButton
@onready var scroll_container: ScrollContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer
@onready var species_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/SpeciesList
@onready var empty_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/SpeciesList/EmptyLabel
@onready var history_box: PanelContainer = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox
@onready var history_text: RichTextLabel = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox/HistoryText
@onready var create_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CreateSpeciesButton
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)
	tab_species_btn.pressed.connect(func() -> void: set_tab(Tab.SPECIES))
	tab_history_btn.pressed.connect(func() -> void: set_tab(Tab.HISTORY))
	create_btn.pressed.connect(func() -> void:
		if _world != null:
			visible = false
			create_species_requested.emit(_world)
	)
	WorldManager.species_changed.connect(func(wid: String) -> void:
		if visible and _world != null and _world.world_id == wid:
			refresh()
	)


func open_for_world(world: WorldData, tab: int = Tab.SPECIES) -> void:
	_world = world
	if world == null:
		return
	set_tab(tab)
	visible = true
	close_btn.grab_focus()


func set_tab(tab: int) -> void:
	_active_tab = tab
	tab_species_btn.button_pressed = (tab == Tab.SPECIES)
	tab_history_btn.button_pressed = (tab == Tab.HISTORY)
	scroll_container.visible = (tab == Tab.SPECIES)
	history_box.visible = (tab == Tab.HISTORY)
	refresh()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	if _world == null:
		return
	title_label.text = "Life & Evolution — %s" % _world.world_name
	var cap := PopulationSystem.get_world_carrying_capacity(_world)
	var crowd_pct := int(round((float(_world.population) / float(maxi(1, cap))) * 100.0))
	var dis := EnvironmentSystem.get_active_summary(_world)
	var dis_suffix := ("   •   Active: %s" % dis) if not dis.is_empty() else ""
	world_summary_label.text = "Pop: %d / %d (%d%%)   •   Temp: %.0f°C   •   Food: %.0f   •   Water: %.0f%s" % [
		_world.population,
		cap,
		crowd_pct,
		_world.get_effective_temperature_c(),
		float(_world.resources.get("food", 0.0)),
		float(_world.resources.get("water", 0.0)),
		dis_suffix,
	]

	if _active_tab == Tab.HISTORY:
		_refresh_history()
		return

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


func _refresh_history() -> void:
	if _world.evolution_history.is_empty():
		history_text.text = "[color=#8ea3c2]No evolution or disaster events recorded yet.[/color]"
		return
	var lines := PackedStringArray()
	for ev in _world.evolution_history:
		var col := "#8ce0a0" if "evolved" in ev else ("#fa847a" if "Disaster" in ev else ("#f5d76e" if ("reshaped" in ev or "Mythical" in ev) else ("#68e6ff" if "Experimental" in ev else ("#8be6b0" if "Natural fauna" in ev else "#9fb3d1"))))
		lines.append("[color=%s]%s[/color]" % [col, ev])
	history_text.text = "\n".join(lines)


func _build_species_card(sp: SpeciesData) -> PanelContainer:
	var card := PanelContainer.new()
	var f_tier := SpeciesData.get_fauna_tier(sp.archetype) if not sp.is_sentient_race else ""
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = Color(0.28, 0.40, 0.62, 0.85) if sp.is_sentient_race else SpeciesData.get_fauna_tier_color(f_tier).darkened(0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(16, 16)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.color = sp.color
	header.add_child(swatch)

	var title := Label.new()
	if sp.is_sentient_race:
		title.text = "%s  [RACE • %s • Evo %d (%d%%)]" % [sp.species_name, sp.archetype, sp.evolution_level, int(round(sp.evolution_progress))]
	else:
		title.text = "%s  [%s • %s]" % [sp.species_name, f_tier.to_upper(), sp.fauna_role.capitalize()]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
	header.add_child(title)

	var status := Label.new()
	status.text = sp.status_note
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", _status_color(sp.status_note))
	header.add_child(status)

	if sp.is_sentient_race:
		var edit_btn := Button.new()
		edit_btn.text = "Edit"
		edit_btn.custom_minimum_size = Vector2(54, 24)
		edit_btn.add_theme_font_size_override("font_size", 11)
		var cap_sp := sp
		edit_btn.pressed.connect(func() -> void:
			if _world != null:
				visible = false
				edit_species_requested.emit(_world, cap_sp)
		)
		header.add_child(edit_btn)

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

	if not sp.last_mutation_note.is_empty():
		var mut := Label.new()
		mut.text = "Latest Evolution: %s" % sp.last_mutation_note
		mut.add_theme_font_size_override("font_size", 10)
		mut.add_theme_color_override("font_color", Color(0.62, 0.92, 0.72, 0.95))
		vbox.add_child(mut)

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
		"Wild":
			return Color(0.56, 0.86, 0.82, 1.0)
		"Hungry", "Overpopulated", "Harsh Climate", "Extinct", "Plagued", "Cursed":
			return Color(0.98, 0.52, 0.48, 1.0)
		_:
			return Color(0.96, 0.84, 0.44, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
