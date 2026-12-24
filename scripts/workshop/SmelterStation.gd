class_name SmelterStation
extends RecipeStation
## Smelting table: one metal ore becomes that metal's ingot. Marble stays a
## mine rock and is not smelted.


func _init() -> void:
	kind = "smelter"
	table_name = "Smelting Table"
	menu_title = "Smelting"
	empty_text = "Nothing to smelt"
	unlock_text = "Smelting table"
	unlock_level = RenownUnlocks.SMELT_LEVEL
	tint = Color(1.15, 0.62, 0.42)


func menu_recipes(level: int) -> Array[String]:
	return IngotCatalog.ids_for_ores(RenownUnlocks.ores(level))


func recipe_unlocked(level: int, recipe: String) -> bool:
	return IngotCatalog.is_ingot(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	var ore := IngotCatalog.ore_of(recipe)
	if ore.is_empty():
		return []
	return [ore]


func setup_seconds(recipe: String) -> float:
	if IngotCatalog.is_ingot(recipe):
		return IngotCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if IngotCatalog.is_ingot(recipe):
		return IngotCatalog.SMELT_SECONDS
	return 0.0
