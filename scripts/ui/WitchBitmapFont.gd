class_name WitchBitmapFont
extends RefCounted

## Legacy alias — project UI font is Poco via UiFontSettings.
const DEFAULT_SIZE := UiFontSettings.DEFAULT_SIZE


static func get_font() -> Font:
	return UiFontSettings.get_font()


static func apply_project_default(tree: SceneTree) -> void:
	UiFontSettings.apply_to_tree(tree)
