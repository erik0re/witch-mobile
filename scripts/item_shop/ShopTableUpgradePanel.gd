class_name ShopTableUpgradePanel
extends Panel
## Per-table upgrades: sale price and renown earned per sale. Each purchase
## adds 1%, from 100% up to 1000%. Back returns to the table menu.

signal close_requested
signal upgraded

const INK := Color(0.22, 0.16, 0.08)

var table := -1

var _back: TextureButton
var _title: Label
var _title_rule: ColorRect
var _sale: Button
var _renown: Button
var _sale_cost: Label
var _renown_cost: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override("panel", MiniGameTheme.paper_menu_style())
	_build()
	if not GameState.shop_tables_changed.is_connected(_on_changed):
		GameState.shop_tables_changed.connect(_on_changed)


func show_table(index: int) -> void:
	table = index
	visible = true
	refresh()


func refresh() -> void:
	if table < 0:
		return
	_fill(_sale, _sale_cost, "Sale price", GameState.get_shop_sale_level(table))
	_fill(_renown, _renown_cost, "Renown", GameState.get_shop_renown_level(table))


func layout_panel(area: Vector2) -> void:
	var width := minf(340.0, area.x - 24.0)
	var height := minf(268.0, area.y - 24.0)
	size = Vector2(width, height)
	position = ((area - size) * 0.5).round()
	clip_contents = false
	_place_back_and_title(width)
	_title_rule.position = Vector2(16, 50)
	_title_rule.size = Vector2(width - 32, 2)
	_sale.position = Vector2(20, 68)
	_sale.size = Vector2(width - 40, 48)
	_sale_cost.position = Vector2(20, 118)
	_sale_cost.size = Vector2(width - 40, 22)
	_renown.position = Vector2(20, 150)
	_renown.size = Vector2(width - 40, 48)
	_renown_cost.position = Vector2(20, 200)
	_renown_cost.size = Vector2(width - 40, 22)


func _fill(button: Button, cost_label: Label, kind: String, level: int) -> void:
	var now := ItemShopCatalog.table_upgrade_percent(level)
	var cost := ItemShopCatalog.table_upgrade_cost(level)
	if cost < 0:
		button.text = "%s %d%%" % [kind, now]
		button.disabled = true
		cost_label.text = "Max"
		return
	button.text = "%s %d%% -> %d%%" % [kind, now, now + 1]
	button.disabled = GameState.gold < GameState.buy_price(cost)
	cost_label.text = "%dg" % GameState.buy_price(cost)


func _build() -> void:
	_back = PlayerProfileMenu.make_back_arrow()
	_back.pressed.connect(func() -> void: close_requested.emit())
	add_child(_back)
	_title = _label("StationName", 28)
	_title.text = "Upgrade table"
	add_child(_title)
	_title_rule = ColorRect.new()
	_title_rule.name = "TitleRule"
	_title_rule.color = INK
	_title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title_rule)
	_sale = _upgrade_button("SaleUpgrade")
	_sale.pressed.connect(_on_sale)
	add_child(_sale)
	_sale_cost = _label("SaleCost", 16)
	add_child(_sale_cost)
	_renown = _upgrade_button("RenownUpgrade")
	_renown.pressed.connect(_on_renown)
	add_child(_renown)
	_renown_cost = _label("RenownCost", 16)
	add_child(_renown_cost)


func _upgrade_button(node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	MiniGameTheme.style_paper_button(button, ProfileMenuTheme.palette())
	return button


func _on_sale() -> void:
	if GameState.try_upgrade_shop_sale(table):
		upgraded.emit()
	refresh()


func _on_renown() -> void:
	if GameState.try_upgrade_shop_renown(table):
		upgraded.emit()
	refresh()


func _on_changed() -> void:
	if visible:
		refresh()


func _place_back_and_title(width: float) -> void:
	var back_size := _back.custom_minimum_size
	if back_size.x <= 0.0 or back_size.y <= 0.0:
		back_size = Vector2(36, 36)
	_back.position = Vector2(16, 12)
	_back.size = back_size
	_back.z_index = 2
	var side := back_size.x + 16.0
	_title.position = Vector2(side, 8)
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
