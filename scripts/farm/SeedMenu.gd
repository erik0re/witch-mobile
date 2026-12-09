class_name SeedMenu
extends Control
## "Seeds" drop-up in the farm's bottom-left, just above the hotbar. Tapping the
## header unfolds a list of the bag's plantable seeds upward, one cell each with
## a checkbox. Checked seeds (GameState.farm_seed_checks) get planted by the
## farm pet whenever there's an empty plot. ItemShopMenu reuses this with its own
## title, items, and checks via the hooks below.
##
## This control is the header; the cell list sits above it (negative y) and
## scrolls once it would run past MENU_TOP_LIMIT.

signal checks_changed

const CLOSED_TEX := preload("res://assets/farm/seed_menu_closed.png")
const OPEN_TEX := preload("res://assets/farm/seed_menu_open.png")
const CELL_TEX := preload("res://assets/farm/seed_cell.png")
const ART_SCALE := 4
## Regions in art pixels (header + cells are 36×8).
const HEADER_TEXT_RECT := Rect2i(3, 1, 24, 7)
const CHECK_RECT := Rect2i(2, 2, 5, 5)
const CELL_TEXT_RECT := Rect2i(10, 1, 25, 7)
const CELL_GAP_ART_PX := 0
const HEADER_FONT_SIZE := 18
const CELL_FONT_SIZE := 14
const CHECK_COLOR := Color8(51, 47, 6)
## The unfolded list never reaches above this screen y (keeps clear of the top HUD).
const MENU_TOP_LIMIT := 130.0
## A press that moves farther than this is a scroll, not a checkbox tap.
const TAP_SLOP_PX := 12.0

var _open := false
var _header: TextureRect
var _scroll: ScrollContainer
var _list: VBoxContainer
var _press_pos := Vector2.INF


## --- Hooks ----------------------------------------------------------------------


func _title() -> String:
	return "Seeds"


func _empty_text() -> String:
	return "No seeds yet"


## Item ids to list, first one nearest the header.
func _menu_items() -> Array[String]:
	var out: Array[String] = []
	GameState.ensure_bag_initialized()
	for slot in GameState.bag_slots:
		var item_id := str(slot.get("item_id", ""))
		if FarmCatalog.is_seed(item_id) and int(slot.get("quantity", 0)) > 0 and item_id not in out:
			out.append(item_id)
	return out


func _is_checked(item_id: String) -> bool:
	return GameState.is_seed_checked(item_id)


func _set_checked(item_id: String, checked: bool) -> void:
	GameState.set_seed_checked(item_id, checked)


func _cell_text(item_id: String) -> String:
	## The menu is titled "Seeds", so cells drop the suffix to leave room for the count.
	var seed_name := ItemCatalog.get_display_name(item_id).trim_suffix(" Seed")
	return "%s x%d" % [seed_name, GameState.count_item(item_id)]


## --- Menu -----------------------------------------------------------------------


func _ready() -> void:
	custom_minimum_size = CLOSED_TEX.get_size() * ART_SCALE
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_header = _make_art_rect(CLOSED_TEX)
	_header.name = "Header"
	_header.mouse_filter = Control.MOUSE_FILTER_STOP
	_header.gui_input.connect(_on_header_input)
	add_child(_header)
	var title := _make_label(_title(), HEADER_FONT_SIZE)
	_place(title, HEADER_TEXT_RECT)
	_header.add_child(title)

	_scroll = ScrollContainer.new()
	_scroll.name = "Cells"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.visible = false
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.add_theme_constant_override("separation", CELL_GAP_ART_PX * ART_SCALE)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)


func is_open() -> bool:
	return _open


func set_open(open: bool) -> void:
	_open = open
	_header.texture = OPEN_TEX if open else CLOSED_TEX
	_scroll.visible = open
	if open:
		refresh()


func toggle() -> void:
	set_open(not _open)


## Rebuilds the cells from the bag (call after items are used / gained).
func refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var items := _menu_items()
	var cell_h := float(CELL_TEX.get_height() * ART_SCALE)
	var gap := float(CELL_GAP_ART_PX * ART_SCALE)
	if items.is_empty():
		var empty := _make_label(_empty_text(), CELL_FONT_SIZE)
		empty.custom_minimum_size = Vector2(size.x, cell_h)
		_list.add_child(empty)
	## Listed top-down, so add in reverse to keep the first item by the header.
	for i in range(items.size() - 1, -1, -1):
		_list.add_child(_make_cell(items[i]))
	var count := maxi(1, items.size())
	var content_h := count * cell_h + (count - 1) * gap
	var max_h := maxf(cell_h, global_position.y - gap - MENU_TOP_LIMIT)
	var h := minf(content_h, max_h)
	_scroll.size = Vector2(size.x, h)
	_scroll.position = Vector2(0.0, -h - gap)
	_scroll_to_bottom.call_deferred()


func _scroll_to_bottom() -> void:
	_scroll.scroll_vertical = int(_list.size.y)


func _make_cell(item_id: String) -> Control:
	var cell := _make_art_rect(CELL_TEX)
	cell.name = "Cell_%s" % item_id
	cell.custom_minimum_size = cell.size
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.gui_input.connect(_on_cell_input.bind(item_id))

	var check := CheckMark.new()
	check.name = "Check"
	check.color = CHECK_COLOR
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.visible = _is_checked(item_id)
	_place(check, CHECK_RECT)
	cell.add_child(check)

	var label := _make_label(_cell_text(item_id), CELL_FONT_SIZE)
	_place(label, CELL_TEXT_RECT)
	cell.add_child(label)
	return cell


func _on_header_input(event: InputEvent) -> void:
	if _is_press(event):
		accept_event()
		toggle()


## Toggles on release so dragging the list scrolls instead of ticking boxes.
func _on_cell_input(event: InputEvent, item_id: String) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_press_pos = button.global_position
		return
	if _press_pos == Vector2.INF or button.global_position.distance_to(_press_pos) > TAP_SLOP_PX:
		_press_pos = Vector2.INF
		return
	_press_pos = Vector2.INF
	accept_event()
	var checked := not _is_checked(item_id)
	_set_checked(item_id, checked)
	var cell := _list.get_node_or_null("Cell_%s" % item_id)
	if cell != null:
		cell.get_node("Check").visible = checked
	checks_changed.emit()


func _is_press(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	return button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT


func _make_art_rect(tex: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = tex.get_size() * ART_SCALE
	return rect


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(label)
	label.add_theme_font_size_override("font_size", font_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	return label


func _place(control: Control, art_rect: Rect2i) -> void:
	control.position = Vector2(art_rect.position * ART_SCALE)
	control.size = Vector2(art_rect.size * ART_SCALE)


## Pixel-art tick drawn in the 5×5 checkbox interior.
class CheckMark:
	extends Control

	const PIXELS: Array[Vector2i] = [
		Vector2i(4, 0), Vector2i(3, 1), Vector2i(0, 2), Vector2i(2, 2), Vector2i(1, 3),
	]

	var color := Color.BLACK

	func _draw() -> void:
		var px := size / 5.0
		for p in PIXELS:
			draw_rect(Rect2(Vector2(p) * px, px), color)
