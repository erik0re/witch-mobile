class_name InventoryList
extends CellList
## One cell per item (bag stacks summed): item icon, name, and total quantity.


func refresh() -> void:
	_clear()
	var items := _collect_items()
	if items.is_empty():
		_add_empty_message("Your inventory is empty")
	for entry in items:
		var item_id: String = entry["item_id"]
		_add_cell(
			item_id,
			ItemCatalog.get_icon(item_id),
			ItemCatalog.get_display_name(item_id),
			"x%d" % entry["quantity"]
		)


## [{ item_id, quantity }] in bag order, one entry per item.
func _collect_items() -> Array[Dictionary]:
	GameState.ensure_bag_initialized()
	var order: Array[String] = []
	var totals := {}
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			continue
		if not totals.has(item_id):
			order.append(item_id)
			totals[item_id] = 0
		totals[item_id] += quantity
	var items: Array[Dictionary] = []
	for item_id in order:
		items.append({"item_id": item_id, "quantity": totals[item_id]})
	return items
