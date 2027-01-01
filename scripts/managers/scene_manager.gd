extends Node

## Centralized scene navigation manager with history and validation.

signal scene_changed(new_scene_path: String)
signal scene_change_failed(target_path: String, reason: String)

const MAIN_MENU_SCENE := "res://scenes/main/main_menu.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const SETTINGS_SCENE := "res://scenes/ui/settings_scene.tscn"

var current_scene_path: String = ""
var previous_scene_path: String = ""
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _fade_tween: Tween = null


func _ready() -> void:
	var tree := get_tree()
	if tree != null and tree.current_scene != null and not tree.current_scene.scene_file_path.is_empty():
		current_scene_path = tree.current_scene.scene_file_path
	else:
		current_scene_path = MAIN_MENU_SCENE
	_ensure_fade_veil()


func _ensure_fade_veil() -> void:
	if _fade_layer != null and is_instance_valid(_fade_layer):
		return
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "SceneFadeLayer"
	_fade_layer.layer = 128
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "SceneFadeRect"
	_fade_rect.color = Color(0.024, 0.03, 0.052, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)


func _play_fade_in() -> void:
	_ensure_fade_veil()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.color.a = 0.86
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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
	_play_fade_in()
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
