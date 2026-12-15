class_name MineLevelMenu
extends SeedMenu
## "Levels" drop-up on the mining screen. Level 1 opens at renown 15; each
## later renown opens the next mining level.


func _ready() -> void:
	super._ready()
	if not GameState.renown_changed.is_connected(_on_renown_changed):
		GameState.renown_changed.connect(_on_renown_changed)


func _on_renown_changed() -> void:
	if is_open():
		refresh()


func _title() -> String:
	return "Levels"


func _empty_text() -> String:
	return "No levels"


func _menu_items() -> Array[String]:
	GameState.clamp_mine_level()
	return MineCatalog.unlocked_level_ids(GameState.get_renown_level())


func _is_checked(level_id: String) -> bool:
	return GameState.mine_level == level_id


func _set_checked(level_id: String, checked: bool) -> void:
	if checked:
		GameState.set_mine_level(level_id)


func _cell_text(level_id: String) -> String:
	return MineCatalog.level_name(level_id)


func _has_priority_toggle() -> bool:
	return false


func _can_reorder() -> bool:
	return false


func _groups_checked() -> bool:
	return false
