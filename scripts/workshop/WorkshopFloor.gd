class_name WorkshopFloor
extends Control
## Workshop play area: drying tables with herbs hanging upside down above them,
## tea tables, candle tables, and one list of tables per recipe station
## (WorkshopStations: jars, smelting, ...), all on one grid. Tapping a table
## shows a paper square for each recipe it can be assigned (two on a drying
## table, one on the others). The crafter only makes what that hook or table
## was given, once the bag has the ingredients. Tapping a herb, bottle, candle,
## or recipe that is still waiting shows how long it has left.
##
## Slot contents live in GameState.drying_slots, so time keeps passing while
## this screen is closed (IdleSim finishes and hangs the next ones).

signal pet_tapped(pet: ScriptedPet)
signal assignment_requested(kind: String, slot: int)
signal focus_changed(kind: String, index: int)
signal move_changed(active: bool)
signal items_changed

enum Phase { IDLE, WALKING, WORKING }
enum Task { NONE, HANG, COLLECT, BREW, BOTTLE, POUR, LIFT, SEAL, CLAIM }

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

const TABLE_GAP_PX := 2.0
const MIN_TABLE_SCALE := 2.0
const MAX_TABLE_SCALE := 4.0
const SIDE_MARGIN := 16.0
## Fresh herbs hang this tall; dried ones shrink to DRIED_FRACTION of that.
const HANG_HEIGHT := 72.0
const DRIED_FRACTION := 0.72
const DRIED_TINT := Color(0.45, 0.26, 0.12)
const TINCTURE_TINT := Color(0.72, 0.62, 1.25)
const CANDLE_TINT := Color(1.18, 1.02, 0.72)
## The item a recipe table is making sits on it in this child.
const PRODUCT_NODE := "Product"
const ROPE_COLOR := Color8(51, 47, 6)
const ROPE_THICKNESS := 4.0
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
## Taking a finished herb down, or picking up a finished bottle.
const WORK_SECONDS := 0.6
const THINK_SECONDS := 0.35
## Wide enough for a long name such as "Lily of the Valley Tea (Silver)"
## to wrap onto a few lines instead of being clipped.
const CHIP_SIZE := Vector2(150, 136)
const CHIP_ICON := 44.0
const CHIP_NAME_FONT := 15
const CHIP_PAPER := Color(0.96, 0.91, 0.78)
const CHIP_INK := Color(0.22, 0.16, 0.08)

var play_rect := Rect2()

var _tables: Array[TextureRect] = []
var _tincture_tables: Array[TextureRect] = []
var _candle_tables: Array[TextureRect] = []
## Recipe station kind -> its tables.
var _recipe_tables: Dictionary = {}
var _herbs: Array[TextureRect] = []
var _rope: ColorRect
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_slot := -1
var _task_plant := ""
## Recipe station kind for SEAL and CLAIM tasks.
var _task_kind := ""
var _timer := 0.0
var _think_left := 0.0
## "dry", "brew", "candle", or a recipe station kind while the wait bar is open.
var _wait_kind := ""
var _wait_index := -1
var _wait_timer: WaitChip
## Which table's recipe squares are showing. Kind is one of WorkshopStations.all_kinds().
var _focus_kind := ""
var _focus_table := -1
var _chip_panels: Array[Panel] = []
var _move_kind := ""
var _move_index := -1
var _dots: Array[Button] = []
var _pulse := 0.0
var _grid_origin := Vector2.ZERO
var _cell_step := Vector2.ZERO
var _table_size := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for kind in WorkshopStations.recipe_kinds():
		var list: Array[TextureRect] = []
		_recipe_tables[kind] = list
	_rope = ColorRect.new()
	_rope.name = "Rope"
	_rope.color = ROPE_COLOR
	_rope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rope.visible = false
	add_child(_rope)
	_build_dots()
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	resized.connect(layout_station)
	if not GameState.workshop_tables_changed.is_connected(_on_workshop_tables_changed):
		GameState.workshop_tables_changed.connect(_on_workshop_tables_changed)
	layout_station()
	_wait_timer = WaitChip.new()
	_wait_timer.name = "WaitTimer"
	_wait_timer.visible = false
	add_child(_wait_timer)
	_build_chips()
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()
	_refresh_recipe_tables()


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_CRAFTING, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_CRAFTING, false)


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


func idle_spot() -> Vector2:
	var area := _area()
	var below := _grid_origin.y + WorkshopCatalog.GRID_ROWS * _cell_step.y
	if _cell_step == Vector2.ZERO:
		below = area.get_center().y
	return Vector2(area.get_center().x, clampf(below, area.position.y, area.end.y))


## --- Layout ----------------------------------------------------------------------


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _measure_grid() -> void:
	var area := _area()
	var art := float(TABLE_TEX.get_width())
	var herb_art := 14.0
	var cols := WorkshopCatalog.GRID_COLUMNS
	var rows := WorkshopCatalog.GRID_ROWS
	var gaps_w := TABLE_GAP_PX * float(maxi(0, cols - 1))
	var gaps_h := TABLE_GAP_PX * float(maxi(0, rows - 1))
	var avail_w := maxf(1.0, area.size.x - SIDE_MARGIN * 2.0 - gaps_w)
	var avail_h := maxf(1.0, area.size.y - gaps_h)
	var span_w := float(cols) * art
	var span_h := float(rows) * (art + herb_art)
	var scale := clampf(floorf(minf(avail_w / span_w, avail_h / span_h)), MIN_TABLE_SCALE, MAX_TABLE_SCALE)
	_table_size = TABLE_TEX.get_size() * scale
	var herb := herb_art * scale
	_cell_step = Vector2(_table_size.x + TABLE_GAP_PX, _table_size.y + herb + TABLE_GAP_PX)
	var grid_w := float(cols) * _table_size.x + gaps_w
	_grid_origin = Vector2(roundf(area.get_center().x - grid_w * 0.5), roundf(area.position.y))


func _cell_table_pos(cell: int) -> Vector2:
	var col := cell / WorkshopCatalog.GRID_ROWS
	var row := cell % WorkshopCatalog.GRID_ROWS
	var herb := _cell_step.y - _table_size.y - TABLE_GAP_PX
	return _grid_origin + Vector2(col * _cell_step.x, row * _cell_step.y + herb)


func layout_station() -> void:
	_sync_tables()
	_measure_grid()
	_place_kind(_tables, "dry")
	_place_kind(_tincture_tables, "tincture")
	_place_kind(_candle_tables, "candle")
	for kind in _recipe_tables:
		_place_kind(_recipe_tables[kind], kind)
	_place_herbs()
	_place_dots()
	_place_chips()


func _sync_tables() -> void:
	_fit_tables(_tables, GameState.get_workshop_table_count("dry"), "dry")
	_fit_tables(_tincture_tables, GameState.get_workshop_table_count("tincture"), "tincture")
	_fit_tables(_candle_tables, GameState.get_workshop_table_count("candle"), "candle")
	for kind in _recipe_tables:
		_fit_tables(_recipe_tables[kind], GameState.get_workshop_table_count(kind), kind)
	var herbs := GameState.drying_slot_count()
	while _herbs.size() < herbs:
		_herbs.append(_make_herb(_herbs.size()))
	while _herbs.size() > herbs:
		var herb: TextureRect = _herbs.pop_back()
		herb.queue_free()


func _fit_tables(list: Array[TextureRect], count: int, kind: String) -> void:
	while list.size() < count:
		list.append(_make_table(list.size(), kind))
	while list.size() > count:
		var table: TextureRect = list.pop_back()
		table.queue_free()


func _place_kind(list: Array[TextureRect], kind: String) -> void:
	for i in list.size():
		var table := list[i]
		var cell := GameState.get_workshop_cell(kind, i)
		table.size = _table_size
		table.position = _cell_table_pos(cell)
		table.set_meta("base_pos", table.position)
		var topper_name := ""
		if kind == "tincture":
			topper_name = "Bottle"
		elif kind == "candle":
			topper_name = "Candle"
		elif WorkshopStations.is_recipe_kind(kind):
			topper_name = PRODUCT_NODE
		if topper_name.is_empty():
			var rope := table.get_node_or_null("Rope") as ColorRect
			if rope != null:
				rope.size = Vector2(_table_size.x, ROPE_THICKNESS)
				rope.position = Vector2(0, -ROPE_THICKNESS)
			continue
		var topper := table.get_node(topper_name) as TextureRect
		var fraction := 0.42 if kind == "tincture" else 0.46
		topper.size = (_table_size * fraction).round()
		topper.position = ((_table_size - topper.size) * 0.5).round()


func _place_herbs() -> void:
	var band := maxf(8.0, _cell_step.y - _table_size.y - TABLE_GAP_PX)
	for i in _tables.size():
		var rect := _tables[i].get_rect()
		var slot_w := rect.size.x * 0.5
		for side in WorkshopCatalog.SLOTS_PER_TABLE:
			var slot := i * WorkshopCatalog.SLOTS_PER_TABLE + side
			if slot >= _herbs.size():
				continue
			var herb := _herbs[slot]
			var dried := GameState.drying_ready_at(slot, Time.get_unix_time_from_system())
			var height := band * (DRIED_FRACTION if dried else 1.0)
			herb.size = Vector2(slot_w, height)
			herb.position = Vector2(rect.position.x + side * slot_w, rect.position.y - height)


func _on_workshop_tables_changed() -> void:
	if is_moving() and _move_index >= GameState.get_workshop_table_count(_move_kind):
		cancel_move()
	if not _focus_kind.is_empty() and _focus_table >= GameState.get_workshop_table_count(_focus_kind):
		_hide_focus()
	layout_station()


func _make_table(index: int, kind: String) -> TextureRect:
	var table := TextureRect.new()
	table.name = "%s_%d" % [kind.capitalize(), index]
	table.texture = TABLE_TEX
	table.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_SCALE
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind == "dry":
		var rope := ColorRect.new()
		rope.name = "Rope"
		rope.color = ROPE_COLOR
		rope.mouse_filter = Control.MOUSE_FILTER_IGNORE
		table.add_child(rope)
	elif kind == "tincture":
		table.self_modulate = TINCTURE_TINT
		table.add_child(_make_topper("Bottle"))
	elif kind == "candle":
		table.self_modulate = CANDLE_TINT
		table.add_child(_make_topper("Candle"))
	elif WorkshopStations.is_recipe_kind(kind):
		table.self_modulate = WorkshopStations.station(kind).tint
		table.add_child(_make_topper(PRODUCT_NODE))
	add_child(table)
	return table


func _make_topper(node_name: String) -> TextureRect:
	var topper := TextureRect.new()
	topper.name = node_name
	topper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	topper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	topper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	topper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topper.visible = false
	return topper


func _make_herb(index: int) -> TextureRect:
	var herb := TextureRect.new()
	herb.name = "Herb_%d" % index
	herb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	herb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	herb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	herb.flip_v = true
	herb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	herb.visible = false
	add_child(herb)
	return herb


func _refresh_herbs() -> void:
	var now := Time.get_unix_time_from_system()
	for i in _herbs.size():
		var slot := GameState.get_drying_slot(i)
		var herb := _herbs[i]
		var plant := str(slot.get("plant_id", ""))
		if plant.is_empty():
			herb.visible = false
			herb.texture = null
			continue
		var tex := ItemCatalog.get_icon(plant)
		if herb.texture != tex:
			herb.texture = tex
		var dried := GameState.drying_ready_at(i, now)
		herb.modulate = DRIED_TINT if dried else Color.WHITE
		herb.visible = tex != null
		var height := HANG_HEIGHT * (DRIED_FRACTION if dried else 1.0)
		if not is_equal_approx(herb.size.y, height):
			herb.size.y = height


## --- Pet loop --------------------------------------------------------------------


func _refresh_bottles() -> void:
	for i in _tincture_tables.size():
		var bottle := _tincture_tables[i].get_node("Bottle") as TextureRect
		var plant := str(GameState.get_tincture_slot(i).get("plant_id", ""))
		if plant.is_empty():
			bottle.visible = false
			bottle.texture = null
			continue
		var tex := ItemCatalog.get_icon(WorkshopCatalog.tincture_id(plant))
		if bottle.texture != tex:
			bottle.texture = tex
		bottle.visible = tex != null


func _refresh_candles() -> void:
	for i in _candle_tables.size():
		var candle := _candle_tables[i].get_node("Candle") as TextureRect
		var recipe := GameState.get_candle_recipe(i)
		if recipe.is_empty():
			candle.visible = false
			candle.texture = null
			continue
		var tex := ItemCatalog.get_icon(recipe)
		if candle.texture != tex:
			candle.texture = tex
		candle.visible = tex != null


func _refresh_recipe_tables() -> void:
	for kind in _recipe_tables:
		var list: Array[TextureRect] = _recipe_tables[kind]
		for i in list.size():
			var product := list[i].get_node(PRODUCT_NODE) as TextureRect
			var recipe := GameState.get_table_recipe(kind, i)
			if recipe.is_empty():
				product.visible = false
				product.texture = null
				continue
			var tex := ItemCatalog.get_icon(recipe)
			if product.texture != tex:
				product.texture = tex
			product.visible = tex != null


func _process(delta: float) -> void:
	_pulse += delta
	_shake_moving_table()
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()
	_refresh_recipe_tables()
	_update_wait_timer()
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
			if _pet.walk_toward(_stand_point(_task_slot), _walk_speed(), delta):
				_pet.face(_facing_toward(_task_slot))
				_pet.stand()
				_phase = Phase.WORKING
				_timer = _work_seconds()
		Phase.WORKING:
			_timer -= delta
			if _timer <= 0.0:
				_finish_work()


func _work_seconds() -> float:
	if _task == Task.HANG:
		return WorkshopCatalog.HANG_WORK_SECONDS
	if _task == Task.BREW:
		return WorkshopCatalog.BREW_SETUP_SECONDS
	if _task == Task.POUR:
		return WorkshopCatalog.craft_setup_seconds(_task_plant)
	if _task == Task.SEAL:
		return WorkshopStations.station(_task_kind).setup_seconds(_task_plant)
	return WORK_SECONDS


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid)


func _pick_task() -> bool:
	var now := Time.get_unix_time_from_system()
	var level := GameState.get_renown_level()
	if RenownUnlocks.drying_unlocked(level):
		var ready := _nearest_slot(func(i: int) -> bool: return GameState.drying_ready_at(i, now))
		if ready >= 0:
			return _begin_task(Task.COLLECT, ready, "")
	if RenownUnlocks.tincture_unlocked(level):
		var bottled := _nearest_tincture(func(i: int) -> bool: return GameState.tincture_ready_at(i, now))
		if bottled >= 0:
			return _begin_task(Task.BOTTLE, bottled, "")
	if RenownUnlocks.candle_unlocked(level):
		var lifted := _nearest_candle(func(i: int) -> bool: return GameState.candle_ready_at(i, now))
		if lifted >= 0:
			return _begin_task(Task.LIFT, lifted, "")
	for kind in _recipe_tables:
		if not GameState.workshop_station_unlocked(kind):
			continue
		var claimed := _nearest_recipe_table(kind, func(i: int) -> bool: return GameState.table_recipe_ready_at(kind, i, now))
		if claimed >= 0:
			return _begin_task(Task.CLAIM, claimed, "", kind)
	if RenownUnlocks.tincture_unlocked(level):
		var table := _nearest_tincture(func(i: int) -> bool: return GameState.craft_slot_can_start("tincture", i))
		if table >= 0:
			return _begin_task(Task.BREW, table, GameState.get_craft_assignment("tincture", table))
	if RenownUnlocks.candle_unlocked(level):
		var candle_table := _nearest_candle(func(i: int) -> bool: return GameState.craft_slot_can_start("candle", i))
		if candle_table >= 0:
			return _begin_task(Task.POUR, candle_table, GameState.get_craft_assignment("candle", candle_table))
	for kind in _recipe_tables:
		if not GameState.workshop_station_unlocked(kind):
			continue
		var start := _nearest_recipe_table(kind, func(i: int) -> bool: return GameState.craft_slot_can_start(kind, i))
		if start >= 0:
			return _begin_task(Task.SEAL, start, GameState.get_craft_assignment(kind, start), kind)
	if not RenownUnlocks.drying_unlocked(level):
		return false
	var empty := _nearest_slot(func(i: int) -> bool: return GameState.craft_slot_can_start("dry", i))
	if empty < 0:
		return false
	return _begin_task(Task.HANG, empty, GameState.get_craft_assignment("dry", empty))


func _begin_task(kind: Task, slot: int, plant: String, station_kind := "") -> bool:
	_task = kind
	_task_slot = slot
	_task_plant = plant
	_task_kind = station_kind
	_phase = Phase.WALKING
	return true


func _nearest_slot(matches: Callable) -> int:
	var best := -1
	var best_dist := INF
	for i in GameState.drying_slot_count():
		if not matches.call(i):
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _nearest_tincture(matches: Callable) -> int:
	var best := -1
	var best_dist := INF
	for i in _tincture_tables.size():
		if not matches.call(i):
			continue
		var dist := _pet.position.distance_squared_to(_tincture_stand(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _tincture_stand(index: int) -> Vector2:
	var rect := _tincture_tables[index].get_rect()
	return Vector2(rect.get_center().x, rect.end.y + 6.0)


func _nearest_candle(matches: Callable) -> int:
	var best := -1
	var best_dist := INF
	for i in _candle_tables.size():
		if not matches.call(i):
			continue
		var dist := _pet.position.distance_squared_to(_candle_stand(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _candle_stand(index: int) -> Vector2:
	var rect := _candle_tables[index].get_rect()
	return Vector2(rect.get_center().x, rect.end.y + 6.0)


func _nearest_recipe_table(kind: String, matches: Callable) -> int:
	var best := -1
	var best_dist := INF
	for i in _tables_for(kind).size():
		if not matches.call(i):
			continue
		var dist := _pet.position.distance_squared_to(_recipe_stand(kind, i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _recipe_stand(kind: String, index: int) -> Vector2:
	var rect := _tables_for(kind)[index].get_rect()
	return Vector2(rect.get_center().x, rect.end.y + 6.0)


func _stand_point(slot: int) -> Vector2:
	if _task == Task.BREW or _task == Task.BOTTLE:
		return _tincture_stand(slot)
	if _task == Task.POUR or _task == Task.LIFT:
		return _candle_stand(slot)
	if _task == Task.SEAL or _task == Task.CLAIM:
		return _recipe_stand(_task_kind, slot)
	var herb := _herbs[slot]
	return Vector2(herb.get_rect().get_center().x, _tables[0].get_rect().end.y + 6.0)


func _facing_toward(slot: int) -> float:
	return signf(_stand_point(slot).x - _pet.position.x)


func _finish_work() -> void:
	var produced := _produced_item_id()
	var center := _product_center()
	var changed := false
	var now := Time.get_unix_time_from_system()
	if _task == Task.HANG:
		changed = GameState.try_hang_plant(_task_slot, _task_plant)
	elif _task == Task.COLLECT:
		changed = GameState.try_collect_dried(_task_slot, now)
	elif _task == Task.BREW:
		changed = GameState.try_start_tincture(_task_slot, _task_plant)
	elif _task == Task.BOTTLE:
		changed = GameState.try_collect_tincture(_task_slot, now)
	elif _task == Task.POUR:
		changed = GameState.try_start_candle(_task_slot, _task_plant)
	elif _task == Task.LIFT:
		changed = GameState.try_collect_candle(_task_slot, now)
	elif _task == Task.SEAL:
		changed = GameState.try_start_table_recipe(_task_kind, _task_slot, _task_plant)
	elif _task == Task.CLAIM:
		changed = GameState.try_collect_table_recipe(_task_kind, _task_slot, now)
	_task = Task.NONE
	_task_slot = -1
	_task_plant = ""
	_task_kind = ""
	_phase = Phase.IDLE
	_think_left = 0.0
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()
	_refresh_recipe_tables()
	if changed:
		items_changed.emit()
		if not produced.is_empty():
			PickupPopup.spawn(self, produced, center)


## The item this collect puts in the bag, read before the slot is cleared.
func _produced_item_id() -> String:
	var slot := _task_slot
	if slot < 0:
		return ""
	match _task:
		Task.COLLECT:
			var plant := str(GameState.get_drying_slot(slot).get("plant_id", ""))
			return WorkshopCatalog.dried_id(plant)
		Task.BOTTLE:
			var brew := str(GameState.get_tincture_slot(slot).get("plant_id", ""))
			return WorkshopCatalog.tincture_id(brew)
		Task.LIFT:
			return GameState.get_candle_recipe(slot)
		Task.CLAIM:
			return GameState.get_table_recipe(_task_kind, slot)
		_:
			return ""


func _product_center() -> Vector2:
	var slot := _task_slot
	if slot < 0:
		return size * 0.5
	match _task:
		Task.COLLECT:
			if slot < _herbs.size():
				return _herbs[slot].get_rect().get_center()
		Task.BOTTLE:
			if slot < _tincture_tables.size():
				return _tincture_tables[slot].get_rect().get_center()
		Task.LIFT:
			if slot < _candle_tables.size():
				return _candle_tables[slot].get_rect().get_center()
		Task.CLAIM:
			var list := _tables_for(_task_kind)
			if slot < list.size():
				return list[slot].get_rect().get_center()
	return size * 0.5


func dismiss_chip() -> void:
	_hide_focus()


## Tables of `kind` (one of WorkshopStations.all_kinds()), in grid order.
func tables_of(kind: String) -> Array[TextureRect]:
	return _tables_for(kind)


## The first recipe square while a `kind` table's squares are up, else null.
func shown_chip(kind: String) -> Control:
	if _focus_kind != kind:
		return null
	for panel in _chip_panels:
		if panel.visible:
			return panel
	return null


func refresh_assignment_chips() -> void:
	if _focus_kind.is_empty():
		return
	_fill_chips()


func _build_chips() -> void:
	for i in 2:
		var panel := Panel.new()
		panel.name = "AssignmentChip%d" % i
		panel.visible = false
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.size = CHIP_SIZE
		panel.custom_minimum_size = CHIP_SIZE
		panel.z_index = 10
		var style := StyleBoxFlat.new()
		style.bg_color = CHIP_PAPER
		style.border_color = CHIP_INK
		style.set_border_width_all(3)
		style.set_corner_radius_all(4)
		panel.add_theme_stylebox_override("panel", style)
		panel.gui_input.connect(_on_chip_input.bind(panel))
		var plus := Label.new()
		plus.name = "Plus"
		plus.text = "+"
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus.add_theme_font_size_override("font_size", 48)
		plus.add_theme_color_override("font_color", CHIP_INK)
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.add_child(plus)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2((CHIP_SIZE.x - CHIP_ICON) * 0.5, 8)
		icon.size = Vector2(CHIP_ICON, CHIP_ICON)
		panel.add_child(icon)
		var name_label := Label.new()
		name_label.name = "Name"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.clip_text = true
		name_label.add_theme_font_size_override("font_size", CHIP_NAME_FONT)
		name_label.add_theme_color_override("font_color", CHIP_INK)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.position = Vector2(8, 8 + CHIP_ICON + 4)
		name_label.size = Vector2(CHIP_SIZE.x - 16, CHIP_SIZE.y - name_label.position.y - 8)
		panel.add_child(name_label)
		add_child(panel)
		_chip_panels.append(panel)


func _show_focus(kind: String, table: int) -> void:
	if is_moving():
		return
	var changed := _focus_kind != kind or _focus_table != table
	_focus_kind = kind
	_focus_table = table
	_fill_chips()
	_place_chips()
	for panel in _chip_panels:
		if panel.visible:
			move_child(panel, get_child_count() - 1)
	if changed:
		focus_changed.emit(kind, table)


func _hide_focus() -> void:
	var had := not _focus_kind.is_empty()
	_focus_kind = ""
	_focus_table = -1
	for panel in _chip_panels:
		panel.visible = false
	if had:
		focus_changed.emit("", -1)


func is_moving() -> bool:
	return not _move_kind.is_empty()


func begin_move() -> void:
	if _focus_kind.is_empty() or _focus_table < 0:
		return
	_move_kind = _focus_kind
	_move_index = _focus_table
	_hide_focus()
	_place_dots()
	var here := GameState.get_workshop_cell(_move_kind, _move_index)
	for i in _dots.size():
		var dot := _dots[i]
		## The table is already in this cell, so it is not a place to move.
		dot.visible = i != here
		move_child(dot, get_child_count() - 1)
	move_changed.emit(true)


func cancel_move() -> void:
	if _move_kind.is_empty():
		return
	_move_kind = ""
	_move_index = -1
	for dot in _dots:
		dot.visible = false
	layout_station()
	move_changed.emit(false)


func _build_dots() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.86, 0.2)
	style.set_corner_radius_all(18)
	for i in WorkshopCatalog.GRID_COUNT:
		var dot := Button.new()
		dot.name = "MoveDot%d" % i
		dot.focus_mode = Control.FOCUS_NONE
		dot.visible = false
		## Flat skips the style box, which is the whole yellow dot.
		dot.flat = false
		dot.custom_minimum_size = Vector2(36, 36)
		dot.size = Vector2(36, 36)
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
	if not is_moving():
		return
	var current := GameState.get_workshop_cell(_move_kind, _move_index)
	if cell == current:
		cancel_move()
		return
	GameState.move_workshop_table(_move_kind, _move_index, cell)
	cancel_move()


func _shake_moving_table() -> void:
	if not is_moving():
		return
	var list := _tables_for(_move_kind)
	if _move_index < 0 or _move_index >= list.size():
		return
	var table := list[_move_index]
	var base: Vector2 = table.get_meta("base_pos", table.position)
	table.position = base + Vector2(sin(_pulse * 16.0) * 4.0, 0.0)
	var glow := 0.4 + 0.6 * absf(sin(_pulse * 4.0))
	for dot in _dots:
		dot.modulate = Color(1, 1, 1, glow)


func _tables_for(kind: String) -> Array[TextureRect]:
	if _recipe_tables.has(kind):
		return _recipe_tables[kind]
	match kind:
		"tincture":
			return _tincture_tables
		"candle":
			return _candle_tables
		_:
			return _tables


func _focus_slot(chip_index: int) -> int:
	if _focus_kind == "dry":
		return _focus_table * 2 + chip_index
	return _focus_table


func _fill_chips() -> void:
	var count := 2 if _focus_kind == "dry" else 1
	for i in _chip_panels.size():
		var panel := _chip_panels[i]
		var show := not _focus_kind.is_empty() and i < count and _focus_table >= 0
		panel.visible = show
		if not show:
			continue
		var slot := _focus_slot(i)
		panel.set_meta("slot", slot)
		var recipe := GameState.get_craft_assignment(_focus_kind, slot)
		var plus := panel.get_node("Plus") as Label
		var icon := panel.get_node("Icon") as TextureRect
		var name_label := panel.get_node("Name") as Label
		var chosen := not recipe.is_empty()
		plus.visible = not chosen
		icon.visible = chosen
		name_label.visible = chosen
		if not chosen:
			continue
		icon.texture = _assignment_icon(_focus_kind, recipe)
		name_label.text = _assignment_name(_focus_kind, recipe)


func _assignment_icon(kind: String, recipe: String) -> Texture2D:
	if kind == "tincture":
		return ItemCatalog.get_icon(WorkshopCatalog.tincture_id(recipe))
	return ItemCatalog.get_icon(recipe)


func _assignment_name(kind: String, recipe: String) -> String:
	if kind == "tincture":
		return ItemCatalog.get_display_name(WorkshopCatalog.tincture_id(recipe))
	return ItemCatalog.get_display_name(recipe)


func _place_chips() -> void:
	if _focus_kind.is_empty() or _focus_table < 0:
		return
	var rect := _focus_table_rect()
	if rect.size == Vector2.ZERO:
		return
	var count := 2 if _focus_kind == "dry" else 1
	var gap := 4.0
	var total := count * CHIP_SIZE.x + (count - 1) * gap
	var left := rect.get_center().x - total * 0.5
	var y := rect.position.y - CHIP_SIZE.y - 4.0
	if y < 4.0:
		y = rect.end.y + 4.0
	y = clampf(y, 4.0, maxf(4.0, size.y - CHIP_SIZE.y - 4.0))
	for i in count:
		var panel := _chip_panels[i]
		var x := left + i * (CHIP_SIZE.x + gap)
		x = clampf(x, 4.0, maxf(4.0, size.x - CHIP_SIZE.x - 4.0))
		panel.position = Vector2(x, y).round()


func _focus_table_rect() -> Rect2:
	var tables := _tables_for(_focus_kind)
	if _focus_table < 0 or _focus_table >= tables.size():
		return Rect2()
	return tables[_focus_table].get_rect()


func _on_chip_input(event: InputEvent, panel: Panel) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _focus_kind.is_empty():
		return
	panel.accept_event()
	assignment_requested.emit(_focus_kind, int(panel.get_meta("slot", -1)))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if is_moving():
		accept_event()
		cancel_move()
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		_hide_wait_timer()
		accept_event()
		pet_tapped.emit(_pet)
		return
	var poured := _waiting_candle_at(button.position)
	if poured >= 0:
		_hide_focus()
		accept_event()
		_show_wait_timer("candle", poured)
		return
	for kind in _recipe_tables:
		var making := _waiting_recipe_at(kind, button.position)
		if making >= 0:
			_hide_focus()
			accept_event()
			_show_wait_timer(kind, making)
			return
	var brew := _waiting_brew_at(button.position)
	if brew >= 0:
		_hide_focus()
		accept_event()
		_show_wait_timer("brew", brew)
		return
	var dry := _waiting_dry_at(button.position)
	if dry >= 0:
		_hide_focus()
		accept_event()
		_show_wait_timer("dry", dry)
		return
	_hide_wait_timer()
	var level := GameState.get_renown_level()
	for kind in _recipe_tables:
		var list: Array[TextureRect] = _recipe_tables[kind]
		for i in list.size():
			if list[i].get_rect().has_point(button.position):
				accept_event()
				if GameState.workshop_station_unlocked(kind):
					_show_focus(kind, i)
				return
	for i in _candle_tables.size():
		if _candle_tables[i].get_rect().has_point(button.position):
			accept_event()
			if RenownUnlocks.candle_unlocked(level):
				_show_focus("candle", i)
			return
	for i in _tincture_tables.size():
		if _tincture_tables[i].get_rect().has_point(button.position):
			accept_event()
			if RenownUnlocks.tincture_unlocked(level):
				_show_focus("tincture", i)
			return
	for i in _tables.size():
		if _tables[i].get_rect().has_point(button.position):
			accept_event()
			if RenownUnlocks.drying_unlocked(level):
				_show_focus("dry", i)
			return
	_hide_focus()


## A tap outside this floor (the hotbar, a menu) should close the wait bar too.
func _input(event: InputEvent) -> void:
	if _wait_index < 0:
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _wait_timer != null and _wait_timer.visible and _wait_timer.get_global_rect().has_point(button.global_position):
		return
	var local := get_global_transform_with_canvas().affine_inverse() * button.global_position
	if _wait_kind == "dry" and _waiting_dry_at(local) == _wait_index:
		return
	if _wait_kind == "brew" and _waiting_brew_at(local) == _wait_index:
		return
	if _wait_kind == "candle" and _waiting_candle_at(local) == _wait_index:
		return
	if _recipe_tables.has(_wait_kind) and _waiting_recipe_at(_wait_kind, local) == _wait_index:
		return
	_hide_wait_timer()


func _waiting_dry_at(pos: Vector2) -> int:
	for i in _herbs.size():
		var herb := _herbs[i]
		if herb.visible and herb.get_rect().has_point(pos) and GameState.drying_seconds_left(i) > 0.0:
			return i
	return -1


func _waiting_candle_at(pos: Vector2) -> int:
	for i in _candle_tables.size():
		var table := _candle_tables[i]
		var candle := table.get_node_or_null("Candle") as Control
		if candle == null or not candle.visible:
			continue
		var rect := Rect2(table.position + candle.position, candle.size)
		if rect.has_point(pos) and GameState.candle_seconds_left(i) > 0.0:
			return i
	return -1


func _waiting_recipe_at(kind: String, pos: Vector2) -> int:
	var list := _tables_for(kind)
	for i in list.size():
		var table := list[i]
		var product := table.get_node_or_null(PRODUCT_NODE) as Control
		if product == null or not product.visible:
			continue
		var rect := Rect2(table.position + product.position, product.size)
		if rect.has_point(pos) and GameState.table_recipe_seconds_left(kind, i) > 0.0:
			return i
	return -1


func _waiting_brew_at(pos: Vector2) -> int:
	for i in _tincture_tables.size():
		var table := _tincture_tables[i]
		var bottle := table.get_node_or_null("Bottle") as Control
		if bottle == null or not bottle.visible:
			continue
		var rect := Rect2(table.position + bottle.position, bottle.size)
		if rect.has_point(pos) and GameState.tincture_seconds_left(i) > 0.0:
			return i
	return -1


func _show_wait_timer(kind: String, index: int) -> void:
	_wait_kind = kind
	_wait_index = index
	_wait_timer.visible = true
	_update_wait_timer()


func _hide_wait_timer() -> void:
	_wait_kind = ""
	_wait_index = -1
	if _wait_timer != null:
		_wait_timer.visible = false


func _update_wait_timer() -> void:
	if _wait_index < 0 or _wait_timer == null:
		return
	var left := -1.0
	var total := 0.0
	var uid := str(GameState.get_workshop_pet().get("uid", ""))
	var mult := PetLevels.drying_time_mult(uid)
	var plant := ""
	if _wait_kind == "dry":
		left = GameState.drying_seconds_left(_wait_index)
		plant = str(GameState.get_drying_slot(_wait_index).get("plant_id", ""))
		total = WorkshopCatalog.drying_seconds(plant) * mult
	elif _wait_kind == "candle":
		left = GameState.candle_seconds_left(_wait_index)
		var recipe := GameState.get_candle_recipe(_wait_index)
		total = WorkshopCatalog.craft_set_seconds(recipe) * mult
	elif _recipe_tables.has(_wait_kind):
		left = GameState.table_recipe_seconds_left(_wait_kind, _wait_index)
		var made := GameState.get_table_recipe(_wait_kind, _wait_index)
		total = WorkshopStations.station(_wait_kind).craft_seconds(made) * mult
	else:
		left = GameState.tincture_seconds_left(_wait_index)
		plant = str(GameState.get_tincture_slot(_wait_index).get("plant_id", ""))
		total = WorkshopCatalog.brew_seconds(plant) * mult
	if left <= 0.0 or total <= 0.0:
		_hide_wait_timer()
		return
	_wait_timer.set_wait(left / total, format_wait(left))
	_place_wait_timer()


func _place_wait_timer() -> void:
	var anchor := Rect2()
	if _wait_kind == "dry":
		anchor = _herbs[_wait_index].get_rect()
	elif _wait_kind == "candle":
		var candle_table := _candle_tables[_wait_index]
		var candle := candle_table.get_node("Candle") as Control
		anchor = Rect2(candle_table.position + candle.position, candle.size)
	elif _recipe_tables.has(_wait_kind):
		var recipe_table := _tables_for(_wait_kind)[_wait_index]
		var product := recipe_table.get_node(PRODUCT_NODE) as Control
		anchor = Rect2(recipe_table.position + product.position, product.size)
	else:
		var table := _tincture_tables[_wait_index]
		var bottle := table.get_node("Bottle") as Control
		anchor = Rect2(table.position + bottle.position, bottle.size)
	var pos := Vector2(
		anchor.get_center().x - _wait_timer.size.x * 0.5,
		anchor.position.y - _wait_timer.size.y - 4.0
	)
	if pos.y < 0.0:
		pos.y = anchor.end.y + 4.0
	pos.x = clampf(pos.x, 4.0, maxf(4.0, size.x - _wait_timer.size.x - 4.0))
	_wait_timer.position = pos.round()


static func format_wait(seconds_left: float) -> String:
	var secs := ceili(maxf(0.0, seconds_left))
	if secs >= 60:
		return "%d:%02d" % [int(secs / 60.0), secs % 60]
	return "%ds" % secs


## Small bar that shows how much of a drying or brew timer is left.
class WaitChip:
	extends Control

	var fraction := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = Vector2(112, 32)
		var label := Label.new()
		label.name = "Time"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ForestTopHud.style_cream_label(label)
		label.add_theme_font_size_override("font_size", 14)
		label.position = Vector2.ZERO
		label.size = size
		add_child(label)

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			accept_event()

	func set_wait(amount: float, caption: String) -> void:
		fraction = clampf(amount, 0.0, 1.0)
		var label := get_node("Time") as Label
		label.text = caption
		label.size = size
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color8(51, 47, 6))
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.96, 0.96, 0.87), false, 2.0)
		var bar := Rect2(Vector2(8, 10), Vector2(size.x - 16, 12))
		draw_rect(bar, Color(0.12, 0.07, 0.03))
		var fill_w := floorf(bar.size.x * fraction)
		if fill_w > 0.0:
			draw_rect(Rect2(bar.position, Vector2(fill_w, bar.size.y)), Color8(164, 193, 107))
