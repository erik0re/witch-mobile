class_name ShopTablePanel
extends Panel
## Shop table menu: the chosen item's name, sale price, owned quantity, and a
## square with the item picture. Tapping the square opens the sellable list.

signal square_requested(table_index: int)
## Back arrow on the table menu.
signal close_requested

const INK := Color(0.22, 0.16, 0.08)
const PAPER := Color(0.96, 0.91, 0.78)
const SQUARE := 72.0

var table := -1

var _back: TextureButton
var _title: Label
var _title_rule: ColorRect
var _item_name: RichTextLabel
var _square: Panel
var _icon: TextureRect
var _plus: Label
var _price: Label
var _quantity: Label
var _bonus: Label
var _upgrade: Button
var _upgrade_note: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = INK
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", style)
	_build()
	if not GameState.bag_changed.is_connected(_on_bag_changed):
		GameState.bag_changed.connect(_on_bag_changed)
	if not GameState.shop_tables_changed.is_connected(_on_bag_changed):
		GameState.shop_tables_changed.connect(_on_bag_changed)
	if not GameState.renown_changed.is_connected(_on_bag_changed):
		GameState.renown_changed.connect(_on_bag_changed)


func show_table(index: int) -> void:
	table = index
	visible = true
	refresh()


func refresh() -> void:
	if table < 0:
		return
	var tier := GameState.get_shop_table_tier(table)
	_title.text = ItemShopCatalog.tier_name(tier)
	var bonus := int(round(ItemShopCatalog.tier_bonus(tier) * 100.0))
	_bonus.text = "Regular sale price" if bonus <= 0 else "+%d%% sale price" % bonus
	_bonus.visible = true
	_refresh_upgrade(tier)
	var item_id := GameState.get_shop_assignment(table)
	var chosen := not item_id.is_empty()
	_plus.visible = not chosen
	_icon.visible = chosen
	_icon.texture = ItemCatalog.get_icon(item_id) if chosen else null
	if chosen:
		_item_name.text = "[center][u]%s[/u][/center]" % ItemCatalog.get_display_name(item_id)
		_price.text = "Sells for %dg" % ItemShopCatalog.price_for_table(item_id, tier)
		_quantity.text = "You have x %d" % GameState.count_item(item_id)
	else:
		_item_name.text = "[center][u]Choose an item[/u][/center]"
		_price.text = ""
		_quantity.text = ""
	_price.visible = chosen
	_quantity.visible = chosen


func first_square() -> Control:
	return _square


func layout_panel(area: Vector2) -> void:
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	size = Vector2(width, height)
	position = ((area - size) * 0.5).round()
	clip_contents = true
	_place_back_and_title(width)
	_title_rule.position = Vector2(16, 50)
	_title_rule.size = Vector2(width - 32, 2)
	_item_name.position = Vector2(12, 68)
	_item_name.size = Vector2(width - 24, 36)
	_square.position = Vector2(roundf((width - SQUARE) * 0.5), 118)
	_square.size = Vector2(SQUARE, SQUARE)
	_price.position = Vector2(12, 204)
	_price.size = Vector2(width - 24, 28)
	_quantity.position = Vector2(12, 232)
	_quantity.size = Vector2(width - 24, 28)
	_bonus.position = Vector2(12, 262)
	_bonus.size = Vector2(width - 24, 24)
	_upgrade.position = Vector2(roundf((width - 220.0) * 0.5), 300)
	_upgrade.size = Vector2(220, 44)
	_upgrade_note.position = Vector2(12, 348)
	_upgrade_note.size = Vector2(width - 24, 24)


func _build() -> void:
	_back = PlayerProfileMenu.make_back_arrow()
	_back.pressed.connect(func() -> void: close_requested.emit())
	add_child(_back)
	_title = _label("StationName", 28)
	_title.text = "Shop table"
	add_child(_title)
	_title_rule = ColorRect.new()
	_title_rule.name = "TitleRule"
	_title_rule.color = INK
	_title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_rule)
	_item_name = RichTextLabel.new()
	_item_name.name = "ItemName"
	_item_name.bbcode_enabled = true
	_item_name.fit_content = true
	_item_name.scroll_active = false
	_item_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_name.add_theme_color_override("default_color", INK)
	_item_name.add_theme_font_size_override("normal_font_size", 22)
	add_child(_item_name)
	_square = Panel.new()
	_square.name = "ItemSquare"
	_square.mouse_filter = Control.MOUSE_FILTER_STOP
	var square_style := StyleBoxFlat.new()
	square_style.bg_color = PAPER
	square_style.border_color = INK
	square_style.set_border_width_all(2)
	square_style.set_corner_radius_all(4)
	_square.add_theme_stylebox_override("panel", square_style)
	_square.gui_input.connect(_on_square_input)
	add_child(_square)
	_icon = TextureRect.new()
	_icon.name = "Icon"
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.offset_left = 8
	_icon.offset_top = 8
	_icon.offset_right = -8
	_icon.offset_bottom = -8
	_square.add_child(_icon)
	_plus = _label("Plus", 36)
	_plus.text = "+"
	_plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_square.add_child(_plus)
	_price = _label("SalePrice", 18)
	add_child(_price)
	_quantity = _label("OwnedQuantity", 18)
	add_child(_quantity)
	_bonus = _label("SaleBonus", 16)
	add_child(_bonus)
	_upgrade = Button.new()
	_upgrade.name = "UpgradeButton"
	_upgrade.focus_mode = Control.FOCUS_NONE
	_upgrade.text = "Upgrade"
	MiniGameTheme.style_wood_button(_upgrade, MiniGameTheme.map_palette())
	_upgrade.add_theme_font_size_override("font_size", 16)
	_upgrade.pressed.connect(_on_upgrade_pressed)
	add_child(_upgrade)
	_upgrade_note = _label("UpgradeNote", 14)
	add_child(_upgrade_note)


func _on_square_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if table < 0:
		return
	_square.accept_event()
	square_requested.emit(table)


func _refresh_upgrade(tier: int) -> void:
	var goal := tier + 1
	if goal >= ItemShopCatalog.TIER_COUNT:
		_upgrade.visible = false
		_upgrade_note.visible = true
		_upgrade_note.text = "Best table"
		return
	_upgrade.visible = true
	var cost := ItemShopCatalog.upgrade_price(tier, goal)
	var next_name := ItemShopCatalog.tier_name(goal)
	if not ItemShopCatalog.tier_unlocked(goal, GameState.get_renown_level()):
		_upgrade.disabled = true
		_upgrade.text = "Upgrade"
		_upgrade.self_modulate = Color.WHITE
		_upgrade_note.visible = true
		_upgrade_note.text = "%s at renown %d" % [next_name, ItemShopCatalog.tier_unlock(goal)]
		return
	_upgrade.disabled = false
	_upgrade.text = "Upgrade %dg" % cost
	var affordable := GameState.gold >= GameState.buy_price(cost)
	_upgrade.self_modulate = Color.WHITE if affordable else Color(0.6, 0.6, 0.6)
	_upgrade_note.visible = true
	_upgrade_note.text = "To %s" % next_name


func _on_upgrade_pressed() -> void:
	if table < 0:
		return
	if GameState.try_upgrade_shop_table(table):
		refresh()
		return
	PickupPopup.spawn_text(self, "Not enough gold", _upgrade.position + _upgrade.size * 0.5)
	refresh()


func _on_bag_changed() -> void:
	if visible:
		refresh()


## Same back arrow as the item lists, on the left of the table name.
func _place_back_and_title(width: float) -> void:
	var back_size := _back.custom_minimum_size
	if back_size.x <= 0.0 or back_size.y <= 0.0:
		back_size = Vector2(36, 36)
	_back.position = Vector2(8, 4)
	_back.size = back_size
	var side := back_size.x + 8.0
	_title.position = Vector2(side, 6)
	_title.size = Vector2(maxf(0.0, width - side * 2.0), 36)


func _label(node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
