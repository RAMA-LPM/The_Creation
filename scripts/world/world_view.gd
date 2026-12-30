extends Control

## Dedicated World View displaying a WorldBox-inspired 2D pixel-art surface map.
## Supports pixel-sharp pan and zoom independent of the Primordial Void camera.

signal return_to_void_requested

const TILESET_PATH := "res://resources/tilesets/world_biome_tileset.tres"
const MIN_ZOOM := 0.75
const MAX_ZOOM := 3.0
const ZOOM_STEP := 0.2
const MAP_PIXEL_W := SurfaceGenerator.MAP_WIDTH * 16.0
const MAP_PIXEL_H := SurfaceGenerator.MAP_HEIGHT * 16.0

var active_world: WorldData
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
@onready var return_button: Button = $InfoCard/VBoxContainer/ReturnButton


func _ready() -> void:
	return_button.pressed.connect(_on_return_pressed)
	zoom_out_button.pressed.connect(func() -> void: _set_map_zoom(_map_zoom / (1.0 + ZOOM_STEP)))
	zoom_in_button.pressed.connect(func() -> void: _set_map_zoom(_map_zoom * (1.0 + ZOOM_STEP)))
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


func get_rendered_tile_count() -> int:
	return biome_layer.get_used_cells().size()


func reset_map_view() -> void:
	_map_pan = Vector2.ZERO
	var vp := map_viewport.size
	if vp.x > 0.0 and vp.y > 0.0:
		var fit := minf(vp.x / MAP_PIXEL_W, vp.y / MAP_PIXEL_H)
		_map_zoom = clampf(fit, MIN_ZOOM, 1.0)
	else:
		_map_zoom = 0.9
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


func _set_map_zoom(value: float) -> void:
	_map_zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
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
			_set_map_zoom(_map_zoom * (1.0 + ZOOM_STEP))
			map_viewport.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_set_map_zoom(_map_zoom / (1.0 + ZOOM_STEP))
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
