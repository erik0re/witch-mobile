class_name ItemShopFloor
extends Control
## Item shop play area: a grid of tables centered in `play_rect` (bought slots
## only), the shopkeeper pet's stocking loop, and the "Remove item" popup.
## Table contents live in GameState.shop_tables; visuals are rebuilt from it, so
## sales rolled in GameState show up here on the next refresh.
##
## Idle pet: if a table is empty, an item is chosen for it, and the bag has
## one, walk there and set that item out. The choice stays after it sells.

signal pet_tapped(pet: ScriptedPet)
## Bag contents changed (an item was stocked or taken back).
signal items_changed
## The square beside the focused table was tapped (open the item list).
signal assignment_requested(table_index: int)
## A different table was tapped, or the square was dismissed.
signal focus_changed(table_index: int)

enum Phase { IDLE, WALKING, WORKING }

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

const TABLE_GAP_ART_PX := 2
const MIN_TABLE_SCALE := 2.0
const MAX_TABLE_SCALE := 4.0
## Item icon size as a fraction of the table.
const ITEM_FILL := 0.6
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
const STOCK_SECONDS := 0.6
const THINK_SECONDS := 0.4
const VISUAL_REFRESH_SECONDS := 0.25
const REMOVE_FONT_SIZE := 14
const REMOVE_BUTTON_SIZE := Vector2(120.0, 36.0)
const CHIP_SIZE := Vector2(96, 112)
const CHIP_INK := Color8(51, 47, 6)
const CHIP_PAPER := Color8(214, 196, 140)

var play_rect := Rect2()

var _tables: Array[TextureRect] = []
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task_table := -1
var _task_item := ""
var _timer := 0.0
var _think_left := 0.0
var _refresh_left := 0.0
var _remove_pad: Control
var _remove_button: Button
var _remove_table := -1
## Table whose item square is showing, or -1.
var _focus := -1
var _chip: Panel
var _chip_plus: Label
var _chip_icon: TextureRect
var _chip_name: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in ItemShopCatalog.TABLE_COUNT:
		_tables.append(_make_table(i))
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	_build_remove_popup()
	_build_chip()
	GameState.shop_item_sold.connect(_on_item_sold)
	GameState.shop_tables_changed.connect(layout_tables)
	resized.connect(layout_tables)
	layout_tables()
	_refresh_tables()


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_SHOP, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_SHOP, false)


func get_pet() -> ScriptedPet:
	return _pet


func set_pet(entry: Dictionary) -> void:
	var pos := _pet.position if _pet != null else idle_spot()
	if _pet != null:
		_pet.queue_free()
	_pet = ScriptedPet.new()
	_pet.name = "Pet"
	_pet_layer.add_child(_pet)
	_pet.scale = Vector2(PET_SCALE, PET_SCALE)
	_pet.setup(
		str(entry.get("type", "")),
		pos,
		str(entry.get("name", "")),
		str(entry.get("uid", ""))
	)
	_pet.set_hat(str(entry.get("hat", "")))
	if _phase == Phase.WORKING:
		_pet.stand()


func table_rect(index: int) -> Rect2:
	return _tables[index].get_rect()


func idle_spot() -> Vector2:
	return _area().get_center()


## --- Layout + visuals ------------------------------------------------------------


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _table_scale() -> float:
	var art := TABLE_TEX.get_size()
	var cols := ItemShopCatalog.GRID_COLUMNS
	var rows := ItemShopCatalog.GRID_ROWS
	var grid := Vector2(
		cols * art.x + (cols - 1) * TABLE_GAP_ART_PX,
		rows * art.y + (rows - 1) * TABLE_GAP_ART_PX
	)
	var area := _area().size
	if grid.x <= 0.0 or grid.y <= 0.0 or area.x <= 0.0 or area.y <= 0.0:
		return MIN_TABLE_SCALE
	return clampf(floorf(minf(area.x / grid.x, area.y / grid.y)), MIN_TABLE_SCALE, MAX_TABLE_SCALE)


func layout_tables() -> void:
	var area := _area()
	var s := _table_scale()
	var table_size := TABLE_TEX.get_size() * s
	var step := table_size + Vector2(TABLE_GAP_ART_PX, TABLE_GAP_ART_PX) * s
	var cols := ItemShopCatalog.GRID_COLUMNS
	var rows := ItemShopCatalog.GRID_ROWS
	var grid_size := Vector2(
		cols * table_size.x + (cols - 1) * TABLE_GAP_ART_PX * s,
		rows * table_size.y + (rows - 1) * TABLE_GAP_ART_PX * s
	)
	var origin := (area.position + (area.size - grid_size) * 0.5).round()
	var owned := GameState.get_shop_table_count()
	if _task_table >= owned:
		_finish_task()
	if _focus >= owned:
		_hide_chip()
	for i in _tables.size():
		var table := _tables[i]
		var column := floori(float(i) / rows)
		var row := i % rows
		table.visible = i < owned
		table.size = table_size
		table.position = origin + Vector2(column * step.x, row * step.y)
		var item := table.get_node("Item") as TextureRect
		item.size = (table_size * ITEM_FILL).round()
		item.position = ((table_size - item.size) * 0.5).round()
	_place_chip()
	if _remove_table >= 0:
		_place_remove_button(_remove_table)


func _make_table(index: int) -> TextureRect:
	var table := TextureRect.new()
	table.name = "Table_%d" % index
	table.texture = TABLE_TEX
	table.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_SCALE
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table)
	var item := TextureRect.new()
	item.name = "Item"
	item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(item)
	return table


func _refresh_tables() -> void:
	for i in _tables.size():
		var item_id := str(GameState.get_shop_table(i).get("item_id", ""))
		var item := _tables[i].get_node("Item") as TextureRect
		var tex := ItemCatalog.get_icon(item_id) if not item_id.is_empty() else null
		if item.texture != tex:
			item.texture = tex
		item.visible = tex != null
	if _remove_table >= 0 and GameState.get_shop_table(_remove_table).is_empty():
		_close_remove_popup()


func _on_item_sold(table_index: int, _item_id: String, price: int) -> void:
	_refresh_tables()
	if table_index >= 0 and table_index < _tables.size():
		PickupPopup.spawn_text(self, "Sold! +%dg" % price, table_rect(table_index).get_center())


## --- Pet stocking loop ------------------------------------------------------------


func _process(delta: float) -> void:
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = VISUAL_REFRESH_SECONDS
		_refresh_tables()
	if _pet == null:
		return
	match _phase:
		Phase.IDLE:
			_think_left -= delta
			if _think_left <= 0.0:
				_think_left = THINK_SECONDS
				if _pick_task():
					return
			if _pet.walk_toward(idle_spot(), _walk_speed(), delta):
				_pet.stand()
		Phase.WALKING:
			if _pet.walk_toward(_stand_point(_task_table), _walk_speed(), delta):
				_pet.face(1.0)
				_pet.stand()
				_begin_work()
		Phase.WORKING:
			_timer -= delta
			if _timer <= 0.0:
				_stock_table()


## The pet's shop level speeds up its walk (PetLevels).
func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid)


func _pick_task() -> bool:
	var table := _nearest_stockable_table()
	if table < 0:
		return false
	_task_item = GameState.get_shop_assignment(table)
	_task_table = table
	_phase = Phase.WALKING
	return true


## Nearest empty table whose chosen item is in the bag.
func _nearest_stockable_table() -> int:
	var best := -1
	var best_dist := INF
	for i in GameState.get_shop_table_count():
		if not _can_stock(i):
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _can_stock(index: int) -> bool:
	if not GameState.get_shop_table(index).is_empty():
		return false
	var item_id := GameState.get_shop_assignment(index)
	if item_id.is_empty() or GameState.count_item(item_id) <= 0:
		return false
	return ItemShopCatalog.is_sellable(item_id, GameState.get_renown_level())


## Just below the table, feet near its bottom edge.
func _stand_point(index: int) -> Vector2:
	var rect := table_rect(index)
	return Vector2(rect.get_center().x, rect.end.y + rect.size.y * 0.15)


func _begin_work() -> void:
	if not GameState.get_shop_table(_task_table).is_empty():
		_finish_task()
		return
	_phase = Phase.WORKING
	_timer = STOCK_SECONDS


func _stock_table() -> void:
	if GameState.get_shop_table(_task_table).is_empty() and GameState.remove_item(_task_item, 1) == 1:
		GameState.set_shop_table(_task_table, {
			"item_id": _task_item,
			"placed_at": Time.get_unix_time_from_system(),
			"rolls": 0,
		})
		_refresh_tables()
		items_changed.emit()
	_finish_task()


func _finish_task() -> void:
	_task_table = -1
	_task_item = ""
	_phase = Phase.IDLE
	_think_left = 0.0


## --- Taps + remove popup ----------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		pet_tapped.emit(_pet)
		return
	for i in GameState.get_shop_table_count():
		if table_rect(i).has_point(button.position):
			accept_event()
			_show_chip(i)
			return
	_hide_chip()


func _build_chip() -> void:
	_chip = Panel.new()
	_chip.name = "AssignmentChip"
	_chip.visible = false
	_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_chip.size = CHIP_SIZE
	_chip.custom_minimum_size = CHIP_SIZE
	_chip.z_index = 10
	var style := StyleBoxFlat.new()
	style.bg_color = CHIP_PAPER
	style.border_color = CHIP_INK
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_chip.add_theme_stylebox_override("panel", style)
	_chip.gui_input.connect(_on_chip_input)
	add_child(_chip)

	_chip_plus = Label.new()
	_chip_plus.name = "Plus"
	_chip_plus.text = "+"
	_chip_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip_plus.add_theme_font_size_override("font_size", 48)
	_chip_plus.add_theme_color_override("font_color", CHIP_INK)
	_chip_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip.add_child(_chip_plus)

	_chip_icon = TextureRect.new()
	_chip_icon.name = "Icon"
	_chip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_icon.position = Vector2(16, 6)
	_chip_icon.size = Vector2(64, 64)
	_chip.add_child(_chip_icon)

	_chip_name = Label.new()
	_chip_name.name = "Name"
	_chip_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chip_name.clip_text = true
	_chip_name.add_theme_font_size_override("font_size", 14)
	_chip_name.add_theme_color_override("font_color", CHIP_INK)
	_chip_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_name.position = Vector2(6, 72)
	_chip_name.size = Vector2(CHIP_SIZE.x - 12, 34)
	_chip.add_child(_chip_name)


func _show_chip(index: int) -> void:
	var changed := _focus != index
	_focus = index
	_fill_chip()
	_chip.visible = true
	_place_chip()
	move_child(_chip, get_child_count() - 1)
	if changed:
		focus_changed.emit(index)


func dismiss_chip() -> void:
	_hide_chip()


func refresh_assignment_chip() -> void:
	if _focus < 0 or _chip == null or not _chip.visible:
		return
	_fill_chip()


## Points the table at `item_id`. Anything already on it goes back to the bag
## first.
func assign_table(index: int, item_id: String) -> void:
	if index < 0 or index >= GameState.get_shop_table_count():
		return
	var previous := GameState.get_shop_assignment(index)
	var sitting := str(GameState.get_shop_table(index).get("item_id", ""))
	if not GameState.set_shop_assignment(index, item_id):
		return
	if previous != item_id and _task_table == index:
		_finish_task()
	if not sitting.is_empty() and GameState.get_shop_table(index).is_empty():
		_refresh_tables()
		items_changed.emit()
	if _focus == index:
		refresh_assignment_chip()


## Forgets the table's item and, if something is sitting there, puts it back
## in the bag. Returns false when the bag can't take it, leaving the table as it was.
func clear_table(index: int) -> bool:
	if index < 0 or index >= GameState.get_shop_table_count():
		return false
	if _task_table == index:
		_finish_task()
	var item_id := str(GameState.get_shop_table(index).get("item_id", ""))
	if not item_id.is_empty():
		if GameState.add_item(item_id, 1) > 0:
			PickupPopup.spawn_text(self, "Bag is full", table_rect(index).get_center())
			return false
		GameState.set_shop_table(index, {})
		_refresh_tables()
		items_changed.emit()
	GameState.set_shop_assignment(index, "")
	if _focus == index:
		refresh_assignment_chip()
	return true


func _hide_chip() -> void:
	if _focus < 0 and (_chip == null or not _chip.visible):
		return
	_focus = -1
	if _chip != null:
		_chip.visible = false
	focus_changed.emit(-1)


func _fill_chip() -> void:
	var item_id := GameState.get_shop_assignment(_focus) if _focus >= 0 else ""
	var chosen := not item_id.is_empty()
	_chip_plus.visible = not chosen
	_chip_icon.visible = chosen
	_chip_name.visible = chosen
	if not chosen:
		return
	_chip_icon.texture = ItemCatalog.get_icon(item_id)
	_chip_name.text = ItemCatalog.get_display_name(item_id)


## Above the table, or below it when the table is already at the top of the floor.
func _place_chip() -> void:
	if _chip == null or not _chip.visible or _focus < 0 or _focus >= _tables.size():
		return
	var rect := table_rect(_focus)
	var pos := Vector2(
		rect.get_center().x - CHIP_SIZE.x * 0.5,
		rect.position.y - CHIP_SIZE.y - 6.0
	)
	if pos.y < 4.0:
		pos.y = rect.end.y + 6.0
	pos.x = clampf(pos.x, 4.0, maxf(4.0, size.x - CHIP_SIZE.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, size.y - CHIP_SIZE.y - 4.0))
	_chip.position = pos.round()


func _on_chip_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _focus < 0:
		return
	_chip.accept_event()
	assignment_requested.emit(_focus)


func _build_remove_popup() -> void:
	_remove_pad = Control.new()
	_remove_pad.name = "RemoveDismissPad"
	_remove_pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_remove_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_remove_pad.visible = false
	_remove_pad.gui_input.connect(_on_remove_pad_input)
	add_child(_remove_pad)
	_remove_button = PetJobHubBase.make_wood_button("Remove item", REMOVE_FONT_SIZE)
	_remove_button.name = "RemoveItem"
	_remove_button.size = REMOVE_BUTTON_SIZE
	_remove_button.custom_minimum_size = REMOVE_BUTTON_SIZE
	_remove_button.visible = false
	_remove_button.pressed.connect(_on_remove_pressed)
	add_child(_remove_button)


func _open_remove_popup(index: int) -> void:
	_remove_table = index
	_remove_pad.visible = true
	_remove_button.visible = true
	move_child(_remove_pad, get_child_count() - 1)
	move_child(_remove_button, get_child_count() - 1)
	_place_remove_button(index)


## Centered over the table, nudged inward so it stays on screen.
func _place_remove_button(index: int) -> void:
	var rect := table_rect(index)
	var btn_size := _remove_button.size
	var pos := Vector2(rect.get_center().x - btn_size.x * 0.5, rect.position.y - btn_size.y - 4.0)
	pos.x = clampf(pos.x, 4.0, size.x - btn_size.x - 4.0)
	pos.y = maxf(pos.y, 4.0)
	_remove_button.position = pos.round()


func _close_remove_popup() -> void:
	_remove_table = -1
	_remove_pad.visible = false
	_remove_button.visible = false


func _on_remove_pad_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_remove_pad.accept_event()
		_close_remove_popup()


func _on_remove_pressed() -> void:
	var index := _remove_table
	_close_remove_popup()
	var item_id := str(GameState.get_shop_table(index).get("item_id", ""))
	if item_id.is_empty():
		return
	if GameState.add_item(item_id, 1) > 0:
		PickupPopup.spawn_text(self, "Bag is full", table_rect(index).get_center())
		return
	GameState.set_shop_table(index, {})
	_refresh_tables()
	items_changed.emit()
