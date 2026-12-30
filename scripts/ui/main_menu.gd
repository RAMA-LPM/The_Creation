extends Control

## Main Menu controller providing entry navigation and popups for Layer 1.

enum PendingConfirmAction {
	NONE,
	EXIT_GAME,
}

var _pending_action: PendingConfirmAction = PendingConfirmAction.NONE

@onready var version_label: Label = $SafeMargin/Footer/VersionLabel
@onready var new_game_button: Button = $CenterContainer/MenuPanel/VBoxContainer/ButtonList/NewGameButton
@onready var continue_button: Button = $CenterContainer/MenuPanel/VBoxContainer/ButtonList/ContinueButton
@onready var settings_button: Button = $CenterContainer/MenuPanel/VBoxContainer/ButtonList/SettingsButton
@onready var credits_button: Button = $CenterContainer/MenuPanel/VBoxContainer/ButtonList/CreditsButton
@onready var exit_button: Button = $CenterContainer/MenuPanel/VBoxContainer/ButtonList/ExitButton
@onready var info_popup: Control = $InfoPopup
@onready var confirm_popup: Control = $ConfirmPopup


func _ready() -> void:
	version_label.text = "v%s  |  %s" % [GameManager.GAME_VERSION, GameManager.CURRENT_LAYER_LABEL]

	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	info_popup.closed.connect(_on_popup_closed)
	confirm_popup.confirmed.connect(_on_confirm_accepted)
	confirm_popup.cancelled.connect(_on_confirm_cancelled)

	_update_continue_hint()
	new_game_button.grab_focus()


func _update_continue_hint() -> void:
	if GameManager.has_save_data():
		continue_button.tooltip_text = "Save data detected (loading arrives in Layer 11)."
	else:
		continue_button.tooltip_text = "No save data found yet."


func _on_new_game_pressed() -> void:
	var err := GameManager.start_new_game()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open the Game Scene (error code %d)." % err
		)


func _on_continue_pressed() -> void:
	if GameManager.has_save_data():
		info_popup.show_info(
			"Continue",
			"Save files were detected in %s, but full Save/Load deserialization is scheduled for Layer 11 — Polish, Save System, and Quality Assurance." % GameManager.SAVE_DIR
		)
	else:
		info_popup.show_info(
			"No Save Data",
			"No saved game was found in %s.\n\nSelect New Game to enter the Game Scene. Full Save and Load slots will be implemented in Layer 11." % GameManager.SAVE_DIR
		)


func _on_settings_pressed() -> void:
	var err := SceneManager.go_to_settings()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open Settings (error code %d)." % err
		)


func _on_credits_pressed() -> void:
	var credits_text := (
		"%s\n"
		+ "Version %s\n\n"
		+ "Genre: God Game, Civilization Simulation, Sandbox\n"
		+ "Engine: Godot 4.x (GDScript)\n\n"
		+ "Design & Development:\n"
		+ "Primordial Void Project Team\n\n"
		+ "Build Stage:\n"
		+ "%s\n"
		+ "Audio, cosmic visuals, and world simulation begin in subsequent layers."
	) % [GameManager.GAME_TITLE, GameManager.GAME_VERSION, GameManager.CURRENT_LAYER_LABEL]
	info_popup.show_info("Credits", credits_text)


func _on_exit_pressed() -> void:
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
	if action == PendingConfirmAction.EXIT_GAME:
		SceneManager.quit_game()


func _on_confirm_cancelled() -> void:
	_pending_action = PendingConfirmAction.NONE
	exit_button.grab_focus()


func _on_popup_closed() -> void:
	new_game_button.grab_focus()
