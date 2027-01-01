extends Control

## Kingdoms, Layer 9 Paths/Hybrids & 7-Era Chronicles modal.

signal closed

enum Tab { KINGDOMS = 0, HYBRIDS = 1, HISTORY = 2 }

var _world: WorldData = null
var _active_tab: int = Tab.KINGDOMS

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryLabel
@onready var tab_kingdoms_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabKingdomsButton
@onready var tab_hybrids_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabHybridsButton
@onready var tab_history_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabHistoryButton
@onready var scroll_container: ScrollContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer
@onready var civ_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/CivList
@onready var empty_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/CivList/EmptyLabel
@onready var hybrids_scroll: ScrollContainer = $CenterContainer/PanelContainer/VBoxContainer/HybridsScroll
@onready var hybrids_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/HybridsScroll/HybridsList
@onready var history_box: PanelContainer = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox
@onready var history_text: RichTextLabel = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox/HistoryText
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)
	tab_kingdoms_btn.pressed.connect(func() -> void: set_tab(Tab.KINGDOMS))
	tab_hybrids_btn.pressed.connect(func() -> void: set_tab(Tab.HYBRIDS))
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
	tab_hybrids_btn.button_pressed = (tab == Tab.HYBRIDS)
	tab_history_btn.button_pressed = (tab == Tab.HISTORY)
	scroll_container.visible = (tab == Tab.KINGDOMS)
	hybrids_scroll.visible = (tab == Tab.HYBRIDS)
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
	if _active_tab == Tab.HYBRIDS:
		_refresh_hybrids()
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


func _refresh_hybrids() -> void:
	for child in hybrids_list.get_children():
		child.queue_free()

	var intro := Label.new()
	intro.text = "Fuse two active Era 2+ kingdoms with distinct paths into a NEW Hybrid Civilization (%.0f E). Both source kingdoms remain intact!" % CivPathSystem.HYBRID_UNLOCK_COST
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 11)
	intro.add_theme_color_override("font_color", Color(0.76, 0.86, 0.98, 0.95))
	hybrids_list.add_child(intro)

	for recipe in CivPathSystem.HYBRID_RECIPES:
		hybrids_list.add_child(_build_hybrid_recipe_card(recipe))

	var sep := HSeparator.new()
	hybrids_list.add_child(sep)

	var leg_title := Label.new()
	leg_title.text = "Six Base Civilization Paths (Awaken inside any kingdom card — %.0f E)" % CivPathSystem.PATH_UNLOCK_COST
	leg_title.add_theme_font_size_override("font_size", 11)
	leg_title.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
	hybrids_list.add_child(leg_title)

	var leg_grid := GridContainer.new()
	leg_grid.columns = 2
	leg_grid.add_theme_constant_override("h_separation", 12)
	leg_grid.add_theme_constant_override("v_separation", 2)
	hybrids_list.add_child(leg_grid)
	for pid in CivPathSystem.BASE_PATH_ORDER:
		var m := CivPathSystem.get_mods(pid)
		var l := Label.new()
		l.text = "• %s (%s): %s" % [pid, String(m["pinnacle"]), String(m["tip"])]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 10)
		l.add_theme_color_override("font_color", m["color"].lightened(0.18))
		leg_grid.add_child(l)


func _build_hybrid_recipe_card(recipe: Dictionary) -> PanelContainer:
	var pa := String(recipe["path_a"])
	var pb := String(recipe["path_b"])
	var result_name := String(recipe["result"])
	var mods := CivPathSystem.get_mods(result_name)
	var accent: Color = mods["color"]
	var pair := CivPathSystem.find_recipe_pair_in_world(_world, recipe)
	var exists_already := CivPathSystem.has_hybrid_already(_world, result_name)
	var affordable := ResourceManager.can_afford(CivPathSystem.HYBRID_UNLOCK_COST)

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = accent.darkened(0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(14, 14)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = accent
	hbox.add_child(sw)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var t_lbl := Label.new()
	t_lbl.text = "%s + %s  ->  %s   (Era 7: %s)" % [pa, pb, result_name, String(mods["pinnacle"])]
	t_lbl.add_theme_font_size_override("font_size", 12)
	t_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	info.add_child(t_lbl)

	var d_lbl := Label.new()
	var req_txt := ""
	if exists_already:
		req_txt = "Active in world"
	elif pair.size() == 2:
		req_txt = "Ready: %s + %s" % [pair[0].civ_name, pair[1].civ_name]
	else:
		req_txt = "Requires Era 2+ %s & %s kingdoms" % [pa, pb]
	d_lbl.text = "%s  •  %s" % [String(mods["tip"]), req_txt]
	d_lbl.add_theme_font_size_override("font_size", 10)
	d_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 0.65) if (pair.size() == 2 and not exists_already) else Color(0.68, 0.78, 0.90))
	info.add_child(d_lbl)

	var btn := Button.new()
	btn.name = "Fuse_%s" % result_name.replace(" ", "_")
	btn.custom_minimum_size = Vector2(112, 30)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 11)
	if exists_already:
		btn.text = "Created"
		btn.disabled = true
	else:
		btn.text = "Fuse (%.0f E)" % CivPathSystem.HYBRID_UNLOCK_COST
		btn.disabled = (pair.size() < 2 or not affordable)
		var cap_a := pair[0].civ_id if pair.size() == 2 else ""
		var cap_b := pair[1].civ_id if pair.size() == 2 else ""
		btn.pressed.connect(func() -> void:
			if _world == null or cap_a.is_empty() or cap_b.is_empty():
				return
			WorldManager.fuse_hybrid_civ(_world.world_id, cap_a, cap_b)
			refresh()
		)
	hbox.add_child(btn)

	return card


func _refresh_history() -> void:
	if _world.civ_history.is_empty():
		history_text.text = "[color=#8ea3c2]No civilization events recorded yet.[/color]"
		return
	var lines := PackedStringArray()
	for ev in _world.civ_history:
		var col := "#8ce0a0"
		if "War Started" in ev or "Collapsed" in ev:
			col = "#fa847a"
		elif "Hybrid Created" in ev:
			col = "#54f2b0"
		elif "Path Awakened" in ev:
			col = "#c48cff"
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
	if civ.collapsed:
		UIStyles.apply_card_accent(card, Color(0.55, 0.28, 0.28, 0.85), false, 12.0, 8.0)
	else:
		UIStyles.apply_card_accent(card, civ.banner_color, civ.era >= 6, 12.0, 8.0)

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
	var path_tag := (" • %s" % civ.get_path_display()) if not civ.civ_path.is_empty() else ""
	name_lbl.text = "%s  (%s • Era %d: %s%s)" % [civ.civ_name, civ.species_name, civ.era, civ.get_era_name(), path_tag]
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0, 1.0))
	header.add_child(name_lbl)

	if not civ.civ_path.is_empty():
		var p_badge := Label.new()
		var pcol := CivPathSystem.get_path_color(civ.civ_path)
		var pinnacle := civ.get_era_pinnacle_note()
		p_badge.text = ("[%s]" % pinnacle) if not pinnacle.is_empty() else ("[%s]" % civ.civ_path)
		p_badge.add_theme_font_size_override("font_size", 11)
		p_badge.add_theme_color_override("font_color", pcol.lightened(0.2))
		header.add_child(p_badge)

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
	bar.value = 0.0 if civ.collapsed else (civ.get_era_progress_ratio() * 100.0)
	UIStyles.style_era_progress_bar(bar, civ.era, civ.collapsed)
	bar_row.add_child(bar)
	var next_lbl := Label.new()
	next_lbl.add_theme_font_size_override("font_size", 10)
	next_lbl.add_theme_color_override("font_color", Color(0.76, 0.46, 0.46) if civ.collapsed else Color(0.96, 0.84, 0.44))
	if civ.collapsed:
		next_lbl.text = "Ruined (Era %d)" % civ.era
	elif civ.era >= CivilizationData.MAX_ERA:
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
	var settle_txt := ("0 / %d (Abandoned)" % CivilizationData.MAX_SETTLEMENTS) if civ.collapsed else ("%d / %d" % [civ.settlements.size(), CivilizationData.MAX_SETTLEMENTS])
	_add_kv(grid, "Settlements", settle_txt, Color(0.62, 0.66, 0.74) if civ.collapsed else Color(0.78, 0.88, 0.98))
	_add_kv(grid, "Knowledge", "%.0f" % civ.knowledge, Color(0.52, 0.84, 0.98))
	_add_kv(grid, "Culture", "%.0f" % civ.culture, Color(0.84, 0.72, 0.98))
	var stab_txt := "—" if civ.collapsed else ("%.0f%%" % civ.stability)
	var stab_col := Color(0.62, 0.66, 0.74) if civ.collapsed else (Color(0.56, 0.88, 0.64) if civ.stability >= 60.0 else Color(0.98, 0.56, 0.50))
	_add_kv(grid, "Stability", stab_txt, stab_col)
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

		# Layer 9 Path Awakening / Hybrid Lineage row
		if civ.civ_path.is_empty() and not civ.is_hybrid:
			var path_row := HBoxContainer.new()
			path_row.add_theme_constant_override("separation", 8)
			vbox.add_child(path_row)

			var p_lbl := Label.new()
			p_lbl.text = "Civilization Path:"
			p_lbl.add_theme_font_size_override("font_size", 11)
			p_lbl.add_theme_color_override("font_color", Color(0.78, 0.66, 0.98))
			path_row.add_child(p_lbl)

			var p_opt := OptionButton.new()
			p_opt.name = "PathOption"
			p_opt.custom_minimum_size = Vector2(142, 24)
			p_opt.add_theme_font_size_override("font_size", 11)
			p_opt.add_theme_stylebox_override("normal", opt_sb.duplicate())
			p_opt.add_theme_stylebox_override("hover", opt_hv.duplicate())
			p_opt.add_theme_stylebox_override("pressed", opt_hv.duplicate())
			for i in range(CivPathSystem.BASE_PATH_ORDER.size()):
				p_opt.add_item(CivPathSystem.BASE_PATH_ORDER[i], i)
			path_row.add_child(p_opt)

			var awaken_btn := Button.new()
			awaken_btn.name = "AwakenPathButton"
			awaken_btn.custom_minimum_size = Vector2(118, 24)
			awaken_btn.add_theme_font_size_override("font_size", 10)
			awaken_btn.text = "Awaken (%.0f E)" % CivPathSystem.PATH_UNLOCK_COST
			awaken_btn.disabled = not ResourceManager.can_afford(CivPathSystem.PATH_UNLOCK_COST)
			awaken_btn.pressed.connect(func() -> void:
				if _world == null:
					return
				var chosen_path := CivPathSystem.BASE_PATH_ORDER[p_opt.selected]
				WorldManager.unlock_civ_path(_world.world_id, cap_civ_id, chosen_path)
				refresh()
			)
			path_row.add_child(awaken_btn)
		else:
			var p_mods := CivPathSystem.get_mods(civ.civ_path)
			var p_info := Label.new()
			var prefix := ("Parents: %s  •  " % " + ".join(civ.parent_paths)) if civ.is_hybrid else "Path Active: "
			p_info.text = "%s%s (%s)" % [prefix, civ.get_path_display(), String(p_mods["tip"])]
			p_info.add_theme_font_size_override("font_size", 10)
			p_info.add_theme_color_override("font_color", p_mods["color"].lightened(0.22))
			vbox.add_child(p_info)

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
