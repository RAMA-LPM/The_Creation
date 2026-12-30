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

	# Smooth quadratic radial atmosphere glow (zero hard concentric banding)
	var glow_steps := 16
	var max_glow_r := r * 1.56
	for g in range(glow_steps):
		var frac := float(glow_steps - g) / float(glow_steps)
		var glow_r := lerpf(r * 0.96, max_glow_r, frac)
		var falloff := (1.0 - frac)
		var aura_col := world_data.atmosphere_color
		aura_col.a = 0.022 * (falloff + 0.18)
		draw_circle(Vector2.ZERO, glow_r, aura_col)

	# Subtle planetary ring (stylized tilted ellipse)
	if world_data.has_ring:
		var ring_pts := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var a := TAU * float(i) / float(steps)
			var pt := Vector2(cos(a) * r * 1.68, sin(a) * r * 0.42).rotated(-0.22)
			ring_pts.append(pt)
		draw_polyline(ring_pts, world_data.ring_color, 3.0, true)

	# Hover / Selection indicator ring
	if is_selected or is_hovered:
		var ring_radius := r + (14.0 if is_selected else 10.0)
		var pulse := 0.85 + 0.15 * sin(_time * 4.0) if is_selected else 1.0
		var sel_color := Color(0.72, 0.88, 1.0, 0.92 * pulse) if is_selected else Color(0.62, 0.80, 1.0, 0.55)
		var width := 2.4 if is_selected else 1.6
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 64, sel_color, width, true)

		if is_selected:
			for k in range(4):
				var base_angle := float(k) * (PI * 0.5) + _time * 0.35
				draw_arc(Vector2.ZERO, ring_radius + 6.0, base_angle - 0.18, base_angle + 0.18, 8, Color(0.84, 0.94, 1.0, 0.72), 2.0, true)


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
