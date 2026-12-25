class_name MiningUpgradesPanel
extends UpgradesPanel
## Mining upgrades: a second pet slot and a third pet slot. Mining opens at
## renown 25, so both extra slots stay locked until then.

var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Mining Upgrades"


func _build_rows() -> void:
	var icon: Texture2D = load("res://assets/minerals/salt.png")
	_slot2 = add_buy_row(&"mine_slot_2", icon, "Second Pet", _noop)
	_slot3 = add_buy_row(&"mine_slot_3", icon, "Third Pet", _noop)
	GameState.renown_changed.connect(_refresh)


func _refresh() -> void:
	_fill_slot(_slot2, 2)
	_fill_slot(_slot3, 3)


func _fill_slot(row: BuyRow, slot: int) -> void:
	var open := GameState.mining_slot_limit() >= slot
	var need := RenownUnlocks.job_slot_renown(slot, RenownUnlocks.MINING_LEVEL)
	row.owned_label.text = "Open" if open else "Locked"
	row.price_label.text = "Renown %d" % need
	row.button.text = "Open" if open else "Locked"
	row.button.disabled = true
	row.button.self_modulate = Color.WHITE


func _noop() -> bool:
	return false
