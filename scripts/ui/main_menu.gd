extends Control

## Living pixel-art archipelago Main Menu with bespoke carved-gold logo, 9-slice timber/brass
## buttons, Pixelify Sans typography, and one-time Aporla Studio pixel-curtain splash intro.

enum PendingConfirmAction {
	NONE,
	EXIT_GAME,
}

var _pending_action: PendingConfirmAction = PendingConfirmAction.NONE

@onready var version_label: Label = $SafeMargin/Footer/VersionLabel
@onready var new_game_button: Button = $CenterAnchor/MenuPanel/VBoxContainer/ButtonList/NewGameButton
@onready var continue_button: Button = $CenterAnchor/MenuPanel/VBoxContainer/ButtonList/ContinueButton
@onready var settings_button: Button = $CenterAnchor/MenuPanel/VBoxContainer/ButtonList/SecondaryRow/SettingsButton
@onready var credits_button: Button = $CenterAnchor/MenuPanel/VBoxContainer/ButtonList/SecondaryRow/CreditsButton
@onready var exit_button: Button = $CenterAnchor/MenuPanel/VBoxContainer/ButtonList/SecondaryRow/ExitButton
@onready var menu_panel: PanelContainer = $CenterAnchor/MenuPanel
@onready var info_popup: Control = $InfoPopup
@onready var confirm_popup: Control = $ConfirmPopup
@onready var splash_intro: SplashIntroOverlay = $SplashIntroOverlay


func _ready() -> void:
	version_label.text = "v%s  Aporla Studio" % GameManager.GAME_VERSION

	_apply_pixel_button_skin(new_game_button, "amber")
	_apply_pixel_button_skin(continue_button, "timber")
	_apply_pixel_button_skin(settings_button, "timber")
	_apply_pixel_button_skin(credits_button, "timber")
	_apply_pixel_button_skin(exit_button, "crimson")

	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	info_popup.closed.connect(_on_popup_closed)
	confirm_popup.confirmed.connect(_on_confirm_accepted)
	confirm_popup.cancelled.connect(_on_confirm_cancelled)
	splash_intro.finished.connect(_play_menu_entrance)

	for b in [new_game_button, continue_button, settings_button, credits_button, exit_button]:
		UIStyles.wire_button_motion(b)

	_update_continue_hint()
	AudioManager.play_music_track("menu", 1.2)

	if not GameManager.intro_played and DisplayServer.get_name() != "headless":
		GameManager.intro_played = true
		menu_panel.modulate.a = 0.0
		splash_intro.play_intro()
	else:
		_play_menu_entrance()


func _make_9slice(path: String, pressed: bool) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(path) as Texture2D
	sb.texture_margin_left = 6.0
	sb.texture_margin_right = 6.0
	sb.texture_margin_top = 6.0
	sb.texture_margin_bottom = 6.0
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 10.0 if pressed else 7.0
	sb.content_margin_bottom = 7.0 if pressed else 10.0
	return sb


func _apply_pixel_button_skin(btn: Button, family: String) -> void:
	var n := _make_9slice("res://assets/ui/btn_%s_normal.png" % family, false)
	var h := _make_9slice("res://assets/ui/btn_%s_hover.png" % family, false)
	var p := _make_9slice("res://assets/ui/btn_%s_pressed.png" % family, true)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("pressed", p)


func _play_menu_entrance() -> void:
	menu_panel.modulate.a = 1.0
	var header := menu_panel.get_node_or_null("VBoxContainer/HeaderBox") as Control
	if header != null:
		header.modulate.a = 0.0
		var orig_y := header.position.y
		header.position.y = orig_y - 12.0
		var htw := create_tween().set_parallel(true)
		htw.tween_property(header, "modulate:a", 1.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		htw.tween_property(header, "position:y", orig_y, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	new_game_button.grab_focus()


func _update_continue_hint() -> void:
	var latest := SaveManager.get_latest_loadable_slot()
	if latest >= 0:
		var info := SaveManager.get_slot_info(latest)
		continue_button.tooltip_text = "Resume %s (Year %d, %d worlds)" % [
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
			"No saved game was found in %s.\n\nSelect New World to begin, then use Save / Load inside the game." % GameManager.SAVE_DIR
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
	info_popup.show_info(
		"Credits",
		"The Creation\n\nPresented by Aporla Studio\nVersion: v%s\n\nA sandbox world & civilization simulator built in Godot 4.\n\nFont: Pixelify Sans (SIL Open Font License 1.1)\nSprites & UI Art: Custom pixel-art sheets" % GameManager.GAME_VERSION
	)


func _on_exit_pressed() -> void:
	AudioManager.play_ui_click()
	_pending_action = PendingConfirmAction.EXIT_GAME
	confirm_popup.show_confirm(
		"Quit Game",
		"Exit The Creation and return to desktop?",
		"Quit",
		"Cancel"
	)


func _on_confirm_accepted() -> void:
	AudioManager.play_ui_click()
	if _pending_action == PendingConfirmAction.EXIT_GAME:
		_pending_action = PendingConfirmAction.NONE
		GameManager.exit_game()


func _on_confirm_cancelled() -> void:
	AudioManager.play_ui_click()
	_pending_action = PendingConfirmAction.NONE
	exit_button.grab_focus()


func _on_popup_closed() -> void:
	AudioManager.play_ui_click()
	new_game_button.grab_focus()
