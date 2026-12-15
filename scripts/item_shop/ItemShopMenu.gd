class_name ItemShopMenu
extends SeedMenu
## Item list for one shop table. A tap chooses that item even when the bag
## has none; the shopkeeper stocks it later, once one is on hand.


func _title() -> String:
	return "Items"


func _empty_text() -> String:
	return "Nothing to sell yet"


func _menu_items() -> Array[String]:
	return ItemShopCatalog.sellable_ids(GameState.get_renown_level())


func _is_checked(item_id: String) -> bool:
	return GameState.is_shop_item_checked(item_id)


func _set_checked(item_id: String, checked: bool) -> void:
	GameState.set_shop_item_checked(item_id, checked)


func _cell_text(item_id: String) -> String:
	return "%s x%d" % [ItemCatalog.get_display_name(item_id), GameState.count_item(item_id)]


func _cell_price(item_id: String) -> String:
	return "%dg" % ItemShopCatalog.price_for(item_id)


func _is_priority_random() -> bool:
	return GameState.shop_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_shop_priority_random(random)


func _set_order(item_ids: Array[String]) -> void:
	GameState.set_shop_priority_order(item_ids)
