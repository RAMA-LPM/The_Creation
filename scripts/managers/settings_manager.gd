extends Node

## Manages basic display and audio settings persisted to user://settings.cfg.

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const SECTION_DISPLAY := "display"
const SECTION_AUDIO := "audio"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

const DEFAULT_RESOLUTION_INDEX := 0
const DEFAULT_FULLSCREEN := false
const DEFAULT_VSYNC := true
const DEFAULT_MASTER_VOLUME := 0.8

var resolution_index: int = DEFAULT_RESOLUTION_INDEX
var fullscreen: bool = DEFAULT_FULLSCREEN
var vsync: bool = DEFAULT_VSYNC
var master_volume: float = DEFAULT_MASTER_VOLUME


func _ready() -> void:
	load_settings()
	apply_settings()


func get_resolution_labels() -> PackedStringArray:
	var labels := PackedStringArray()
	for res in RESOLUTIONS:
		labels.append("%d x %d" % [res.x, res.y])
	return labels


func get_current_resolution() -> Vector2i:
	var safe_index := clampi(resolution_index, 0, RESOLUTIONS.size() - 1)
	return RESOLUTIONS[safe_index]


func load_settings(path: String = SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	var err := config.load(path)
	if err == ERR_FILE_NOT_FOUND:
		_set_default_values()
		return OK
	if err != OK:
		push_warning("SettingsManager: Failed to load settings from %s (error %d). Using defaults." % [path, err])
		_set_default_values()
		return err

	var loaded_res_index: int = int(config.get_value(SECTION_DISPLAY, "resolution_index", DEFAULT_RESOLUTION_INDEX))
	resolution_index = clampi(loaded_res_index, 0, RESOLUTIONS.size() - 1)
	fullscreen = bool(config.get_value(SECTION_DISPLAY, "fullscreen", DEFAULT_FULLSCREEN))
	vsync = bool(config.get_value(SECTION_DISPLAY, "vsync", DEFAULT_VSYNC))

	var loaded_volume: float = float(config.get_value(SECTION_AUDIO, "master_volume", DEFAULT_MASTER_VOLUME))
	master_volume = clampf(loaded_volume, 0.0, 1.0)
	return OK


func save_settings(path: String = SETTINGS_PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value(SECTION_DISPLAY, "resolution_index", resolution_index)
	config.set_value(SECTION_DISPLAY, "fullscreen", fullscreen)
	config.set_value(SECTION_DISPLAY, "vsync", vsync)
	config.set_value(SECTION_AUDIO, "master_volume", master_volume)

	var err := config.save(path)
	if err != OK:
		push_error("SettingsManager: Failed to save settings to %s (error %d)." % [path, err])
	return err


func apply_settings() -> void:
	_apply_audio_settings()
	if DisplayServer.get_name() != "headless":
		_apply_display_settings()
	settings_changed.emit()


func apply_values(
	new_resolution_index: int,
	new_fullscreen: bool,
	new_vsync: bool,
	new_master_volume: float,
	persist: bool = true
) -> Error:
	resolution_index = clampi(new_resolution_index, 0, RESOLUTIONS.size() - 1)
	fullscreen = new_fullscreen
	vsync = new_vsync
	master_volume = clampf(new_master_volume, 0.0, 1.0)
	apply_settings()
	if persist:
		return save_settings()
	return OK


func reset_defaults(persist: bool = true) -> Error:
	_set_default_values()
	apply_settings()
	if persist:
		return save_settings()
	return OK


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply_settings()
	save_settings()


func _set_default_values() -> void:
	resolution_index = DEFAULT_RESOLUTION_INDEX
	fullscreen = DEFAULT_FULLSCREEN
	vsync = DEFAULT_VSYNC
	master_volume = DEFAULT_MASTER_VOLUME


func _apply_display_settings() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var target_size := get_current_resolution()
		DisplayServer.window_set_size(target_size)
		_center_window(target_size)

	var vsync_mode := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)


func _center_window(window_size: Vector2i) -> void:
	var screen_id := DisplayServer.window_get_current_screen()
	var usable_rect := DisplayServer.screen_get_usable_rect(screen_id)
	if usable_rect.size.x >= window_size.x and usable_rect.size.y >= window_size.y:
		var pos := usable_rect.position + (usable_rect.size - window_size) / 2
		DisplayServer.window_set_position(pos)


func _apply_audio_settings() -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus < 0:
		return
	if master_volume <= 0.001:
		AudioServer.set_bus_mute(master_bus, true)
		AudioServer.set_bus_volume_db(master_bus, -80.0)
	else:
		AudioServer.set_bus_mute(master_bus, false)
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(master_volume))
