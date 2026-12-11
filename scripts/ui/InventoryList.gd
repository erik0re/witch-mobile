class_name InventoryList
extends CellList
## One cell per item (bag stacks summed): item icon, name, and total quantity.


func _ready() -> void:
	super._ready()
	if not GameState.bag_changed.is_connected(refresh):
		GameState.bag_changed.connect(refresh)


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


## [{ item_id, quantity }], one entry per item, A to Z by display name.
func _collect_items() -> Array[Dictionary]:
	GameState.ensure_bag_initialized()
	var totals := {}
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			continue
		totals[item_id] = int(totals.get(item_id, 0)) + quantity
	var items: Array[Dictionary] = []
	for item_id in totals:
		items.append({"item_id": item_id, "quantity": totals[item_id]})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var name_a := ItemCatalog.get_display_name(str(a["item_id"]))
		var name_b := ItemCatalog.get_display_name(str(b["item_id"]))
		var compared := name_a.nocasecmp_to(name_b)
		if compared == 0:
			return str(a["item_id"]) < str(b["item_id"])
		return compared < 0
	)
	return items
