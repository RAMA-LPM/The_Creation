extends Control
class_name WorldFxOverlay

## Native-resolution weather/disaster particles and floating event text pops
## rendered cleanly over MapViewport (Layer 11.5 game-feel & atmosphere pass).

const MAX_FLOATS := 20
const MAX_PARTICLES := 72

var _world: WorldData = null
var _particles: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _weather_mode: String = "calm"
var _rain_burst_timer: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	_seed_ambient_particles()


func bind_world(data: WorldData) -> void:
	_world = data
	_floats.clear()
	_rain_burst_timer = 0.0
	_update_weather_mode()
	_seed_ambient_particles()
	queue_redraw()


func trigger_rain_burst(duration: float = 3.5) -> void:
	_rain_burst_timer = maxf(_rain_burst_timer, duration)
	_update_weather_mode()


func spawn_float_text(vp_pos: Vector2, text: String, color: Color) -> void:
	var spawn_p := vp_pos + Vector2(_rng.randf_range(-10.0, 10.0), -10.0)
	var is_era_pop := text.begins_with("ERA ")
	for existing in _floats:
		var ep: Vector2 = existing["pos"]
		if is_era_pop and String(existing["text"]).begins_with("ERA ") and absf(ep.x - spawn_p.x) < 120.0 and absf(ep.y - spawn_p.y) < 95.0:
			existing["text"] = text
			existing["color"] = color
			existing["life"] = 1.45
			existing["max_life"] = 1.45
			queue_redraw()
			return
		if absf(ep.x - spawn_p.x) < 110.0 and absf(ep.y - spawn_p.y) < 18.0:
			spawn_p.y = ep.y - 20.0
	if _floats.size() >= MAX_FLOATS:
		_floats.pop_front()
	_floats.append({
		"pos": spawn_p,
		"text": text,
		"color": color,
		"life": 1.35,
		"max_life": 1.35,
	})
	queue_redraw()


func get_active_float_count() -> int:
	return _floats.size()


func get_weather_mode() -> String:
	return _weather_mode


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _rain_burst_timer > 0.0:
		_rain_burst_timer = maxf(0.0, _rain_burst_timer - delta)
	_update_weather_mode()

	var calm_scale := 0.45 if SettingsManager.reduce_motion else 1.0
	var sz := size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = Vector2(896.0, 574.0)

	var desired_count := _get_target_particle_count()
	if SettingsManager.reduce_motion:
		desired_count = maxi(6, desired_count / 3)
	while _particles.size() < desired_count:
		_particles.append(_make_particle(sz, true))
	while _particles.size() > desired_count:
		_particles.pop_back()

	for i in range(_particles.size()):
		var p: Dictionary = _particles[i]
		var pos: Vector2 = p["pos"]
		var vel: Vector2 = p["vel"]
		pos += vel * delta * calm_scale
		p["phase"] = float(p["phase"]) + delta * 2.4
		if pos.x < -12.0 or pos.x > sz.x + 12.0 or pos.y < -12.0 or pos.y > sz.y + 12.0:
			_particles[i] = _make_particle(sz, false)
		else:
			p["pos"] = pos

	for j in range(_floats.size() - 1, -1, -1):
		var fl: Dictionary = _floats[j]
		fl["life"] = float(fl["life"]) - delta
		var fp: Vector2 = fl["pos"]
		fp.y -= delta * 34.0
		fl["pos"] = fp
		if float(fl["life"]) <= 0.0:
			_floats.remove_at(j)

	queue_redraw()


func _draw() -> void:
	# 1. Weather / atmosphere particles
	for p in _particles:
		var pos: Vector2 = p["pos"]
		var col: Color = p["color"]
		var sz_p: float = float(p["size"])
		match _weather_mode:
			"rain":
				draw_line(pos, pos + Vector2(-4.5, 13.0), col, 1.3, false)
			"volcano":
				var flick := 0.65 + 0.35 * sin(float(p["phase"]) * 3.0)
				col.a *= flick
				draw_rect(Rect2(pos.x, pos.y, sz_p, sz_p), col)
			"snow":
				var drift := sin(float(p["phase"])) * 4.0
				draw_circle(pos + Vector2(drift, 0.0), sz_p * 0.55, col)
			"curse":
				var pulse := 0.6 + 0.4 * sin(float(p["phase"]) * 1.8)
				col.a *= pulse
				draw_circle(pos, sz_p * 0.65, col)
			_:
				var twinkle := 0.5 + 0.5 * sin(float(p["phase"]))
				col.a *= twinkle
				draw_circle(pos, sz_p * 0.5, col)

	# 2. Razor-sharp native-resolution floating event text pops
	var font := get_theme_default_font()
	if font == null:
		return
	for fl in _floats:
		var life_ratio := clampf(float(fl["life"]) / float(fl["max_life"]), 0.0, 1.0)
		var fcol: Color = fl["color"]
		fcol.a = minf(1.0, life_ratio * 1.7)
		var scol := Color(0.02, 0.03, 0.06, fcol.a * 0.92)
		var txt := String(fl["text"])
		var fsize := 13
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var draw_p: Vector2 = fl["pos"] - Vector2(tw * 0.5, 0.0)
		draw_string(font, draw_p + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, scol)
		draw_string(font, draw_p + Vector2(-1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, scol)
		draw_string(font, draw_p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fcol)


func _update_weather_mode() -> void:
	if _rain_burst_timer > 0.0:
		_weather_mode = "rain"
		return
	if _world == null:
		_weather_mode = "calm"
		return
	if EnvironmentSystem.has_disaster(_world, "volcano"):
		_weather_mode = "volcano"
	elif EnvironmentSystem.has_disaster(_world, "flood"):
		_weather_mode = "rain"
	elif EnvironmentSystem.has_disaster(_world, "cold_snap") or _world.environment_type == "Frozen Land":
		_weather_mode = "snow"
	elif EnvironmentSystem.has_disaster(_world, "plague") or EnvironmentSystem.has_disaster(_world, "curse"):
		_weather_mode = "curse"
	else:
		_weather_mode = "calm"


func _get_target_particle_count() -> int:
	match _weather_mode:
		"rain": return 64
		"volcano": return 46
		"snow": return 40
		"curse": return 30
		_: return 18


func _seed_ambient_particles() -> void:
	_particles.clear()
	var sz := size if size.x > 1.0 else Vector2(896.0, 574.0)
	for _i in range(_get_target_particle_count()):
		_particles.append(_make_particle(sz, true))


func _make_particle(sz: Vector2, random_y: bool) -> Dictionary:
	var x := _rng.randf_range(0.0, sz.x)
	var y := _rng.randf_range(0.0, sz.y) if random_y else -6.0
	var vel := Vector2(6.0, -5.0)
	var col := Color(0.96, 0.90, 0.66, 0.24)
	var psize := _rng.randf_range(1.6, 2.8)

	match _weather_mode:
		"rain":
			vel = Vector2(-105.0, 310.0) * _rng.randf_range(0.85, 1.2)
			col = Color(0.58, 0.86, 1.0, _rng.randf_range(0.28, 0.56))
			if not random_y:
				x = _rng.randf_range(0.0, sz.x + 120.0)
		"volcano":
			if not random_y:
				y = sz.y + 4.0
			vel = Vector2(_rng.randf_range(-18.0, 22.0), _rng.randf_range(-62.0, -28.0))
			col = Color(1.0, _rng.randf_range(0.32, 0.72), 0.14, _rng.randf_range(0.45, 0.85))
			psize = _rng.randf_range(2.0, 3.6)
		"snow":
			vel = Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(22.0, 44.0))
			col = Color(0.90, 0.96, 1.0, _rng.randf_range(0.30, 0.62))
			psize = _rng.randf_range(1.8, 3.2)
		"curse":
			if not random_y:
				y = sz.y + 4.0
			vel = Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-34.0, -16.0))
			col = Color(0.84, 0.34, 0.92, _rng.randf_range(0.32, 0.62))
			psize = _rng.randf_range(2.2, 4.0)
		_:
			vel = Vector2(_rng.randf_range(-7.0, 11.0), _rng.randf_range(-8.0, -2.0))
			col = Color(0.98, 0.92, 0.68, _rng.randf_range(0.14, 0.32))

	return {
		"pos": Vector2(x, y),
		"vel": vel,
		"color": col,
		"size": psize,
		"phase": _rng.randf_range(0.0, TAU),
	}
