class_name FarmField
extends Control
## Farm plots (FarmCatalog.COLS × ROWS, no grid lines) centered in `play_rect`,
## plus the farm pet's work loop. Plot data lives in GameState.farm_plots;
## visuals are rebuilt from it, so growth shown here is always derived from data.
##
## Pet priorities when idle: harvest a ready plot, water a dry seeded plot, then
## plant a checked seed (if the bag has one) in an empty plot.
## Plots are dry dirt at rest. Planting: seeds go in (plot saved as seeded, seed
## taken from the bag), then the pet waters it. Harvest: the flower shakes for
## FarmCatalog.HARVEST_SECONDS, then goes into the bag and the plot is back to
## dry dirt.

signal pet_tapped
signal seed_planted(seed_id: String)
signal crop_harvested(item_id: String)

enum Task { NONE, PLANT, WATER, HARVEST }
enum Phase { IDLE, WALKING, WORKING }

const ART_SCALE := 5
const PLOT_GAP_ART_PX := 3
const PET_SCALE := 2.5
const WALK_SPEED := 90.0
## Planting / watering beat lengths, in seconds.
const STEP_SECONDS := 0.6
const THINK_SECONDS := 0.4
const VISUAL_REFRESH_SECONDS := 0.2
const SHAKE_PX := 3.0
const SHAKE_SWING_SEC := 0.06

var play_rect := Rect2()

var _plots: Array[Control] = []
var _pet_layer: Node2D
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_plot := -1
var _task_seed := ""
var _step := 0
var _timer := 0.0
var _think_left := 0.0
var _refresh_left := 0.0
var _shake_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in FarmCatalog.PLOT_COUNT:
		_plots.append(_make_plot(i))
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	resized.connect(layout_plots)
	layout_plots()
	_refresh_plots()


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FARM, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FARM, false)


func has_pet() -> bool:
	return _pet != null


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


func plot_rect(index: int) -> Rect2:
	return _plots[index].get_rect()


func idle_spot() -> Vector2:
	var grid := _grid_rect()
	return Vector2(grid.get_center().x, grid.end.y + _plot_px() * 0.6)


## --- Layout + visuals ------------------------------------------------------------


func _plot_px() -> float:
	return float(FarmCatalog.DRY_DIRT_TEX.get_width() * ART_SCALE)


func _grid_rect() -> Rect2:
	var plot := _plot_px()
	var gap := float(PLOT_GAP_ART_PX * ART_SCALE)
	var grid_size := Vector2(
		FarmCatalog.COLS * plot + (FarmCatalog.COLS - 1) * gap,
		FarmCatalog.ROWS * plot + (FarmCatalog.ROWS - 1) * gap
	)
	var area := play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)
	return Rect2((area.get_center() - grid_size * 0.5).round(), grid_size)


func layout_plots() -> void:
	var grid := _grid_rect()
	var step := _plot_px() + PLOT_GAP_ART_PX * ART_SCALE
	for i in _plots.size():
		var cell := Vector2(i % FarmCatalog.COLS, floori(float(i) / FarmCatalog.COLS))
		_plots[i].position = grid.position + cell * step


func _make_plot(index: int) -> Control:
	var plot := Control.new()
	plot.name = "Plot_%d" % index
	plot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plot.size = Vector2(_plot_px(), _plot_px())
	add_child(plot)
	for layer_name in ["Base", "Ground", "Plant"]:
		var rect := TextureRect.new()
		rect.name = layer_name
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plot.add_child(rect)
	_set_layer(plot, "Base", FarmCatalog.DRY_DIRT_TEX)
	return plot


## Shows `tex` centered on the plot (null hides the layer).
func _set_layer(plot: Control, layer_name: String, tex: Texture2D) -> void:
	var rect := plot.get_node(layer_name) as TextureRect
	if rect.texture == tex:
		return
	rect.texture = tex
	rect.visible = tex != null
	if tex != null:
		rect.size = tex.get_size() * ART_SCALE
		rect.position = ((plot.size - rect.size) * 0.5).round()


func _refresh_plots() -> void:
	var now := Time.get_unix_time_from_system()
	for i in _plots.size():
		var plot := _plots[i]
		var data := GameState.get_farm_plot(i)
		var stage := FarmCatalog.stage_of(data, now)
		_set_layer(plot, "Ground", FarmCatalog.ground_tex(stage))
		_set_layer(plot, "Plant", FarmCatalog.plant_tex(str(data.get("seed", "")), stage))


## --- Pet work loop ---------------------------------------------------------------


func _process(delta: float) -> void:
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = VISUAL_REFRESH_SECONDS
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
			if _pet.walk_toward(idle_spot(), WALK_SPEED, delta):
				_pet.stand()
		Phase.WALKING:
			if _pet.walk_toward(_stand_point(_task_plot), WALK_SPEED, delta):
				_pet.face(1.0)
				_pet.stand()
				_begin_work()
		Phase.WORKING:
			_timer -= delta
			if _timer <= 0.0:
				_advance_work()


func _pick_task() -> bool:
	var ripe := _nearest_plot(FarmCatalog.Stage.READY)
	if ripe >= 0:
		return _start_task(Task.HARVEST, ripe)
	var dry := _nearest_plot(FarmCatalog.Stage.DRY)
	if dry >= 0:
		return _start_task(Task.WATER, dry)
	var seed_id := _next_seed()
	if seed_id.is_empty():
		return false
	var empty := _nearest_plot(FarmCatalog.Stage.EMPTY)
	if empty < 0:
		return false
	_task_seed = seed_id
	return _start_task(Task.PLANT, empty)


## First checked seed the bag still has, or "".
func _next_seed() -> String:
	for seed_id in GameState.farm_seed_checks:
		if FarmCatalog.is_seed(seed_id) and GameState.count_item(seed_id) > 0:
			return seed_id
	return ""


func _nearest_plot(stage: FarmCatalog.Stage) -> int:
	var now := Time.get_unix_time_from_system()
	var best := -1
	var best_dist := INF
	for i in _plots.size():
		if FarmCatalog.stage_of(GameState.get_farm_plot(i), now) != stage:
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _start_task(task: Task, plot_index: int) -> bool:
	_task = task
	_task_plot = plot_index
	_phase = Phase.WALKING
	return true


## Just left of the plot, feet near its bottom edge, facing it.
func _stand_point(index: int) -> Vector2:
	var rect := plot_rect(index)
	return Vector2(rect.position.x - _plot_px() * 0.2, rect.position.y + rect.size.y * 0.85)


func _begin_work() -> void:
	_phase = Phase.WORKING
	_step = 0
	var now := Time.get_unix_time_from_system()
	var stage := FarmCatalog.stage_of(GameState.get_farm_plot(_task_plot), now)
	match _task:
		Task.PLANT:
			if stage != FarmCatalog.Stage.EMPTY:
				_finish_task()
				return
			_timer = STEP_SECONDS
		Task.WATER:
			if stage != FarmCatalog.Stage.DRY:
				_finish_task()
				return
			_timer = STEP_SECONDS
		Task.HARVEST:
			if stage != FarmCatalog.Stage.READY:
				_finish_task()
				return
			_timer = FarmCatalog.HARVEST_SECONDS
			_start_plant_shake()


func _advance_work() -> void:
	match _task:
		Task.PLANT:
			_advance_plant()
		Task.WATER:
			_water(_task_plot)
			_finish_task()
		Task.HARVEST:
			_harvest(_task_plot)
			_finish_task()


func _advance_plant() -> void:
	_step += 1
	match _step:
		1:
			if GameState.remove_item(_task_seed, 1) < 1:
				_finish_task()
				return
			GameState.set_farm_plot(_task_plot, {"seed": _task_seed, "watered_at": -1.0})
			_refresh_plots()
			seed_planted.emit(_task_seed)
			_timer = STEP_SECONDS
		_:
			_water(_task_plot)
			_finish_task()


func _water(index: int) -> void:
	var plot := GameState.get_farm_plot(index).duplicate()
	if plot.is_empty():
		return
	plot["watered_at"] = Time.get_unix_time_from_system()
	GameState.set_farm_plot(index, plot)
	_refresh_plots()


func _harvest(index: int) -> void:
	_stop_plant_shake()
	var seed_id := str(GameState.get_farm_plot(index).get("seed", ""))
	var crop := FarmCatalog.crop_for(seed_id)
	GameState.set_farm_plot(index, {})
	_refresh_plots()
	var center := plot_rect(index).get_center()
	if not crop.is_empty():
		GameState.add_item(crop, 1)
		PickupPopup.spawn(self, crop, center)
		crop_harvested.emit(crop)
	if randf() < FarmCatalog.seed_chance(seed_id):
		GameState.add_item(seed_id, 1)
		PickupPopup.spawn(self, seed_id, center, 1, 1)
		crop_harvested.emit(seed_id)


func _finish_task() -> void:
	_task = Task.NONE
	_task_plot = -1
	_phase = Phase.IDLE
	_think_left = 0.0


func _start_plant_shake() -> void:
	var node := _plots[_task_plot].get_node("Plant") as Control
	var base := node.position
	_shake_tween = node.create_tween().set_loops()
	_shake_tween.tween_property(node, "position", base + Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC)
	_shake_tween.tween_property(node, "position", base - Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC * 2.0)
	_shake_tween.tween_property(node, "position", base, SHAKE_SWING_SEC)


func _stop_plant_shake() -> void:
	if _shake_tween != null:
		_shake_tween.kill()
		_shake_tween = null


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _pet != null and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		pet_tapped.emit()
