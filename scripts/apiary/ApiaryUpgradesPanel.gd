class_name ApiaryUpgradesPanel
extends UpgradesPanel
## Apiary upgrades. The first row buys another hive, up to six. The second
## row buys a flower plot for a hive that doesn't have one yet.

const HIVE_TEX := preload("res://assets/apiary/honey.png")

var _hives: BuyRow
var _plots: BuyRow


func _title() -> String:
	return "Apiary Upgrades"


func _build_rows() -> void:
	_hives = add_buy_row(&"buy_hive", HIVE_TEX, GameState.try_buy_apiary_hive)
	_plots = add_buy_row(&"buy_apiary_plot", FarmCatalog.DRY_DIRT_TEX, GameState.try_buy_apiary_plot)
	GameState.apiary_upgrades_changed.connect(_refresh)


func _refresh() -> void:
	var hives := GameState.get_apiary_hive_count()
	var hives_full := hives >= ApiaryCatalog.MAX_HIVES
	set_row(_hives, "Hives %d / %d" % [hives, ApiaryCatalog.MAX_HIVES], ApiaryCatalog.HIVE_PRICE, hives_full)
	var plots := GameState.get_apiary_plot_count()
	set_row(_plots, "Plots %d / %d" % [plots, hives], ApiaryCatalog.PLOT_PRICE, plots >= hives, "Full" if hives_full else "One per hive")
