extends Node

## Holds global application metadata and high-level game entry actions.

const GAME_TITLE := "The Creation"
const GAME_VERSION := "1.2.0"
const CURRENT_LAYER_LABEL := "Public Release"
const SAVE_DIR := "user://saves"
const MIN_WINDOW_SIZE := Vector2i(960, 540)

## When >= 0, GameScene automatically loads this slot upon entering (used by MainMenu Continue).
var pending_load_slot: int = -1
var intro_played: bool = false


func _ready() -> void:
	print("%s v%s started." % [GAME_TITLE, GAME_VERSION])
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_min_size(MIN_WINDOW_SIZE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen_toggle"):
		SettingsManager.toggle_fullscreen()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func start_new_game() -> Error:
	pending_load_slot = -1
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)
	SimulationManager.reset_divine_state()
	SimulationManager.reset_time()
	SimulationManager.set_speed(SettingsManager.default_speed)
	return SceneManager.go_to_game()


func continue_latest_save() -> Error:
	var slot := SaveManager.get_latest_loadable_slot()
	if slot < 0:
		return ERR_FILE_NOT_FOUND
	pending_load_slot = slot
	return SceneManager.go_to_game()


func has_save_data() -> bool:
	return SaveManager.has_any_save()
