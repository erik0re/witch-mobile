class_name RenownMenu
extends CanvasLayer
## Renown page: the player's renown level, a bar through the current level,
## the XP left until the next level, the sale price multiplier (now and at the
## next level), the foraging level that renown has unlocked, and the total
## earned, in the character
## page's branch frame. Opened from the top-left RenownBadge; the back arrow or
## a tap on the dim closes it.

## Above the profile menu (20), below the top bar (30) so the badge stays tappable.
const LAYER := 21
const TITLE_FONT_SIZE := 26
const LEVEL_FONT_SIZE := 30
const TEXT_FONT_SIZE := 20
const HINT_FONT_SIZE := 16
const BAR_H := 24.0

var _root: Control
var _panel: PanelContainer
var _level_label: Label
var _bar: RenownBar
var _xp_label: Label
var _next_label: Label
var _mult_label: Label
var _mult_next_label: Label
var _forage_label: Label
var _mine_label: Label
var _total_label: Label


func _ready() -> void:
	layer = LAYER
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dimmer"
	dim.color = HomeMenuOverlay.DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	_root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	MiniGameTheme.apply_menu_frame(_panel, MiniGameTheme.MenuFrameKind.BRANCHES)
	_root.add_child(_panel)
	_build_content()
	_place_panel()
	get_viewport().size_changed.connect(_place_panel)
	GameState.renown_changed.connect(func() -> void:
		if is_open():
			refresh()
	)


func _build_content() -> void:
	var p := ProfileMenuTheme.palette()
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.name = "HeaderRow"
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	var back := PlayerProfileMenu.make_back_arrow()
	back.pressed.connect(close)
	header.add_child(back)
	var title := _make_label("Renown", TITLE_FONT_SIZE, p.title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	## Same width as the arrow so the title stays centered on the panel.
	var balance := Control.new()
	balance.custom_minimum_size.x = back.custom_minimum_size.x
	balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(balance)

	_level_label = _make_label("", LEVEL_FONT_SIZE, p.title)
	vbox.add_child(_level_label)
	_bar = RenownBar.new()
	_bar.name = "Bar"
	_bar.border = 3.0
	_bar.custom_minimum_size = Vector2(0.0, BAR_H)
	vbox.add_child(_bar)
	_xp_label = _make_label("", TEXT_FONT_SIZE, p.text)
	vbox.add_child(_xp_label)
	_next_label = _make_label("", TEXT_FONT_SIZE, p.text)
	vbox.add_child(_next_label)
	_mult_label = _make_label("", TEXT_FONT_SIZE, p.title)
	vbox.add_child(_mult_label)
	_mult_next_label = _make_label("", HINT_FONT_SIZE, p.muted)
	vbox.add_child(_mult_next_label)
	_forage_label = _make_label("", TEXT_FONT_SIZE, p.text)
	vbox.add_child(_forage_label)
	_mine_label = _make_label("", TEXT_FONT_SIZE, p.text)
	_mine_label.visible = false
	vbox.add_child(_mine_label)
	_total_label = _make_label("", HINT_FONT_SIZE, p.muted)
	vbox.add_child(_total_label)
	var hint := _make_label(
		"A shop sale grants renown equal to the item's worth. A common plant is %d. Filling a request pays twice what selling those items would." % RenownLevels.XP_PER_SALE,
		HINT_FONT_SIZE,
		p.muted
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	## A wrapped label with no width yet measures one word per line, which
	## would stretch the panel past the standard menu size.
	hint.custom_minimum_size.x = 200.0
	vbox.add_child(hint)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Same size and place as the home menu and the other branch pages.
func _place_panel() -> void:
	MenuPanelLayout.place(_panel, _root.get_viewport_rect().size)


func is_open() -> bool:
	return _root != null and _root.visible


func open() -> void:
	refresh()
	_root.visible = true
	_place_panel()
	_place_panel.call_deferred()


func close() -> void:
	_root.visible = false


func refresh() -> void:
	var xp := GameState.renown_xp
	var level := RenownLevels.level_for(xp)
	_level_label.text = "Renown Level %d" % level
	_bar.ratio = RenownLevels.progress(xp)
	if level >= RenownLevels.MAX_LEVEL:
		_xp_label.text = "%d XP" % xp
		_next_label.text = "Max renown reached!"
	else:
		_xp_label.text = "%d / %d XP" % [RenownLevels.xp_into_level(xp), RenownLevels.xp_to_next(level)]
		_next_label.text = "%d XP until Level %d" % [RenownLevels.xp_until_next(xp), level + 1]
	_mult_label.text = "Sale price multiplier: %s" % RenownLevels.multiplier_text(RenownLevels.sale_multiplier(level))
	if level >= RenownLevels.MAX_LEVEL:
		_mult_next_label.text = "The highest multiplier"
	else:
		_mult_next_label.text = "%s at Level %d" % [RenownLevels.multiplier_text(RenownLevels.sale_multiplier(level + 1)), level + 1]
	_forage_label.text = "Foraging unlocked: Level %d" % mini(level, ForageCatalog.level_count())
	if RenownUnlocks.mining_unlocked(level):
		_mine_label.visible = true
		_mine_label.text = "Mining unlocked: Level %d" % MineCatalog.unlocked_count(level)
	else:
		_mine_label.visible = false
	_total_label.text = "Total renown earned: %d" % xp


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_root.accept_event()
		close()
