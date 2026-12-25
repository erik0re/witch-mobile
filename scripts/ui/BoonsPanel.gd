class_name BoonsPanel
extends PanelContainer
## Boons page of the home menu. Six numbered tabs, one goddess each. Opens on tab 1.
## Each tab starts locked behind a statue. After 10000 of that goddess's stone,
## the XP bar, levels, and bundle offering buttons appear.

signal back_requested

const TITLE_FONT_SIZE := 26
const BODY_FONT_SIZE := 16
const TAB_FONT_SIZE := 18
const BAR_H := 22.0
const ICON_PX := 28

var _tab := 0
var _title: Label
var _blurb: Label
var _level_label: Label
var _bar: RenownBar
var _xp_label: Label
var _chance_label: Label
var _offers: VBoxContainer
var _scroll: ScrollContainer
var _tab_buttons: Array[Button] = []
var _statue_box: VBoxContainer
var _statue_label: Label
var _statue_bar: RenownBar
var _statue_progress: Label
var _statue_have: Label
var _statue_button: Button
var _statue_holding := false
var _statue_held := 0.0
var _statue_tick := 0.0
var _statue_hold_steps: Array[int] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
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

	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs)
	for i in BoonCatalog.GOD_COUNT:
		var tab := Button.new()
		tab.name = "Tab%d" % (i + 1)
		tab.text = str(i + 1)
		tab.custom_minimum_size = Vector2(40, 40)
		tab.focus_mode = Control.FOCUS_NONE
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

	_blurb = Label.new()
	_blurb.name = "GodBlurb"
	_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blurb.custom_minimum_size.x = 240.0
	_blurb.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_blurb.add_theme_color_override("font_color", palette.text)
	vbox.add_child(_blurb)

	_statue_box = VBoxContainer.new()
	_statue_box.name = "StatueBox"
	_statue_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_statue_box)

	_statue_label = Label.new()
	_statue_label.name = "StatueLabel"
	_statue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_statue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_statue_label.custom_minimum_size.x = 240.0
	_statue_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_statue_label.add_theme_color_override("font_color", palette.title)
	_statue_box.add_child(_statue_label)

	_statue_bar = RenownBar.new()
	_statue_bar.name = "StatueBar"
	_statue_bar.border = 3.0
	_statue_bar.custom_minimum_size = Vector2(0.0, BAR_H)
	_statue_box.add_child(_statue_bar)

	_statue_progress = Label.new()
	_statue_progress.name = "StatueProgress"
	_statue_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_statue_progress.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_statue_progress.add_theme_color_override("font_color", palette.text)
	_statue_box.add_child(_statue_progress)

	_statue_have = Label.new()
	_statue_have.name = "StatueHave"
	_statue_have.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_statue_have.add_theme_font_size_override("font_size", 14)
	_statue_have.add_theme_color_override("font_color", palette.muted)
	_statue_box.add_child(_statue_have)

	_statue_button = Button.new()
	_statue_button.name = "StatueOffer"
	_statue_button.text = "Offer 1"
	_statue_button.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_wood_button(_statue_button, MiniGameTheme.map_palette())
	_statue_button.button_down.connect(_on_statue_down)
	_statue_button.button_up.connect(_on_statue_up)
	_statue_box.add_child(_statue_button)

	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_level_label.add_theme_color_override("font_color", palette.title)
	vbox.add_child(_level_label)

	_bar = RenownBar.new()
	_bar.name = "XpBar"
	_bar.border = 3.0
	_bar.custom_minimum_size = Vector2(0.0, BAR_H)
	vbox.add_child(_bar)

	_xp_label = Label.new()
	_xp_label.name = "XpLabel"
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_xp_label.add_theme_color_override("font_color", palette.text)
	vbox.add_child(_xp_label)

	_chance_label = Label.new()
	_chance_label.name = "ChanceLabel"
	_chance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chance_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	_chance_label.add_theme_color_override("font_color", palette.muted)
	vbox.add_child(_chance_label)

	_scroll = ScrollContainer.new()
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


func refresh() -> void:
	_stop_statue_hold()
	_tab = 0
	_refresh_tab()


func current_tab() -> int:
	return _tab


func xp_ratio() -> float:
	return _bar.ratio if _bar != null else 0.0


func statue_ratio() -> float:
	return _statue_bar.ratio if _statue_bar != null else 0.0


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
	_stop_statue_hold()
	_tab = clampi(index, 0, BoonCatalog.GOD_COUNT - 1)
	_refresh_tab()


func _refresh_tab() -> void:
	for i in _tab_buttons.size():
		var stone_ready := GameState.is_boon_statue_stone_unlocked(i) or GameState.is_boon_statue_complete(i)
		if i == _tab:
			_tab_buttons[i].modulate = Color(1.25, 1.2, 1.05) if stone_ready else Color(0.7, 0.7, 0.7)
		else:
			_tab_buttons[i].modulate = Color.WHITE if stone_ready else Color(0.55, 0.55, 0.55)
	_title.text = BoonCatalog.god_name(_tab)
	_blurb.text = BoonCatalog.god_blurb(_tab)
	var unlocked := GameState.is_boon_statue_complete(_tab)
	_statue_box.visible = not unlocked
	_level_label.visible = unlocked
	_bar.visible = unlocked
	_xp_label.visible = unlocked
	_chance_label.visible = unlocked
	_scroll.visible = unlocked
	if not unlocked:
		_refresh_statue()
		for child in _offers.get_children():
			child.queue_free()
		return
	var level := GameState.get_boon_level(_tab)
	var xp := GameState.get_boon_xp(_tab)
	_level_label.text = "Level %d" % level
	if level >= BoonCatalog.MAX_LEVEL:
		_bar.ratio = 1.0
		_xp_label.text = "Max level"
	else:
		var need := BoonCatalog.xp_to_next_level(level)
		_bar.ratio = 0.0 if need <= 0 else float(xp) / float(need)
		_xp_label.text = "%d / %d XP" % [xp, need]
	_chance_label.text = "Chance %d%%" % level
	for child in _offers.get_children():
		child.queue_free()
	for item_id in BoonCatalog.favorites(_tab):
		_offers.add_child(_make_offer_row(item_id))


func _refresh_statue() -> void:
	var stone := BoonCatalog.statue_stone(_tab)
	var offered := GameState.get_boon_statue(_tab)
	var need := BoonCatalog.STATUE_STONE_NEED
	var remain := maxi(0, need - offered)
	var have := GameState.count_item(stone)
	var stone_ready := GameState.is_boon_statue_stone_unlocked(_tab)
	if not stone_ready:
		_statue_label.text = BoonCatalog.statue_stone_drop_text(_tab)
		_statue_bar.ratio = 0.0
		_statue_progress.text = "Statue locked"
		_statue_have.text = ""
		_statue_button.disabled = true
		return
	_statue_label.text = "Build the statue with %s" % ItemCatalog.get_display_name(stone)
	_statue_bar.ratio = 0.0 if need <= 0 else float(offered) / float(need)
	_statue_progress.text = "%d offered · %d remaining" % [offered, remain]
	_statue_have.text = "%d %s in the bag" % [have, ItemCatalog.get_display_name(stone)]
	_statue_button.disabled = have <= 0 or remain <= 0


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
	name_label.add_theme_font_size_override("font_size", BODY_FONT_SIZE)
	name_label.add_theme_color_override("font_color", palette.title)
	labels.add_child(name_label)
	var have := GameState.count_item(item_id)
	var count_label := Label.new()
	count_label.text = "%d / %d  ·  +%d XP" % [have, BoonCatalog.OFFERING_QTY, BoonCatalog.offering_xp(item_id)]
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", palette.text)
	labels.add_child(count_label)

	var button := Button.new()
	button.name = "Offer_%s" % item_id
	button.text = "Offer 100"
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = have < BoonCatalog.OFFERING_QTY
	MiniGameTheme.style_wood_button(button, MiniGameTheme.map_palette())
	button.pressed.connect(_on_offer_pressed.bind(item_id))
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
