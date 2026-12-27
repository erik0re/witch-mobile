class_name SeedMenu
extends Control
## "Seeds" drop-up centered just above the hotbar. Tapping the
## header unfolds a list of the bag's plantable seeds upward, one cell each with
## a checkbox. Checked seeds (GameState.farm_seed_checks) get planted by the
## farm pet whenever there's an empty plot. Other drop-ups (workshop recipes, mine and forage levels) reuse
## this with their own title, items, and checks via the hooks below.
##
## Checked rows sit in an Active section (top). Their order is the planting
## priority: press and hold one, then drag it. Unchecked rows sit below in an
## Inactive section, A to Z, and can't be reordered. A finger drag scrolls the
## list. A "Priority: Ordered / Random" toggle sits above it: ordered plants the
## topmost ticked seed first, random picks evenly among the ticked seeds.
##
## This control is the header; the toggle and cell list sit above it (negative y)
## and the list scrolls once it would run past MENU_TOP_LIMIT.

signal checks_changed
## A row was tapped while the menu is choosing one seed for a plot.
signal item_picked(item_id: String)
## The Clear row was tapped.
signal cleared
## The list was open and is now closed.
signal closed

const CLOSED_TEX := preload("res://assets/farm/seed_menu_closed.png")
const OPEN_TEX := preload("res://assets/farm/seed_menu_open.png")
const CELL_TEX := preload("res://assets/farm/seed_cell.png")
const ART_SCALE := 4
## The 36×8 header / cell art is stretched to this width through its plain middle
## (nine-slice), keeping the borders, arrow, and checkbox crisp.
const WIDTH_ART_PX := 72
const HEIGHT_ART_PX := 8
## Unstretched columns at each end of the art: [left, right].
const HEADER_MARGINS := Vector2i(2, 9)
const CELL_MARGINS := Vector2i(9, 2)
## The priority toggle uses the header art minus its arrow.
const TOGGLE_REGION := Rect2(0, 0, 28, 8)
const TOGGLE_MARGINS := Vector2i(2, 2)
## Regions in art pixels, on the WIDTH_ART_PX-wide header / cells.
const HEADER_TEXT_RECT := Rect2i(3, 1, 60, 7)
const CHECK_RECT := Rect2i(2, 2, 5, 5)
const CELL_TEXT_RECT := Rect2i(10, 1, 61, 7)
## Art-px column for `_cell_price`, pinned to the right of the name.
const PRICE_W_ART_PX := 18
const TOGGLE_TEXT_RECT := Rect2i(3, 1, 66, 7)
const CELL_GAP_ART_PX := 0
const HEADER_FONT_SIZE := 18
const CELL_FONT_SIZE := 14
const SECTION_FONT_SIZE := 13
const SECTION_H := 22.0
const CHECK_COLOR := Color8(51, 47, 6)
## The unfolded list never reaches above this screen y (keeps clear of the top HUD).
const MENU_TOP_LIMIT := 130.0
## A press that moves farther than this is a scroll, not a checkbox tap.
const TAP_SLOP_PX := 12.0
## Holding a row this long (without scrolling) picks it up to drag-reorder.
const LONG_PRESS_SECONDS := 0.35
## A picked-up row is brightened and nudged right so it reads as lifted.
const DRAG_MODULATE := Color(1.25, 1.25, 1.1)
const DRAG_NUDGE_PX := 8.0
## Dragging within this far of the list's top / bottom edge scrolls it.
const DRAG_EDGE_PX := 24.0
const DRAG_SCROLL_SPEED := 240.0
## Foraging and mining Levels header: same rectangle as Edit Mode.
const PAPER_HEADER_SIZE := Vector2(92, 32)

var _open := false
var _header: Control
var _priority_button: Control
var _priority_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
## "", "press", "scroll", or "drag" (a lifted active row).
var _gesture := ""
var _press_id := ""
var _press_global := Vector2.ZERO
var _press_scroll := 0
var _press_time := 0.0
var _dim: ColorRect
var _touch_index := -1
var _touch_seen := false
var _drag_cell: Control
var _drag_y := 0.0
var _refresh_after_drag := false
## When set, a tap picks that one seed instead of toggling a checkbox.
var _pick_one := false
## Pick-one lists can offer a Clear row that empties the plot or table.
var _allow_clear := false
const CLEAR_ID := "__clear__"


## --- Hooks ----------------------------------------------------------------------


func _title() -> String:
	return "Seeds"


## Foraging and mining Levels use the small paper button. Other seed menus keep
## the wide art header.
func _paper_header() -> bool:
	return false


func _empty_text() -> String:
	return "No seeds yet"


## Item ids to list, top to bottom.
func _menu_items() -> Array[String]:
	var items := GameState.seed_priority_order()
	if not _pick_one:
		return items
	var sorted: Array[String] = []
	for item_id in items:
		sorted.append(item_id)
	sorted.sort_custom(func(a: String, b: String) -> bool:
		return ItemCatalog.get_display_name(a).nocasecmp_to(ItemCatalog.get_display_name(b)) < 0
	)
	return sorted


func _is_checked(item_id: String) -> bool:
	return GameState.is_seed_checked(item_id)


func _set_checked(item_id: String, checked: bool) -> void:
	GameState.set_seed_checked(item_id, checked)


func _cell_text(item_id: String) -> String:
	## The menu is titled "Seeds", so cells drop the suffix to leave room for the count.
	var seed_name := ItemCatalog.get_display_name(item_id).trim_suffix(" Seed")
	return "%s x%d" % [seed_name, GameState.count_item(item_id)]


## Right-hand text on a cell (the shop's sale price). Empty leaves the name full width.
func _cell_price(_item_id: String) -> String:
	return ""


func _has_priority_toggle() -> bool:
	return not _pick_one


func _can_reorder() -> bool:
	return not _pick_one


## Checked rows gather at the top (Active) and only those can be dragged.
## Menus that are one flat list override this to false.
func _groups_checked() -> bool:
	return not _pick_one


## `item_ids` is every row, top to bottom, after a drag.
func _set_order(item_ids: Array[String]) -> void:
	GameState.set_seed_priority_order(item_ids)


func _is_priority_random() -> bool:
	return GameState.farm_priority_random


func _set_priority_random(random: bool) -> void:
	GameState.set_farm_priority_random(random)


## Width of the header and cells in art pixels; the text areas grow with it.
func _width_art_px() -> int:
	return WIDTH_ART_PX


## Font size for a cell's caption that is `width_px` wide.
func _cell_font_size(_text: String, _width_px: float) -> int:
	return CELL_FONT_SIZE


## --- Menu -----------------------------------------------------------------------

func _ready() -> void:
	custom_minimum_size = Vector2(_width_art_px(), HEIGHT_ART_PX) * ART_SCALE
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if _paper_header():
		size.y = PAPER_HEADER_SIZE.y
		custom_minimum_size.y = PAPER_HEADER_SIZE.y
		_header = _make_paper_header()
		add_child(_header)
	else:
		_header = _make_art_rect(CLOSED_TEX, HEADER_MARGINS)
		_header.name = "Header"
		_header.mouse_filter = Control.MOUSE_FILTER_STOP
		_header.gui_input.connect(_on_header_input)
		add_child(_header)
		var title := _make_label(_title(), HEADER_FONT_SIZE)
		_place(title, _widened(HEADER_TEXT_RECT))
		_header.add_child(title)

	_priority_button = _make_art_rect(CLOSED_TEX, TOGGLE_MARGINS, TOGGLE_REGION)
	_priority_button.name = "Priority"
	_priority_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_priority_button.gui_input.connect(_on_priority_input)
	_priority_button.visible = false
	add_child(_priority_button)
	_priority_label = _make_label("", CELL_FONT_SIZE)
	_place(_priority_label, _widened(TOGGLE_TEXT_RECT))
	_priority_button.add_child(_priority_label)

	_scroll = ScrollContainer.new()
	_scroll.name = "Cells"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_scroll.visible = false
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.add_theme_constant_override("separation", CELL_GAP_ART_PX * ART_SCALE)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)
	if not GameState.bag_changed.is_connected(_on_bag_changed):
		GameState.bag_changed.connect(_on_bag_changed)


## Darkens the scene behind an open drop-up, under the menu and above the work moons.
func _sync_dim() -> void:
	var host := get_parent() as Control
	if host == null:
		return
	if _dim == null or not is_instance_valid(_dim):
		_dim = ColorRect.new()
		_dim.name = "%sDim" % name
		_dim.color = Color(0.0, 0.0, 0.0, 0.55)
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
		_dim.gui_input.connect(_on_dim_input)
		host.add_child(_dim)
	_dim.z_index = z_index - 1
	_dim.position = Vector2.ZERO
	_dim.size = host.size
	_dim.visible = _open
	if _open:
		host.move_child(_dim, host.get_child_count() - 1)
		move_to_front()


func _on_dim_input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if not tap:
		return
	set_open(false)
	_dim.accept_event()


func is_open() -> bool:
	return _open


func header() -> Control:
	return _header


## The top seed / recipe row while the list is open (not Clear), or null.
func first_item_row() -> Control:
	if not _open:
		return null
	for child in _list.get_children():
		var item_id := str(child.get_meta("item_id", ""))
		if not item_id.is_empty() and item_id != CLEAR_ID and not child.is_queued_for_deletion():
			return child as Control
	return null


## One tap chooses a seed for a single plot. Checkboxes and priority stay off.
func set_pick_one(enabled: bool) -> void:
	_pick_one = enabled


## Adds a Clear row at the top of a pick-one list.
func set_allow_clear(enabled: bool) -> void:
	_allow_clear = enabled


func _shows_clear() -> bool:
	return _pick_one and _allow_clear


func _on_bag_changed() -> void:
	if _open:
		refresh()


func set_open(open: bool) -> void:
	var was_open := _open
	_open = open
	_cancel_gesture()
	var art := _header.get_node_or_null("Art") as NinePatchRect
	if art != null:
		art.texture = OPEN_TEX if open else CLOSED_TEX
	_scroll.visible = open
	_priority_button.visible = open and _has_priority_toggle()
	_sync_dim()
	if open:
		refresh()
	elif was_open:
		closed.emit()


func toggle() -> void:
	set_open(not _open)


## Rebuilds the cells from the bag (call after items are used / gained).
func refresh() -> void:
	if _drag_cell != null:
		_refresh_after_drag = true
		return
	_cancel_gesture()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var items := _menu_items()
	var cell_h := float(HEIGHT_ART_PX * ART_SCALE)
	var gap := float(CELL_GAP_ART_PX * ART_SCALE)
	var toggle_h := cell_h if _has_priority_toggle() else 0.0
	if _shows_clear():
		_list.add_child(_make_cell(CLEAR_ID, false))
	if items.is_empty() and not _shows_clear():
		var empty := _make_label(_empty_text(), CELL_FONT_SIZE)
		empty.custom_minimum_size = Vector2(size.x, cell_h)
		_list.add_child(empty)
	elif not items.is_empty() and _groups_checked():
		var active: Array[String] = []
		var inactive: Array[String] = []
		for item_id in items:
			if _is_checked(item_id):
				active.append(item_id)
			else:
				inactive.append(item_id)
		if not active.is_empty():
			_list.add_child(_make_section("Active"))
			for item_id in active:
				_list.add_child(_make_cell(item_id, true))
		if not inactive.is_empty():
			_list.add_child(_make_section("Inactive"))
			for item_id in inactive:
				_list.add_child(_make_cell(item_id, false))
	else:
		for item_id in items:
			_list.add_child(_make_cell(item_id, _can_reorder()))
	var content_h := 0.0
	var sep := float(_list.get_theme_constant("separation"))
	var count := _list.get_child_count()
	for i in count:
		var row := _list.get_child(i) as Control
		content_h += row.custom_minimum_size.y
		if i < count - 1:
			content_h += sep
	_list.custom_minimum_size = Vector2(size.x, content_h)
	var max_h := maxf(cell_h, global_position.y - gap - toggle_h - MENU_TOP_LIMIT)
	var h := minf(content_h, max_h)
	_scroll.size = Vector2(size.x, h)
	_scroll.position = Vector2(0.0, -h - gap)
	_scroll.scroll_vertical = 0
	_priority_button.position = Vector2(0.0, _scroll.position.y - toggle_h)
	_refresh_priority_label()


func _refresh_priority_label() -> void:
	_priority_label.text = "Priority: Random" if _is_priority_random() else "Priority: Ordered"


func _make_section(text: String) -> Control:
	var label := _make_label(text, SECTION_FONT_SIZE)
	label.name = "Section_%s" % text
	label.custom_minimum_size = Vector2(size.x, SECTION_H)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.gui_input.connect(_on_row_input.bind("", label))
	return label


func _make_cell(item_id: String, reorderable: bool) -> Control:
	var cell := _make_art_rect(CELL_TEX, CELL_MARGINS)
	cell.name = "Cell_%s" % item_id
	cell.set_meta("item_id", item_id)
	cell.set_meta("reorderable", reorderable)
	cell.custom_minimum_size = cell.size
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.gui_input.connect(_on_row_input.bind(item_id, cell))

	var check := CheckMark.new()
	check.name = "Check"
	check.color = CHECK_COLOR
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.visible = not _pick_one and _is_checked(item_id)
	_place(check, CHECK_RECT)
	cell.add_child(check)

	var caption := "Clear" if item_id == CLEAR_ID else _cell_text(item_id)
	var text_rect := _widened(Rect2i(3, 1, 66, 7) if _pick_one else CELL_TEXT_RECT)
	var label := _make_label(caption, _cell_font_size(caption, float(text_rect.size.x * ART_SCALE)))
	label.name = "Caption"
	var price_text := "" if item_id == CLEAR_ID else _cell_price(item_id)
	if not price_text.is_empty():
		var price := _make_label(price_text, CELL_FONT_SIZE)
		price.name = "Price"
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(price, Rect2i(text_rect.end.x - PRICE_W_ART_PX, text_rect.position.y, PRICE_W_ART_PX, text_rect.size.y))
		cell.add_child(price)
		text_rect.size.x -= PRICE_W_ART_PX + 1
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_place(label, text_rect)
	cell.add_child(label)
	return cell


func _on_header_input(event: InputEvent) -> void:
	if _is_press(event):
		accept_event()
		toggle()


func _on_priority_input(event: InputEvent) -> void:
	if _is_press(event):
		accept_event()
		_set_priority_random(not _is_priority_random())
		_refresh_priority_label()


## A press starts here. Moving the finger scrolls; holding still on an active
## row lifts it so the next drag reorders. Release is followed in `_input` so
## the gesture keeps tracking after the finger leaves the row.
func _on_row_input(event: InputEvent, item_id: String, row: Control) -> void:
	if _is_emulated_mouse(event):
		accept_event()
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		_touch_seen = true
		if touch.pressed and _gesture.is_empty():
			_touch_index = touch.index
			_begin_press(item_id, _pointer_global(row, event))
		accept_event()
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		if _gesture.is_empty() and _touch_index < 0:
			_begin_press(item_id, button.global_position)
		accept_event()


func _input(event: InputEvent) -> void:
	if _gesture.is_empty():
		return
	if _is_emulated_mouse(event):
		get_viewport().set_input_as_handled()
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		if _touch_index < 0 or drag.index == _touch_index:
			_move_press(drag.position)
		get_viewport().set_input_as_handled()
		return
	var touch := event as InputEventScreenTouch
	if touch != null and not touch.pressed and (_touch_index < 0 or touch.index == _touch_index):
		_touch_index = -1
		_end_press(touch.position, touch.canceled)
		get_viewport().set_input_as_handled()
		return
	if _touch_index >= 0:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_move_press(motion.global_position)
		get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_end_press(button.global_position, false)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _open:
		return
	if _gesture == "drag" and _drag_cell != null:
		var top := _scroll.global_position.y
		var bottom := top + _scroll.size.y
		if _drag_y < top + DRAG_EDGE_PX:
			_scroll.scroll_vertical -= int(DRAG_SCROLL_SPEED * delta)
		elif _drag_y > bottom - DRAG_EDGE_PX:
			_scroll.scroll_vertical += int(DRAG_SCROLL_SPEED * delta)
		_drag_to(_drag_y)
	elif _gesture == "press" and _row_can_reorder(_press_id):
		_press_time += delta
		if _press_time >= LONG_PRESS_SECONDS:
			_pick_up(_press_id)


func _begin_press(item_id: String, global_pos: Vector2) -> void:
	_gesture = "press"
	_press_id = item_id
	_press_global = global_pos
	_press_scroll = _scroll.scroll_vertical
	_press_time = 0.0


func _move_press(global_pos: Vector2) -> void:
	if _gesture == "drag":
		_drag_y = global_pos.y
		_drag_to(_drag_y)
		return
	if _gesture != "press" and _gesture != "scroll":
		return
	if _gesture == "press" and global_pos.distance_to(_press_global) > TAP_SLOP_PX:
		_gesture = "scroll"
		_press_id = ""
	if _gesture == "scroll":
		_scroll.scroll_vertical = _press_scroll - roundi(global_pos.y - _press_global.y)


func _end_press(global_pos: Vector2, canceled: bool) -> void:
	var gesture := _gesture
	var item_id := _press_id
	var held := _press_time >= LONG_PRESS_SECONDS
	var moved := global_pos.distance_to(_press_global) > TAP_SLOP_PX
	_gesture = ""
	_press_id = ""
	_press_time = 0.0
	if gesture == "drag" or _drag_cell != null:
		_drop()
		return
	if canceled or gesture == "scroll" or moved or held or item_id.is_empty():
		return
	if _pick_one:
		if item_id == CLEAR_ID:
			cleared.emit()
		else:
			item_picked.emit(item_id)
		return
	_set_checked(item_id, not _is_checked(item_id))
	var scroll := _scroll.scroll_vertical
	refresh()
	_restore_scroll.call_deferred(scroll)
	checks_changed.emit()


func _cancel_gesture() -> void:
	_gesture = ""
	_press_id = ""
	_press_time = 0.0
	_touch_index = -1
	_drag_cell = null


func _row_can_reorder(item_id: String) -> bool:
	if item_id.is_empty() or not _can_reorder():
		return false
	if _groups_checked() and not _is_checked(item_id):
		return false
	return true


func _pick_up(item_id: String) -> void:
	_press_id = ""
	for cell in _list.get_children():
		if not cell.has_meta("item_id") or str(cell.get_meta("item_id")) != item_id:
			continue
		if not bool(cell.get_meta("reorderable", false)):
			return
		_drag_cell = cell
		break
	if _drag_cell == null:
		return
	_gesture = "drag"
	_drag_y = _press_global.y
	_drag_cell.modulate = DRAG_MODULATE
	for part in _drag_cell.get_children():
		part.position.x += DRAG_NUDGE_PX


## Moves the held row into the active slot under screen y `y`.
func _drag_to(y: float) -> void:
	if _drag_cell == null:
		return
	var cells: Array[Control] = []
	for child in _list.get_children():
		var row := child as Control
		if row == null or not row.has_meta("item_id"):
			continue
		if not bool(row.get_meta("reorderable", false)):
			continue
		cells.append(row)
	if cells.is_empty():
		return
	var dest := cells[cells.size() - 1].get_index()
	for row in cells:
		if y < row.get_global_rect().get_center().y:
			dest = row.get_index()
			break
	if dest != _drag_cell.get_index():
		_list.move_child(_drag_cell, dest)


func _drop() -> void:
	var order: Array[String] = []
	for cell in _list.get_children():
		if cell.has_meta("item_id"):
			order.append(str(cell.get_meta("item_id")))
	_drag_cell = null
	_refresh_after_drag = false
	_set_order(order)
	var scroll := _scroll.scroll_vertical
	refresh()
	_restore_scroll.call_deferred(scroll)


func _restore_scroll(value: int) -> void:
	_scroll.scroll_vertical = value


func _is_press(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	return button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT


func _is_emulated_mouse(event: InputEvent) -> bool:
	return _touch_seen and event.device == InputEvent.DEVICE_ID_EMULATION \
			and (event is InputEventMouseButton or event is InputEventMouseMotion)


## gui_input positions are local to the row; this puts them in viewport space,
## matching ScreenDrag.position and mouse global_position.
func _pointer_global(row: Control, event: InputEvent) -> Vector2:
	var mouse := event as InputEventMouse
	if mouse != null:
		return mouse.global_position
	return row.get_global_transform_with_canvas() * event.position


## A screen-sized holder whose "Art" child is the nine-slice drawn at art size and
## scaled up (patch margins are in screen pixels, so they'd stay thin otherwise).
func _make_art_rect(tex: Texture2D, margins: Vector2i, region := Rect2()) -> Control:
	var holder := Control.new()
	holder.size = Vector2(_width_art_px(), HEIGHT_ART_PX) * ART_SCALE
	var art := NinePatchRect.new()
	art.name = "Art"
	art.texture = tex
	art.region_rect = region
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.patch_margin_left = margins.x
	art.patch_margin_right = margins.y
	art.size = Vector2(_width_art_px(), HEIGHT_ART_PX)
	art.scale = Vector2.ONE * ART_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(art)
	return holder


## Small paper rectangle, same look as the job Edit Mode and Upgrades buttons.
## The open list stays full width; the foraging screen places this button.
func _make_paper_header() -> Button:
	var button := Button.new()
	button.name = "Header"
	button.text = _title()
	button.focus_mode = Control.FOCUS_NONE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.custom_minimum_size = PAPER_HEADER_SIZE
	button.size = PAPER_HEADER_SIZE
	button.position = Vector2((size.x - PAPER_HEADER_SIZE.x) * 0.5, 0.0)
	button.add_theme_font_size_override("font_size", 14)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
	button.pressed.connect(toggle)
	return button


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


## `art_rect` laid out for the WIDTH_ART_PX art, stretched by however much wider this menu is.
func _widened(art_rect: Rect2i) -> Rect2i:
	return Rect2i(art_rect.position, art_rect.size + Vector2i(_width_art_px() - WIDTH_ART_PX, 0))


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
