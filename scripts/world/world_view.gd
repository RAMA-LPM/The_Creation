extends Control

## Dedicated World View displaying a WorldBox-inspired 2D pixel-art surface map.
## Supports pixel-sharp pan and zoom independent of the Primordial Void camera.

signal return_to_void_requested

const TILESET_PATH := "res://resources/tilesets/world_biome_tileset.tres"
const ZOOM_LEVELS: Array[int] = [1, 2, 3]
const MAP_PIXEL_W := SurfaceGenerator.MAP_WIDTH * 16.0
const MAP_PIXEL_H := SurfaceGenerator.MAP_HEIGHT * 16.0

var active_world: WorldData
var _zoom_index: int = 0
var _map_zoom: float = 1.0
var _map_pan: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO

@onready var background_tint: ColorRect = $BackgroundTint
@onready var map_viewport: Control = $MapViewport
@onready var map_root: Node2D = $MapViewport/MapRoot
@onready var biome_layer: TileMapLayer = $MapViewport/MapRoot/BiomeLayer
@onready var map_zoom_label: Label = $MapControls/HBoxContainer/MapZoomLabel
@onready var zoom_out_button: Button = $MapControls/HBoxContainer/MapZoomOutButton
@onready var zoom_in_button: Button = $MapControls/HBoxContainer/MapZoomInButton
@onready var reset_map_button: Button = $MapControls/HBoxContainer/ResetMapButton
@onready var title_label: Label = $InfoCard/VBoxContainer/TitleLabel
@onready var status_label: Label = $InfoCard/VBoxContainer/MetaRow/StatusLabel
@onready var env_label: Label = $InfoCard/VBoxContainer/MetaRow/EnvLabel
@onready var desc_label: Label = $InfoCard/VBoxContainer/DescriptionLabel
@onready var temp_value: Label = $InfoCard/VBoxContainer/StatsGrid/TempValue
@onready var water_value: Label = $InfoCard/VBoxContainer/StatsGrid/WaterValue
@onready var fertility_value: Label = $InfoCard/VBoxContainer/StatsGrid/FertilityValue
@onready var size_value: Label = $InfoCard/VBoxContainer/StatsGrid/SizeValue
@onready var age_value: Label = $InfoCard/VBoxContainer/StatsGrid/AgeValue
@onready var pop_value: Label = $InfoCard/VBoxContainer/StatsGrid/PopValue
@onready var seed_value: Label = $InfoCard/VBoxContainer/StatsGrid/SeedValue
@onready var food_value: Label = $InfoCard/VBoxContainer/ResourceGrid/FoodValue
@onready var water_res_value: Label = $InfoCard/VBoxContainer/ResourceGrid/WaterResValue
@onready var minerals_value: Label = $InfoCard/VBoxContainer/ResourceGrid/MineralsValue
@onready var bio_value: Label = $InfoCard/VBoxContainer/ResourceGrid/BioValue
@onready var return_button: Button = $InfoCard/VBoxContainer/ReturnButton


func _ready() -> void:
	return_button.pressed.connect(_on_return_pressed)
	zoom_out_button.pressed.connect(func() -> void: _step_zoom(-1))
	zoom_in_button.pressed.connect(func() -> void: _step_zoom(1))
	reset_map_button.pressed.connect(reset_map_view)
	map_viewport.gui_input.connect(_on_map_gui_input)
	map_viewport.resized.connect(_apply_map_transform)

	if ResourceLoader.exists(TILESET_PATH):
		biome_layer.tile_set = load(TILESET_PATH) as TileSet
	biome_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	biome_layer.collision_enabled = false
	biome_layer.navigation_enabled = false


func display_world(data: WorldData) -> void:
	active_world = data
	if data == null:
		return

	var tint := data.atmosphere_color.darkened(0.86)
	tint.a = 1.0
	background_tint.color = tint

	update_world_labels(data)
	_populate_surface_map(data)
	reset_map_view()


func update_world_labels(data: WorldData) -> void:
	if data == null:
		return
	title_label.text = data.world_name
	status_label.text = "Status: %s" % data.development_status
	env_label.text = data.environment_type
	desc_label.text = data.description
	temp_value.text = data.temperature_label
	water_value.text = data.water_label
	fertility_value.text = data.fertility_label
	size_value.text = "%d u" % int(round(data.radius))
	age_value.text = "%d yr" % data.world_age
	pop_value.text = str(data.population)
	seed_value.text = str(data.surface_seed)
	food_value.text = _format_res(data, "food")
	water_res_value.text = _format_res(data, "water")
	minerals_value.text = _format_res(data, "minerals")
	bio_value.text = _format_res(data, "biological")


func _format_res(data: WorldData, key: String) -> String:
	var val := float(data.resources.get(key, 0.0))
	var d := float(data.last_resource_deltas.get(key, 0.0))
	var cap := ResourceManager.get_world_resource_cap(data, key)
	if val >= cap - 0.05:
		return "%.0f (MAX)" % val
	if d > 0.0:
		return "%.0f (+%.1f)" % [val, d]
	return "%.0f" % val


func get_rendered_tile_count() -> int:
	return biome_layer.get_used_cells().size()


func reset_map_view() -> void:
	_map_pan = Vector2.ZERO
	_zoom_index = 0
	_map_zoom = float(ZOOM_LEVELS[_zoom_index])
	_apply_map_transform()


func _populate_surface_map(data: WorldData) -> void:
	biome_layer.clear()
	if biome_layer.tile_set == null:
		if ResourceLoader.exists(TILESET_PATH):
			biome_layer.tile_set = load(TILESET_PATH) as TileSet
		else:
			return

	var cells := SurfaceGenerator.generate_map(data.surface_seed, data.environment_type)
	var idx := 0
	for y in range(SurfaceGenerator.MAP_HEIGHT):
		for x in range(SurfaceGenerator.MAP_WIDTH):
			biome_layer.set_cell(Vector2i(x, y), 0, cells[idx])
			idx += 1


func _step_zoom(delta_idx: int) -> void:
	_zoom_index = clampi(_zoom_index + delta_idx, 0, ZOOM_LEVELS.size() - 1)
	_map_zoom = float(ZOOM_LEVELS[_zoom_index])
	_apply_map_transform()


func _apply_map_transform() -> void:
	var vp := map_viewport.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(900.0, 600.0)
	var max_pan_x := MAP_PIXEL_W * 0.45 * _map_zoom
	var max_pan_y := MAP_PIXEL_H * 0.45 * _map_zoom
	_map_pan.x = clampf(_map_pan.x, -max_pan_x, max_pan_x)
	_map_pan.y = clampf(_map_pan.y, -max_pan_y, max_pan_y)

	var map_size := Vector2(MAP_PIXEL_W, MAP_PIXEL_H) * _map_zoom
	var base_origin := (vp - map_size) * 0.5
	map_root.scale = Vector2(_map_zoom, _map_zoom)
	map_root.position = (base_origin + _map_pan).round()
	map_zoom_label.text = "%d%%" % int(round(_map_zoom * 100.0))


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_step_zoom(1)
			map_viewport.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_step_zoom(-1)
			map_viewport.accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_dragging = mb.pressed
			_last_drag_pos = mb.position
			map_viewport.accept_event()
	elif event is InputEventMouseMotion and _is_dragging:
		var mm := event as InputEventMouseMotion
		_map_pan += mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		_apply_map_transform()
		map_viewport.accept_event()


func _on_return_pressed() -> void:
	return_to_void_requested.emit()
