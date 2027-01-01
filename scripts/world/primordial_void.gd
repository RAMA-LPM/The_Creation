extends Node2D

## Main Primordial Void environment managing nebula parallax, core, planets, and camera.

signal world_selected(world_data: WorldData)
signal world_deselected
signal enter_world_requested(world_data: WorldData)
signal camera_zoom_changed(new_zoom: float)

const PLANET_SCENE := preload("res://scenes/world/planet.tscn")
const CLICK_DRAG_TOLERANCE_PX := 6.0

@export var initial_worlds: Array[WorldData] = []

var selected_world_id: String = ""
var _planet_nodes: Dictionary = {}
var _press_active: bool = false
var _press_screen_pos: Vector2 = Vector2.ZERO
var _hovered_world_id: String = ""
var _input_enabled: bool = true

@onready var nebula_rect: ColorRect = $BackgroundLayer/NebulaRect
@onready var planets_container: Node2D = $PlanetsContainer
@onready var void_camera: Camera2D = $VoidCamera


func _ready() -> void:
	void_camera.zoom_changed.connect(_on_camera_zoom_changed)
	WorldManager.world_created.connect(_on_world_created)
	WorldManager.world_renamed.connect(_on_world_renamed)
	_spawn_all_worlds()


func _process(_delta: float) -> void:
	if nebula_rect != null and nebula_rect.material is ShaderMaterial:
		var mat := nebula_rect.material as ShaderMaterial
		mat.set_shader_parameter("parallax_offset", void_camera.position * 0.00018)


func _unhandled_input(event: InputEvent) -> void:
	if not _input_enabled:
		_press_active = false
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_active = true
				_press_screen_pos = mb.position
			else:
				if _press_active and _hovered_world_id.is_empty():
					if mb.position.distance_to(_press_screen_pos) <= CLICK_DRAG_TOLERANCE_PX:
						deselect_world()
				_press_active = false


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	void_camera.input_enabled = enabled
	if not enabled:
		_press_active = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func get_worlds() -> Array[WorldData]:
	return WorldManager.get_all_worlds()


func get_selected_world() -> WorldData:
	if selected_world_id.is_empty() or not _planet_nodes.has(selected_world_id):
		return null
	var planet_node: Node2D = _planet_nodes[selected_world_id]
	return planet_node.world_data


func get_planet_count() -> int:
	return _planet_nodes.size()


func refresh_planet_statuses() -> void:
	for pnode in _planet_nodes.values():
		if pnode != null and pnode.world_data != null:
			pnode.status_label.text = pnode.world_data.development_status


func rebuild_planets() -> void:
	selected_world_id = ""
	_hovered_world_id = ""
	_spawn_all_worlds()
	world_deselected.emit()


func select_world_by_id(world_id: String, focus_camera: bool = false) -> bool:
	if not _planet_nodes.has(world_id):
		return false
	selected_world_id = world_id
	for id_key in _planet_nodes.keys():
		var pnode: Node2D = _planet_nodes[id_key]
		pnode.set_selected(id_key == world_id)
	var target_planet: Node2D = _planet_nodes[world_id]
	if focus_camera:
		void_camera.focus_on(target_planet.position + Vector2(120.0, 0.0), 1.32)
	else:
		_ensure_planet_clear_of_panel(target_planet)
	world_selected.emit(target_planet.world_data)
	return true


func _ensure_planet_clear_of_panel(target_planet: Node2D) -> void:
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0:
		return
	var panel_margin := 440.0
	var cam_target: Vector2 = void_camera.target_position
	var cam_zoom: float = void_camera.target_zoom
	var screen_pos: Vector2 = (target_planet.position - cam_target) * cam_zoom + vp_size * 0.5
	var max_safe_x := vp_size.x - panel_margin
	if screen_pos.x > max_safe_x:
		var shift_world_x: float = (screen_pos.x - max_safe_x) / maxf(cam_zoom, 0.25)
		void_camera.focus_on(cam_target + Vector2(shift_world_x, 0.0), cam_zoom)


func deselect_world() -> void:
	if selected_world_id.is_empty():
		return
	selected_world_id = ""
	for pnode in _planet_nodes.values():
		pnode.set_selected(false)
	world_deselected.emit()


func focus_selected_world() -> void:
	if selected_world_id.is_empty() or not _planet_nodes.has(selected_world_id):
		return
	var target_planet: Node2D = _planet_nodes[selected_world_id]
	void_camera.focus_on(target_planet.position + Vector2(120.0, 0.0), 1.35)


func zoom_in() -> void:
	void_camera.zoom_in()


func zoom_out() -> void:
	void_camera.zoom_out()


func play_intro_drift() -> void:
	if void_camera == null:
		return
	void_camera.zoom = Vector2(0.84, 0.84)
	void_camera.target_zoom = 1.0


func reset_camera() -> void:
	void_camera.reset_view()


func _spawn_all_worlds() -> void:
	for child in planets_container.get_children():
		child.queue_free()
	_planet_nodes.clear()

	for data in WorldManager.get_all_worlds():
		_add_planet_node(data)


func _add_planet_node(data: WorldData) -> void:
	if data == null or _planet_nodes.has(data.world_id):
		return
	var planet_node := PLANET_SCENE.instantiate()
	planets_container.add_child(planet_node)
	planet_node.setup(data)
	planet_node.clicked.connect(_on_planet_clicked)
	planet_node.double_clicked.connect(_on_planet_double_clicked)
	planet_node.hovered.connect(_on_planet_hovered)
	_planet_nodes[data.world_id] = planet_node


func _on_world_created(data: WorldData) -> void:
	_add_planet_node(data)


func _on_world_renamed(world_id: String, new_name: String) -> void:
	if _planet_nodes.has(world_id):
		var planet_node: Node2D = _planet_nodes[world_id]
		planet_node.name_label.text = new_name


func _on_planet_clicked(data: WorldData) -> void:
	if not _input_enabled:
		return
	_press_active = false
	select_world_by_id(data.world_id, false)


func _on_planet_double_clicked(data: WorldData) -> void:
	if not _input_enabled:
		return
	_press_active = false
	select_world_by_id(data.world_id, true)
	enter_world_requested.emit(data)


func _on_planet_hovered(data: WorldData, is_hovered: bool) -> void:
	if is_hovered:
		_hovered_world_id = data.world_id
	elif _hovered_world_id == data.world_id:
		_hovered_world_id = ""


func _on_camera_zoom_changed(new_zoom: float) -> void:
	camera_zoom_changed.emit(new_zoom)
