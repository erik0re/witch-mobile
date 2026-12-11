class_name ForageLevelMenu
extends SeedMenu
## "Levels" drop-up centered above the foraging screen's hotbar: one cell per
## foraging level this renown has unlocked (level N at renown N). Exactly one
## is ticked (GameState.forage_level); it sets what the forager finds.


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
	GameState.clamp_forage_level()
	return ForageCatalog.unlocked_level_ids(GameState.get_renown_level())


func _is_checked(level_id: String) -> bool:
	return GameState.forage_level == level_id


## Ticking picks that level; the ticked level can't be unticked.
func _set_checked(level_id: String, checked: bool) -> void:
	if checked:
		GameState.set_forage_level(level_id)


func _cell_text(level_id: String) -> String:
	return ForageCatalog.level_name(level_id)


func _has_priority_toggle() -> bool:
	return false


func _can_reorder() -> bool:
	return false


func _groups_checked() -> bool:
	return false
