class_name TinctureMenu
extends SeedMenu
## "Teas" drop-up: one brew for the table that was tapped, including
## plants whose dried herb is not in the bag yet.


func _title() -> String:
	return "Dyes"


func _empty_text() -> String:
	return "No dried herbs"


func _menu_items() -> Array[String]:
	var level := GameState.get_renown_level()
	if not RenownUnlocks.tincture_unlocked(level):
		return []
	var plants: Array[String] = []
	for plant_id in RenownUnlocks.plants(level):
		if DyeCatalog.is_dye_plant(plant_id):
			plants.append(plant_id)
	return plants


func _is_checked(plant_id: String) -> bool:
	return GameState.is_tincture_checked(plant_id)


func _set_checked(plant_id: String, checked: bool) -> void:
	GameState.set_tincture_checked(plant_id, checked)


func _cell_text(plant_id: String) -> String:
	var dried := WorkshopCatalog.dried_id(plant_id)
	var dye_name := ItemCatalog.get_display_name(DyeCatalog.id_for(DyeCatalog.plant_color(plant_id)))
	return "%s x%d" % [dye_name, GameState.count_item(dried)]


func _is_priority_random() -> bool:
	return GameState.tincture_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_tincture_priority_random(random)


func _set_order(plant_ids: Array[String]) -> void:
	GameState.set_tincture_priority_order(plant_ids)


func _groups_checked() -> bool:
	return false
