extends Node

## Manages global Primordial Energy, transaction ledger, and per-world local resources.
## All resources obey hard carrying-capacity caps to prevent infinite inflation.

signal energy_changed(new_balance: float, last_delta: float, reason: String)
signal history_updated
signal world_resources_updated(world_id: String)

const STARTING_ENERGY := 250.0
const MAX_ENERGY := 1000.0
const MAX_HISTORY_ENTRIES := 50
const RESONANCE_INTERVAL_TICKS := 10
const LINK_INTERACTION_INTERVAL_TICKS := 4
const MAX_RESONANCE_WORLDS := 5

const RESOURCE_KEYS: Array[String] = ["food", "water", "minerals", "biological"]

var primordial_energy: float = STARTING_ENERGY
var total_income: float = 0.0
var total_expense: float = 0.0
var last_energy_delta: float = 0.0
var energy_history: Array[Dictionary] = []


func _ready() -> void:
	reset_economy(false)


func reset_economy(emit_signals: bool = true) -> void:
	primordial_energy = STARTING_ENERGY
	total_income = 0.0
	total_expense = 0.0
	last_energy_delta = 0.0
	energy_history.clear()
	_record_history("income", STARTING_ENERGY, "Initial Primordial Core charge", 0)
	total_income = STARTING_ENERGY
	if emit_signals:
		energy_changed.emit(primordial_energy, 0.0, "Economy reset")
		history_updated.emit()


func can_afford(amount: float) -> bool:
	if amount < 0.0:
		return false
	return primordial_energy + 0.0001 >= amount


func add_energy(amount: float, reason: String, tick_number: int = -1) -> float:
	if amount <= 0.0:
		return 0.0
	var old_balance := primordial_energy
	primordial_energy = minf(MAX_ENERGY, primordial_energy + amount)
	var actual_gain := primordial_energy - old_balance
	if actual_gain <= 0.0001:
		return 0.0

	total_income += actual_gain
	last_energy_delta = actual_gain
	var tick_val := tick_number if tick_number >= 0 else _get_current_tick()
	_record_history("income", actual_gain, reason, tick_val)
	energy_changed.emit(primordial_energy, actual_gain, reason)
	history_updated.emit()
	return actual_gain


func spend_energy(amount: float, reason: String, tick_number: int = -1) -> bool:
	if amount < 0.0:
		return false
	if not can_afford(amount):
		return false
	if amount == 0.0:
		return true

	primordial_energy = maxf(0.0, primordial_energy - amount)
	total_expense += amount
	last_energy_delta = -amount
	var tick_val := tick_number if tick_number >= 0 else _get_current_tick()
	_record_history("expense", amount, reason, tick_val)
	energy_changed.emit(primordial_energy, -amount, reason)
	history_updated.emit()
	return true


func get_energy_history() -> Array[Dictionary]:
	return energy_history.duplicate(true)


func get_world_resource_cap(data: WorldData, resource_key: String) -> float:
	if data == null:
		return 100.0
	var preset := EnvironmentPresets.get_preset(data.environment_type)
	match resource_key:
		"food":
			return maxf(80.0, data.fertility * 6.0)
		"water":
			return maxf(80.0, data.water_level * 8.0)
		"minerals":
			return maxf(80.0, float(preset["minerals"]) * 6.0)
		"biological":
			return maxf(60.0, (data.fertility + data.water_level) * 3.0)
		_:
			return 200.0


func process_simulation_tick(tick_number: int) -> void:
	var worlds := WorldManager.get_all_worlds()

	# 1. Tick environment drift & active disasters (finite duration)
	# 2. Regenerate each world's local resources toward carrying capacity
	# 3. Run bounded living population simulation (fauna, predation, curses, death energy once per tick)
	# 4. Run evolution pressure & mutations (records Evolution History + bounded bonus Energy)
	for data in worlds:
		if data == null:
			continue
		EnvironmentSystem.process_world_tick(data, tick_number)
		FaunaSystem.process_world_tick(data, tick_number)
		_tick_world_resources(data)
		var pop_res := PopulationSystem.process_world_tick(data, tick_number)
		var death_energy := float(pop_res.get("energy_yield", 0.0))
		if death_energy > 0.001:
			add_energy(
				death_energy,
				"Life cycle (%s: %d deaths)" % [data.world_name, int(pop_res.get("total_deaths", 0))],
				tick_number
			)
		var evo_energy := EvolutionSystem.process_world_tick(data, tick_number)
		if evo_energy > 0.001:
			add_energy(
				evo_energy,
				"Evolution milestone (%s)" % data.world_name,
				tick_number
			)
		var civ_energy := CivilizationSystem.process_world_tick(data, tick_number)
		if civ_energy > 0.001:
			add_energy(
				civ_energy,
				"Civilization era milestone (%s)" % data.world_name,
				tick_number
			)

	# 2b. Interworld portal interactions across connected planets (Layer 10)
	if not WorldManager.world_links.is_empty() and tick_number > 0 and tick_number % LINK_INTERACTION_INTERVAL_TICKS == 0:
		var link_energy := WorldConnectionSystem.process_all_links(WorldManager.world_links, tick_number)
		if link_energy > 0.001:
			add_energy(link_energy, "Interworld conflict sparks", tick_number)

	# 3. Bounded Core Resonance income (smaller trickle now that life cycles also generate Energy)
	if tick_number > 0 and tick_number % RESONANCE_INTERVAL_TICKS == 0 and not worlds.is_empty():
		var contributing := mini(worlds.size(), MAX_RESONANCE_WORLDS)
		var resonance_gain := float(contributing)
		add_energy(resonance_gain, "Core Resonance (%d worlds)" % contributing, tick_number)


func _tick_world_resources(data: WorldData) -> void:
	var regen_rates := {
		"food": 0.045,
		"water": 0.05,
		"minerals": 0.03,
		"biological": 0.035,
	}

	var changed := false
	for key in RESOURCE_KEYS:
		var cap := get_world_resource_cap(data, key)
		var current := float(data.resources.get(key, 0.0))
		current = clampf(current, 0.0, cap)
		var headroom := maxf(0.0, cap - current)
		var delta := 0.0
		if headroom > 0.01:
			delta = minf(headroom, maxf(0.25, headroom * float(regen_rates[key])))
			current = minf(cap, current + delta)
			delta = roundf(delta * 10.0) / 10.0
			changed = true
		data.resources[key] = roundf(current * 10.0) / 10.0
		data.last_resource_deltas[key] = delta

	if changed:
		world_resources_updated.emit(data.world_id)


func _record_history(kind: String, amount: float, reason: String, tick_number: int) -> void:
	energy_history.push_front({
		"tick": tick_number,
		"kind": kind,
		"amount": roundf(amount * 10.0) / 10.0,
		"reason": reason,
		"balance_after": roundf(primordial_energy * 10.0) / 10.0,
	})
	while energy_history.size() > MAX_HISTORY_ENTRIES:
		energy_history.pop_back()


func _get_current_tick() -> int:
	if has_node("/root/SimulationManager"):
		var sim := get_node("/root/SimulationManager")
		return int(sim.get_total_ticks())
	return 0
