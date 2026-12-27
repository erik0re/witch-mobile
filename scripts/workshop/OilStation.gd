class_name OilStation
extends RecipeStation
## Plain oil from fresh hemp, elemental oils from plain oil and three herbs,
## and scented oils from plain oil and five of one dried plant.


func _init() -> void:
	kind = "oil"
	table_name = "Oil Table"
	menu_title = "Oils"
	empty_text = "Nothing to make"
	unlock_text = "Oils"
	unlock_level = RenownUnlocks.OIL_LEVEL
	tint = Color(1.05, 0.95, 0.68)


func menu_recipes(level: int) -> Array[String]:
	return RenownUnlocks.oils(level).duplicate()


func recipe_unlocked(level: int, recipe: String) -> bool:
	return OilCatalog.is_oil(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return OilCatalog.ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if OilCatalog.is_oil(recipe):
		return OilCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if OilCatalog.is_oil(recipe):
		return OilCatalog.SET_SECONDS
	return 0.0
