class_name SpellMenu
extends Panel
## Cast menu: five ingredient squares like the workshop table, a type label
## under each square, the benefit, the total seconds, and Cast.

signal ingredient_requested(slot: int)
signal closed
signal cast_done

const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const SQUARE := 52.0
const LABEL_H := 30.0
const SLOT_W := 68.0

var fills: Array[String] = ["", "", "", "", ""]

var _benefit: Label
var _time_label: Label
var _cast: Button
var _squares: Array[Panel] = []
var _icons: Array[TextureRect] = []
var _type_labels: Array[Label] = []
var _scroll: DragScrollContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override("panel", MiniGameTheme.paper_menu_style())
	_build()
	refresh()


func clear_fills() -> void:
	fills = ["", "", "", "", ""]
	refresh()


func set_fill(slot: int, item_id: String) -> void:
	if slot < 0 or slot >= fills.size():
		return
	fills[slot] = item_id
	refresh()


func spell_type() -> String:
	for item_id in fills:
		var kind := SpellCatalog.spell_for_item(item_id)
		if not kind.is_empty():
			return kind
	return ""


func chosen_ids() -> Array[String]:
	var out: Array[String] = []
	for item_id in fills:
		if not item_id.is_empty():
			out.append(item_id)
	return out


func type_texts() -> Array[String]:
	var out: Array[String] = []
	for label in _type_labels:
		out.append(label.text)
	return out


func square_sizes() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for square in _squares:
		out.append(square.size)
	return out


func refresh() -> void:
	var kind := spell_type()
	var type_text := "any" if kind.is_empty() else SpellCatalog.type_label(kind)
	for i in _squares.size():
		var item_id := fills[i]
		_icons[i].texture = ItemCatalog.get_icon(item_id) if not item_id.is_empty() else null
		_icons[i].visible = _icons[i].texture != null
		_type_labels[i].text = type_text
		_squares[i].custom_minimum_size = Vector2(SQUARE, SQUARE)
		_squares[i].size = Vector2(SQUARE, SQUARE)
	var ready := _all_filled() and _still_owned() and _all_different()
	_cast.disabled = not ready
	if kind.is_empty():
		_benefit.text = "Fill all five squares to cast."
		_time_label.text = ""
	else:
		_benefit.text = SpellCatalog.benefit_of(kind)
		_time_label.text = "%d seconds" % SpellCatalog.seconds_for_items(chosen_ids())


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(func() -> void: closed.emit())
	header.add_child(back)
	var title := Label.new()
	title.text = "Cast a spell"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", INK)
	header.add_child(title)

	_scroll = DragScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	_scroll.add_child(body)

	for _i in SpellCatalog.SLOT_COUNT:
		_squares.append(_make_square(_i))
	body.add_child(_square_row([0, 1, 2]))
	body.add_child(_square_row([3, 4]))

	_benefit = Label.new()
	_benefit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_benefit.add_theme_font_size_override("font_size", 16)
	_benefit.add_theme_color_override("font_color", INK)
	body.add_child(_benefit)

	_time_label = Label.new()
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_font_size_override("font_size", 16)
	_time_label.add_theme_color_override("font_color", INK)
	body.add_child(_time_label)

	_cast = Button.new()
	_cast.text = "Cast"
	_cast.focus_mode = Control.FOCUS_NONE
	_cast.custom_minimum_size = Vector2(0, 44)
	MiniGameTheme.style_paper_button(_cast, ProfileMenuTheme.palette())
	_cast.pressed.connect(_on_cast)
	body.add_child(_cast)


func _make_square(slot: int) -> Panel:
	var square := Panel.new()
	square.name = "SpellSquare%d" % slot
	square.mouse_filter = Control.MOUSE_FILTER_STOP
	square.custom_minimum_size = Vector2(SQUARE, SQUARE)
	square.size = Vector2(SQUARE, SQUARE)
	square.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	square.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	square.add_theme_stylebox_override("panel", style)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(6, 6)
	icon.size = Vector2(SQUARE - 12, SQUARE - 12)
	icon.visible = false
	square.add_child(icon)
	square.gui_input.connect(_on_square_input.bind(slot))
	_icons.append(icon)
	return square


func _square_row(indexes: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for index in indexes:
		var slot := int(index)
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(SLOT_W, SQUARE + 2.0 + LABEL_H)
		cell.add_theme_constant_override("separation", 2)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(_squares[slot])
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(SLOT_W, LABEL_H)
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(label)
		_type_labels.append(label)
		row.add_child(cell)
	return row


func _on_square_input(event: InputEvent, slot: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if DragScrollContainer.blocks_click(_squares[slot]):
		return
	accept_event()
	ingredient_requested.emit(slot)


func _all_filled() -> bool:
	for item_id in fills:
		if item_id.is_empty():
			return false
	return true


func _all_different() -> bool:
	var seen := {}
	for item_id in fills:
		if item_id.is_empty() or seen.has(item_id):
			return false
		seen[item_id] = true
	return true


func _still_owned() -> bool:
	var need := {}
	for item_id in fills:
		need[item_id] = int(need.get(item_id, 0)) + 1
	for item_id in need:
		if GameState.count_item(str(item_id)) < int(need[item_id]):
			return false
	return true


func _on_cast() -> void:
	if not _all_filled() or not _still_owned() or not _all_different():
		return
	var kind := spell_type()
	if kind.is_empty():
		return
	var seconds := SpellCatalog.seconds_for_items(chosen_ids())
	for item_id in fills:
		if GameState.remove_item(item_id, 1) < 1:
			return
	GameState.cast_spell(kind, seconds)
	clear_fills()
	cast_done.emit()
