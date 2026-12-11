class_name ItemDefinition
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var icon: Texture2D
@export var tags: PackedStringArray = PackedStringArray()
## Base gold the item sells for in the item shop (before the renown multiplier,
## see ItemShopCatalog.price_for).
@export var sale_cost: int = 100


func has_tag(tag: String) -> bool:
	return tag in tags
