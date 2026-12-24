class_name PoulticeStation
extends RecipeStation
## Herb poultices: dried herbs and honey, most of them with one tea.


func _init() -> void:
	kind = "poultice"
	table_name = "Poultice Table"
	menu_title = "Poultices"
	empty_text = "Nothing to make"
	unlock_text = "Poultices"
	unlock_level = RenownUnlocks.POULTICE_LEVEL
	tint = Color(0.95, 0.86, 0.74)


func menu_recipes(level: int) -> Array[String]:
	return RenownUnlocks.poultices(level).duplicate()


func recipe_unlocked(level: int, recipe: String) -> bool:
	return PoulticeCatalog.is_poultice(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return PoulticeCatalog.ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if PoulticeCatalog.is_poultice(recipe):
		return PoulticeCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if PoulticeCatalog.is_poultice(recipe):
		return PoulticeCatalog.SET_SECONDS
	return 0.0
