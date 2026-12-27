class_name ForageLevelMenu
extends LevelSelectMenu
## Foraging Levels: one paper row per unlocked level, with a Go button.
## The row lists that level's herbs and stone.


func _ready() -> void:
	super._ready()
	if not GameState.renown_changed.is_connected(_on_renown_changed):
		GameState.renown_changed.connect(_on_renown_changed)


func _on_renown_changed() -> void:
	if is_open():
		refresh()


func _menu_items() -> Array[String]:
	GameState.clamp_forage_level()
	return ForageCatalog.unlocked_level_ids(GameState.get_renown_level())


func _current_level() -> String:
	return GameState.forage_level


## "Lv 3: Lavender, Thyme, Basil, Salt"
func _cell_text(level_id: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for item_id in ForageCatalog.level_item_ids(level_id):
		names.append(ItemCatalog.get_display_name(item_id))
	var number := ForageCatalog.level_name(level_id).trim_prefix("Level ")
	return "Lv %s: %s" % [number, ", ".join(names)]
