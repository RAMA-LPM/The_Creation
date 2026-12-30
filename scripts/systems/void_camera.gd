extends Camera2D

## Smooth, bounded 2D camera rig for navigating the Primordial Void.
## Uses frame-rate-independent exponential smoothing for pan and zoom.

signal zoom_changed(new_zoom: float)

const MIN_ZOOM := 0.45
const MAX_ZOOM := 2.2
const ZOOM_STEP := 0.16
const DEFAULT_ZOOM := 1.0
const PAN_SPEED := 580.0
const SMOOTH_RATE := 10.0
const DRAG_THRESHOLD_PX := 6.0
const VOID_BOUNDS := Rect2(-1200.0, -800.0, 2400.0, 1600.0)

var input_enabled: bool = true
var target_position: Vector2 = Vector2.ZERO
var target_zoom: float = DEFAULT_ZOOM

var _is_left_candidate: bool = false
var _is_dragging: bool = false
var _drag_button: int = -1
var _last_drag_screen_pos: Vector2 = Vector2.ZERO
var _press_start_screen_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	make_current()
	position = target_position
	zoom = Vector2(target_zoom, target_zoom)
	zoom_changed.emit(target_zoom)


func _process(delta: float) -> void:
	if input_enabled:
		var pan_dir := _read_keyboard_pan()
		if pan_dir != Vector2.ZERO:
			var speed := PAN_SPEED / maxf(target_zoom, 0.25)
			target_position += pan_dir * speed * delta

	target_position = _clamp_view_center(target_position, target_zoom)

	var t := 1.0 - exp(-SMOOTH_RATE * delta)
	position = position.lerp(target_position, t)
	var current_zoom := zoom.x
	var next_zoom := lerpf(current_zoom, target_zoom, t)
	if absf(next_zoom - current_zoom) > 0.0001:
		zoom = Vector2(next_zoom, next_zoom)
		zoom_changed.emit(next_zoom)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		_cancel_drag()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_in()
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_out()
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_is_dragging = true
				_drag_button = mb.button_index
				_last_drag_screen_pos = mb.position
				get_viewport().set_input_as_handled()
			elif _is_dragging and mb.button_index == _drag_button:
				_cancel_drag()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_left_candidate = true
				_press_start_screen_pos = mb.position
				_last_drag_screen_pos = mb.position
			else:
				_is_left_candidate = false
				if _is_dragging and _drag_button == MOUSE_BUTTON_LEFT:
					_cancel_drag()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_left_candidate and not _is_dragging:
			if mm.position.distance_to(_press_start_screen_pos) >= DRAG_THRESHOLD_PX:
				_is_dragging = true
				_drag_button = MOUSE_BUTTON_LEFT
				_last_drag_screen_pos = mm.position
		if _is_dragging:
			var delta_screen := mm.position - _last_drag_screen_pos
			_last_drag_screen_pos = mm.position
			target_position -= delta_screen / maxf(zoom.x, 0.25)
			target_position = _clamp_view_center(target_position, target_zoom)
			get_viewport().set_input_as_handled()

	elif event.is_action_pressed("camera_zoom_in"):
		zoom_in()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_zoom_out"):
		zoom_out()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_reset"):
		reset_view()
		get_viewport().set_input_as_handled()


func zoom_in() -> void:
	set_target_zoom(target_zoom * (1.0 + ZOOM_STEP))


func zoom_out() -> void:
	set_target_zoom(target_zoom / (1.0 + ZOOM_STEP))


func set_target_zoom(value: float) -> void:
	target_zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
	target_position = _clamp_view_center(target_position, target_zoom)


func focus_on(world_pos: Vector2, desired_zoom: float = 1.25) -> void:
	target_zoom = clampf(desired_zoom, MIN_ZOOM, MAX_ZOOM)
	target_position = _clamp_view_center(world_pos, target_zoom)


func reset_view() -> void:
	target_zoom = DEFAULT_ZOOM
	target_position = _clamp_view_center(Vector2.ZERO, target_zoom)


func snap_to_target() -> void:
	target_position = _clamp_view_center(target_position, target_zoom)
	position = target_position
	zoom = Vector2(target_zoom, target_zoom)
	zoom_changed.emit(target_zoom)


func is_dragging() -> bool:
	return _is_dragging


func _cancel_drag() -> void:
	_is_left_candidate = false
	_is_dragging = false
	_drag_button = -1


func _read_keyboard_pan() -> Vector2:
	return Input.get_vector(
		"camera_pan_left",
		"camera_pan_right",
		"camera_pan_up",
		"camera_pan_down"
	)


func _clamp_view_center(pos: Vector2, z: float) -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return pos
	var half_view := (vp * 0.5) / maxf(z, 0.25)
	var min_x := VOID_BOUNDS.position.x + half_view.x
	var max_x := VOID_BOUNDS.end.x - half_view.x
	var min_y := VOID_BOUNDS.position.y + half_view.y
	var max_y := VOID_BOUNDS.end.y - half_view.y

	var clamped_x := VOID_BOUNDS.get_center().x if min_x > max_x else clampf(pos.x, min_x, max_x)
	var clamped_y := VOID_BOUNDS.get_center().y if min_y > max_y else clampf(pos.y, min_y, max_y)
	return Vector2(clamped_x, clamped_y)
