class_name RequestsPanel
extends PanelContainer
## Requests board, opened from the home menu. Three requests (easy, medium,
## hard). Turn in spends the asked-for items and grants twice the renown
## selling them would, plus their shop sale gold and a per-item bonus that
## rises by 1 gold every other renown level. A new request takes that slot
## after a wait, counted down on the empty card.

signal back_requested

const TITLE_FONT_SIZE := 26
const BODY_FONT_SIZE := 16
const ICON_PX := 28
const WAIT_CARD_HEIGHT := 72.0

## Countdown labels on waiting cards, by request index.
var _countdowns: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.style_paper_outline(self, 8.0)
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

	var scroll := DragScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	## Show-never (not disabled) so a wide line cannot raise this panel's
	## minimum width. Disabled would adopt the child's width and push the
	## paper outline past the home menu, off the screen.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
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
	_countdowns.clear()
	for i in GameState.requests.size():
		list.add_child(_make_card(i, GameState.requests[i]))


func _process(_delta: float) -> void:
	if _countdowns.is_empty() or not is_visible_in_tree():
		return
	var now := Time.get_unix_time_from_system()
	for index in _countdowns:
		if index >= GameState.requests.size():
			refresh()
			return
		var left := RequestBoard.seconds_left(GameState.requests[index], now)
		if left <= 0.0:
			refresh()
			return
		(_countdowns[index] as Label).text = _wait_text(left)


func _make_card(index: int, request: Dictionary) -> Control:
	var palette := ProfileMenuTheme.palette()
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium()))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	if RequestBoard.is_waiting(request):
		var wait := Label.new()
		wait.name = "Countdown"
		wait.text = _wait_text(RequestBoard.seconds_left(request, Time.get_unix_time_from_system()))
		wait.custom_minimum_size.y = WAIT_CARD_HEIGHT
		wait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wait.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
		wait.add_theme_color_override("font_color", palette.muted)
		box.add_child(wait)
		_countdowns[index] = wait
		return card

	var can_turn_in := true
	for line in request.get("lines", []):
		var item_id := str(line.get("item_id", ""))
		var need := int(line.get("count", 0))
		var have := GameState.count_item(item_id)
		if have < need:
			can_turn_in = false
		box.add_child(_make_line(item_id, have, need, palette))

	var reward := Label.new()
	reward.text = "+%d renown, +%dg" % [RequestBoard.xp_for_request(request), RequestBoard.gold_for_request(request)]
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	reward.add_theme_color_override("font_color", palette.subtitle)
	box.add_child(reward)

	var button := Button.new()
	button.text = "Turn in"
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not can_turn_in
	button.custom_minimum_size = Vector2(0, 40)
	MiniGameTheme.style_wood_button(button, palette)
	button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_font_size_override("font_size", 18)
	var slot := index
	button.pressed.connect(func() -> void:
		if DragScrollContainer.blocks_click(button):
			return
		_turn_in(slot)
	)
	box.add_child(button)
	return card


func _make_line(item_id: String, have: int, need: int, palette: MiniGameTheme.Palette) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = ItemCatalog.get_icon(item_id)
	icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var item_name := Label.new()
	item_name.text = ItemCatalog.get_display_name(item_id)
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item_name.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	item_name.add_theme_color_override("font_color", palette.text)
	row.add_child(item_name)
	var count := Label.new()
	count.text = "%d / %d" % [have, need]
	count.size_flags_horizontal = Control.SIZE_SHRINK_END
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	count.add_theme_color_override("font_color", palette.accent if have >= need else palette.muted)
	row.add_child(count)
	return row


func _wait_text(seconds: float) -> String:
	return "New request in %s" % RequestBoard.countdown_text(seconds)


func _turn_in(index: int) -> void:
	if GameState.complete_request(index):
		refresh()
