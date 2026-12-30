extends Control

## Dedicated World View displaying a WorldBox-inspired layered pixel-art surface map
## (448x272 art px from 224x136 logical cells) with animated surf foam, Y-sorted organic props,
## integer zoom, pan, and an energy-gated Terrain Brush toolbar.

signal return_to_void_requested

const ZOOM_LEVELS: Array[int] = [2, 4, 6]  # Exact integer multiples of 448x272 -> 896x544 at 100%
const MAP_ART_W := float(WorldMapData.ART_W)
const MAP_ART_H := float(WorldMapData.ART_H)
const FOAM_INTERVAL := 0.55

const BRUSH_TOOLS: Array[Dictionary] = [
	{"id": -1, "label": "Pan", "color": Color("#8aa4cc"), "tip": "Pan / Inspect (drag to move)"},
	{"id": WorldMapData.Terrain.DEEP_OCEAN, "label": "Deep", "color": Color("#153b6b"), "tip": "Sculpt Deep Ocean"},
	{"id": WorldMapData.Terrain.SHALLOW_WATER, "label": "Water", "color": Color("#3485bd"), "tip": "Sculpt Shallow Water"},
	{"id": WorldMapData.Terrain.SAND, "label": "Sand", "color": Color("#e0c178"), "tip": "Sculpt Beach / Sand"},
	{"id": WorldMapData.Terrain.PLAINS, "label": "Grass", "color": Color("#58ab49"), "tip": "Sculpt Grassland"},
	{"id": WorldMapData.Terrain.FOREST_FLOOR, "label": "Forest", "color": Color("#265c31"), "tip": "Grow Forest & Trees"},
	{"id": WorldMapData.Terrain.HILLS, "label": "Hills", "color": Color("#758391"), "tip": "Raise Hills"},
	{"id": WorldMapData.Terrain.MOUNTAIN, "label": "Mtn", "color": Color("#404954"), "tip": "Raise Mountain Ridges"},
	{"id": WorldMapData.Terrain.SNOW, "label": "Snow", "color": Color("#f0f7fc"), "tip": "Sculpt Snow / Glacier"},
	{"id": WorldMapData.Terrain.OASIS_WATER, "label": "Oasis", "color": Color("#2ea8ad"), "tip": "Create Oasis Spring"},
]

var active_world: WorldData
var _renderer: WorldMapRenderer = WorldMapRenderer.new()
var _zoom_index: int = 0
var _map_zoom: float = 2.0
var _map_pan: Vector2 = Vector2.ZERO
var _is_panning: bool = false
var _is_painting: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO
var _last_paint_cell: Vector2i = Vector2i(-999, -999)
var _hover_cell: Vector2i = Vector2i(-1, -1)

var _selected_tool: int = -1  # -1 = Pan, otherwise WorldMapData.Terrain value
var _brush_size_idx: int = 0
var _foam_timer: float = 0.0
var _foam_phase: bool = false
var _tool_buttons: Dictionary = {}

@onready var background_tint: ColorRect = $BackgroundTint
@onready var brush_list: VBoxContainer = $TerrainRail/VBoxContainer/BrushList
@onready var size_small_btn: Button = $TerrainRail/VBoxContainer/SizeRow/SizeSmallButton
@onready var size_med_btn: Button = $TerrainRail/VBoxContainer/SizeRow/SizeMedButton
@onready var size_large_btn: Button = $TerrainRail/VBoxContainer/SizeRow/SizeLargeButton
@onready var brush_cost_label: Label = $TerrainRail/VBoxContainer/BrushCostLabel

@onready var map_viewport: Control = $MapViewport
@onready var map_root: Node2D = $MapViewport/MapRoot
@onready var terrain_sprite: Sprite2D = $MapViewport/MapRoot/TerrainSprite
@onready var foam_sprite: Sprite2D = $MapViewport/MapRoot/FoamSprite
@onready var props_sprite: Sprite2D = $MapViewport/MapRoot/PropsSprite
@onready var brush_cursor: Node2D = $MapViewport/MapRoot/BrushCursor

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
	map_viewport.mouse_exited.connect(_on_map_mouse_exited)
	map_viewport.resized.connect(_apply_map_transform)

	size_small_btn.pressed.connect(func() -> void: set_brush_size(0))
	size_med_btn.pressed.connect(func() -> void: set_brush_size(1))
	size_large_btn.pressed.connect(func() -> void: set_brush_size(2))

	brush_cursor.draw.connect(_on_draw_brush_cursor)
	terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foam_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	props_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_build_brush_buttons()
	select_brush_tool(-1)
	set_brush_size(0)


func _process(delta: float) -> void:
	if not visible or _renderer.foam_texture_a == null:
		return
	_foam_timer += delta
	if _foam_timer >= FOAM_INTERVAL:
		_foam_timer = 0.0
		_foam_phase = not _foam_phase
		foam_sprite.texture = _renderer.foam_texture_b if _foam_phase else _renderer.foam_texture_a


func display_world(data: WorldData) -> void:
	active_world = data
	if data == null:
		return

	var tint := data.atmosphere_color.darkened(0.86)
	tint.a = 1.0
	background_tint.color = tint

	if data.map_data == null:
		var md := WorldMapData.new()
		md.generate(data.surface_seed, data.environment_type)
		data.map_data = md

	_renderer.render_all(data.map_data)
	terrain_sprite.texture = _renderer.terrain_texture
	foam_sprite.texture = _renderer.foam_texture_a
	props_sprite.texture = _renderer.props_texture
	_foam_phase = false
	_foam_timer = 0.0

	update_world_labels(data)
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


func get_rendered_cell_count() -> int:
	if active_world == null or active_world.map_data == null:
		return 0
	return active_world.map_data.terrain.size()


func get_renderer_images() -> Dictionary:
	return {
		"terrain": _renderer.terrain_image,
		"foam_a": _renderer.foam_image_a,
		"props": _renderer.props_image,
	}


func select_brush_tool(tool_id: int) -> void:
	_selected_tool = tool_id
	for id_key in _tool_buttons.keys():
		var btn: Button = _tool_buttons[id_key]
		btn.button_pressed = (int(id_key) == tool_id)
	_update_cost_label(false)
	brush_cursor.queue_redraw()


func set_brush_size(idx: int) -> void:
	_brush_size_idx = clampi(idx, 0, WorldMapData.BRUSH_RADII.size() - 1)
	size_small_btn.button_pressed = (_brush_size_idx == 0)
	size_med_btn.button_pressed = (_brush_size_idx == 1)
	size_large_btn.button_pressed = (_brush_size_idx == 2)
	_update_cost_label(false)
	brush_cursor.queue_redraw()


func apply_brush_at_cell(cx: int, cy: int) -> bool:
	if active_world == null or active_world.map_data == null or _selected_tool < 0:
		return false
	if not active_world.map_data.in_bounds(cx, cy):
		return false

	var cost := WorldMapData.BRUSH_COSTS[_brush_size_idx]
	if not ResourceManager.can_afford(cost):
		_update_cost_label(true)
		return false

	var radius := WorldMapData.BRUSH_RADII[_brush_size_idx]
	var res: Dictionary = active_world.map_data.paint_circle(cx, cy, radius, _selected_tool)
	var changed: int = int(res.get("changed", 0))
	if changed <= 0:
		return false

	var label_name := _get_tool_label(_selected_tool)
	ResourceManager.spend_energy(cost, "Sculpted %s (%s)" % [label_name, active_world.world_name])
	_apply_terrain_resource_nudge(active_world, _selected_tool, changed)
	_renderer.render_dirty_rect(active_world.map_data, res["dirty"])
	update_world_labels(active_world)
	_update_cost_label(false)
	return true


func reset_map_view() -> void:
	_map_pan = Vector2.ZERO
	_zoom_index = 0
	_map_zoom = float(ZOOM_LEVELS[_zoom_index])
	_apply_map_transform()


func _build_brush_buttons() -> void:
	for child in brush_list.get_children():
		child.queue_free()
	_tool_buttons.clear()

	for entry in BRUSH_TOOLS:
		var tool_id: int = int(entry["id"])
		var btn := Button.new()
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(0, 31)
		btn.tooltip_text = String(entry["tip"])
		btn.clip_text = false

		var sb_normal := StyleBoxFlat.new()
		sb_normal.bg_color = Color(0.11, 0.14, 0.22, 1.0)
		sb_normal.border_color = Color(0.28, 0.38, 0.56, 0.9)
		sb_normal.set_border_width_all(1)
		sb_normal.set_corner_radius_all(4)
		sb_normal.set_content_margin_all(2.0)

		var sb_active := StyleBoxFlat.new()
		sb_active.bg_color = Color(0.20, 0.32, 0.48, 1.0)
		sb_active.border_color = Color(0.96, 0.84, 0.44, 1.0)
		sb_active.set_border_width_all(1)
		sb_active.set_corner_radius_all(4)
		sb_active.set_content_margin_all(2.0)

		btn.add_theme_stylebox_override("normal", sb_normal)
		btn.add_theme_stylebox_override("hover", sb_active)
		btn.add_theme_stylebox_override("pressed", sb_active)
		btn.add_theme_stylebox_override("focus", sb_active)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		hbox.add_theme_constant_override("separation", 5)
		hbox.offset_left = 5
		hbox.offset_right = -4

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(10, 10)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = entry["color"]
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(swatch)

		var lbl := Label.new()
		lbl.text = String(entry["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(lbl)

		btn.add_child(hbox)
		var captured_id := tool_id
		btn.pressed.connect(func() -> void: select_brush_tool(captured_id))
		brush_list.add_child(btn)
		_tool_buttons[tool_id] = btn


func _update_cost_label(insufficient: bool) -> void:
	if _selected_tool < 0:
		brush_cost_label.text = "Pan"
		brush_cost_label.add_theme_color_override("font_color", Color(0.68, 0.8, 0.96, 1.0))
		return
	var cost := WorldMapData.BRUSH_COSTS[_brush_size_idx]
	if insufficient or not ResourceManager.can_afford(cost):
		brush_cost_label.text = "Need %.0fE" % cost
		brush_cost_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
	else:
		brush_cost_label.text = "%.0f E" % cost
		brush_cost_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))


func _get_tool_label(tool_id: int) -> String:
	for entry in BRUSH_TOOLS:
		if int(entry["id"]) == tool_id:
			return String(entry["label"])
	return "Terrain"


func _apply_terrain_resource_nudge(data: WorldData, tool_id: int, changed: int) -> void:
	var gain := clampf(float(changed) * 0.15, 0.5, 4.0)
	match tool_id:
		WorldMapData.Terrain.FOREST_FLOOR, WorldMapData.Terrain.PLAINS:
			_nudge_resource(data, "food", gain)
			_nudge_resource(data, "biological", gain * 0.8)
		WorldMapData.Terrain.SHALLOW_WATER, WorldMapData.Terrain.DEEP_OCEAN, WorldMapData.Terrain.OASIS_WATER:
			_nudge_resource(data, "water", gain)
		WorldMapData.Terrain.MOUNTAIN, WorldMapData.Terrain.HILLS:
			_nudge_resource(data, "minerals", gain)


func _nudge_resource(data: WorldData, key: String, gain: float) -> void:
	var cap := ResourceManager.get_world_resource_cap(data, key)
	var cur := float(data.resources.get(key, 0.0))
	var updated := minf(cap, cur + gain)
	data.resources[key] = roundf(updated * 10.0) / 10.0


func _format_res(data: WorldData, key: String) -> String:
	var val := float(data.resources.get(key, 0.0))
	var d := float(data.last_resource_deltas.get(key, 0.0))
	var cap := ResourceManager.get_world_resource_cap(data, key)
	if val >= cap - 0.05:
		return "%.0f (MAX)" % val
	if d > 0.0:
		return "%.0f (+%.1f)" % [val, d]
	return "%.0f" % val


func _step_zoom(delta_idx: int) -> void:
	_zoom_index = clampi(_zoom_index + delta_idx, 0, ZOOM_LEVELS.size() - 1)
	_map_zoom = float(ZOOM_LEVELS[_zoom_index])
	_apply_map_transform()


func _apply_map_transform() -> void:
	var vp := map_viewport.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(900.0, 574.0)
	var max_pan_x := MAP_ART_W * 0.45 * _map_zoom
	var max_pan_y := MAP_ART_H * 0.45 * _map_zoom
	_map_pan.x = clampf(_map_pan.x, -max_pan_x, max_pan_x)
	_map_pan.y = clampf(_map_pan.y, -max_pan_y, max_pan_y)

	var map_size := Vector2(MAP_ART_W, MAP_ART_H) * _map_zoom
	var base_origin := (vp - map_size) * 0.5
	map_root.scale = Vector2(_map_zoom, _map_zoom)
	map_root.position = (base_origin + _map_pan).round()
	var display_pct := int(round((_map_zoom / float(ZOOM_LEVELS[0])) * 100.0))
	map_zoom_label.text = "%d%%" % display_pct
	brush_cursor.queue_redraw()


func _viewport_pos_to_cell(vp_pos: Vector2) -> Vector2i:
	var local_art := (vp_pos - map_root.position) / _map_zoom
	return Vector2i(int(floor(local_art.x / WorldMapData.CELL_PX)), int(floor(local_art.y / WorldMapData.CELL_PX)))


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_step_zoom(1)
			map_viewport.accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_step_zoom(-1)
			map_viewport.accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = mb.pressed
			_last_drag_pos = mb.position
			map_viewport.accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if _selected_tool >= 0:
				_is_painting = mb.pressed
				if mb.pressed:
					var cell := _viewport_pos_to_cell(mb.position)
					_hover_cell = cell
					_last_paint_cell = cell
					apply_brush_at_cell(cell.x, cell.y)
				else:
					_last_paint_cell = Vector2i(-999, -999)
				brush_cursor.queue_redraw()
			else:
				_is_panning = mb.pressed
				_last_drag_pos = mb.position
			map_viewport.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hover_cell = _viewport_pos_to_cell(mm.position)
		if _is_panning:
			_map_pan += mm.position - _last_drag_pos
			_last_drag_pos = mm.position
			_apply_map_transform()
			map_viewport.accept_event()
		elif _is_painting and _selected_tool >= 0:
			var step_min := maxi(1, WorldMapData.BRUSH_RADII[_brush_size_idx] / 2)
			if _hover_cell.distance_to(_last_paint_cell) >= float(step_min):
				_last_paint_cell = _hover_cell
				apply_brush_at_cell(_hover_cell.x, _hover_cell.y)
			map_viewport.accept_event()
		brush_cursor.queue_redraw()


func _on_map_mouse_exited() -> void:
	_hover_cell = Vector2i(-1, -1)
	_is_painting = false
	brush_cursor.queue_redraw()


func _on_draw_brush_cursor() -> void:
	if _selected_tool < 0 or active_world == null or active_world.map_data == null:
		return
	if not active_world.map_data.in_bounds(_hover_cell.x, _hover_cell.y):
		return
	var r_art := float(WorldMapData.BRUSH_RADII[_brush_size_idx] * WorldMapData.CELL_PX) + 1.0
	var center := Vector2(
		(float(_hover_cell.x) + 0.5) * WorldMapData.CELL_PX,
		(float(_hover_cell.y) + 0.5) * WorldMapData.CELL_PX
	)
	var affordable := ResourceManager.can_afford(WorldMapData.BRUSH_COSTS[_brush_size_idx])
	var col := Color(0.96, 0.90, 0.55, 0.92) if affordable else Color(0.98, 0.45, 0.42, 0.92)
	brush_cursor.draw_arc(center, r_art, 0.0, TAU, 24, col, 1.0 / _map_zoom * 1.6, false)


func _on_return_pressed() -> void:
	return_to_void_requested.emit()
