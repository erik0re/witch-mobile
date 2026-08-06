class_name ItemDefinition
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var icon: Texture2D
@export var tags: PackedStringArray = PackedStringArray()


func has_tag(tag: String) -> bool:
	return tag in tags
