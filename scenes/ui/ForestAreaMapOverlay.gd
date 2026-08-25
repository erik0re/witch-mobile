class_name ForestAreaMapOverlay
extends CanvasLayer
## Simple overview map of Forest Home + Forest Two with a player location dot.

const TILE_PX := TileMath.TILE_PX_F
const HOME_SIZE_TILES := Vector2i(40, 48)
const TWO_SIZE_TILES := Vector2i(400, 800)
## Home sits west of Two so Home's east exit meets Two's west return (~0,402).
const HOME_ORIGIN_IN_TWO := Vector2i(-40, 400)

const GROUND_COLOR := Color(0.18, 0.28, 0.16, 1.0)
const HOME_FILL := Color(0.42, 0.62, 0.34, 1.0)
const TWO_FILL := Color(0.28, 0.46, 0.26, 1.0)
const HOME_BORDER := Color(0.62, 0.78, 0.42, 1.0)
const TWO_BORDER := Color(0.38, 0.58, 0.34, 1.0)
const DOT_COLOR := Color(0.95, 0.28, 0.22, 1.0)
const DOT_RING := Color(1.0, 0.95, 0.85, 1.0)
const BUILDING_FILL := Color(0.82, 0.62, 0.28, 1.0)
const BUILDING_BORDER := Color(0.98, 0.9, 0.7, 1.0)
const BUILDING_LABEL := Color(0.96, 0.93, 0.82, 1.0)
const PORTAL_FILL := Color(0.55, 0.4, 0.75, 1.0)
const PORTAL_BORDER := Color(0.85, 0.75, 0.98, 1.0)
const PORTAL_LABEL := Color(0.9, 0.84, 0.98, 1.0)
const PANEL_BG := Color(0.1, 0.12, 0.09, 0.94)

var _area_id := "home" ## "home" | "two"
var _player: Node2D
var _root: Control
var _panel: PanelContainer
var _map_view: Control
var _title: Label
var _you_are_here: Label
var _open := false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false
	set_process(false)


func is_open() -> bool:
	return _open


func toggle(area_id: String, player: Node2D) -> void:
	if _open:
		close()
	else:
		open(area_id, player)


func open(area_id: String, player: Node2D) -> void:
	_area_id = area_id
	_player = player
	_open = true
	visible = true
	set_process(true)
	_refresh_labels()
	if _map_view != null:
		_map_view.queue_redraw()


func close() -> void:
	_open = false
	visible = false
	set_process(false)


func _process(_delta: float) -> void:
	if not _open or _map_view == null:
		return
	_map_view.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "OverlayRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_gui_input)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "MapPanel"
	_panel.custom_minimum_size = Vector2(320, 520)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_BG
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color(0.45, 0.58, 0.36, 1.0)
	panel_style.set_corner_radius_all(14)
	panel_style.content_margin_left = 14
	panel_style.content_margin_right = 14
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)

	_title = Label.new()
	_title.text = "Forest Map"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color(0.9, 0.94, 0.82, 1.0))
	header.add_child(_title)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(72, 34)
	MiniGameTheme.style_wood_button(close_btn, MiniGameTheme.map_palette())
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	_you_are_here = Label.new()
	_you_are_here.add_theme_font_size_override("font_size", 14)
	_you_are_here.add_theme_color_override("font_color", Color(0.78, 0.84, 0.68, 1.0))
	_you_are_here.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_you_are_here)

	_map_view = Control.new()
	_map_view.name = "MapView"
	_map_view.custom_minimum_size = Vector2(292, 420)
	_map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_view.draw.connect(_draw_map)
	vbox.add_child(_map_view)

	var legend := Label.new()
	legend.text = "● You   ◆ Shop / home   ✦ Portal   ■ Cottage grove   ■ Deep forest"
	legend.add_theme_font_size_override("font_size", 12)
	legend.add_theme_color_override("font_color", Color(0.7, 0.76, 0.62, 1.0))
	vbox.add_child(legend)


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()


func _refresh_labels() -> void:
	if _you_are_here == null:
		return
	if _area_id == "home":
		_you_are_here.text = "You are in the cottage grove (west of the deep forest)."
	else:
		_you_are_here.text = "You are in the deep forest."


func _combined_bounds() -> Rect2:
	## Shift so Home's west edge is at x=0 for drawing.
	var shift := Vector2(-float(HOME_ORIGIN_IN_TWO.x), 0.0)
	var home := Rect2(
		Vector2(HOME_ORIGIN_IN_TWO) + shift,
		Vector2(HOME_SIZE_TILES)
	)
	var two := Rect2(shift, Vector2(TWO_SIZE_TILES))
	return home.merge(two)


func _player_combined_tile() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		return Vector2(-9999, -9999)
	var local_tile := Vector2(
		floorf(_player.position.x / TILE_PX),
		floorf(_player.position.y / TILE_PX),
	)
	if _area_id == "home":
		return local_tile + Vector2(HOME_ORIGIN_IN_TWO)
	return local_tile


func _draw_map() -> void:
	if _map_view == null:
		return
	var view_size := _map_view.size
	if view_size.x < 8.0 or view_size.y < 8.0:
		return
	var bounds := _combined_bounds()
	var pad := 12.0
	var avail := view_size - Vector2(pad, pad) * 2.0
	var map_scale := minf(avail.x / bounds.size.x, avail.y / bounds.size.y)
	var drawn_size := bounds.size * map_scale
	var origin := Vector2(
		(view_size.x - drawn_size.x) * 0.5,
		(view_size.y - drawn_size.y) * 0.5,
	)
	var shift := Vector2(-float(HOME_ORIGIN_IN_TWO.x), 0.0)

	_map_view.draw_rect(Rect2(Vector2.ZERO, view_size), GROUND_COLOR, true)

	var two_rect := Rect2(
		origin + (Vector2.ZERO + shift - bounds.position) * map_scale,
		Vector2(TWO_SIZE_TILES) * map_scale,
	)
	var home_rect := Rect2(
		origin + (Vector2(HOME_ORIGIN_IN_TWO) + shift - bounds.position) * map_scale,
		Vector2(HOME_SIZE_TILES) * map_scale,
	)

	_map_view.draw_rect(two_rect, TWO_FILL, true)
	_map_view.draw_rect(two_rect, TWO_BORDER, false, 2.0)
	_map_view.draw_rect(home_rect, HOME_FILL, true)
	_map_view.draw_rect(home_rect, HOME_BORDER, false, 2.0)

	## Soft grid hints on the big forest only.
	var grid_step := 40.0 * map_scale
	if grid_step >= 8.0:
		var grid_col := Color(TWO_BORDER.r, TWO_BORDER.g, TWO_BORDER.b, 0.22)
		var x := two_rect.position.x
		while x <= two_rect.position.x + two_rect.size.x + 0.5:
			_map_view.draw_line(
				Vector2(x, two_rect.position.y),
				Vector2(x, two_rect.position.y + two_rect.size.y),
				grid_col,
				1.0
			)
			x += grid_step
		var y := two_rect.position.y
		while y <= two_rect.position.y + two_rect.size.y + 0.5:
			_map_view.draw_line(
				Vector2(two_rect.position.x, y),
				Vector2(two_rect.position.x + two_rect.size.x, y),
				grid_col,
				1.0
			)
			y += grid_step

	var font := ThemeDB.fallback_font
	if font != null:
		_map_view.draw_string(
			font,
			home_rect.position + Vector2(4.0, minf(14.0, home_rect.size.y - 2.0)),
			"Home",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color(0.95, 0.98, 0.88, 1.0)
		)
		_map_view.draw_string(
			font,
			two_rect.position + Vector2(8, 18),
			"Forest Two",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.9, 0.95, 0.82, 1.0)
		)

	_draw_building_markers(origin, bounds.position, shift, map_scale, font)
	_draw_portal_marker(origin, bounds.position, shift, map_scale, font)

	var player_tile := _player_combined_tile()
	if player_tile.x < -9000.0:
		return
	var marker := origin + (player_tile + shift + Vector2(0.5, 0.5) - bounds.position) * map_scale
	marker.x = clampf(marker.x, origin.x, origin.x + drawn_size.x)
	marker.y = clampf(marker.y, origin.y, origin.y + drawn_size.y)
	_map_view.draw_circle(marker, 7.0, DOT_RING)
	_map_view.draw_circle(marker, 4.5, DOT_COLOR)


func _draw_building_markers(
	origin: Vector2,
	bounds_pos: Vector2,
	shift: Vector2,
	map_scale: float,
	font: Font,
) -> void:
	for plot in ForestPlotCatalog.all_plots():
		var center: Vector2i = plot.get("center_tile", Vector2i.ZERO) as Vector2i
		var label := str(plot.get("display_name", "Home"))
		var pos := origin + (Vector2(center) + shift + Vector2(0.5, 0.5) - bounds_pos) * map_scale
		var diamond := PackedVector2Array([
			pos + Vector2(0.0, -6.0),
			pos + Vector2(6.0, 0.0),
			pos + Vector2(0.0, 6.0),
			pos + Vector2(-6.0, 0.0),
		])
		_map_view.draw_colored_polygon(diamond, BUILDING_FILL)
		_map_view.draw_polyline(diamond, BUILDING_BORDER, 1.5, true)
		if font != null:
			_map_view.draw_string(
				font,
				pos + Vector2(8.0, 4.0),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				11,
				BUILDING_LABEL
			)


func _draw_portal_marker(
	origin: Vector2,
	bounds_pos: Vector2,
	shift: Vector2,
	map_scale: float,
	font: Font,
) -> void:
	var tile := ForestPlotCatalog.VISITOR_PORTAL_TILE
	var pos := origin + (Vector2(tile) + shift + Vector2(0.5, 0.5) - bounds_pos) * map_scale
	var star := PackedVector2Array([
		pos + Vector2(0.0, -7.0),
		pos + Vector2(2.2, -2.2),
		pos + Vector2(7.0, -2.0),
		pos + Vector2(3.2, 1.2),
		pos + Vector2(4.5, 6.5),
		pos + Vector2(0.0, 3.2),
		pos + Vector2(-4.5, 6.5),
		pos + Vector2(-3.2, 1.2),
		pos + Vector2(-7.0, -2.0),
		pos + Vector2(-2.2, -2.2),
	])
	_map_view.draw_colored_polygon(star, PORTAL_FILL)
	_map_view.draw_polyline(star, PORTAL_BORDER, 1.5, true)
	if font != null:
		_map_view.draw_string(
			font,
			pos + Vector2(9.0, 4.0),
			"Visitor Portal",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11,
			PORTAL_LABEL
		)
