extends Control

## Layer 1 empty Game Scene foundation with navigation bar and pause menu popup.

enum PendingConfirmAction {
	NONE,
	RETURN_TO_MAIN_MENU,
	EXIT_GAME,
}

var _pending_action: PendingConfirmAction = PendingConfirmAction.NONE

@onready var status_label: Label = $CenterContainer/FoundationPanel/VBoxContainer/StatusLabel
@onready var menu_button: Button = $TopBar/HBoxContainer/MenuButton
@onready var settings_button: Button = $TopBar/HBoxContainer/SettingsButton
@onready var main_menu_button: Button = $TopBar/HBoxContainer/MainMenuButton
@onready var pause_overlay: Control = $PauseOverlay
@onready var resume_button: Button = $PauseOverlay/CenterContainer/PausePanel/VBoxContainer/ResumeButton
@onready var pause_settings_button: Button = $PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseSettingsButton
@onready var pause_main_menu_button: Button = $PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseMainMenuButton
@onready var pause_exit_button: Button = $PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseExitButton
@onready var info_popup: Control = $InfoPopup
@onready var confirm_popup: Control = $ConfirmPopup


func _ready() -> void:
	pause_overlay.visible = false
	status_label.text = "%s  |  v%s" % [GameManager.CURRENT_LAYER_LABEL, GameManager.GAME_VERSION]

	menu_button.pressed.connect(_on_toggle_pause_menu)
	settings_button.pressed.connect(_on_settings_pressed)
	main_menu_button.pressed.connect(_on_main_menu_requested)

	resume_button.pressed.connect(_on_resume_pressed)
	pause_settings_button.pressed.connect(_on_settings_pressed)
	pause_main_menu_button.pressed.connect(_on_main_menu_requested)
	pause_exit_button.pressed.connect(_on_exit_requested)

	confirm_popup.confirmed.connect(_on_confirm_accepted)
	confirm_popup.cancelled.connect(_on_confirm_cancelled)
	info_popup.closed.connect(_on_info_closed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause_menu"):
		if confirm_popup.visible or info_popup.visible:
			return
		_on_toggle_pause_menu()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _on_toggle_pause_menu() -> void:
	pause_overlay.visible = not pause_overlay.visible
	if pause_overlay.visible:
		resume_button.grab_focus()
	else:
		menu_button.grab_focus()


func _on_resume_pressed() -> void:
	pause_overlay.visible = false
	menu_button.grab_focus()


func _on_settings_pressed() -> void:
	var err := SceneManager.go_to_settings()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open Settings (error code %d)." % err
		)


func _on_main_menu_requested() -> void:
	_pending_action = PendingConfirmAction.RETURN_TO_MAIN_MENU
	confirm_popup.show_confirm(
		"Return to Main Menu",
		"Return to the Main Menu from the Game Scene?",
		"Main Menu",
		"Cancel"
	)


func _on_exit_requested() -> void:
	_pending_action = PendingConfirmAction.EXIT_GAME
	confirm_popup.show_confirm(
		"Exit Game",
		"Are you sure you want to exit %s?" % GameManager.GAME_TITLE,
		"Exit",
		"Stay"
	)


func _on_confirm_accepted() -> void:
	var action := _pending_action
	_pending_action = PendingConfirmAction.NONE
	if action == PendingConfirmAction.RETURN_TO_MAIN_MENU:
		var err := SceneManager.go_to_main_menu()
		if err != OK:
			info_popup.show_info(
				"Navigation Error",
				"Failed to return to the Main Menu (error code %d)." % err
			)
	elif action == PendingConfirmAction.EXIT_GAME:
		SceneManager.quit_game()


func _on_confirm_cancelled() -> void:
	_pending_action = PendingConfirmAction.NONE
	if pause_overlay.visible:
		resume_button.grab_focus()
	else:
		main_menu_button.grab_focus()


func _on_info_closed() -> void:
	menu_button.grab_focus()
