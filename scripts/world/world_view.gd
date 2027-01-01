extends Control

## Dedicated World View displaying a WorldBox-inspired layered pixel-art surface map
## (Classic 224x136 up to Titanic 512x320 logical cells) with animated surf foam, Y-sorted props,
## fit/integer zoom, interactive minimap, keyboard/drag pan, and energy-gated tools.

signal return_to_void_requested
signal create_species_requested(world: WorldData)
signal inspect_species_requested(world: WorldData)
signal inspect_civs_requested(world: WorldData)
signal open_divine_upgrades_requested

const FOAM_INTERVAL := 0.55
const KEY_PAN_SPEED := 420.0
const MINIMAP_W := 168.0
const MINIMAP_H := 105.0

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
var _map_art_w: float = float(WorldMapData.ART_W)
var _map_art_h: float = float(WorldMapData.ART_H)
var _zoom_steps: Array[float] = [1.0, 2.0, 3.0, 4.0]
var _zoom_index: int = 0
var _map_zoom: float = 1.0
var _map_pan: Vector2 = Vector2.ZERO
var _is_panning: bool = false
var _is_painting: bool = false
var _is_minimap_dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO
var _last_paint_cell: Vector2i = Vector2i(-999, -999)
var _hover_cell: Vector2i = Vector2i(-1, -1)
var minimap_panel: PanelContainer = null
var _minimap_header: Label = null
var _minimap_canvas: Control = null

enum RailMode {
	LAND = 0,
	LIFE = 1,
	CURSE = 2,
	BLESS = 3,
}

var _rail_mode: int = RailMode.LAND
var _selected_tool: int = -1  # -1 = Pan, otherwise WorldMapData.Terrain value
var _selected_species_id: String = ""
var _selected_fauna_name: String = ""
var _selected_disaster: String = ""
var _selected_power: String = ""
var _bless_flash_color: Color = Color(1, 1, 1, 0)
var _bless_flash_alpha: float = 0.0
var _bless_status_text: String = ""
var _bless_status_timer: float = 0.0
var _trauma: float = 0.0
var _shake_last_usec: int = 0
var _shake_t: float = 0.0
var _shake_offset: Vector2 = Vector2.ZERO
var _last_seen_eras: Dictionary = {}
var _brush_size_idx: int = 0
var _foam_timer: float = 0.0
var _foam_phase: bool = false
var _tool_buttons: Dictionary = {}

@onready var background_tint: ColorRect = $BackgroundTint
@onready var mode_land_btn: Button = $TerrainRail/VBoxContainer/ModeRow/ModeLandButton
@onready var mode_life_btn: Button = $TerrainRail/VBoxContainer/ModeRow/ModeLifeButton
@onready var mode_curse_btn: Button = $TerrainRail/VBoxContainer/ModeRow/ModeCurseButton
@onready var mode_bless_btn: Button = $TerrainRail/VBoxContainer/ModeRow/ModeBlessButton
@onready var rail_header: Label = $TerrainRail/VBoxContainer/RailHeader
@onready var brush_list: VBoxContainer = $TerrainRail/VBoxContainer/BrushScroll/BrushList
@onready var size_header: Label = $TerrainRail/VBoxContainer/SizeHeader
@onready var size_row: HBoxContainer = $TerrainRail/VBoxContainer/SizeRow
@onready var size_small_btn: Button = $TerrainRail/VBoxContainer/SizeRow/SizeSmallButton
@onready var size_med_btn: Button = $TerrainRail/VBoxContainer/SizeRow/SizeMedButton
@onready var size_large_btn: Button = $TerrainRail/VBoxContainer/SizeRow/SizeLargeButton
@onready var brush_cost_label: Label = $TerrainRail/VBoxContainer/BrushCostLabel

@onready var map_viewport: Control = $MapViewport
@onready var map_root: Node2D = $MapViewport/MapRoot
@onready var terrain_sprite: Sprite2D = $MapViewport/MapRoot/TerrainSprite
@onready var foam_sprite: Sprite2D = $MapViewport/MapRoot/FoamSprite
@onready var props_sprite: Sprite2D = $MapViewport/MapRoot/PropsSprite
@onready var civ_overlay: CivilizationOverlay = $MapViewport/MapRoot/CivilizationOverlay
@onready var creature_overlay: CreatureOverlay = $MapViewport/MapRoot/CreatureOverlay
@onready var ambient_overlay: WorldAmbientOverlay = $MapViewport/MapRoot/WorldAmbientOverlay
@onready var brush_cursor: Node2D = $MapViewport/MapRoot/BrushCursor
@onready var disaster_tint: ColorRect = $MapViewport/DisasterTint
@onready var fx_overlay: WorldFxOverlay = $MapViewport/WorldFxOverlay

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
@onready var note_label: Label = $InfoCard/VBoxContainer/NoteLabel
@onready var civs_button: Button = $InfoCard/VBoxContainer/ActionRow/CivsButton
@onready var species_button: Button = $InfoCard/VBoxContainer/ActionRow/SpeciesButton
@onready var return_button: Button = $InfoCard/VBoxContainer/ActionRow/ReturnButton


func _ready() -> void:
	UIStyles.apply_accent_button(civs_button, Color("#f0c44e"), 6.0, 5.0)
	UIStyles.apply_accent_button(species_button, Color("#68e094"), 6.0, 5.0)
	UIStyles.apply_accent_button(mode_land_btn, Color("#c89e5e"), 2.0, 2.0)
	UIStyles.apply_accent_button(mode_life_btn, Color("#6ee098"), 2.0, 2.0)
	UIStyles.apply_accent_button(mode_curse_btn, Color("#f0544e"), 2.0, 2.0)
	UIStyles.apply_accent_button(mode_bless_btn, Color("#f6d658"), 2.0, 2.0)
	for b in [civs_button, species_button, return_button, zoom_out_button, zoom_in_button, reset_map_button, mode_land_btn, mode_life_btn, mode_curse_btn, mode_bless_btn]:
		UIStyles.wire_button_motion(b)
	_build_era_banner()
	_build_minimap()
	return_button.pressed.connect(_on_return_pressed)
	civs_button.pressed.connect(func() -> void:
		if active_world != null:
			inspect_civs_requested.emit(active_world)
	)
	species_button.pressed.connect(func() -> void:
		if active_world != null:
			inspect_species_requested.emit(active_world)
	)
	mode_land_btn.pressed.connect(func() -> void: set_rail_mode(RailMode.LAND))
	mode_life_btn.pressed.connect(func() -> void: set_rail_mode(RailMode.LIFE))
	mode_curse_btn.pressed.connect(func() -> void: set_rail_mode(RailMode.CURSE))
	mode_bless_btn.pressed.connect(func() -> void: set_rail_mode(RailMode.BLESS))
	zoom_out_button.pressed.connect(func() -> void: _step_zoom(-1))
	zoom_in_button.pressed.connect(func() -> void: _step_zoom(1))
	reset_map_button.pressed.connect(reset_map_view)
	map_viewport.gui_input.connect(_on_map_gui_input)
	map_viewport.mouse_exited.connect(_on_map_mouse_exited)
	map_viewport.resized.connect(func() -> void:
		_rebuild_zoom_steps(false)
		_apply_map_transform()
	)

	size_small_btn.pressed.connect(func() -> void: set_brush_size(0))
	size_med_btn.pressed.connect(func() -> void: set_brush_size(1))
	size_large_btn.pressed.connect(func() -> void: set_brush_size(2))

	brush_cursor.draw.connect(_on_draw_brush_cursor)
	terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foam_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	props_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	WorldManager.species_changed.connect(func(wid: String) -> void:
		if visible and active_world != null and active_world.world_id == wid:
			creature_overlay.sync_with_world()
			update_world_labels(active_world)
			if _rail_mode == RailMode.LIFE:
				_build_life_buttons()
	)
	SimulationManager.divine_state_changed.connect(func() -> void:
		if visible and _rail_mode == RailMode.BLESS:
			var prev := _selected_power
			_build_bless_buttons()
			if not prev.is_empty():
				select_divine_power(prev)
	)

	set_rail_mode(RailMode.LAND)
	set_brush_size(0)


func _process(delta: float) -> void:
	if not visible:
		return
	if _renderer.foam_texture_a != null:
		_foam_timer += delta
		if _foam_timer >= FOAM_INTERVAL:
			_foam_timer = 0.0
			_foam_phase = not _foam_phase
			foam_sprite.texture = _renderer.foam_texture_b if _foam_phase else _renderer.foam_texture_a
	if _bless_flash_alpha > 0.0:
		_bless_flash_alpha = maxf(0.0, _bless_flash_alpha - delta * 0.42)
		_refresh_tint_overlay()
	if _bless_status_timer > 0.0:
		_bless_status_timer = maxf(0.0, _bless_status_timer - delta)
		if _bless_status_timer <= 0.0 and active_world != null:
			_bless_status_text = ""
			_refresh_note_label(active_world)
	if _trauma > 0.0:
		var now_u := Time.get_ticks_usec()
		var real_dt := clampf(float(now_u - _shake_last_usec) / 1000000.0, 0.0, 0.08)
		_shake_last_usec = now_u
		_trauma = maxf(0.0, _trauma - real_dt * 1.6)
		var strength := 0.0 if SettingsManager.reduce_motion else (_trauma * _trauma)
		_shake_t += real_dt * 34.0
		_shake_offset = Vector2(sin(_shake_t * 1.7), sin(_shake_t * 2.3)) * (9.0 * strength)
		_apply_map_transform()
	elif _shake_offset != Vector2.ZERO:
		_shake_offset = Vector2.ZERO
		_apply_map_transform()

	# Smooth keyboard pan (WASD / Arrow keys) when no text input is focused
	var focus_owner := get_viewport().gui_get_focus_owner()
	if not (focus_owner is LineEdit or focus_owner is TextEdit):
		var pan_dir := Vector2.ZERO
		if Input.is_action_pressed("camera_pan_left"):
			pan_dir.x += 1.0
		if Input.is_action_pressed("camera_pan_right"):
			pan_dir.x -= 1.0
		if Input.is_action_pressed("camera_pan_up"):
			pan_dir.y += 1.0
		if Input.is_action_pressed("camera_pan_down"):
			pan_dir.y -= 1.0
		if pan_dir != Vector2.ZERO:
			_map_pan += pan_dir.normalized() * KEY_PAN_SPEED * delta
			_apply_map_transform()

	if minimap_panel != null and minimap_panel.visible and _minimap_canvas != null and active_world != null and not active_world.civilizations.is_empty():
		_minimap_canvas.queue_redraw()


func display_world(data: WorldData) -> void:
	active_world = data
	if data == null:
		return

	var tint := data.atmosphere_color.darkened(0.86)
	tint.a = 1.0
	background_tint.color = tint

	if data.map_data == null:
		var md := WorldMapData.new()
		md.generate(data.surface_seed, data.environment_type, data.map_size_preset)
		data.map_data = md

	_map_art_w = float(data.map_data.get_art_w())
	_map_art_h = float(data.map_data.get_art_h())
	_renderer.render_all(data.map_data)
	terrain_sprite.texture = _renderer.terrain_texture
	foam_sprite.texture = _renderer.foam_texture_a
	props_sprite.texture = _renderer.props_texture
	_foam_phase = false
	_foam_timer = 0.0
	if _minimap_header != null:
		_minimap_header.text = "%s • %d×%d" % [data.map_size_preset.to_upper(), data.map_data.map_w, data.map_data.map_h]

	civ_overlay.bind_world(data)
	creature_overlay.bind_world(data)
	ambient_overlay.bind_world(data)
	fx_overlay.bind_world(data)
	_last_seen_eras.clear()
	if _era_banner_tween != null and _era_banner_tween.is_valid():
		_era_banner_tween.kill()
	if _era_banner != null:
		_era_banner.visible = false
	for c in data.civilizations:
		if c != null:
			_last_seen_eras[c.civ_id] = c.era
	_selected_species_id = ""
	if _rail_mode == RailMode.LIFE:
		_build_life_buttons()
	update_world_labels(data)
	reset_map_view()


func update_world_labels(data: WorldData) -> void:
	if data == null:
		return
	title_label.text = data.world_name
	status_label.text = "Status: %s" % data.development_status
	status_label.add_theme_color_override("font_color", UIStyles.get_status_color(data.development_status))
	UIStyles.apply_card_accent($InfoCard as PanelContainer, data.atmosphere_color, true, 14.0, 12.0)
	env_label.text = data.environment_type
	desc_label.text = data.description
	temp_value.text = "%.0f°C" % data.get_effective_temperature_c()
	water_value.text = data.water_label
	fertility_value.text = data.fertility_label
	var dims := data.get_map_dims()
	size_value.text = "%d×%d" % [dims.x, dims.y]
	size_value.tooltip_text = "%s world — %d×%d cells (planet radius %d u)" % [data.map_size_preset, dims.x, dims.y, int(round(data.radius))]
	age_value.text = "%d yr" % data.world_age
	var cap := PopulationSystem.get_world_carrying_capacity(data)
	pop_value.text = "%d / %d" % [data.population, cap]
	pop_value.tooltip_text = "Population / Soft Carrying Capacity (hard ceiling %d)" % int(round(float(cap) * 1.25))
	seed_value.text = str(data.surface_seed)
	food_value.text = _format_res(data, "food")
	water_res_value.text = _format_res(data, "water")
	minerals_value.text = _format_res(data, "minerals")
	bio_value.text = _format_res(data, "biological")
	_refresh_tint_overlay()
	_refresh_note_label(data)
	if data.civ_map_dirty:
		civ_overlay.rebuild_territory()
	civ_overlay.queue_redraw()
	creature_overlay.sync_with_world()
	if _rail_mode == RailMode.LIFE:
		_refresh_life_counts()
	for c in data.civilizations:
		if c == null or c.collapsed:
			continue
		var prev_e := int(_last_seen_eras.get(c.civ_id, c.era))
		if c.era > prev_e:
			fx_overlay.spawn_float_text(_cell_to_viewport_pos(c.capital_cell), "ERA %d: %s!" % [c.era, c.get_era_name().to_upper()], Color("#f6dc74"))
			_show_era_banner(c)
			add_shake(0.28)
			if has_node("/root/AudioManager"):
				AudioManager.play_milestone()
		_last_seen_eras[c.civ_id] = c.era


var _era_banner: PanelContainer = null
var _era_banner_lbl: Label = null
var _era_banner_tween: Tween = null


func _build_minimap() -> void:
	if minimap_panel != null:
		return
	minimap_panel = PanelContainer.new()
	minimap_panel.name = "MinimapPanel"
	minimap_panel.visible = false
	minimap_panel.anchor_left = 1.0
	minimap_panel.anchor_right = 1.0
	minimap_panel.anchor_top = 1.0
	minimap_panel.anchor_bottom = 1.0
	minimap_panel.offset_left = -(MINIMAP_W + 14.0)
	minimap_panel.offset_right = -10.0
	minimap_panel.offset_top = -(MINIMAP_H + 34.0)
	minimap_panel.offset_bottom = -10.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.075, 0.08, 0.94)
	sb.border_color = Color(0.76, 0.59, 0.30, 0.95)
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 6.0
	minimap_panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	minimap_panel.add_child(vbox)

	_minimap_header = Label.new()
	_minimap_header.text = "MAP"
	_minimap_header.add_theme_font_size_override("font_size", 11)
	_minimap_header.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48, 0.95))
	_minimap_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_minimap_header)

	_minimap_canvas = Control.new()
	_minimap_canvas.name = "MinimapCanvas"
	_minimap_canvas.custom_minimum_size = Vector2(MINIMAP_W, MINIMAP_H)
	_minimap_canvas.tooltip_text = "Click or drag to jump camera"
	_minimap_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_minimap_canvas.draw.connect(_on_draw_minimap)
	_minimap_canvas.gui_input.connect(_on_minimap_gui_input)
	vbox.add_child(_minimap_canvas)
	map_viewport.add_child(minimap_panel)


func _refresh_minimap_visibility() -> void:
	if minimap_panel == null:
		return
	var is_big_map := active_world != null and active_world.map_data != null and active_world.map_data.map_w > WorldMapData.MAP_W
	var is_zoomed := _map_zoom > _compute_fit_zoom() + 0.05
	minimap_panel.visible = (active_world != null and (is_big_map or is_zoomed))
	if minimap_panel.visible and _minimap_canvas != null:
		_minimap_canvas.queue_redraw()


func _on_draw_minimap() -> void:
	if _minimap_canvas == null or _renderer.minimap_texture == null or active_world == null or active_world.map_data == null:
		return
	var sz := _minimap_canvas.size
	if sz.x <= 2.0 or sz.y <= 2.0:
		return
	_minimap_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.08, 0.14, 1.0))
	_minimap_canvas.draw_texture_rect(_renderer.minimap_texture, Rect2(Vector2.ZERO, sz), false)

	# Draw kingdoms: minor settlements & capitals
	var mw := float(active_world.map_data.map_w)
	var mh := float(active_world.map_data.map_h)
	for civ in active_world.civilizations:
		if civ == null or civ.collapsed:
			continue
		var ccol := civ.banner_color.lightened(0.25)
		for s_i in range(1, civ.settlements.size()):
			var sc: Vector2i = civ.settlements[s_i]
			var sx := (float(sc.x) / mw) * sz.x
			var sy := (float(sc.y) / mh) * sz.y
			_minimap_canvas.draw_rect(Rect2(sx - 1.0, sy - 1.0, 2.5, 2.5), ccol)
		var cx := (float(civ.capital_cell.x) / mw) * sz.x
		var cy := (float(civ.capital_cell.y) / mh) * sz.y
		_minimap_canvas.draw_rect(Rect2(cx - 2.5, cy - 2.5, 5.0, 5.0), Color(0.06, 0.04, 0.04, 0.95))
		_minimap_canvas.draw_rect(Rect2(cx - 1.5, cy - 1.5, 3.0, 3.0), ccol)

	# Camera viewport indicator rectangle
	var vp := map_viewport.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(896.0, 574.0)
	var vis_pos := (-map_root.position) / _map_zoom
	var vis_sz := vp / _map_zoom
	var rx := clampf(vis_pos.x / _map_art_w, 0.0, 1.0) * sz.x
	var ry := clampf(vis_pos.y / _map_art_h, 0.0, 1.0) * sz.y
	var rw := clampf((vis_pos.x + vis_sz.x) / _map_art_w, 0.0, 1.0) * sz.x - rx
	var rh := clampf((vis_pos.y + vis_sz.y) / _map_art_h, 0.0, 1.0) * sz.y - ry
	_minimap_canvas.draw_rect(Rect2(rx, ry, maxf(4.0, rw), maxf(4.0, rh)), Color(0.98, 0.94, 0.72, 0.95), false, 1.5)


func _on_minimap_gui_input(event: InputEvent) -> void:
	if _minimap_canvas == null or active_world == null or active_world.map_data == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_minimap_dragging = mb.pressed
			if mb.pressed:
				_jump_camera_from_minimap(mb.position)
			_minimap_canvas.accept_event()
	elif event is InputEventMouseMotion and _is_minimap_dragging:
		_jump_camera_from_minimap((event as InputEventMouseMotion).position)
		_minimap_canvas.accept_event()


func _jump_camera_from_minimap(local_pos: Vector2) -> void:
	var sz := _minimap_canvas.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var u := clampf(local_pos.x / sz.x, 0.0, 1.0)
	var v := clampf(local_pos.y / sz.y, 0.0, 1.0)
	jump_camera_to_cell(Vector2i(int(round(u * float(active_world.map_data.map_w))), int(round(v * float(active_world.map_data.map_h)))))


func jump_camera_to_cell(cell: Vector2i) -> void:
	if active_world == null or active_world.map_data == null:
		return
	var target_art := Vector2(
		(float(clampi(cell.x, 0, active_world.map_data.map_w - 1)) + 0.5) * WorldMapData.CELL_PX,
		(float(clampi(cell.y, 0, active_world.map_data.map_h - 1)) + 0.5) * WorldMapData.CELL_PX
	)
	var center_art := Vector2(_map_art_w, _map_art_h) * 0.5
	_map_pan = (center_art - target_art) * _map_zoom
	_apply_map_transform()


func _build_era_banner() -> void:
	if _era_banner != null:
		return
	_era_banner = PanelContainer.new()
	_era_banner.name = "EraBanner"
	_era_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_era_banner.visible = false
	_era_banner.anchor_left = 0.5
	_era_banner.anchor_right = 0.5
	_era_banner.offset_left = -190.0
	_era_banner.offset_right = 190.0
	_era_banner.offset_top = -52.0
	_era_banner.offset_bottom = -10.0
	_era_banner_lbl = Label.new()
	_era_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_era_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_era_banner_lbl.add_theme_font_size_override("font_size", 14)
	_era_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_era_banner.add_child(_era_banner_lbl)
	map_viewport.add_child(_era_banner)


func _show_era_banner(civ: CivilizationData) -> void:
	if _era_banner == null or civ == null:
		return
	var ecol := UIStyles.get_era_color(civ.era)
	UIStyles.apply_card_accent(_era_banner, ecol, true, 16.0, 8.0)
	_era_banner_lbl.text = "ERA %d  •  %s  —  %s" % [civ.era, civ.get_era_name().to_upper(), civ.civ_name]
	_era_banner_lbl.add_theme_color_override("font_color", ecol.lightened(0.32))
	if _era_banner_tween != null and _era_banner_tween.is_valid():
		_era_banner_tween.kill()
	_era_banner.visible = true
	_era_banner.modulate.a = 0.0
	_era_banner.offset_top = -46.0
	_era_banner.offset_bottom = -4.0
	_era_banner_tween = create_tween()
	_era_banner_tween.tween_property(_era_banner, "offset_top", 12.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_era_banner_tween.parallel().tween_property(_era_banner, "offset_bottom", 54.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_era_banner_tween.parallel().tween_property(_era_banner, "modulate:a", 1.0, 0.18)
	_era_banner_tween.tween_interval(2.1)
	_era_banner_tween.tween_property(_era_banner, "offset_top", -46.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_era_banner_tween.parallel().tween_property(_era_banner, "offset_bottom", -4.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_era_banner_tween.parallel().tween_property(_era_banner, "modulate:a", 0.0, 0.22)
	_era_banner_tween.tween_callback(func() -> void: _era_banner.visible = false)


func _refresh_tint_overlay() -> void:
	if active_world == null:
		disaster_tint.color = Color(0, 0, 0, 0)
		return
	var base := EnvironmentSystem.get_primary_disaster_tint(active_world)
	if _bless_flash_alpha > 0.005:
		var fc := Color(_bless_flash_color.r, _bless_flash_color.g, _bless_flash_color.b, _bless_flash_alpha)
		disaster_tint.color = base.blend(fc)
	else:
		disaster_tint.color = base


func _refresh_note_label(data: WorldData) -> void:
	if _bless_status_timer > 0.0 and not _bless_status_text.is_empty():
		note_label.text = _bless_status_text
		note_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.50, 1.0))
		return
	var dis_summary := EnvironmentSystem.get_active_summary(data)
	if dis_summary.is_empty():
		var active_c := 0
		for c in data.civilizations:
			if c != null and not c.collapsed:
				active_c += 1
		note_label.text = ("Kingdoms: %d  •  Stable climate." % active_c) if active_c > 0 else "Calm skies • Shape & guide your world."
		note_label.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96, 0.92) if active_c > 0 else Color(0.54, 0.62, 0.76, 0.88))
	else:
		note_label.text = "Active: %s" % dis_summary
		note_label.add_theme_color_override("font_color", Color(0.98, 0.56, 0.50, 1.0))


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


func set_rail_mode(mode: int) -> void:
	_rail_mode = mode
	mode_land_btn.button_pressed = (mode == RailMode.LAND)
	mode_life_btn.button_pressed = (mode == RailMode.LIFE)
	mode_curse_btn.button_pressed = (mode == RailMode.CURSE)
	mode_bless_btn.button_pressed = (mode == RailMode.BLESS)
	_selected_tool = -1
	_selected_species_id = ""
	_selected_fauna_name = ""
	_selected_disaster = ""
	_selected_power = ""
	var show_size := (mode == RailMode.LAND or mode == RailMode.LIFE)
	size_header.visible = show_size
	size_row.visible = show_size
	if mode == RailMode.LAND:
		rail_header.text = "TERRAIN"
		size_header.text = "BRUSH"
		size_small_btn.tooltip_text = "Small Brush (1 Energy)"
		size_med_btn.tooltip_text = "Medium Brush (2 Energy)"
		size_large_btn.tooltip_text = "Large Brush (4 Energy)"
		_build_brush_buttons()
		select_brush_tool(-1)
	elif mode == RailMode.LIFE:
		rail_header.text = "LIFE / FAUNA"
		size_header.text = "DROP"
		size_small_btn.tooltip_text = "Drop +5 Race Pop"
		size_med_btn.tooltip_text = "Drop +10 Race Pop"
		size_large_btn.tooltip_text = "Drop +20 Race Pop"
		_build_life_buttons()
		_update_cost_label(false)
	elif mode == RailMode.CURSE:
		rail_header.text = "DISASTERS"
		_build_curse_buttons()
		_update_cost_label(false)
	else:
		rail_header.text = "DIVINE"
		_build_bless_buttons()
		_update_cost_label(false)
	brush_cursor.queue_redraw()


func select_divine_power(power_id: String) -> void:
	_selected_power = power_id
	for id_key in _tool_buttons.keys():
		var btn: Button = _tool_buttons[id_key]
		btn.button_pressed = (String(id_key) == power_id)
	_update_cost_label(false)
	brush_cursor.queue_redraw()


func select_fauna_brush(fauna_name: String) -> void:
	_selected_species_id = ""
	_selected_fauna_name = fauna_name
	for id_key in _tool_buttons.keys():
		var btn: Button = _tool_buttons[id_key]
		btn.button_pressed = (String(id_key) == "fauna:" + fauna_name)
	_update_cost_label(false)
	brush_cursor.queue_redraw()


func select_disaster_tool(kind: String) -> void:
	_selected_disaster = kind
	for id_key in _tool_buttons.keys():
		var btn: Button = _tool_buttons[id_key]
		btn.button_pressed = (String(id_key) == kind)
	_update_cost_label(false)
	brush_cursor.queue_redraw()


func select_species_brush(species_id: String) -> void:
	_selected_species_id = species_id
	_selected_fauna_name = ""
	for id_key in _tool_buttons.keys():
		var btn: Button = _tool_buttons[id_key]
		btn.button_pressed = (String(id_key) == species_id)
	_update_cost_label(false)
	brush_cursor.queue_redraw()


func select_brush_tool(tool_id: int) -> void:
	_selected_tool = tool_id
	for id_key in _tool_buttons.keys():
		var btn: Button = _tool_buttons[id_key]
		btn.button_pressed = (str(id_key) == str(tool_id))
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
	if active_world == null or active_world.map_data == null:
		return false
	if not active_world.map_data.in_bounds(cx, cy):
		return false

	if _rail_mode == RailMode.BLESS:
		if _selected_power.is_empty():
			return false
		var p_cost := DivinePowerSystem.get_cast_cost(_selected_power)
		if not ResourceManager.can_afford(p_cost):
			_update_cost_label(true)
			return false
		var b_res: Dictionary = WorldManager.cast_divine_power(active_world.world_id, _selected_power, Vector2i(cx, cy))
		if not bool(b_res.get("ok", false)):
			return false
		var b_dirty: Rect2i = b_res.get("dirty", Rect2i())
		if b_dirty.size.x > 0 and b_dirty.size.y > 0:
			_renderer.render_dirty_rect(active_world.map_data, b_dirty)
		var b_col: Color = b_res.get("color", Color("#f5d76e"))
		creature_overlay.spawn_bless_ring(Vector2i(cx, cy), b_col)
		if _selected_power == "rain_bless":
			fx_overlay.trigger_rain_burst(4.0)
		fx_overlay.spawn_float_text(_cell_to_viewport_pos(Vector2i(cx, cy)), DivinePowerSystem.get_label(_selected_power).to_upper() + "!", b_col.lightened(0.22))
		add_shake(0.24)
		_bless_flash_color = b_col
		_bless_flash_alpha = 0.24
		_bless_status_text = String(b_res.get("summary", ""))
		_bless_status_timer = 4.0
		creature_overlay.sync_with_world()
		update_world_labels(active_world)
		_update_cost_label(false)
		return true

	if _rail_mode == RailMode.CURSE:
		if _selected_disaster.is_empty():
			return false
		var d_cost := EnvironmentSystem.get_cost(_selected_disaster)
		if not ResourceManager.can_afford(d_cost):
			_update_cost_label(true)
			return false
		var d_res: Dictionary = WorldManager.trigger_disaster(active_world.world_id, _selected_disaster, Vector2i(cx, cy))
		if not bool(d_res.get("ok", false)):
			return false
		var dirty: Rect2i = d_res.get("dirty", Rect2i())
		if dirty.size.x > 0 and dirty.size.y > 0:
			_renderer.render_dirty_rect(active_world.map_data, dirty)
		var d_col: Color = EnvironmentSystem.DISASTER_DEFS[_selected_disaster]["color"]
		fx_overlay.spawn_float_text(_cell_to_viewport_pos(Vector2i(cx, cy)), EnvironmentSystem.get_label(_selected_disaster).to_upper() + "!", d_col.lightened(0.2))
		add_shake(0.55 if _selected_disaster in ["volcano", "flood"] else 0.30)
		creature_overlay.sync_with_world()
		update_world_labels(active_world)
		_update_cost_label(false)
		return true

	if _rail_mode == RailMode.LIFE:
		if not _selected_fauna_name.is_empty():
			var f_t := active_world.map_data.get_terrain(cx, cy)
			var f_aqua := _selected_fauna_name == "Crab"
			if f_aqua:
				if f_t == WorldMapData.Terrain.DEEP_OCEAN or f_t == WorldMapData.Terrain.MOUNTAIN or f_t == WorldMapData.Terrain.LAVA:
					return false
			elif WorldMapData.is_water(f_t) or f_t == WorldMapData.Terrain.MOUNTAIN or f_t == WorldMapData.Terrain.LAVA:
				return false
			var f_cost := float(SpeciesData.FAUNA_PRESETS[_selected_fauna_name]["creation_cost"])
			if not ResourceManager.can_afford(f_cost):
				_update_cost_label(true)
				return false
			var f_sp := WorldManager.spawn_fauna(active_world.world_id, _selected_fauna_name, Vector2i(cx, cy))
			if f_sp == null:
				return false
			fx_overlay.spawn_float_text(_cell_to_viewport_pos(Vector2i(cx, cy)), "+%s" % _selected_fauna_name, f_sp.color.lightened(0.25))
			add_shake(0.10)
			creature_overlay.sync_with_world()
			update_world_labels(active_world)
			_update_cost_label(false)
			return true

		if _selected_species_id.is_empty():
			return false
		var sp := active_world.get_species(_selected_species_id)
		if sp == null:
			return false
		var t := active_world.map_data.get_terrain(cx, cy)
		var aquatic := sp.preferred_env == "Ocean"
		if aquatic:
			if t == WorldMapData.Terrain.DEEP_OCEAN or t == WorldMapData.Terrain.MOUNTAIN or t == WorldMapData.Terrain.SNOW or t == WorldMapData.Terrain.LAVA:
				return false
		elif WorldMapData.is_water(t) or t == WorldMapData.Terrain.MOUNTAIN or t == WorldMapData.Terrain.SNOW or t == WorldMapData.Terrain.LAVA:
			return false
		var drop_cost := PopulationSystem.get_spawn_energy_cost(sp, _brush_size_idx)
		if not ResourceManager.can_afford(drop_cost):
			_update_cost_label(true)
			return false
		var spawned := WorldManager.spawn_species_population(active_world.world_id, sp.species_id, _brush_size_idx, Vector2i(cx, cy))
		if spawned <= 0:
			return false
		fx_overlay.spawn_float_text(_cell_to_viewport_pos(Vector2i(cx, cy)), "+%d %s" % [spawned, sp.species_name], sp.color.lightened(0.25))
		add_shake(0.12)
		creature_overlay.sync_with_world()
		update_world_labels(active_world)
		_update_cost_label(false)
		return true

	if _selected_tool < 0:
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
	_rebuild_zoom_steps(true)
	_zoom_index = 0
	_map_zoom = _zoom_steps[0]
	_apply_map_transform()


func _compute_fit_zoom() -> float:
	var vp := map_viewport.size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(896.0, 574.0)
	return clampf(minf(vp.x / maxf(1.0, _map_art_w), vp.y / maxf(1.0, _map_art_h)), 0.25, 1.0)


func _rebuild_zoom_steps(reset_idx: bool) -> void:
	var fit_z := _compute_fit_zoom()
	var next_steps: Array[float] = []
	if fit_z < 0.98:
		next_steps.append(fit_z)
		for z in [1.0, 2.0, 3.0]:
			next_steps.append(z)
	else:
		next_steps = [1.0, 2.0, 3.0, 4.0]
	_zoom_steps = next_steps
	if reset_idx:
		_zoom_index = 0
		_map_zoom = _zoom_steps[0]
	else:
		_zoom_index = clampi(_zoom_index, 0, _zoom_steps.size() - 1)
		_map_zoom = _zoom_steps[_zoom_index]


func _make_rail_btn(label_txt: String, swatch_col: Color, tip: String, has_swatch: bool = true) -> Button:
	var btn := Button.new()
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(0, 30)
	btn.tooltip_text = tip
	btn.clip_text = false

	var sb_normal := StyleBoxFlat.new()
	sb_normal.bg_color = Color(0.095, 0.12, 0.185, 1.0)
	sb_normal.border_color = Color(0.34, 0.40, 0.52, 0.9)
	sb_normal.set_border_width_all(1)
	sb_normal.set_corner_radius_all(2)
	sb_normal.set_content_margin_all(2.0)

	var sb_active := StyleBoxFlat.new()
	sb_active.bg_color = Color(0.22, 0.19, 0.11, 1.0)
	sb_active.border_color = Color(0.95, 0.80, 0.42, 1.0)
	sb_active.set_border_width_all(1)
	sb_active.border_width_top = 2
	sb_active.set_corner_radius_all(2)
	sb_active.set_content_margin_all(2.0)

	btn.add_theme_stylebox_override("normal", sb_normal)
	btn.add_theme_stylebox_override("hover", sb_active)
	btn.add_theme_stylebox_override("pressed", sb_active)
	btn.add_theme_stylebox_override("focus", sb_active)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 4)
	hbox.offset_left = 5
	hbox.offset_right = -4

	if has_swatch:
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(10, 10)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = swatch_col
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(swatch)

	var lbl := Label.new()
	lbl.name = "Lbl"
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if has_swatch else HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.clip_text = true
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)

	btn.add_child(hbox)
	return btn


func _build_brush_buttons() -> void:
	for child in brush_list.get_children():
		child.queue_free()
	_tool_buttons.clear()

	for entry in BRUSH_TOOLS:
		var tool_id: int = int(entry["id"])
		var btn := _make_rail_btn(String(entry["label"]), entry["color"], String(entry["tip"]), true)
		var captured_id := tool_id
		btn.pressed.connect(func() -> void: select_brush_tool(captured_id))
		brush_list.add_child(btn)
		_tool_buttons[tool_id] = btn


func _build_life_buttons() -> void:
	for child in brush_list.get_children():
		child.queue_free()
	_tool_buttons.clear()

	var pan_btn := _make_rail_btn("Pan", Color("#8aa4cc"), "Pan / Inspect", true)
	pan_btn.custom_minimum_size = Vector2(0, 26)
	pan_btn.pressed.connect(func() -> void: select_species_brush(""))
	brush_list.add_child(pan_btn)
	_tool_buttons[""] = pan_btn

	var new_btn := _make_rail_btn("+ Race", Color("#f5d76e"), "Create a New Sentient Race", false)
	new_btn.custom_minimum_size = Vector2(0, 26)
	new_btn.toggle_mode = false
	new_btn.pressed.connect(func() -> void:
		if active_world != null:
			create_species_requested.emit(active_world)
	)
	brush_list.add_child(new_btn)

	if active_world != null:
		for sp in active_world.species:
			if sp == null or not sp.is_sentient_race:
				continue
			var btn := _make_rail_btn(sp.species_name, sp.color, "Spawn %s (Pop %d)" % [sp.species_name, sp.population], true)
			btn.custom_minimum_size = Vector2(0, 26)
			var cap_id := sp.species_id
			btn.pressed.connect(func() -> void: select_species_brush(cap_id))
			brush_list.add_child(btn)
			_tool_buttons[cap_id] = btn

	var cur_env := active_world.environment_type if active_world != null else ""
	for tier_name in SpeciesData.FAUNA_TIERS:
		var tier_col := SpeciesData.get_fauna_tier_color(tier_name)
		var sep := HSeparator.new()
		brush_list.add_child(sep)
		var t_lbl := Label.new()
		t_lbl.text = tier_name.to_upper()
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t_lbl.add_theme_font_size_override("font_size", 9)
		t_lbl.add_theme_color_override("font_color", tier_col)
		brush_list.add_child(t_lbl)
		for fname in SpeciesData.get_fauna_ids_for_tier(tier_name):
			var fp := SpeciesData.get_fauna_preset(fname)
			var is_native := String(fp.get("preferred_env", "")) == cur_env
			var btn_lbl := ("★ " + fname) if is_native else fname
			var tip := "%s [%s • %s • %s] — %.0f E\n%s" % [
				fname,
				tier_name,
				String(fp.get("preferred_env", "")),
				String(fp.get("role", "herbivore")).capitalize(),
				float(fp["creation_cost"]),
				String(fp["desc"]),
			]
			var fbtn := _make_rail_btn(btn_lbl, fp["color"], tip, true)
			fbtn.custom_minimum_size = Vector2(0, 23)
			var cap_fn := fname
			fbtn.pressed.connect(func() -> void: select_fauna_brush(cap_fn))
			brush_list.add_child(fbtn)
			_tool_buttons["fauna:" + fname] = fbtn

	if not _selected_fauna_name.is_empty():
		select_fauna_brush(_selected_fauna_name)
	elif not _selected_species_id.is_empty() and _tool_buttons.has(_selected_species_id):
		select_species_brush(_selected_species_id)
	else:
		select_species_brush("")


func _build_curse_buttons() -> void:
	for child in brush_list.get_children():
		child.queue_free()
	_tool_buttons.clear()

	var pan_btn := _make_rail_btn("Pan", Color("#8aa4cc"), "Pan / Inspect", true)
	pan_btn.pressed.connect(func() -> void: select_disaster_tool(""))
	brush_list.add_child(pan_btn)
	_tool_buttons[""] = pan_btn

	for kind in EnvironmentSystem.DISASTER_ORDER:
		var def: Dictionary = EnvironmentSystem.DISASTER_DEFS[kind]
		var btn := _make_rail_btn(
			"%s %.0f" % [String(def["short"]), float(def["cost"])],
			def["color"],
			"%s — %.0f E\n%s" % [String(def["label"]), float(def["cost"]), String(def["tip"])],
			true
		)
		var cap_k := kind
		btn.pressed.connect(func() -> void: select_disaster_tool(cap_k))
		brush_list.add_child(btn)
		_tool_buttons[kind] = btn

	select_disaster_tool("")


func _build_bless_buttons() -> void:
	for child in brush_list.get_children():
		child.queue_free()
	_tool_buttons.clear()

	var pan_btn := _make_rail_btn("Pan", Color("#8aa4cc"), "Pan / Inspect", true)
	pan_btn.custom_minimum_size = Vector2(0, 26)
	pan_btn.pressed.connect(func() -> void: select_divine_power(""))
	brush_list.add_child(pan_btn)
	_tool_buttons[""] = pan_btn

	for pid in DivinePowerSystem.POWER_ORDER:
		var def: Dictionary = DivinePowerSystem.POWER_DEFS[pid]
		var lv := SimulationManager.get_divine_level(pid)
		var mult := DivinePowerSystem.get_effect_multiplier(lv)
		var btn := _make_rail_btn(
			"%s %.0f" % [String(def["short"]), float(def["cost"])],
			def["color"],
			"%s (Lv %d, x%.2f) — %.0f E\n%s" % [String(def["label"]), lv, mult, float(def["cost"]), String(def["tip"])],
			true
		)
		btn.custom_minimum_size = Vector2(0, 28)
		var cap_p := pid
		btn.pressed.connect(func() -> void: select_divine_power(cap_p))
		brush_list.add_child(btn)
		_tool_buttons[pid] = btn

	var sep := HSeparator.new()
	brush_list.add_child(sep)

	var upg_btn := _make_rail_btn("Upgrades", Color("#f5d76e"), "Upgrade Divine Powers & View Divine Log", false)
	upg_btn.custom_minimum_size = Vector2(0, 28)
	upg_btn.toggle_mode = false
	upg_btn.pressed.connect(func() -> void:
		open_divine_upgrades_requested.emit()
	)
	brush_list.add_child(upg_btn)

	select_divine_power("")


func _refresh_life_counts() -> void:
	if active_world == null:
		return
	for sp in active_world.species:
		if sp != null and _tool_buttons.has(sp.species_id):
			var btn: Button = _tool_buttons[sp.species_id]
			btn.tooltip_text = "Spawn %s (Pop %d)" % [sp.species_name, sp.population]


func _update_cost_label(insufficient: bool) -> void:
	if _rail_mode == RailMode.BLESS:
		if _selected_power.is_empty():
			brush_cost_label.text = "Pan"
			brush_cost_label.add_theme_color_override("font_color", Color(0.68, 0.8, 0.96, 1.0))
			return
		var pcost := DivinePowerSystem.get_cast_cost(_selected_power)
		if insufficient or not ResourceManager.can_afford(pcost):
			brush_cost_label.text = "Need %.0fE" % pcost
			brush_cost_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
		else:
			var lv := SimulationManager.get_divine_level(_selected_power)
			brush_cost_label.text = "%.0fE (Lv%d)" % [pcost, lv]
			brush_cost_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
		return

	if _rail_mode == RailMode.CURSE:
		if _selected_disaster.is_empty():
			brush_cost_label.text = "Pan"
			brush_cost_label.add_theme_color_override("font_color", Color(0.68, 0.8, 0.96, 1.0))
			return
		var dcost := EnvironmentSystem.get_cost(_selected_disaster)
		if insufficient or not ResourceManager.can_afford(dcost):
			brush_cost_label.text = "Need %.0fE" % dcost
			brush_cost_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
		else:
			brush_cost_label.text = "%.0f E" % dcost
			brush_cost_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
		return

	if _rail_mode == RailMode.LIFE:
		if not _selected_fauna_name.is_empty():
			var fcost := float(SpeciesData.FAUNA_PRESETS[_selected_fauna_name]["creation_cost"])
			var fcnt := int(SpeciesData.FAUNA_PRESETS[_selected_fauna_name]["starter_pop"])
			if insufficient or not ResourceManager.can_afford(fcost):
				brush_cost_label.text = "Need %.0fE" % fcost
				brush_cost_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
			else:
				brush_cost_label.text = "+%d/%.0fE" % [fcnt, fcost]
				brush_cost_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
			return
		if _selected_species_id.is_empty() or active_world == null:
			brush_cost_label.text = "Pan"
			brush_cost_label.add_theme_color_override("font_color", Color(0.68, 0.8, 0.96, 1.0))
			return
		var sp := active_world.get_species(_selected_species_id)
		var lcost := PopulationSystem.get_spawn_energy_cost(sp, _brush_size_idx)
		var drop_n := PopulationSystem.SPAWN_COUNTS[_brush_size_idx]
		if insufficient or not ResourceManager.can_afford(lcost):
			brush_cost_label.text = "Need %.0fE" % lcost
			brush_cost_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
		else:
			brush_cost_label.text = "+%d/%.0fE" % [drop_n, lcost]
			brush_cost_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44, 1.0))
		return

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
	_zoom_index = clampi(_zoom_index + delta_idx, 0, _zoom_steps.size() - 1)
	_map_zoom = _zoom_steps[_zoom_index]
	_apply_map_transform()


func _apply_map_transform() -> void:
	var vp := map_viewport.size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(896.0, 574.0)
	var map_size := Vector2(_map_art_w, _map_art_h) * _map_zoom
	var max_pan_x := maxf(24.0, (map_size.x - vp.x) * 0.5 + 48.0)
	var max_pan_y := maxf(24.0, (map_size.y - vp.y) * 0.5 + 48.0)
	_map_pan.x = clampf(_map_pan.x, -max_pan_x, max_pan_x)
	_map_pan.y = clampf(_map_pan.y, -max_pan_y, max_pan_y)

	var base_origin := (vp - map_size) * 0.5
	map_root.scale = Vector2(_map_zoom, _map_zoom)
	map_root.position = (base_origin + _map_pan + _shake_offset).round()
	var display_pct := int(round(_map_zoom * 100.0))
	map_zoom_label.text = "%d%%" % display_pct

	# Push visible art bounds to CreatureOverlay for viewport culling on Large/Titanic maps
	if creature_overlay != null:
		var vis_pos := (-map_root.position) / maxf(0.01, _map_zoom)
		var vis_sz := vp / maxf(0.01, _map_zoom)
		creature_overlay.set_view_bounds(Rect2(vis_pos, vis_sz))

	_refresh_minimap_visibility()
	if _minimap_canvas != null and minimap_panel != null and minimap_panel.visible:
		_minimap_canvas.queue_redraw()
	brush_cursor.queue_redraw()


func add_shake(amount: float) -> void:
	if SettingsManager.reduce_motion or amount <= 0.0:
		return
	if _trauma <= 0.0:
		_shake_last_usec = Time.get_ticks_usec()
	_trauma = minf(1.0, _trauma + amount)


func get_trauma() -> float:
	return _trauma


func _cell_to_viewport_pos(cell: Vector2i) -> Vector2:
	var local_art := Vector2((float(cell.x) + 0.5) * WorldMapData.CELL_PX, (float(cell.y) + 0.5) * WorldMapData.CELL_PX)
	return map_root.position + local_art * _map_zoom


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
			var has_active_tool := (
				(_rail_mode == RailMode.LAND and _selected_tool >= 0)
				or (_rail_mode == RailMode.LIFE and (not _selected_species_id.is_empty() or not _selected_fauna_name.is_empty()))
				or (_rail_mode == RailMode.CURSE and not _selected_disaster.is_empty())
				or (_rail_mode == RailMode.BLESS and not _selected_power.is_empty())
			)
			if has_active_tool:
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
		elif _is_painting and _rail_mode == RailMode.LAND and _selected_tool >= 0:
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
	if active_world == null or active_world.map_data == null:
		return
	if not active_world.map_data.in_bounds(_hover_cell.x, _hover_cell.y):
		return
	if _rail_mode == RailMode.BLESS:
		if _selected_power.is_empty():
			return
		var pcost := DivinePowerSystem.get_cast_cost(_selected_power)
		var center_b := Vector2(
			(float(_hover_cell.x) + 0.5) * WorldMapData.CELL_PX,
			(float(_hover_cell.y) + 0.5) * WorldMapData.CELL_PX
		)
		var ok_b := ResourceManager.can_afford(pcost)
		var base_b: Color = DivinePowerSystem.get_color(_selected_power)
		var col_b := Color(base_b.r, base_b.g, base_b.b, 0.95) if ok_b else Color(0.98, 0.45, 0.42, 0.92)
		brush_cursor.draw_arc(center_b, 18.0, 0.0, TAU, 28, col_b, 1.0 / _map_zoom * 1.8, false)
		return

	if _rail_mode == RailMode.CURSE:
		if _selected_disaster.is_empty():
			return
		var dcost := EnvironmentSystem.get_cost(_selected_disaster)
		var center_d := Vector2(
			(float(_hover_cell.x) + 0.5) * WorldMapData.CELL_PX,
			(float(_hover_cell.y) + 0.5) * WorldMapData.CELL_PX
		)
		var ok_d := ResourceManager.can_afford(dcost)
		var col_d := Color(0.98, 0.42, 0.24, 0.95) if ok_d else Color(0.98, 0.45, 0.42, 0.92)
		brush_cursor.draw_arc(center_d, 20.0, 0.0, TAU, 28, col_d, 1.0 / _map_zoom * 1.8, false)
		return

	if _rail_mode == RailMode.LIFE:
		if _selected_species_id.is_empty() and _selected_fauna_name.is_empty():
			return
		var lcost := 0.0
		if not _selected_fauna_name.is_empty():
			lcost = float(SpeciesData.FAUNA_PRESETS[_selected_fauna_name]["creation_cost"])
		else:
			var sp := active_world.get_species(_selected_species_id)
			lcost = PopulationSystem.get_spawn_energy_cost(sp, _brush_size_idx)
		var center_l := Vector2(
			(float(_hover_cell.x) + 0.5) * WorldMapData.CELL_PX,
			(float(_hover_cell.y) + 0.5) * WorldMapData.CELL_PX
		)
		var ok_l := ResourceManager.can_afford(lcost)
		var col_l := Color(0.55, 0.94, 0.68, 0.92) if ok_l else Color(0.98, 0.45, 0.42, 0.92)
		brush_cursor.draw_arc(center_l, 11.0, 0.0, TAU, 24, col_l, 1.0 / _map_zoom * 1.6, false)
		return

	if _selected_tool < 0:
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
