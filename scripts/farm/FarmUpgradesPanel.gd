class_name FarmUpgradesPanel
extends UpgradesPanel
## Farm upgrades: one row that buys the next plot, plus a second pet slot at
## renown 10 and a third at renown 20.

var _plots: BuyRow
var _slot2: BuyRow
var _slot3: BuyRow


func _title() -> String:
	return "Farm Upgrades"


func _build_rows() -> void:
	_plots = add_buy_row(&"buy_plot", FarmCatalog.DRY_DIRT_TEX, "Farm Plot", GameState.try_buy_farm_plot)
	_slot2 = add_buy_row(&"farm_slot_2", FarmCatalog.DRY_DIRT_TEX, "Second Pet", _noop)
	_slot3 = add_buy_row(&"farm_slot_3", FarmCatalog.DRY_DIRT_TEX, "Third Pet", _noop)
	GameState.farm_plots_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)


func _refresh() -> void:
	var owned := GameState.get_farm_plot_count()
	set_row(_plots, "Owned %d / %d" % [owned, FarmCatalog.PLOT_COUNT], FarmCatalog.PLOT_PRICE, owned >= FarmCatalog.PLOT_COUNT)
	_fill_slot(_slot2, 2)
	_fill_slot(_slot3, 3)


func _fill_slot(row: BuyRow, slot: int) -> void:
	var open := GameState.farm_slot_limit() >= slot
	var need := RenownUnlocks.job_slot_renown(slot, RenownUnlocks.FARM_LEVEL)
	row.owned_label.text = "Open" if open else "Locked"
	row.price_label.text = "Renown %d" % need
	row.button.text = "Open" if open else "Locked"
	row.button.disabled = true
	row.button.self_modulate = Color.WHITE


func _noop() -> bool:
	return false
