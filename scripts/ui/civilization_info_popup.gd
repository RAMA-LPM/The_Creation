extends Control

## Kingdoms & 7-Era Chronicles modal displaying active civilizations, era progress bars,
## core stats, diplomacy/wars, and Civilization History log (Layer 7).

signal closed

enum Tab { KINGDOMS = 0, HISTORY = 1 }

var _world: WorldData = null
var _active_tab: int = Tab.KINGDOMS

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryLabel
@onready var tab_kingdoms_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabKingdomsButton
@onready var tab_history_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabHistoryButton
@onready var scroll_container: ScrollContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer
@onready var civ_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/CivList
@onready var empty_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/CivList/EmptyLabel
@onready var history_box: PanelContainer = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox
@onready var history_text: RichTextLabel = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox/HistoryText
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)
	tab_kingdoms_btn.pressed.connect(func() -> void: set_tab(Tab.KINGDOMS))
	tab_history_btn.pressed.connect(func() -> void: set_tab(Tab.HISTORY))


func open_for_world(world: WorldData, tab: int = Tab.KINGDOMS) -> void:
	_world = world
	if world == null:
		return
	set_tab(tab)
	visible = true
	close_btn.grab_focus()


func set_tab(tab: int) -> void:
	_active_tab = tab
	tab_kingdoms_btn.button_pressed = (tab == Tab.KINGDOMS)
	tab_history_btn.button_pressed = (tab == Tab.HISTORY)
	scroll_container.visible = (tab == Tab.KINGDOMS)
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
	title_label.text = "Civilizations — %s" % _world.world_name
	var active_count := 0
	var max_era := 0
	var warring := 0
	for c in _world.civilizations:
		if c != null and not c.collapsed:
			active_count += 1
			max_era = maxi(max_era, c.era)
			if not c.at_war_with.is_empty():
				warring += 1
	var era_txt := ("Highest: Era %d (%s)" % [max_era, CivilizationData.ERA_NAMES[max_era]]) if max_era > 0 else "No kingdoms founded yet"
	summary_label.text = "Kingdoms: %d   •   %s   •   At War: %d" % [active_count, era_txt, warring]

	if _active_tab == Tab.HISTORY:
		_refresh_history()
		return

	for child in civ_list.get_children():
		if child != empty_label:
			child.queue_free()

	empty_label.visible = _world.civilizations.is_empty()
	if _world.civilizations.is_empty():
		return
	for civ in _world.civilizations:
		if civ != null:
			civ_list.add_child(_build_civ_card(civ))


func _refresh_history() -> void:
	if _world.civ_history.is_empty():
		history_text.text = "[color=#8ea3c2]No civilization events recorded yet.[/color]"
		return
	var lines := PackedStringArray()
	for ev in _world.civ_history:
		var col := "#8ce0a0"
		if "War Started" in ev or "Collapsed" in ev:
			col = "#fa847a"
		elif "Tech Discovered" in ev or "Era 7" in ev:
			col = "#f5d76e"
		elif "Peace" in ev:
			col = "#7ecdf2"
		elif "New Settlement" in ev:
			col = "#9ad8a6"
		lines.append("[color=%s]%s[/color]" % [col, ev])
	history_text.text = "\n".join(lines)


func _build_civ_card(civ: CivilizationData) -> PanelContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = civ.banner_color.darkened(0.15)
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

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(16, 16)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = civ.banner_color
	header.add_child(sw)

	var name_lbl := Label.new()
	name_lbl.text = "%s  (%s • Era %d: %s)" % [civ.civ_name, civ.species_name, civ.era, civ.get_era_name()]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0, 1.0))
	header.add_child(name_lbl)

	var status_lbl := Label.new()
	status_lbl.text = civ.status
	status_lbl.add_theme_font_size_override("font_size", 12)
	var scol := Color(0.55, 0.88, 0.63) if civ.status == "Active" else (Color(0.98, 0.52, 0.48) if civ.status in ["At War", "Collapsed"] else Color(0.96, 0.84, 0.44))
	status_lbl.add_theme_color_override("font_color", scol)
	header.add_child(status_lbl)

	# Era advancement progress bar
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bar_row)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.show_percentage = false
	bar.value = civ.get_era_progress_ratio() * 100.0
	bar_row.add_child(bar)
	var next_lbl := Label.new()
	next_lbl.add_theme_font_size_override("font_size", 10)
	next_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44))
	if civ.era >= CivilizationData.MAX_ERA:
		next_lbl.text = "MAX ERA (Cosmic)"
	else:
		next_lbl.text = "Tech %.0f / %.0f -> Era %d" % [civ.technology, civ.get_next_era_threshold(), civ.era + 1]
	bar_row.add_child(next_lbl)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	vbox.add_child(grid)

	_add_kv(grid, "Population", str(civ.population), Color(0.90, 0.95, 1.0))
	_add_kv(grid, "Settlements", "%d / %d" % [civ.settlements.size(), CivilizationData.MAX_SETTLEMENTS], Color(0.78, 0.88, 0.98))
	_add_kv(grid, "Knowledge", "%.0f" % civ.knowledge, Color(0.52, 0.84, 0.98))
	_add_kv(grid, "Culture", "%.0f" % civ.culture, Color(0.84, 0.72, 0.98))
	_add_kv(grid, "Stability", "%.0f%%" % civ.stability, Color(0.56, 0.88, 0.64) if civ.stability >= 60.0 else Color(0.98, 0.56, 0.50))
	_add_kv(grid, "Military", "%.0f" % civ.military_strength, Color(0.96, 0.64, 0.48))
	_add_kv(grid, "Economy", "%.0f" % civ.economy, Color(0.96, 0.84, 0.44))
	_add_kv(grid, "Intelligence", "%.0f" % civ.intelligence, Color(0.76, 0.92, 0.82))

	if not civ.collapsed:
		var guide_row := HBoxContainer.new()
		guide_row.add_theme_constant_override("separation", 8)
		vbox.add_child(guide_row)

		var g_lbl := Label.new()
		g_lbl.text = "Divine Guidance:"
		g_lbl.add_theme_font_size_override("font_size", 11)
		g_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44))
		guide_row.add_child(g_lbl)

		var opt := OptionButton.new()
		opt.name = "GuidanceOption"
		opt.custom_minimum_size = Vector2(142, 24)
		opt.add_theme_font_size_override("font_size", 11)
		var opt_sb := StyleBoxFlat.new()
		opt_sb.bg_color = Color(0.11, 0.14, 0.22, 1.0)
		opt_sb.border_color = Color(0.32, 0.44, 0.66, 0.9)
		opt_sb.set_border_width_all(1)
		opt_sb.set_corner_radius_all(5)
		opt_sb.content_margin_left = 8.0
		opt_sb.content_margin_right = 24.0
		opt_sb.content_margin_top = 3.0
		opt_sb.content_margin_bottom = 3.0
		opt.add_theme_stylebox_override("normal", opt_sb)
		var opt_hv := opt_sb.duplicate()
		opt_hv.bg_color = Color(0.18, 0.26, 0.40, 1.0)
		opt_hv.border_color = Color(0.96, 0.84, 0.44, 0.95)
		opt.add_theme_stylebox_override("hover", opt_hv)
		opt.add_theme_stylebox_override("pressed", opt_hv)
		opt.tooltip_text = "Guide kingdom priorities (%.0f E to switch; Balanced is free)" % DivinePowerSystem.GUIDANCE_CHANGE_COST
		var sel_idx := 0
		for i in range(DivinePowerSystem.GUIDANCE_MODES.size()):
			var mode_name := DivinePowerSystem.GUIDANCE_MODES[i]
			opt.add_item(mode_name, i)
			if mode_name == civ.guidance:
				sel_idx = i
		opt.selected = sel_idx
		guide_row.add_child(opt)

		var hint := Label.new()
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint.add_theme_font_size_override("font_size", 10)
		hint.add_theme_color_override("font_color", Color(0.64, 0.76, 0.92, 0.9))
		hint.text = "Balanced free • other foci cost %.0fE" % DivinePowerSystem.GUIDANCE_CHANGE_COST
		guide_row.add_child(hint)

		var cap_civ_id := civ.civ_id
		opt.item_selected.connect(func(idx: int) -> void:
			if _world == null:
				return
			var chosen := DivinePowerSystem.GUIDANCE_MODES[idx]
			if chosen == civ.guidance:
				return
			if not WorldManager.set_civ_guidance(_world.world_id, cap_civ_id, chosen):
				hint.text = "Need %.0fE to switch to %s!" % [DivinePowerSystem.GUIDANCE_CHANGE_COST, chosen]
				hint.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
				opt.selected = sel_idx
				return
			refresh()
		)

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


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
