class_name MiscColorPaletteView
extends VBoxContainer

const SWATCH_MIN_SIZE := 20
const SWATCH_MAX_SIZE := 30
const SWATCH_COLUMNS := MiscColorCatalog.SWATCH_COLUMNS
const BORDER_COLOR := Color(0.18, 0.20, 0.24, 1.0)

var _swatch_size := SWATCH_MIN_SIZE
var _swatch_buttons: Array[Button] = []


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_build_ui()
	resized.connect(_update_swatch_layout)


func _build_ui() -> void:
	var intro := Label.new()
	intro.text = "Howl's Moving Castle palette (%d colors)" % MiscColorCatalog.color_count()
	intro.add_theme_font_size_override("font_size", 12)
	add_child(intro)

	_add_palette_grid(MiscColorCatalog.bright_colors())
	_add_palette_grid(MiscColorCatalog.muted_colors())

	call_deferred("_update_swatch_layout")


func _add_palette_grid(colors: Array[Dictionary]) -> void:
	var grid := GridContainer.new()
	grid.columns = SWATCH_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	add_child(grid)

	for entry: Dictionary in colors:
		var swatch := _make_swatch_button(entry)
		grid.add_child(swatch)
		_swatch_buttons.append(swatch)


func _update_swatch_layout() -> void:
	var available_width := size.x
	if available_width <= 0.0:
		return

	var gap := 3.0
	var next_size := int(
		floor((available_width - gap * float(SWATCH_COLUMNS - 1)) / float(SWATCH_COLUMNS))
	)
	next_size = clampi(next_size, SWATCH_MIN_SIZE, SWATCH_MAX_SIZE)
	if next_size == _swatch_size:
		return

	_swatch_size = next_size
	for button: Button in _swatch_buttons:
		button.custom_minimum_size = Vector2(_swatch_size, _swatch_size)


func _make_swatch_button(entry: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(_swatch_size, _swatch_size)
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = MiscColorCatalog.entry_tooltip(entry)

	var fill_color := MiscColorCatalog.color_from_entry(entry)
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.set_corner_radius_all(2)
	style.set_border_width_all(1)
	style.border_color = BORDER_COLOR
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("focus", style)
	return button
