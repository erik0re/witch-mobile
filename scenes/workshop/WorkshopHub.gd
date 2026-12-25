class_name WorkshopHub
extends PetJobHubBase
## Workshop screen. Stations share one grid. Each station starts with one table
## when it unlocks; Upgrades buys more. Tapping a table shows its recipe
## squares. Edit Mode, above the hotbar, is where tables are moved and sold.
## Picking a pet makes it a crafter (GameState.start_workshop).
## Tapping a crafter opens its card; Swap reopens the pet list for that pet.
## Upgrades also opens extra pet slots at renown 10 and 20.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")

var _floor_art: TextureRect
var _floor: WorkshopFloor
## One recipe list per station kind (WorkshopStations.all_kinds()).
var _menus: Dictionary = {}
var _assign_kind := ""
var _assign_slot := -1
var _edit_mode := false
var _add_button: Button
var _swap_uid := ""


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
		if not GameState.get_craft_assignment(kind, slot).is_empty():
			Tutorial.finish(step)
			return


func _job_active() -> bool:
	return GameState.is_workshop_active()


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
	_floor_art = make_floor_art(FLOOR_TEX)
	add_child(_floor_art)

	_floor = WorkshopFloor.new()
	_floor.name = "WorkshopFloor"
	_floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_floor)
	_floor.pet_tapped.connect(show_pet_card)
	_floor.assignment_requested.connect(_open_assignment)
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
	add_upgrades(WorkshopUpgradesPanel.new())
	_upgrades.upgraded.connect(_floor.layout_station)
	add_edit_mode_button()
	_edit_button.pressed.connect(_on_edit_mode_pressed)
	add_edit_sell_button()
	edit_sell_confirmed.connect(_on_edit_sell_confirmed)
	_add_button = make_wood_button("Add a pet", 18)
	_add_button.name = "AddPetButton"
	_add_button.custom_minimum_size = Vector2(140.0, 40.0)
	_add_button.pressed.connect(_on_add_pet_pressed)
	_add_button.visible = false
	add_child(_add_button)
	GameState.renown_changed.connect(_on_renown_changed)

	if _job_active():
		_floor.sync_pets(GameState.get_workshop_pets())
	_layout_job_ui.call_deferred()


func _on_renown_changed() -> void:
	if _floor != null and _job_active():
		_floor.sync_pets(GameState.get_workshop_pets())
	_refresh_add_button()


func _on_add_pet_pressed() -> void:
	_swap_uid = ""
	open_pet_picker()


func _refresh_add_button() -> void:
	if _add_button == null:
		return
	_add_button.visible = _job_active() and GameState.workshop_slots_free() > 0 and not _picking
	if _add_button.visible:
		_add_button.position = Vector2(
			(size.x - _add_button.size.x) * 0.5,
			job_button_row_y() - _add_button.size.y - 8.0
		)


func _on_job_pet_assigned(_uid: String, _previous_uid: String) -> void:
	_swap_uid = ""
	_floor.sync_pets(GameState.get_workshop_pets())
	_refresh_add_button()


func _on_picker_opened() -> void:
	_refresh_add_button()


func _on_picker_closed() -> void:
	_swap_uid = ""
	_refresh_add_button()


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
	_floor.layout_station()
	place_upgrade_button()
	_refresh_add_button()
	for menu: SeedMenu in _menus.values():
		place_drop_up(menu)


func _before_upgrades_open() -> void:
	_close_menus()
	_floor.dismiss_chip()
	_set_edit_mode(false)


func _on_move_changed(active: bool) -> void:
	if active:
		_close_menus()
	_refresh_actions()


func _refresh_actions() -> void:
	set_edit_sell_visible(_edit_mode and _floor != null and _floor.is_moving())


func _on_edit_mode_pressed() -> void:
	_set_edit_mode(_edit_button.button_pressed)


func _set_edit_mode(on: bool) -> void:
	_edit_mode = on
	set_edit_mode_button(on)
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
