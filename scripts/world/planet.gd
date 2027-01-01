extends Node2D

## Visual and interactive representation of a planet floating in the Primordial Void.

signal clicked(world_data: WorldData)
signal double_clicked(world_data: WorldData)
signal hovered(world_data: WorldData, is_hovered: bool)

const PLANET_SHADER := preload("res://assets/shaders/planet_surface.gdshader")
const CLICK_DRAG_TOLERANCE_PX := 6.0

@export var world_data: WorldData

var is_selected: bool = false
var is_hovered: bool = false

var _time: float = 0.0
var _press_screen_pos: Vector2 = Vector2.ZERO
var _press_active: bool = false
var _planet_material: ShaderMaterial

@onready var planet_disc: ColorRect = $PlanetDisc
@onready var name_label: Label = $LabelAnchor/NameLabel
@onready var status_label: Label = $LabelAnchor/StatusLabel
@onready var label_anchor: VBoxContainer = $LabelAnchor
@onready var pick_area: Area2D = $PickArea
@onready var pick_shape: CollisionShape2D = $PickArea/CollisionShape2D


func _ready() -> void:
	pick_area.input_event.connect(_on_pick_area_input_event)
	pick_area.mouse_entered.connect(_on_mouse_entered)
	pick_area.mouse_exited.connect(_on_mouse_exited)
	if world_data != null:
		setup(world_data)


func setup(data: WorldData) -> void:
	world_data = data
	position = data.void_position

	var r := maxf(data.radius, 18.0)
	planet_disc.size = Vector2(r * 2.0, r * 2.0)
	planet_disc.position = Vector2(-r, -r)

	_planet_material = ShaderMaterial.new()
	_planet_material.shader = PLANET_SHADER
	_planet_material.set_shader_parameter("primary_color", data.primary_color)
	_planet_material.set_shader_parameter("secondary_color", data.secondary_color)
	_planet_material.set_shader_parameter("atmosphere_color", data.atmosphere_color)
	_planet_material.set_shader_parameter("seed_offset", data.seed_offset)
	_update_light_direction()
	planet_disc.material = _planet_material

	var circle := CircleShape2D.new()
	circle.radius = r + 8.0
	pick_shape.shape = circle

	name_label.text = data.world_name
	status_label.text = data.development_status
	label_anchor.position = Vector2(-90.0, r + 26.0)
	label_anchor.size = Vector2(180.0, 44.0)

	queue_redraw()


func set_selected(selected: bool) -> void:
	if is_selected == selected:
		return
	is_selected = selected
	queue_redraw()


func get_world_radius() -> float:
	if world_data == null:
		return 48.0
	return maxf(world_data.radius, 18.0)


func _process(delta: float) -> void:
	if world_data == null:
		return
	_time += delta
	var bob_y := sin(_time * world_data.orbit_bob_speed + world_data.phase_offset) * world_data.orbit_bob_amplitude
	position = world_data.void_position + Vector2(0.0, bob_y)
	_update_light_direction()
	if is_selected or is_hovered:
		queue_redraw()


func _update_light_direction() -> void:
	if _planet_material == null:
		return
	var to_core := -position
	if to_core.length_squared() < 1.0:
		to_core = Vector2(0.7, -0.5)
	_planet_material.set_shader_parameter("light_dir", to_core.normalized())


func _draw() -> void:
	if world_data == null:
		return
	var r := get_world_radius()

	# Crisp pixel-art ring (snapped square dots tilted cleanly around planet!)
	if world_data.has_ring:
		var dots := 34
		var col_r := Color("#e8b848") if world_data.ring_color.r > 0.5 else world_data.ring_color.lightened(0.18)
		for i in range(dots):
			var a := TAU * float(i) / float(dots)
			var pt := Vector2(cos(a) * r * 1.62, sin(a) * r * 0.40).rotated(-0.22)
			var dot_col := col_r.lightened(0.15) if sin(a) >= 0.0 else col_r.darkened(0.28)
			dot_col.a = 0.92 if sin(a) >= 0.0 else 0.56
			draw_rect(Rect2(roundf(pt.x / 3.0) * 3.0 - 1.5, roundf(pt.y / 3.0) * 3.0 - 1.5, 4.0, 4.0), dot_col)

	# Crisp antique-brass pixel corner-bracket reticle on hover/selection
	if is_selected or is_hovered:
		var rr := r + (14.0 if is_selected else 10.0)
		var pulse := 0.82 + 0.18 * sin(_time * 4.0) if is_selected else 0.72
		var sel_col := Color(0.98, 0.84, 0.42, 0.95 * pulse) if is_selected else Color(0.94, 0.84, 0.58, 0.65)
		var arm := 12.0
		var thick := 3.0
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var cx: float = sx * rr
				var cy: float = sy * rr
				draw_rect(Rect2(roundf(cx - (arm if sx > 0.0 else 0.0)), roundf(cy - thick * 0.5), arm, thick), sel_col)
				draw_rect(Rect2(roundf(cx - thick * 0.5), roundf(cy - (arm if sy > 0.0 else 0.0)), thick, arm), sel_col)


func _on_pick_area_input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if world_data == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press_active = true
				_press_screen_pos = mb.position
				if mb.double_click:
					_press_active = false
					double_clicked.emit(world_data)
					get_viewport().set_input_as_handled()
			else:
				if _press_active and mb.position.distance_to(_press_screen_pos) <= CLICK_DRAG_TOLERANCE_PX:
					clicked.emit(world_data)
					get_viewport().set_input_as_handled()
				_press_active = false


func _on_mouse_entered() -> void:
	is_hovered = true
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	hovered.emit(world_data, true)
	queue_redraw()


func _exit_tree() -> void:
	if is_hovered:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _on_mouse_exited() -> void:
	is_hovered = false
	_press_active = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	hovered.emit(world_data, false)
	queue_redraw()
