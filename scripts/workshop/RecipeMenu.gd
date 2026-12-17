class_name RecipeMenu
extends SeedMenu
## Drop-up for one recipe table kind (a RecipeStation): picks the recipe for
## the table that was tapped. The count is how many the bag can make right now.

## Wider than the seed menus: stone settings have long names.
const RECIPE_WIDTH_ART_PX := 94

var station: RecipeStation


func _init(for_station: RecipeStation) -> void:
	station = for_station


func _title() -> String:
	return station.menu_title


func _empty_text() -> String:
	return station.empty_text


func _menu_items() -> Array[String]:
	var level := GameState.get_renown_level()
	if not station.unlocked(level):
		return []
	return station.menu_recipes(level)


func _is_checked(_recipe: String) -> bool:
	return false


func _set_checked(_recipe: String, _checked: bool) -> void:
	pass


func _cell_text(recipe: String) -> String:
	return "%s  x%d" % [
		ItemCatalog.get_display_name(recipe),
		GameState.recipes_makeable(station.kind, recipe),
	]


func _groups_checked() -> bool:
	return false


func _width_art_px() -> int:
	return RECIPE_WIDTH_ART_PX
