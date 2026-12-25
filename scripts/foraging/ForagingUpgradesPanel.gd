class_name ForagingUpgradesPanel
extends UpgradesPanel
## Foraging upgrades: a second pet slot at renown 10 and a third at renown 20.
## Each slot stays locked until that renown, then it is bought here.

var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Foraging Upgrades"


func _build_rows() -> void:
	var icon: Texture2D = load("res://assets/plants/wheat_3.png")
	_slot2 = add_buy_row(&"forage_slot_2", icon, "Second Pet", GameState.try_buy_job_slot.bind("foraging", 2))
	_slot3 = add_buy_row(&"forage_slot_3", icon, "Third Pet", GameState.try_buy_job_slot.bind("foraging", 3))
	GameState.renown_changed.connect(_refresh)
	GameState.job_slots_changed.connect(_refresh)


func _refresh() -> void:
	set_pet_slot_row(_slot2, "foraging", 2, 1)
	set_pet_slot_row(_slot3, "foraging", 3, 1)
