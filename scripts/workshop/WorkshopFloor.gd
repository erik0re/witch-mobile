class_name WorkshopFloor
extends Control
## Workshop play area: four drying tables at the top, herbs hanging upside down
## above them, a second row of tables for tinctures, and a third row for
## candles. Tapping a row opens that station's menu. The crafter hangs checked
## plants (1 second at the line), takes them down once dried, spends 2 seconds
## setting a tincture bottle on the table, and pours checked candles (2 seconds,
## 4 for rainbow). Tapping a herb, bottle, or candle that is still waiting
## shows how long it has left.
##
## Slot contents live in GameState.drying_slots, so time keeps passing while
## this screen is closed (IdleSim finishes and hangs the next ones).

signal pet_tapped(pet: ScriptedPet)
signal station_pressed
signal tincture_pressed
signal candle_pressed
signal items_changed

enum Phase { IDLE, WALKING, WORKING }
enum Task { NONE, HANG, COLLECT, BREW, BOTTLE, POUR, LIFT }

const TABLE_TEX := preload("res://assets/cottage/pet_shop/table.png")

const TABLE_GAP_ART_PX := 2
const MIN_TABLE_SCALE := 2.0
const MAX_TABLE_SCALE := 4.0
const SIDE_MARGIN := 16.0
## Fresh herbs hang this tall; dried ones shrink to DRIED_FRACTION of that.
const HANG_HEIGHT := 72.0
const DRIED_FRACTION := 0.72
const DRIED_TINT := Color(0.45, 0.26, 0.12)
const TINCTURE_TINT := Color(0.72, 0.62, 1.25)
const CANDLE_TINT := Color(1.18, 1.02, 0.72)
const ROPE_COLOR := Color8(51, 47, 6)
const ROPE_THICKNESS := 4.0
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
## Taking a finished herb down, or picking up a finished bottle.
const WORK_SECONDS := 0.6
const THINK_SECONDS := 0.35

var play_rect := Rect2()

var _tables: Array[TextureRect] = []
var _tincture_tables: Array[TextureRect] = []
var _candle_tables: Array[TextureRect] = []
var _herbs: Array[TextureRect] = []
var _rope: ColorRect
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_slot := -1
var _task_plant := ""
var _timer := 0.0
var _think_left := 0.0
## "dry", "brew", or "candle" while the wait bar is open; index is the hook or table.
var _wait_kind := ""
var _wait_index := -1
var _wait_timer: WaitChip


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rope = ColorRect.new()
	_rope.name = "Rope"
	_rope.color = ROPE_COLOR
	_rope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rope)
	for i in WorkshopCatalog.TABLE_COUNT:
		_tables.append(_make_table(i, "drying"))
	for i in WorkshopCatalog.TINCTURE_TABLE_COUNT:
		_tincture_tables.append(_make_table(i, "tincture"))
	for i in WorkshopCatalog.CANDLE_TABLE_COUNT:
		_candle_tables.append(_make_table(i, "candle"))
	for i in WorkshopCatalog.SLOT_COUNT:
		_herbs.append(_make_herb(i))
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	resized.connect(layout_station)
	layout_station()
	_wait_timer = WaitChip.new()
	_wait_timer.name = "WaitTimer"
	_wait_timer.visible = false
	add_child(_wait_timer)
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()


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
	var below := area.position.y
	if not _candle_tables.is_empty():
		below = _candle_tables[0].get_rect().end.y
	elif not _tincture_tables.is_empty():
		below = _tincture_tables[0].get_rect().end.y
	return Vector2(area.get_center().x, (below + area.end.y) * 0.5)


## --- Layout ----------------------------------------------------------------------


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _table_scale() -> float:
	var art_w := TABLE_TEX.get_width()
	var span := WorkshopCatalog.TABLE_COUNT * art_w + (WorkshopCatalog.TABLE_COUNT - 1) * TABLE_GAP_ART_PX
	var avail := _area().size.x - SIDE_MARGIN * 2.0
	if span <= 0.0:
		return MIN_TABLE_SCALE
	var width_scale := avail / float(span)
	## Three rows plus the hanging herbs have to fit in the play area.
	var row_gap := float(TABLE_GAP_ART_PX * 3)
	var per := 3.0 * float(TABLE_TEX.get_height()) + 2.0 * row_gap
	var height_scale := (_area().size.y - HANG_HEIGHT - 8.0) / per
	return clampf(floorf(minf(width_scale, height_scale)), MIN_TABLE_SCALE, MAX_TABLE_SCALE)


func layout_station() -> void:
	var area := _area()
	var s := _table_scale()
	var table_size := TABLE_TEX.get_size() * s
	var gap := TABLE_GAP_ART_PX * s
	var row_w := WorkshopCatalog.TABLE_COUNT * table_size.x + (WorkshopCatalog.TABLE_COUNT - 1) * gap
	var left := roundf(area.get_center().x - row_w * 0.5)
	var top := roundf(area.position.y + HANG_HEIGHT + 8.0)
	var step := table_size.x + gap
	for i in _tables.size():
		var table := _tables[i]
		table.size = table_size
		table.position = Vector2(left + i * step, top)
	var tincture_top := top + table_size.y + gap * 3.0
	for i in _tincture_tables.size():
		var table := _tincture_tables[i]
		table.size = table_size
		table.position = Vector2(left + i * step, tincture_top)
		var bottle := table.get_node("Bottle") as TextureRect
		bottle.size = (table_size * 0.42).round()
		bottle.position = ((table_size - bottle.size) * 0.5).round()
	var candle_top := tincture_top + table_size.y + gap * 3.0
	for i in _candle_tables.size():
		var candle_table := _candle_tables[i]
		candle_table.size = table_size
		candle_table.position = Vector2(left + i * step, candle_top)
		var candle := candle_table.get_node("Candle") as TextureRect
		candle.size = (table_size * 0.46).round()
		candle.position = ((table_size - candle.size) * 0.5).round()
	_rope.position = Vector2(left, area.position.y)
	_rope.size = Vector2(row_w, ROPE_THICKNESS)
	var slot_w := row_w / float(WorkshopCatalog.SLOT_COUNT)
	for i in _herbs.size():
		var herb := _herbs[i]
		var dried := GameState.drying_ready_at(i, Time.get_unix_time_from_system())
		var height := HANG_HEIGHT * (DRIED_FRACTION if dried else 1.0)
		herb.size = Vector2(slot_w, height)
		herb.position = Vector2(left + i * slot_w, _rope.position.y + _rope.size.y)


func _make_table(index: int, kind: String) -> TextureRect:
	var table := TextureRect.new()
	table.name = "%s_%d" % [kind.capitalize(), index]
	table.texture = TABLE_TEX
	table.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_SCALE
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind == "tincture":
		table.self_modulate = TINCTURE_TINT
		table.add_child(_make_topper("Bottle"))
	elif kind == "candle":
		table.self_modulate = CANDLE_TINT
		table.add_child(_make_topper("Candle"))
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
		var color := str(GameState.get_candle_slot(i).get("color", ""))
		if color.is_empty():
			candle.visible = false
			candle.texture = null
			continue
		var tex := ItemCatalog.get_icon(WorkshopCatalog.candle_id(color))
		if candle.texture != tex:
			candle.texture = tex
		candle.visible = tex != null


func _process(delta: float) -> void:
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()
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
		return WorkshopCatalog.pour_setup_seconds(_task_plant)
	return WORK_SECONDS


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid)


func _pick_task() -> bool:
	var now := Time.get_unix_time_from_system()
	var ready := _nearest_slot(func(i: int) -> bool: return GameState.drying_ready_at(i, now))
	if ready >= 0:
		return _begin_task(Task.COLLECT, ready, "")
	var bottled := _nearest_tincture(func(i: int) -> bool: return GameState.tincture_ready_at(i, now))
	if bottled >= 0:
		return _begin_task(Task.BOTTLE, bottled, "")
	var lifted := _nearest_candle(func(i: int) -> bool: return GameState.candle_ready_at(i, now))
	if lifted >= 0:
		return _begin_task(Task.LIFT, lifted, "")
	var brew := GameState.pick_tincture_to_brew()
	if not brew.is_empty():
		var table := _nearest_tincture(func(i: int) -> bool: return GameState.get_tincture_slot(i).is_empty())
		if table >= 0:
			return _begin_task(Task.BREW, table, brew)
	var color := GameState.pick_candle_to_pour()
	if not color.is_empty():
		var candle_table := _nearest_candle(func(i: int) -> bool: return GameState.get_candle_slot(i).is_empty())
		if candle_table >= 0:
			return _begin_task(Task.POUR, candle_table, color)
	var plant := GameState.pick_plant_to_dry()
	if plant.is_empty():
		return false
	var empty := _nearest_slot(func(i: int) -> bool: return GameState.get_drying_slot(i).is_empty())
	if empty < 0:
		return false
	return _begin_task(Task.HANG, empty, plant)


func _begin_task(kind: Task, slot: int, plant: String) -> bool:
	_task = kind
	_task_slot = slot
	_task_plant = plant
	_phase = Phase.WALKING
	return true


func _nearest_slot(matches: Callable) -> int:
	var best := -1
	var best_dist := INF
	for i in WorkshopCatalog.SLOT_COUNT:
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


func _stand_point(slot: int) -> Vector2:
	if _task == Task.BREW or _task == Task.BOTTLE:
		return _tincture_stand(slot)
	if _task == Task.POUR or _task == Task.LIFT:
		return _candle_stand(slot)
	var herb := _herbs[slot]
	return Vector2(herb.get_rect().get_center().x, _tables[0].get_rect().end.y + 6.0)


func _facing_toward(slot: int) -> float:
	return signf(_stand_point(slot).x - _pet.position.x)


func _finish_work() -> void:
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
	_task = Task.NONE
	_task_slot = -1
	_task_plant = ""
	_phase = Phase.IDLE
	_think_left = 0.0
	_refresh_herbs()
	_refresh_bottles()
	_refresh_candles()
	if changed:
		items_changed.emit()


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		_hide_wait_timer()
		accept_event()
		pet_tapped.emit(_pet)
		return
	var poured := _waiting_candle_at(button.position)
	if poured >= 0:
		accept_event()
		_show_wait_timer("candle", poured)
		return
	var brew := _waiting_brew_at(button.position)
	if brew >= 0:
		accept_event()
		_show_wait_timer("brew", brew)
		return
	var dry := _waiting_dry_at(button.position)
	if dry >= 0:
		accept_event()
		_show_wait_timer("dry", dry)
		return
	_hide_wait_timer()
	for table in _candle_tables:
		if table.get_rect().has_point(button.position):
			accept_event()
			candle_pressed.emit()
			return
	for table in _tincture_tables:
		if table.get_rect().has_point(button.position):
			accept_event()
			tincture_pressed.emit()
			return
	for table in _tables:
		if table.get_rect().has_point(button.position):
			accept_event()
			station_pressed.emit()
			return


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
		var color := str(GameState.get_candle_slot(_wait_index).get("color", ""))
		total = WorkshopCatalog.set_seconds(color) * mult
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
