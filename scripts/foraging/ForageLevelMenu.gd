class_name ForageLevelMenu
extends SeedMenu
## "Levels" paper button on the foraging job row: one cell per
## foraging level this renown has unlocked (level N at renown N). Exactly one
## is ticked (GameState.forage_level); it sets what the forager finds. Each
## cell lists the level's herbs and stone, so the menu is wider than the others.

## Nearly the 390 px screen width (×4 art scale).
const FORAGE_WIDTH_ART_PX := 94
## Long rows shrink their font down to this instead of trimming names.
const MIN_CELL_FONT_SIZE := 9


func _ready() -> void:
	super._ready()
	if not GameState.renown_changed.is_connected(_on_renown_changed):
		GameState.renown_changed.connect(_on_renown_changed)


func _on_renown_changed() -> void:
	if is_open():
		refresh()


func _title() -> String:
	return "Levels"


func _paper_header() -> bool:
	return true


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


## "Lv 3: Lavender, Thyme, Basil, Salt"
func _cell_text(level_id: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for item_id in ForageCatalog.level_item_ids(level_id):
		names.append(ItemCatalog.get_display_name(item_id))
	var number := ForageCatalog.level_name(level_id).trim_prefix("Level ")
	return "Lv %s: %s" % [number, ", ".join(names)]


func _width_art_px() -> int:
	return FORAGE_WIDTH_ART_PX


func _cell_font_size(text: String, width_px: float) -> int:
	var font := get_theme_font("font", "Label")
	var font_size := CELL_FONT_SIZE
	while font_size > MIN_CELL_FONT_SIZE and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width_px - 4.0:
		font_size -= 1
	return font_size


func _has_priority_toggle() -> bool:
	return false


func _can_reorder() -> bool:
	return false


func _groups_checked() -> bool:
	return false
