class_name FarmUpgradesPanel
extends UpgradesPanel
## Farm upgrades: one row that buys the next plot, plus a second pet slot at
## renown 10 and a third at renown 20. Extra slots are bought after they unlock.

var _plots: BuyRow
var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Farm Upgrades"


func _build_rows() -> void:
	_plots = add_buy_row(&"buy_plot", FarmCatalog.DRY_DIRT_TEX, "Farm Plot", GameState.try_buy_farm_plot)
	_slot2 = add_buy_row(&"farm_slot_2", FarmCatalog.DRY_DIRT_TEX, "Second Pet", GameState.try_buy_job_slot.bind("farm", 2))
	_slot3 = add_buy_row(&"farm_slot_3", FarmCatalog.DRY_DIRT_TEX, "Third Pet", GameState.try_buy_job_slot.bind("farm", 3))
	GameState.farm_plots_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)
	GameState.job_slots_changed.connect(_refresh)


func _refresh() -> void:
	var owned := GameState.get_farm_plot_count()
	set_row(_plots, "Owned %d / %d" % [owned, FarmCatalog.PLOT_COUNT], FarmCatalog.PLOT_PRICE, owned >= FarmCatalog.PLOT_COUNT)
	set_pet_slot_row(_slot2, "farm", 2, RenownUnlocks.FARM_LEVEL)
	set_pet_slot_row(_slot3, "farm", 3, RenownUnlocks.FARM_LEVEL)
