extends Control

## Divine Power Upgrades & Divine Log modal (Layer 8).
## Upgrades scale effect multiplier (+25% per level, up to Lv 5) using Primordial Energy.

signal closed

enum Tab { UPGRADES = 0, LOG = 1 }

var _active_tab: int = Tab.UPGRADES

@onready var summary_label: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryLabel
@onready var tab_upgrades_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabUpgradesButton
@onready var tab_log_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/TabRow/TabLogButton
@onready var scroll_container: ScrollContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer
@onready var power_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/ScrollContainer/PowerList
@onready var log_box: PanelContainer = $CenterContainer/PanelContainer/VBoxContainer/LogBox
@onready var log_text: RichTextLabel = $CenterContainer/PanelContainer/VBoxContainer/LogBox/LogText
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)
	tab_upgrades_btn.pressed.connect(func() -> void: set_tab(Tab.UPGRADES))
	tab_log_btn.pressed.connect(func() -> void: set_tab(Tab.LOG))
	SimulationManager.divine_state_changed.connect(func() -> void:
		if visible:
			refresh()
	)
	ResourceManager.energy_changed.connect(func(_b: float, _d: float, _r: String) -> void:
		if visible:
			refresh()
	)


func open_popup(tab: int = Tab.UPGRADES) -> void:
	set_tab(tab)
	visible = true
	close_btn.grab_focus()


func set_tab(tab: int) -> void:
	_active_tab = tab
	tab_upgrades_btn.button_pressed = (tab == Tab.UPGRADES)
	tab_log_btn.button_pressed = (tab == Tab.LOG)
	scroll_container.visible = (tab == Tab.UPGRADES)
	log_box.visible = (tab == Tab.LOG)
	refresh()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	var total_lv := 0
	var max_total := DivinePowerSystem.POWER_ORDER.size() * DivinePowerSystem.MAX_POWER_LEVEL
	for pid in DivinePowerSystem.POWER_ORDER:
		total_lv += SimulationManager.get_divine_level(pid)
	summary_label.text = "Energy: %.0f / %.0f   •   Power Mastery: %d / %d" % [
		ResourceManager.primordial_energy,
		ResourceManager.MAX_ENERGY,
		total_lv,
		max_total,
	]

	if _active_tab == Tab.LOG:
		_refresh_log()
		return

	for child in power_list.get_children():
		child.queue_free()

	for pid in DivinePowerSystem.POWER_ORDER:
		power_list.add_child(_build_power_card(pid))


func _refresh_log() -> void:
	if SimulationManager.divine_log.is_empty():
		log_text.text = "[color=#8ea3c2]No divine powers or guidance actions recorded yet.[/color]"
		return
	var lines := PackedStringArray()
	for entry in SimulationManager.divine_log:
		var col := "#f5d76e"
		if "Upgraded" in entry:
			col = "#c48cff"
		elif "Guided" in entry:
			col = "#7ecdf2"
		elif "Healed" in entry or "Calmed" in entry:
			col = "#6ee89e"
		lines.append("[color=%s]%s[/color]" % [col, entry])
	log_text.text = "\n".join(lines)


func _build_power_card(power_id: String) -> PanelContainer:
	var def: Dictionary = DivinePowerSystem.POWER_DEFS[power_id]
	var lv := SimulationManager.get_divine_level(power_id)
	var is_max := lv >= DivinePowerSystem.MAX_POWER_LEVEL
	var upg_cost := DivinePowerSystem.get_upgrade_cost(power_id, lv)
	var cast_cost := DivinePowerSystem.get_cast_cost(power_id)
	var mult := DivinePowerSystem.get_effect_multiplier(lv)
	var next_mult := DivinePowerSystem.get_effect_multiplier(mini(DivinePowerSystem.MAX_POWER_LEVEL, lv + 1))
	var accent: Color = def["color"]

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = accent.darkened(0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(18, 18)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.color = accent
	hbox.add_child(sw)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	info.add_child(title_row)

	var name_lbl := Label.new()
	name_lbl.text = String(def["label"])
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	title_row.add_child(name_lbl)

	var lv_lbl := Label.new()
	lv_lbl.text = "Lv %d / %d" % [lv, DivinePowerSystem.MAX_POWER_LEVEL]
	lv_lbl.add_theme_font_size_override("font_size", 12)
	lv_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
	title_row.add_child(lv_lbl)

	var cost_lbl := Label.new()
	cost_lbl.text = "Cast: %.0f E" % cast_cost
	cost_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cost_lbl.add_theme_font_size_override("font_size", 11)
	cost_lbl.add_theme_color_override("font_color", Color(0.68, 0.82, 0.98, 1.0))
	title_row.add_child(cost_lbl)

	var desc_lbl := Label.new()
	if is_max:
		desc_lbl.text = "%s   •   Effect: x%.2f (MAX)" % [String(def["tip"]), mult]
	else:
		desc_lbl.text = "%s   •   Effect: x%.2f -> x%.2f" % [String(def["tip"]), mult, next_mult]
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.90, 0.95))
	info.add_child(desc_lbl)

	var upg_btn := Button.new()
	upg_btn.custom_minimum_size = Vector2(128, 34)
	upg_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if is_max:
		upg_btn.text = "MAXED"
		upg_btn.disabled = true
	else:
		upg_btn.text = "Upgrade (%.0f E)" % upg_cost
		upg_btn.disabled = not ResourceManager.can_afford(upg_cost)
		var cap_id := power_id
		upg_btn.pressed.connect(func() -> void:
			SimulationManager.upgrade_divine_power(cap_id)
		)
	hbox.add_child(upg_btn)

	return card


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
