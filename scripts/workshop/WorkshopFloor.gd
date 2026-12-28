class_name WorkshopFloor
extends Control
## Workshop play area: drying racks with herbs hanging on them,
## tea pots, candle pots, ovens, and one list of tables per recipe station
## (WorkshopStations: jars, baths, incense, oils, poultices, jewelry), all on one grid
## that fills the floor. Cells sit flush. Empty cells are the pet's paths, and the
## pet works a table from any of the eight cells around it. Tapping a table
## opens a square menu in the middle of the screen, with the station name, a
## recipe square for each hook or table, and that slot's status. The crafter
## only makes what that hook or table was given, once the bag has the
## ingredients. Tapping a herb, bottle, candle,
## or recipe that is still waiting shows how long it has left.
##
## Slot contents live in GameState.drying_slots, so time keeps passing while
## this screen is closed (IdleSim finishes and hangs the next ones).

signal pet_tapped(pet: ScriptedPet)
signal assignment_requested(kind: String, slot: int)
signal ingredient_requested(kind: String, slot: int, index: int, slot_type: String)
signal recipes_requested(kind: String)
signal guide_recipe_requested(recipe_id: String)
signal focus_changed(kind: String, index: int)
signal move_changed(active: bool)
signal items_changed

enum Phase { IDLE, WALKING, WORKING }
enum Task { NONE, HANG, COLLECT, BREW, BOTTLE, POUR, LIFT, SEAL, CLAIM }

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")
const DRY_TEX := preload("res://assets/workshop/table_dry.png")
const TEA_TEX := preload("res://assets/workshop/table_tea.png")
const CANDLE_STATION_TEX := preload("res://assets/workshop/table_candle.png")
const OVEN_TEX := preload("res://assets/workshop/table_oven.png")
const OIL_TEX := preload("res://assets/workshop/table_oil.png")
const RUNE_TEX := preload("res://assets/workshop/table_rune.png")
const SMUDGE_TEX := preload("res://assets/workshop/table_smudge.png")
const SMELTER_TEX := preload("res://assets/workshop/table_smelter.png")
const POULTICE_TEX := preload("res://assets/workshop/table_poultice.png")
const BATH_TEX := preload("res://assets/workshop/table_bath.png")
## Gap kept inside a grid cell so neighboring station art does not touch.
const STATION_INSET := 2.0

const MIN_TABLE_SCALE := 2.0
const MAX_TABLE_SCALE := 4.0
## Dried herbs shrink to DRIED_FRACTION of the hanging size.
const DRIED_FRACTION := 0.72
## A station with a craft still running slowly grows and shrinks.
const WORK_PULSE_SECONDS := 4.0
const WORK_PULSE_AMOUNT := 0.06
const DRIED_TINT := Color(0.45, 0.26, 0.12)
## The item a recipe table is making sits on it in this child.
const PRODUCT_NODE := "Product"
const ROPE_COLOR := Color8(51, 47, 6)
const ROPE_THICKNESS := 4.0
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
## Taking a finished herb down, or picking up a finished bottle.
const WORK_SECONDS := 0.6
const THINK_SECONDS := 0.35
const MENU_SIZE := 300.0
const MENU_DIM := HomeMenuOverlay.MENU_DIM
const CHIP_SIZE := Vector2(112, 112)
const CHIP_ICON := 40.0
const CHIP_NAME_FONT := 13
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
## Queue entry the pet is walking to or working on.
var _queued_task: Dictionary = {}
var _timer := 0.0
var _think_left := 0.0
## "dry", "brew", "candle", or a recipe station kind while the wait bar is open.
var _wait_kind := ""
var _wait_index := -1
var _wait_timer: WaitChip
## Which table's menu is showing. Kind is one of WorkshopStations.all_kinds().
var _focus_kind := ""
var _focus_table := -1
var _menu_dim: ColorRect
var _menu_panel: Panel
var _menu_title: Label
var _menu_alert: Label
var _chip_panels: Array[Panel] = []
var _status_labels: Array[Label] = []
var _table_panel: WorkshopTablePanel
var _mismatch: Label
var _mismatch_tween: Tween
var _move_kind := ""
var _move_index := -1
## While true, tapping a table starts a move instead of its recipe squares.
var _edit_mode := false
var _dots: Array[Button] = []
var _pulse := 0.0
var _grid_origin := Vector2.ZERO
var _cell_step := Vector2.ZERO
var _table_size := Vector2.ZERO
## Path cell the pet is walking to for the current task. (-1, -1) when none.
var _stand_cell := Vector2i(-1, -1)
## Each crafter's saved work state.
var _runners: Array[Dictionary] = []
var _runner_index := -1
## Crescent per table, keyed by station kind. Shown while a crafter works that table.
var _moons: Dictionary = {}
const WALK_DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const REACH_DIRS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]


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
	if _runners.is_empty():
		return null
	return _runners[0]["pet"] as ScriptedPet


func get_pets() -> Array[ScriptedPet]:
	var out: Array[ScriptedPet] = []
	for runner in _runners:
		out.append(runner["pet"] as ScriptedPet)
	return out


func set_pet(entry: Dictionary) -> void:
	sync_pets([entry] if not entry.is_empty() else [])


func sync_pets(entries: Array) -> void:
	var want: Dictionary = {}
	for entry in entries:
		if entry is Dictionary:
			want[str((entry as Dictionary).get("uid", ""))] = entry
	for i in range(_runners.size() - 1, -1, -1):
		if want.has(str(_runners[i]["uid"])):
			continue
		var pet := _runners[i]["pet"] as ScriptedPet
		if pet != null:
			pet.queue_free()
		_runners.remove_at(i)
	for uid in want:
		if _has_runner(str(uid)):
			continue
		_runners.append(_make_runner(want[uid]))
	_pet = get_pet()


func _has_runner(uid: String) -> bool:
	for runner in _runners:
		if str(runner["uid"]) == uid:
			return true
	return false


func _make_runner(entry: Dictionary) -> Dictionary:
	var pet := ScriptedPet.new()
	pet.name = "Pet"
	_pet_layer.add_child(pet)
	pet.scale = Vector2(PET_SCALE, PET_SCALE)
	var spot := idle_spot() + Vector2(float(_runners.size()) * 18.0, 0.0)
	pet.setup(
		str(entry.get("type", "")),
		spot,
		str(entry.get("name", "")),
		str(entry.get("uid", ""))
	)
	pet.set_hat(str(entry.get("hat", "")))
	return {
		"pet": pet,
		"uid": str(entry.get("uid", "")),
		"phase": Phase.IDLE,
		"task": Task.NONE,
		"task_slot": -1,
		"task_plant": "",
		"task_kind": "",
		"queued_task": {},
		"timer": 0.0,
		"think_left": 0.0,
		"stand_cell": Vector2i(-1, -1),
	}


func _load_runner(index: int) -> void:
	_runner_index = index
	var runner := _runners[index]
	_pet = runner["pet"] as ScriptedPet
	_phase = int(runner["phase"]) as Phase
	_task = int(runner["task"]) as Task
	_task_slot = int(runner["task_slot"])
	_task_plant = str(runner["task_plant"])
	_task_kind = str(runner["task_kind"])
	_queued_task = runner["queued_task"]
	_timer = float(runner["timer"])
	_think_left = float(runner["think_left"])
	_stand_cell = runner["stand_cell"]


func _store_runner() -> void:
	if _runner_index < 0 or _runner_index >= _runners.size():
		return
	var runner := _runners[_runner_index]
	runner["phase"] = _phase
	runner["task"] = _task
	runner["task_slot"] = _task_slot
	runner["task_plant"] = _task_plant
	runner["task_kind"] = _task_kind
	runner["queued_task"] = _queued_task
	runner["timer"] = _timer
	runner["think_left"] = _think_left
	runner["stand_cell"] = _stand_cell


func idle_spot() -> Vector2:
	if _cell_step == Vector2.ZERO:
		return _area().get_center()
	var cell := _idle_cell()
	if cell.x < 0:
		return _area().get_center()
	return _cell_center_at(cell)


## --- Layout ----------------------------------------------------------------------


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _measure_grid() -> void:
	var area := _area()
	if area.size.x < 1.0 or area.size.y < 1.0:
		return
	var cols := float(WorkshopCatalog.GRID_COLUMNS)
	var rows := float(WorkshopCatalog.GRID_ROWS)
	_cell_step = Vector2(area.size.x / cols, area.size.y / rows)
	_grid_origin = area.position
	var art := float(TABLE_TEX.get_width())
	var fit := floorf(minf(_cell_step.x, _cell_step.y) / art)
	var table_scale := clampf(fit, MIN_TABLE_SCALE, MAX_TABLE_SCALE)
	if TABLE_TEX.get_width() * table_scale > minf(_cell_step.x, _cell_step.y):
		table_scale = maxf(1.0, fit)
	_table_size = TABLE_TEX.get_size() * table_scale


func _cell_table_pos(cell: int, table_size: Vector2 = Vector2.ZERO) -> Vector2:
	var drawn := table_size if table_size != Vector2.ZERO else _table_size
	return (_cell_origin(cell) + (_cell_step - drawn) * 0.5).round()


## Station art for `kind`. Drying, tea, candle, oven, oil, rune, incense,
## smelting, poultice, and bath tables have their own pictures. Every other
## table still uses the shared square.
static func table_texture(kind: String) -> Texture2D:
	match kind:
		"dry":
			return DRY_TEX
		"tincture":
			return TEA_TEX
		"candle":
			return CANDLE_STATION_TEX
		"oven":
			return OVEN_TEX
		"oil":
			return OIL_TEX
		"rune":
			return RUNE_TEX
		"smudge":
			return SMUDGE_TEX
		"smelter":
			return SMELTER_TEX
		"poultice":
			return POULTICE_TEX
		"bath":
			return BATH_TEX
		_:
			return TABLE_TEX


static func uses_station_art(kind: String) -> bool:
	return kind in ["dry", "tincture", "candle", "oven", "oil", "rune", "smudge", "smelter", "poultice", "bath"]


## Drawn size of one table of `kind`, fitted inside its grid cell.
func _size_for_kind(kind: String) -> Vector2:
	if not uses_station_art(kind):
		return _table_size
	var tex := table_texture(kind)
	var fit := minf(
		(_cell_step.x - STATION_INSET * 2.0) / float(tex.get_width()),
		(_cell_step.y - STATION_INSET * 2.0) / float(tex.get_height())
	)
	return (tex.get_size() * fit).round()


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
	_sync_work_moons()
	if _edit_mode:
		_show_edit_dots()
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
	_fit_moons(kind, count)


func _place_kind(list: Array[TextureRect], kind: String) -> void:
	for i in list.size():
		var table := list[i]
		var cell := GameState.get_workshop_cell(kind, i)
		var drawn := _size_for_kind(kind)
		table.size = drawn
		table.position = _cell_table_pos(cell, drawn)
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
				rope.visible = false
			continue
		var topper := table.get_node(topper_name) as TextureRect
		## Station art already shows the work, so the item sits on the open part
		## of the tea pot, candle table, or oven door. Other tables keep the item centered.
		var fraction := 0.42 if kind == "tincture" else 0.46
		var offset := Vector2.ZERO
		if kind == "tincture":
			fraction = 0.40
			offset = Vector2(0.0, drawn.y * 0.28)
		elif kind == "candle":
			fraction = 0.46
			offset = Vector2(drawn.x * 0.22, drawn.y * 0.16)
		elif kind == "oven":
			fraction = 0.44
			offset = Vector2(0.0, drawn.y * 0.20)
		topper.size = (drawn * fraction).round()
		topper.position = ((drawn - topper.size) * 0.5 + offset).round()


func _place_herbs() -> void:
	for slot in _herbs.size():
		_layout_herb(slot)


## Each herb hangs from the drying rack's top bar, one in each half.
func _layout_herb(slot: int) -> void:
	var table_index := int(float(slot) / float(WorkshopCatalog.SLOTS_PER_TABLE))
	if table_index < 0 or table_index >= _tables.size() or slot >= _herbs.size():
		return
	var herb := _herbs[slot]
	var rect := _tables[table_index].get_rect()
	var side := slot % WorkshopCatalog.SLOTS_PER_TABLE
	var dried := GameState.drying_ready_at(slot, Time.get_unix_time_from_system())
	## Posts take the outer edges of the rack art, so each herb stays in its half
	## of the open span and hangs from the top bar. Plant icons are tall, so
	## the herb keeps that shape instead of shrinking into a square.
	var post_inset := rect.size.x * 0.14
	var inner := rect.size.x - post_inset * 2.0
	var aspect := 0.4
	if herb.texture != null and herb.texture.get_height() > 0:
		aspect = float(herb.texture.get_width()) / float(herb.texture.get_height())
	var herb_h := rect.size.y * 0.92
	if dried:
		herb_h *= DRIED_FRACTION
	var herb_w := herb_h * aspect
	var max_w := inner * 0.5
	if herb_w > max_w and aspect > 0.0:
		herb_w = max_w
		herb_h = herb_w / aspect
	herb.size = Vector2(herb_w, herb_h).round()
	var center_x := rect.position.x + post_inset + (float(side) + 0.5) * (inner * 0.5)
	## Top bar ends about 8/89 down the rack art.
	var bar_y := rect.position.y + rect.size.y * (8.0 / 89.0)
	herb.position = Vector2(center_x - herb.size.x * 0.5, bar_y).round()


func _on_workshop_tables_changed() -> void:
	if is_moving() and _move_index >= GameState.get_workshop_table_count(_move_kind):
		cancel_move()
	if not _focus_kind.is_empty() and _focus_table >= GameState.get_workshop_table_count(_focus_kind):
		_hide_focus()
	layout_station()


func _make_table(index: int, kind: String) -> TextureRect:
	var table := TextureRect.new()
	table.name = "%s_%d" % [kind.capitalize(), index]
	table.texture = table_texture(kind)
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
		table.add_child(_make_topper("Bottle"))
	elif kind == "candle":
		table.add_child(_make_topper("Candle"))
	elif WorkshopStations.is_recipe_kind(kind):
		if not uses_station_art(kind):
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
		_layout_herb(i)


## --- Pet loop --------------------------------------------------------------------


func _refresh_bottles() -> void:
	for i in _tincture_tables.size():
		var bottle := _tincture_tables[i].get_node("Bottle") as TextureRect
		var plant := str(GameState.get_tincture_slot(i).get("plant_id", ""))
		if plant.is_empty():
			bottle.visible = false
			bottle.texture = null
			continue
		var tex := ItemCatalog.get_icon(DyeCatalog.output_id(plant))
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
	if not _focus_kind.is_empty():
		_fill_chips()
	_pulse_working_stations()
	_update_wait_timer()
	for i in _runners.size():
		_load_runner(i)
		_tick_crafter(delta)
		_store_runner()
	_runner_index = -1
	_pet = get_pet()
	_sync_work_moons()


func _tick_crafter(delta: float) -> void:
	if _pet == null:
		return
	_pull_onto_grid()
	match _phase:
		Phase.IDLE:
			_think_left -= delta
			if _think_left <= 0.0:
				_think_left = THINK_SECONDS
				if _pick_task():
					return
			var idle_from := _pet.position
			if _walk_toward_cell(_idle_cell(), delta):
				_pet.stand()
			elif _pet.position.distance_squared_to(idle_from) > 0.01:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WALKING:
			var stand := _locked_stand_cell()
			if stand.x < 0:
				_drop_task()
				return
			var walk_from := _pet.position
			if _walk_toward_cell(stand, delta):
				_pet.face(_facing_toward_table())
				_pet.stand()
				_phase = Phase.WORKING
				_timer = _work_seconds()
			elif _pet.position.distance_squared_to(walk_from) > 0.01:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WORKING:
			GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_WORKSHOP, delta)
			_timer -= delta
			if _timer <= 0.0:
				_finish_work()


func _work_seconds() -> float:
	var seconds := WORK_SECONDS
	if _task == Task.HANG:
		seconds = WorkshopCatalog.HANG_WORK_SECONDS
	elif _task == Task.BREW:
		seconds = WorkshopCatalog.brew_setup_seconds(_task_plant)
	elif _task == Task.POUR:
		seconds = WorkshopCatalog.craft_setup_seconds(_task_plant)
	elif _task == Task.SEAL:
		seconds = WorkshopStations.station(_task_kind).setup_seconds(_task_plant)
	var uid := _pet.pet_uid if _pet != null else ""
	return seconds * PetLevels.workshop_time_mult(uid)


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid)


func _pick_task() -> bool:
	var now := Time.get_unix_time_from_system()
	GameState.refresh_workshop_tasks(now)
	for task in GameState.workshop_tasks:
		if not GameState.workshop_task_is_ready(task, now):
			continue
		if _task_claimed(task):
			continue
		var kind := str(task.get("kind", ""))
		var slot := int(task.get("slot", -1))
		var table := slot
		if kind == "dry":
			table = int(float(slot) / float(WorkshopCatalog.SLOTS_PER_TABLE))
		if not _table_reachable(kind, table):
			continue
		var mapped := _task_from_workshop_entry(task)
		if mapped == Task.NONE:
			continue
		var recipe := ""
		if str(task.get("action", "")) == "start":
			recipe = GameState.get_craft_assignment(kind, slot)
		var station_kind := kind if WorkshopStations.is_recipe_kind(kind) else ""
		if _begin_task(mapped, slot, recipe, station_kind):
			_queued_task = task.duplicate()
			return true
	return false


func _task_claimed(task: Dictionary) -> bool:
	var kind := str(task.get("kind", ""))
	var slot := int(task.get("slot", -1))
	var action := str(task.get("action", ""))
	for i in _runners.size():
		if i == _runner_index:
			continue
		var queued: Dictionary = _runners[i].get("queued_task", {})
		if str(queued.get("kind", "")) == kind and int(queued.get("slot", -1)) == slot and str(queued.get("action", "")) == action:
			return true
	return false


func _task_from_workshop_entry(task: Dictionary) -> Task:
	var kind := str(task.get("kind", ""))
	var collect := str(task.get("action", "")) == "collect"
	match kind:
		"dry":
			return Task.COLLECT if collect else Task.HANG
		"tincture":
			return Task.BOTTLE if collect else Task.BREW
		"candle":
			return Task.LIFT if collect else Task.POUR
		_:
			if WorkshopStations.is_recipe_kind(kind):
				return Task.CLAIM if collect else Task.SEAL
	return Task.NONE


func _begin_task(kind: Task, slot: int, plant: String, station_kind := "") -> bool:
	var table_cell := _table_cell_for(kind, slot, station_kind)
	var stand := _best_stand_cell(table_cell)
	if stand.x < 0:
		return false
	_task = kind
	_task_slot = slot
	_task_plant = plant
	_task_kind = station_kind
	_stand_cell = stand
	_phase = Phase.WALKING
	return true


func _drop_task() -> void:
	_task = Task.NONE
	_task_slot = -1
	_task_plant = ""
	_task_kind = ""
	_queued_task = {}
	_stand_cell = Vector2i(-1, -1)
	_phase = Phase.IDLE
	_think_left = 0.0


func _facing_toward_table() -> float:
	return signf(_task_table_center().x - _pet.position.x)


## --- Paths (empty cells) ------------------------------------------------------


func _cell_origin(cell: int) -> Vector2:
	return _grid_origin + Vector2(_coords(cell)) * _cell_step


func _cell_center_at(cell: Vector2i) -> Vector2:
	return _grid_origin + (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_step


func _coords(cell: int) -> Vector2i:
	var rows := WorkshopCatalog.GRID_ROWS
	return Vector2i(floori(float(cell) / float(rows)), cell % rows)


func _index_of(cell: Vector2i) -> int:
	return cell.x * WorkshopCatalog.GRID_ROWS + cell.y


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 \
		and cell.x < WorkshopCatalog.GRID_COLUMNS \
		and cell.y < WorkshopCatalog.GRID_ROWS


func _pet_cell() -> Vector2i:
	if _pet == null or _cell_step.x <= 0.0 or _cell_step.y <= 0.0:
		return Vector2i(-1, -1)
	var local := _pet.position - _grid_origin
	return Vector2i(floori(local.x / _cell_step.x), floori(local.y / _cell_step.y))


func _occupied() -> Dictionary:
	var used := {}
	for kind in WorkshopStations.all_kinds():
		var count := GameState.get_workshop_table_count(kind)
		for i in count:
			var cell := GameState.get_workshop_cell(kind, i)
			if cell >= 0:
				used[cell] = true
	return used


func _idle_cell() -> Vector2i:
	var here := _pet_cell()
	var blocked := _occupied()
	if _in_bounds(here) and not blocked.has(_index_of(here)):
		return here
	var from := _pet.position if _pet != null else _area().get_center()
	return _nearest_open_point(from, blocked)


func _nearest_open_point(from: Vector2, blocked: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist := INF
	for i in WorkshopCatalog.GRID_COUNT:
		if blocked.has(i):
			continue
		var dist := _cell_center_at(_coords(i)).distance_squared_to(from)
		if dist < best_dist:
			best_dist = dist
			best = _coords(i)
	return best


## Snaps a pet that is outside the grid (the old spot below it) onto a path cell.
func _pull_onto_grid() -> void:
	if _pet == null or _in_bounds(_pet_cell()):
		return
	var open := _nearest_open_point(_pet.position, _occupied())
	if open.x >= 0:
		_pet.position = _cell_center_at(open)


func _table_center(kind: String, index: int) -> Vector2:
	var cell := GameState.get_workshop_cell(kind, index)
	if cell < 0 or _cell_step == Vector2.ZERO:
		return _area().get_center()
	return _cell_center_at(_coords(cell))


func _table_cell_for(task: Task, slot: int, station_kind: String) -> int:
	var kind := "dry"
	var index := slot
	if task == Task.BREW or task == Task.BOTTLE:
		kind = "tincture"
	elif task == Task.POUR or task == Task.LIFT:
		kind = "candle"
	elif task == Task.SEAL or task == Task.CLAIM:
		kind = station_kind
	else:
		index = int(float(slot) / float(WorkshopCatalog.SLOTS_PER_TABLE))
	return GameState.get_workshop_cell(kind, index)


func _task_table_center() -> Vector2:
	var cell := _table_cell_for(_task, _task_slot, _task_kind)
	if cell < 0 or _cell_step == Vector2.ZERO:
		return _pet.position
	return _cell_center_at(_coords(cell))


func _table_reachable(kind: String, index: int) -> bool:
	return _best_stand_cell(GameState.get_workshop_cell(kind, index)).x >= 0


## Nearest empty cell in the eight around `table_cell` that a path can reach.
func _best_stand_cell(table_cell: int) -> Vector2i:
	if table_cell < 0:
		return Vector2i(-1, -1)
	var table := _coords(table_cell)
	var dist := _distances(_pet_cell())
	var blocked := _occupied()
	var best := Vector2i(-1, -1)
	var best_cost := 999999
	for dir in REACH_DIRS:
		var neighbor := table + dir
		if not _in_bounds(neighbor):
			continue
		var index := _index_of(neighbor)
		if blocked.has(index) or dist[index] < 0:
			continue
		if dist[index] < best_cost:
			best_cost = dist[index]
			best = neighbor
	return best


func _locked_stand_cell() -> Vector2i:
	if _stand_still_valid(_stand_cell):
		return _stand_cell
	_stand_cell = _best_stand_cell(_table_cell_for(_task, _task_slot, _task_kind))
	return _stand_cell


func _stand_still_valid(cell: Vector2i) -> bool:
	if not _in_bounds(cell) or _occupied().has(_index_of(cell)):
		return false
	var table := _coords(_table_cell_for(_task, _task_slot, _task_kind))
	var delta := (cell - table).abs()
	if maxi(delta.x, delta.y) != 1:
		return false
	return _distances(_pet_cell())[_index_of(cell)] >= 0


## Steps from `start` through empty cells. The cell the pet is already on can
## be a table (a table was just placed there); the first step off it may be
## diagonal so it can still leave.
func _distances(start: Vector2i) -> Array[int]:
	var dist: Array[int] = []
	dist.resize(WorkshopCatalog.GRID_COUNT)
	dist.fill(-1)
	if not _in_bounds(start):
		return dist
	var blocked := _occupied()
	var start_i := _index_of(start)
	dist[start_i] = 0
	var queue: Array[int] = [start_i]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var pos := _coords(cur)
		var dirs := REACH_DIRS if cur == start_i and blocked.has(start_i) else WALK_DIRS
		for dir in dirs:
			var nxt := pos + dir
			if not _in_bounds(nxt):
				continue
			var ni := _index_of(nxt)
			if dist[ni] >= 0 or blocked.has(ni):
				continue
			dist[ni] = dist[cur] + 1
			queue.append(ni)
	return dist


func _next_step(start: Vector2i, goal: Vector2i) -> Vector2i:
	if not _in_bounds(start) or not _in_bounds(goal) or start == goal:
		return goal if start == goal else Vector2i(-1, -1)
	var dist := _distances(start)
	if dist[_index_of(goal)] < 0:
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
	var want := dist[_index_of(pos)] - 1
	for dir in dirs:
		var prev := pos + dir
		if _in_bounds(prev) and dist[_index_of(prev)] == want:
			return prev
	return Vector2i(-1, -1)


## Walks along empty cells toward `cell`. True once the pet is standing on its center.
func _walk_toward_cell(cell: Vector2i, delta: float) -> bool:
	if not _in_bounds(cell):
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


func _finish_work() -> void:
	var produced := _produced_item_id()
	var before := GameState.count_item(produced) if not produced.is_empty() else 0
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
	if changed and not _queued_task.is_empty():
		GameState.complete_workshop_task(_queued_task)
	_task = Task.NONE
	_task_slot = -1
	_task_plant = ""
	_task_kind = ""
	_queued_task = {}
	_stand_cell = Vector2i(-1, -1)
	_phase = Phase.IDLE
	_think_left = 0.0
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()
	_refresh_recipe_tables()
	if changed:
		items_changed.emit()
		if not produced.is_empty():
			PickupPopup.spawn(self, produced, center, maxi(1, GameState.count_item(produced) - before), 0, 9)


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
			return DyeCatalog.output_id(brew)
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


func focused_kind() -> String:
	return _focus_kind


func focused_table() -> int:
	return _focus_table


## Puts the table menu back after a page that covered it.
func reopen_focus(kind: String, table: int) -> void:
	if kind.is_empty() or table < 0:
		return
	_show_focus(kind, table)


## Tables of `kind` (one of WorkshopStations.all_kinds()), in grid order.
func tables_of(kind: String) -> Array[TextureRect]:
	return _tables_for(kind)


## The first recipe square while a `kind` table's menu is up, else null.
func shown_chip(kind: String) -> Control:
	if _focus_kind != kind:
		return null
	if _table_panel != null and _table_panel.visible:
		return _table_panel.first_square()
	return null


func refresh_assignment_chips() -> void:
	if _focus_kind.is_empty():
		return
	_fill_chips()


func _build_chips() -> void:
	_mismatch = Label.new()
	_mismatch.name = "TryDifferent"
	_mismatch.text = "Try different ingredients"
	_mismatch.visible = false
	_mismatch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mismatch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mismatch.add_theme_font_size_override("font_size", 18)
	_mismatch.add_theme_color_override("font_color", Color(0.86, 0.12, 0.1))
	_mismatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mismatch.z_index = 22
	add_child(_mismatch)

	_table_panel = WorkshopTablePanel.new()
	_table_panel.name = "TableMenu"
	_table_panel.visible = false
	_table_panel.z_index = 21
	_table_panel.ingredient_requested.connect(func(kind: String, slot: int, index: int, slot_type: String) -> void:
		ingredient_requested.emit(kind, slot, index, slot_type)
	)
	_table_panel.recipes_requested.connect(func(kind: String) -> void:
		recipes_requested.emit(kind)
	)
	_table_panel.guide_recipe_requested.connect(func(recipe_id: String) -> void:
		guide_recipe_requested.emit(recipe_id)
	)
	_table_panel.mismatch.connect(_show_mismatch)
	_table_panel.close_requested.connect(_hide_focus)
	add_child(_table_panel)

	_menu_dim = ColorRect.new()
	_menu_dim.name = "TableMenuDim"
	_menu_dim.color = MENU_DIM
	_menu_dim.visible = false
	_menu_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_dim.z_index = 20
	_menu_dim.gui_input.connect(_on_menu_dim_input)
	add_child(_menu_dim)

	_menu_panel = Panel.new()
	_menu_panel.name = "TableMenu"
	_menu_panel.visible = false
	_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_panel.z_index = 21
	_menu_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_menu_panel.add_theme_stylebox_override("panel", MiniGameTheme.paper_menu_style())
	add_child(_menu_panel)

	_menu_title = Label.new()
	_menu_title.name = "StationName"
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_menu_title.add_theme_font_size_override("font_size", 22)
	_menu_title.add_theme_color_override("font_color", CHIP_INK)
	_menu_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel.add_child(_menu_title)

	_menu_alert = Label.new()
	_menu_alert.name = "UnreachableAlert"
	_menu_alert.text = "station unreachable"
	_menu_alert.visible = false
	_menu_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_alert.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_menu_alert.add_theme_font_size_override("font_size", 16)
	_menu_alert.add_theme_color_override("font_color", Color(0.78, 0.12, 0.1))
	_menu_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_panel.add_child(_menu_alert)

	for i in 2:
		var panel := Panel.new()
		panel.name = "AssignmentChip%d" % i
		panel.visible = false
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.size = CHIP_SIZE
		panel.custom_minimum_size = CHIP_SIZE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1.0, 0.97, 0.88)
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
		name_label.position = Vector2(6, 6 + CHIP_ICON + 2)
		name_label.size = Vector2(CHIP_SIZE.x - 12, CHIP_SIZE.y - name_label.position.y - 6)
		panel.add_child(name_label)
		_menu_panel.add_child(panel)
		_chip_panels.append(panel)

		var status := Label.new()
		status.name = "Status%d" % i
		status.visible = false
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.add_theme_font_size_override("font_size", 16)
		status.add_theme_color_override("font_color", CHIP_INK)
		status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_panel.add_child(status)
		_status_labels.append(status)


func _show_focus(kind: String, table: int) -> void:
	if is_moving():
		return
	var changed := _focus_kind != kind or _focus_table != table
	_focus_kind = kind
	_focus_table = table
	_fill_chips()
	_place_chips()
	if _menu_dim != null:
		move_child(_menu_dim, get_child_count() - 1)
	## The dim is moved last so it covers the floor. The menu has to sit after
	## it, or a click on a menu button lands on the dim and closes the menu.
	if _table_panel != null:
		move_child(_table_panel, get_child_count() - 1)
	if _menu_panel != null:
		move_child(_menu_panel, get_child_count() - 1)
	if _mismatch != null:
		move_child(_mismatch, get_child_count() - 1)
	if changed:
		focus_changed.emit(kind, table)


func _hide_focus() -> void:
	var had := not _focus_kind.is_empty()
	_focus_kind = ""
	_focus_table = -1
	if _menu_dim != null:
		_menu_dim.visible = false
	if _menu_panel != null:
		_menu_panel.visible = false
	if _table_panel != null:
		_table_panel.visible = false
	if _mismatch != null:
		_mismatch.visible = false
	if _menu_alert != null:
		_menu_alert.visible = false
	for panel in _chip_panels:
		panel.visible = false
	for status in _status_labels:
		status.visible = false
	if had:
		focus_changed.emit("", -1)


func is_moving() -> bool:
	return not _move_kind.is_empty()


func moving_kind() -> String:
	return _move_kind


func moving_index() -> int:
	return _move_index


func set_edit_mode(on: bool) -> void:
	_edit_mode = on
	_hide_wait_timer()
	_hide_focus()
	if is_moving():
		cancel_move()
	elif on:
		_show_edit_dots()
	else:
		_hide_edit_dots()


func begin_move() -> void:
	if _focus_kind.is_empty() or _focus_table < 0:
		return
	_move_kind = _focus_kind
	_move_index = _focus_table
	_hide_focus()
	_show_edit_dots()
	move_changed.emit(true)


func cancel_move() -> void:
	if _move_kind.is_empty():
		return
	_move_kind = ""
	_move_index = -1
	layout_station()
	if _edit_mode:
		_show_edit_dots()
	else:
		_hide_edit_dots()
	move_changed.emit(false)


## Yellow dots stay up for the whole of edit mode. The table being moved
## hides the dot on its own cell so the shake is visible.
func _show_edit_dots() -> void:
	_place_dots()
	var here := -1
	if is_moving():
		here = GameState.get_workshop_cell(_move_kind, _move_index)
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
	for i in WorkshopCatalog.GRID_COUNT:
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
		var center := _cell_origin(i) + _cell_step * 0.5
		dot.position = (center - dot.size * 0.5).round()


func _on_dot_pressed(cell: int) -> void:
	if not _edit_mode:
		return
	if not is_moving():
		_select_table_at_cell(cell)
		return
	var current := GameState.get_workshop_cell(_move_kind, _move_index)
	if cell == current:
		cancel_move()
		return
	GameState.move_workshop_table(_move_kind, _move_index, cell)
	cancel_move()


func _select_table_at_cell(cell: int) -> void:
	for kind in WorkshopStations.all_kinds():
		for i in GameState.get_workshop_table_count(kind):
			if GameState.get_workshop_cell(kind, i) == cell:
				_focus_kind = kind
				_focus_table = i
				begin_move()
				return


func _fit_moons(kind: String, count: int) -> void:
	var moons: Array = _moons.get(kind, [])
	while moons.size() < count:
		var moon := WorkMoon.new()
		moon.name = "WorkMoon_%s_%d" % [kind, moons.size()]
		add_child(moon)
		moons.append(moon)
	while moons.size() > count:
		var moon: WorkMoon = moons.pop_back()
		moon.queue_free()
	_moons[kind] = moons


## Crescent on a table only while a crafter is working that table.
func _sync_work_moons() -> void:
	for kind in WorkshopStations.all_kinds():
		var tables := _tables_for(kind)
		var moons: Array = _moons.get(kind, [])
		for i in moons.size():
			var moon := moons[i] as WorkMoon
			if moon == null or i >= tables.size() or not _table_worked(kind, i):
				if moon != null:
					moon.hide_moon()
				continue
			moon.show_on(_visual_rect(tables[i]))


func _table_worked(kind: String, index: int) -> bool:
	for runner in _runners:
		if int(runner["phase"]) != Phase.WORKING:
			continue
		if _runner_table_kind(runner) == kind and _runner_table_index(runner) == index:
			return true
	return false


func _runner_table_kind(runner: Dictionary) -> String:
	var task := int(runner["task"])
	if task == Task.BREW or task == Task.BOTTLE:
		return "tincture"
	if task == Task.POUR or task == Task.LIFT:
		return "candle"
	if task == Task.SEAL or task == Task.CLAIM:
		return str(runner["task_kind"])
	return "dry"


func _runner_table_index(runner: Dictionary) -> int:
	var task := int(runner["task"])
	var slot := int(runner["task_slot"])
	if task == Task.HANG or task == Task.COLLECT:
		return int(float(slot) / float(WorkshopCatalog.SLOTS_PER_TABLE))
	return slot


## True while `kind` table `index` still has a craft running.
func _station_working(kind: String, index: int) -> bool:
	var now := Time.get_unix_time_from_system()
	if kind == "dry":
		for side in WorkshopCatalog.SLOTS_PER_TABLE:
			var slot := index * WorkshopCatalog.SLOTS_PER_TABLE + side
			if GameState.drying_seconds_left(slot, now) > 0.0:
				return true
		return false
	if kind == "tincture":
		return GameState.tincture_seconds_left(index, now) > 0.0
	if kind == "candle":
		return GameState.candle_seconds_left(index, now) > 0.0
	return GameState.table_recipe_seconds_left(kind, index, now) > 0.0


func _pulse_working_stations() -> void:
	var wave := sin(_pulse * TAU / WORK_PULSE_SECONDS)
	var pulse := 1.0 + wave * WORK_PULSE_AMOUNT
	_pulse_kind(_tables, "dry", pulse)
	_pulse_kind(_tincture_tables, "tincture", pulse)
	_pulse_kind(_candle_tables, "candle", pulse)
	for kind in _recipe_tables:
		_pulse_kind(_recipe_tables[kind], kind, pulse)
	_pulse_herbs()


func _pulse_kind(list: Array[TextureRect], kind: String, pulse: float) -> void:
	for i in list.size():
		var table := list[i]
		var pulse_scale := pulse if _station_working(kind, i) else 1.0
		table.pivot_offset = table.size * 0.5
		table.scale = Vector2(pulse_scale, pulse_scale)


## Herbs sit on the floor, so they follow the drying rack's pulse by hand.
func _pulse_herbs() -> void:
	for slot in _herbs.size():
		var herb := _herbs[slot]
		if not herb.visible:
			continue
		var table_index := int(float(slot) / float(WorkshopCatalog.SLOTS_PER_TABLE))
		if table_index < 0 or table_index >= _tables.size():
			continue
		var table := _tables[table_index]
		var table_scale := table.scale.x
		if is_equal_approx(table_scale, 1.0):
			continue
		var table_center := table.position + table.size * 0.5
		var herb_center := herb.position + herb.size * 0.5
		herb.size = (herb.size * table_scale).round()
		herb.position = (table_center + (herb_center - table_center) * table_scale - herb.size * 0.5).round()


## Drawn rect of a station, including its working pulse.
func _visual_rect(node: Control) -> Rect2:
	var drawn := node.size * node.scale
	var center := node.position + node.size * 0.5
	return Rect2(center - drawn * 0.5, drawn)


## Drawn rect of an item sitting on a station, including the station's pulse.
func _topper_visual_rect(table: Control, child: Control) -> Rect2:
	var local_center := child.position + child.size * 0.5
	var table_center := table.position + table.size * 0.5
	var drawn := child.size * table.scale
	var center := table_center + (local_center - table.size * 0.5) * table.scale
	return Rect2(center - drawn * 0.5, drawn)


func _shake_moving_table() -> void:
	if not is_moving():
		if _edit_mode:
			for dot in _dots:
				dot.modulate = Color.WHITE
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
	var open := not _focus_kind.is_empty() and _focus_table >= 0
	if _menu_dim != null:
		_menu_dim.visible = open
	if _table_panel != null:
		_table_panel.visible = open
		if open:
			_table_panel.show_table(_focus_kind, _focus_table)
			_table_panel.set_unreachable(get_pet() != null and not _table_reachable(_focus_kind, _focus_table))
			_place_chips()
		return
	if _menu_panel != null:
		_menu_panel.visible = open
	if _menu_title != null:
		_menu_title.text = WorkshopStations.table_name(_focus_kind) if open else ""
	if _menu_alert != null:
		_menu_alert.visible = open and get_pet() != null and not _table_reachable(_focus_kind, _focus_table)
	var count := 2 if _focus_kind == "dry" else 1
	for i in _chip_panels.size():
		var panel := _chip_panels[i]
		var status := _status_labels[i]
		var show_chip := open and i < count
		panel.visible = show_chip
		status.visible = show_chip
		if not show_chip:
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
		status.text = _slot_status(_focus_kind, slot)
		if not chosen:
			continue
		icon.texture = _assignment_icon(_focus_kind, recipe)
		name_label.text = _assignment_name(_focus_kind, recipe)
	if open:
		_place_chips()


## Finished, in progress, waiting, no recipe, or missing ingredients.
## In progress matches a craft that is actually running, which is also when
## the station pulses. A chosen recipe that has not started yet is Waiting.
func _slot_status(kind: String, slot: int) -> String:
	var now := Time.get_unix_time_from_system()
	if _slot_occupied(kind, slot):
		if _slot_seconds_left(kind, slot, now) > 0.0:
			return "In progress"
		return "Finished"
	var recipe := GameState.get_craft_assignment(kind, slot)
	if recipe.is_empty():
		return "No recipe"
	if GameState.craft_slot_can_start(kind, slot):
		return "Waiting"
	if GameState.craft_waiting_for_ingredients(kind, slot):
		return "Waiting for ingredients"
	return "Missing ingredients"


func _slot_occupied(kind: String, slot: int) -> bool:
	match kind:
		"dry":
			return not str(GameState.get_drying_slot(slot).get("plant_id", "")).is_empty()
		"tincture":
			return not str(GameState.get_tincture_slot(slot).get("plant_id", "")).is_empty()
		"candle":
			return not GameState.get_candle_recipe(slot).is_empty()
		_:
			return not GameState.get_table_recipe(kind, slot).is_empty()


## Seconds left on the craft sitting on this hook or table. The pulse uses the
## same timers, so In progress and the pulse stay together.
func _slot_seconds_left(kind: String, slot: int, at: float) -> float:
	match kind:
		"dry":
			return GameState.drying_seconds_left(slot, at)
		"tincture":
			return GameState.tincture_seconds_left(slot, at)
		"candle":
			return GameState.candle_seconds_left(slot, at)
		_:
			return GameState.table_recipe_seconds_left(kind, slot, at)


func _assignment_icon(kind: String, recipe: String) -> Texture2D:
	if kind == "tincture":
		return ItemCatalog.get_icon(DyeCatalog.output_id(recipe))
	return ItemCatalog.get_icon(recipe)


func _assignment_name(kind: String, recipe: String) -> String:
	if kind == "tincture":
		return ItemCatalog.get_display_name(DyeCatalog.output_id(recipe))
	return ItemCatalog.get_display_name(recipe)


func _place_chips() -> void:
	if _menu_dim != null:
		_menu_dim.position = Vector2.ZERO
		_menu_dim.size = size
	if _table_panel != null and _table_panel.visible:
		_table_panel.layout_panel(size)
		if _mismatch != null:
			_mismatch.position = Vector2(16, maxf(8.0, _table_panel.position.y - 28.0))
			_mismatch.size = Vector2(size.x - 32.0, 48)
		return
	if _focus_kind.is_empty() or _focus_table < 0 or _menu_panel == null:
		return
	var side := minf(MENU_SIZE, minf(size.x, size.y) - 32.0)
	_menu_panel.size = Vector2(side, side)
	_menu_panel.position = ((size - _menu_panel.size) * 0.5).round()
	_menu_title.position = Vector2(12, 14)
	_menu_title.size = Vector2(side - 24, 36)
	var alert_on := _menu_alert != null and _menu_alert.visible
	if _menu_alert != null:
		_menu_alert.position = Vector2(12, 50)
		_menu_alert.size = Vector2(side - 24, 24)
	var count := 2 if _focus_kind == "dry" else 1
	var gap := 12.0
	var total := count * CHIP_SIZE.x + (count - 1) * gap
	var left := (side - total) * 0.5
	var chip_y := 78.0 if alert_on else 68.0
	for i in count:
		var panel := _chip_panels[i]
		var status := _status_labels[i]
		var x := left + i * (CHIP_SIZE.x + gap)
		panel.position = Vector2(x, chip_y).round()
		panel.size = CHIP_SIZE
		status.position = Vector2(x - 4.0, chip_y + CHIP_SIZE.y + 10.0)
		status.size = Vector2(CHIP_SIZE.x + 8.0, 48.0)


func _show_mismatch(message: String = "Try different ingredients") -> void:
	if _mismatch == null:
		return
	_mismatch.text = message
	_mismatch.visible = true
	_mismatch.modulate = Color.WHITE
	_place_chips()
	if _mismatch_tween != null:
		_mismatch_tween.kill()
	_mismatch_tween = create_tween()
	_mismatch_tween.tween_interval(0.7)
	_mismatch_tween.tween_property(_mismatch, "modulate:a", 0.0, 0.4)
	_mismatch_tween.tween_callback(func() -> void:
		_mismatch.visible = false
		_mismatch.modulate = Color.WHITE
	)


func _on_menu_dim_input(event: InputEvent) -> void:
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = true
	elif event is InputEventScreenTouch and event.pressed:
		tap = true
	if not tap:
		return
	_menu_dim.accept_event()
	_hide_focus()


func _on_chip_input(event: InputEvent, panel: Panel) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _focus_kind.is_empty():
		return
	panel.accept_event()
	assignment_requested.emit(_focus_kind, int(panel.get_meta("slot", -1)))


func _pet_at(screen_point: Vector2) -> ScriptedPet:
	var best: ScriptedPet = null
	var best_d := INF
	for runner in _runners:
		var pet := runner["pet"] as ScriptedPet
		if pet == null or not pet.contains_screen_point(screen_point):
			continue
		var d := pet.position.distance_squared_to(screen_point)
		if d < best_d:
			best_d = d
			best = pet
	return best


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _edit_mode:
		accept_event()
		var edit_pet := _pet_at(get_global_transform_with_canvas() * button.position)
		if edit_pet != null:
			if is_moving():
				cancel_move()
			pet_tapped.emit(edit_pet)
			return
		if is_moving():
			cancel_move()
		else:
			_begin_edit_move(button.position)
		return
	var tapped := _pet_at(get_global_transform_with_canvas() * button.position)
	if tapped != null:
		_hide_wait_timer()
		accept_event()
		pet_tapped.emit(tapped)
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
			if _visual_rect(list[i]).has_point(button.position):
				accept_event()
				if GameState.workshop_station_unlocked(kind):
					_show_focus(kind, i)
				return
	for i in _candle_tables.size():
		if _visual_rect(_candle_tables[i]).has_point(button.position):
			accept_event()
			if RenownUnlocks.candle_unlocked(level):
				_show_focus("candle", i)
			return
	for i in _tincture_tables.size():
		if _visual_rect(_tincture_tables[i]).has_point(button.position):
			accept_event()
			if RenownUnlocks.tincture_unlocked(level):
				_show_focus("tincture", i)
			return
	for i in _tables.size():
		if _visual_rect(_tables[i]).has_point(button.position):
			accept_event()
			if RenownUnlocks.drying_unlocked(level):
				_show_focus("dry", i)
			return
	_hide_focus()


## In edit mode, a tap on a table starts moving that table.
func _begin_edit_move(pos: Vector2) -> void:
	var level := GameState.get_renown_level()
	for kind in _recipe_tables:
		var list: Array[TextureRect] = _recipe_tables[kind]
		for i in list.size():
			if _visual_rect(list[i]).has_point(pos) and GameState.workshop_station_unlocked(kind):
				_focus_kind = kind
				_focus_table = i
				begin_move()
				return
	for i in _candle_tables.size():
		if _visual_rect(_candle_tables[i]).has_point(pos) and RenownUnlocks.candle_unlocked(level):
			_focus_kind = "candle"
			_focus_table = i
			begin_move()
			return
	for i in _tincture_tables.size():
		if _visual_rect(_tincture_tables[i]).has_point(pos) and RenownUnlocks.tincture_unlocked(level):
			_focus_kind = "tincture"
			_focus_table = i
			begin_move()
			return
	for i in _tables.size():
		if _visual_rect(_tables[i]).has_point(pos) and RenownUnlocks.drying_unlocked(level):
			_focus_kind = "dry"
			_focus_table = i
			begin_move()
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
		var rect := _topper_visual_rect(table, candle)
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
		var rect := _topper_visual_rect(table, product)
		if rect.has_point(pos) and GameState.table_recipe_seconds_left(kind, i) > 0.0:
			return i
	return -1


func _waiting_brew_at(pos: Vector2) -> int:
	for i in _tincture_tables.size():
		var table := _tincture_tables[i]
		var bottle := table.get_node_or_null("Bottle") as Control
		if bottle == null or not bottle.visible:
			continue
		var rect := _topper_visual_rect(table, bottle)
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
	var plant := ""
	if _wait_kind == "dry":
		left = GameState.drying_seconds_left(_wait_index)
		plant = str(GameState.get_drying_slot(_wait_index).get("plant_id", ""))
		total = GameState.workshop_craft_seconds("dry", _wait_index, WorkshopCatalog.drying_seconds(plant), GameState.get_drying_slot(_wait_index))
	elif _wait_kind == "candle":
		left = GameState.candle_seconds_left(_wait_index)
		var recipe := GameState.get_candle_recipe(_wait_index)
		total = GameState.workshop_craft_seconds("candle", _wait_index, WorkshopCatalog.craft_set_seconds(recipe), GameState.get_candle_slot(_wait_index))
	elif _recipe_tables.has(_wait_kind):
		left = GameState.table_recipe_seconds_left(_wait_kind, _wait_index)
		var made := GameState.get_table_recipe(_wait_kind, _wait_index)
		total = GameState.workshop_craft_seconds(_wait_kind, _wait_index, WorkshopStations.station(_wait_kind).craft_seconds(made), GameState.get_recipe_slot(_wait_kind, _wait_index))
	else:
		left = GameState.tincture_seconds_left(_wait_index)
		plant = str(GameState.get_tincture_slot(_wait_index).get("plant_id", ""))
		total = GameState.workshop_craft_seconds("tincture", _wait_index, WorkshopCatalog.brew_seconds(plant), GameState.get_tincture_slot(_wait_index))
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
		anchor = _topper_visual_rect(candle_table, candle)
	elif _recipe_tables.has(_wait_kind):
		var recipe_table := _tables_for(_wait_kind)[_wait_index]
		var product := recipe_table.get_node(PRODUCT_NODE) as Control
		anchor = _topper_visual_rect(recipe_table, product)
	else:
		var table := _tincture_tables[_wait_index]
		var bottle := table.get_node("Bottle") as Control
		anchor = _topper_visual_rect(table, bottle)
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
