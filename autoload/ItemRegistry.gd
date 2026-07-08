extends Node


func _ready() -> void:
	ItemCatalog.ensure_loaded()


func get_item(item_id: String) -> ItemDefinition:
	return ItemCatalog.get_item(item_id)


func get_display_name(item_id: String) -> String:
	return ItemCatalog.get_display_name(item_id)


func get_icon(item_id: String) -> Texture2D:
	return ItemCatalog.get_icon(item_id)
