class_name ItemShopFloor
extends Control
## Item shop play area: the same 6×8 floor as the workshop. Cells sit flush.
## Empty cells are the pet's paths, and the pet stocks a table from any of the
## eight cells around it. Table contents live in GameState.shop_tables; visuals
## are rebuilt from it, so sales rolled in GameState show up here on the next
## refresh.
##
## Idle pet: if a table is empty, an item is chosen for it, the bag has one,
## and a path reaches a cell beside that table, walk there and set the item
## out. The choice stays after it sells.

signal pet_tapped(pet: ScriptedPet)
## Bag contents changed (an item was stocked or taken back).
signal items_changed
## The square beside the focused table was tapped (open the item list).
signal assignment_requested(table_index: int)
## A different table was tapped, or the square was dismissed.
signal focus_changed(table_index: int)
signal move_changed(active: bool)

## While true, tapping a table starts a move instead of its item square.
var _edit_mode := false

enum Phase { IDLE, WALKING, WORKING }

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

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
const MENU_DIM := HomeMenuOverlay.MENU_DIM
const WALK_DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const REACH_DIRS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]

var play_rect := Rect2()

var _tables: Array[TextureRect] = []
## Tables and the pet share this layer, sorted by the table bottom and the pet's feet.
var _world: Node2D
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
## Table whose menu is showing, or -1.
var _focus := -1
var _menu_dim: ColorRect
var _table_panel: ShopTablePanel
var _upgrade_panel: ShopTableUpgradePanel
var _move_index := -1
var _dots: Array[Button] = []
var _pulse := 0.0
var _grid_origin := Vector2.ZERO
var _cell_step := Vector2.ZERO
var _table_size := Vector2.ZERO
## Path cell the pet is walking to for the current task. (-1, -1) when none.
var _stand_cell := Vector2i(-1, -1)
## One crescent per table, shown while the pet is stocking that table.
var _moons: Array[WorkMoon] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_dots()
	_world = Node2D.new()
	_world.name = "World"
	_world.y_sort_enabled = true
	add_child(_world)
	_build_remove_popup()
	_build_table_menu()
	GameState.shop_item_sold.connect(_on_item_sold)
	GameState.shop_tables_changed.connect(_on_shop_tables_changed)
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
		_pet = null
	if entry.is_empty():
		return
	_pet = ScriptedPet.new()
	_pet.name = "Pet"
	_world.add_child(_pet)
	_pet.scale = Vector2(PET_SCALE, PET_SCALE)
	_pet.setup(
		str(entry.get("type", "")),
		pos,
		str(entry.get("name", "")),
		str(entry.get("uid", ""))
	)
	_pet.set_hat(str(entry.get("hat", "")))
	_sort_pet()
	if _phase == Phase.WORKING:
		_pet.stand()


func table_rect(index: int) -> Rect2:
	var table := _tables[index]
	var anchor := table.get_parent() as Node2D
	return Rect2(anchor.position + table.position, table.size)


func idle_spot() -> Vector2:
	if _cell_step == Vector2.ZERO:
		return _area().get_center()
	var cell := _idle_cell()
	if cell.x < 0:
		return _area().get_center()
	return _cell_center_at(cell)


## --- Layout + visuals ------------------------------------------------------------


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _measure_grid() -> void:
	var area := _area()
	if area.size.x < 1.0 or area.size.y < 1.0:
		return
	var cols := float(ItemShopCatalog.GRID_COLUMNS)
	var rows := float(ItemShopCatalog.GRID_ROWS)
	_cell_step = Vector2(area.size.x / cols, area.size.y / rows)
	_grid_origin = area.position
	var art := float(TABLE_TEX.get_width())
	var fit := floorf(minf(_cell_step.x, _cell_step.y) / art)
	var table_scale := clampf(fit, MIN_TABLE_SCALE, MAX_TABLE_SCALE)
	if TABLE_TEX.get_width() * table_scale > minf(_cell_step.x, _cell_step.y):
		table_scale = maxf(1.0, fit)
	_table_size = TABLE_TEX.get_size() * table_scale


func _cell_origin(cell: int) -> Vector2:
	return _grid_origin + Vector2(ItemShopCatalog.coords(cell)) * _cell_step


func _cell_table_pos(cell: int) -> Vector2:
	return (_cell_origin(cell) + (_cell_step - _table_size) * 0.5).round()


func _cell_center_at(cell: Vector2i) -> Vector2:
	return _grid_origin + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_step


func layout_tables() -> void:
	_sync_tables()
	_measure_grid()
	var owned := GameState.get_shop_table_count()
	if _task_table >= owned:
		_finish_task()
	if _focus >= owned:
		_hide_chip()
	if is_moving() and _move_index >= owned:
		cancel_move()
	for i in _tables.size():
		var table := _tables[i]
		var cell := GameState.get_shop_cell(i)
		table.size = _table_size
		table.self_modulate = ItemShopCatalog.tier_tint(GameState.get_shop_table_tier(i))
		## Anchor sits on the table's bottom edge so Y-sort matches the pet's feet.
		var top_left := _cell_table_pos(cell)
		var anchor := table.get_parent() as Node2D
		anchor.position = top_left + Vector2(_table_size.x * 0.5, _table_size.y)
		table.position = Vector2(-_table_size.x * 0.5, -_table_size.y)
		anchor.set_meta("base_pos", anchor.position)
		var item := table.get_node("Item") as TextureRect
		item.size = (_table_size * ITEM_FILL).round()
		item.position = ((_table_size - item.size) * 0.5).round()
	_place_dots()
	_sync_work_moons()
	if _edit_mode:
		_show_edit_dots()
	_place_chip()
	if _remove_table >= 0:
		_place_remove_button(_remove_table)


func _sync_tables() -> void:
	var count := GameState.get_shop_table_count()
	while _tables.size() < count:
		_tables.append(_make_table(_tables.size()))
		var moon := WorkMoon.new()
		moon.name = "WorkMoon_%d" % (_tables.size() - 1)
		add_child(moon)
		_moons.append(moon)
	while _tables.size() > count:
		var table: TextureRect = _tables.pop_back()
		var anchor := table.get_parent()
		anchor.queue_free()
		var moon: WorkMoon = _moons.pop_back()
		moon.queue_free()


func _on_shop_tables_changed() -> void:
	if is_moving() and _move_index >= GameState.get_shop_table_count():
		cancel_move()
	if _focus >= GameState.get_shop_table_count():
		_hide_chip()
	layout_tables()
	_refresh_tables()


func _make_table(index: int) -> TextureRect:
	var anchor := Node2D.new()
	anchor.name = "TableAnchor_%d" % index
	_world.add_child(anchor)
	var table := TextureRect.new()
	table.name = "Table_%d" % index
	table.texture = TABLE_TEX
	table.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_SCALE
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(table)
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
		if i >= GameState.get_shop_table_count():
			break
		var item_id := str(GameState.get_shop_table(i).get("item_id", ""))
		var item := _tables[i].get_node("Item") as TextureRect
		var tex := ItemCatalog.get_icon(item_id) if not item_id.is_empty() else null
		if item.texture != tex:
			item.texture = tex
		item.visible = tex != null
	if _remove_table >= 0 and (
		_remove_table >= GameState.get_shop_table_count()
		or GameState.get_shop_table(_remove_table).is_empty()
	):
		_close_remove_popup()


func _on_item_sold(table_index: int, _item_id: String, price: int) -> void:
	_refresh_tables()
	if table_index >= 0 and table_index < _tables.size():
		PickupPopup.spawn_gain_text(self, "Sold! +%dg" % price, table_rect(table_index).get_center())


## --- Pet stocking loop ------------------------------------------------------------


func _process(delta: float) -> void:
	_pulse += delta
	_shake_moving_table()
	_sort_pet()
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = VISUAL_REFRESH_SECONDS
		_refresh_tables()
	if _pet == null:
		_sync_work_moons()
		return
	_pull_onto_grid()
	match _phase:
		Phase.IDLE:
			_think_left -= delta
			if _think_left <= 0.0:
				_think_left = THINK_SECONDS
				if _pick_task():
					_sync_work_moons()
					return
			var idle_from := _pet.position
			if _walk_toward_cell(_idle_cell(), delta):
				_pet.stand()
			elif _pet.position.distance_squared_to(idle_from) > 0.01:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WALKING:
			var stand := _locked_stand_cell()
			if stand.x < 0:
				_finish_task()
				_sync_work_moons()
				return
			var walk_from := _pet.position
			if _walk_toward_cell(stand, delta):
				_pet.face(_facing_toward_table())
				_pet.stand()
				_begin_work()
			elif _pet.position.distance_squared_to(walk_from) > 0.01:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WORKING:
			_timer -= delta
			if _timer <= 0.0:
				_stock_table()
	_sync_work_moons()


## Crescent on a table only while the pet is stocking it.
func _sync_work_moons() -> void:
	for i in _moons.size():
		var working := _pet != null and _phase == Phase.WORKING and _task_table == i
		if not working or i >= _tables.size():
			_moons[i].hide_moon()
			continue
		_moons[i].show_on(table_rect(i))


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


## Nearest empty table whose chosen item is in the bag and whose side a path can reach.
func _nearest_stockable_table() -> int:
	var best := -1
	var best_dist := INF
	for i in GameState.get_shop_table_count():
		if not _can_stock(i):
			continue
		var stand := _best_stand_cell(GameState.get_shop_cell(i))
		if stand.x < 0:
			continue
		var dist := _pet.position.distance_squared_to(_cell_center_at(stand))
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


func _facing_toward_table() -> float:
	if _task_table < 0 or _task_table >= _tables.size():
		return 1.0
	return 1.0 if table_rect(_task_table).get_center().x >= _pet.position.x else -1.0


func _pet_cell() -> Vector2i:
	if _pet == null or _cell_step.x <= 0.0 or _cell_step.y <= 0.0:
		return Vector2i(-1, -1)
	var local := _pet.position - _grid_origin
	return Vector2i(floori(local.x / _cell_step.x), floori(local.y / _cell_step.y))


func _occupied() -> Dictionary:
	return GameState.shop_occupied_cells()


func _idle_cell() -> Vector2i:
	var here := _pet_cell()
	var blocked := _occupied()
	if ItemShopCatalog.in_bounds(here) and not blocked.has(ItemShopCatalog.index_of(here)):
		return here
	var from := _pet.position if _pet != null else _area().get_center()
	return _nearest_open_point(from, blocked)


func _nearest_open_point(from: Vector2, blocked: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist := INF
	for i in ItemShopCatalog.GRID_COUNT:
		if blocked.has(i):
			continue
		var dist := _cell_center_at(ItemShopCatalog.coords(i)).distance_squared_to(from)
		if dist < best_dist:
			best_dist = dist
			best = ItemShopCatalog.coords(i)
	return best


## Snaps a pet that is outside the grid onto a path cell.
func _pull_onto_grid() -> void:
	if _pet == null or ItemShopCatalog.in_bounds(_pet_cell()):
		return
	var open := _nearest_open_point(_pet.position, _occupied())
	if open.x >= 0:
		_pet.position = _cell_center_at(open)


## Nearest empty cell in the eight around `table_cell` that a path can reach.
func _best_stand_cell(table_cell: int) -> Vector2i:
	if table_cell < 0:
		return Vector2i(-1, -1)
	var table := ItemShopCatalog.coords(table_cell)
	var dist := _distances(_pet_cell())
	var blocked := _occupied()
	var best := Vector2i(-1, -1)
	var best_cost := 999999
	for dir in REACH_DIRS:
		var neighbor: Vector2i = table + dir
		if not ItemShopCatalog.in_bounds(neighbor):
			continue
		var index := ItemShopCatalog.index_of(neighbor)
		if blocked.has(index) or dist[index] < 0:
			continue
		if dist[index] < best_cost:
			best_cost = dist[index]
			best = neighbor
	return best


func _locked_stand_cell() -> Vector2i:
	if _stand_still_valid(_stand_cell):
		return _stand_cell
	_stand_cell = _best_stand_cell(GameState.get_shop_cell(_task_table))
	return _stand_cell


func _stand_still_valid(cell: Vector2i) -> bool:
	if not ItemShopCatalog.in_bounds(cell) or _occupied().has(ItemShopCatalog.index_of(cell)):
		return false
	if _task_table < 0:
		return false
	var table := ItemShopCatalog.coords(GameState.get_shop_cell(_task_table))
	var delta := (cell - table).abs()
	if maxi(delta.x, delta.y) != 1:
		return false
	return _distances(_pet_cell())[ItemShopCatalog.index_of(cell)] >= 0


## Steps from `start` through empty cells. The cell the pet is already on can
## be a table (a table was just placed there); the first step off it may be
## diagonal so it can still leave.
func _distances(start: Vector2i) -> Array[int]:
	var dist: Array[int] = []
	dist.resize(ItemShopCatalog.GRID_COUNT)
	dist.fill(-1)
	if not ItemShopCatalog.in_bounds(start):
		return dist
	var blocked := _occupied()
	var start_i := ItemShopCatalog.index_of(start)
	dist[start_i] = 0
	var queue: Array[int] = [start_i]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var pos := ItemShopCatalog.coords(cur)
		var dirs := REACH_DIRS if cur == start_i and blocked.has(start_i) else WALK_DIRS
		for dir in dirs:
			var nxt: Vector2i = pos + dir
			if not ItemShopCatalog.in_bounds(nxt):
				continue
			var ni := ItemShopCatalog.index_of(nxt)
			if dist[ni] >= 0 or blocked.has(ni):
				continue
			dist[ni] = dist[cur] + 1
			queue.append(ni)
	return dist


func _next_step(start: Vector2i, goal: Vector2i) -> Vector2i:
	if not ItemShopCatalog.in_bounds(start) or not ItemShopCatalog.in_bounds(goal) or start == goal:
		return goal if start == goal else Vector2i(-1, -1)
	var dist := _distances(start)
	if dist[ItemShopCatalog.index_of(goal)] < 0:
		return Vector2i(-1, -1)
	var step := goal
	while true:
		var back := _toward_start(step, dist)
		if back == start:
			return step
		if back.x < 0:
			return Vector2i(-1, -1)
		step = back
	return Vector2i(-1, -1)


func _toward_start(pos: Vector2i, dist: Array[int]) -> Vector2i:
	var ortho := _lower_neighbor(pos, dist, WALK_DIRS)
	if ortho.x >= 0:
		return ortho
	return _lower_neighbor(pos, dist, REACH_DIRS)


func _lower_neighbor(pos: Vector2i, dist: Array[int], dirs: Array[Vector2i]) -> Vector2i:
	var want := dist[ItemShopCatalog.index_of(pos)] - 1
	for dir in dirs:
		var prev := pos + dir
		if ItemShopCatalog.in_bounds(prev) and dist[ItemShopCatalog.index_of(prev)] == want:
			return prev
	return Vector2i(-1, -1)


## Walks along empty cells toward `cell`. True once the pet is standing on its center.
func _walk_toward_cell(cell: Vector2i, delta: float) -> bool:
	if not ItemShopCatalog.in_bounds(cell):
		_pet.stand()
		return false
	var here := _pet_cell()
	var dest := _cell_center_at(cell)
	if here == cell:
		if _pet.walk_toward(dest, _walk_speed(), delta):
			return true
		return false
	var nxt := _next_step(here, cell)
	if nxt.x < 0:
		_pet.stand()
		return false
	_pet.walk_toward(_cell_center_at(nxt), _walk_speed(), delta)
	return false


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
	_stand_cell = Vector2i(-1, -1)
	_phase = Phase.IDLE
	_think_left = 0.0


## --- Taps + remove popup ----------------------------------------------------------


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _edit_mode:
		accept_event()
		if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
			if is_moving():
				cancel_move()
			pet_tapped.emit(_pet)
			return
		if is_moving():
			cancel_move()
			return
		for i in GameState.get_shop_table_count():
			if i < _tables.size() and table_rect(i).has_point(button.position):
				_focus = i
				begin_move()
				return
		return
	if is_moving():
		accept_event()
		cancel_move()
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		pet_tapped.emit(_pet)
		return
	for i in GameState.get_shop_table_count():
		if i < _tables.size() and table_rect(i).has_point(button.position):
			accept_event()
			_show_chip(i)
			return
	_hide_chip()


func _build_table_menu() -> void:
	_menu_dim = ColorRect.new()
	_menu_dim.name = "TableMenuDim"
	_menu_dim.color = MENU_DIM
	_menu_dim.visible = false
	_menu_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_dim.z_index = 20
	_menu_dim.gui_input.connect(_on_menu_dim_input)
	add_child(_menu_dim)

	_table_panel = ShopTablePanel.new()
	_table_panel.name = "TableMenu"
	_table_panel.visible = false
	_table_panel.z_index = 21
	_table_panel.square_requested.connect(func(index: int) -> void:
		assignment_requested.emit(index)
	)
	_table_panel.close_requested.connect(_hide_chip)
	_table_panel.upgrade_requested.connect(_show_upgrade)
	add_child(_table_panel)

	_upgrade_panel = ShopTableUpgradePanel.new()
	_upgrade_panel.name = "TableUpgradeMenu"
	_upgrade_panel.visible = false
	_upgrade_panel.z_index = 22
	_upgrade_panel.close_requested.connect(_close_upgrade)
	add_child(_upgrade_panel)


func _show_chip(index: int) -> void:
	var changed := _focus != index
	_focus = index
	_menu_dim.visible = true
	if _upgrade_panel != null:
		_upgrade_panel.visible = false
	_table_panel.show_table(index)
	_place_chip()
	move_child(_menu_dim, get_child_count() - 1)
	move_child(_table_panel, get_child_count() - 1)
	if changed:
		focus_changed.emit(index)


func reopen_focus(index: int) -> void:
	if index < 0 or index >= GameState.get_shop_table_count():
		return
	_show_chip(index)


func table_node(index: int) -> Control:
	return _tables[index] if index >= 0 and index < _tables.size() else null


## Same draw band as the tables, so feet below a table's bottom draw in front.
func _sort_pet() -> void:
	if _pet == null:
		return
	_pet.z_as_relative = true
	_pet.z_index = 0


func is_moving() -> bool:
	return _move_index >= 0


func moving_index() -> int:
	return _move_index


func set_edit_mode(on: bool) -> void:
	_edit_mode = on
	_hide_chip()
	if is_moving():
		cancel_move()
	elif on:
		_show_edit_dots()
	else:
		_hide_edit_dots()


func begin_move() -> void:
	if _focus < 0:
		return
	_move_index = _focus
	_hide_chip()
	_show_edit_dots()
	move_changed.emit(true)


func cancel_move() -> void:
	if _move_index < 0:
		return
	_move_index = -1
	layout_tables()
	if _edit_mode:
		_show_edit_dots()
	else:
		_hide_edit_dots()
	move_changed.emit(false)


## Yellow dots stay up for the whole of edit mode. The table being moved
## hides the dot on its own cell so the shake is visible.
func _show_edit_dots() -> void:
	_place_dots()
	var here := GameState.get_shop_cell(_move_index) if is_moving() else -1
	for i in _dots.size():
		var dot := _dots[i]
		dot.visible = i != here
		dot.modulate = Color.WHITE
		move_child(dot, get_child_count() - 1)


func _hide_edit_dots() -> void:
	for dot in _dots:
		dot.visible = false
		dot.modulate = Color.WHITE


func _build_dots() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.86, 0.2)
	style.set_corner_radius_all(9)
	for i in ItemShopCatalog.GRID_COUNT:
		var dot := Button.new()
		dot.name = "MoveDot%d" % i
		dot.focus_mode = Control.FOCUS_NONE
		dot.visible = false
		## Flat skips the style box, which is the whole yellow dot.
		dot.flat = false
		dot.custom_minimum_size = Vector2(18, 18)
		dot.size = Vector2(18, 18)
		dot.z_index = 30
		dot.add_theme_stylebox_override("normal", style)
		dot.add_theme_stylebox_override("hover", style)
		dot.add_theme_stylebox_override("pressed", style)
		dot.add_theme_stylebox_override("focus", style)
		dot.pressed.connect(_on_dot_pressed.bind(i))
		add_child(dot)
		_dots.append(dot)


func _place_dots() -> void:
	if _table_size == Vector2.ZERO:
		return
	for i in _dots.size():
		var dot := _dots[i]
		var center := _cell_table_pos(i) + _table_size * 0.5
		dot.position = (center - dot.size * 0.5).round()


func _on_dot_pressed(cell: int) -> void:
	if not _edit_mode:
		return
	if not is_moving():
		for i in GameState.get_shop_table_count():
			if GameState.get_shop_cell(i) == cell:
				_focus = i
				begin_move()
				return
		return
	var current := GameState.get_shop_cell(_move_index)
	if cell == current:
		cancel_move()
		return
	GameState.move_shop_table(_move_index, cell)
	cancel_move()


func _shake_moving_table() -> void:
	if not is_moving() or _move_index < 0 or _move_index >= _tables.size():
		if _edit_mode:
			for dot in _dots:
				dot.modulate = Color.WHITE
		return
	var table := _tables[_move_index]
	var anchor := table.get_parent() as Node2D
	var base: Vector2 = anchor.get_meta("base_pos", anchor.position)
	anchor.position = base + Vector2(sin(_pulse * 16.0) * 4.0, 0.0)
	var glow := 0.4 + 0.6 * absf(sin(_pulse * 4.0))
	for dot in _dots:
		dot.modulate = Color(1, 1, 1, glow)


## The item square while the table menu is up, else null.
func shown_chip() -> Control:
	if _table_panel != null and _table_panel.visible:
		return _table_panel.first_square()
	return null


func dismiss_chip() -> void:
	_hide_chip()


func refresh_assignment_chip() -> void:
	if _focus < 0 or _table_panel == null or not _table_panel.visible:
		return
	_table_panel.refresh()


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
## in the bag. Returns false for an index that isn't a table.
func clear_table(index: int) -> bool:
	if index < 0 or index >= GameState.get_shop_table_count():
		return false
	if _task_table == index:
		_finish_task()
	var item_id := str(GameState.get_shop_table(index).get("item_id", ""))
	if not item_id.is_empty():
		GameState.add_item(item_id, 1)
		GameState.set_shop_table(index, {})
		_refresh_tables()
		items_changed.emit()
	GameState.set_shop_assignment(index, "")
	if _focus == index:
		refresh_assignment_chip()
	return true


func _hide_chip() -> void:
	if _focus < 0 and (_table_panel == null or not _table_panel.visible):
		return
	_focus = -1
	if _table_panel != null:
		_table_panel.visible = false
	if _upgrade_panel != null:
		_upgrade_panel.visible = false
	if _menu_dim != null:
		_menu_dim.visible = false
	focus_changed.emit(-1)


## Same size, shape, and place as the workshop table menu.
func _place_chip() -> void:
	if _menu_dim != null:
		_menu_dim.position = Vector2.ZERO
		_menu_dim.size = size
	if _upgrade_panel != null and _upgrade_panel.visible:
		_upgrade_panel.layout_panel(size)
		return
	if _table_panel == null or not _table_panel.visible:
		return
	_table_panel.layout_panel(size)


func _on_menu_dim_input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if not tap:
		return
	_menu_dim.accept_event()
	if _upgrade_panel != null and _upgrade_panel.visible:
		_close_upgrade()
		return
	_hide_chip()


func _show_upgrade(index: int) -> void:
	if _upgrade_panel == null or index < 0:
		return
	_focus = index
	_menu_dim.visible = true
	if _table_panel != null:
		_table_panel.visible = false
	_upgrade_panel.show_table(index)
	_place_chip()
	move_child(_menu_dim, get_child_count() - 1)
	move_child(_upgrade_panel, get_child_count() - 1)


func _close_upgrade() -> void:
	if _upgrade_panel != null:
		_upgrade_panel.visible = false
	if _focus >= 0:
		_show_chip(_focus)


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
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if tap:
		_remove_pad.accept_event()
		_close_remove_popup()


func _on_remove_pressed() -> void:
	var index := _remove_table
	_close_remove_popup()
	var item_id := str(GameState.get_shop_table(index).get("item_id", ""))
	if item_id.is_empty():
		return
	GameState.add_item(item_id, 1)
	GameState.set_shop_table(index, {})
	_refresh_tables()
	items_changed.emit()
