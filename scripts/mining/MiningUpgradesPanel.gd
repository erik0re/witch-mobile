class_name MiningUpgradesPanel
extends UpgradesPanel
## Mining upgrades: a second pet slot and a third pet slot. Mining opens at
## renown 25, so both extra slots stay locked until then, then they are bought.

var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Mining Upgrades"


func _build_rows() -> void:
	var icon: Texture2D = load("res://assets/minerals/salt.png")
	_slot2 = add_buy_row(&"mine_slot_2", icon, "Second Pet", GameState.try_buy_job_slot.bind("mining", 2))
	_slot3 = add_buy_row(&"mine_slot_3", icon, "Third Pet", GameState.try_buy_job_slot.bind("mining", 3))
	GameState.renown_changed.connect(_refresh)
	GameState.job_slots_changed.connect(_refresh)


func _refresh() -> void:
	set_pet_slot_row(_slot2, "mining", 2, RenownUnlocks.MINING_LEVEL)
	set_pet_slot_row(_slot3, "mining", 3, RenownUnlocks.MINING_LEVEL)
