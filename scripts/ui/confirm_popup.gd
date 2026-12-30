extends Control

## Reusable modal confirmation popup with Confirm and Cancel actions.

signal confirmed
signal cancelled

@onready var title_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var message_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/MessageLabel
@onready var confirm_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/ConfirmButton
@onready var cancel_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/CancelButton


func _ready() -> void:
	visible = false
	confirm_button.pressed.connect(_on_confirm_pressed)
	cancel_button.pressed.connect(_on_cancel_pressed)


func show_confirm(
	title_text: String,
	message_text: String,
	confirm_text: String = "Confirm",
	cancel_text: String = "Cancel"
) -> void:
	title_label.text = title_text
	message_label.text = message_text
	confirm_button.text = confirm_text
	cancel_button.text = cancel_text
	visible = true
	cancel_button.grab_focus()


func hide_popup() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		_on_cancel_pressed()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _on_confirm_pressed() -> void:
	visible = false
	confirmed.emit()


func _on_cancel_pressed() -> void:
	visible = false
	cancelled.emit()
