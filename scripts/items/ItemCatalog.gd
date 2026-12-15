class_name ItemCatalog
extends RefCounted

const ITEMS_DIR := "res://data/items/"

static var _items_by_id: Dictionary = {}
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


static func get_item(item_id: String) -> ItemDefinition:
	ensure_loaded()
	return _items_by_id.get(item_id, null)


static func get_display_name(item_id: String) -> String:
	var plant := ApiaryCatalog.plant_from_flavored_honey(item_id)
	if not plant.is_empty():
		var herb := get_item(plant)
		var herb_name := herb.display_name if herb != null else plant.capitalize()
		return "%s Honey" % herb_name
	var item := get_item(item_id)
	return item.display_name if item != null else item_id.capitalize()


static func get_icon(item_id: String) -> Texture2D:
	if ApiaryCatalog.is_flavored_honey(item_id):
		return get_icon(ApiaryCatalog.HONEY_ID)
	var item := get_item(item_id)
	return item.icon if item != null else null


static func get_tags(item_id: String) -> PackedStringArray:
	var item := get_item(item_id)
	if item == null:
		return PackedStringArray()
	return item.tags


static func has_tag(item_id: String, tag: String) -> bool:
	if item_id.is_empty() or tag.is_empty():
		return false
	var item := get_item(item_id)
	if item == null:
		return false
	return item.has_tag(tag)
