class_name CraftIngredientList
extends InventoryList
## Bag items that can go in one workshop square.
## Sort by A to Z, Quantity, or Price. No filter button.

var slot_type := ""
## Specific item this square wants. Empty when any item of the type fits.
var slot_want := ""


func _source_quantities() -> Dictionary:
	var totals := {}
	var bag := super._source_quantities()
	var slot := {"type": slot_type, "want": slot_want}
	for item_id in bag:
		if WorkshopRecipes.item_fits_slot(str(item_id), slot):
			totals[item_id] = bag[item_id]
	return totals


func _has_sort() -> bool:
	return true


func _empty_message() -> String:
	if not slot_want.is_empty() and not WorkshopRecipes.want_accepts_type(slot_want):
		return "None of that item in the bag"
	return "Nothing of this type in the bag"


func _add_leading_cells() -> void:
	_add_cell("__clear__", null, "Clear square", "Take this ingredient off")
