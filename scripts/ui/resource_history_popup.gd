extends Control

## Modal popup displaying Primordial Energy balance, totals, and transaction history.

signal closed

@onready var balance_value: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryGrid/BalanceValue
@onready var income_value: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryGrid/IncomeValue
@onready var expense_value: Label = $CenterContainer/PanelContainer/VBoxContainer/SummaryGrid/ExpenseValue
@onready var history_text: RichTextLabel = $CenterContainer/PanelContainer/VBoxContainer/HistoryBox/HistoryText
@onready var close_button: Button = $CenterContainer/PanelContainer/VBoxContainer/ButtonRow/CloseButton


func _ready() -> void:
	visible = false
	close_button.pressed.connect(hide_popup)
	ResourceManager.history_updated.connect(_on_history_updated)


func open_popup() -> void:
	refresh()
	visible = true
	close_button.grab_focus()


func hide_popup() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	balance_value.text = "%.0f / %.0f" % [ResourceManager.primordial_energy, ResourceManager.MAX_ENERGY]
	income_value.text = "+%.0f" % ResourceManager.total_income
	expense_value.text = "-%.0f" % ResourceManager.total_expense

	var entries := ResourceManager.get_energy_history()
	if entries.is_empty():
		history_text.text = "No transactions recorded yet."
		return

	var lines := PackedStringArray()
	for entry in entries:
		var tick_val: int = int(entry.get("tick", 0))
		var kind: String = String(entry.get("kind", "income"))
		var amount: float = float(entry.get("amount", 0.0))
		var reason: String = String(entry.get("reason", ""))
		var bal: float = float(entry.get("balance_after", 0.0))
		var color_hex := "#8ce0a0" if kind == "income" else "#fa847a"
		var sign_str := "+" if kind == "income" else "-"
		lines.append(
			"[color=#8ea3c2]Yr %d[/color]   [color=%s]%s%.0f[/color]   %s   [color=#9fb3d1](bal %.0f)[/color]"
			% [tick_val, color_hex, sign_str, amount, reason, bal]
		)
	history_text.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_pause_menu"):
		hide_popup()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _on_history_updated() -> void:
	if visible:
		refresh()
