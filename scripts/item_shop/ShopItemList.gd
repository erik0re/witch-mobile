class_name ShopItemList
extends InventoryList
## The item picker for one shop table, as a home-menu list page: every item this
## renown can sell, even ones the bag has none of (the shopkeeper stocks it
## once one is on hand). Cells show the name, how many the bag holds, and the
## sale price. Sort by A to Z / Quantity / Price, and the filter can hide items
## the bag has none of.

const LIST_ID := &"shop_items"
## Key of the top row that empties the table.
const CLEAR_KEY := "__clear__"

## Set before opening: the table already has an item, so offer Clear.
var show_clear := false


func _source_quantities() -> Dictionary:
	var totals := {}
	for item_id in ItemShopCatalog.sellable_ids(GameState.get_renown_level()):
		totals[item_id] = GameState.count_item(item_id)
	return totals


func _source_keeps_name_order() -> bool:
	return true


func _has_sort() -> bool:
	return true


func _has_owned_filter() -> bool:
	return true


func _price_of(item_id: String) -> int:
	return ItemShopCatalog.price_for(item_id)


func _add_leading_cells() -> void:
	if show_clear:
		_add_cell(CLEAR_KEY, null, "Clear table", "Take the item off")


func _add_item_cell(item_id: String, quantity: int) -> void:
	_add_cell(
		item_id,
		ItemCatalog.get_icon(item_id),
		ItemCatalog.get_display_name(item_id),
		"x%d" % quantity,
		"%dg" % _price_of(item_id)
	)


func _empty_message() -> String:
	if _filter.is_empty() and not _owned_only:
		return "Nothing to sell yet"
	return "Nothing matches"
