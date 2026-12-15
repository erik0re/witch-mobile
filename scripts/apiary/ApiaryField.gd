class_name ApiaryField
extends Control
## Hives on the grass, with one optional flower plot beside each hive. The
## beekeeper tends a hive, leaves it to wait, then comes back. If the wait
## produced honey or wax, the pet harvests it before tending again. A flower
## plot is planted by the player and stays full-grown. Slot state lives in
## GameState, so IdleSim keeps the hives going while this screen is closed.

signal pet_tapped(pet: ScriptedPet)
signal assignment_requested(plot_index: int)
signal focus_changed(plot_index: int)

const HIVE_SIZE := Vector2(88, 112)
const PLOT_SIZE := Vector2(72, 72)
const PLOT_GAP := 8.0
const PAIR_GAP := 18.0
const ROW_GAP := 18.0
const COLUMNS := 2
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
const THINK_SECONDS := 0.35
const CHIP_SIZE := Vector2(72, 72)

enum Phase { IDLE, WALKING, WORKING }
enum Task { NONE, TEND, HARVEST }

var play_rect := Rect2()

var _hives: Array[HiveBox] = []
var _plots: Array[ApiaryPlotBox] = []
var _icons: Array[TextureRect] = []
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_hive := -1
var _timer := 0.0
var _think_left := 0.0
var _focus := -1
var _chip: Panel
var _chip_plus: Label
var _chip_name: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	_build_chip()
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
	_ensure_widgets()
	var area := _area()
	var owned := _hives.size()
	var cell_w := HIVE_SIZE.x + PLOT_GAP + PLOT_SIZE.x
	var grid_w := cell_w * COLUMNS + PAIR_GAP
	var left := roundf(area.get_center().x - grid_w * 0.5)
	var top := roundf(area.position.y + 8.0)
	var cell_h := maxf(HIVE_SIZE.y, PLOT_SIZE.y)
	for i in owned:
		var col := i % COLUMNS
		var row := int(float(i) / float(COLUMNS))
		var origin := Vector2(left + col * (cell_w + PAIR_GAP), top + row * (cell_h + ROW_GAP))
		var hive := _hives[i]
		hive.size = HIVE_SIZE
		hive.position = origin
		var icon := _icons[i]
		icon.size = Vector2(32, 32)
		icon.position = Vector2(
			hive.position.x + (hive.size.x - icon.size.x) * 0.5,
			hive.position.y - icon.size.y - 6.0
		)
		var plot := _plots[i]
		plot.visible = i < GameState.get_apiary_plot_count()
		plot.size = PLOT_SIZE
		plot.position = origin + Vector2(HIVE_SIZE.x + PLOT_GAP, HIVE_SIZE.y - PLOT_SIZE.y)
	_refresh_products()
	_refresh_plots()
	if _focus >= GameState.get_apiary_plot_count():
		_hide_chip()
	elif _focus >= 0 and _chip != null and _chip.visible:
		_show_chip(_focus)


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _process(delta: float) -> void:
	GameState.resolve_apiary_waits(Time.get_unix_time_from_system())
	_refresh_products()
	_refresh_plots()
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
			_timer -= delta * GameState.circle_delta_pace(CircleBuffs.APIARY)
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
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid) * GameState.circle_delta_pace(CircleBuffs.APIARY)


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
	for i in _hives.size():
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
		return
	for i in _plots.size():
		if not _plots[i].visible:
			continue
		if _plots[i].get_rect().has_point(button.position):
			accept_event()
			_show_chip(i)
			return
	_hide_chip()


func dismiss_chip() -> void:
	_hide_chip()


func refresh_assignment_chip() -> void:
	if _focus < 0 or _chip == null or not _chip.visible:
		return
	_fill_chip()


func _ensure_widgets() -> void:
	var count := GameState.get_apiary_hive_count()
	while _hives.size() < count:
		var i := _hives.size()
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
		var plot := ApiaryPlotBox.new()
		plot.name = "Plot%d" % i
		plot.visible = false
		add_child(plot)
		_plots.append(plot)
	while _hives.size() > count:
		var last := _hives.size() - 1
		_hives[last].queue_free()
		_icons[last].queue_free()
		_plots[last].queue_free()
		_hives.remove_at(last)
		_icons.remove_at(last)
		_plots.remove_at(last)


func _refresh_plots() -> void:
	var now := Time.get_unix_time_from_system()
	for i in _plots.size():
		if not _plots[i].visible:
			continue
		_plots[i].show_plot(GameState.get_apiary_plot(i), now)


func _show_chip(index: int) -> void:
	var changed := _focus != index
	_focus = index
	_fill_chip()
	_chip.visible = true
	var rect := _plots[index].get_rect()
	_chip.position = Vector2(rect.get_center().x - CHIP_SIZE.x * 0.5, rect.position.y - CHIP_SIZE.y - 6.0)
	move_child(_chip, get_child_count() - 1)
	if changed:
		focus_changed.emit(index)


func _hide_chip() -> void:
	if _focus < 0 and (_chip == null or not _chip.visible):
		return
	_focus = -1
	if _chip != null:
		_chip.visible = false
	focus_changed.emit(-1)


func _fill_chip() -> void:
	var seed_id := str(GameState.get_apiary_plot(_focus).get("seed", "")) if _focus >= 0 else ""
	var chosen := not seed_id.is_empty()
	_chip_plus.visible = not chosen
	_chip_name.visible = chosen
	if chosen:
		var crop := FarmCatalog.crop_for(seed_id)
		_chip_name.text = ItemCatalog.get_display_name(crop)


func _build_chip() -> void:
	_chip = Panel.new()
	_chip.name = "PlotChip"
	_chip.visible = false
	_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_chip.size = CHIP_SIZE
	_chip.z_index = 10
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.91, 0.78)
	style.border_color = Color(0.35, 0.24, 0.12)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	_chip.add_theme_stylebox_override("panel", style)
	_chip.gui_input.connect(_on_chip_input)
	add_child(_chip)
	_chip_plus = Label.new()
	_chip_plus.text = "+"
	_chip_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip_plus.add_theme_font_size_override("font_size", 40)
	_chip_plus.add_theme_color_override("font_color", Color(0.35, 0.24, 0.12))
	_chip_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip.add_child(_chip_plus)
	_chip_name = Label.new()
	_chip_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chip_name.add_theme_font_size_override("font_size", 14)
	_chip_name.add_theme_color_override("font_color", Color(0.35, 0.24, 0.12))
	_chip_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip.add_child(_chip_name)


func _on_chip_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_chip.accept_event()
		if _focus >= 0:
			assignment_requested.emit(_focus)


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


class ApiaryPlotBox:
	extends Control

	var _seed := ""
	var _stage := FarmCatalog.Stage.EMPTY

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_plot(plot: Dictionary, now: float) -> void:
		var seed_id := str(plot.get("seed", ""))
		var stage := FarmCatalog.Stage.EMPTY
		if not seed_id.is_empty():
			var grown := {"seed": seed_id, "watered_at": float(plot.get("planted_at", -1.0))}
			stage = FarmCatalog.stage_of(grown, now)
		if seed_id == _seed and stage == _stage:
			return
		_seed = seed_id
		_stage = stage
		queue_redraw()

	func _draw() -> void:
		draw_texture_rect(FarmCatalog.DRY_DIRT_TEX, Rect2(Vector2.ZERO, size), false)
		var ground := FarmCatalog.ground_tex(_stage)
		if ground != null:
			draw_texture_rect(ground, Rect2(Vector2.ZERO, size), false)
		var plant := FarmCatalog.plant_tex(_seed, _stage)
		if plant == null:
			return
		var plant_size := plant.get_size() * FarmCatalog.PLANT_ART_SCALE
		var pos := Vector2((size.x - plant_size.x) * 0.5, size.y - plant_size.y)
		draw_texture_rect(plant, Rect2(pos, plant_size), false)
