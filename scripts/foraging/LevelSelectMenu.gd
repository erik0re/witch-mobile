class_name LevelSelectMenu
extends Control
## Levels button on the foraging and mining job row. The open list is the same
## paper menu as the workshop ingredient list. Each row has a Go button.
## Go asks the screen to leave this field and come back on that level.

signal go_requested(level_id: String)
signal closed

const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const DIM := Color(0.0, 0.0, 0.0, 0.55)
const HEADER_SIZE := Vector2(92, 32)
const ROW_H := 64.0
const GO_SIZE := Vector2(64, 40)
const MENU_Z := 22

var _open := false
var _header: Button
var _dim: ColorRect
var _panel: Panel
var _title: Label
var _back: Button
var _scroll: DragScrollContainer
var _list: VBoxContainer


func _ready() -> void:
	custom_minimum_size = HEADER_SIZE
	size = HEADER_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = MENU_Z
	_header = Button.new()
	_header.name = "Header"
	_header.text = _menu_title()
	_header.focus_mode = Control.FOCUS_NONE
	_header.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_header.custom_minimum_size = HEADER_SIZE
	_header.size = HEADER_SIZE
	_header.add_theme_font_size_override("font_size", 14)
	MiniGameTheme.style_paper_button(_header, ProfileMenuTheme.palette())
	_header.pressed.connect(toggle)
	add_child(_header)
	_build_panel()


func _menu_title() -> String:
	return "Levels"


func _empty_text() -> String:
	return "No levels"


func _menu_items() -> Array[String]:
	return []


func _cell_text(_level_id: String) -> String:
	return ""


func _current_level() -> String:
	return ""


func is_open() -> bool:
	return _open


func header() -> Control:
	return _header


func toggle() -> void:
	set_open(not _open)


func set_open(open: bool) -> void:
	var was_open := _open
	_open = open
	_sync_dim()
	if _panel != null:
		_panel.visible = open
	if open:
		refresh()
		_place_panel()
	elif was_open:
		closed.emit()


func refresh() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var items := _menu_items()
	if items.is_empty():
		var empty := Label.new()
		empty.text = _empty_text()
		empty.add_theme_font_size_override("font_size", 16)
		empty.add_theme_color_override("font_color", INK)
		_list.add_child(empty)
		return
	var current := _current_level()
	for level_id in items:
		_list.add_child(_make_row(level_id, level_id == current))


func place_on_row(hub_size: Vector2, row_y: float) -> void:
	position = Vector2(10.0, row_y)
	size = HEADER_SIZE
	if _open:
		_place_panel()
		_sync_dim()
	elif _dim != null:
		_dim.size = hub_size


func _build_panel() -> void:
	_panel = Panel.new()
	_panel.name = "LevelPanel"
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.z_index = MENU_Z
	_panel.add_theme_stylebox_override("panel", _menu_style())
	add_child(_panel)

	_back = Button.new()
	_back.name = "Back"
	_back.text = "<"
	_back.focus_mode = Control.FOCUS_NONE
	_back.position = Vector2(8, 8)
	_back.size = Vector2(36, 32)
	_back.pressed.connect(func() -> void: set_open(false))
	_panel.add_child(_back)

	_title = Label.new()
	_title.name = "Title"
	_title.text = _menu_title()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", INK)
	_panel.add_child(_title)

	_scroll = DragScrollContainer.new()
	_scroll.name = "Rows"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)


func _make_row(level_id: String, current: bool) -> Panel:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_theme_stylebox_override("panel", _cell_style())
	var label := Label.new()
	label.text = _cell_text(level_id)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", INK)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 8
	label.offset_right = -GO_SIZE.x - 16
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var go := Button.new()
	go.name = "Go"
	go.text = "Go"
	if current:
		go.modulate = Color(0.85, 0.82, 0.72)
	go.focus_mode = Control.FOCUS_NONE
	go.custom_minimum_size = GO_SIZE
	go.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	go.anchor_left = 1.0
	go.anchor_right = 1.0
	go.anchor_top = 0.5
	go.anchor_bottom = 0.5
	go.offset_left = -GO_SIZE.x - 8
	go.offset_right = -8
	go.offset_top = -GO_SIZE.y * 0.5
	go.offset_bottom = GO_SIZE.y * 0.5
	MiniGameTheme.style_paper_button(go, ProfileMenuTheme.palette())
	go.pressed.connect(_on_go.bind(level_id))
	row.add_child(go)
	return row


func _on_go(level_id: String) -> void:
	if _scroll != null and _scroll.took_drag():
		return
	set_open(false)
	go_requested.emit(level_id)


func _place_panel() -> void:
	var host := get_parent() as Control
	if host == null or _panel == null:
		return
	var area := host.size
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	_panel.size = Vector2(width, height)
	_panel.position = ((area - _panel.size) * 0.5).round() - position
	_title.position = Vector2(44, 8)
	_title.size = Vector2(width - 52, 32)
	_scroll.position = Vector2(8, 48)
	_scroll.size = Vector2(width - 16, height - 56)
	_list.custom_minimum_size = Vector2(width - 16, 0)


func _sync_dim() -> void:
	var host := get_parent() as Control
	if host == null:
		return
	if _dim == null or not is_instance_valid(_dim):
		_dim = ColorRect.new()
		_dim.name = "LevelDim"
		_dim.color = DIM
		_dim.mouse_filter = Control.MOUSE_FILTER_STOP
		_dim.z_index = MENU_Z - 1
		_dim.gui_input.connect(_on_dim_input)
		host.add_child(_dim)
	_dim.position = Vector2.ZERO
	_dim.size = host.size
	_dim.visible = _open
	if _open:
		host.move_child(_dim, host.get_child_count() - 1)
		move_to_front()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		set_open(false)
		_dim.accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		set_open(false)
		_dim.accept_event()


func _menu_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	return style


func _cell_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style
