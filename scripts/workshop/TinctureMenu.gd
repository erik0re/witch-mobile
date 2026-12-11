class_name TinctureMenu
extends SeedMenu
## "Tinctures" drop-up: one row per dried herb in the bag. Checked tinctures
## are what the crafter brews, in top-to-bottom order (press and hold a row to
## drag it) or evenly at random.


func _title() -> String:
	return "Tinctures"


func _empty_text() -> String:
	return "No dried herbs"


func _menu_items() -> Array[String]:
	return GameState.tincture_priority_order()


func _is_checked(plant_id: String) -> bool:
	return GameState.is_tincture_checked(plant_id)


func _set_checked(plant_id: String, checked: bool) -> void:
	GameState.set_tincture_checked(plant_id, checked)


func _cell_text(plant_id: String) -> String:
	var dried := WorkshopCatalog.dried_id(plant_id)
	var name := ItemCatalog.get_display_name(WorkshopCatalog.tincture_id(plant_id))
	return "%s x%d" % [name, GameState.count_item(dried)]


func _is_priority_random() -> bool:
	return GameState.tincture_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_tincture_priority_random(random)


func _set_order(plant_ids: Array[String]) -> void:
	GameState.set_tincture_priority_order(plant_ids)


func _groups_checked() -> bool:
	return false
