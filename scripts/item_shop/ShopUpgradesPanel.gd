class_name ShopUpgradesPanel
extends UpgradesPanel
## Shop upgrades: one row per table tier. A locked tier stays disabled until
## its renown. Buy adds a new table of that tier.

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

var _rows: Array[BuyRow] = []


func _title() -> String:
	return "Shop Upgrades"


func _build_rows() -> void:
	for tier in ItemShopCatalog.TIER_COUNT:
		var row := add_buy_row(
			StringName("buy_table_%d" % tier),
			TABLE_TEX,
			ItemShopCatalog.tier_name(tier),
			GameState.try_buy_shop_table.bind(tier)
		)
		row.cell.self_modulate = ItemShopCatalog.tier_tint(tier)
		_rows.append(row)
	GameState.shop_tables_changed.connect(_refresh)
	GameState.renown_changed.connect(_refresh)


func _refresh() -> void:
	var owned := GameState.get_shop_table_count()
	var full := owned >= ItemShopCatalog.TABLE_COUNT
	var renown := GameState.get_renown_level()
	for tier in _rows.size():
		var row := _rows[tier]
		var bonus := int(round(ItemShopCatalog.tier_bonus(tier) * 100.0))
		var owned_text := "Regular sale" if bonus <= 0 else "+%d%% sale" % bonus
		if full:
			set_row(row, "Tables %d / %d" % [owned, ItemShopCatalog.TABLE_COUNT], ItemShopCatalog.tier_price(tier), true)
		elif not ItemShopCatalog.tier_unlocked(tier, renown):
			set_row(row, owned_text, ItemShopCatalog.tier_price(tier), true, "Renown %d" % ItemShopCatalog.tier_unlock(tier))
			row.button.text = "Locked"
		else:
			set_row(row, owned_text, ItemShopCatalog.tier_price(tier), false)
			row.button.text = "Buy"
