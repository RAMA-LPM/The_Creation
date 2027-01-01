extends Node

## Automated integration test for Layer 1 — Project Foundation.
## Run with: godot --headless --path . res://tests/layer1_smoke_test.tscn

var _failures: Array[String] = []
var _checks: int = 0
var _started: bool = false


func _ready() -> void:
	if _started:
		return
	_started = true
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree == null:
		push_error("SmokeTest: SceneTree is null.")
		return
	if tree.current_scene == self:
		tree.current_scene = null
	var parent := get_parent()
	if parent != null and parent != tree.root:
		parent.remove_child(self)
		tree.root.add_child(self)
	await _run_tests()


func _assert_true(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)


func _on_watchdog_timeout() -> void:
	push_error("FAIL: Smoke test timed out after 20s.")
	get_tree().quit(1)


func _wait_frames(count: int = 2) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _run_tests() -> void:
	print("=== Layer 1 Smoke Test Start ===")
	var watchdog := get_tree().create_timer(20.0)
	watchdog.timeout.connect(_on_watchdog_timeout)

	# 1. Autoloads present
	var root := get_tree().root
	_assert_true(root.has_node("SettingsManager"), "Autoload SettingsManager is mounted.")
	_assert_true(root.has_node("SceneManager"), "Autoload SceneManager is mounted.")
	_assert_true(root.has_node("GameManager"), "Autoload GameManager is mounted.")

	# 2. SettingsManager round-trip on isolated temp file
	var test_cfg := "user://layer1_smoke_settings.cfg"
	var original_res := SettingsManager.resolution_index
	var original_fs := SettingsManager.fullscreen
	var original_vsync := SettingsManager.vsync
	var original_vol := SettingsManager.master_volume

	var save_err := SettingsManager.apply_values(2, true, false, 0.45, false)
	_assert_true(save_err == OK, "SettingsManager.apply_values returns OK.")
	_assert_true(SettingsManager.save_settings(test_cfg) == OK, "SettingsManager saves isolated config.")

	SettingsManager.reset_defaults(false)
	_assert_true(SettingsManager.resolution_index == 0 and not SettingsManager.fullscreen, "SettingsManager resets defaults.")

	_assert_true(SettingsManager.load_settings(test_cfg) == OK, "SettingsManager loads isolated config.")
	_assert_true(SettingsManager.resolution_index == 2, "Loaded resolution_index matches 2.")
	_assert_true(SettingsManager.fullscreen == true, "Loaded fullscreen matches true.")
	_assert_true(SettingsManager.vsync == false, "Loaded vsync matches false.")
	_assert_true(abs(SettingsManager.master_volume - 0.45) < 0.001, "Loaded master_volume matches 0.45.")

	# Restore original in-memory values and remove temp config
	SettingsManager.apply_values(original_res, original_fs, original_vsync, original_vol, false)
	var global_cfg := ProjectSettings.globalize_path(test_cfg)
	if FileAccess.file_exists(test_cfg):
		DirAccess.remove_absolute(global_cfg)

	# 3. Invalid scene error handling
	var invalid_err := SceneManager.change_scene("res://scenes/does_not_exist.tscn")
	_assert_true(invalid_err == ERR_FILE_NOT_FOUND, "SceneManager rejects missing scene cleanly.")

	# 4. Main Menu navigation & popups
	_assert_true(SceneManager.go_to_main_menu() == OK, "Navigate to Main Menu.")
	await _wait_frames(3)
	var menu := get_tree().current_scene
	_assert_true(menu != null and menu.name == "MainMenu", "MainMenu is current scene.")
	_assert_true(menu.credits_button.pressed.get_connections().size() > 0, "CreditsButton connected.")
	_assert_true(menu.continue_button.pressed.get_connections().size() > 0, "ContinueButton connected.")
	_assert_true(menu.new_game_button.pressed.get_connections().size() > 0, "NewGameButton connected.")
	_assert_true(menu.settings_button.pressed.get_connections().size() > 0, "SettingsButton connected.")
	_assert_true(menu.exit_button.pressed.get_connections().size() > 0, "ExitButton connected.")

	menu.credits_button.pressed.emit()
	_assert_true(menu.info_popup.visible, "Credits popup opens.")
	menu.info_popup.close_button.pressed.emit()
	_assert_true(not menu.info_popup.visible, "Credits popup closes.")

	if SaveManager.has_any_save():
		_assert_true(true, "Continue skipped popup assertion because user save exists.")
	else:
		menu.continue_button.pressed.emit()
		_assert_true(menu.info_popup.visible, "Continue popup opens.")
		menu.info_popup.close_button.pressed.emit()
		_assert_true(not menu.info_popup.visible, "Continue popup closes.")

	menu.exit_button.pressed.emit()
	_assert_true(menu.confirm_popup.visible, "Exit confirmation popup opens.")
	menu.confirm_popup.cancel_button.pressed.emit()
	_assert_true(not menu.confirm_popup.visible, "Exit confirmation popup cancels safely.")

	# 5. Main Menu -> Game Scene
	menu.new_game_button.pressed.emit()
	await _wait_frames(3)
	var game := get_tree().current_scene
	_assert_true(game != null and game.name == "GameScene", "NewGame transitions to GameScene.")

	# 6. Game Scene pause menu toggle
	game.menu_button.pressed.emit()
	_assert_true(game.pause_overlay.visible, "Pause overlay opens.")
	game.resume_button.pressed.emit()
	_assert_true(not game.pause_overlay.visible, "Pause overlay closes via Resume.")

	# 7. Game Scene -> Settings -> Back to Game Scene
	game.settings_button.pressed.emit()
	await _wait_frames(3)
	var settings := get_tree().current_scene
	_assert_true(settings != null and settings.name == "SettingsScene", "GameScene navigates to SettingsScene.")
	_assert_true(SceneManager.previous_scene_path == SceneManager.GAME_SCENE, "SceneManager tracks GameScene as previous.")

	settings.volume_slider.value = 60.0
	_assert_true(settings.volume_value_label.text == "60%", "Volume label updates with slider.")
	settings.display_mode_option.select(1)
	settings.display_mode_option.item_selected.emit(1)
	_assert_true(settings.resolution_option.disabled, "Resolution disabled when Fullscreen selected.")
	settings.display_mode_option.select(0)
	settings.display_mode_option.item_selected.emit(0)
	_assert_true(not settings.resolution_option.disabled, "Resolution enabled when Windowed selected.")

	settings.back_button.pressed.emit()
	await _wait_frames(3)
	game = get_tree().current_scene
	_assert_true(game != null and game.name == "GameScene", "Settings Back returns to GameScene.")

	# 8. Game Scene -> Main Menu via ConfirmPopup
	game.main_menu_button.pressed.emit()
	_assert_true(game.confirm_popup.visible, "Return to Main Menu popup opens.")
	game.confirm_popup.confirm_button.pressed.emit()
	await _wait_frames(3)
	menu = get_tree().current_scene
	_assert_true(menu != null and menu.name == "MainMenu", "Confirmed return loads MainMenu.")

	# 9. Main Menu -> Settings -> Back to Main Menu
	menu.settings_button.pressed.emit()
	await _wait_frames(3)
	settings = get_tree().current_scene
	_assert_true(settings != null and settings.name == "SettingsScene", "MainMenu navigates to SettingsScene.")
	settings.back_button.pressed.emit()
	await _wait_frames(3)
	menu = get_tree().current_scene
	_assert_true(menu != null and menu.name == "MainMenu", "Settings Back returns to MainMenu.")

	print("=== Layer 1 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
