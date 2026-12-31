extends Node

## Automated smoke test for Layer 5.5 — Mythic Starter Races & World-Creation Race Picker.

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
	var watchdog := tree.create_timer(30.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: Layer 5.5 smoke test timed out after 30s.")
		tree.quit(1)
	)
	await _run_tests()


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
	print("=== Layer 5.5 Smoke Test Start ===")
	ResourceManager.reset_economy(false)
	SimulationManager.reset_time()
	SimulationManager.set_paused(true)
	WorldManager.load_starter_worlds()

	# 1. Six mythical starter races defined with escalating Primordial Energy costs
	_assert_true(SpeciesData.STARTER_RACE_IDS.size() == 6, "Six starter races available.")
	var human_cost := SpeciesData.get_starter_race_cost("Human")
	var demon_cost := SpeciesData.get_starter_race_cost("Demon")
	var dragon_cost := SpeciesData.get_starter_race_cost("Dragon")
	_assert_true(human_cost < demon_cost and demon_cost < dragon_cost, "Race costs scale Human < Demon < Dragon.")

	# 2. Starting balance (250) can buy Grassland (100) + Dragon (140) = 240
	var total_dragon := WorldManager.get_total_creation_cost("Grassland", ["Dragon"])
	_assert_true(is_equal_approx(total_dragon, 240.0), "Grassland + Dragon total cost is 240 E.")

	# 3. Unaffordable combination (Grassland 100 + Dragon 140 + Demon 85 = 325 > 250) blocked atomically
	var count_before := WorldManager.get_world_count()
	var e_before := ResourceManager.primordial_energy
	var blocked_w := WorldManager.create_world("TooCostly", "Grassland", 999, ["Dragon", "Demon"])
	_assert_true(blocked_w == null, "Unaffordable world + race combo rejected.")
	_assert_true(WorldManager.get_world_count() == count_before, "No partial world created on failure.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, e_before), "No partial energy deducted on failure.")

	# 4. Affordable world + Dragon creation spawns Dragon race on day 1 with exact balance remaining
	var draconia := WorldManager.create_world("Draconia", "Mountain", 7711, ["Dragon"])
	_assert_true(draconia != null, "Mountain (110) + Dragon (140) created with 250 E exact.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, 0.0), "Exact energy spent (110 + 140 = 250).")
	_assert_true(draconia.species.size() == 1 and draconia.species[0].archetype == "Dragon", "Dragon race present on day 1.")
	_assert_true(draconia.population == 4 and draconia.development_status == "Living", "Dragon world starts Living with pop 4.")

	# 5. CreateWorldPopup UI integration
	ResourceManager.reset_economy(false)
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	game._on_open_create_world()
	await _wait_frames(2)

	var popup: Control = game.create_world_popup
	_assert_true(popup.race_grid.get_child_count() == 6, "CreateWorldPopup displays 6 starter race buttons.")
	popup.toggle_starter_race("Human")
	popup.toggle_starter_race("Elf")
	await _wait_frames(1)
	_assert_true(popup.get_selected_starter_races().size() == 2, "Multiple starter races toggled.")
	_assert_true(not popup.create_button.disabled, "Create enabled when 100 + 25 + 45 = 170 <= 250.")

	# Adding Dragon pushes total to 310 > 250 -> button disables cleanly!
	popup.toggle_starter_race("Dragon")
	await _wait_frames(1)
	_assert_true(popup.create_button.disabled, "Create disabled when total exceeds balance (310 > 250).")
	_assert_true(popup.error_label.text.begins_with("Insufficient"), "Error explains insufficient energy.")

	# Un-toggle Dragon & create world with Human + Elf
	popup.toggle_starter_race("Dragon")
	popup.name_input.text = "Aethergard"
	popup.create_button.pressed.emit()
	await _wait_frames(3)
	_assert_true(not popup.visible, "CreateWorldPopup closes after creating world with races.")
	var created: WorldData = game.primordial_void.get_selected_world()
	_assert_true(created != null and created.world_name == "Aethergard", "New world auto-selected.")
	_assert_true(created != null and created.species.size() == 2, "Both Human & Elf spawned immediately.")
	_assert_true(is_equal_approx(ResourceManager.primordial_energy, 80.0), "Remaining balance exact (250 - 170 = 80).")

	# Enter World View and verify winged/humanoid sprites spawn
	game.enter_world_view(created)
	await _wait_frames(3)
	_assert_true(game.world_view.creature_overlay.get_visible_agent_count() > 0, "CreatureOverlay renders starter race units immediately.")

	# Restore clean starter state
	WorldManager.load_starter_worlds()
	ResourceManager.reset_economy(false)

	print("=== Layer 5.5 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
