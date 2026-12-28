class_name PetLevelUpPopup
extends CanvasLayer
## Shown when one of a pet's job skills reaches a new level. Name, picture,
## the new level, and the bonus that level gives. Dismissed with OK.

signal closed

const LAYER := 61
const PANEL_WIDTH := 300.0
const SCREEN_MARGIN := 24.0
const PORTRAIT_SIZE := 96.0

var _notice: Dictionary = {}
var _panel: PanelContainer
var _scroll: DragScrollContainer
var _list: VBoxContainer


func setup(notice: Dictionary) -> void:
	_notice = notice.duplicate(true)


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

	var title := _label("Pet Level Up!", 24, palette.title)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = PetCatalog.icon_texture(str(_notice.get("pet_type", "")), int(PORTRAIT_SIZE))
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait)

	var pet_name := str(_notice.get("name", "")).strip_edges()
	if pet_name.is_empty():
		pet_name = PetCatalog.display_name(str(_notice.get("pet_type", "")))
	var name_label := _label(pet_name, 22, palette.title)
	name_label.name = "PetName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)

	var job := str(_notice.get("job", ""))
	var level := _label("%s Lv %d" % [PetLevels.job_name(job), int(_notice.get("level", 1))], 20, palette.title)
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

	var benefit := _label(PetStatsPanel.bonus_text_for_level(job, int(_notice.get("level", 1))), 16, palette.text)
	benefit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	benefit.custom_minimum_size.x = maxf(80.0, inner - 16.0)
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
