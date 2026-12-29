class_name HomeMenuOverlay
extends Control
## Dims the screen and shows the centered HomeMenu panel. Tapping the dim
## background closes it. The world keeps running underneath.
##
## Lives on the hotbar's CanvasLayer, before the Hotbar, so the hotbar draws on
## top. While open it raises that layer above the top bar so the dim covers it.
##
## Edit Hotbar resets `hotbar` to default and starts choosing: choosable buttons
## pulse, and tapping one adds it to the hotbar until the hotbar is full.

signal opened
signal closed
## Normal (non-choosing) press of a menu button other than Edit Hotbar.
signal button_pressed(id: StringName)
## A cell was tapped on the list page opened by menu button `list_id`.
signal list_cell_tapped(list_id: StringName, key: String)
## A page's back arrow swapped it for the button grid (the menu stays open).
signal returned_to_menu
## Place was tapped on a decor row in the inventory list.
signal inventory_place_requested(item_id: String)

const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.25)
## Job menus that used a slightly darker tint. Half of the old 0.55.
const MENU_DIM := Color(0.0, 0.0, 0.0, 0.275)
## Popups that used a lighter tint. Half of the old 0.45.
const POPUP_DIM := Color(0.0, 0.0, 0.0, 0.225)
const OPEN_LAYER := 35
const GRID_COLUMNS := 4
## Home-menu buttons are a little smaller than the hotbar so four fit in a row.
## Grid order comes from `HomeButtonCatalog.BUTTONS`.
const MENU_ICON_PX := 52
## Spacing between the menu buttons, in hotbar art pixels (× pixel_scale).
const GRID_H_SPACING_ART_PX := 3
const GRID_V_SPACING_ART_PX := 6
## Pulse: modulate up to this brightness and back, each half taking PULSE_HALF_SEC.
const PULSE_BRIGHT := Color(1.8, 1.8, 1.8, 1.0)
const PULSE_HALF_SEC := 0.7
const TUTORIAL_GREY := Color(0.4, 0.4, 0.4, 1.0)
## Same size the Challenges button settles on, so "Unlocks at" fits.
const LOCK_FONT_PX := 9
## Extra space between lines so each line starts about 11 pixels below the last.
const LOCK_LINE_SPACING := 6
## Hotbar buttons are larger. Keep the three lines about 12 to 13 pixels apart.
const HOTBAR_LOCK_LINE_SPACING := 3
const LOCK_LABEL_W := 44.0
const LOCK_LABEL_H := 33.0
const GRAY_SHADER := preload("res://scripts/ui/home_menu_gray.gdshader")
## Cell lists sit between the top bar and the hotbar.
const LIST_MARGIN_TOP := 112.0
## Gap between a list and the top of the hotbar.
const LIST_GAP_ABOVE_HOTBAR := 16.0

var pixel_scale := 1
var hotbar: Hotbar
## The hotbar's canvas layer while the menu is open.
var open_layer := OPEN_LAYER

var _menu: PanelContainer
var _adventure: AdventurePanel
## Menu button id -> the page (CellList or AdventurePanel) it opens in place of the menu.
var _lists: Dictionary = {}
var _closed_layer := 0
var _back_closes := false
## Pet uid while the Inventory list is open to pick that pet's hat from My Pets
## ("" otherwise). Inventory taps then go to the hat, not list_cell_tapped.
var _dress_up_uid := ""
var _pet_list: PetList
var _choosing := false
var _inventory_place := false
var _buttons: Dictionary = {}
var _pulses: Dictionary = {}
var _tutorial_focus: TextureButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var dim := ColorRect.new()
	dim.name = "Dimmer"
	dim.color = DIM_COLOR
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_gui_input)
	add_child(dim)

	## Same paper textbox outline, size, and place as the Character / Settings pages.
	var menu := PanelContainer.new()
	menu.name = "HomeMenu"
	## Taps on the panel itself must not reach the dimmer.
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(menu)
	MiniGameTheme.style_paper_outline(menu, 8.0)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(center)

	var grid := GridContainer.new()
	grid.name = "ButtonGrid"
	grid.columns = GRID_COLUMNS
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", GRID_H_SPACING_ART_PX * pixel_scale)
	grid.add_theme_constant_override("v_separation", GRID_V_SPACING_ART_PX * pixel_scale)
	center.add_child(grid)
	for entry in HomeButtonCatalog.BUTTONS:
		var id: StringName = entry["id"]
		var button := Hotbar.make_icon_button(id, MENU_ICON_PX)
		button.pressed.connect(_on_menu_button_pressed.bind(id))
		grid.add_child(button)
		_buttons[id] = button
	_menu = menu

	var inventory := InventoryList.new()
	inventory.show_back_button = true
	inventory.paper_menu = true
	inventory.back_requested.connect(_on_list_back)
	_add_list(HomeButtonCatalog.INVENTORY, inventory, "InventoryList")
	var pets := PetList.new()
	pets.show_back_button = true
	pets.paper_menu = true
	pets.back_requested.connect(_on_list_back)
	pets.dress_up_requested.connect(_start_pet_dress_up)
	_add_list(HomeButtonCatalog.MY_PETS, pets, "PetList")
	_pet_list = pets
	_adventure = AdventurePanel.new()
	_adventure.name = "AdventurePanel"
	_adventure.visible = false
	_adventure.back_requested.connect(_on_list_back)
	add_child(_adventure)
	_lists[HomeButtonCatalog.ADVENTURE] = _adventure
	var challenges := ChallengesPanel.new()
	challenges.name = "ChallengesPanel"
	challenges.visible = false
	challenges.back_requested.connect(_on_list_back)
	add_child(challenges)
	_lists[HomeButtonCatalog.CHALLENGES] = challenges
	var guide := GuidePanel.new()
	guide.name = "GuidePanel"
	guide.visible = false
	guide.back_requested.connect(_on_list_back)
	add_child(guide)
	_lists[HomeButtonCatalog.GUIDE] = guide
	var boons := BoonsPanel.new()
	boons.name = "BoonsPanel"
	boons.visible = false
	boons.back_requested.connect(_on_list_back)
	add_child(boons)
	_lists[HomeButtonCatalog.BOONS] = boons
	_place_panels()
	get_viewport().size_changed.connect(_place_panels)
	GameState.renown_changed.connect(_refresh_locks)


func _place_panels() -> void:
	var vp := get_viewport().get_visible_rect().size
	MenuPanelLayout.place(_menu, vp)
	MenuPanelLayout.place(_adventure, vp)
	var challenges := _lists.get(HomeButtonCatalog.CHALLENGES) as Control
	if challenges != null:
		MenuPanelLayout.place(challenges, vp)
	var guide := _lists.get(HomeButtonCatalog.GUIDE) as Control
	if guide != null:
		MenuPanelLayout.place(guide, vp)
	var boons := _lists.get(HomeButtonCatalog.BOONS) as Control
	if boons != null:
		MenuPanelLayout.place(boons, vp)
	_place_paper_menu(HomeButtonCatalog.INVENTORY, "InventoryMenu", vp)
	_place_paper_menu(HomeButtonCatalog.MY_PETS, "PetsMenu", vp)


## Same size, shape, and place as the shop table item list.
func _place_inventory_menu(area: Vector2) -> void:
	_place_paper_menu(HomeButtonCatalog.INVENTORY, "InventoryMenu", area)


func _place_paper_menu(id: StringName, menu_name: String, area: Vector2) -> void:
	var list := _lists.get(id) as Control
	if list == null:
		return
	var host := list.get_parent() as Control
	var menu := host.get_parent() as Control if host != null else null
	if menu == null or menu.name != menu_name:
		return
	var width := minf(340.0, area.x - 24.0)
	var height := minf(520.0, area.y - 24.0)
	menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu.anchor_right = 0.0
	menu.anchor_bottom = 0.0
	menu.size = Vector2(width, height)
	menu.position = ((area - menu.size) * 0.5).round()


func _add_list(id: StringName, list: CellList, list_name: String) -> void:
	list.name = list_name
	list.pixel_scale = pixel_scale
	var list_half_w := list.cell_size().x * 0.5
	list.anchor_left = 0.5
	list.anchor_right = 0.5
	list.anchor_top = 0.0
	list.anchor_bottom = 1.0
	list.offset_left = -list_half_w
	list.offset_right = list_half_w
	list.offset_top = LIST_MARGIN_TOP
	list.offset_bottom = -(MenuPanelLayout.hotbar_reserve() + LIST_GAP_ABOVE_HOTBAR)
	list.visible = false
	list.cell_tapped.connect(func(key: String) -> void:
		if id == HomeButtonCatalog.INVENTORY and not _dress_up_uid.is_empty():
			_finish_pet_dress_up(key)
		else:
			list_cell_tapped.emit(id, key)
	)
	add_child(list)
	_lists[id] = list


## A screen's own list page (the shop's item picker), laid out like Inventory.
## Open it with open_list(id, true); taps arrive through list_cell_tapped.
func add_page_list(id: StringName, list: CellList, list_name: String) -> void:
	list.show_back_button = true
	list.back_requested.connect(_on_list_back)
	_add_list(id, list, list_name)


func is_open() -> bool:
	return visible


func has_list(id: StringName) -> bool:
	return _lists.has(id)


func is_showing_list(id: StringName) -> bool:
	var list := _lists.get(id) as Control
	return is_open() and list != null and list.visible


## Swaps the menu panel for the list page `id` opens; the dim stays.
## `back_closes`: the list was opened for another screen's task (dressing up a
## pet, decorating), so its back button closes the overlay to return there
## instead of going to the home menu.
func enable_inventory_place() -> void:
	_inventory_place = true
	_apply_inventory_place()


func _apply_inventory_place() -> void:
	var list := _lists.get(HomeButtonCatalog.INVENTORY) as InventoryList
	if list == null:
		return
	var show_place := _inventory_place and _dress_up_uid.is_empty()
	list.place_enabled = show_place
	if show_place and not list.place_requested.is_connected(_on_inventory_place):
		list.place_requested.connect(_on_inventory_place)


func _on_inventory_place(item_id: String) -> void:
	inventory_place_requested.emit(item_id)


func open_list(id: StringName, back_closes: bool = false) -> void:
	if RenownUnlocks.place_level(id) > GameState.get_renown_level():
		return
	var list := _lists.get(id) as Control
	if list == null:
		return
	_back_closes = back_closes
	_dress_up_uid = ""
	_hide_pages()
	list.call("refresh")
	list.visible = true
	_show()


func _hide_pages() -> void:
	_menu.visible = false
	for other in _lists.values():
		(other as Control).visible = false


func start_choosing() -> void:
	if hotbar == null:
		return
	hotbar.reset_to_default()
	_choosing = true
	for id in _buttons:
		if HomeButtonCatalog.is_hotbar_choosable(id):
			_start_pulse(id)


func stop_choosing() -> void:
	_choosing = false
	for id in _pulses.keys():
		_stop_pulse(id)


func is_choosing() -> bool:
	return _choosing


func is_showing_menu() -> bool:
	return is_open() and _menu.visible


func get_menu_button(id: StringName) -> TextureButton:
	return _buttons.get(id) as TextureButton


func is_menu_button(item: CanvasItem) -> bool:
	return item is TextureButton and _buttons.values().has(item)


func get_list(id: StringName) -> Control:
	return _lists.get(id) as Control


## Empty shows every owned pet. A job location shows only the pets working there.
func set_pet_location_filter(location: String) -> void:
	if _pet_list != null:
		_pet_list.location_filter = location
		if location.is_empty():
			_pet_list.job_slot_count = 0


## Work-scene Pets list: one cell per unlocked job slot at the filtered location.
func set_pet_job_slots(count: int) -> void:
	if _pet_list != null:
		_pet_list.job_slot_count = count


## Back arrow of the list page that's showing, or null.
func get_page_back_button() -> Control:
	if not is_open():
		return null
	for page_v in _lists.values():
		var page := page_v as Control
		if not page.visible:
			continue
		## Inventory-style lists move their header (back arrow included) into a host.
		var root := page.get_parent() if page.get_parent() != self else page
		return root.find_child("BackButton", true, false) as Control
	return null


## Tutorial: every menu button but `focus` is greyed out and can't be pressed.
## Null puts them all back.
func set_tutorial_focus(focus: TextureButton) -> void:
	if focus == _tutorial_focus:
		return
	_tutorial_focus = focus
	for button_v in _buttons.values():
		var button := button_v as TextureButton
		var greyed := focus != null and button != focus
		button.disabled = greyed
		if button != focus and not _pulses.has(_buttons.find_key(button)):
			button.modulate = TUTORIAL_GREY if greyed else Color.WHITE


func _on_menu_button_pressed(id: StringName) -> void:
	if id == HomeButtonCatalog.EDIT_HOTBAR:
		start_choosing()
		return
	if not _choosing:
		if RenownUnlocks.place_level(id) > GameState.get_renown_level():
			return
		if has_list(id):
			open_list(id)
		else:
			button_pressed.emit(id)
		return
	if not _pulses.has(id):
		return
	if hotbar.add_button(id) == null:
		return
	_refresh_locks()
	_stop_pulse(id)
	if hotbar.is_full():
		stop_choosing()


func _start_pulse(id: StringName) -> void:
	_stop_pulse(id)
	var button := _buttons[id] as TextureButton
	var tween := button.create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(button, "modulate", PULSE_BRIGHT, PULSE_HALF_SEC)
	tween.tween_property(button, "modulate", Color.WHITE, PULSE_HALF_SEC)
	_pulses[id] = tween


func _stop_pulse(id: StringName) -> void:
	var tween := _pulses.get(id) as Tween
	if tween != null:
		tween.kill()
	_pulses.erase(id)
	var button := _buttons.get(id) as TextureButton
	if button != null:
		button.modulate = Color.WHITE


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	_dress_up_uid = ""
	_hide_pages()
	_menu.visible = true
	_refresh_locks()
	_show()


## Locked home-menu and hotbar icons go black and white and say when they unlock.
func _refresh_locks() -> void:
	var level := GameState.get_renown_level()
	for id in _buttons:
		var button := _buttons[id] as TextureButton
		if button == null:
			continue
		var need := RenownUnlocks.place_level(id)
		apply_button_lock(button, id, need > level, need, MENU_ICON_PX)
	if hotbar == null:
		return
	for id in [HomeButtonCatalog.FARM, HomeButtonCatalog.WORKSHOP, HomeButtonCatalog.APIARY, HomeButtonCatalog.FASHION, HomeButtonCatalog.MINING, HomeButtonCatalog.BOONS]:
		var bar_button := hotbar.get_button(id)
		if bar_button == null:
			continue
		var need := RenownUnlocks.place_level(id)
		apply_button_lock(bar_button, id, need > level, need, Hotbar.ICON_PX)


## Shared by the home menu and the hotbar. `icon_px` scales the locked text.
static func apply_button_lock(button: TextureButton, id: StringName, locked: bool, need: int, icon_px: int) -> void:
	if button == null:
		return
	button.self_modulate = Color.WHITE
	var label := button.get_node_or_null("Label") as Label
	if locked:
		var gray := ShaderMaterial.new()
		gray.shader = GRAY_SHADER
		button.material = gray
		for child in button.get_children():
			var item := child as CanvasItem
			if item == null or child == label:
				continue
			item.use_parent_material = true
		if label != null:
			_place_lock_label(button, label, need, icon_px)
		button.set_meta("lock_styled", true)
	elif button.has_meta("lock_styled") or icon_px == MENU_ICON_PX:
		button.material = null
		for child in button.get_children():
			var item := child as CanvasItem
			if item != null:
				item.use_parent_material = false
		if label != null:
			_place_name_label(button, label, id, icon_px)
		if button.has_meta("lock_styled"):
			button.remove_meta("lock_styled")


static func _place_lock_label(_button: TextureButton, label: Label, need: int, icon_px: int) -> void:
	var scale := float(icon_px) / float(MENU_ICON_PX)
	label.text = "Unlocks at\nrenown\n%d" % need
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	label.add_theme_font_size_override("font_size", maxi(LOCK_FONT_PX, int(round(float(LOCK_FONT_PX) * scale))))
	var line_spacing := LOCK_LINE_SPACING if icon_px == MENU_ICON_PX else HOTBAR_LOCK_LINE_SPACING
	label.add_theme_constant_override("line_spacing", line_spacing)
	label.size = Vector2(roundf(LOCK_LABEL_W * scale), roundf(LOCK_LABEL_H * scale))
	label.position = ((Vector2(icon_px, icon_px) - label.size) * 0.5).round()


static func _place_name_label(button: TextureButton, label: Label, id: StringName, icon_px: int) -> void:
	var base := button.get_node_or_null("Base") as Control
	if base == null:
		return
	label.text = Hotbar.label_for(id)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_constant_override("line_spacing", 3)
	label.position = base.position + Vector2(Hotbar.LABEL_INSET_PX, Hotbar.LABEL_INSET_PX)
	label.size = base.size - Vector2(Hotbar.LABEL_INSET_PX, Hotbar.LABEL_INSET_PX) * 2.0
	var start_px := maxi(
		Hotbar.LABEL_MIN_FONT_PX,
		int(round(float(icon_px) * float(Hotbar.LABEL_FONT_PX) / float(Hotbar.ICON_PX)))
	)
	label.add_theme_font_size_override("font_size", Hotbar._fit_label_font(label, start_px))


func _back_to_menu() -> void:
	open()
	returned_to_menu.emit()


## My Pets' Dress up: the Inventory list picks pet `uid`'s hat, then (or on back)
## returns to My Pets with that pet unfolded.
func _start_pet_dress_up(uid: String) -> void:
	var keep_back := _back_closes
	open_list(HomeButtonCatalog.INVENTORY, keep_back)
	_dress_up_uid = uid
	_apply_inventory_place()


## Items that can't be worn are ignored (the list stays open).
func _finish_pet_dress_up(item_id: String) -> void:
	if GameState.try_equip_pet_hat(_dress_up_uid, item_id):
		_return_to_pet_list()


func _return_to_pet_list() -> void:
	var uid := _dress_up_uid
	_dress_up_uid = ""
	_apply_inventory_place()
	var keep_back := _back_closes
	open_list(HomeButtonCatalog.MY_PETS, keep_back)
	_pet_list.expand(uid)


func _on_list_back() -> void:
	if not _dress_up_uid.is_empty():
		_return_to_pet_list()
		return
	if _back_closes:
		close()
	else:
		_back_to_menu()


func _show() -> void:
	if is_open():
		return
	var canvas := get_parent() as CanvasLayer
	if canvas != null:
		_closed_layer = canvas.layer
		canvas.layer = open_layer
	visible = true
	opened.emit()


func close() -> void:
	if not is_open():
		return
	_dress_up_uid = ""
	visible = false
	var canvas := get_parent() as CanvasLayer
	if canvas != null:
		canvas.layer = _closed_layer
	closed.emit()


func _on_dim_gui_input(event: InputEvent) -> void:
	var tapped := (
		(event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
		or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	)
	if tapped:
		accept_event()
		close()
