class_name ItemCatalog
extends RefCounted

const ITEMS_DIR := "res://data/items/"

static var _items_by_id: Dictionary = {}
static var _display_names: Dictionary = {}
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_items_by_id.clear()
	var dir := DirAccess.open(ITEMS_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var item := load(ITEMS_DIR.path_join(file_name)) as ItemDefinition
			if item != null and not item.id.is_empty():
				_items_by_id[item.id] = item
		file_name = dir.get_next()
	dir.list_dir_end()


## Jewelry, bath bombs, incense, oils, poultices, rune sets, breads, cakes,
## and prestige decor placeholders have no file in ITEMS_DIR; each is built
## (and kept) the first time it's asked for.
static func get_item(item_id: String) -> ItemDefinition:
	ensure_loaded()
	if not _items_by_id.has(item_id):
		var built := JewelryCatalog.make_item(item_id)
		if built == null:
			built = BathCatalog.make_item(item_id)
		if built == null:
			built = SmudgeCatalog.make_item(item_id)
		if built == null:
			built = OilCatalog.make_item(item_id)
		if built == null:
			built = PoulticeCatalog.make_item(item_id)
		if built == null:
			built = RuneCatalog.make_item(item_id)
		if built == null:
			built = OvenCatalog.make_item(item_id)
		if built == null:
			built = IngotCatalog.make_item(item_id)
		if built == null:
			built = DyeCatalog.make_item(item_id)
		if built == null:
			built = CandleCatalog.make_item(item_id)
		if built == null:
			built = DecorCatalog.make_item(item_id)
		if built == null:
			return null
		_items_by_id[item_id] = built
	return _items_by_id[item_id]


static func get_display_name(item_id: String) -> String:
	if _display_names.has(item_id):
		return str(_display_names[item_id])
	var plant := RanchCatalog.plant_from_flavored_honey(item_id)
	var name := ""
	if not plant.is_empty():
		var herb := get_item(plant)
		var herb_name := herb.display_name if herb != null else plant.capitalize()
		name = "%s Honey" % herb_name
	else:
		var item := get_item(item_id)
		name = item.display_name if item != null else item_id.capitalize()
	_display_names[item_id] = name
	return name


static func get_icon(item_id: String) -> Texture2D:
	if RanchCatalog.is_flavored_honey(item_id):
		return get_icon(RanchCatalog.HONEY_ID)
	var item := get_item(item_id)
	return item.icon if item != null else null


static func has_tag(item_id: String, tag: String) -> bool:
	if item_id.is_empty() or tag.is_empty():
		return false
	var item := get_item(item_id)
	if item == null:
		return false
	return item.has_tag(tag)
