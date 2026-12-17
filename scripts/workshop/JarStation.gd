class_name JarStation
extends RecipeStation
## Spell jars (one of each listed ingredient), and setting a stone into a ring,
## necklace, or crown from the smelting table.


func _init() -> void:
	kind = "jar"
	table_name = "Jar Table"
	menu_title = "Jars"
	empty_text = "No jars"
	unlock_text = "Spell jars"
	unlock_level = RenownUnlocks.JAR_LEVEL
	tint = Color(0.78, 0.92, 0.84)


## Jars this renown can make, then every stone setting the bag has a piece and stone for.
func menu_recipes(level: int) -> Array[String]:
	var out: Array[String] = RenownUnlocks.jars(level).duplicate()
	out.append_array(JewelryCatalog.settings_in_bag(level))
	return out


func recipe_unlocked(level: int, recipe: String) -> bool:
	if WorkshopCatalog.is_jar(recipe):
		return RenownUnlocks.has_item(level, recipe)
	return JewelryCatalog.set_unlocked(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	if WorkshopCatalog.is_jar(recipe):
		return WorkshopCatalog.jar_ingredients(recipe)
	return JewelryCatalog.set_ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if WorkshopCatalog.is_jar(recipe):
		return WorkshopCatalog.JAR_SETUP_SECONDS
	return JewelryCatalog.SET_SETUP_SECONDS


func craft_seconds(recipe: String) -> float:
	if WorkshopCatalog.is_jar(recipe):
		return WorkshopCatalog.JAR_SET_SECONDS
	return JewelryCatalog.SET_SECONDS
