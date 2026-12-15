class_name JarMenu
extends SeedMenu
## "Jars" drop-up: one jar for the table that was tapped. The count is how
## many of that jar the bag can seal right now.


func _title() -> String:
	return "Jars"


func _empty_text() -> String:
	return "No jars"


func _menu_items() -> Array[String]:
	var level := GameState.get_renown_level()
	if not RenownUnlocks.jar_unlocked(level):
		return []
	return RenownUnlocks.jars(level)


func _is_checked(jar_id: String) -> bool:
	return GameState.is_jar_checked(jar_id)


func _set_checked(jar_id: String, checked: bool) -> void:
	GameState.set_jar_checked(jar_id, checked)


func _cell_text(jar_id: String) -> String:
	return "%s  x%d" % [
		ItemCatalog.get_display_name(jar_id),
		GameState.jars_makeable(jar_id),
	]


func _is_priority_random() -> bool:
	return GameState.jar_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_jar_priority_random(random)


func _set_order(jars: Array[String]) -> void:
	GameState.set_jar_priority_order(jars)


func _groups_checked() -> bool:
	return false
