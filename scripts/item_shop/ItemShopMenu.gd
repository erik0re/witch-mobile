class_name ItemShopMenu
extends SeedMenu
## "Items" drop-up for the item shop: every item in the bag, each with a
## checkbox. The shopkeeper pet puts checked items out on empty tables.


func _title() -> String:
	return "Items"


func _empty_text() -> String:
	return "No items yet"


func _menu_items() -> Array[String]:
	var out: Array[String] = []
	GameState.ensure_bag_initialized()
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		if not item_id.is_empty() and int(slot.get("quantity", 0)) > 0 and item_id not in out:
			out.append(item_id)
	return out


func _is_checked(item_id: String) -> bool:
	return GameState.is_shop_item_checked(item_id)


func _set_checked(item_id: String, checked: bool) -> void:
	GameState.set_shop_item_checked(item_id, checked)


func _cell_text(item_id: String) -> String:
	return "%s x%d" % [ItemCatalog.get_display_name(item_id), GameState.count_item(item_id)]
