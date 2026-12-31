extends Node

## Orchestrates discrete simulation ticks driven by TimeSystem.
## Runs only when simulation_active is true (inside GameScene and unpaused).

signal tick_advanced(tick_number: int)
signal time_state_changed(is_paused: bool, speed_multiplier: int)
signal divine_state_changed

const MAX_DIVINE_LOG := 40

var time_system: TimeSystem = TimeSystem.new()
var simulation_active: bool = false
var _input_enabled: bool = false

## Creator-wide Divine Power upgrades & cast history (Layer 8).
var divine_levels: Dictionary = {}
var divine_log: Array[String] = []


func _ready() -> void:
	reset_divine_state()


func reset_divine_state() -> void:
	divine_levels.clear()
	for pid in DivinePowerSystem.POWER_ORDER:
		divine_levels[pid] = 1
	divine_log.clear()
	divine_state_changed.emit()


func get_divine_level(power_id: String) -> int:
	return int(divine_levels.get(power_id, 1))


func record_divine_action(entry: String) -> void:
	divine_log.push_front(entry)
	while divine_log.size() > MAX_DIVINE_LOG:
		divine_log.pop_back()
	divine_state_changed.emit()


func upgrade_divine_power(power_id: String) -> bool:
	var cur := get_divine_level(power_id)
	if cur >= DivinePowerSystem.MAX_POWER_LEVEL:
		return false
	var cost := DivinePowerSystem.get_upgrade_cost(power_id, cur)
	if not ResourceManager.can_afford(cost):
		return false
	if not ResourceManager.spend_energy(cost, "Upgraded %s to Lv %d" % [DivinePowerSystem.get_label(power_id), cur + 1]):
		return false
	divine_levels[power_id] = cur + 1
	record_divine_action("Yr %d — Upgraded %s to Lv %d (-%.0f E)" % [get_total_ticks(), DivinePowerSystem.get_label(power_id), cur + 1, cost])
	return true


func _process(delta: float) -> void:
	if not simulation_active:
		return
	var ticks := time_system.advance(delta)
	for _i in range(ticks):
		_run_one_tick(time_system.total_ticks)


func _unhandled_input(event: InputEvent) -> void:
	if not _input_enabled:
		return
	if event.is_action_pressed("time_toggle_pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("time_speed_1"):
		set_speed(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("time_speed_2"):
		set_speed(2)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("time_speed_4"):
		set_speed(4)
		get_viewport().set_input_as_handled()


func set_simulation_active(active: bool) -> void:
	simulation_active = active


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled


func set_paused(paused: bool) -> void:
	if time_system.is_paused == paused:
		return
	time_system.set_paused(paused)
	time_state_changed.emit(time_system.is_paused, time_system.speed_multiplier)


func toggle_pause() -> void:
	time_system.toggle_paused()
	time_state_changed.emit(time_system.is_paused, time_system.speed_multiplier)


func set_speed(multiplier: int) -> void:
	time_system.set_speed(multiplier)
	time_state_changed.emit(time_system.is_paused, time_system.speed_multiplier)


func reset_time() -> void:
	time_system.reset()
	time_state_changed.emit(time_system.is_paused, time_system.speed_multiplier)


func get_total_ticks() -> int:
	return time_system.total_ticks


func is_paused() -> bool:
	return time_system.is_paused


func get_speed_multiplier() -> int:
	return time_system.speed_multiplier


func step_manual_ticks(count: int) -> void:
	for _i in range(maxi(0, count)):
		time_system.total_ticks += 1
		_run_one_tick(time_system.total_ticks)


func _run_one_tick(tick_number: int) -> void:
	WorldManager.advance_world_ages(1)
	ResourceManager.process_simulation_tick(tick_number)
	tick_advanced.emit(tick_number)
