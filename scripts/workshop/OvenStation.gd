class_name OvenStation
extends RecipeStation
## Oven: bread from an egg and dried wheat, pancakes from dried wheat, milk,
## and an egg, or cake from dried sugar cane, milk, and eggs. Magic recipes
## add dried spices or herbs.


func _init() -> void:
	kind = "oven"
	table_name = "Oven"
	menu_title = "Oven"
	empty_text = "Nothing to bake"
	unlock_text = "Oven"
	unlock_level = RenownUnlocks.oven_level()
	tint = Color(1.15, 0.72, 0.42)


func menu_recipes(level: int) -> Array[String]:
	var out: Array[String] = RenownUnlocks.breads(level).duplicate()
	out.append_array(RenownUnlocks.pancakes(level))
	out.append_array(RenownUnlocks.cakes(level))
	return out


func recipe_unlocked(level: int, recipe: String) -> bool:
	return OvenCatalog.is_baked(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return OvenCatalog.ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if OvenCatalog.is_baked(recipe):
		return OvenCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if OvenCatalog.is_baked(recipe):
		return OvenCatalog.BAKE_SECONDS
	return 0.0
