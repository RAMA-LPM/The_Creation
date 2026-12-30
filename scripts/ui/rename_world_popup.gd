extends Control

## Modal popup for renaming an existing world (Layer 3).

signal world_renamed(world_id: String, new_name: String)
signal cancelled

var _target_world_id: String = ""

@onready var name_input: LineEdit = $CenterContainer/PanelContainer/VBoxContainer/NameInput
@onready var error_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ErrorLabel
@onready var cancel_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CancelButton
@onready var save_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/SaveButton


func _ready() -> void:
	visible = false
	cancel_button.pressed.connect(_on_cancel_pressed)
	save_button.pressed.connect(_on_save_pressed)
	name_input.text_submitted.connect(_on_text_submitted)


func open_for_world(data: WorldData) -> void:
	if data == null:
		return
	_target_world_id = data.world_id
	name_input.text = data.world_name
	error_label.text = ""
	visible = true
	name_input.grab_focus()
	name_input.select_all()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		_on_cancel_pressed()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _on_text_submitted(_text: String) -> void:
	_on_save_pressed()


func _on_save_pressed() -> void:
	var clean := WorldManager.validate_world_name(name_input.text)
	if clean.is_empty():
		error_label.text = "World name cannot be empty."
		name_input.grab_focus()
		return
	if WorldManager.rename_world(_target_world_id, clean):
		visible = false
		world_renamed.emit(_target_world_id, clean)
	else:
		error_label.text = "Failed to rename world."


func _on_cancel_pressed() -> void:
	visible = false
	cancelled.emit()
