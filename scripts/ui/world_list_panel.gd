extends PanelContainer

## Left-docked World Management list allowing world selection and creation.

signal create_world_requested
signal world_chosen(world_id: String)
signal network_requested

const ITEM_SCENE := preload("res://scenes/ui/world_list_item.tscn")

var _active_world_id: String = ""
var _collapsed: bool = false

@onready var count_label: Label = $VBoxContainer/HeaderRow/CountLabel
@onready var toggle_button: Button = $VBoxContainer/HeaderRow/ToggleButton
@onready var create_button: Button = $VBoxContainer/CreateWorldButton
@onready var network_button: Button = $VBoxContainer/NetworkButton
@onready var scroll_container: ScrollContainer = $VBoxContainer/ScrollContainer
@onready var list_container: VBoxContainer = $VBoxContainer/ScrollContainer/ListContainer


func _ready() -> void:
	UIStyles.apply_primary_button(create_button)
	UIStyles.apply_accent_button(network_button, Color("#5cb6f0"))
	create_button.pressed.connect(func() -> void: create_world_requested.emit())
	network_button.pressed.connect(func() -> void: network_requested.emit())
	toggle_button.pressed.connect(_on_toggle_pressed)


func refresh_worlds(worlds: Array[WorldData], active_world_id: String) -> void:
	_active_world_id = active_world_id
	count_label.text = "Worlds (%d)" % worlds.size()

	for child in list_container.get_children():
		child.queue_free()

	for data in worlds:
		if data == null:
			continue
		var item := ITEM_SCENE.instantiate()
		list_container.add_child(item)
		item.setup(data, data.world_id == _active_world_id)
		item.selected.connect(_on_item_selected)


func set_active_world(world_id: String) -> void:
	_active_world_id = world_id
	refresh_worlds(WorldManager.get_all_worlds(), _active_world_id)


func _on_item_selected(world_id: String) -> void:
	world_chosen.emit(world_id)


func _on_toggle_pressed() -> void:
	_collapsed = not _collapsed
	create_button.visible = not _collapsed
	network_button.visible = not _collapsed
	scroll_container.visible = not _collapsed
	toggle_button.text = "Show" if _collapsed else "Hide"
