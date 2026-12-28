class_name CellList
extends ScrollContainer
## Scrollable column of inventory_cell rows (icon, name, detail line).
## Press and drag (finger or mouse) anywhere on the list to scroll it; a quick
## press released without dragging is a tap on the cell under it, while a press
## held for HOLD_TO_SCROLL_SECONDS only scrolls.
## Subclasses fill it in `refresh()`.

## `key` is the value passed to `_add_cell` for the tapped cell.
signal cell_tapped(key: String)
## The back arrow above the first cell was tapped (see `show_back_button`).
signal back_requested

## Drags shorter than this (screen px) still count as a tap.
const TAP_SLOP_PX := 10.0
## A press held this long scrolls instead of tapping when released.
const HOLD_TO_SCROLL_SECONDS := 0.3
const CELL_TEX := preload("res://assets/ui/inventory_cell.png")
## Regions inside the 57×20 cell art, in art pixels.
const ICON_RECT := Rect2i(4, 4, 12, 12)
const NAME_RECT := Rect2i(18, 2, 37, 10)
## Left of the arrow tab in the bottom-right corner.
const DETAIL_RECT := Rect2i(18, 12, 29, 7)
## Three-line cells (make_cell with `third_text`): name, then two smaller lines;
## the last stops short of the arrow tab.
const LINE1_RECT := Rect2i(18, 1, 37, 7)
const LINE2_RECT := Rect2i(18, 7, 37, 6)
const LINE3_RECT := Rect2i(18, 13, 29, 6)
const LINE1_FONT_SIZE := 16
const LINE_FONT_SIZE := 13
## The arrow tab's interior (bottom-right); flipped by open_cell_art().
const ARROW_RECT := Rect2i(49, 14, 7, 5)
const CELL_GAP_ART_PX := 2
const NAME_FONT_SIZE := 18
const DETAIL_FONT_SIZE := 16

static var _open_cell_art: Texture2D

var pixel_scale := 1
## Set before adding to the tree: a back arrow sits above the first cell.
var show_back_button := false

var _column: VBoxContainer
var _pressing := false
## The press became a scroll (moved past TAP_SLOP_PX or was held); it won't tap.
var _scrolling := false
## Stays true after a drag until the next press, so a button release can ignore the swipe.
var _drag_latched := false
var _held := 0.0
var _press_pos := Vector2.ZERO
var _press_scroll := 0
## Finger driving the current press (-1 = none / mouse).
var _touch_index := -1
var _touch_seen := false
## Eat the real release after a drag canceled the button under the finger.
var _eat_mouse := false
var _eat_touch := false


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	mouse_filter = Control.MOUSE_FILTER_STOP
	_column = VBoxContainer.new()
	_column.name = "Cells"
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", CELL_GAP_ART_PX * pixel_scale)
	if not show_back_button:
		add_child(_column)
		return
	var content := VBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", CELL_GAP_ART_PX * pixel_scale)
	add_child(content)
	var back := PlayerProfileMenu.make_back_arrow()
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func() -> void:
		if took_drag():
			return
		back_requested.emit()
	)
	content.add_child(back)
	content.add_child(_column)


## Presses are followed in `_input` so a drag that starts on a button inside a
## cell still scrolls. The list accepts the same events so ScrollContainer's
## own touch drag stays out of it.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventMouseButton or event is InputEventMouseMotion:
		accept_event()


func _input(event: InputEvent) -> void:
	if event.has_meta(DragScrollContainer.CANCEL_META):
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		_touch_seen = true
		if touch.pressed:
			if _touch_index < 0 and _hits(touch.position):
				_touch_index = touch.index
				_begin_press(touch.position)
		elif touch.index == _touch_index:
			_touch_index = -1
			var dragged := _drag_latched or _eat_touch
			_eat_touch = false
			_end_press(touch.position, touch.canceled)
			if dragged:
				get_viewport().set_input_as_handled()
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		if drag.index == _touch_index:
			_move_press(drag.position)
			if _scrolling:
				get_viewport().set_input_as_handled()
		return
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button == null and motion == null:
		return
	if _eat_mouse:
		if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			_eat_mouse = false
			if _touch_index < 0:
				_end_press(button.position, false)
		elif motion != null and _touch_index < 0:
			_move_press(motion.position)
		get_viewport().set_input_as_handled()
		return
	if _touch_seen and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed and _hits(button.position):
			_begin_press(button.position)
		elif not button.pressed and _pressing:
			var dragged := _drag_latched
			_end_press(button.position, false)
			if dragged:
				get_viewport().set_input_as_handled()
	elif motion != null and _pressing:
		if not (motion.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_end_press(motion.position, true)
			return
		_move_press(motion.position)
		if _scrolling:
			get_viewport().set_input_as_handled()


func _hits(screen_pos: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(screen_pos)


func took_drag() -> bool:
	return _drag_latched


## Holding still past HOLD_TO_SCROLL_SECONDS turns the press into a scroll (no tap).
func _process(delta: float) -> void:
	if not _pressing or _scrolling:
		return
	_held += delta
	if _held >= HOLD_TO_SCROLL_SECONDS:
		_scrolling = true
		_drag_latched = true
		_cancel_press()


func _begin_press(screen_pos: Vector2) -> void:
	_pressing = true
	_scrolling = false
	_drag_latched = false
	_held = 0.0
	_press_pos = screen_pos
	_press_scroll = scroll_vertical


func _move_press(screen_pos: Vector2) -> void:
	if not _pressing:
		return
	if not _scrolling and screen_pos.distance_to(_press_pos) > TAP_SLOP_PX:
		_scrolling = true
		_drag_latched = true
		_cancel_press()
	if _scrolling:
		scroll_vertical = _press_scroll - roundi(screen_pos.y - _press_pos.y)


## A press released quickly without moving is a tap on the cell under it.
func _end_press(screen_pos: Vector2, canceled: bool) -> void:
	if not _pressing:
		return
	_pressing = false
	if not canceled and not _scrolling and screen_pos.distance_to(_press_pos) <= TAP_SLOP_PX:
		_emit_tap(screen_pos)
	_scrolling = false


func _cancel_press() -> void:
	DragScrollContainer.cancel_press(get_viewport(), _touch_index)
	_eat_mouse = true
	if _touch_index >= 0:
		_eat_touch = true


func _emit_tap(screen_pos: Vector2) -> void:
	var point := screen_pos
	for cell in _column.get_children():
		var control := cell as Control
		if control != null and control.has_meta("key") and control.get_global_rect().has_point(point):
			## A button inside the cell handles its own tap (touches reach the list too).
			if not _button_at(control, point):
				cell_tapped.emit(str(control.get_meta("key")))
			return


static func _button_at(node: Node, point: Vector2) -> bool:
	for child in node.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if control is BaseButton and control.get_global_rect().has_point(point):
			return true
		if _button_at(control, point):
			return true
	return false


func first_cell() -> Control:
	for child in _column.get_children():
		if child.has_meta("key") and not child.is_queued_for_deletion():
			return child as Control
	return null


func cell_for(key: String) -> Control:
	for child in _column.get_children():
		if str(child.get_meta("key", "")) == key and not child.is_queued_for_deletion():
			return child as Control
	return null


func cell_size() -> Vector2:
	return CELL_TEX.get_size() * pixel_scale


func refresh() -> void:
	pass


func _clear() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	scroll_vertical = 0


func _add_empty_message(text: String) -> void:
	var empty := Label.new()
	empty.name = "Empty"
	empty.text = text
	ForestTopHud.style_cream_label(empty)
	_column.add_child(empty)


func _add_cell(key: String, icon_tex: Texture2D, name_text: String, detail_text: String, third_text: Variant = null) -> Control:
	var cell := make_cell(icon_tex, name_text, detail_text, pixel_scale, third_text)
	cell.name = "Cell_%s" % key
	cell.set_meta("key", key)
	cell.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	## Pass so drags scroll the list.
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	_column.add_child(cell)
	return cell


## One inventory_cell row (icon, name, detail) at `scale` screen px per art px;
## also used outside lists (the pet card). A `third_text` String switches to the
## three-line layout with a "Line3" label under the detail.
static func make_cell(icon_tex: Texture2D, name_text: String, detail_text: String, scale_px: int, third_text: Variant = null) -> TextureRect:
	var cell := TextureRect.new()
	cell.texture = CELL_TEX
	cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cell.stretch_mode = TextureRect.STRETCH_SCALE
	cell.custom_minimum_size = CELL_TEX.get_size() * scale_px
	cell.size = cell.custom_minimum_size

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = icon_tex
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_scaled(icon, ICON_RECT, scale_px)
	cell.add_child(icon)

	var name_label := make_label("Name", name_text, NAME_FONT_SIZE)
	_place_scaled(name_label, NAME_RECT, scale_px)
	cell.add_child(name_label)

	var detail_label := make_label("Detail", detail_text, DETAIL_FONT_SIZE)
	_place_scaled(detail_label, DETAIL_RECT, scale_px)
	cell.add_child(detail_label)

	if third_text is String:
		name_label.add_theme_font_size_override("font_size", LINE1_FONT_SIZE)
		_place_scaled(name_label, LINE1_RECT, scale_px)
		detail_label.add_theme_font_size_override("font_size", LINE_FONT_SIZE)
		_place_scaled(detail_label, LINE2_RECT, scale_px)
		var third_label := make_label("Line3", third_text, LINE_FONT_SIZE)
		_place_scaled(third_label, LINE3_RECT, scale_px)
		cell.add_child(third_label)
	return cell


## The cell art with its arrow tab pointing down (whatever it unfolds is open).
static func open_cell_art() -> Texture2D:
	if _open_cell_art != null:
		return _open_cell_art
	var img := CELL_TEX.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var arrow := img.get_region(ARROW_RECT)
	arrow.flip_y()
	img.blit_rect(arrow, Rect2i(Vector2i.ZERO, ARROW_RECT.size), ARROW_RECT.position)
	_open_cell_art = ImageTexture.create_from_image(img)
	return _open_cell_art


static func make_label(label_name: String, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(label)
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	return label


static func _place_scaled(control: Control, art_rect: Rect2i, scale_px: int) -> void:
	control.position = Vector2(art_rect.position * scale_px)
	control.size = Vector2(art_rect.size * scale_px)

