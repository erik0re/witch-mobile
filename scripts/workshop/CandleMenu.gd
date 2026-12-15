class_name CandleMenu
extends SeedMenu
## "Candles" drop-up: one candle for the table that was tapped. The count is
## how many of that color the bag can pour right now.


func _title() -> String:
	return "Candles"


func _empty_text() -> String:
	return "No candle colors"


func _menu_items() -> Array[String]:
	var level := GameState.get_renown_level()
	if not RenownUnlocks.candle_unlocked(level):
		return []
	return RenownUnlocks.candles(level)


func _is_checked(color: String) -> bool:
	return GameState.is_candle_checked(color)


func _set_checked(color: String, checked: bool) -> void:
	GameState.set_candle_checked(color, checked)


func _cell_text(recipe: String) -> String:
	return "%s  x%d" % [
		ItemCatalog.get_display_name(recipe),
		GameState.candles_makeable(recipe),
	]


func _is_priority_random() -> bool:
	return GameState.candle_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_candle_priority_random(random)


func _set_order(colors: Array[String]) -> void:
	GameState.set_candle_priority_order(colors)


func _groups_checked() -> bool:
	return false
