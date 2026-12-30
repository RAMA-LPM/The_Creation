extends RefCounted
class_name TimeSystem

## Controlled simulation tick accumulator supporting Pause, 1x, 2x, and 4x speeds.
## Ensures world simulation runs on discrete ticks rather than every render frame.

const BASE_TICK_INTERVAL := 1.0
const MAX_TICKS_PER_STEP := 4
const VALID_SPEEDS: Array[int] = [1, 2, 4]

var is_paused: bool = false
var speed_multiplier: int = 1
var total_ticks: int = 0
var _accumulator: float = 0.0


func set_paused(paused: bool) -> void:
	is_paused = paused


func toggle_paused() -> bool:
	is_paused = not is_paused
	return is_paused


func set_speed(multiplier: int) -> void:
	if multiplier in VALID_SPEEDS:
		speed_multiplier = multiplier
		is_paused = false


func reset() -> void:
	is_paused = false
	speed_multiplier = 1
	total_ticks = 0
	_accumulator = 0.0


func get_accumulator() -> float:
	return _accumulator


func advance(delta: float) -> int:
	if is_paused or delta <= 0.0:
		return 0

	var tick_interval := BASE_TICK_INTERVAL / float(speed_multiplier)
	_accumulator += delta

	var fired := 0
	while _accumulator >= tick_interval and fired < MAX_TICKS_PER_STEP:
		_accumulator -= tick_interval
		total_ticks += 1
		fired += 1

	# Prevent runaway backlog after long stalls
	if _accumulator > tick_interval * 2.0:
		_accumulator = 0.0

	return fired
