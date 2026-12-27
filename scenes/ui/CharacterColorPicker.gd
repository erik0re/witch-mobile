class_name CharacterColorPicker
extends VBoxContainer

signal part_selected(part_key: String)
signal color_selected(color_index: int)

const PART_SPECS := [
	{"key": "skin_color", "title": "Skin tone"},
	{"key": "hair_color", "title": "Hair"},
	{"key": "hair_highlight_color", "title": "Highlights"},
	{"key": "eye_color", "title": "Iris"},
	{"key": "shoes_color", "title": "Shoes"},
	{"key": "top_color", "title": "Top"},
	{"key": "bottoms_color", "title": "Bottoms"},
]

const SWATCH_COLUMNS := CharacterColorPalettes.PICKER_COLUMN_COUNT
const SWATCH_GAP := 3
const SWATCH_MIN_SIZE := 16
const SWATCH_MAX_SIZE := 36
const PREVIEW_BORDER_WIDTH := 3
const SAVED_BORDER_WIDTH := 2

const PREVIEW_BORDER_COLOR := Color(0.82, 0.62, 0.16, 1.0)
const SAVED_BORDER_COLOR := Color(0.42, 0.58, 0.38, 1.0)
const IDLE_BORDER_COLOR := Color(0.22, 0.18, 0.28, 1.0)
const PART_COLUMNS := 2

var _part_buttons: Dictionary[String, Button] = {}
var _swatch_buttons: Array[Button] = []
## Palette index of each swatch button (same order as _swatch_buttons).
var _swatch_indices: Array[int] = []
var _swatch_scroll: DragScrollContainer
var _swatch_grid: GridContainer
var _active_part := "skin_color"
var _preview_index := 0
var _saved_index := 0
var _swatch_size := SWATCH_MIN_SIZE
## Cap from the character menu. The swatch grid otherwise sizes to the screen
## and then holds the panel wider than the other overlay menus.
var _max_width := INF


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_ui()
	resized.connect(_update_swatch_layout)
	var node := get_parent()
	while node is Control:
		(node as Control).resized.connect(_update_swatch_layout)
		node = node.get_parent()


func set_active_part(part_key: String) -> void:
	_active_part = part_key
	_refresh_part_buttons()


func set_color_state(preview_index: int, saved_index: int) -> void:
	_preview_index = preview_index
	_saved_index = saved_index
	_refresh_swatches()


func set_visible_parts(part_keys: Array) -> void:
	var allowed: Dictionary = {}
	for key in part_keys:
		allowed[str(key)] = true
	for key: String in _part_buttons:
		var button: Button = _part_buttons[key]
		button.visible = allowed.has(key)
	if not allowed.has(_active_part):
		var fallback := "skin_color"
		for key in part_keys:
			fallback = str(key)
			break
		_active_part = fallback
		_refresh_part_buttons()
		part_selected.emit(_active_part)



func get_part_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	buttons.assign(_part_buttons.values())
	return buttons


func _build_ui() -> void:
	var parts_grid := GridContainer.new()
	parts_grid.columns = PART_COLUMNS
	parts_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts_grid.add_theme_constant_override("h_separation", 4)
	parts_grid.add_theme_constant_override("v_separation", 4)
	add_child(parts_grid)

	for spec in PART_SPECS:
		var key: String = spec["key"]
		var button := Button.new()
		button.text = spec["title"]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 28)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			if DragScrollContainer.blocks_click(button):
				return
			_on_part_pressed(key)
		)
		parts_grid.add_child(button)
		_part_buttons[key] = button

	_swatch_scroll = DragScrollContainer.new()
	_swatch_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_swatch_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_swatch_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_swatch_scroll)

	_swatch_grid = GridContainer.new()
	_swatch_grid.columns = SWATCH_COLUMNS
	_swatch_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_swatch_grid.add_theme_constant_override("h_separation", SWATCH_GAP)
	_swatch_grid.add_theme_constant_override("v_separation", SWATCH_GAP)
	_swatch_scroll.add_child(_swatch_grid)

	_swatch_indices = CharacterColorPalettes.picker_indices()
	for color_index in _swatch_indices:
		var swatch := _make_swatch_button(color_index)
		_swatch_grid.add_child(swatch)
		_swatch_buttons.append(swatch)

	_refresh_part_buttons()
	_refresh_swatches()
	call_deferred("_update_swatch_layout")


## Fit the swatches inside `width` so the character menu can stay the overlay width.
func fit_to_width(width: float) -> void:
	_max_width = width
	_update_swatch_layout()


func clear_width_cap() -> void:
	_max_width = INF
	_update_swatch_layout()


func _update_swatch_layout() -> void:
	if _swatch_scroll == null:
		return
	var available_width := _available_width()
	if _max_width < INF:
		available_width = _max_width if available_width <= 0.0 else minf(available_width, _max_width)
	if available_width <= 0.0:
		return

	var gap := float(SWATCH_GAP)
	var next_size := int(
		floor((available_width - gap * float(SWATCH_COLUMNS - 1)) / float(SWATCH_COLUMNS))
	)
	next_size = clampi(next_size, SWATCH_MIN_SIZE, SWATCH_MAX_SIZE)
	if next_size == _swatch_size:
		return

	_swatch_size = next_size
	for button: Button in _swatch_buttons:
		button.custom_minimum_size = Vector2(_swatch_size, _swatch_size)


## Narrowest width among this picker and its containers. The picker's own width
## grows with the swatch grid, so measuring only itself would lock in an
## oversized swatch.
func _available_width() -> float:
	var width := INF
	var node: Node = _swatch_scroll
	while node is Control:
		var w := (node as Control).size.x
		if w > 0.0:
			width = minf(width, w)
		node = node.get_parent()
	return width if width < INF else 0.0


func _make_swatch_button(color_index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(_swatch_size, _swatch_size)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		if _swatch_scroll != null and _swatch_scroll.took_drag():
			return
		color_selected.emit(color_index)
	)
	_apply_swatch_style(button, color_index, false, false)
	return button


func _on_part_pressed(part_key: String) -> void:
	var changed := part_key != _active_part
	_active_part = part_key
	## Re-sync even when unchanged: toggle mode un-presses the active button.
	_refresh_part_buttons()
	if changed:
		part_selected.emit(part_key)


func _refresh_part_buttons() -> void:
	for key: String in _part_buttons:
		_part_buttons[key].set_pressed_no_signal(key == _active_part)


func _refresh_swatches() -> void:
	var show_saved_marker: bool = _preview_index != _saved_index
	for i in _swatch_buttons.size():
		var button: Button = _swatch_buttons[i]
		var color_index: int = _swatch_indices[i]
		var is_preview: bool = color_index == _preview_index
		var is_saved: bool = show_saved_marker and color_index == _saved_index
		_apply_swatch_style(button, color_index, is_preview, is_saved)


func _apply_swatch_style(
	button: Button,
	color_index: int,
	is_preview: bool,
	is_saved: bool,
) -> void:
	var fill_color := CharacterColorPalettes.palette_color(color_index)
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.set_corner_radius_all(2)

	if is_preview:
		style.set_border_width_all(PREVIEW_BORDER_WIDTH)
		style.border_color = PREVIEW_BORDER_COLOR
	elif is_saved:
		style.set_border_width_all(SAVED_BORDER_WIDTH)
		style.border_color = SAVED_BORDER_COLOR
	else:
		style.set_border_width_all(1)
		style.border_color = IDLE_BORDER_COLOR

	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("focus", style)
