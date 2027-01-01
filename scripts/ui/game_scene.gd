extends Control

## Game Scene integrating Primordial Void, World Creation/Management, pixel-art World View,
## Time Simulation controls, Primordial Energy HUD, and Layer 1–4 popups.

enum PendingConfirmAction {
	NONE,
	RETURN_TO_MAIN_MENU,
	EXIT_GAME,
}

var _pending_action: PendingConfirmAction = PendingConfirmAction.NONE
var _in_world_view: bool = false

@onready var primordial_void: Node2D = $PrimordialVoid
@onready var world_view: Control = $HUDLayer/WorldView
@onready var world_list_panel: PanelContainer = $HUDLayer/WorldListPanel
@onready var world_panel: PanelContainer = $HUDLayer/WorldPanel
@onready var sim_bar: PanelContainer = $HUDLayer/SimBar
@onready var year_label: Label = $HUDLayer/SimBar/HBoxContainer/YearLabel
@onready var pause_sim_button: Button = $HUDLayer/SimBar/HBoxContainer/PauseSimButton
@onready var speed_1_button: Button = $HUDLayer/SimBar/HBoxContainer/Speed1Button
@onready var speed_2_button: Button = $HUDLayer/SimBar/HBoxContainer/Speed2Button
@onready var speed_4_button: Button = $HUDLayer/SimBar/HBoxContainer/Speed4Button
@onready var energy_label: Label = $HUDLayer/SimBar/HBoxContainer/EnergyLabel
@onready var energy_delta_label: Label = $HUDLayer/SimBar/HBoxContainer/EnergyDeltaLabel
@onready var ledger_button: Button = $HUDLayer/SimBar/HBoxContainer/LedgerButton
@onready var create_world_popup: Control = $HUDLayer/CreateWorldPopup
@onready var rename_world_popup: Control = $HUDLayer/RenameWorldPopup
@onready var resource_history_popup: Control = $HUDLayer/ResourceHistoryPopup
@onready var create_species_popup: Control = $HUDLayer/CreateSpeciesPopup
@onready var species_info_popup: Control = $HUDLayer/SpeciesInfoPopup
@onready var edit_species_popup: Control = $HUDLayer/EditSpeciesPopup
@onready var civ_info_popup: Control = $HUDLayer/CivilizationInfoPopup
@onready var divine_upgrade_popup: Control = $HUDLayer/DivineUpgradePopup
@onready var world_network_popup: Control = $HUDLayer/WorldNetworkPopup
@onready var save_load_popup: Control = $HUDLayer/SaveLoadPopup
@onready var save_load_top_button: Button = $HUDLayer/TopBar/HBoxContainer/SaveLoadTopButton
@onready var pause_save_load_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseSaveLoadButton
@onready var view_badge_label: Label = $HUDLayer/TopBar/HBoxContainer/ViewBadgeLabel
@onready var camera_controls: Control = $HUDLayer/CameraControls
@onready var zoom_out_button: Button = $HUDLayer/CameraControls/HBoxContainer/ZoomOutButton
@onready var zoom_label: Label = $HUDLayer/CameraControls/HBoxContainer/ZoomLabel
@onready var zoom_in_button: Button = $HUDLayer/CameraControls/HBoxContainer/ZoomInButton
@onready var reset_view_button: Button = $HUDLayer/CameraControls/HBoxContainer/ResetViewButton
@onready var menu_button: Button = $HUDLayer/TopBar/HBoxContainer/MenuButton
@onready var settings_button: Button = $HUDLayer/TopBar/HBoxContainer/SettingsButton
@onready var main_menu_button: Button = $HUDLayer/TopBar/HBoxContainer/MainMenuButton
@onready var pause_overlay: Control = $HUDLayer/PauseOverlay
@onready var resume_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/ResumeButton
@onready var pause_settings_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseSettingsButton
@onready var pause_main_menu_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseMainMenuButton
@onready var pause_exit_button: Button = $HUDLayer/PauseOverlay/CenterContainer/PausePanel/VBoxContainer/PauseExitButton
@onready var info_popup: Control = $HUDLayer/InfoPopup
@onready var confirm_popup: Control = $HUDLayer/ConfirmPopup


func _ready() -> void:
	pause_overlay.visible = false
	world_view.visible = false
	world_panel.visible = false
	create_world_popup.visible = false
	rename_world_popup.visible = false
	resource_history_popup.visible = false
	create_species_popup.visible = false
	species_info_popup.visible = false
	edit_species_popup.visible = false
	civ_info_popup.visible = false
	divine_upgrade_popup.visible = false
	world_network_popup.visible = false
	save_load_popup.visible = false
	view_badge_label.text = "Primordial Void"
	UIStyles.apply_accent_button(save_load_top_button, Color("#56b8c4"))
	UIStyles.apply_accent_button(ledger_button, Color("#e8c454"))
	UIStyles.apply_danger_button(pause_exit_button)

	save_load_top_button.pressed.connect(_on_open_save_load)
	pause_save_load_button.pressed.connect(_on_open_save_load)
	menu_button.pressed.connect(_on_toggle_pause_menu)
	settings_button.pressed.connect(_on_settings_pressed)
	main_menu_button.pressed.connect(_on_main_menu_requested)

	resume_button.pressed.connect(_on_resume_pressed)
	pause_settings_button.pressed.connect(_on_settings_pressed)
	pause_main_menu_button.pressed.connect(_on_main_menu_requested)
	pause_exit_button.pressed.connect(_on_exit_requested)

	confirm_popup.confirmed.connect(_on_confirm_accepted)
	confirm_popup.cancelled.connect(_on_confirm_cancelled)
	info_popup.closed.connect(_on_info_closed)

	primordial_void.world_selected.connect(_on_world_selected)
	primordial_void.world_deselected.connect(_on_world_deselected)
	primordial_void.enter_world_requested.connect(_on_enter_world_view)
	primordial_void.camera_zoom_changed.connect(_on_camera_zoom_changed)

	world_list_panel.create_world_requested.connect(_on_open_create_world)
	world_list_panel.world_chosen.connect(_on_world_chosen_from_list)
	world_list_panel.network_requested.connect(_on_open_world_network)

	create_world_popup.world_created.connect(_on_world_created)
	create_world_popup.cancelled.connect(_on_modal_closed)

	rename_world_popup.world_renamed.connect(_on_world_renamed)
	rename_world_popup.cancelled.connect(_on_modal_closed)

	resource_history_popup.closed.connect(_on_modal_closed)
	create_species_popup.species_created.connect(_on_species_created)
	create_species_popup.cancelled.connect(_on_modal_closed)
	species_info_popup.create_species_requested.connect(_on_open_create_species)
	species_info_popup.edit_species_requested.connect(_on_open_edit_species)
	species_info_popup.closed.connect(_on_modal_closed)
	edit_species_popup.stats_saved.connect(_on_species_stats_saved)
	edit_species_popup.cancelled.connect(_on_modal_closed)
	civ_info_popup.closed.connect(_on_modal_closed)
	divine_upgrade_popup.closed.connect(_on_modal_closed)
	world_network_popup.closed.connect(_on_modal_closed)
	world_network_popup.focus_world_requested.connect(_on_world_chosen_from_list)
	save_load_popup.closed.connect(_on_modal_closed)
	save_load_popup.state_loaded.connect(_on_save_state_loaded)

	world_panel.focus_requested.connect(_on_focus_selected_world)
	world_panel.enter_world_requested.connect(_on_panel_enter_world)
	world_panel.rename_requested.connect(_on_open_rename_world)
	world_panel.close_requested.connect(_on_world_panel_closed)

	world_view.return_to_void_requested.connect(_on_return_to_void)
	world_view.create_species_requested.connect(_on_open_create_species)
	world_view.inspect_species_requested.connect(_on_open_species_info)
	world_view.inspect_civs_requested.connect(_on_open_civ_info)
	world_view.open_divine_upgrades_requested.connect(_on_open_divine_upgrades)

	zoom_out_button.pressed.connect(_on_zoom_out_pressed)
	zoom_in_button.pressed.connect(_on_zoom_in_pressed)
	reset_view_button.pressed.connect(_on_reset_view_pressed)

	pause_sim_button.pressed.connect(func() -> void: SimulationManager.toggle_pause())
	speed_1_button.pressed.connect(func() -> void: SimulationManager.set_speed(1))
	speed_2_button.pressed.connect(func() -> void: SimulationManager.set_speed(2))
	speed_4_button.pressed.connect(func() -> void: SimulationManager.set_speed(4))
	ledger_button.pressed.connect(_on_open_ledger)

	SimulationManager.tick_advanced.connect(_on_simulation_tick)
	SimulationManager.time_state_changed.connect(_on_time_state_changed)
	ResourceManager.energy_changed.connect(_on_energy_changed)
	WorldManager.world_created.connect(func(_d: WorldData) -> void: _refresh_world_list())

	if GameManager.pending_load_slot >= 0:
		var slot := GameManager.pending_load_slot
		GameManager.pending_load_slot = -1
		if SaveManager.load_slot(slot) == OK:
			_on_save_state_loaded()
		else:
			info_popup.show_info("Load Error", SaveManager.last_error)

	_refresh_world_list()
	_refresh_sim_bar()
	_sync_void_input_state()
	for b in [save_load_top_button, menu_button, settings_button, main_menu_button, ledger_button, resume_button, pause_settings_button, pause_save_load_button, pause_main_menu_button, pause_exit_button]:
		UIStyles.wire_button_motion(b)
	primordial_void.play_intro_drift()
	AudioManager.play_void_music()


func _exit_tree() -> void:
	SimulationManager.set_simulation_active(false)
	SimulationManager.set_input_enabled(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause_menu"):
		if (
			confirm_popup.visible
			or info_popup.visible
			or create_world_popup.visible
			or rename_world_popup.visible
			or resource_history_popup.visible
			or create_species_popup.visible
			or species_info_popup.visible
			or edit_species_popup.visible
			or civ_info_popup.visible
			or divine_upgrade_popup.visible
			or world_network_popup.visible
			or save_load_popup.visible
		):
			return
		_on_toggle_pause_menu()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func is_in_world_view() -> bool:
	return _in_world_view


func enter_world_view(data: WorldData) -> void:
	if data == null:
		return
	_in_world_view = true
	world_view.display_world(data)
	world_view.visible = true
	world_view.pivot_offset = world_view.size * 0.5
	world_view.scale = Vector2(0.95, 0.95)
	world_view.modulate.a = 0.0
	var enter_tw := create_tween().set_parallel(true)
	enter_tw.tween_property(world_view, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	enter_tw.tween_property(world_view, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	world_panel.visible = false
	world_list_panel.visible = false
	camera_controls.visible = false
	view_badge_label.text = "World View — %s" % data.world_name
	AudioManager.play_world_music(data)
	_sync_void_input_state()


func return_to_void() -> void:
	_in_world_view = false
	world_view.visible = false
	world_list_panel.visible = true
	camera_controls.visible = true
	view_badge_label.text = "Primordial Void"
	var selected: WorldData = primordial_void.get_selected_world()
	if selected != null:
		world_panel.show_world(selected)
	_refresh_world_list()
	AudioManager.play_void_music()
	_sync_void_input_state()


func _refresh_world_list() -> void:
	world_list_panel.refresh_worlds(WorldManager.get_all_worlds(), primordial_void.selected_world_id)


func _refresh_sim_bar() -> void:
	year_label.text = "Year %d" % SimulationManager.get_total_ticks()
	var paused := SimulationManager.is_paused()
	var spd := SimulationManager.get_speed_multiplier()
	pause_sim_button.text = "Play" if paused else "Pause"
	speed_1_button.disabled = (not paused and spd == 1)
	speed_2_button.disabled = (not paused and spd == 2)
	speed_4_button.disabled = (not paused and spd == 4)
	_update_energy_display(ResourceManager.primordial_energy, ResourceManager.last_energy_delta)


func _update_energy_display(balance: float, last_delta: float) -> void:
	energy_label.text = "Energy: %.0f" % balance
	if last_delta > 0.05:
		energy_delta_label.text = "(+%.0f)" % last_delta
		energy_delta_label.add_theme_color_override("font_color", Color(0.55, 0.88, 0.63, 1.0))
	elif last_delta < -0.05:
		energy_delta_label.text = "(%.0f)" % last_delta
		energy_delta_label.add_theme_color_override("font_color", Color(0.98, 0.52, 0.48, 1.0))
	else:
		energy_delta_label.text = ""


func _sync_void_input_state() -> void:
	var modal_open := (
		pause_overlay.visible
		or confirm_popup.visible
		or info_popup.visible
		or create_world_popup.visible
		or rename_world_popup.visible
		or resource_history_popup.visible
		or create_species_popup.visible
		or species_info_popup.visible
		or edit_species_popup.visible
		or civ_info_popup.visible
		or divine_upgrade_popup.visible
		or world_network_popup.visible
		or save_load_popup.visible
	)
	primordial_void.set_input_enabled(not (_in_world_view or modal_open))
	SimulationManager.set_simulation_active(not pause_overlay.visible)
	SimulationManager.set_input_enabled(not modal_open)


func _on_simulation_tick(tick_number: int) -> void:
	year_label.text = "Year %d" % tick_number
	primordial_void.refresh_planet_statuses()
	world_panel.refresh_active_world()
	if _in_world_view and world_view.active_world != null:
		world_view.update_world_labels(world_view.active_world)
		AudioManager.play_world_music(world_view.active_world)
	if species_info_popup.visible:
		species_info_popup.refresh()
	if civ_info_popup.visible:
		civ_info_popup.refresh()
	if world_network_popup.visible:
		world_network_popup.refresh()
	SaveManager.autosave_if_due(tick_number)


func _on_open_save_load() -> void:
	pause_overlay.visible = false
	save_load_popup.open_popup(false)
	UIStyles.animate_popup_in(save_load_popup)
	_sync_void_input_state()


func _on_save_state_loaded() -> void:
	if _in_world_view:
		_in_world_view = false
		world_view.visible = false
		world_list_panel.visible = true
		camera_controls.visible = true
		view_badge_label.text = "Primordial Void"
	primordial_void.rebuild_planets()
	primordial_void.refresh_planet_statuses()
	world_panel.hide_panel()
	_refresh_world_list()
	_refresh_sim_bar()
	_sync_void_input_state()
	for b in [save_load_top_button, menu_button, settings_button, main_menu_button, ledger_button, resume_button, pause_settings_button, pause_save_load_button, pause_main_menu_button, pause_exit_button]:
		UIStyles.wire_button_motion(b)
	primordial_void.play_intro_drift()
	AudioManager.play_void_music()


func _on_open_world_network() -> void:
	world_network_popup.open_popup()
	UIStyles.animate_popup_in(world_network_popup)
	_sync_void_input_state()


func _on_open_civ_info(world: WorldData) -> void:
	civ_info_popup.open_for_world(world)
	UIStyles.animate_popup_in(civ_info_popup)
	_sync_void_input_state()


func _on_open_divine_upgrades() -> void:
	divine_upgrade_popup.open_popup()
	UIStyles.animate_popup_in(divine_upgrade_popup)
	_sync_void_input_state()


func _on_open_create_species(world: WorldData) -> void:
	create_species_popup.open_for_world(world)
	UIStyles.animate_popup_in(create_species_popup)
	_sync_void_input_state()


func _on_open_species_info(world: WorldData) -> void:
	species_info_popup.open_for_world(world)
	UIStyles.animate_popup_in(species_info_popup)
	_sync_void_input_state()


func _on_open_edit_species(world: WorldData, sp: SpeciesData) -> void:
	edit_species_popup.open_for_species(world, sp)
	UIStyles.animate_popup_in(edit_species_popup)
	_sync_void_input_state()


func _on_species_stats_saved(_sp: SpeciesData) -> void:
	world_panel.refresh_active_world()
	if _in_world_view and world_view.active_world != null:
		world_view.update_world_labels(world_view.active_world)
		AudioManager.play_world_music(world_view.active_world)
		species_info_popup.open_for_world(world_view.active_world)
	_sync_void_input_state()


func _on_species_created(sp: SpeciesData) -> void:
	world_panel.refresh_active_world()
	if _in_world_view and world_view.active_world != null:
		world_view.update_world_labels(world_view.active_world)
		AudioManager.play_world_music(world_view.active_world)
		if world_view._rail_mode == world_view.RailMode.LIFE and sp != null:
			world_view.select_species_brush(sp.species_id)
	_sync_void_input_state()


func _on_time_state_changed(_is_paused: bool, _speed: int) -> void:
	_refresh_sim_bar()


func _on_energy_changed(new_balance: float, last_delta: float, _reason: String) -> void:
	_update_energy_display(new_balance, last_delta)


func _on_open_ledger() -> void:
	resource_history_popup.open_popup()
	UIStyles.animate_popup_in(resource_history_popup)
	_sync_void_input_state()


func _on_open_create_world() -> void:
	create_world_popup.open_popup()
	UIStyles.animate_popup_in(create_world_popup)
	_sync_void_input_state()


func _on_world_created(data: WorldData) -> void:
	AudioManager.play_world_create()
	_refresh_world_list()
	if data != null:
		primordial_void.select_world_by_id(data.world_id, true)
	_sync_void_input_state()


func _on_world_chosen_from_list(world_id: String) -> void:
	primordial_void.select_world_by_id(world_id, true)


func _on_open_rename_world() -> void:
	var selected: WorldData = primordial_void.get_selected_world()
	if selected == null:
		return
	rename_world_popup.open_for_world(selected)
	_sync_void_input_state()


func _on_world_renamed(world_id: String, new_name: String) -> void:
	_refresh_world_list()
	var selected: WorldData = primordial_void.get_selected_world()
	if selected != null and selected.world_id == world_id:
		world_panel.show_world(selected)
		if _in_world_view:
			world_view.update_world_labels(selected)
			view_badge_label.text = "World View — %s" % new_name
	_sync_void_input_state()


func _on_modal_closed() -> void:
	_sync_void_input_state()


func _on_world_selected(data: WorldData) -> void:
	if not _in_world_view:
		world_panel.show_world(data)
	_refresh_world_list()


func _on_world_deselected() -> void:
	world_panel.hide_panel()
	_refresh_world_list()


func _on_focus_selected_world() -> void:
	primordial_void.focus_selected_world()


func _on_panel_enter_world() -> void:
	var selected: WorldData = primordial_void.get_selected_world()
	if selected != null:
		enter_world_view(selected)


func _on_enter_world_view(data: WorldData) -> void:
	enter_world_view(data)


func _on_world_panel_closed() -> void:
	primordial_void.deselect_world()


func _on_return_to_void() -> void:
	return_to_void()


func _on_camera_zoom_changed(new_zoom: float) -> void:
	zoom_label.text = "%d%%" % int(round(new_zoom * 100.0))


func _on_zoom_in_pressed() -> void:
	primordial_void.zoom_in()


func _on_zoom_out_pressed() -> void:
	primordial_void.zoom_out()


func _on_reset_view_pressed() -> void:
	primordial_void.reset_camera()


func _on_toggle_pause_menu() -> void:
	pause_overlay.visible = not pause_overlay.visible
	_sync_void_input_state()
	if pause_overlay.visible:
		UIStyles.animate_popup_in(pause_overlay)
		resume_button.grab_focus()
	else:
		menu_button.grab_focus()


func _on_resume_pressed() -> void:
	pause_overlay.visible = false
	_sync_void_input_state()
	menu_button.grab_focus()


func _on_settings_pressed() -> void:
	var err := SceneManager.go_to_settings()
	if err != OK:
		info_popup.show_info(
			"Navigation Error",
			"Failed to open Settings (error code %d)." % err
		)
		_sync_void_input_state()


func _on_main_menu_requested() -> void:
	_pending_action = PendingConfirmAction.RETURN_TO_MAIN_MENU
	confirm_popup.show_confirm(
		"Return to Main Menu",
		"Return to the Main Menu from the Game Scene?",
		"Main Menu",
		"Cancel"
	)
	_sync_void_input_state()


func _on_exit_requested() -> void:
	_pending_action = PendingConfirmAction.EXIT_GAME
	confirm_popup.show_confirm(
		"Exit Game",
		"Are you sure you want to exit %s?" % GameManager.GAME_TITLE,
		"Exit",
		"Stay"
	)
	_sync_void_input_state()


func _on_confirm_accepted() -> void:
	var action := _pending_action
	_pending_action = PendingConfirmAction.NONE
	_sync_void_input_state()
	if action == PendingConfirmAction.RETURN_TO_MAIN_MENU:
		var err := SceneManager.go_to_main_menu()
		if err != OK:
			info_popup.show_info(
				"Navigation Error",
				"Failed to return to the Main Menu (error code %d)." % err
			)
			_sync_void_input_state()
	elif action == PendingConfirmAction.EXIT_GAME:
		SceneManager.quit_game()


func _on_confirm_cancelled() -> void:
	_pending_action = PendingConfirmAction.NONE
	_sync_void_input_state()
	if pause_overlay.visible:
		resume_button.grab_focus()
	else:
		main_menu_button.grab_focus()


func _on_info_closed() -> void:
	_sync_void_input_state()
	menu_button.grab_focus()
