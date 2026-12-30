extends Node

## Centralized scene navigation manager with history and validation.

signal scene_changed(new_scene_path: String)
signal scene_change_failed(target_path: String, reason: String)

const MAIN_MENU_SCENE := "res://scenes/main/main_menu.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_scene.tscn"

var current_scene_path: String = ""
var previous_scene_path: String = ""


func _ready() -> void:
	var tree := get_tree()
	if tree != null and tree.current_scene != null and not tree.current_scene.scene_file_path.is_empty():
		current_scene_path = tree.current_scene.scene_file_path
	else:
		current_scene_path = MAIN_MENU_SCENE


func change_scene(scene_path: String) -> Error:
	if scene_path.is_empty():
		var empty_reason := "Target scene path is empty."
		push_error("SceneManager: " + empty_reason)
		scene_change_failed.emit(scene_path, empty_reason)
		return ERR_INVALID_PARAMETER

	if not ResourceLoader.exists(scene_path):
		var missing_reason := "Scene file does not exist: %s" % scene_path
		push_error("SceneManager: " + missing_reason)
		scene_change_failed.emit(scene_path, missing_reason)
		return ERR_FILE_NOT_FOUND

	var old_path := current_scene_path
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		var load_reason := "Failed to change scene to %s (error %d)." % [scene_path, err]
		push_error("SceneManager: " + load_reason)
		scene_change_failed.emit(scene_path, load_reason)
		return err

	if not old_path.is_empty() and old_path != scene_path:
		previous_scene_path = old_path
	current_scene_path = scene_path
	scene_changed.emit(scene_path)
	return OK


func go_to_main_menu() -> Error:
	return change_scene(MAIN_MENU_SCENE)


func go_to_game() -> Error:
	return change_scene(GAME_SCENE)


func go_to_settings() -> Error:
	if current_scene_path != SETTINGS_SCENE:
		return change_scene(SETTINGS_SCENE)
	return OK


func go_back() -> Error:
	if not previous_scene_path.is_empty() and previous_scene_path != current_scene_path and ResourceLoader.exists(previous_scene_path):
		return change_scene(previous_scene_path)
	return go_to_main_menu()


func quit_game() -> void:
	get_tree().quit()
