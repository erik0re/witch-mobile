class_name CraftIngredientList
extends InventoryList
## Bag items of one ingredient type, for a workshop square.
## Sort by A to Z, Quantity, or Price. No filter button.

var slot_type := ""


func _source_quantities() -> Dictionary:
	var totals := {}
	var bag := super._source_quantities()
	for item_id in bag:
		if WorkshopRecipes.item_fits_type(str(item_id), slot_type):
			totals[item_id] = bag[item_id]
	return totals


func _has_sort() -> bool:
	return true


func _empty_message() -> String:
	return "Nothing of this type in the bag"


func _add_leading_cells() -> void:
	_add_cell("__clear__", null, "Clear square", "Take this ingredient off")
