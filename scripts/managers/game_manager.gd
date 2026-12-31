extends Node

## Holds global application metadata and high-level game entry actions.

const GAME_TITLE := "Primordial: The Void Architect"
const GAME_VERSION := "0.1.0"
const CURRENT_LAYER_LABEL := "Layer 6 — Evolution, Fauna & Disasters"
const SAVE_DIR := "user://saves"
const MIN_WINDOW_SIZE := Vector2i(960, 540)


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_min_size(MIN_WINDOW_SIZE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen_toggle"):
		SettingsManager.toggle_fullscreen()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func start_new_game() -> Error:
	return SceneManager.go_to_game()


func has_save_data() -> bool:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		return false

	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return false

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir():
			var lower_name := file_name.to_lower()
			if lower_name.ends_with(".json") or lower_name.ends_with(".sav"):
				dir.list_dir_end()
				return true
		file_name = dir.get_next()
	dir.list_dir_end()
	return false
