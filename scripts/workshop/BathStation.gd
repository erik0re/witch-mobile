class_name BathStation
extends RecipeStation
## Bath bombs: one dried herb and salt.


func _init() -> void:
	kind = "bath"
	table_name = "Bath Table"
	menu_title = "Bath bombs"
	empty_text = "Nothing to make"
	unlock_text = "Bath bombs"
	unlock_level = RenownUnlocks.BATH_LEVEL
	tint = Color(0.78, 0.86, 1.05)


func menu_recipes(level: int) -> Array[String]:
	return RenownUnlocks.baths(level).duplicate()


func recipe_unlocked(level: int, recipe: String) -> bool:
	return BathCatalog.is_bath(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return BathCatalog.ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if BathCatalog.is_bath(recipe):
		return BathCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if BathCatalog.is_bath(recipe):
		return BathCatalog.SET_SECONDS
	return 0.0
