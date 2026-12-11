class_name ItemShopFloor
extends Control
## Item shop play area: two columns of tables (left + right) centered in
## `play_rect`, the shopkeeper pet's stocking loop, and the "Remove item" popup.
## Table contents live in GameState.shop_tables; visuals are rebuilt from it, so
## sales rolled in GameState show up here on the next refresh.
##
## Idle pet: if a checked item is still in the bag and a table is empty, walk
## to that table, take one from the bag, and set it out for sale.

signal pet_tapped(pet: ScriptedPet)
## Bag contents changed (an item was stocked or taken back).
signal items_changed

enum Phase { IDLE, WALKING, WORKING }

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

const TABLE_GAP_ART_PX := 2
const MIN_TABLE_SCALE := 2.0
const MAX_TABLE_SCALE := 4.0
const SIDE_MARGIN := 18.0
## Item icon size as a fraction of the table.
const ITEM_FILL := 0.6
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
const STOCK_SECONDS := 0.6
const THINK_SECONDS := 0.4
const VISUAL_REFRESH_SECONDS := 0.25
const REMOVE_FONT_SIZE := 14
const REMOVE_BUTTON_SIZE := Vector2(120.0, 36.0)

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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in ItemShopCatalog.TABLE_COUNT:
		_tables.append(_make_table(i))
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	_build_remove_popup()
	GameState.shop_item_sold.connect(_on_item_sold)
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
	var rows := ItemShopCatalog.TABLES_PER_COLUMN
	var art_h := rows * TABLE_TEX.get_height() + (rows - 1) * TABLE_GAP_ART_PX
	return clampf(floorf(_area().size.y / float(art_h)), MIN_TABLE_SCALE, MAX_TABLE_SCALE)


func layout_tables() -> void:
	var area := _area()
	var s := _table_scale()
	var table_size := TABLE_TEX.get_size() * s
	var rows := ItemShopCatalog.TABLES_PER_COLUMN
	var step := table_size.y + TABLE_GAP_ART_PX * s
	var column_h := rows * table_size.y + (rows - 1) * TABLE_GAP_ART_PX * s
	var top := roundf(area.get_center().y - column_h * 0.5)
	var left_x := roundf(area.position.x + SIDE_MARGIN)
	var right_x := roundf(area.end.x - SIDE_MARGIN - table_size.x)
	for i in _tables.size():
		var table := _tables[i]
		var column := floori(float(i) / rows)
		var row := i % rows
		table.size = table_size
		table.position = Vector2(left_x if column == 0 else right_x, top + row * step)
		var item := table.get_node("Item") as TextureRect
		item.size = (table_size * ITEM_FILL).round()
		item.position = ((table_size - item.size) * 0.5).round()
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
				_pet.face(_facing_toward(_task_table))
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
	var item_id := _next_item()
	if item_id.is_empty():
		return false
	var table := _nearest_empty_table()
	if table < 0:
		return false
	_task_item = item_id
	_task_table = table
	_phase = Phase.WALKING
	return true


## Next ticked item by the Items menu's priority, or "".
func _next_item() -> String:
	return GameState.pick_shop_item()


func _nearest_empty_table() -> int:
	var best := -1
	var best_dist := INF
	for i in _tables.size():
		if not GameState.get_shop_table(i).is_empty():
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _is_left_column(index: int) -> bool:
	return index < ItemShopCatalog.TABLES_PER_COLUMN


## Beside the table on the aisle side, feet near its bottom edge.
func _stand_point(index: int) -> Vector2:
	var rect := table_rect(index)
	var y := rect.position.y + rect.size.y * 0.85
	if _is_left_column(index):
		return Vector2(rect.end.x + rect.size.x * 0.3, y)
	return Vector2(rect.position.x - rect.size.x * 0.3, y)


func _facing_toward(index: int) -> float:
	return -1.0 if _is_left_column(index) else 1.0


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
	for i in _tables.size():
		if table_rect(i).has_point(button.position) and not GameState.get_shop_table(i).is_empty():
			accept_event()
			_open_remove_popup(i)
			return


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
