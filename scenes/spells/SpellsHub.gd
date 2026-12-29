class_name SpellsHub
extends CottagePlayHubBase
## Spell room: the shop's floor and back wall, five circles, and the cast menu.

const CIRCLE_PX := 72.0
const HALO_PX := 112.0
const AQUAMARINE := Color(0.40, 0.92, 0.86)
const HALO_SHADER := preload("res://shaders/spell_circle_halo.gdshader")
## Seconds for one full rainbow loop. Raise this to slow the color change.
const RAINBOW_LOOP_SECONDS := 12.0
const COLOR_FADE_SECONDS := 0.45
## Menu squares, left to right: top row then bottom row. Circles are placed
## from the top, clockwise: top, right, bottom-right, bottom-left, left.
const SQUARE_CIRCLE: Array[int] = [4, 0, 1, 3, 2]
const ICON_INSET := 12.0

var _floor_art: ShopFloorArt
var _circles: Array[Button] = []
var _circle_styles: Array[StyleBoxFlat] = []
var _halos: Array[ColorRect] = []
var _circle_icons: Array[TextureRect] = []
var _shown_color := AQUAMARINE
var _halo_amount := 0.0
var _look_fade_left := 0.0
var _was_casting := false
var _status: Label
var _menu: SpellMenu
var _list: SpellItemList
var _dim: ColorRect
var _slot := -1


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


## No walking character here. The joystick pad would eat circle taps.
func _is_input_blocked() -> bool:
	return true


func _hub_ready() -> void:
	_floor_art = ShopFloorArt.new()
	add_child(_floor_art)
	move_child(_floor_art, 0)

	_status = Label.new()
	_status.name = "SpellStatus"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	## Cream text with a dark outline, the same as other labels drawn over a scene.
	ForestTopHud.style_cream_label(_status)
	_status.add_theme_font_size_override("font_size", 16)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)

	for i in SpellCatalog.SLOT_COUNT:
		var halo := ColorRect.new()
		halo.name = "SpellHalo%d" % i
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		halo.color = Color.WHITE
		var glow := ShaderMaterial.new()
		glow.shader = HALO_SHADER
		glow.set_shader_parameter("glow", 0.0)
		glow.set_shader_parameter("ring_radius", (CIRCLE_PX * 0.5) / HALO_PX)
		halo.material = glow
		add_child(halo)
		_halos.append(halo)
		var circle := Button.new()
		circle.name = "SpellCircle%d" % i
		circle.focus_mode = Control.FOCUS_NONE
		circle.custom_minimum_size = Vector2(CIRCLE_PX, CIRCLE_PX)
		circle.text = ""
		_style_circle(circle)
		circle.pressed.connect(_open_menu)
		add_child(circle)
		_circles.append(circle)
		var icon := TextureRect.new()
		icon.name = "SpellIcon%d" % i
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.visible = false
		circle.add_child(icon)
		_circle_icons.append(icon)

	_menu = SpellMenu.new()
	_menu.name = "SpellMenu"
	_menu.visible = false
	_menu.ingredient_requested.connect(_open_list)
	_menu.closed.connect(_close_menu)
	_menu.cast_done.connect(_refresh_status)
	add_child(_menu)

	## Add the list straight to the hub, the same way the workshop does. The
	## paper menu it builds has to be a hub child so it can be sized and raised
	## above the dim. A host in between leaves that paper menu at 0×0, and the
	## square click only hides the cast menu.
	_list = SpellItemList.new()
	_list.name = "SpellItemList"
	_list.visible = false
	_list.pixel_scale = ForestTopHud.HOTBAR_SCALE
	_list.show_back_button = true
	_list.show_filter = false
	_list.back_requested.connect(_close_list)
	_list.cell_tapped.connect(_on_item_picked)
	add_child(_list)

	_dim = ColorRect.new()
	_dim.name = "SpellDim"
	_dim.color = HomeMenuOverlay.MENU_DIM
	_dim.visible = false
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.z_index = 21
	_dim.gui_input.connect(_on_dim)
	add_child(_dim)

	_refresh_status()
	_refresh_circle_look(0.0)
	_refresh_circle_icons()
	_layout_spells()


func _hub_process(_delta: float) -> void:
	_refresh_status()
	_refresh_circle_look(_delta)
	_refresh_circle_icons()
	if _menu != null and _menu.visible:
		_menu.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_spells()


func _layout_spells() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var top := 120.0
	var bottom := size.y - MenuPanelLayout.hotbar_reserve() - 12.0
	if _floor_art != null:
		_floor_art.set_wall_bottom(top)
	if _status != null:
		_status.position = Vector2(16.0, top + 8.0)
		_status.size = Vector2(size.x - 32.0, 48.0)
	var center := Vector2(size.x * 0.5, (top + bottom) * 0.5 + 12.0)
	var radius := minf(size.x, bottom - top) * 0.28
	for i in _circles.size():
		var angle := -PI * 0.5 + float(i) * TAU / float(_circles.size())
		var circle := _circles[i]
		circle.size = Vector2(CIRCLE_PX, CIRCLE_PX)
		circle.position = center + Vector2(cos(angle), sin(angle)) * radius - circle.size * 0.5
		if i < _halos.size():
			var halo := _halos[i]
			halo.size = Vector2(HALO_PX, HALO_PX)
			halo.position = circle.position + (circle.size - halo.size) * 0.5
		if i < _circle_icons.size():
			var icon := _circle_icons[i]
			icon.position = Vector2(ICON_INSET, ICON_INSET)
			icon.size = Vector2(CIRCLE_PX - ICON_INSET * 2.0, CIRCLE_PX - ICON_INSET * 2.0)
	_place_overlay(_menu)
	_place_list()
	_sync_dim()
	if _status != null and not ((_menu != null and _menu.visible) or (_list != null and _list.visible)):
		move_child(_status, get_child_count() - 1)


func _style_circle(circle: Button) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = AQUAMARINE
	style.set_border_width_all(3)
	style.set_corner_radius_all(int(CIRCLE_PX * 0.5))
	circle.add_theme_stylebox_override("normal", style)
	circle.add_theme_stylebox_override("hover", style)
	circle.add_theme_stylebox_override("pressed", style)
	circle.add_theme_stylebox_override("focus", style)
	_circle_styles.append(style)


func rainbow_color(elapsed: float) -> Color:
	var turn := fposmod(elapsed / RAINBOW_LOOP_SECONDS, 1.0)
	var hue := fposmod(AQUAMARINE.h + turn, 1.0)
	return Color.from_hsv(hue, AQUAMARINE.s, AQUAMARINE.v)


func _refresh_circle_look(delta: float) -> void:
	var casting := GameState.spell_cast_active()
	if casting != _was_casting:
		_look_fade_left = COLOR_FADE_SECONDS
		_was_casting = casting
	var target := rainbow_color(GameState.spell_rainbow_elapsed()) if casting else AQUAMARINE
	var halo_target := 1.0 if casting else 0.0
	if delta <= 0.0 or _look_fade_left <= 0.0:
		_shown_color = target
		_halo_amount = halo_target
		_look_fade_left = 0.0
	else:
		var step := clampf(delta / _look_fade_left, 0.0, 1.0)
		_shown_color = _shown_color.lerp(target, step)
		_halo_amount = lerpf(_halo_amount, halo_target, step)
		_look_fade_left = maxf(0.0, _look_fade_left - delta)
	for style in _circle_styles:
		style.border_color = _shown_color
	for circle in _circles:
		circle.queue_redraw()
	for halo in _halos:
		var material := halo.material as ShaderMaterial
		if material == null:
			continue
		material.set_shader_parameter("glow", _halo_amount)
		material.set_shader_parameter("tint", _shown_color)


func _refresh_circle_icons() -> void:
	var fills: Array = GameState.get_spell_order().get("fills", [])
	for square in SQUARE_CIRCLE.size():
		var circle := SQUARE_CIRCLE[square]
		if circle < 0 or circle >= _circle_icons.size():
			continue
		var item_id := str(fills[square]) if square < fills.size() else ""
		var icon := _circle_icons[circle]
		icon.texture = ItemCatalog.get_icon(item_id) if not item_id.is_empty() else null
		icon.visible = icon.texture != null


func _open_menu() -> void:
	_close_list()
	_menu.show_circle(0)
	_menu.visible = true
	_menu.refresh()
	_place_overlay(_menu)
	_sync_dim()


func _close_menu() -> void:
	_menu.visible = false
	_close_list()
	_sync_dim()


func _open_list(slot: int) -> void:
	_slot = slot
	_menu.refresh()
	_list.spell_type = _menu.spell_type()
	_list.slot_exclude.clear()
	for i in _menu.fills.size():
		if i == slot:
			continue
		var item_id := _menu.fills[i]
		if not item_id.is_empty():
			_list.slot_exclude.append(item_id)
	_menu.visible = false
	_list.visible = true
	_list.refresh()
	_place_list()
	_sync_dim()


func _close_list() -> void:
	_list.visible = false
	_slot = -1
	_sync_dim()


func _on_item_picked(key: String) -> void:
	if _slot < 0:
		return
	if key == "__clear__":
		_menu.set_fill(_slot, "")
	else:
		_menu.set_fill(_slot, key)
	_close_list()
	_menu.visible = true
	_sync_dim()


func _on_dim(event: InputEvent) -> void:
	var tapped := (
		(event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	)
	if not tapped:
		return
	_dim.accept_event()
	if _list.visible:
		_close_list()
		_menu.visible = true
		_sync_dim()
	else:
		_close_menu()


func _place_overlay(panel: Control) -> void:
	if panel == null:
		return
	var width := minf(340.0, size.x - 24.0)
	var height := minf(520.0, size.y - 24.0)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.anchor_right = 0.0
	panel.anchor_bottom = 0.0
	panel.size = Vector2(width, height)
	panel.position = ((size - panel.size) * 0.5).round()
	panel.z_index = 22


func _place_list() -> void:
	var panel := _list_panel()
	if panel == null:
		return
	_place_overlay(panel)


func _list_panel() -> Control:
	if _list == null:
		return null
	var walk: Node = _list
	while walk != null and walk.get_parent() != self:
		walk = walk.get_parent()
	return walk as Control


func _sync_dim() -> void:
	if _dim == null:
		return
	_dim.position = Vector2.ZERO
	_dim.size = size
	_dim.visible = (_menu != null and _menu.visible) or (_list != null and _list.visible)
	if not _dim.visible:
		return
	move_child(_dim, get_child_count() - 1)
	if _menu != null and _menu.visible:
		move_child(_menu, get_child_count() - 1)
	var panel := _list_panel()
	if _list != null and _list.visible and panel != null:
		move_child(panel, get_child_count() - 1)


func _refresh_status() -> void:
	if _status == null:
		return
	var now := Time.get_unix_time_from_system()
	var lines: PackedStringArray = PackedStringArray()
	for entry in GameState.spell_active(now):
		var left := int(ceili(float(entry.get("left", 0.0))))
		lines.append("%s  %d:%02d" % [SpellCatalog.title_of(str(entry.get("id", ""))), int(float(left) / 60.0), left % 60])
	_status.text = "\n".join(lines)
