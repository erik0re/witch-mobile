class_name RanchField
extends Control
## Ranch animals on a grid the same size and spacing as the farm's
## (FarmCatalog.COLS × ROWS of FarmField-sized cells), filled in the order they
## were bought. The rancher tends an animal, leaves it to wait, then comes back.
## If the wait produced honey, wax, or an egg, the pet collects it before
## tending again. Animal state lives in GameState, so IdleSim keeps the ranch
## going while this screen is closed.

signal pet_tapped(pet: ScriptedPet)
signal move_changed(active: bool)

const PEN_GAP := FarmField.PLOT_GAP_PX
const PRODUCT_SIZE := Vector2(28, 28)
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
const THINK_SECONDS := 0.35

enum Phase { IDLE, WALKING, WORKING }
enum Task { NONE, TEND, HARVEST }

var play_rect := Rect2()

var _pens: Array[AnimalPen] = []
var _icons: Array[TextureRect] = []
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_pen := -1
var _timer := 0.0
var _think_left := 0.0
## While true, tapping an animal starts a move instead of leaving it alone.
var _edit_mode := false
## Animal being moved in edit mode, or -1.
var _move_index := -1
var _dots: Array[Button] = []
var _edit_pulse := 0.0
## One crescent per pen, shown while the rancher is tending or collecting there.
var _moons: Array[WorkMoon] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_dots()
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	resized.connect(layout_pens)
	layout_pens()


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_BEEKEEPING, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_BEEKEEPING, false)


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
	var grid := _grid_rect()
	var bottom := grid.position.y
	if not _pens.is_empty():
		bottom = _pens[_pens.size() - 1].get_rect().end.y
	var area := _area()
	return Vector2(grid.get_center().x, minf(bottom + _pen_px() * 0.6, area.end.y - 8.0))


## --- Layout ---------------------------------------------------------------------


func _pen_px() -> float:
	return float(FarmCatalog.DRY_DIRT_TEX.get_width() * FarmField.BASE_ART_SCALE)


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _grid_rect() -> Rect2:
	var pen := _pen_px()
	var grid_size := Vector2(
		FarmCatalog.COLS * pen + (FarmCatalog.COLS - 1) * PEN_GAP,
		FarmCatalog.ROWS * pen + (FarmCatalog.ROWS - 1) * PEN_GAP
	)
	var area := _area()
	return Rect2(Vector2(area.position.x + (area.size.x - grid_size.x) * 0.5, area.position.y).round(), grid_size)


func layout_pens() -> void:
	_ensure_widgets()
	var grid := _grid_rect()
	var step := _pen_px() + PEN_GAP
	for i in _pens.size():
		var cell_index := GameState.get_ranch_animal_cell(i)
		var cell := Vector2(cell_index % FarmCatalog.COLS, floori(float(cell_index) / FarmCatalog.COLS))
		var pen := _pens[i]
		pen.size = Vector2(_pen_px(), _pen_px())
		pen.position = grid.position + cell * step
		pen.set_meta("base_pos", pen.position)
		pen.set_kind(str(GameState.get_ranch_animal(i).get("kind", RanchCatalog.KIND_HIVE)))
		_icons[i].size = PRODUCT_SIZE
	_place_dots()
	_sync_work_moons()
	if _edit_mode:
		_show_edit_dots()
	if _task_pen >= _pens.size():
		_task = Task.NONE
		_task_pen = -1
		_phase = Phase.IDLE
	_refresh_products()


func _ensure_widgets() -> void:
	var count := GameState.get_ranch_animal_count()
	while _pens.size() < count:
		var i := _pens.size()
		var pen := AnimalPen.new()
		pen.name = "Pen%d" % i
		add_child(pen)
		_pens.append(pen)
		var icon := TextureRect.new()
		icon.name = "Product%d" % i
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		icon.z_index = 2
		add_child(icon)
		_icons.append(icon)
		var moon := WorkMoon.new()
		moon.name = "WorkMoon_%d" % i
		add_child(moon)
		_moons.append(moon)
	while _pens.size() > count:
		var last := _pens.size() - 1
		_pens[last].queue_free()
		_icons[last].queue_free()
		_pens.remove_at(last)
		_icons.remove_at(last)
		_moons[last].queue_free()
		_moons.remove_at(last)
	move_child(_pet_layer, get_child_count() - 1)
	if is_moving() and _move_index >= count:
		cancel_move()


## --- Work loop ------------------------------------------------------------------


func _process(delta: float) -> void:
	_edit_pulse += delta
	_shake_moving_animal()
	GameState.resolve_apiary_waits(Time.get_unix_time_from_system())
	_refresh_products()
	if _pet == null:
		_sync_work_moons()
		return
	match _phase:
		Phase.IDLE:
			_think_left -= delta
			if _think_left <= 0.0:
				_think_left = THINK_SECONDS
				if _pick_task():
					_sync_work_moons()
					return
			var idle_from := _pet.position
			if _pet.walk_toward(idle_spot(), _walk_speed(), delta):
				_pet.stand()
			elif _pet.position.distance_squared_to(idle_from) > 0.01:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WALKING:
			if _pet.walk_toward(_stand_point(_task_pen), _walk_speed(), delta):
				_pet.face(_pens[_task_pen].get_rect().get_center().x - _pet.position.x)
				_pet.stand()
				_phase = Phase.WORKING
				_timer = GameState.apiary_tend_seconds()
			else:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WORKING:
			GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_RANCH, delta)
			_timer -= delta * GameState.circle_delta_pace(CircleBuffs.APIARY)
			if _timer <= 0.0:
				_finish_work()
	_sync_work_moons()


## Crescent on a pen only while the rancher is tending or collecting there.
func _sync_work_moons() -> void:
	for i in _moons.size():
		var working := _pet != null and _phase == Phase.WORKING and _task_pen == i
		if not working:
			_moons[i].hide_moon()
			continue
		_moons[i].show_on(_pens[i].get_rect())


## A pen with something to collect glows, and the product bobs over it.
func _refresh_products() -> void:
	for i in _icons.size():
		var animal := GameState.get_ranch_animal(i)
		var product := str(animal.get("product", ""))
		var product_ready := str(animal.get("phase", "")) == RanchCatalog.PHASE_HARVEST and not product.is_empty()
		_pens[i].set_ready(product_ready)
		var icon := _icons[i]
		if not product_ready:
			icon.visible = false
			continue
		var tex := ItemCatalog.get_icon(product)
		if icon.texture != tex:
			icon.texture = tex
		icon.visible = tex != null
		var pen := _pens[i].get_rect()
		icon.position = Vector2(
			pen.get_center().x - icon.size.x * 0.5,
			pen.position.y - icon.size.y * 0.5 + sin(Time.get_ticks_msec() * 0.004 + i) * 3.0
		)


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid) * GameState.circle_delta_pace(CircleBuffs.APIARY)


func _pick_task() -> bool:
	var harvest := _nearest(RanchCatalog.PHASE_HARVEST)
	if harvest >= 0:
		return _begin(Task.HARVEST, harvest)
	var tend := _nearest(RanchCatalog.PHASE_TEND)
	if tend >= 0:
		return _begin(Task.TEND, tend)
	return false


func _begin(kind: Task, index: int) -> bool:
	_task = kind
	_task_pen = index
	_phase = Phase.WALKING
	return true


func _nearest(phase_name: String) -> int:
	var best := -1
	var best_dist := INF
	for i in _pens.size():
		if str(GameState.get_ranch_animal(i).get("phase", "")) != phase_name:
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _stand_point(index: int) -> Vector2:
	var rect := _pens[index].get_rect()
	return Vector2(rect.get_center().x, rect.end.y + 2.0)


func _finish_work() -> void:
	if _task == Task.HARVEST:
		var product := str(GameState.get_ranch_animal(_task_pen).get("product", ""))
		var amount := GameState.ranch_harvest_count()
		var center := _pens[_task_pen].get_rect().get_center() if _task_pen >= 0 and _task_pen < _pens.size() else Vector2.ZERO
		if GameState.finish_apiary_harvest(_task_pen):
			if not product.is_empty():
				PickupPopup.spawn(self, product, center, amount)
			_task = Task.TEND
			_timer = GameState.apiary_tend_seconds()
			return
		_timer = GameState.apiary_tend_seconds()
		return
	if _task == Task.TEND:
		GameState.finish_apiary_tend(_task_pen, Time.get_unix_time_from_system())
	_task = Task.NONE
	_task_pen = -1
	_phase = Phase.IDLE
	_think_left = 0.0


func is_moving() -> bool:
	return _move_index >= 0


func moving_index() -> int:
	return _move_index


func set_edit_mode(on: bool) -> void:
	_edit_mode = on
	if is_moving():
		cancel_move()
	elif on:
		_show_edit_dots()
	else:
		_hide_edit_dots()


func begin_move(index: int) -> void:
	if index < 0 or index >= GameState.get_ranch_animal_count():
		return
	_move_index = index
	_show_edit_dots()
	move_changed.emit(true)


func cancel_move() -> void:
	if _move_index < 0:
		return
	_move_index = -1
	layout_pens()
	if _edit_mode:
		_show_edit_dots()
	else:
		_hide_edit_dots()
	move_changed.emit(false)


## Yellow dots stay up for the whole of edit mode. The animal being moved
## hides the dot on itself so the shake is visible.
func _show_edit_dots() -> void:
	_place_dots()
	var moving_cell := GameState.get_ranch_animal_cell(_move_index) if is_moving() else -1
	for i in _dots.size():
		var dot := _dots[i]
		dot.visible = i != moving_cell
		dot.modulate = Color.WHITE
		if dot.visible:
			move_child(dot, get_child_count() - 1)


func _hide_edit_dots() -> void:
	for dot in _dots:
		dot.visible = false
		dot.modulate = Color.WHITE


func _build_dots() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.86, 0.2)
	style.set_corner_radius_all(9)
	for i in RanchCatalog.MAX_ANIMALS:
		var dot := Button.new()
		dot.name = "MoveDot%d" % i
		dot.focus_mode = Control.FOCUS_NONE
		dot.visible = false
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
	for i in _dots.size():
		var dot := _dots[i]
		var center := _cell_rect(i).get_center()
		dot.position = (center - dot.size * 0.5).round()


func _cell_rect(cell: int) -> Rect2:
	var grid := _grid_rect()
	var step := _pen_px() + PEN_GAP
	var at := Vector2(cell % FarmCatalog.COLS, floori(float(cell) / FarmCatalog.COLS))
	return Rect2(grid.position + at * step, Vector2(_pen_px(), _pen_px()))


func _cell_at(local_point: Vector2) -> int:
	for cell in RanchCatalog.MAX_ANIMALS:
		if _cell_rect(cell).has_point(local_point):
			return cell
	return -1


func _on_dot_pressed(cell: int) -> void:
	if not _edit_mode:
		return
	if not is_moving():
		var animal := GameState.ranch_animal_at_cell(cell)
		if animal >= 0:
			begin_move(animal)
		return
	if cell == GameState.get_ranch_animal_cell(_move_index):
		cancel_move()
		return
	_move_animal_to_cell(cell)


func _move_animal_to_cell(cell: int) -> void:
	if cell < 0 or cell >= RanchCatalog.MAX_ANIMALS or _move_index < 0:
		return
	var other := GameState.ranch_animal_at_cell(cell)
	if _task_pen == _move_index or _task_pen == other:
		_task = Task.NONE
		_task_pen = -1
		_phase = Phase.IDLE
	GameState.move_ranch_animal(_move_index, cell)
	cancel_move()
	layout_pens()


func _shake_moving_animal() -> void:
	if not is_moving() or _move_index < 0 or _move_index >= _pens.size():
		if _edit_mode:
			for dot in _dots:
				dot.modulate = Color.WHITE
		return
	var pen := _pens[_move_index]
	var base: Vector2 = pen.get_meta("base_pos", pen.position)
	pen.position = base + Vector2(sin(_edit_pulse * 16.0) * 4.0, 0.0)
	var glow := 0.4 + 0.6 * absf(sin(_edit_pulse * 4.0))
	for dot in _dots:
		dot.modulate = Color(1, 1, 1, glow)


func _pen_at(local_point: Vector2) -> int:
	for i in range(_pens.size() - 1, -1, -1):
		if _pens[i].get_rect().has_point(local_point):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _edit_mode:
		accept_event()
		if is_moving():
			var dest := _cell_at(button.position)
			if dest >= 0:
				_move_animal_to_cell(dest)
			else:
				cancel_move()
			return
		if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
			pet_tapped.emit(_pet)
			return
		var pen := _pen_at(button.position)
		if pen >= 0:
			begin_move(pen)
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		pet_tapped.emit(_pet)


## One grid cell: a patch of darker grass with the animal standing on its
## bottom edge. Beehives have bees circling them; chickens turn now and then.
class AnimalPen:
	extends Control

	const GROUND := Color(0.36, 0.5, 0.27, 0.55)
	const READY_GLOW := Color(0.98, 0.86, 0.36, 0.9)
	const BEES := 2
	const BEE_SCALE := 2.0
	const BEE_ORBIT := Vector2(22.0, 12.0)
	const TURN_SECONDS := Vector2(2.0, 6.0)

	var _kind := ""
	var _ready_product := false
	var _flip := false
	var _turn_left := 0.0
	var _seed := randf() * TAU

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_turn_left = randf_range(TURN_SECONDS.x, TURN_SECONDS.y)

	func set_kind(kind: String) -> void:
		if kind == _kind:
			return
		_kind = kind
		queue_redraw()

	func set_ready(product_ready: bool) -> void:
		if product_ready == _ready_product:
			return
		_ready_product = product_ready
		queue_redraw()

	func _process(delta: float) -> void:
		if _kind == RanchCatalog.KIND_HIVE:
			queue_redraw()
		elif _kind == RanchCatalog.KIND_CHICKEN or _kind == RanchCatalog.KIND_COW:
			_turn_left -= delta
			if _turn_left <= 0.0:
				_turn_left = randf_range(TURN_SECONDS.x, TURN_SECONDS.y)
				_flip = not _flip
				queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, GROUND)
		if _ready_product:
			draw_rect(rect.grow(-1.0), READY_GLOW, false, 2.0)
		var tex := RanchCatalog.animal_tex(_kind)
		var art := tex.get_size()
		var pos := Vector2(roundf((size.x - art.x) * 0.5), size.y - art.y - 2.0)
		if _flip:
			draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture(tex, pos)
		draw_set_transform(Vector2.ZERO)
		if _kind == RanchCatalog.KIND_HIVE:
			_draw_bees(pos + art * 0.5)

	func _draw_bees(center: Vector2) -> void:
		var t := Time.get_ticks_msec() * 0.001
		var bee_size := RanchCatalog.BEE_TEX.get_size() * BEE_SCALE
		for i in BEES:
			var angle := t * (2.2 + 0.7 * i) + _seed + TAU * float(i) / float(BEES)
			var offset := Vector2(cos(angle) * BEE_ORBIT.x, sin(angle * 2.0) * BEE_ORBIT.y)
			var heading_left := -sin(angle) < 0.0
			var at := (center + offset - bee_size * 0.5).round()
			if heading_left:
				draw_set_transform(Vector2(at.x * 2.0 + bee_size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(RanchCatalog.BEE_TEX, Rect2(at, bee_size), false)
			draw_set_transform(Vector2.ZERO)
