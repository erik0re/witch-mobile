class_name TutorialPopup
extends CanvasLayer
## A tutorial message on paper. Several pages step through with Next; the last
## one closes with OK. Tapping outside the paper does the same as the button.

signal closed

const LAYER := 61
const PANEL_WIDTH := 320.0
const TEXT_FONT_SIZE := 19

var pages: Array[String] = []
## Screen point to keep in view (the paper moves to the other half), or INF to center.
var keep_clear := Vector2.INF

var _page := 0
var _text: Label
var _button: Button


func _ready() -> void:
	layer = LAYER
	var palette := ProfileMenuTheme.palette()

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = HomeMenuOverlay.POPUP_DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_gui_input)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if keep_clear != Vector2.INF:
		var in_top_half := keep_clear.y < get_viewport().get_visible_rect().size.y * 0.5
		center.anchor_top = 0.5 if in_top_half else 0.0
		center.anchor_bottom = 1.0 if in_top_half else 0.5
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	MiniGameTheme.style_paper_page(panel)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	_text = Label.new()
	_text.name = "Text"
	_text.add_theme_font_size_override("font_size", TEXT_FONT_SIZE)
	_text.add_theme_color_override("font_color", palette.text)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var style := panel.get_theme_stylebox("panel")
	var margins := 0.0 if style == null else style.get_content_margin(SIDE_LEFT) + style.get_content_margin(SIDE_RIGHT)
	_text.custom_minimum_size.x = PANEL_WIDTH - margins
	box.add_child(_text)

	_button = Button.new()
	_button.name = "Button"
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(140, 48)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MiniGameTheme.style_wood_button(_button, palette)
	_button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	_button.add_theme_font_size_override("font_size", 20)
	_button.pressed.connect(_advance)
	box.add_child(_button)

	_show_page()


func _show_page() -> void:
	_text.text = pages[_page] if _page < pages.size() else ""
	_button.text = "Next" if _page < pages.size() - 1 else "OK"


func _advance() -> void:
	_page += 1
	if _page < pages.size():
		_show_page()
		return
	closed.emit()
	queue_free()


## Mouse only: a touch also arrives as an emulated click, and one tap must not
## skip two pages.
func _on_dim_gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_advance()
