class_name WitchBitmapFont
extends RefCounted

## Pixel font built from assets/ui/witch_font_sheet.png (BMFont).
const FONT_PATH := "res://assets/ui/witch_pixel_font.fnt"
## Native glyph cell height in the sheet.
const NATIVE_SIZE := 32
## Comfortable default for phone UI (half native, nearest-scaled).
const DEFAULT_SIZE := 16

static var _font: Font


static func get_font() -> Font:
	if _font != null:
		return _font
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	return _font


static func apply_project_default(tree: SceneTree) -> void:
	var font := get_font()
	if font == null or tree == null:
		push_warning("WitchBitmapFont: could not load %s" % FONT_PATH)
		return
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = DEFAULT_SIZE
	tree.root.theme = theme
	ThemeDB.fallback_font = font
	ThemeDB.fallback_font_size = DEFAULT_SIZE
