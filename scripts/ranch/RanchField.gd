class_name RanchField
extends Control
## Ranch animals on a grid the same size and spacing as the farm's
## (FarmCatalog.COLS × ROWS of FarmField-sized cells), filled in the order they
## were bought. The rancher tends an animal, leaves it to wait, then comes back.
## If the wait produced honey, wax, or an egg, the pet collects it before
## tending again. Animal state lives in GameState, so IdleSim keeps the ranch
## going while this screen is closed.

signal pet_tapped(pet: ScriptedPet)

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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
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
		var cell := Vector2(i % FarmCatalog.COLS, floori(float(i) / FarmCatalog.COLS))
		var pen := _pens[i]
		pen.size = Vector2(_pen_px(), _pen_px())
		pen.position = grid.position + cell * step
		pen.set_kind(str(GameState.get_ranch_animal(i).get("kind", RanchCatalog.KIND_HIVE)))
		_icons[i].size = PRODUCT_SIZE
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
	while _pens.size() > count:
		var last := _pens.size() - 1
		_pens[last].queue_free()
		_icons[last].queue_free()
		_pens.remove_at(last)
		_icons.remove_at(last)
	move_child(_pet_layer, get_child_count() - 1)


## --- Work loop ------------------------------------------------------------------


func _process(delta: float) -> void:
	GameState.resolve_apiary_waits(Time.get_unix_time_from_system())
	_refresh_products()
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
			if _pet.walk_toward(_stand_point(_task_pen), _walk_speed(), delta):
				_pet.face(_pens[_task_pen].get_rect().get_center().x - _pet.position.x)
				_pet.stand()
				_phase = Phase.WORKING
				_timer = GameState.apiary_tend_seconds()
		Phase.WORKING:
			_timer -= delta * GameState.circle_delta_pace(CircleBuffs.APIARY)
			if _timer <= 0.0:
				_finish_work()


## A pen with something to collect glows, and the product bobs over it.
func _refresh_products() -> void:
	for i in _icons.size():
		var animal := GameState.get_ranch_animal(i)
		var product := str(animal.get("product", ""))
		var ready := str(animal.get("phase", "")) == RanchCatalog.PHASE_HARVEST and not product.is_empty()
		_pens[i].set_ready(ready)
		var icon := _icons[i]
		if not ready:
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
		if GameState.finish_apiary_harvest(_task_pen):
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


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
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

	func set_ready(ready: bool) -> void:
		if ready == _ready_product:
			return
		_ready_product = ready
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
