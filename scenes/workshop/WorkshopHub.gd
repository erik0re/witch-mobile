class_name WorkshopHub
extends PetJobHubBase
## Workshop screen. Stations share one grid. Each station starts with one table
## when it unlocks; Upgrades buys more. Tapping a table shows its recipe
## squares. Edit Mode, above the hotbar, is where tables are moved and sold.
## Picking a pet makes it a crafter (GameState.start_workshop).
## Tapping a crafter shows the heart-eyes emote.
## Upgrades also buys extra pet slots after renown 10 and 20 open them.
## The Pets list sends a pet home or fills an empty slot.

var _floor_art: ShopFloorArt
var _floor: WorkshopFloor
## One recipe list per station kind (WorkshopStations.all_kinds()).
var _menus: Dictionary = {}
var _assign_kind := ""
var _assign_slot := -1
var _edit_mode := false
var _swap_uid := ""
var _ingredient_list: CraftIngredientList
var _ingredient_kind := ""
var _ingredient_slot := -1
var _ingredient_index := -1
var _guide: GuidePanel
var _guide_dim: ColorRect
var _ingredient_dim: ColorRect
## Table menu to put back when the ingredient list or table guide closes.
var _return_kind := ""
var _return_table := -1


func _background_color() -> Color:
	return ForestTopHud.INTERIOR_BG


func _tutorial_place() -> StringName:
	return HomeButtonCatalog.WORKSHOP


## Setting up a station: its first table, the menu's "+" square, then the
## recipe list's top row.
func _tutorial_targets(step: String) -> Array:
	var kind := str(Tutorial.ASSIGN_KINDS.get(step, ""))
	if kind.is_empty():
		return super(step)
	if _home_menu.is_open() or _upgrades.is_open():
		return []
	var menu: SeedMenu = _menus[kind]
	if menu.is_open():
		var row := menu.first_item_row()
		return [row] if row != null else []
	var chip := _floor.shown_chip(kind)
	if chip != null:
		return [chip]
	var tables := _floor.tables_of(kind)
	return [tables[0]] if not tables.is_empty() else []


func _tutorial_poll(step: String) -> void:
	var kind := str(Tutorial.ASSIGN_KINDS.get(step, ""))
	if kind.is_empty():
		super(step)
		return
	var tables := _floor.tables_of(kind)
	## No table of this kind (no room for the free one), or nothing in its list
	## to choose yet (jars need ingredients from later unlocks): seeing it is enough.
	var menu: SeedMenu = _menus[kind]
	if tables.is_empty() or (menu.is_open() and menu.first_item_row() == null):
		Tutorial.finish(step)
		return
	var slots := tables.size() * (2 if kind == "dry" else 1)
	for slot in slots:
		if not str(GameState.get_craft_board(kind, slot).get("product", "")).is_empty():
			Tutorial.finish(step)
			return
		if not GameState.get_craft_assignment(kind, slot).is_empty():
			Tutorial.finish(step)
			return


func _job_active() -> bool:
	return GameState.is_workshop_active()


func _job_slots_free() -> int:
	return GameState.workshop_slots_free()


func _job_slot_count() -> int:
	return GameState.workshop_slot_limit()


func _job_location() -> String:
	return GameState.PET_LOCATION_WORKSHOP


func _job_pet_uid() -> String:
	return str(GameState.get_workshop_pet().get("uid", ""))


func _job_pet_node() -> CottagePet:
	return _floor.get_pet() if _floor != null else null


func _assign_job_pet(uid: String) -> bool:
	if not _swap_uid.is_empty():
		return GameState.replace_workshop_pet(_swap_uid, uid)
	return GameState.start_workshop(uid)


func _owned_pet_nodes() -> Array[CottagePet]:
	var out: Array[CottagePet] = []
	if _floor == null:
		return out
	for pet in _floor.get_pets():
		if _is_owned_pet(pet):
			out.append(pet)
	return out


func _on_pet_swap_requested(pet: CottagePet) -> void:
	_swap_uid = pet.pet_uid if pet != null else ""
	_pet_card.close()
	open_pet_picker()


func _build_job_ui() -> void:
	_floor_art = ShopFloorArt.new()
	add_child(_floor_art)

	_floor = WorkshopFloor.new()
	_floor.name = "WorkshopFloor"
	_floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_floor)
	_floor.pet_tapped.connect(on_job_pet_tapped)
	_floor.ingredient_requested.connect(_open_ingredient)
	_floor.recipes_requested.connect(_open_table_recipes)
	_floor.guide_recipe_requested.connect(_open_guide_recipe)
	_floor.move_changed.connect(_on_move_changed)
	_floor.items_changed.connect(_refresh_menu)

	_menus = {
		"dry": DryingMenu.new(),
		"tincture": TinctureMenu.new(),
		"candle": CandleMenu.new(),
	}
	for station in WorkshopStations.recipe_stations():
		_menus[station.kind] = RecipeMenu.new(station)
	for kind in _menus:
		var menu: SeedMenu = _menus[kind]
		menu.name = "%sMenu" % str(kind).capitalize()
		add_drop_up(menu, _on_assignment_picked, _on_assignment_cleared)
	_ingredient_list = CraftIngredientList.new()
	_ingredient_list.name = "IngredientList"
	_ingredient_list.visible = false
	_ingredient_list.pixel_scale = ForestTopHud.HOTBAR_SCALE
	_ingredient_list.show_back_button = true
	_ingredient_list.show_filter = false
	_ingredient_list.back_requested.connect(_close_ingredient)
	_ingredient_list.cell_tapped.connect(_on_ingredient_picked)
	add_child(_ingredient_list)
	_ingredient_dim = _make_overlay_dim("IngredientDim", _dismiss_ingredient_to_scene)
	add_child(_ingredient_dim)
	_place_ingredient_list()

	_guide_dim = ColorRect.new()
	_guide_dim.name = "GuideDim"
	_guide_dim.color = HomeMenuOverlay.MENU_DIM
	_guide_dim.visible = false
	_guide_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_guide_dim.z_index = 22
	_guide_dim.gui_input.connect(_on_guide_dim)
	add_child(_guide_dim)
	_guide = GuidePanel.new()
	_guide.name = "TableGuide"
	_guide.visible = false
	_guide.z_index = 23
	_guide.back_requested.connect(_close_guide)
	add_child(_guide)

	add_upgrades(WorkshopUpgradesPanel.new())
	_upgrades.upgraded.connect(_floor.layout_station)
	add_edit_mode_button()
	_edit_button.pressed.connect(_on_edit_mode_pressed)
	add_edit_sell_button()
	edit_sell_confirmed.connect(_on_edit_sell_confirmed)
	add_job_pet_controls()
	GameState.renown_changed.connect(_on_renown_changed)
	GameState.job_slots_changed.connect(_on_renown_changed)

	if _job_active():
		_floor.sync_pets(GameState.get_workshop_pets())
	_layout_job_ui.call_deferred()


func _on_renown_changed() -> void:
	_refresh_job_pets()
	refresh_job_pet_controls()


func _refresh_job_pets() -> void:
	if _floor == null:
		return
	_floor.sync_pets(GameState.get_workshop_pets() if _job_active() else [])


func _cancel_edit_move() -> void:
	if _floor != null and _floor.is_moving():
		_floor.cancel_move()


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_swap_uid = ""
	_floor.sync_pets(GameState.get_workshop_pets())
	refresh_job_pet_controls()


func _on_picker_opened() -> void:
	refresh_job_pet_controls()


func _on_picker_closed() -> void:
	_swap_uid = ""
	refresh_job_pet_controls()


func _open_ingredient(kind: String, slot: int, index: int, slot_type: String) -> void:
	_remember_table_menu()
	_ingredient_kind = kind
	_ingredient_slot = slot
	_ingredient_index = index
	_ingredient_list.slot_type = slot_type
	_ingredient_list.slot_want = _ingredient_want(kind, slot, index)
	_ingredient_list.slot_exclude = _ingredient_exclude(kind, slot, index)
	_ingredient_list.visible = true
	_ingredient_list.refresh()
	_layout_overlays()
	_floor.dismiss_chip()
	_sync_ingredient_dim()


## The item this square names, or "" when any item of its type fits.
func _ingredient_want(kind: String, slot: int, index: int) -> String:
	var board := GameState.get_craft_board(kind, slot)
	var slots := WorkshopRecipes.slots_shown(kind, board, GameState.get_renown_level())
	if index < 0 or index >= slots.size():
		return ""
	return str(slots[index].get("want", ""))


## Hide an ingredient already chosen in another square of the same kind.
func _ingredient_exclude(kind: String, slot: int, index: int) -> Array[String]:
	var out: Array[String] = []
	var board := GameState.get_craft_board(kind, slot)
	var fills: Array = board.get("fills", [])
	var slots := WorkshopRecipes.slots_shown(kind, board, GameState.get_renown_level())
	if index < 0 or index >= slots.size():
		return out
	var slot_type := str(slots[index].get("type", ""))
	for i in slots.size():
		if i == index or str(slots[i].get("type", "")) != slot_type:
			continue
		var filled := str(fills[i]) if i < fills.size() else ""
		if not filled.is_empty() and filled not in out:
			out.append(filled)
	return out


func _on_ingredient_picked(item_id: String) -> void:
	if _ingredient_slot < 0:
		return
	var chosen := "" if item_id == "__clear__" else item_id
	GameState.set_craft_fill(_ingredient_kind, _ingredient_slot, _ingredient_index, chosen)
	_close_ingredient()


func _close_ingredient() -> void:
	var was_open := _ingredient_list != null and _ingredient_list.visible
	_hide_ingredient_list()
	if was_open:
		_restore_table_menu()


## Outside click closes the ingredient list and the table menu under it.
func _dismiss_ingredient_to_scene() -> void:
	_hide_ingredient_list()
	_return_kind = ""
	_return_table = -1
	if _floor != null:
		_floor.dismiss_chip()


func _hide_ingredient_list() -> void:
	if _ingredient_list != null:
		_ingredient_list.visible = false
	_ingredient_slot = -1
	_ingredient_index = -1
	_sync_ingredient_dim()


func _open_table_recipes(kind: String) -> void:
	_remember_table_menu()
	_show_guide()
	_guide.open_table_recipes(kind)


func _open_guide_recipe(recipe_id: String) -> void:
	_remember_table_menu()
	_show_guide()
	_guide.open_recipe(recipe_id)


func _show_guide() -> void:
	_guide_dim.visible = true
	_guide.visible = true
	_layout_overlays()
	_floor.dismiss_chip()


func _close_guide() -> void:
	var was_open := _guide != null and _guide.visible
	_hide_guide()
	if was_open:
		_restore_table_menu()


## Outside click closes the guide and the table menu under it.
func _dismiss_guide_to_scene() -> void:
	_hide_guide()
	_return_kind = ""
	_return_table = -1
	if _floor != null:
		_floor.dismiss_chip()


func _hide_guide() -> void:
	if _guide != null:
		_guide.visible = false
	if _guide_dim != null:
		_guide_dim.visible = false


func _remember_table_menu() -> void:
	if _floor == null:
		return
	_return_kind = _floor.focused_kind()
	_return_table = _floor.focused_table()


func _restore_table_menu() -> void:
	var kind := _return_kind
	var table := _return_table
	_return_kind = ""
	_return_table = -1
	if _floor != null:
		_floor.reopen_focus(kind, table)


func _on_guide_dim(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if not tap:
		return
	_guide_dim.accept_event()
	_dismiss_guide_to_scene()


## Same size, shape, and place as the table menu.
func _make_overlay_dim(dim_name: String, closer: Callable) -> ColorRect:
	var dim := ColorRect.new()
	dim.name = dim_name
	dim.color = HomeMenuOverlay.MENU_DIM
	dim.visible = false
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.z_index = 21
	dim.gui_input.connect(func(event: InputEvent) -> void:
		var tap := false
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tap = true
		elif event is InputEventScreenTouch and event.pressed:
			tap = true
		if tap:
			closer.call()
			dim.accept_event()
	)
	return dim


func _sync_ingredient_dim() -> void:
	if _ingredient_dim == null:
		return
	_ingredient_dim.position = Vector2.ZERO
	_ingredient_dim.size = size
	_ingredient_dim.visible = _ingredient_list != null and _ingredient_list.visible
	if _ingredient_dim.visible:
		move_child(_ingredient_dim, get_child_count() - 1)
		var host := _ingredient_list.get_parent() as Control
		if host != null and host.name == "IngredientMenu":
			move_child(host, get_child_count() - 1)
		else:
			move_child(_ingredient_list, get_child_count() - 1)


func _place_ingredient_list() -> void:
	if _ingredient_list == null:
		return
	var host := _ingredient_list.get_parent() as Control
	var target := host if host != null and host != self else _ingredient_list
	if target.get_parent() != null and target.get_parent().name == "IngredientMenu":
		target = target.get_parent() as Control
	var area := size
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.anchor_right = 0.0
	target.anchor_bottom = 0.0
	target.size = Vector2(width, height)
	target.position = ((area - target.size) * 0.5).round()
	target.z_index = 22


func _layout_overlays() -> void:
	if _ingredient_list != null and _ingredient_list.visible:
		_place_ingredient_list()
	_sync_ingredient_dim()
	if _guide != null and _guide.visible:
		MenuPanelLayout.place(_guide, get_viewport_rect().size)
		_guide_dim.position = Vector2.ZERO
		_guide_dim.size = size


func _open_assignment(kind: String, slot: int) -> void:
	_assign_kind = kind
	_assign_slot = slot
	_close_menus()
	var menu: SeedMenu = _menus.get(kind, _menus["dry"])
	menu.visible = true
	## Height is measured from where the menu sits, so place it before opening.
	_layout_job_ui()
	menu.set_open(true)
	_layout_job_ui()


func _on_assignment_picked(item_id: String) -> void:
	if _assign_slot >= 0:
		GameState.set_craft_assignment(_assign_kind, _assign_slot, item_id)
		_floor.refresh_assignment_chips()
	_close_menus()


func _on_assignment_cleared() -> void:
	if _assign_slot >= 0:
		GameState.set_craft_assignment(_assign_kind, _assign_slot, "")
		_floor.refresh_assignment_chips()
	_close_menus()


func _close_menus() -> void:
	for menu: SeedMenu in _menus.values():
		if menu.is_open():
			menu.set_open(false)


func _refresh_menu() -> void:
	for menu: SeedMenu in _menus.values():
		if menu.is_open():
			menu.refresh()


func _layout_scene() -> void:
	super._layout_scene()
	_layout_job_ui()


func _layout_job_ui() -> void:
	if _floor == null or size.x <= 0.0:
		return
	_floor.play_rect = job_play_rect()
	_floor_art.set_wall_bottom(_floor.play_rect.position.y)
	_floor.layout_station()
	place_upgrade_button()
	refresh_job_pet_controls()
	for menu: SeedMenu in _menus.values():
		place_drop_up(menu)
	_layout_overlays()


func _before_upgrades_open() -> void:
	_close_scene_overlays()
	_set_edit_mode(false)


func _close_scene_overlays() -> void:
	_close_menus()
	_close_ingredient()
	_close_guide()
	if _floor != null:
		_floor.dismiss_chip()


func _on_move_changed(active: bool) -> void:
	if active:
		_close_menus()
		clear_edit_pet()
	_refresh_actions()


func _refresh_actions() -> void:
	set_edit_sell_visible(_edit_mode and _floor != null and _floor.is_moving() and _edit_pet_uid.is_empty())


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
	set_job_edit_mode(on)
	_close_menus()
	if _floor != null:
		_floor.set_edit_mode(on)
	_refresh_actions()


func _on_edit_sell_confirmed() -> void:
	if _floor == null or not _floor.is_moving():
		return
	var kind := _floor.moving_kind()
	var index := _floor.moving_index()
	if GameState.try_sell_workshop_table(kind, index):
		_floor.cancel_move()
		_refresh_actions()
