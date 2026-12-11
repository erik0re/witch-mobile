class_name RequestsPanel
extends PanelContainer
## Requests board, opened from the home menu. Three requests (easy, medium,
## hard). Turn in spends the asked-for plants and seeds and grants their
## renown XP; that request is replaced.

signal back_requested

const TITLE_FONT_SIZE := 26
const BODY_FONT_SIZE := 16
const ICON_PX := 28

const DIFFICULTY_COLOR := {
	RequestBoard.EASY: Color(0.24, 0.42, 0.26),
	RequestBoard.MEDIUM: Color(0.55, 0.38, 0.12),
	RequestBoard.HARD: Color(0.5, 0.18, 0.24),
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.apply_menu_frame(self, MiniGameTheme.MenuFrameKind.BRANCHES)
	var palette := ProfileMenuTheme.palette()

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "Body"
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back)
	var title := Label.new()
	title.text = "Requests"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", palette.title)
	header.add_child(title)
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var list := VBoxContainer.new()
	list.name = "RequestList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)


func refresh() -> void:
	GameState.ensure_requests()
	var list := find_child("RequestList", true, false) as VBoxContainer
	for child in list.get_children():
		child.queue_free()
	for i in GameState.requests.size():
		list.add_child(_make_card(i, GameState.requests[i]))


func _make_card(index: int, request: Dictionary) -> Control:
	var palette := ProfileMenuTheme.palette()
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium()))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var difficulty := str(request.get("difficulty", ""))
	var heading := Label.new()
	heading.text = RequestBoard.difficulty_label(difficulty)
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", DIFFICULTY_COLOR.get(difficulty, palette.title))
	box.add_child(heading)

	var ready := true
	for line in request.get("lines", []):
		var item_id := str(line.get("item_id", ""))
		var need := int(line.get("count", 0))
		var have := GameState.count_item(item_id)
		if have < need:
			ready = false
		box.add_child(_make_line(item_id, have, need, palette))

	var reward := Label.new()
	reward.text = "+%d renown" % RequestBoard.xp_for_request(request)
	reward.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	reward.add_theme_color_override("font_color", palette.subtitle)
	box.add_child(reward)

	var button := Button.new()
	button.text = "Turn in"
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not ready
	button.custom_minimum_size = Vector2(0, 40)
	MiniGameTheme.style_wood_button(button, palette)
	button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_font_size_override("font_size", 18)
	var slot := index
	button.pressed.connect(func() -> void: _turn_in(slot))
	box.add_child(button)
	return card


func _make_line(item_id: String, have: int, need: int, palette: MiniGameTheme.Palette) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = ItemCatalog.get_icon(item_id)
	icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var name := Label.new()
	name.text = ItemCatalog.get_display_name(item_id)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	name.add_theme_color_override("font_color", palette.text)
	row.add_child(name)
	var count := Label.new()
	count.text = "%d / %d" % [have, need]
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	count.add_theme_color_override("font_color", palette.accent if have >= need else palette.muted)
	row.add_child(count)
	return row


func _turn_in(index: int) -> void:
	if GameState.complete_request(index):
		refresh()
