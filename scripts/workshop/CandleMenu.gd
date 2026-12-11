class_name CandleMenu
extends SeedMenu
## "Candles" drop-up: one row per candle color. Checked colors are what the
## crafter pours, in top-to-bottom order (press and hold a row to drag it) or
## evenly at random. The count is how many of that candle the bag can pour.


func _title() -> String:
	return "Candles"


func _empty_text() -> String:
	return "No candle colors"


func _menu_items() -> Array[String]:
	return GameState.candle_priority_order()


func _is_checked(color: String) -> bool:
	return GameState.is_candle_checked(color)


func _set_checked(color: String, checked: bool) -> void:
	GameState.set_candle_checked(color, checked)


func _cell_text(color: String) -> String:
	return "%s Candle  x%d" % [
		WorkshopCatalog.color_name(color),
		GameState.candles_makeable(color),
	]


func _is_priority_random() -> bool:
	return GameState.candle_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_candle_priority_random(random)


func _set_order(colors: Array[String]) -> void:
	GameState.set_candle_priority_order(colors)


func _groups_checked() -> bool:
	return false
