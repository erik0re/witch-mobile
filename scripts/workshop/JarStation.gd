class_name JarStation
extends RecipeStation
## Spell jars. Bath bombs, incense, oils, and poultices have their own tables.


func _init() -> void:
	kind = "jar"
	table_name = "Jar Table"
	menu_title = "Spell jars"
	empty_text = "Nothing to make"
	unlock_text = "Spell jars"
	unlock_level = RenownUnlocks.JAR_LEVEL
	tint = Color(0.78, 0.92, 0.84)


func menu_recipes(level: int) -> Array[String]:
	return RenownUnlocks.jars(level).duplicate()


func recipe_unlocked(level: int, recipe: String) -> bool:
	return WorkshopCatalog.is_jar(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	if WorkshopCatalog.is_jar(recipe):
		return WorkshopCatalog.jar_ingredients(recipe)
	return []


func setup_seconds(recipe: String) -> float:
	if WorkshopCatalog.is_jar(recipe):
		return WorkshopCatalog.JAR_SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if WorkshopCatalog.is_jar(recipe):
		return WorkshopCatalog.JAR_SET_SECONDS
	return 0.0
