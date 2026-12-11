class_name ItemShopMenu
extends SeedMenu
## "Items" drop-up for the item shop. Checked items sit in Active (drag to set
## sale priority). Unchecked items sit below in Inactive, A to Z. Ordered
## priority stocks the first active item; the Priority toggle can pick evenly
## at random instead.


func _title() -> String:
	return "Items"


func _empty_text() -> String:
	return "No items yet"


func _menu_items() -> Array[String]:
	return GameState.shop_priority_order()


func _is_checked(item_id: String) -> bool:
	return GameState.is_shop_item_checked(item_id)


func _set_checked(item_id: String, checked: bool) -> void:
	GameState.set_shop_item_checked(item_id, checked)


func _cell_text(item_id: String) -> String:
	return "%s x%d" % [ItemCatalog.get_display_name(item_id), GameState.count_item(item_id)]


func _is_priority_random() -> bool:
	return GameState.shop_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_shop_priority_random(random)


func _set_order(item_ids: Array[String]) -> void:
	GameState.set_shop_priority_order(item_ids)
