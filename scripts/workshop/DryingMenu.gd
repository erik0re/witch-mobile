class_name DryingMenu
extends SeedMenu
## "Drying Station" drop-up: one plant for the hook that was tapped, including
## plants the bag does not have yet. The pet hangs that plant on that hook.


func _title() -> String:
	return "Drying Station"


func _empty_text() -> String:
	return "No plants yet"


func _menu_items() -> Array[String]:
	var level := GameState.get_renown_level()
	if not RenownUnlocks.drying_unlocked(level):
		return []
	return RenownUnlocks.plants(level)


func _is_checked(plant_id: String) -> bool:
	return GameState.is_drying_checked(plant_id)


func _set_checked(plant_id: String, checked: bool) -> void:
	GameState.set_drying_checked(plant_id, checked)


func _cell_text(plant_id: String) -> String:
	return "%s x%d" % [ItemCatalog.get_display_name(plant_id), GameState.count_item(plant_id)]


func _is_priority_random() -> bool:
	return GameState.drying_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_drying_priority_random(random)


func _set_order(plant_ids: Array[String]) -> void:
	GameState.set_drying_priority_order(plant_ids)


func _groups_checked() -> bool:
	return false
