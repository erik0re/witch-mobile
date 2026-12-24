class_name RuneStation
extends RecipeStation
## Rune sets: five of one stone.


func _init() -> void:
	kind = "rune"
	table_name = "Rune Table"
	menu_title = "Rune sets"
	empty_text = "Nothing to make"
	unlock_text = "Rune sets"
	unlock_level = RenownUnlocks.RUNE_LEVEL
	tint = Color(0.72, 0.68, 0.9)


func menu_recipes(level: int) -> Array[String]:
	return RenownUnlocks.runes(level).duplicate()


func recipe_unlocked(level: int, recipe: String) -> bool:
	return RuneCatalog.is_rune(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return RuneCatalog.ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if RuneCatalog.is_rune(recipe):
		return RuneCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if RuneCatalog.is_rune(recipe):
		return RuneCatalog.SET_SECONDS
	return 0.0
