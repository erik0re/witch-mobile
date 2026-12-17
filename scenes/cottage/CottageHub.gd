extends ForestHubBase
## Hub chrome for Forest Home (the cottage clearing). Map-specific systems live
## on ForestHome itself; this hub names the map and wires taps and the
## Inventory list to pet cards and outdoor stumps (place, move, decorate).
## The pencil button above the hotbar turns decorate mode on and off: while
## it's on, the player stands still, tapping a piece (or the house) offers
## to move it, and a small inventory button above the pencil opens the
## Inventory showing only décor.

const DECORATE_BUTTON_SIZE := 64.0
const DECORATE_ICON_SIZE := 44.0
const DECORATE_MARGIN := 10.0
const DECORATE_LABEL_FONT_SIZE := 22
const DECORATE_ON_TINT := Color(0.72, 1.0, 0.72)
const DECOR_BAG_BUTTON_SIZE := 48.0
const DECOR_BAG_GAP := 8.0

var _decorate_layer: CanvasLayer
var _decorate_button: Button
var _decorate_label: Label
var _decor_bag_button: TextureButton


func _map_node_name() -> String:
	return "ForestHome"


func _configure_joystick() -> void:
	if _joystick != null and _joystick.has_method("set_press_filter"):
		_joystick.call("set_press_filter", Callable(self, "try_tap_at_screen"))


func _hub_ready() -> void:
	var decor := _decor_manager()
	if decor == null:
		return
	decor.inventory_should_open.connect(_on_decor_inventory_open)
	decor.gold_or_bag_changed.connect(_refresh_player_labels)
	decor.placement_started.connect(_on_decor_placement_started)
	decor.placement_finished.connect(_on_decor_placement_finished)
	decor.decorate_mode_changed.connect(_on_decorate_mode_changed)
	_build_decorate_ui()
	if _home_menu != null:
		_home_menu.opened.connect(_sync_decorate_button)
		_home_menu.closed.connect(_on_home_menu_closed)
		_home_menu.enable_inventory_place()
		_home_menu.inventory_place_requested.connect(_on_inventory_place)
		## Back from buying the tutorial stump: straight to the menu to place it.
		if Tutorial.is_at(Tutorial.STUMP):
			_home_menu.open()


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.GO_HOME


## Placing the stump: Inventory, its row, Place, then Finish on the ground.
func _tutorial_targets(step: String) -> Array:
	if step != Tutorial.STUMP:
		return []
	var decor := _decor_manager()
	if decor == null:
		return []
	var editing := decor.get_edit_stump()
	if editing != null:
		var finish := decor.get_action_button("finish")
		## The stump tints itself while it's being placed, so it only gets the arrow.
		return [finish] if finish != null else [{"arrow": editing}]
	if _home_menu.is_showing_list(HomeButtonCatalog.INVENTORY):
		var cell := _inventory_list().cell_for(DecorCatalog.ITEM_STUMP)
		if cell == null:
			return []
		var place := cell.get_node_or_null("Place") as Control
		return [place if place != null else cell]
	return _tutorial.menu_route(HomeButtonCatalog.INVENTORY)


func _tutorial_poll(step: String) -> void:
	var list := _inventory_list()
	var pin := DecorCatalog.ITEM_STUMP if step == Tutorial.STUMP else ""
	if list != null and list.pinned_item != pin:
		list.pinned_item = pin
		list.pinned_place = false
		list.refresh()
	if step != Tutorial.STUMP:
		return
	var decor := _decor_manager()
	if decor == null or decor.is_busy():
		return
	for stump in decor.get_stumps():
		var piece := stump as ForestDecorStump
		if piece.item_id == DecorCatalog.ITEM_STUMP and not piece.is_edit_mode():
			Tutorial.finish(step)
			return


func _inventory_list() -> InventoryList:
	if _home_menu == null:
		return null
	return _home_menu.get_list(HomeButtonCatalog.INVENTORY) as InventoryList


func _is_input_blocked() -> bool:
	var decor := _decor_manager()
	return decor != null and decor.is_busy()


func _decor_manager() -> ForestDecorManager:
	if _play_map != null and _play_map.has_method("get_decor_manager"):
		return _play_map.get_decor_manager() as ForestDecorManager
	return null


## Joystick press filter: a stump's action menu, then a pet's card.
func try_tap_at_screen(screen_pos: Vector2) -> bool:
	if _home_menu != null and _home_menu.is_open():
		return false
	if _profile_menu != null and _profile_menu.is_open():
		return false
	var decor := _decor_manager()
	if decor != null and decor.try_tap_at_screen(screen_pos):
		return true
	return try_show_pet_card_at(screen_pos)


## Tapping a stump in the Inventory list starts placing it; while decorating a
## stump, tapping a decoration puts it on.
func _on_inventory_item_tapped(item_id: String) -> void:
	var decor := _decor_manager()
	if decor == null:
		return
	if decor.is_decorating():
		if decor.try_apply_decoration(item_id):
			_home_menu.close()
		return
	## Tutorial: the row shows its Place button, which is the next thing to tap.
	var list := _inventory_list()
	if Tutorial.is_at(Tutorial.STUMP) and list != null and item_id == list.pinned_item:
		list.pinned_place = true
		list.refresh()
		return
	if DecorCatalog.is_outdoor_placeable(item_id):
		_home_menu.close()
		decor.begin_place_from_inventory(item_id)


func _on_inventory_place(item_id: String) -> void:
	var decor := _decor_manager()
	if decor == null or _home_menu == null:
		return
	if not DecorCatalog.is_outdoor_placeable(item_id):
		return
	_home_menu.close()
	decor.begin_place_from_inventory(item_id)


func _on_decor_inventory_open(_filter_tag: String) -> void:
	if _home_menu != null:
		_home_menu.open_list(HomeButtonCatalog.INVENTORY, true)


func _on_home_menu_closed() -> void:
	var decor := _decor_manager()
	if decor != null:
		decor.cancel_decorate()
	var list := _inventory_list()
	if list != null:
		list.lock_filter("")
	_sync_decorate_button()


## The pencil hides behind open menus and while a piece is being moved.
func _sync_decorate_button() -> void:
	if _decorate_layer != null:
		_decorate_layer.visible = not _busy and not (_home_menu != null and _home_menu.is_open())


func _on_decor_placement_started() -> void:
	_busy = true
	_set_player_locked(true)
	_sync_joystick_input()


func _on_decor_placement_finished() -> void:
	_busy = false
	_set_player_locked(false)
	_refresh_player_labels()
	_sync_joystick_input()


## While a piece is being placed or moved the hotbar and pencil hide; the
## player also stands still for the whole of decorate mode.
func _set_player_locked(locked: bool) -> void:
	var decor := _decor_manager()
	var decorating := decor != null and decor.is_decorate_mode()
	if _player != null and _player.has_method("set_movement_enabled"):
		_player.set_movement_enabled(not locked and not decorating)
	if _bottom_bar != null:
		_bottom_bar.visible = not locked
	_sync_decorate_button()


func _layout_scene() -> void:
	super()
	_place_decorate_ui()


func _build_decorate_ui() -> void:
	_decorate_layer = CanvasLayer.new()
	_decorate_layer.name = "DecorateLayer"
	_decorate_layer.layer = ForestTopHud.HOTBAR_LAYER
	add_child(_decorate_layer)
	_decorate_button = Button.new()
	_decorate_button.name = "DecorateButton"
	_decorate_button.focus_mode = Control.FOCUS_NONE
	MiniGameTheme.style_paper_button(_decorate_button, ProfileMenuTheme.palette())
	_decorate_button.custom_minimum_size = Vector2(DECORATE_BUTTON_SIZE, DECORATE_BUTTON_SIZE)
	_decorate_button.size = _decorate_button.custom_minimum_size
	_decorate_button.pressed.connect(_on_decorate_pressed)
	var icon := TextureRect.new()
	icon.name = "Pencil"
	icon.texture = PencilIcon.texture()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(DECORATE_ICON_SIZE, DECORATE_ICON_SIZE)
	icon.position = (_decorate_button.size - icon.size) * 0.5
	_decorate_button.add_child(icon)
	_decorate_layer.add_child(_decorate_button)
	_decorate_label = Label.new()
	_decorate_label.name = "DecorateModeLabel"
	_decorate_label.text = "Decorate mode"
	_decorate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ForestTopHud.style_cream_label(_decorate_label)
	_decorate_label.add_theme_font_size_override("font_size", DECORATE_LABEL_FONT_SIZE)
	_decorate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_decorate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_decorate_label.visible = false
	_decorate_layer.add_child(_decorate_label)
	_decor_bag_button = TextureButton.new()
	_decor_bag_button.name = "DecorBagButton"
	_decor_bag_button.focus_mode = Control.FOCUS_NONE
	_decor_bag_button.texture_normal = HomeButtonCatalog.texture_for(HomeButtonCatalog.INVENTORY)
	_decor_bag_button.self_modulate = HomeButtonCatalog.modulate_for(HomeButtonCatalog.INVENTORY)
	_decor_bag_button.ignore_texture_size = true
	_decor_bag_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_decor_bag_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_decor_bag_button.size = Vector2(DECOR_BAG_BUTTON_SIZE, DECOR_BAG_BUTTON_SIZE)
	_decor_bag_button.visible = false
	_decor_bag_button.pressed.connect(_open_decor_bag)
	_decorate_layer.add_child(_decor_bag_button)
	_place_decorate_ui()


## Pencil at the right just above the hotbar, the décor bag button centred
## above it, and the label centred on the pencil's row.
func _place_decorate_ui() -> void:
	if _decorate_button == null:
		return
	var top := size.y - MenuPanelLayout.hotbar_reserve() - DECORATE_BUTTON_SIZE - DECORATE_MARGIN
	_decorate_button.position = Vector2(size.x - DECORATE_BUTTON_SIZE - DECORATE_MARGIN, top)
	_decorate_label.position = Vector2(0.0, top)
	_decorate_label.size = Vector2(size.x, DECORATE_BUTTON_SIZE)
	_decor_bag_button.position = Vector2(
		_decorate_button.position.x + (DECORATE_BUTTON_SIZE - DECOR_BAG_BUTTON_SIZE) * 0.5,
		top - DECOR_BAG_GAP - DECOR_BAG_BUTTON_SIZE,
	)


## The Inventory with only décor rows, each with its Place button.
func _open_decor_bag() -> void:
	var list := _inventory_list()
	if list == null:
		return
	list.lock_filter("decor")
	_home_menu.open_list(HomeButtonCatalog.INVENTORY, true)


func _on_decorate_pressed() -> void:
	var decor := _decor_manager()
	if decor != null and not decor.is_busy():
		decor.set_decorate_mode(not decor.is_decorate_mode())


func _on_decorate_mode_changed(on: bool) -> void:
	_decorate_label.visible = on
	_decor_bag_button.visible = on
	_decorate_button.modulate = DECORATE_ON_TINT if on else Color.WHITE
	_set_player_locked(_busy)
