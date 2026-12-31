extends Control

## Multi-World Network modal (Layer 10):
##   - Connections: open/sever portals between worlds (requires Energy + Era 3+ civ) & steer mode
##   - Compare Worlds: side-by-side table across all created worlds with Focus button
##   - Network Log: semantic BBCode chronicle of trades, tech, migration, culture & conflicts

signal closed
signal focus_world_requested(world_id: String)

enum Tab { LINKS = 0, COMPARE = 1, LOG = 2 }

var _active_tab: int = Tab.LINKS
var _world_ids: Array[String] = []

@onready var summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryLabel
@onready var tab_links_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabLinksButton
@onready var tab_compare_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabCompareButton
@onready var tab_log_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabLogButton
@onready var connections_view: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView
@onready var world_a_opt: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView/CreateLinkBox/VBox/Row/WorldAOption
@onready var world_b_opt: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView/CreateLinkBox/VBox/Row/WorldBOption
@onready var mode_opt: OptionButton = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView/CreateLinkBox/VBox/Row/ModeOption
@onready var connect_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView/CreateLinkBox/VBox/Row/ConnectButton
@onready var status_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView/CreateLinkBox/VBox/StatusLabel
@onready var links_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ConnectionsView/LinksScroll/LinksList
@onready var compare_scroll: ScrollContainer = $CenterContainer/PanelContainer/VBoxContainer/CompareScroll
@onready var compare_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/CompareScroll/CompareList
@onready var log_box: PanelContainer = $CenterContainer/PanelContainer/VBoxContainer/LogBox
@onready var log_text: RichTextLabel = $CenterContainer/PanelContainer/VBoxContainer/LogBox/LogText
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)
	tab_links_btn.pressed.connect(func() -> void: set_tab(Tab.LINKS))
	tab_compare_btn.pressed.connect(func() -> void: set_tab(Tab.COMPARE))
	tab_log_btn.pressed.connect(func() -> void: set_tab(Tab.LOG))
	connect_btn.pressed.connect(_on_connect_pressed)
	world_a_opt.item_selected.connect(func(_i: int) -> void: _update_connect_state())
	world_b_opt.item_selected.connect(func(_i: int) -> void: _update_connect_state())

	for i in range(WorldConnectionSystem.LINK_MODES.size()):
		mode_opt.add_item(WorldConnectionSystem.LINK_MODES[i], i)
	_style_option_button(world_a_opt)
	_style_option_button(world_b_opt)
	_style_option_button(mode_opt)

	WorldManager.links_changed.connect(func() -> void:
		if visible:
			refresh()
	)
	ResourceManager.energy_changed.connect(func(_b: float, _d: float, _r: String) -> void:
		if visible:
			_update_summary()
			_update_connect_state()
	)


func open_popup(tab: int = Tab.LINKS) -> void:
	_rebuild_world_selectors()
	set_tab(tab)
	visible = true
	close_btn.grab_focus()


func set_tab(tab: int) -> void:
	_active_tab = tab
	tab_links_btn.button_pressed = (tab == Tab.LINKS)
	tab_compare_btn.button_pressed = (tab == Tab.COMPARE)
	tab_log_btn.button_pressed = (tab == Tab.LOG)
	connections_view.visible = (tab == Tab.LINKS)
	compare_scroll.visible = (tab == Tab.COMPARE)
	log_box.visible = (tab == Tab.LOG)
	refresh()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	_update_summary()
	if _active_tab == Tab.LINKS:
		_update_connect_state()
		_refresh_links_list()
	elif _active_tab == Tab.COMPARE:
		_refresh_compare_list()
	else:
		_refresh_log()


func _update_summary() -> void:
	summary_label.text = "Worlds: %d   •   Active Portals: %d   •   Energy: %.0f / %.0f" % [
		WorldManager.get_world_count(),
		WorldManager.world_links.size(),
		ResourceManager.primordial_energy,
		ResourceManager.MAX_ENERGY,
	]


func _rebuild_world_selectors() -> void:
	var prev_a := _world_ids[world_a_opt.selected] if (world_a_opt.selected >= 0 and world_a_opt.selected < _world_ids.size()) else ""
	var prev_b := _world_ids[world_b_opt.selected] if (world_b_opt.selected >= 0 and world_b_opt.selected < _world_ids.size()) else ""
	_world_ids.clear()
	world_a_opt.clear()
	world_b_opt.clear()

	var worlds := WorldManager.get_all_worlds()
	for i in range(worlds.size()):
		var w := worlds[i]
		_world_ids.append(w.world_id)
		var era := WorldConnectionSystem.get_world_highest_era(w)
		var tag := ("%s (Era %d)" % [w.world_name, era]) if era > 0 else w.world_name
		world_a_opt.add_item(tag, i)
		world_b_opt.add_item(tag, i)

	if _world_ids.size() >= 1:
		var idx_a := _world_ids.find(prev_a)
		world_a_opt.selected = idx_a if idx_a >= 0 else 0
	if _world_ids.size() >= 2:
		var idx_b := _world_ids.find(prev_b)
		world_b_opt.selected = idx_b if (idx_b >= 0 and idx_b != world_a_opt.selected) else (1 if world_a_opt.selected == 0 else 0)


func _update_connect_state() -> void:
	if _world_ids.size() < 2 or world_a_opt.selected < 0 or world_b_opt.selected < 0:
		connect_btn.disabled = true
		status_label.text = "Create at least two worlds to open a portal."
		status_label.add_theme_color_override("font_color", Color(0.7, 0.8, 0.94))
		return
	var wa := WorldManager.get_world(_world_ids[world_a_opt.selected])
	var wb := WorldManager.get_world(_world_ids[world_b_opt.selected])
	var check := WorldConnectionSystem.check_connect_requirement(wa, wb, WorldManager.world_links)
	connect_btn.disabled = not bool(check.get("ok", false))
	status_label.text = String(check.get("reason", ""))
	var ok := bool(check.get("ok", false))
	status_label.add_theme_color_override("font_color", Color(0.55, 0.90, 0.65) if ok else Color(0.98, 0.62, 0.50))


func _on_connect_pressed() -> void:
	if _world_ids.size() < 2:
		return
	var wa_id := _world_ids[world_a_opt.selected]
	var wb_id := _world_ids[world_b_opt.selected]
	var mode := WorldConnectionSystem.LINK_MODES[mode_opt.selected]
	WorldManager.connect_worlds(wa_id, wb_id, mode)
	refresh()


func _refresh_links_list() -> void:
	for child in links_list.get_children():
		child.queue_free()

	if WorldManager.world_links.is_empty():
		var empty := Label.new()
		empty.text = "No active interworld portals yet. Advance a kingdom to Era 3 (Bronze Age) and link two worlds above."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", Color(0.64, 0.74, 0.88, 0.9))
		links_list.add_child(empty)
		return

	for lk in WorldManager.world_links:
		links_list.add_child(_build_link_card(lk))


func _build_link_card(lk: Dictionary) -> PanelContainer:
	var wa_id := String(lk.get("world_a", ""))
	var wb_id := String(lk.get("world_b", ""))
	var wa := WorldManager.get_world(wa_id)
	var wb := WorldManager.get_world(wb_id)
	var kind := String(lk.get("last_kind", "Link"))
	var accent := WorldConnectionSystem.get_interaction_color(kind)

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = accent.darkened(0.20)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	card.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(12, 12)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = accent
	hbox.add_child(sw)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var name_a := wa.world_name if wa != null else wa_id
	var name_b := wb.world_name if wb != null else wb_id
	var t_lbl := Label.new()
	t_lbl.text = "%s  <->  %s   [%s]" % [name_a, name_b, kind]
	t_lbl.add_theme_font_size_override("font_size", 13)
	t_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	info.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = "%s   •   Events: %d" % [String(lk.get("last_summary", "")), int(lk.get("event_count", 0))]
	s_lbl.add_theme_font_size_override("font_size", 10)
	s_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
	info.add_child(s_lbl)

	var m_opt := OptionButton.new()
	m_opt.custom_minimum_size = Vector2(106, 26)
	m_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_option_button(m_opt)
	var cur_m := String(lk.get("mode", "Auto"))
	for i in range(WorldConnectionSystem.LINK_MODES.size()):
		m_opt.add_item(WorldConnectionSystem.LINK_MODES[i], i)
		if WorldConnectionSystem.LINK_MODES[i] == cur_m:
			m_opt.selected = i
	m_opt.item_selected.connect(func(idx: int) -> void:
		WorldManager.set_link_mode(wa_id, wb_id, WorldConnectionSystem.LINK_MODES[idx])
	)
	hbox.add_child(m_opt)

	var sever_btn := Button.new()
	sever_btn.custom_minimum_size = Vector2(68, 26)
	sever_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sever_btn.add_theme_font_size_override("font_size", 11)
	sever_btn.text = "Sever"
	sever_btn.pressed.connect(func() -> void:
		WorldManager.disconnect_worlds(wa_id, wb_id)
		refresh()
	)
	hbox.add_child(sever_btn)

	return card


func _refresh_compare_list() -> void:
	for child in compare_list.get_children():
		child.queue_free()

	var header := _make_compare_row("World", "Biome", "Age", "Pop", "Food/Wtr/Min/Bio", "Civs / Era", "Links", true, "")
	compare_list.add_child(header)

	for w in WorldManager.get_all_worlds():
		if w == null:
			continue
		var res_str := "%.0f/%.0f/%.0f/%.0f" % [
			float(w.resources.get("food", 0.0)),
			float(w.resources.get("water", 0.0)),
			float(w.resources.get("minerals", 0.0)),
			float(w.resources.get("biological", 0.0)),
		]
		var civs := WorldConnectionSystem.get_active_civ_count(w)
		var era := WorldConnectionSystem.get_world_highest_era(w)
		var civ_txt := ("%d (E%d)" % [civs, era]) if civs > 0 else "0"
		var lcnt := WorldConnectionSystem.get_link_count_for_world(WorldManager.world_links, w.world_id)
		compare_list.add_child(_make_compare_row(
			w.world_name,
			w.environment_type,
			"%dyr" % w.world_age,
			str(w.population),
			res_str,
			civ_txt,
			str(lcnt),
			false,
			w.world_id
		))


func _make_compare_row(
	w_name: String,
	biome: String,
	age: String,
	pop: String,
	res_txt: String,
	civ_txt: String,
	links_txt: String,
	is_hdr: bool,
	world_id: String
) -> PanelContainer:
	var row_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.18, 1.0) if is_hdr else Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = Color(0.28, 0.40, 0.62, 0.85) if is_hdr else Color(0.20, 0.30, 0.46, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	row_panel.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	row_panel.add_child(h)

	var cols := [
		[w_name, 148, Color(0.95, 0.97, 1.0) if not is_hdr else Color(0.68, 0.84, 1.0)],
		[biome, 100, Color(0.68, 0.84, 0.98)],
		[age, 58, Color(0.84, 0.90, 0.98)],
		[pop, 58, Color(0.94, 0.96, 1.0)],
		[res_txt, 166, Color(0.66, 0.90, 0.72)],
		[civ_txt, 92, Color(0.96, 0.84, 0.44)],
		[links_txt, 54, Color(0.56, 0.84, 1.0)],
	]
	for entry in cols:
		var l := Label.new()
		l.text = String(entry[0])
		l.custom_minimum_size = Vector2(int(entry[1]), 0)
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", entry[2])
		l.clip_text = true
		h.add_child(l)

	if is_hdr:
		var sp := Label.new()
		sp.text = "Action"
		sp.custom_minimum_size = Vector2(68, 0)
		sp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sp.add_theme_font_size_override("font_size", 11)
		sp.add_theme_color_override("font_color", Color(0.68, 0.84, 1.0))
		h.add_child(sp)
	else:
		var fbtn := Button.new()
		fbtn.custom_minimum_size = Vector2(68, 24)
		fbtn.add_theme_font_size_override("font_size", 10)
		fbtn.text = "Focus"
		var cap_id := world_id
		fbtn.pressed.connect(func() -> void:
			hide_popup()
			focus_world_requested.emit(cap_id)
		)
		h.add_child(fbtn)

	return row_panel


func _refresh_log() -> void:
	if WorldManager.network_log.is_empty():
		log_text.text = "[color=#8ea3c2]No interworld portal events recorded yet.[/color]"
		return
	var lines := PackedStringArray()
	for ev in WorldManager.network_log:
		var col := "#9ec4f5"
		if "[Trade]" in ev:
			col = "#f5d76e"
		elif "[Knowledge]" in ev or "[Technology]" in ev:
			col = "#54c8ff"
		elif "[Migration]" in ev:
			col = "#6ee89e"
		elif "[Culture]" in ev:
			col = "#c48cff"
		elif "[Conflict]" in ev:
			col = "#ff685e"
		lines.append("[color=%s]%s[/color]" % [col, ev])
	log_text.text = "\n".join(lines)


func _style_option_button(opt: OptionButton) -> void:
	opt.add_theme_font_size_override("font_size", 11)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.22, 1.0)
	sb.border_color = Color(0.32, 0.44, 0.66, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	opt.add_theme_stylebox_override("normal", sb)
	var hv := sb.duplicate()
	hv.bg_color = Color(0.18, 0.26, 0.40, 1.0)
	hv.border_color = Color(0.56, 0.84, 1.0, 0.95)
	opt.add_theme_stylebox_override("hover", hv)
	opt.add_theme_stylebox_override("pressed", hv)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
