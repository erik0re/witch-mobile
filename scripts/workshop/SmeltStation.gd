class_name SmeltStation
extends RecipeStation
## Smelting table: melts ore into a ring, necklace, or crown of that metal.


func _init() -> void:
	kind = "smelt"
	table_name = "Smelting Table"
	menu_title = "Smelting"
	empty_text = "No metal yet"
	unlock_text = "Smelting table"
	unlock_level = RenownUnlocks.SMELT_LEVEL
	tint = Color(1.2, 0.8, 0.68)


func menu_recipes(level: int) -> Array[String]:
	return JewelryCatalog.unlocked_pieces(level)


func recipe_unlocked(level: int, recipe: String) -> bool:
	return JewelryCatalog.piece_unlocked(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return JewelryCatalog.smelt_ingredients(recipe)


func setup_seconds(_recipe: String) -> float:
	return JewelryCatalog.SMELT_SETUP_SECONDS


func craft_seconds(recipe: String) -> float:
	return JewelryCatalog.smelt_seconds(recipe)
