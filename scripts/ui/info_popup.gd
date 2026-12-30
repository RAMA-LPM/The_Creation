extends Control

## Reusable modal popup displaying informational text with a Close button.

signal closed

@onready var title_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var body_label: Label = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/BodyLabel
@onready var close_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_button.pressed.connect(_on_close_pressed)


func show_info(title_text: String, body_text: String, button_text: String = "Close") -> void:
	title_label.text = title_text
	body_label.text = body_text
	close_button.text = button_text
	visible = true
	close_button.grab_focus()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _on_close_pressed() -> void:
	hide_popup()
