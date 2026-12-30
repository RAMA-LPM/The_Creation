extends Control

## Settings Scene controller backed by SettingsManager.

@onready var resolution_option: OptionButton = $CenterContainer/SettingsPanel/VBoxContainer/GridContainer/ResolutionOption
@onready var display_mode_option: OptionButton = $CenterContainer/SettingsPanel/VBoxContainer/GridContainer/DisplayModeOption
@onready var vsync_check: CheckButton = $CenterContainer/SettingsPanel/VBoxContainer/GridContainer/VsyncCheck
@onready var volume_slider: HSlider = $CenterContainer/SettingsPanel/VBoxContainer/GridContainer/VolumeRow/VolumeSlider
@onready var volume_value_label: Label = $CenterContainer/SettingsPanel/VBoxContainer/GridContainer/VolumeRow/VolumeValueLabel
@onready var feedback_label: Label = $CenterContainer/SettingsPanel/VBoxContainer/FeedbackLabel
@onready var apply_button: Button = $CenterContainer/SettingsPanel/VBoxContainer/ActionRow/ApplyButton
@onready var reset_button: Button = $CenterContainer/SettingsPanel/VBoxContainer/ActionRow/ResetButton
@onready var back_button: Button = $CenterContainer/SettingsPanel/VBoxContainer/ActionRow/BackButton


func _ready() -> void:
	_populate_options()
	_sync_controls_from_manager()

	resolution_option.item_selected.connect(_on_setting_modified)
	vsync_check.toggled.connect(_on_vsync_toggled)
	volume_slider.value_changed.connect(_on_volume_slider_changed)
	display_mode_option.item_selected.connect(_on_display_mode_changed)
	apply_button.pressed.connect(_on_apply_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	back_button.pressed.connect(_on_back_pressed)

	back_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause_menu"):
		_on_back_pressed()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _populate_options() -> void:
	resolution_option.clear()
	for label in SettingsManager.get_resolution_labels():
		resolution_option.add_item(label)

	display_mode_option.clear()
	display_mode_option.add_item("Windowed")
	display_mode_option.add_item("Fullscreen")


func _sync_controls_from_manager() -> void:
	resolution_option.selected = clampi(
		SettingsManager.resolution_index,
		0,
		max(0, resolution_option.item_count - 1)
	)
	display_mode_option.selected = 1 if SettingsManager.fullscreen else 0
	vsync_check.button_pressed = SettingsManager.vsync
	volume_slider.value = round(SettingsManager.master_volume * 100.0)
	_update_volume_label(volume_slider.value)
	_update_resolution_enabled_state()


func _update_volume_label(percent_value: float) -> void:
	volume_value_label.text = "%d%%" % int(round(percent_value))


func _update_resolution_enabled_state() -> void:
	resolution_option.disabled = (display_mode_option.selected == 1)


func _on_setting_modified(_index: int) -> void:
	feedback_label.text = "Unsaved changes."


func _on_vsync_toggled(_toggled_on: bool) -> void:
	feedback_label.text = "Unsaved changes."


func _on_volume_slider_changed(value: float) -> void:
	_update_volume_label(value)
	feedback_label.text = "Unsaved changes."


func _on_display_mode_changed(_index: int) -> void:
	_update_resolution_enabled_state()
	feedback_label.text = "Unsaved changes."


func _on_apply_pressed() -> void:
	var is_fullscreen := (display_mode_option.selected == 1)
	var err := SettingsManager.apply_values(
		resolution_option.selected,
		is_fullscreen,
		vsync_check.button_pressed,
		volume_slider.value / 100.0,
		true
	)
	if err == OK:
		feedback_label.text = "Settings applied and saved."
	else:
		feedback_label.text = "Applied in memory, but failed to save (error %d)." % err


func _on_reset_pressed() -> void:
	var err := SettingsManager.reset_defaults(true)
	_sync_controls_from_manager()
	if err == OK:
		feedback_label.text = "Defaults restored and saved."
	else:
		feedback_label.text = "Defaults restored, but failed to save (error %d)." % err


func _on_back_pressed() -> void:
	var err := SceneManager.go_back()
	if err != OK:
		feedback_label.text = "Navigation failed (error %d)." % err
