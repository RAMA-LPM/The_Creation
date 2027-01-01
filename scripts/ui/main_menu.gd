extends Control

## Asymmetric live-cosmos Main Menu with one-time Aporla Studio animated intro splash.

enum PendingConfirmAction {
	NONE,
	EXIT_GAME,
}

var _pending_action: PendingConfirmAction = PendingConfirmAction.NONE

@onready var version_label: Label = $SafeMargin/Footer/VersionLabel
@onready var new_game_button: Button = $LeftAnchor/MenuPanel/VBoxContainer/ButtonList/NewGameButton
@onready var continue_button: Button = $LeftAnchor/MenuPanel/VBoxContainer/ButtonList/ContinueButton
@onready var settings_button: Button = $LeftAnchor/MenuPanel/VBoxContainer/ButtonList/SettingsButton
@onready var credits_button: Button = $LeftAnchor/MenuPanel/VBoxContainer/ButtonList/CreditsButton
@onready var exit_button: Button = $LeftAnchor/MenuPanel/VBoxContainer/ButtonList/ExitButton
@onready var menu_panel: PanelContainer = $LeftAnchor/MenuPanel
@onready var info_popup: Control = $InfoPopup
@onready var confirm_popup: Control = $ConfirmPopup
@onready var splash_intro: SplashIntroOverlay = $SplashIntroOverlay


func _ready() -> void:
	version_label.text = "v%s  •  Aporla Studio" % GameManager.GAME_VERSION

	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	info_popup.closed.connect(_on_popup_closed)
	confirm_popup.confirmed.connect(_on_confirm_accepted)
	confirm_popup.cancelled.connect(_on_confirm_cancelled)
	splash_intro.finished.connect(_play_menu_entrance)

	# Keep distinct subtle accent colors on Continue & Exit while keeping the open left-bar editorial style
	continue_button.add_theme_color_override("font_color", Color(0.56, 0.88, 0.92, 1.0))
	exit_button.add_theme_color_override("font_color", Color(0.96, 0.56, 0.52, 1.0))
	for b in [new_game_button, continue_button, settings_button, credits_button, exit_button]:
		UIStyles.wire_button_motion(b)

	_update_continue_hint()

	if not GameManager.intro_played and DisplayServer.get_name() != "headless":
		GameManager.intro_played = true
		menu_panel.modulate.a = 0.0
		splash_intro.play_intro()
	else:
		_play_menu_entrance()


func _play_menu_entrance() -> void:
	menu_panel.modulate.a = 1.0
	var header := menu_panel.get_node_or_null("VBoxContainer/HeaderBox") as Control
	if header != null:
		header.modulate.a = 0.0
		header.position.y -= 10.0
		var htw := create_tween().set_parallel(true)
		htw.tween_property(header, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		htw.tween_property(header, "position:y", header.position.y + 10.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var buttons := [new_game_button, continue_button, settings_button, credits_button, exit_button]
	for i in range(buttons.size()):
		var b: Button = buttons[i]
		b.modulate.a = 0.0
		var btw := create_tween()
		btw.tween_interval(0.10 + float(i) * 0.055)
		btw.tween_property(b, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	new_game_button.grab_focus()


func _update_continue_hint() -> void:
	var latest := SaveManager.get_latest_loadable_slot()
	if latest >= 0:
		var info := SaveManager.get_slot_info(latest)
		continue_button.tooltip_text = "Resume %s — Year %d (%d worlds)." % [
			String(info.get("name", "Save")),
			int(info.get("ticks", 0)),
			int(info.get("world_count", 0)),
		]
	else:
		continue_button.tooltip_text = "No save data found yet."


func _on_new_game_pressed() -> void:
	AudioManager.play_ui_click()
	var err := GameManager.start_new_game()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open the Game Scene (error code %d)." % err
		)


func _on_continue_pressed() -> void:
	AudioManager.play_ui_click()
	if GameManager.has_save_data():
		var err := GameManager.continue_latest_save()
		if err != OK:
			info_popup.show_info(
				"Load Error",
				"Failed to resume latest save (error code %d): %s" % [err, SaveManager.last_error]
			)
	else:
		info_popup.show_info(
			"No Save Data",
			"No saved game was found in %s.\n\nSelect New Game to begin, then use Save / Load inside the game." % GameManager.SAVE_DIR
		)


func _on_settings_pressed() -> void:
	AudioManager.play_ui_click()
	var err := SceneManager.go_to_settings()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open Settings (error code %d)." % err
		)


func _on_credits_pressed() -> void:
	AudioManager.play_ui_click()
	var credits_text := (
		"%s\n"
		+ "Version %s\n\n"
		+ "Presented by: Aporla Studio\n"
		+ "Developer: RAMA-LPM\n\n"
		+ "Genre: God Game, Civilization Simulation, Sandbox\n"
		+ "Engine: Godot 4.8 (GDScript, GL Compatibility)\n"
		+ "Build: %s"
	) % [GameManager.GAME_TITLE, GameManager.GAME_VERSION, GameManager.CURRENT_LAYER_LABEL]
	info_popup.show_info("Credits", credits_text)


func _on_exit_pressed() -> void:
	AudioManager.play_ui_click()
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
