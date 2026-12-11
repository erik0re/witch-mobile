class_name ApiaryField
extends Control
## Two hives on the grass. The beekeeper tends a hive, leaves it to wait, then
## comes back. If the wait produced honey or wax, the pet harvests it before
## tending again. Slot state lives in GameState.apiary_hives, so IdleSim keeps
## the cycle going while this screen is closed.

signal pet_tapped(pet: ScriptedPet)

const HIVE_SIZE := Vector2(96, 124)
const HIVE_GAP := 64.0
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
const THINK_SECONDS := 0.35

enum Phase { IDLE, WALKING, WORKING }
enum Task { NONE, TEND, HARVEST }

var play_rect := Rect2()

var _hives: Array[HiveBox] = []
var _icons: Array[TextureRect] = []
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_hive := -1
var _timer := 0.0
var _think_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in ApiaryCatalog.HIVE_COUNT:
		var hive := HiveBox.new()
		hive.name = "Hive%d" % i
		add_child(hive)
		_hives.append(hive)
		var icon := TextureRect.new()
		icon.name = "Product%d" % i
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		icon.custom_minimum_size = Vector2(32, 32)
		icon.size = icon.custom_minimum_size
		add_child(icon)
		_icons.append(icon)
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	resized.connect(layout_hives)
	layout_hives()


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
	var area := _area()
	var below := _hives[0].get_rect().end.y + 28.0 if not _hives.is_empty() else area.position.y
	return Vector2(area.get_center().x, minf(below + 36.0, area.end.y - 8.0))


func layout_hives() -> void:
	var area := _area()
	var row := HIVE_SIZE.x * ApiaryCatalog.HIVE_COUNT + HIVE_GAP * (ApiaryCatalog.HIVE_COUNT - 1)
	var left := roundf(area.get_center().x - row * 0.5)
	var top := roundf(area.position.y + 28.0)
	for i in _hives.size():
		var hive := _hives[i]
		hive.size = HIVE_SIZE
		hive.position = Vector2(left + i * (HIVE_SIZE.x + HIVE_GAP), top)
		var icon := _icons[i]
		icon.size = Vector2(32, 32)
		icon.position = Vector2(
			hive.position.x + (hive.size.x - icon.size.x) * 0.5,
			hive.position.y - icon.size.y - 6.0
		)
	_refresh_products()


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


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
			if _pet.walk_toward(_stand_point(_task_hive), _walk_speed(), delta):
				_pet.face(_hives[_task_hive].get_rect().get_center().x - _pet.position.x)
				_pet.stand()
				_phase = Phase.WORKING
				_timer = GameState.apiary_tend_seconds()
		Phase.WORKING:
			_timer -= delta
			if _timer <= 0.0:
				_finish_work()


func _refresh_products() -> void:
	for i in _icons.size():
		var hive := GameState.get_apiary_hive(i)
		var product := str(hive.get("product", ""))
		var ready := str(hive.get("phase", "")) == ApiaryCatalog.PHASE_HARVEST and not product.is_empty()
		_hives[i].set_ready(ready)
		var icon := _icons[i]
		if not ready:
			icon.visible = false
			continue
		var tex := ItemCatalog.get_icon(product)
		if icon.texture != tex:
			icon.texture = tex
		icon.visible = tex != null
		icon.position.y = _hives[i].position.y - icon.size.y - 6.0 + sin(Time.get_ticks_msec() * 0.004 + i) * 3.0


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid)


func _pick_task() -> bool:
	var harvest := _nearest(ApiaryCatalog.PHASE_HARVEST)
	if harvest >= 0:
		return _begin(Task.HARVEST, harvest)
	var tend := _nearest(ApiaryCatalog.PHASE_TEND)
	if tend >= 0:
		return _begin(Task.TEND, tend)
	return false


func _begin(kind: Task, index: int) -> bool:
	_task = kind
	_task_hive = index
	_phase = Phase.WALKING
	return true


func _nearest(phase_name: String) -> int:
	var best := -1
	var best_dist := INF
	for i in ApiaryCatalog.HIVE_COUNT:
		var hive := GameState.get_apiary_hive(i)
		if str(hive.get("phase", "")) != phase_name:
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _stand_point(index: int) -> Vector2:
	var rect := _hives[index].get_rect()
	return Vector2(rect.get_center().x, rect.end.y + 4.0)


func _finish_work() -> void:
	if _task == Task.HARVEST:
		if GameState.finish_apiary_harvest(_task_hive):
			_task = Task.TEND
			_timer = GameState.apiary_tend_seconds()
			return
		_timer = GameState.apiary_tend_seconds()
		return
	if _task == Task.TEND:
		GameState.finish_apiary_tend(_task_hive, Time.get_unix_time_from_system())
	_task = Task.NONE
	_task_hive = -1
	_phase = Phase.IDLE
	_think_left = 0.0


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		pet_tapped.emit(_pet)


class HiveBox:
	extends Control

	var _ready_product := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_ready(ready: bool) -> void:
		if ready == _ready_product:
			return
		_ready_product = ready
		queue_redraw()

	func _draw() -> void:
		var s := size
		var wood := Color(0.55, 0.36, 0.16)
		var band := Color(0.86, 0.68, 0.22)
		var roof := PackedVector2Array([
			Vector2(s.x * 0.5, 2),
			Vector2(s.x - 4, s.y * 0.26),
			Vector2(4, s.y * 0.26),
		])
		draw_colored_polygon(roof, Color(0.45, 0.26, 0.1))
		var box_h := s.y * 0.2
		var top := s.y * 0.26
		for i in 3:
			var y := top + i * (box_h + 4.0)
			var inset := 10.0 - float(i)
			draw_rect(Rect2(inset, y, s.x - inset * 2.0, box_h), wood)
			draw_rect(Rect2(inset, y + 3.0, s.x - inset * 2.0, 5.0), band)
		draw_circle(Vector2(s.x * 0.5, top + box_h * 1.55), 5.0, Color(0.16, 0.09, 0.04))
		if _ready_product:
			draw_arc(Vector2(s.x * 0.5, s.y * 0.42), 18.0, 0.0, TAU, 24, Color(0.95, 0.82, 0.28, 0.85), 3.0)
