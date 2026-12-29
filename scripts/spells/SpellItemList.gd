class_name SpellItemList
extends CraftIngredientList
## Owned spell ingredients. Before a type is chosen, every spell type is listed.
## After that, only the chosen type, minus ingredients already in another square.

var spell_type := ""


func _ready() -> void:
	show_filter = false
	super._ready()


func _source_quantities() -> Dictionary:
	var totals := {}
	GameState.ensure_bag_initialized()
	var bag := {}
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		var quantity := int(slot.get("quantity", 0))
		if item_id.is_empty() or quantity <= 0:
			continue
		bag[item_id] = int(bag.get(item_id, 0)) + quantity
	for item_id in bag:
		var id := str(item_id)
		if id in slot_exclude:
			continue
		var kind := SpellCatalog.spell_for_item(id)
		if kind.is_empty():
			continue
		if not spell_type.is_empty() and kind != spell_type:
			continue
		totals[id] = bag[item_id]
	return totals


func _empty_message() -> String:
	return "Nothing of this type in the bag"
