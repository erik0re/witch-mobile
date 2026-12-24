class_name SmudgeStation
extends RecipeStation
## Incense: fresh hemp and one dried herb. Save kind stays "smudge".


func _init() -> void:
	kind = "smudge"
	table_name = "Incense Table"
	menu_title = "Incense"
	empty_text = "Nothing to make"
	unlock_text = "Incense"
	unlock_level = RenownUnlocks.SMUDGE_LEVEL
	tint = Color(0.9, 0.82, 0.62)


func menu_recipes(level: int) -> Array[String]:
	return RenownUnlocks.smudges(level).duplicate()


func recipe_unlocked(level: int, recipe: String) -> bool:
	return SmudgeCatalog.is_smudge(recipe) and RenownUnlocks.has_item(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	return SmudgeCatalog.ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if SmudgeCatalog.is_smudge(recipe):
		return SmudgeCatalog.SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if SmudgeCatalog.is_smudge(recipe):
		return SmudgeCatalog.SET_SECONDS
	return 0.0
