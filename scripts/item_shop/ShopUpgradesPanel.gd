class_name ShopUpgradesPanel
extends UpgradesPanel
## Shop upgrades: one row that buys the next table.

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

var _tables: BuyRow


func _title() -> String:
	return "Shop Upgrades"


func _build_rows() -> void:
	_tables = add_buy_row(&"buy_table", TABLE_TEX, "Shop Table", GameState.try_buy_shop_table)
	GameState.shop_tables_changed.connect(_refresh)


func _refresh() -> void:
	var owned := GameState.get_shop_table_count()
	set_row(_tables, "Owned %d / %d" % [owned, ItemShopCatalog.TABLE_COUNT], ItemShopCatalog.TABLE_PRICE, owned >= ItemShopCatalog.TABLE_COUNT)
