extends Control

## Modal popup allowing the player to reshape traits of an existing race (Layer 6).
## Increasing traits costs Primordial Energy; lowering traits is free.

signal stats_saved(species: SpeciesData)
signal cancelled

var _world: WorldData = null
var _species: SpeciesData = null

@onready var title_label: Label = $CenterContainer/PanelContainer/VBoxContainer/TitleLabel
@onready var subtitle_label: Label = $CenterContainer/PanelContainer/VBoxContainer/SubtitleLabel
@onready var hp_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/HpSlider
@onready var hp_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/HpVal
@onready var life_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/LifeSlider
@onready var life_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/LifeVal
@onready var str_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/StrSlider
@onready var str_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/StrVal
@onready var int_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/IntSlider
@onready var int_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/IntVal
@onready var adp_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/AdpSlider
@onready var adp_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/AdpVal
@onready var rep_slider: HSlider = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/RepSlider
@onready var rep_val: Label = $CenterContainer/PanelContainer/VBoxContainer/TraitsGrid/RepVal
@onready var cost_label: Label = $CenterContainer/PanelContainer/VBoxContainer/CostLabel
@onready var error_label: Label = $CenterContainer/PanelContainer/VBoxContainer/ErrorLabel
@onready var cancel_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CancelButton
@onready var save_btn: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/SaveButton


func _ready() -> void:
	visible = false
	cancel_btn.pressed.connect(_on_cancel)
	save_btn.pressed.connect(_on_save)
	for s in [hp_slider, life_slider, str_slider, int_slider, adp_slider, rep_slider]:
		s.value_changed.connect(func(_v: float) -> void: _refresh_cost())
	ResourceManager.energy_changed.connect(func(_b: float, _d: float, _r: String) -> void:
		if visible:
			_refresh_cost()
	)


func open_for_species(world: WorldData, sp: SpeciesData) -> void:
	_world = world
	_species = sp
	if world == null or sp == null:
		return
	title_label.text = "Edit Traits — %s" % sp.species_name
	subtitle_label.text = "%s • Evo %d • Raising stats spends Primordial Energy; lowering is free." % [sp.archetype, sp.evolution_level]
	hp_slider.value = sp.health
	life_slider.value = sp.lifespan
	str_slider.value = sp.strength
	int_slider.value = sp.intelligence
	adp_slider.value = sp.adaptability
	rep_slider.value = sp.reproduction_rate * 100.0
	error_label.text = ""
	_refresh_cost()
	visible = true
	save_btn.grab_focus()


func hide_popup() -> void:
	visible = false


func _refresh_cost() -> void:
	hp_val.text = "%.0f%%" % hp_slider.value
	life_val.text = "%.0f yr" % life_slider.value
	str_val.text = "%.0f" % str_slider.value
	int_val.text = "%.0f" % int_slider.value
	adp_val.text = "%.0f" % adp_slider.value
	rep_val.text = "%.0f%%" % rep_slider.value
	if _species == null:
		return

	var cost := SpeciesData.compute_edit_stats_cost(
		_species,
		hp_slider.value,
		life_slider.value,
		str_slider.value,
		int_slider.value,
		adp_slider.value,
		rep_slider.value / 100.0
	)
	var balance := ResourceManager.primordial_energy
	var ok := ResourceManager.can_afford(cost)
	cost_label.text = "Trait Cost: %.0f Energy  •  Balance: %.0f" % [cost, balance]
	cost_label.add_theme_color_override(
		"font_color",
		Color(0.96, 0.84, 0.44, 1.0) if ok else Color(0.98, 0.52, 0.48, 1.0)
	)
	save_btn.disabled = not ok
	error_label.text = "" if ok else "Insufficient Primordial Energy (need %.0f, have %.0f)." % [cost, balance]


func _on_save() -> void:
	if _world == null or _species == null:
		return
	var ok := WorldManager.edit_species_stats(
		_world.world_id,
		_species.species_id,
		hp_slider.value,
		life_slider.value,
		str_slider.value,
		int_slider.value,
		adp_slider.value,
		rep_slider.value / 100.0
	)
	if not ok:
		error_label.text = "Cannot save traits (insufficient Energy)."
		return
	visible = false
	stats_saved.emit(_species)


func _on_cancel() -> void:
	visible = false
	cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		_on_cancel()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
