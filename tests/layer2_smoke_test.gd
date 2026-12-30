extends Node

## Automated integration test for Layer 2 — Primordial Void and World Visualization.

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
	push_error("FAIL: Layer 2 smoke test timed out after 25s.")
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
	print("=== Layer 2 Smoke Test Start ===")

	# 1. Shader compilation checks (forces compilation in dummy renderer)
	var shader_paths: Array[String] = [
		"res://assets/shaders/void_nebula.gdshader",
		"res://assets/shaders/planet_surface.gdshader",
		"res://assets/shaders/primordial_core.gdshader",
	]
	for sp in shader_paths:
		print("compiling ", sp)
		var sh := load(sp) as Shader
		_assert_true(sh != null, "Shader loads: " + sp)
		if sh != null:
			var uniforms := sh.get_shader_uniform_list()
			_assert_true(uniforms.size() > 0, "Shader exposes uniforms: " + sp)

	# 2. WorldData resource load & duplicate isolation
	var world_paths: Array[String] = [
		"res://resources/worlds/aurelia.tres",
		"res://resources/worlds/thalassa.tres",
		"res://resources/worlds/solisara.tres",
		"res://resources/worlds/borealis.tres",
	]
	var loaded_ids := {}
	for wp in world_paths:
		var wd := load(wp) as WorldData
		_assert_true(wd != null, "WorldData loads cleanly: " + wp)
		if wd != null:
			_assert_true(not loaded_ids.has(wd.world_id), "Unique world_id: " + wd.world_id)
			loaded_ids[wd.world_id] = true
			var copy := wd.duplicate(true) as WorldData
			copy.world_name = "Modified"
			_assert_true(wd.world_name != copy.world_name, "WorldData duplicate isolated: " + wp)

	# 3. Enter GameScene & verify Primordial Void + Planets
	_assert_true(SceneManager.go_to_game() == OK, "Navigate to GameScene.")
	await _wait_frames(4)
	var game := get_tree().current_scene
	_assert_true(game != null and game.name == "GameScene", "GameScene loaded.")
	var void_node: Node2D = game.primordial_void
	_assert_true(void_node != null, "PrimordialVoid node exists.")
	_assert_true(void_node.get_planet_count() == 4, "Four preview planets spawned in Void.")
	_assert_true(not game.world_panel.visible, "WorldPanel starts hidden.")
	_assert_true(not game.world_view.visible, "WorldView starts hidden.")

	# Verify each planet has unique ShaderMaterial and CircleShape2D
	var materials := {}
	for pnode in void_node.planets_container.get_children():
		var mat: Material = pnode.planet_disc.material
		_assert_true(mat is ShaderMaterial, "Planet uses ShaderMaterial: " + pnode.world_data.world_name)
		_assert_true(not materials.has(mat.get_instance_id()), "Planet material is unique: " + pnode.world_data.world_name)
		materials[mat.get_instance_id()] = true
		_assert_true(pnode.pick_shape.shape is CircleShape2D, "Planet has CircleShape2D picker.")

	# 4. Planet selection & World Info Panel
	_assert_true(void_node.select_world_by_id("preview_thalassa", false), "Select Thalassa succeeds.")
	await _wait_frames(2)
	_assert_true(game.world_panel.visible, "WorldPanel opens on selection.")
	_assert_true(game.world_panel.name_label.text == "Thalassa", "WorldPanel displays Thalassa.")
	_assert_true(game.world_panel.env_label.text == "Ocean", "WorldPanel displays Ocean environment.")
	_assert_true(game.world_panel.water_value.text == "Very High", "WorldPanel displays water stat.")

	# 5. Focus camera, zoom clamps, bounds clamp, reset
	var cam: Camera2D = void_node.void_camera
	game.world_panel.focus_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(cam.target_position.distance_to(Vector2(445.0, -95.0)) < 12.0, "Focus frames Thalassa clear of WorldPanel.")

	cam.set_target_zoom(10.0)
	_assert_true(absf(cam.target_zoom - cam.MAX_ZOOM) < 0.001, "Camera zoom clamps to MAX_ZOOM.")
	cam.set_target_zoom(0.01)
	_assert_true(absf(cam.target_zoom - cam.MIN_ZOOM) < 0.001, "Camera zoom clamps to MIN_ZOOM.")

	cam.focus_on(Vector2(99999.0, -99999.0), 1.0)
	_assert_true(absf(cam.target_position.x) < 1200.0 and absf(cam.target_position.y) < 800.0, "Camera clamps pan within VOID_BOUNDS.")

	game.reset_view_button.pressed.emit()
	cam.snap_to_target()
	await _wait_frames(2)
	_assert_true(cam.position.distance_to(Vector2.ZERO) < 0.1, "Reset view centers on Primordial Core.")
	_assert_true(game.zoom_label.text == "100%", "Zoom label updates to 100%.")

	# Zoom in button updates label
	game.zoom_in_button.pressed.emit()
	cam.snap_to_target()
	_assert_true(cam.zoom.x > 1.05, "Zoom In button increases zoom.")
	_assert_true(game.zoom_label.text != "100%", "Zoom label reflects zoomed-in value.")
	game.reset_view_button.pressed.emit()
	cam.snap_to_target()

	# 6. Enter World View & Return to Void
	game.world_panel.enter_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(game.is_in_world_view(), "Game enters World View state.")
	_assert_true(game.world_view.visible, "WorldView is visible.")
	_assert_true(not game.world_panel.visible, "WorldPanel hides in World View.")
	_assert_true(not game.camera_controls.visible, "CameraControls hide in World View.")
	_assert_true(not cam.input_enabled, "VoidCamera input disabled in World View.")
	_assert_true(game.world_view.title_label.text == "Thalassa", "WorldView displays Thalassa.")
	_assert_true(game.view_badge_label.text.contains("Thalassa"), "TopBar badge shows active World View.")

	game.world_view.return_button.pressed.emit()
	await _wait_frames(2)
	_assert_true(not game.is_in_world_view(), "Game exits World View cleanly.")
	_assert_true(not game.world_view.visible, "WorldView hides on return.")
	_assert_true(game.world_panel.visible, "Selected WorldPanel restores on return.")
	_assert_true(game.camera_controls.visible, "CameraControls restore on return.")
	_assert_true(cam.input_enabled, "VoidCamera input re-enabled on return.")

	# 7. Pause overlay blocks Void camera input
	game.menu_button.pressed.emit()
	await _wait_frames(1)
	_assert_true(not cam.input_enabled, "VoidCamera input disabled while PauseOverlay open.")
	game.resume_button.pressed.emit()
	await _wait_frames(1)
	_assert_true(cam.input_enabled, "VoidCamera input re-enabled after Resume.")

	# 8. Deselect via Close button
	game.world_panel.close_button.pressed.emit()
	await _wait_frames(1)
	_assert_true(not game.world_panel.visible, "WorldPanel hides on Close.")
	_assert_true(void_node.get_selected_world() == null, "Selected world cleared on Close.")

	print("=== Layer 2 Smoke Test Complete: %d checks, %d failures ===" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
