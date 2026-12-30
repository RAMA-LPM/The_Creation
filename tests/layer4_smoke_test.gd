extends Node

## Automated integration test for Layer 4 — Time and Resource System.

var _failures: Array[String] = []
var _checks: int = 0
var _started: bool = false


func _ready() -> void:
	if _started:
		return
	_started = true
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree.current_scene == self:
		tree.current_scene = null
	var watchdog := tree.create_timer(25.0)
	watchdog.timeout.connect(_on_watchdog_timeout)
	await _run_tests()


func _on_watchdog_timeout() -> void:
	push_error("FAIL: Layer 4 smoke test timed out after 25s.")
	get_tree().quit(1)


func _assert_true(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)


func _wait_frames(count: int = 3) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _run_tests() -> void:
	print("=== Layer 4 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	WorldManager.load_starter_worlds()

	# 1. TimeSystem discrete tick speeds & pause
	var ts := TimeSystem.new()
	_assert_true(ts.advance(0.5) == 0, "1x speed does not tick at 0.5s.")
	_assert_true(ts.advance(0.5) == 1, "1x speed fires 1 tick at 1.0s.")
	ts.set_speed(2)
	_assert_true(ts.advance(0.5) == 1, "2x speed fires 1 tick at 0.5s.")
	ts.set_speed(4)
	_assert_true(ts.advance(1.0) == 4, "4x speed fires 4 ticks at 1.0s.")
	ts.set_paused(true)
	_assert_true(ts.advance(5.0) == 0, "Paused time fires 0 ticks.")
	_assert_true(ts.total_ticks == 6, "Total ticks counted accurately (6).")

	# 2. Primordial Energy earn, spend, cap, non-negative guard, and ledger
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, 250.0), "Starting energy is 250.")
	_assert_true(not ResourceManager.spend_energy(999.0, "Too expensive"), "Rejects overspend.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, 250.0), "Balance unchanged after failed spend.")
	_assert_true(ResourceManager.spend_energy(50.0, "Test expense"), "Valid spend succeeds.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, 200.0), "Balance reduced to 200.")
	ResourceManager.add_energy(5000.0, "Cap test")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, ResourceManager.MAX_ENERGY), "Energy clamped at MAX_ENERGY.")
	_assert_true(ResourceManager.get_energy_history().size() >= 3, "Energy ledger records transactions.")

	# 3. World creation cost enforcement
	ResourceManager.reset_economy(false)
	var w1 := WorldManager.create_world("FirstWorld", "Desert", 111)  # cost 90 -> bal 160
	var w2 := WorldManager.create_world("SecondWorld", "Ocean", 222)  # cost 120 -> bal 40
	var w3 := WorldManager.create_world("TooExpensive", "Grassland", 333)  # cost 100 -> blocked!
	_assert_true(w1 != null and w2 != null, "Affordable worlds created.")
	_assert_true(w3 == null, "Unaffordable world creation blocked cleanly.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, 40.0), "Energy deducted exactly (250 - 90 - 120 = 40).")

	# 4. Separate per-world resource regeneration & carrying capacity caps
	var food_before_w1 := float(w1.resources["food"])
	var food_before_w2 := float(w2.resources["food"])
	var age_before := w1.world_age
	SimulationManager.step_manual_ticks(10)
	_assert_true(w1.world_age == age_before + 10, "World age advances with ticks.")
	_assert_true(float(w1.resources["food"]) >= food_before_w1, "w1 food regenerates.")
	_assert_true(float(w2.resources["food"]) >= food_before_w2, "w2 food regenerates.")
	_assert_true(not is_equal_approx(float(w1.resources["water"]), float(w2.resources["water"])), "Worlds keep separate resources.")
	_assert_true(ResourceManager.primordial_energy > 40.0, "Bounded Core Resonance generated energy at tick 5 & 10.")

	# Confirm resources never exceed carrying capacity over many ticks
	SimulationManager.step_manual_ticks(400)
	var cap_food := ResourceManager.get_world_resource_cap(w1, "food")
	_assert_true(float(w1.resources["food"]) <= cap_food + 0.01, "Food respects carrying capacity cap.")
	_assert_true(ResourceManager.primordial_energy <= ResourceManager.MAX_ENERGY + 0.01, "Energy never exceeds MAX_ENERGY.")

	# 5. GameScene HUD integration: SimBar, Ledger popup, CreateWorldPopup affordability
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	WorldManager.load_starter_worlds()
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(3)
	var game := get_tree().current_scene
	_assert_true(game.sim_bar.visible, "SimBar visible in GameScene.")
	_assert_true(game.energy_label.text == "Energy: 250", "SimBar displays starting energy.")

	game.pause_sim_button.pressed.emit()
	_assert_true(SimulationManager.is_paused(), "Pause button pauses simulation.")
	game.speed_4_button.pressed.emit()
	_assert_true(not SimulationManager.is_paused() and SimulationManager.get_speed_multiplier() == 4, "4x button sets 4x speed and unpauses.")
	game.speed_1_button.pressed.emit()
	_assert_true(SimulationManager.get_speed_multiplier() == 1, "1x button sets 1x speed.")

	# Open Ledger popup
	game.ledger_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.resource_history_popup.visible, "Ledger popup opens.")
	_assert_true(game.resource_history_popup.balance_value.text.begins_with("250"), "Ledger displays current balance.")
	game.resource_history_popup.close_button.pressed.emit()
	await _wait_frames(1)
	_assert_true(not game.resource_history_popup.visible, "Ledger popup closes.")

	# Drain energy & verify CreateWorldPopup disables button
	ResourceManager.spend_energy(200.0, "Drain test")
	game.world_list_panel.create_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.create_world_popup.create_button.disabled, "CreateWorldButton disabled when energy insufficient.")
	_assert_true(game.create_world_popup.error_label.text.contains("Insufficient"), "CreateWorldPopup explains insufficient energy.")
	game.create_world_popup.cancel_button.pressed.emit()

	# Restore clean defaults
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	WorldManager.load_starter_worlds()

	print("=== Layer 4 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
