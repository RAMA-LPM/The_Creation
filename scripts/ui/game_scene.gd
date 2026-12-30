extends Control

## Game Scene integrating the Primordial Void, World View, HUD, and navigation popups.

enum PendingConfirmAction {
	NONE,
	RETURN_TO_MAIN_MENU,
	EXIT_GAME,
}

var _pending_action: PendingConfirmAction = PendingConfirmAction.NONE
var _in_world_view: bool = false

@onready var primordial_void: Node2D = $PrimordialVoid
@onready var world_view: Control = $HUDLayer/WorldView
@onready var world_panel: PanelContainer = $HUDLayer/WorldPanel
@onready var view_badge_label: Label = $HUDLayer/TopBar/HBoxContainer/ViewBadgeLabel
@onready var camera_controls: Control = $HUDLayer/CameraControls
@onready var zoom_out_button: Button = $HUDLayer/CameraControls/HBoxContainer/ZoomOutButton
@onready var zoom_label: Label = $HUDLayer/CameraControls/HBoxContainer/ZoomLabel
@onready var zoom_in_button: Button = $HUDLayer/CameraControls/HBoxContainer/ZoomInButton
@onready var reset_view_button: Button = $HUDLayer/CameraControls/HBoxContainer/ResetViewButton
@onready var menu_button: Button = $HUDLayer/TopBar/HBoxContainer/MenuButton
@onready var settings_button: Button = $HUDLayer/TopBar/HBoxContainer/SettingsButton
@onready var main_menu_button: Button = $HUDLayer/TopBar/HBoxContainer/MainMenuButton
@onready var pause_overlay: Control = $HUDLayer/PauseOverlay
@onready var resume_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/ResumeButton
@onready var pause_settings_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseSettingsButton
@onready var pause_main_menu_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseMainMenuButton
@onready var pause_exit_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseExitButton
@onready var info_popup: Control = $HUDLayer/InfoPopup
@onready var confirm_popup: Control = $HUDLayer/ConfirmPopup


func _ready() -> void:
	pause_overlay.visible = false
	world_view.visible = false
	world_panel.visible = false
	view_badge_label.text = "Primordial Void"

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

	primordial_void.world_selected.connect(_on_world_selected)
	primordial_void.world_deselected.connect(_on_world_deselected)
	primordial_void.enter_world_requested.connect(_on_enter_world_view)
	primordial_void.camera_zoom_changed.connect(_on_camera_zoom_changed)

	world_panel.focus_requested.connect(_on_focus_selected_world)
	world_panel.enter_world_requested.connect(_on_panel_enter_world)
	world_panel.close_requested.connect(_on_world_panel_closed)

	world_view.return_to_void_requested.connect(_on_return_to_void)

	zoom_out_button.pressed.connect(_on_zoom_out_pressed)
	zoom_in_button.pressed.connect(_on_zoom_in_pressed)
	reset_view_button.pressed.connect(_on_reset_view_pressed)
	_sync_void_input_state()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause_menu"):
		if confirm_popup.visible or info_popup.visible:
			return
		_on_toggle_pause_menu()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func is_in_world_view() -> bool:
	return _in_world_view


func enter_world_view(data: WorldData) -> void:
	if data == null:
		return
	_in_world_view = true
	world_view.display_world(data)
	world_view.visible = true
	world_panel.visible = false
	camera_controls.visible = false
	view_badge_label.text = "World View — %s" % data.world_name
	_sync_void_input_state()


func return_to_void() -> void:
	_in_world_view = false
	world_view.visible = false
	camera_controls.visible = true
	view_badge_label.text = "Primordial Void"
	var selected: WorldData = primordial_void.get_selected_world()
	if selected != null:
		world_panel.show_world(selected)
	_sync_void_input_state()


func _sync_void_input_state() -> void:
	var blocked := _in_world_view or pause_overlay.visible or confirm_popup.visible or info_popup.visible
	primordial_void.set_input_enabled(not blocked)


func _on_world_selected(data: WorldData) -> void:
	if not _in_world_view:
		world_panel.show_world(data)


func _on_world_deselected() -> void:
	world_panel.hide_panel()


func _on_focus_selected_world() -> void:
	primordial_void.focus_selected_world()


func _on_panel_enter_world() -> void:
	var selected: WorldData = primordial_void.get_selected_world()
	if selected != null:
		enter_world_view(selected)


func _on_enter_world_view(data: WorldData) -> void:
	enter_world_view(data)


func _on_world_panel_closed() -> void:
	primordial_void.deselect_world()


func _on_return_to_void() -> void:
	return_to_void()


func _on_camera_zoom_changed(new_zoom: float) -> void:
	zoom_label.text = "%d%%" % int(round(new_zoom * 100.0))


func _on_zoom_in_pressed() -> void:
	primordial_void.zoom_in()


func _on_zoom_out_pressed() -> void:
	primordial_void.zoom_out()


func _on_reset_view_pressed() -> void:
	primordial_void.reset_camera()


func _on_toggle_pause_menu() -> void:
	pause_overlay.visible = not pause_overlay.visible
	_sync_void_input_state()
	if pause_overlay.visible:
		resume_button.grab_focus()
	else:
		menu_button.grab_focus()


func _on_resume_pressed() -> void:
	pause_overlay.visible = false
	_sync_void_input_state()
	menu_button.grab_focus()


func _on_settings_pressed() -> void:
	var err := SceneManager.go_to_settings()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open Settings (error code %d)." % err
		)
		_sync_void_input_state()


func _on_main_menu_requested() -> void:
	_pending_action = PendingConfirmAction.RETURN_TO_MAIN_MENU
	confirm_popup.show_confirm(
		"Return to Main Menu",
		"Return to the Main Menu from the Game Scene?",
		"Main Menu",
		"Cancel"
	)
	_sync_void_input_state()


func _on_exit_requested() -> void:
	_pending_action = PendingConfirmAction.EXIT_GAME
	confirm_popup.show_confirm(
		"Exit Game",
		"Are you sure you want to exit %s?" % GameManager.GAME_TITLE,
		"Exit",
		"Stay"
	)
	_sync_void_input_state()


func _on_confirm_accepted() -> void:
	var action := _pending_action
	_pending_action = PendingConfirmAction.NONE
	_sync_void_input_state()
	if action == PendingConfirmAction.RETURN_TO_MAIN_MENU:
		var err := SceneManager.go_to_main_menu()
		if err != OK:
			info_popup.show_info(
				"Navigation Error",
				"Failed to return to the Main Menu (error code %d)." % err
			)
			_sync_void_input_state()
	elif action == PendingConfirmAction.EXIT_GAME:
		SceneManager.quit_game()


func _on_confirm_cancelled() -> void:
	_pending_action = PendingConfirmAction.NONE
	_sync_void_input_state()
	if pause_overlay.visible:
		resume_button.grab_focus()
	else:
		main_menu_button.grab_focus()


func _on_info_closed() -> void:
	_sync_void_input_state()
	menu_button.grab_focus()
