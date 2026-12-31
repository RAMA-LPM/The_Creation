extends Control

## Multi-slot Save / Load modal (Autosave + Slots 1..3) powered by SaveManager (Layer 11).

signal closed
signal state_loaded

var _load_only: bool = false

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var slot_list: VBoxContainer = $CenterContainer/PanelContainer/VBoxContainer/SlotList
@onready var feedback_label: Label = $CenterContainer/PanelContainer/VBoxContainer/FeedbackLabel
@onready var close_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(hide_popup)


func open_popup(load_only: bool = false) -> void:
	_load_only = load_only
	title_label.text = "Load Galaxy" if load_only else "Save / Load Galaxy"
	feedback_label.text = ""
	refresh()
	visible = true
	close_btn.grab_focus()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	for child in slot_list.get_children():
		child.queue_free()

	for slot in [SaveManager.AUTOSAVE_SLOT, 1, 2, 3]:
		slot_list.add_child(_build_slot_card(slot))


func _build_slot_card(slot: int) -> PanelContainer:
	var info := SaveManager.get_slot_info(slot)
	var exists := bool(info.get("exists", false))
	var valid := bool(info.get("valid", false))

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.075, 0.125, 1.0)
	sb.border_color = Color(0.32, 0.50, 0.72, 0.9) if slot == SaveManager.AUTOSAVE_SLOT else Color(0.26, 0.38, 0.56, 0.88)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)

	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 2)
	h.add_child(text_box)

	var name_lbl := Label.new()
	name_lbl.text = String(info.get("name", "Slot"))
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44) if slot == SaveManager.AUTOSAVE_SLOT else Color(0.92, 0.96, 1.0))
	text_box.add_child(name_lbl)

	var meta_lbl := Label.new()
	meta_lbl.add_theme_font_size_override("font_size", 11)
	if not exists:
		meta_lbl.text = "Empty Slot"
		meta_lbl.add_theme_color_override("font_color", Color(0.58, 0.66, 0.80))
	elif not valid:
		meta_lbl.text = "Corrupt / Unreadable: %s" % String(info.get("error", ""))
		meta_lbl.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48))
	else:
		meta_lbl.text = "Worlds: %d  •  Year %d  •  Energy: %.0f  •  %s" % [
			int(info.get("world_count", 0)),
			int(info.get("ticks", 0)),
			float(info.get("energy", 0.0)),
			String(info.get("saved_at", "")),
		]
		meta_lbl.add_theme_color_override("font_color", Color(0.70, 0.84, 0.96))
	text_box.add_child(meta_lbl)

	if not _load_only and slot != SaveManager.AUTOSAVE_SLOT:
		var save_btn := Button.new()
		save_btn.name = "SaveSlot%dButton" % slot
		save_btn.custom_minimum_size = Vector2(78, 30)
		save_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		save_btn.text = "Save"
		save_btn.pressed.connect(func() -> void:
			var err := SaveManager.save_slot(slot)
			if err == OK:
				feedback_label.text = "Saved %s (Year %d)." % [SaveManager.get_slot_display_name(slot), SimulationManager.get_total_ticks()]
				feedback_label.add_theme_color_override("font_color", Color(0.55, 0.90, 0.65))
			else:
				feedback_label.text = SaveManager.last_error
				feedback_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48))
			refresh()
		)
		h.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.name = "LoadSlot%dButton" % slot
	load_btn.custom_minimum_size = Vector2(78, 30)
	load_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	load_btn.text = "Load"
	load_btn.disabled = not valid
	load_btn.pressed.connect(func() -> void:
		var err := SaveManager.load_slot(slot)
		if err == OK:
			feedback_label.text = "Loaded %s!" % SaveManager.get_slot_display_name(slot)
			feedback_label.add_theme_color_override("font_color", Color(0.55, 0.90, 0.65))
			state_loaded.emit()
			hide_popup()
		else:
			feedback_label.text = SaveManager.last_error
			feedback_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48))
	)
	h.add_child(load_btn)

	var del_btn := Button.new()
	del_btn.custom_minimum_size = Vector2(68, 30)
	del_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del_btn.text = "Delete"
	del_btn.disabled = not exists
	del_btn.pressed.connect(func() -> void:
		SaveManager.delete_slot(slot)
		feedback_label.text = "Deleted %s." % SaveManager.get_slot_display_name(slot)
		feedback_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44))
		refresh()
	)
	h.add_child(del_btn)

	return card


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
