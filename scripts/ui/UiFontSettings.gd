class_name UiFontSettings
extends RefCounted

## Project-wide UI font: Poco (FontVariation fixes vertical metrics for chip/textbox centering).
const FONT_PATH := "res://assets/ui/fonts/poco/PocoUI.tres"
const FALLBACK_FONT_PATH := "res://assets/ui/fonts/poco/Poco.ttf"
const DEFAULT_SIZE := 20

static var _font: Font


static func get_font(_font_id: String = "") -> Font:
	if _font != null:
		return _font
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	elif ResourceLoader.exists(FALLBACK_FONT_PATH):
		_font = _make_variation(load(FALLBACK_FONT_PATH) as Font)
	if _font == null:
		push_warning("UiFontSettings: missing font %s" % FONT_PATH)
	return _font


static func font_size_for(_font_id: String = "") -> int:
	return DEFAULT_SIZE


static func apply_to_tree(tree: SceneTree, _font_id: String = "") -> void:
	if tree == null:
		return
	var font := get_font()
	var theme := Theme.new()
	if font != null:
		theme.default_font = font
		ThemeDB.fallback_font = font
	theme.default_font_size = DEFAULT_SIZE
	ThemeDB.fallback_font_size = DEFAULT_SIZE
	_apply_cream_text_colors(theme)
	_apply_font_sizes(theme)
	tree.root.theme = theme


static func _make_variation(base: Font) -> Font:
	if base == null:
		return null
	var variation := FontVariation.new()
	variation.base_font = base
	## Poco's baked metrics leave a large empty ascent; pull glyphs into the visual center.
	variation.spacing_top = -5
	variation.spacing_bottom = -1
	variation.baseline_offset = -0.09
	return variation


static func _apply_font_sizes(theme: Theme) -> void:
	for type_name in ["Label", "RichTextLabel", "LineEdit", "TextEdit", "CheckBox", "CheckButton", "OptionButton", "Button", "MenuButton"]:
		theme.set_font_size("font_size", type_name, DEFAULT_SIZE)


static func _apply_cream_text_colors(theme: Theme) -> void:
	var cream := Color(0.9608, 0.9608, 0.8706, 1.0)
	var cream_pressed := cream.darkened(0.06)
	var cream_disabled := Color(cream, 0.55)
	for type_name in ["Label", "RichTextLabel", "LineEdit", "TextEdit", "CheckBox", "CheckButton", "OptionButton"]:
		theme.set_color("font_color", type_name, cream)
	for type_name in ["Button", "MenuButton"]:
		theme.set_color("font_color", type_name, cream)
		theme.set_color("font_hover_color", type_name, cream)
		theme.set_color("font_pressed_color", type_name, cream_pressed)
		theme.set_color("font_disabled_color", type_name, cream_disabled)
	theme.set_color("default_color", "RichTextLabel", cream)
