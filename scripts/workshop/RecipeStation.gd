class_name RecipeStation
extends RefCounted
## One kind of workshop table that makes a chosen recipe from a list of
## ingredients. The recipe id is the item it puts in the bag. GameState keeps
## each kind's tables, slots, and choices (recipe_tables); WorkshopFloor,
## IdleSim, the upgrades panel, and RecipeMenu read the rest from here.
## A new table type is a subclass listed in WorkshopStations.

## Id used in saves and table assignments ("jar").
var kind := ""
## Upgrades row ("Jar Table") and drop-up title ("Jars").
var table_name := ""
var menu_title := ""
var empty_text := ""
## Line on the renown level-up popup for the level that opens it.
var unlock_text := ""
var unlock_level := 1
var tint := Color.WHITE


func unlocked(level: int) -> bool:
	return level >= unlock_level


## Recipes listed in the drop-up, top to bottom.
func menu_recipes(_level: int) -> Array[String]:
	return []


## True when this renown may choose `recipe` on this table.
func recipe_unlocked(_level: int, _recipe: String) -> bool:
	return false


## What one craft consumes. An item listed twice is needed twice.
func ingredients(_recipe: String) -> Array[String]:
	return []


func is_recipe(recipe: String) -> bool:
	return not recipe.is_empty() and not ingredients(recipe).is_empty()


## How long the pet stands at the table to start `recipe`.
func setup_seconds(_recipe: String) -> float:
	return 2.0


## How long it then finishes on its own, before the pet's crafting level.
func craft_seconds(_recipe: String) -> float:
	return 30.0
