class_name RenownLevelUpPopup
extends CanvasLayer
## Shown when renown reaches a new level. Lists that level's benefits.
## Dismissed with OK. The hub holds this until the away report is closed.

signal closed

const LAYER := 61
const PANEL_WIDTH := 300.0
const SCREEN_MARGIN := 24.0
const SCROLL_GUTTER := 16.0

var _level := 1
var _panel: PanelContainer
var _scroll: DragScrollContainer
var _list: VBoxContainer


func setup(level: int) -> void:
	_level = level


func _ready() -> void:
	layer = LAYER
	var palette := ProfileMenuTheme.palette()

	var dim := ColorRect.new()
	dim.color = HomeMenuOverlay.POPUP_DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	MiniGameTheme.style_paper_page(_panel)
	center.add_child(_panel)

	var inner := _content_width()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var title := _label("Renown Level Up!", 24, palette.title)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var level := _label("Lvl %d" % _level, 22, palette.title)
	level.name = "Level"
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(level)

	var heading := _label("Benefits", 18, palette.title)
	heading.name = "Benefits"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)

	_scroll = DragScrollContainer.new()
	_scroll.name = "ListScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.name = "BenefitsList"
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_list)

	var text_w := maxf(80.0, inner - SCROLL_GUTTER)
	for line in RenownUnlocks.level_up_benefits(_level):
		var benefit := _label(line, 16, palette.text)
		benefit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		benefit.custom_minimum_size.x = text_w
		_list.add_child(benefit)

	var ok := Button.new()
	ok.name = "OkButton"
	ok.text = "OK"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(140, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MiniGameTheme.style_wood_button(ok, palette)
	ok.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	ok.add_theme_font_size_override("font_size", 20)
	ok.pressed.connect(_on_ok)
	box.add_child(ok)

	_fit_to_screen()
	get_viewport().size_changed.connect(_fit_to_screen)


func _content_width() -> float:
	var style := _panel.get_theme_stylebox("panel")
	if style == null:
		return PANEL_WIDTH
	return PANEL_WIDTH - style.get_content_margin(SIDE_LEFT) - style.get_content_margin(SIDE_RIGHT)


func _fit_to_screen() -> void:
	if _panel == null or _scroll == null or _list == null:
		return
	var view_h := get_viewport().get_visible_rect().size.y
	var max_panel := maxf(160.0, view_h - SCREEN_MARGIN * 2.0)
	_scroll.custom_minimum_size.y = 0
	var chrome := _panel.get_combined_minimum_size().y
	var list_h := _list.get_combined_minimum_size().y
	var room := max_panel - chrome
	_scroll.custom_minimum_size.y = clampf(list_h, 0.0, maxf(0.0, room))


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _on_ok() -> void:
	closed.emit()
	queue_free()
