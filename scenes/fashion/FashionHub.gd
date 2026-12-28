class_name FashionHub
extends CottagePlayHubBase
## Fashion store. The wood floor and carpet sit behind a dark tint, and a
## panel in the middle sells decor. Clothes tabs are still empty.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
const TAB_DECOR := 0
const TAB_CLOTHES := 1
const TAB_PETS := 2

var _panel: PanelContainer
var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _decor_list: VBoxContainer
var _tab := TAB_DECOR
## item_id -> its row's buy button.
var _buy_buttons: Dictionary = {}


func _map_node_name() -> String:
	return ""


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.FASHION


func _tutorial_targets(step: String) -> Array:
	if step != Tutorial.FASHION_BUY or _home_menu.is_open() or _tab != TAB_DECOR:
		return []
	var buy := _buy_buttons.get(DecorCatalog.ITEM_STUMP) as Button
	return [buy] if buy != null else []


## Tutorial: the player's first stump is on the house.
func _is_free_stump(item_id: String) -> bool:
	return item_id == DecorCatalog.ITEM_STUMP and Tutorial.is_at(Tutorial.FASHION_BUY)


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


func _is_input_blocked() -> bool:
	return true


func _hub_ready() -> void:
	var floor_art := TextureRect.new()
	floor_art.name = "FloorArt"
	floor_art.texture = FLOOR_TEX
	floor_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor_art.stretch_mode = TextureRect.STRETCH_SCALE
	floor_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	floor_art.modulate = Color(0.55, 0.5, 0.46)
	add_child(floor_art)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.0, 0.0, 0.0, 0.42)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	_panel = PanelContainer.new()
	_panel.name = "StorePanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override(
		"panel",
		WoodlandUi.paper_textbox_style(WoodlandUi.paper_textbox_medium())
	)
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(column)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	column.add_child(tab_row)
	_add_tab(tab_row, "Decor", TAB_DECOR)
	_add_tab(tab_row, "Clothes", TAB_CLOTHES)
	_add_tab(tab_row, "Pet clothes", TAB_PETS)

	var decor_page := _make_decor_page()
	var clothes_page := _make_soon_page("Coming soon")
	var pets_page := _make_soon_page("Coming soon")
	column.add_child(decor_page)
	column.add_child(clothes_page)
	column.add_child(pets_page)
	_pages = [decor_page, clothes_page, pets_page]
	_show_tab(TAB_DECOR)
	resized.connect(_layout_panel)
	_layout_panel()
	if not GameState.bag_changed.is_connected(_refresh_decor):
		GameState.bag_changed.connect(_refresh_decor)


func _add_tab(row: HBoxContainer, text: String, index: int) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 40)
	MiniGameTheme.style_wood_button(button, ProfileMenuTheme.palette())
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(_show_tab.bind(index))
	row.add_child(button)
	_tabs.append(button)


func _make_decor_page() -> Control:
	var scroll := DragScrollContainer.new()
	scroll.name = "DecorPage"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_decor_list = VBoxContainer.new()
	_decor_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_decor_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_decor_list)
	_refresh_decor()
	return scroll


func _make_soon_page(text: String) -> Control:
	var page := CenterContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.visible = false
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.22, 0.16, 0.08))
	label.add_theme_font_size_override("font_size", 22)
	page.add_child(label)
	return page


func _show_tab(index: int) -> void:
	_tab = index
	for i in _pages.size():
		_pages[i].visible = i == index
	for i in _tabs.size():
		_tabs[i].modulate = Color(1.12, 1.08, 0.92) if i == index else Color(0.72, 0.72, 0.72)
	if index == TAB_DECOR:
		_refresh_decor()


func _refresh_decor() -> void:
	if _decor_list == null:
		return
	for child in _decor_list.get_children():
		_decor_list.remove_child(child)
		child.queue_free()
	_buy_buttons.clear()
	for item_id in DecorCatalog.shop_item_ids():
		_decor_list.add_child(_make_row(item_id))


func _make_row(item_id: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 52)
	var icon := TextureRect.new()
	icon.texture = ItemCatalog.get_icon(item_id)
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var item_name := Label.new()
	item_name.text = ItemCatalog.get_display_name(item_id)
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_name.add_theme_color_override("font_color", Color(0.22, 0.16, 0.08))
	item_name.add_theme_font_size_override("font_size", 15)
	item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(item_name)
	var owned := Label.new()
	## The circle never sells out. Extra copies are decoration; one placed
	## circle in the home forest is what runs the buffs.
	var prestige := GameState.get_renown_level()
	var unlocked := DecorCatalog.is_unlocked(item_id, prestige)
	if not unlocked:
		owned.text = "Prestige %d" % DecorCatalog.prestige_required(item_id)
	elif item_id == DecorCatalog.ITEM_CIRCLE:
		owned.text = "Unlimited"
	else:
		owned.text = "Owned %d" % GameState.count_item(item_id)
	owned.add_theme_color_override("font_color", Color(0.35, 0.26, 0.14))
	owned.add_theme_font_size_override("font_size", 13)
	words.add_child(owned)
	row.add_child(words)
	var buy := Button.new()
	buy.text = "%dg" % DecorCatalog.buy_price(item_id)
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(84, 40)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MiniGameTheme.style_wood_button(buy, ProfileMenuTheme.palette())
	buy.add_theme_font_size_override("font_size", 16)
	var price := DecorCatalog.buy_price(item_id)
	buy.modulate = Color.WHITE if GameState.gold >= GameState.buy_price(price) else Color(0.7, 0.7, 0.7)
	if _is_free_stump(item_id):
		buy.text = "Free"
		buy.modulate = Color.WHITE
	if not unlocked:
		buy.disabled = true
		buy.modulate = Color(0.55, 0.55, 0.55)
		row.modulate = Color(0.7, 0.7, 0.7)
	buy.pressed.connect(func() -> void:
		if DragScrollContainer.blocks_click(buy):
			return
		_on_buy(item_id)
	)
	row.add_child(buy)
	_buy_buttons[item_id] = buy
	return row


func _on_buy(item_id: String) -> void:
	if not DecorCatalog.is_unlocked(item_id, GameState.get_renown_level()):
		return
	if _is_free_stump(item_id):
		GameState.add_item(item_id, 1)
		Tutorial.finish(Tutorial.FASHION_BUY)
		SceneManager.go_to_cottage()
		return
	if not GameState.try_buy_decor(item_id):
		PickupPopup.spawn_text(self, "Not enough gold", size * 0.5)
		return
	_refresh_player_labels()
	_refresh_decor()


func _layout_panel() -> void:
	if _panel == null or size.y <= 0.0:
		return
	var top := 108.0
	var bottom := Hotbar.bar_size().y + ForestTopHud.HOTBAR_MARGIN_B + 24.0
	var panel_size := Vector2(minf(340.0, size.x - 24.0), maxf(240.0, size.y - top - bottom))
	_panel.position = Vector2((size.x - panel_size.x) * 0.5, top)
	_panel.size = panel_size


func _hub_process(_delta: float) -> void:
	pass
