class_name FarmUpgradesPanel
extends UpgradesPanel
## Farm upgrades: one row that buys the next plot.

var _plots: BuyRow


func _title() -> String:
	return "Farm Upgrades"


func _build_rows() -> void:
	_plots = add_buy_row(&"buy_plot", FarmCatalog.DRY_DIRT_TEX, "Farm Plot", GameState.try_buy_farm_plot)
	GameState.farm_plots_changed.connect(_refresh)


func _refresh() -> void:
	var owned := GameState.get_farm_plot_count()
	set_row(_plots, "Owned %d / %d" % [owned, FarmCatalog.PLOT_COUNT], FarmCatalog.PLOT_PRICE, owned >= FarmCatalog.PLOT_COUNT)
