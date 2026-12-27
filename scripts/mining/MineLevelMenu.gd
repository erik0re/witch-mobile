class_name MineLevelMenu
extends LevelSelectMenu
## Mining Levels: one paper row per unlocked floor, with a Go button.
## The row lists that floor's rocks and fossil.


func _ready() -> void:
	super._ready()
	if not GameState.renown_changed.is_connected(_on_renown_changed):
		GameState.renown_changed.connect(_on_renown_changed)


func _on_renown_changed() -> void:
	if is_open():
		refresh()


func _menu_items() -> Array[String]:
	GameState.clamp_mine_level()
	return MineCatalog.unlocked_level_ids(GameState.get_renown_level())


func _current_level() -> String:
	return GameState.mine_level


## "Lv 3: Tin, Citrine, Fluorite, Ammonite"
func _cell_text(level_id: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for item_id in MineCatalog.level_item_ids(level_id):
		names.append(ItemCatalog.get_display_name(item_id))
	var number := MineCatalog.level_name(level_id).trim_prefix("Level ")
	return "Lv %s: %s" % [number, ", ".join(names)]
