class_name CellList
extends ScrollContainer
## Scrollable column of inventory_cell rows (icon, name, detail line).
## Press and drag (finger or mouse) anywhere on the list to scroll it; a press
## released without dragging is a tap on the cell under it.
## Subclasses fill it in `refresh()`.

## `key` is the value passed to `_add_cell` for the tapped cell.
signal cell_tapped(key: String)

## Drags shorter than this (screen px) still count as a tap.
const TAP_SLOP_PX := 10.0
const CELL_TEX := preload("res://assets/ui/inventory_cell.png")
## Regions inside the 57×20 cell art, in art pixels.
const ICON_RECT := Rect2i(4, 4, 12, 12)
const NAME_RECT := Rect2i(18, 2, 37, 10)
## Left of the arrow tab in the bottom-right corner.
const DETAIL_RECT := Rect2i(18, 12, 29, 7)
const CELL_GAP_ART_PX := 2
const NAME_FONT_SIZE := 18
const DETAIL_FONT_SIZE := 16

var pixel_scale := 1

var _column: VBoxContainer
var _dragging := false
## Sub-pixel drag left over after scrolling by whole pixels.
var _drag_carry := 0.0
var _drag_distance := 0.0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	mouse_filter = Control.MOUSE_FILTER_STOP
	_column = VBoxContainer.new()
	_column.name = "Cells"
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", CELL_GAP_ART_PX * pixel_scale)
	add_child(_column)


## Touch is emulated as mouse (project default), so the mouse events drive drag
## scrolling for both; raw touch events are swallowed so ScrollContainer's
## built-in touch drag doesn't scroll a second time.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		var was_dragging := _dragging
		_dragging = button.pressed
		_drag_carry = 0.0
		if button.pressed:
			_drag_distance = 0.0
		elif was_dragging and _drag_distance < TAP_SLOP_PX:
			_emit_tap(button.position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		if not (motion.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_dragging = false
			return
		_drag_distance += motion.relative.length()
		_drag_carry -= motion.relative.y
		var step := int(_drag_carry)
		scroll_vertical += step
		_drag_carry -= step
		accept_event()


func _emit_tap(local_pos: Vector2) -> void:
	var point := get_global_transform() * local_pos
	for cell in _column.get_children():
		var control := cell as Control
		if control != null and control.has_meta("key") and control.get_global_rect().has_point(point):
			cell_tapped.emit(str(control.get_meta("key")))
			return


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


func _add_cell(key: String, icon_tex: Texture2D, name_text: String, detail_text: String) -> Control:
	var cell := TextureRect.new()
	cell.name = "Cell_%s" % key
	cell.set_meta("key", key)
	cell.texture = CELL_TEX
	cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cell.stretch_mode = TextureRect.STRETCH_SCALE
	cell.custom_minimum_size = cell_size()
	cell.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	## Pass so drags scroll the list.
	cell.mouse_filter = Control.MOUSE_FILTER_PASS

	if icon_tex != null:
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = icon_tex
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(icon, ICON_RECT)
		cell.add_child(icon)

	var name_label := _make_label("Name", name_text, NAME_FONT_SIZE)
	_place(name_label, NAME_RECT)
	cell.add_child(name_label)

	var detail_label := _make_label("Detail", detail_text, DETAIL_FONT_SIZE)
	_place(detail_label, DETAIL_RECT)
	cell.add_child(detail_label)

	_column.add_child(cell)
	return cell


func _make_label(label_name: String, text: String, font_size: int) -> Label:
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


func _place(control: Control, art_rect: Rect2i) -> void:
	control.position = Vector2(art_rect.position * pixel_scale)
	control.size = Vector2(art_rect.size * pixel_scale)
