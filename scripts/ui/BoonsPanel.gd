class_name BoonsPanel
extends PanelContainer
## Boons page of the home menu. Six tabs, one god name each. Opens on the first god.
## Each tab starts with a statue. Rocks fill the statue from the bottom.
## After the statue is built, favorite bundles can be offered toward the next level.

signal back_requested

const TITLE_FONT_SIZE := 26
const BODY_FONT_SIZE := 16
const TAB_FONT_SIZE := 12
const STATUE_SIZE := Vector2(92, 168)
const ICON_PX := 28
const STATUE_DARK := Color(0.28, 0.28, 0.28)
const STATUE_FILL := Color(0.93, 0.91, 0.84)

var _tab := 0
var _title: Label
var _statue: StatueOval
var _progress: Label
var _build_button: Button
var _have_label: Label
var _offers: VBoxContainer
var _scroll: DragScrollContainer
var _effect_label: Label
var _next_label: Label
var _tab_buttons: Array[Button] = []
var _statue_holding := false
var _statue_held := 0.0
var _statue_tick := 0.0
var _statue_hold_steps: Array[int] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_process(false)
	MiniGameTheme.apply_menu_frame(self, MiniGameTheme.MenuFrameKind.BRANCHES)
	var palette := ProfileMenuTheme.palette()

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "Body"
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back)
	var heading := Label.new()
	heading.text = "Boons"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	heading.add_theme_color_override("font_color", palette.title)
	header.add_child(heading)
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	var tabs := GridContainer.new()
	tabs.name = "Tabs"
	tabs.columns = 3
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	vbox.add_child(tabs)
	for i in BoonCatalog.GOD_COUNT:
		var tab := Button.new()
		tab.name = "Tab%d" % (i + 1)
		tab.text = BoonCatalog.god_name(i)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 32)
		tab.clip_text = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_size_override("font_size", TAB_FONT_SIZE)
		MiniGameTheme.style_wood_button(tab, MiniGameTheme.map_palette())
		tab.pressed.connect(_on_tab_pressed.bind(i))
		tabs.add_child(tab)
		_tab_buttons.append(tab)

	_title = Label.new()
	_title.name = "GodName"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", palette.title)
	vbox.add_child(_title)

	var statue_wrap := CenterContainer.new()
	statue_wrap.name = "StatueWrap"
	statue_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(statue_wrap)
	_statue = StatueOval.new()
	_statue.name = "Statue"
	_statue.custom_minimum_size = STATUE_SIZE
	_statue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	statue_wrap.add_child(_statue)

	_progress = Label.new()
	_progress.name = "Progress"
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_progress.add_theme_color_override("font_color", palette.text)
	vbox.add_child(_progress)

	_build_button = Button.new()
	_build_button.name = "BuildRock"
	_build_button.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_build_button, MiniGameTheme.map_palette())
	_build_button.button_down.connect(_on_statue_down)
	_build_button.button_up.connect(_on_statue_up)
	vbox.add_child(_build_button)

	_have_label = Label.new()
	_have_label.name = "RockHave"
	_have_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_have_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_have_label.add_theme_font_size_override("font_size", 14)
	_have_label.add_theme_color_override("font_color", palette.muted)
	vbox.add_child(_have_label)

	_scroll = DragScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vbox.add_child(_scroll)

	_offers = VBoxContainer.new()
	_offers.name = "OfferList"
	_offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offers.add_theme_constant_override("separation", 8)
	_scroll.add_child(_offers)

	_effect_label = Label.new()
	_effect_label.name = "BoonEffect"
	_effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_effect_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_effect_label.add_theme_font_size_override("font_size", 13)
	_effect_label.add_theme_color_override("font_color", palette.text)
	vbox.add_child(_effect_label)

	_next_label = Label.new()
	_next_label.name = "NextLevel"
	_next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_label.add_theme_font_size_override("font_size", 13)
	_next_label.add_theme_color_override("font_color", palette.muted)
	vbox.add_child(_next_label)

	_keep_panel_size()


func refresh() -> void:
	_stop_statue_hold()
	_tab = _first_unlocked_tab()
	_refresh_tab()


func current_tab() -> int:
	return _tab


func statue_ratio() -> float:
	return _statue.ratio if _statue != null else 0.0


func statue_hold_steps() -> Array[int]:
	return _statue_hold_steps.duplicate()


func _process(delta: float) -> void:
	if not _statue_holding:
		return
	_statue_held += delta
	_statue_tick += delta
	if _statue_tick < BoonCatalog.STATUE_HOLD_TICK:
		return
	_statue_tick = 0.0
	_offer_statue(BoonCatalog.statue_hold_amount(_statue_held))


func _on_tab_pressed(index: int) -> void:
	if not _boon_unlocked(index):
		return
	_stop_statue_hold()
	_tab = clampi(index, 0, BoonCatalog.GOD_COUNT - 1)
	_refresh_tab()


func _boon_unlocked(god: int) -> bool:
	return GameState.is_boon_statue_stone_unlocked(god) or GameState.is_boon_statue_complete(god)


func _first_unlocked_tab() -> int:
	for i in BoonCatalog.GOD_COUNT:
		if _boon_unlocked(i):
			return i
	return 0


func _refresh_tab() -> void:
	if not _boon_unlocked(_tab):
		_tab = _first_unlocked_tab()
	for i in _tab_buttons.size():
		var unlocked := _boon_unlocked(i)
		_tab_buttons[i].visible = unlocked
		_tab_buttons[i].modulate = Color(1.25, 1.2, 1.05) if i == _tab else Color.WHITE
	_title.text = BoonCatalog.god_name(_tab)
	var built := GameState.is_boon_statue_complete(_tab)
	_build_button.visible = not built
	_have_label.visible = not built
	_scroll.visible = built
	_effect_label.visible = built
	_next_label.visible = built
	_effect_label.text = BoonCatalog.god_blurb(_tab) if built else ""
	for child in _offers.get_children():
		child.queue_free()
	if not built:
		_refresh_statue()
		_keep_panel_size()
		return
	_statue.ratio = 1.0
	_refresh_offers()
	_keep_panel_size()


func _refresh_statue() -> void:
	var stone := BoonCatalog.statue_stone(_tab)
	var offered := GameState.get_boon_statue(_tab)
	var need := BoonCatalog.STATUE_STONE_NEED
	var have := GameState.count_item(stone)
	var stone_name := ItemCatalog.get_display_name(stone)
	var stone_ready := GameState.is_boon_statue_stone_unlocked(_tab)
	_progress.visible = true
	_statue.ratio = 0.0 if need <= 0 else float(offered) / float(need)
	_build_button.text = "Build: %s x1" % stone_name
	if not stone_ready:
		_progress.text = BoonCatalog.statue_stone_drop_text(_tab)
		_have_label.text = ""
		_build_button.disabled = true
		return
	_progress.text = "%d/%d" % [offered, need]
	_have_label.text = "%d %s in the bag" % [have, stone_name]
	_build_button.disabled = have <= 0


func _refresh_offers() -> void:
	var level := GameState.get_boon_level(_tab)
	var xp := GameState.get_boon_xp(_tab)
	if level >= BoonCatalog.MAX_LEVEL:
		_progress.visible = false
		_next_label.text = "fully leveled up!"
	else:
		var need := BoonCatalog.xp_to_next_level(level)
		_progress.visible = true
		_progress.text = "%d/%d" % [xp, need]
		_next_label.text = "%d%% -> %d%%" % [level, level + 1]
	for item_id in BoonCatalog.favorites(_tab):
		_offers.add_child(_make_offer_row(item_id))


func _make_offer_row(item_id: String) -> Control:
	var palette := ProfileMenuTheme.palette()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var icon := TextureRect.new()
	icon.texture = ItemCatalog.get_icon(item_id)
	icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 0)
	row.add_child(labels)
	var name_label := Label.new()
	name_label.text = ItemCatalog.get_display_name(item_id)
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	name_label.add_theme_color_override("font_color", palette.title)
	labels.add_child(name_label)
	var have := GameState.count_item(item_id)
	var count_label := Label.new()
	count_label.text = "%d / %d" % [have, BoonCatalog.OFFERING_QTY]
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", palette.text)
	labels.add_child(count_label)

	var button := Button.new()
	button.name = "Offer_%s" % item_id
	button.text = "Offer"
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = have < BoonCatalog.OFFERING_QTY or GameState.get_boon_level(_tab) >= BoonCatalog.MAX_LEVEL
	MiniGameTheme.style_wood_button(button, MiniGameTheme.map_palette())
	button.pressed.connect(func() -> void:
		if _scroll != null and _scroll.took_drag():
			return
		_on_offer_pressed(item_id)
	)
	row.add_child(button)
	return row


func _on_offer_pressed(item_id: String) -> void:
	GameState.try_offer_boon(_tab, item_id)
	_refresh_tab()


func _on_statue_down() -> void:
	if not GameState.is_boon_statue_stone_unlocked(_tab):
		return
	_statue_holding = true
	_statue_held = 0.0
	_statue_tick = 0.0
	_statue_hold_steps.clear()
	set_process(true)
	_offer_statue(1)


func _on_statue_up() -> void:
	_stop_statue_hold()


func _stop_statue_hold() -> void:
	_statue_holding = false
	set_process(false)


func _offer_statue(amount: int) -> void:
	var spent := GameState.try_offer_statue(_tab, amount)
	if spent <= 0:
		_stop_statue_hold()
		_refresh_statue()
		return
	_statue_hold_steps.append(spent)
	if GameState.is_boon_statue_complete(_tab):
		_stop_statue_hold()
		_refresh_tab()
		return
	_refresh_statue()


## Stay the same size as the home menu.
func _keep_panel_size() -> void:
	if not is_inside_tree():
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var want := MenuPanelLayout.layout_size(viewport_size)
	if size != want:
		size = want


## Tall oval placeholder statue. Dark grey fills from the bottom with off-white.
class StatueOval extends Control:
	var ratio := 0.0:
		set(value):
			ratio = clampf(value, 0.0, 1.0)
			queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		_draw_ellipse(rect, BoonsPanel.STATUE_DARK, rect.position.y, rect.end.y)
		if ratio <= 0.0:
			return
		var fill_top := rect.end.y - rect.size.y * ratio
		_draw_ellipse(rect, BoonsPanel.STATUE_FILL, fill_top, rect.end.y)

	## Fills the oval between two horizontal cuts.
	func _draw_ellipse(rect: Rect2, color: Color, y0: float, y1: float) -> void:
		var top := maxf(rect.position.y, y0)
		var bottom := minf(rect.end.y, y1)
		var y := top
		while y <= bottom:
			var half := _half_width(rect, y)
			if half > 0.0:
				draw_line(
					Vector2(rect.get_center().x - half, y),
					Vector2(rect.get_center().x + half, y),
					color,
					1.0
				)
			y += 1.0

	func _half_width(rect: Rect2, y: float) -> float:
		var radius := rect.size * 0.5
		var ny := (y - rect.get_center().y) / maxf(radius.y, 0.001)
		return radius.x * sqrt(maxf(0.0, 1.0 - ny * ny))
