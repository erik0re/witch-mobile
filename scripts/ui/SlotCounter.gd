class_name SlotCounter
extends Control
## Point / distance readout using 4-slot counter art; swaps to 7-slot above 9999.

const FOUR_DIGIT_MAX := 9999

@export var display_scale := 2.5
@export var digit_color := Color(0.18, 0.12, 0.08, 1.0)

var value: int = 0:
	set(v):
		value = maxi(0, v)
		_refresh()

var _bg: TextureRect
var _label: Label
var _using_seven := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg = TextureRect.new()
	_bg.name = "Bg"
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_label = Label.new()
	_label.name = "Digits"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_color", digit_color)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_label)
	_refresh()


func set_value(v: int) -> void:
	value = v


func _refresh() -> void:
	if _bg == null or _label == null:
		return
	var use_seven := value > FOUR_DIGIT_MAX
	if use_seven != _using_seven or _bg.texture == null:
		_using_seven = use_seven
		var tex: Texture2D = (
			WoodlandUi.counter_7_texture() if use_seven else WoodlandUi.counter_4_texture()
		)
		_bg.texture = tex
		var base := tex.get_size() if tex != null else Vector2(35, 16)
		custom_minimum_size = base * display_scale
		size = custom_minimum_size
	_label.add_theme_font_size_override("font_size", maxi(10, int(10.0 * display_scale * 0.55)))
	_label.text = str(value)
