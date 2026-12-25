class_name ForagingUpgradesPanel
extends UpgradesPanel
## Foraging upgrades: a second pet slot at renown 10 and a third at renown 20.
## Each row stays locked until that renown. The slots open on their own.

var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Foraging Upgrades"


func _build_rows() -> void:
	var icon: Texture2D = load("res://assets/plants/wheat_3.png")
	_slot2 = add_buy_row(&"forage_slot_2", icon, "Second Pet", _noop)
	_slot3 = add_buy_row(&"forage_slot_3", icon, "Third Pet", _noop)
	GameState.renown_changed.connect(_refresh)


func _refresh() -> void:
	_fill_slot(_slot2, 2, RenownUnlocks.FORAGE_SLOT2_LEVEL)
	_fill_slot(_slot3, 3, RenownUnlocks.FORAGE_SLOT3_LEVEL)


func _fill_slot(row: BuyRow, slot: int, need: int) -> void:
	var open := GameState.forage_slot_limit() >= slot
	row.owned_label.text = "Open" if open else "Locked"
	row.price_label.text = "Renown %d" % need
	row.button.text = "Open" if open else "Locked"
	row.button.disabled = true
	row.button.self_modulate = Color.WHITE


func _noop() -> bool:
	return false
