class_name FarmField
extends Control
## Farm plots (FarmCatalog.COLS × ROWS, no grid lines) centered in `play_rect`,
## plus the farm pet's work loop. Plot data lives in GameState.farm_plots;
## visuals are rebuilt from it, so growth shown here is always derived from data.
##
## Pet priorities when idle: harvest a ready plot, water a dry seeded plot, then
## plant the seed chosen for an empty plot (if the bag has one).
## Plots are dry dirt at rest. Planting: seeds go in (plot saved as seeded, seed
## taken from the bag), then the pet waters it. Harvest: the flower shakes for
## its plant's PlantCatalog harvest time, then goes into the bag and the plot
## is back to dry dirt. The chosen seed stays, so the pet replants it.
##
## Tapping a plot pops a square above it. The square is a plus until a seed is
## chosen; tapping the square opens the seed list, whose Clear row forgets
## that seed and puts a growing crop's seed back in the bag. A short tap never harvests.
## Holding a ready flower still harvests it.
##
## The player can help: pressing and holding a ready flower harvests it too.
## Each harvester ticks the plot's harvest time down at its own rate (the
## player at 1x, the pet faster with its farming level), so working together
## adds up. Letting go keeps the progress. The pet's shop level speeds up its
## walk (PetLevels).

signal pet_tapped(pet: ScriptedPet)
signal seed_planted(seed_id: String)
signal crop_harvested(item_id: String)
## The square above the focused plot was tapped (open the seed list).
signal assignment_requested(plot_index: int)
## A different plot was tapped, or the square was dismissed.
signal focus_changed(plot_index: int)
## Edit mode started or finished moving a plot.
signal move_changed(active: bool)

enum Task { NONE, PLANT, WATER, HARVEST }
enum Phase { IDLE, WALKING, WORKING }

const ART_SCALE := 5
## The dry dirt base is drawn at full detail; it sets the plot size.
const BASE_ART_SCALE := 1
const PLOT_GAP_PX := 8.0
const PET_SCALE := 2.5
## Grown plants' stems sit this far down the plot (0 = top, 1 = bottom).
const PLANT_BASE_Y := 0.75
const WALK_SPEED := 90.0
## Planting / watering beat lengths, in seconds.
const STEP_SECONDS := 0.6
const THINK_SECONDS := 0.4
const VISUAL_REFRESH_SECONDS := 0.2
const SHAKE_PX := 3.0
const SHAKE_SWING_SEC := 0.06
## Holding a ready flower this long starts the harvest. A shorter tap opens the
## plot's seed square instead.
const HOLD_TO_HARVEST := 0.2
const CHIP_SIZE := Vector2(96, 112)
const CHIP_INK := Color8(51, 47, 6)
const CHIP_PAPER := Color8(214, 196, 140)

var play_rect := Rect2()

var _plots: Array[Control] = []
## Plants and pets share this layer. Y-sort uses each plant's base and each pet's feet.
var _world_layer: Node2D
var _plant_anchors: Array[Node2D] = []
var _pet: ScriptedPet
var _phase := Phase.IDLE
var _task := Task.NONE
var _task_plot := -1
var _task_seed := ""
var _step := 0
var _timer := 0.0
var _think_left := 0.0
## Each farmer: pet, uid, phase, task, task_plot, task_seed, step, timer, think_left.
var _runners: Array[Dictionary] = []
var _runner_index := -1
var _refresh_left := 0.0
## Plot index -> harvest seconds left (once anyone has started harvesting it).
var _harvest_left: Dictionary = {}
## Plot index -> the Plant layer's shake Tween while it's being harvested.
var _shakes: Dictionary = {}
## Plot the player is holding down on, or -1.
var _held_plot := -1
var _help_star: HarvestHelpStar
## One crescent per plot, shown while a pet is working that plot.
var _moons: Array[WorkMoon] = []
## Plot under the current press, before a hold becomes a harvest.
var _pressing := false
var _press_plot := -1
var _press_time := 0.0
var _press_pos := Vector2.ZERO
## Plot whose seed square is showing, or -1.
var _focus := -1
## While true, tapping a plot starts a swap instead of its seed square.
var _edit_mode := false
## Plot being moved in edit mode, or -1.
var _move_index := -1
var _dots: Array[Button] = []
var _edit_pulse := 0.0
var _chip: Panel
var _chip_plus: Label
var _chip_icon: TextureRect
var _chip_name: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in FarmCatalog.PLOT_COUNT:
		_plots.append(_make_plot(i))
	_world_layer = Node2D.new()
	_world_layer.name = "WorldLayer"
	_world_layer.y_sort_enabled = true
	add_child(_world_layer)
	for i in FarmCatalog.PLOT_COUNT:
		_plant_anchors.append(_make_plant_anchor(i))
	_build_chip()
	_build_dots()
	_help_star = HarvestHelpStar.new()
	_help_star.name = "HarvestHelpStar"
	_help_star.z_index = 12
	add_child(_help_star)
	for i in FarmCatalog.PLOT_COUNT:
		var moon := WorkMoon.new()
		moon.name = "WorkMoon_%d" % i
		add_child(moon)
		_moons.append(moon)
	resized.connect(layout_plots)
	if not GameState.farm_plots_changed.is_connected(layout_plots):
		GameState.farm_plots_changed.connect(layout_plots)
	layout_plots()
	_refresh_plots()


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FARM, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FARM, false)


func has_pet() -> bool:
	return not _runners.is_empty()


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


## Match the field's farmers to the pets currently assigned to the farm.
func sync_pets(entries: Array) -> void:
	var want: Dictionary = {}
	for entry in entries:
		if entry is Dictionary:
			want[str((entry as Dictionary).get("uid", ""))] = entry
	for i in range(_runners.size() - 1, -1, -1):
		if want.has(str(_runners[i]["uid"])):
			continue
		_load_runner(i)
		_finish_task()
		var pet := _runners[i]["pet"] as ScriptedPet
		if pet != null:
			pet.queue_free()
		_runners.remove_at(i)
	for uid in want:
		if _runner_index_of(str(uid)) >= 0:
			continue
		_runners.append(_make_runner(want[uid], idle_spot() + Vector2(float(_runners.size()) * 28.0, 0.0)))
	_clear_active()


func _make_runner(entry: Dictionary, pos: Vector2) -> Dictionary:
	var pet := ScriptedPet.new()
	pet.name = "Pet"
	_world_layer.add_child(pet)
	pet.scale = Vector2(PET_SCALE, PET_SCALE)
	pet.setup(
		str(entry.get("type", "")),
		pos,
		str(entry.get("name", "")),
		str(entry.get("uid", ""))
	)
	pet.set_hat(str(entry.get("hat", "")))
	## Stay on the shared Y-sort band so a plant in front covers the pet.
	pet.z_as_relative = true
	pet.z_index = 0
	return {
		"pet": pet,
		"uid": str(entry.get("uid", "")),
		"phase": Phase.IDLE,
		"task": Task.NONE,
		"task_plot": -1,
		"task_seed": "",
		"step": 0,
		"timer": 0.0,
		"think_left": 0.0,
	}


func _runner_index_of(uid: String) -> int:
	for i in _runners.size():
		if str(_runners[i]["uid"]) == uid:
			return i
	return -1


func _load_runner(index: int) -> void:
	_runner_index = index
	var runner := _runners[index]
	_pet = runner["pet"] as ScriptedPet
	_phase = int(runner["phase"]) as Phase
	_task = int(runner["task"]) as Task
	_task_plot = int(runner["task_plot"])
	_task_seed = str(runner["task_seed"])
	_step = int(runner["step"])
	_timer = float(runner["timer"])
	_think_left = float(runner["think_left"])


func _store_runner() -> void:
	if _runner_index < 0 or _runner_index >= _runners.size():
		return
	var runner := _runners[_runner_index]
	runner["phase"] = _phase
	runner["task"] = _task
	runner["task_plot"] = _task_plot
	runner["task_seed"] = _task_seed
	runner["step"] = _step
	runner["timer"] = _timer
	runner["think_left"] = _think_left


func _clear_active() -> void:
	_runner_index = -1
	_pet = get_pet()
	_phase = Phase.IDLE
	_task = Task.NONE
	_task_plot = -1


func plot_rect(index: int) -> Rect2:
	return _plots[index].get_rect()


func idle_spot() -> Vector2:
	var grid := _grid_rect()
	return Vector2(grid.get_center().x, grid.end.y + _plot_px() * 0.6)


## --- Layout + visuals ------------------------------------------------------------


func _plot_px() -> float:
	return float(FarmCatalog.DRY_DIRT_TEX.get_width() * BASE_ART_SCALE)


func _grid_rect() -> Rect2:
	var plot := _plot_px()
	var gap := PLOT_GAP_PX
	var grid_size := Vector2(
		FarmCatalog.COLS * plot + (FarmCatalog.COLS - 1) * gap,
		FarmCatalog.ROWS * plot + (FarmCatalog.ROWS - 1) * gap
	)
	var area := play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)
	return Rect2(Vector2(area.position.x + (area.size.x - grid_size.x) * 0.5, area.position.y).round(), grid_size)


func layout_plots() -> void:
	var grid := _grid_rect()
	var step := _plot_px() + PLOT_GAP_PX
	var owned := GameState.get_farm_plot_count()
	for i in _runners.size():
		_load_runner(i)
		if _task_plot >= owned:
			_finish_task()
		_store_runner()
	_clear_active()
	if _focus >= owned:
		_hide_chip()
	for i in _plots.size():
		var cell_index := GameState.get_farm_plot_cell(i) if i < owned else i
		var cell := Vector2(cell_index % FarmCatalog.COLS, floori(float(cell_index) / FarmCatalog.COLS))
		_plots[i].visible = i < owned
		_plots[i].position = grid.position + cell * step
		_plots[i].set_meta("base_pos", _plots[i].position)
		_place_plant_anchor(i)
	_place_chip()
	_place_dots()
	_sync_work_moons()
	if _edit_mode:
		_show_edit_dots()


func _make_plot(index: int) -> Control:
	var plot := Control.new()
	plot.name = "Plot_%d" % index
	plot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plot.size = Vector2(_plot_px(), _plot_px())
	add_child(plot)
	for layer_name in ["Base", "Ground"]:
		var rect := TextureRect.new()
		rect.name = layer_name
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plot.add_child(rect)
	_set_layer(plot, "Base", FarmCatalog.DRY_DIRT_TEX)
	return plot


func _make_plant_anchor(index: int) -> Node2D:
	var anchor := Node2D.new()
	anchor.name = "Plant_%d" % index
	anchor.y_sort_enabled = false
	_world_layer.add_child(anchor)
	var rect := TextureRect.new()
	rect.name = "Plant"
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	anchor.add_child(rect)
	return anchor


func _plant_node(index: int) -> TextureRect:
	return _plant_anchors[index].get_node("Plant") as TextureRect


## Shows `tex` centered on the plot (null hides the layer). Grown plants stand
## on PLANT_BASE_Y instead, at FarmCatalog.PLANT_ART_SCALE.
func _set_layer(plot: Control, layer_name: String, tex: Texture2D) -> void:
	var rect := plot.get_node(layer_name) as TextureRect
	if rect.texture == tex:
		return
	rect.texture = tex
	rect.visible = tex != null
	if tex == null:
		return
	rect.size = tex.get_size() * (BASE_ART_SCALE if layer_name == "Base" else ART_SCALE)
	rect.position = ((plot.size - rect.size) * 0.5).round()


func _set_plant(index: int, tex: Texture2D) -> void:
	var rect := _plant_node(index)
	var plot := _plots[index]
	if rect.texture == tex:
		return
	rect.texture = tex
	rect.visible = tex != null and plot.visible
	if tex == null:
		return
	if tex != FarmCatalog.SEED_TEX:
		rect.size = tex.get_size() * FarmCatalog.PLANT_ART_SCALE
	else:
		rect.size = tex.get_size() * ART_SCALE
	_place_plant_anchor(index)


## Plant art sits on a Y-sort anchor at the plant's base, so a pet whose feet
## are above that base draws behind the plant.
func _place_plant_anchor(index: int) -> void:
	if index < 0 or index >= _plant_anchors.size():
		return
	var plot := _plots[index]
	var anchor := _plant_anchors[index]
	var rect := _plant_node(index)
	anchor.visible = plot.visible
	rect.visible = plot.visible and rect.texture != null
	if rect.texture == null:
		return
	var local_base := Vector2(plot.size.x * 0.5, plot.size.y * 0.5 + rect.size.y * 0.5)
	if rect.texture != FarmCatalog.SEED_TEX:
		local_base = Vector2(plot.size.x * 0.5, plot.size.y * PLANT_BASE_Y)
	anchor.position = (plot.position + local_base).round()
	rect.position = Vector2(-rect.size.x * 0.5, -rect.size.y).round()


func _refresh_plots() -> void:
	var now := Time.get_unix_time_from_system()
	for i in _plots.size():
		var plot := _plots[i]
		var data := GameState.get_farm_plot(i)
		var stage := FarmCatalog.stage_of(data, now, GameState.challenge_mult("farm"))
		_set_layer(plot, "Ground", FarmCatalog.ground_tex(stage))
		_set_plant(i, FarmCatalog.plant_tex(str(data.get("seed", "")), stage))


## --- Pet work loop ---------------------------------------------------------------


func _process(delta: float) -> void:
	_edit_pulse += delta
	_shake_moving_plot()
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = VISUAL_REFRESH_SECONDS
		_refresh_plots()
	if _pressing and _press_plot >= 0 and _held_plot < 0:
		_press_time += delta
		if _press_time >= HOLD_TO_HARVEST:
			var now := Time.get_unix_time_from_system()
			if FarmCatalog.stage_of(GameState.get_farm_plot(_press_plot), now, GameState.challenge_mult("farm")) == FarmCatalog.Stage.READY:
				_held_plot = _press_plot
				_begin_harvest(_press_plot)
				_show_help_star(_press_pos)
				_hide_chip()
	_tick_harvests(delta)
	for i in _runners.size():
		_load_runner(i)
		_tick_farmer(delta)
		_store_runner()
	_clear_active()
	_sync_work_moons()


## Crescent on a plot only while a farmer is planting, watering, or harvesting it.
func _sync_work_moons() -> void:
	var owned := GameState.get_farm_plot_count()
	for i in _moons.size():
		var moon := _moons[i]
		if i >= owned or not _plot_worked(i):
			moon.hide_moon()
			continue
		moon.show_on(plot_rect(i))


func _plot_worked(index: int) -> bool:
	for runner in _runners:
		if int(runner["phase"]) == Phase.WORKING and int(runner["task_plot"]) == index:
			return true
	return false


func _tick_farmer(delta: float) -> void:
	if _pet == null:
		return
	match _phase:
		Phase.IDLE:
			_think_left -= delta
			if _think_left <= 0.0:
				_think_left = THINK_SECONDS
				if _pick_task():
					return
			var idle_from := _pet.position
			if _pet.walk_toward(idle_spot(), _walk_speed(), delta):
				_pet.stand()
			elif _pet.position.distance_squared_to(idle_from) > 0.01:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WALKING:
			if _pet.walk_toward(_stand_point(_task_plot), _walk_speed(), delta):
				_pet.face(1.0)
				_pet.stand()
				_begin_work()
			else:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_MOVE, delta)
		Phase.WORKING:
			## Harvests finish in _tick_harvests.
			if _task == Task.HARVEST:
				GameState.award_pet_skill_xp(_pet.pet_uid, PetLevels.SKILL_HARVEST, delta)
				return
			_timer -= delta * GameState.circle_delta_pace(CircleBuffs.FARM)
			if _timer <= 0.0:
				_advance_work()


func _pick_task() -> bool:
	var ripe := _nearest_plot(FarmCatalog.Stage.READY)
	if ripe >= 0:
		return _start_task(Task.HARVEST, ripe)
	var dry := _nearest_plot(FarmCatalog.Stage.DRY)
	if dry >= 0:
		return _start_task(Task.WATER, dry)
	var empty := _nearest_assigned_empty()
	if empty < 0:
		return false
	_task_seed = GameState.get_farm_assignment(empty)
	return _start_task(Task.PLANT, empty)


func _nearest_assigned_empty() -> int:
	var now := Time.get_unix_time_from_system()
	var best := -1
	var best_dist := INF
	for i in _plots.size():
		if i >= GameState.get_farm_plot_count():
			continue
		if FarmCatalog.stage_of(GameState.get_farm_plot(i), now, GameState.challenge_mult("farm")) != FarmCatalog.Stage.EMPTY:
			continue
		var seed_id := GameState.get_farm_assignment(i)
		if seed_id.is_empty() or GameState.count_item(seed_id) <= 0:
			continue
		if _plot_claimed(i):
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i)) if _pet != null else float(i)
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _nearest_plot(stage: FarmCatalog.Stage) -> int:
	var now := Time.get_unix_time_from_system()
	var best := -1
	var best_dist := INF
	for i in _plots.size():
		if i >= GameState.get_farm_plot_count():
			continue
		if FarmCatalog.stage_of(GameState.get_farm_plot(i), now, GameState.challenge_mult("farm")) != stage:
			continue
		if _plot_claimed(i):
			continue
		var dist := _pet.position.distance_squared_to(_stand_point(i))
		if dist < best_dist:
			best_dist = dist
			best = i
	return best


func _plot_claimed(index: int) -> bool:
	for i in _runners.size():
		if i == _runner_index:
			continue
		if int(_runners[i]["task_plot"]) == index:
			return true
	return false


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
	var stage := FarmCatalog.stage_of(GameState.get_farm_plot(_task_plot), now, GameState.challenge_mult("farm"))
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
			_begin_harvest(_task_plot)


func _advance_work() -> void:
	match _task:
		Task.PLANT:
			_advance_plant()
		Task.WATER:
			_water(_task_plot)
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


## --- Harvesting (pet and player) --------------------------------------------------


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid) * GameState.circle_delta_pace(CircleBuffs.FARM)


## Counts down from the plant's harvest time, set by whoever starts first.
func _begin_harvest(index: int) -> void:
	if not _harvest_left.has(index):
		var crop := FarmCatalog.crop_for(str(GameState.get_farm_plot(index).get("seed", "")))
		_harvest_left[index] = PlantCatalog.harvest_seconds(crop)
	_update_shake(index)


## Seconds of harvest time removed per second: the player's rises with renown,
## the pet's as its farming level cuts its harvest time; 0 when nobody's on it.
func _harvest_rate(index: int) -> float:
	var rate := 0.0
	for runner in _runners:
		if int(runner["phase"]) == Phase.WORKING and int(runner["task"]) == Task.HARVEST and int(runner["task_plot"]) == index:
			rate += 1.0 / PetLevels.harvest_time_mult(str(runner["uid"]))
	if _held_plot == index:
		rate += GameState.get_harvest_speed()
	return rate * GameState.challenge_mult("farm") * GameState.circle_delta_pace(CircleBuffs.FARM)


func _tick_harvests(delta: float) -> void:
	for index in _harvest_left.keys():
		var rate := _harvest_rate(index)
		if rate <= 0.0:
			continue
		_harvest_left[index] = float(_harvest_left[index]) - delta * rate
		if float(_harvest_left[index]) > 0.0:
			continue
		if _held_plot == index:
			_held_plot = -1
			_hide_help_star()
		_harvest(index)
		for i in _runners.size():
			if int(_runners[i]["task"]) == Task.HARVEST and int(_runners[i]["task_plot"]) == index:
				_load_runner(i)
				_finish_task()
				_store_runner()
		_clear_active()


func _harvest(index: int) -> void:
	_harvest_left.erase(index)
	_stop_plant_shake(index)
	var seed_id := str(GameState.get_farm_plot(index).get("seed", ""))
	var crop := FarmCatalog.crop_for(seed_id)
	GameState.set_farm_plot(index, {})
	_refresh_plots()
	var center := plot_rect(index).get_center()
	if not crop.is_empty():
		var amount := GameState.farm_harvest_count()
		GameState.add_item(crop, amount)
		GameState.note_challenge_gain("farm", crop, amount)
		crop_harvested.emit(crop)
	if randf() < FarmCatalog.seed_chance(seed_id):
		GameState.add_item(seed_id, 1)
		PickupPopup.spawn(self, seed_id, center, 1, 1)
		crop_harvested.emit(seed_id)


func _finish_task() -> void:
	var plot := _task_plot
	_task = Task.NONE
	_task_plot = -1
	_phase = Phase.IDLE
	_think_left = 0.0
	if plot >= 0 and _harvest_left.has(plot):
		_update_shake(plot)


## Shakes the plot's flower while anyone is harvesting it.
func _update_shake(index: int) -> void:
	if _harvest_rate(index) > 0.0:
		_start_plant_shake(index)
	else:
		_stop_plant_shake(index)


func _start_plant_shake(index: int) -> void:
	if _shakes.has(index):
		return
	var node := _plant_node(index)
	var base := node.position
	node.set_meta("shake_base", base)
	var tween := node.create_tween().set_loops()
	tween.tween_property(node, "position", base + Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC)
	tween.tween_property(node, "position", base - Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC * 2.0)
	tween.tween_property(node, "position", base, SHAKE_SWING_SEC)
	_shakes[index] = tween


func _stop_plant_shake(index: int) -> void:
	var tween := _shakes.get(index) as Tween
	if tween == null:
		return
	tween.kill()
	_shakes.erase(index)
	var node := _plant_node(index)
	if node.has_meta("shake_base"):
		node.position = node.get_meta("shake_base")


func is_moving() -> bool:
	return _move_index >= 0


func set_edit_mode(on: bool) -> void:
	_edit_mode = on
	_pressing = false
	_press_plot = -1
	if _held_plot >= 0:
		var released := _held_plot
		_held_plot = -1
		_hide_help_star()
		_update_shake(released)
	_hide_chip()
	if is_moving():
		cancel_move()
	elif on:
		_show_edit_dots()
	else:
		_hide_edit_dots()


func begin_move(index: int) -> void:
	if index < 0 or index >= GameState.get_farm_plot_count():
		return
	_move_index = index
	_hide_chip()
	_show_edit_dots()
	move_changed.emit(true)


func cancel_move() -> void:
	if _move_index < 0:
		return
	_move_index = -1
	layout_plots()
	if _edit_mode:
		_show_edit_dots()
	else:
		_hide_edit_dots()
	move_changed.emit(false)


## Yellow dots stay up for the whole of edit mode. The plot being moved
## hides the dot on itself so the shake is visible.
func _show_edit_dots() -> void:
	_place_dots()
	var moving_cell := GameState.get_farm_plot_cell(_move_index) if is_moving() else -1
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
	for i in FarmCatalog.PLOT_COUNT:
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
	var step := _plot_px() + PLOT_GAP_PX
	var at := Vector2(cell % FarmCatalog.COLS, floori(float(cell) / FarmCatalog.COLS))
	return Rect2(grid.position + at * step, Vector2(_plot_px(), _plot_px()))


func _cell_at(local_point: Vector2) -> int:
	for cell in FarmCatalog.PLOT_COUNT:
		if _cell_rect(cell).has_point(local_point):
			return cell
	return -1


func _on_dot_pressed(cell: int) -> void:
	if not _edit_mode:
		return
	if not is_moving():
		var plot := GameState.farm_plot_at_cell(cell)
		if plot >= 0:
			begin_move(plot)
		return
	if cell == GameState.get_farm_plot_cell(_move_index):
		cancel_move()
		return
	_move_plot_to_cell(cell)


func _move_plot_to_cell(cell: int) -> void:
	if cell < 0 or cell >= FarmCatalog.PLOT_COUNT or _move_index < 0:
		return
	var other := GameState.farm_plot_at_cell(cell)
	for i in _runners.size():
		var plot := int(_runners[i]["task_plot"])
		if plot == _move_index or plot == other:
			_load_runner(i)
			_finish_task()
			_store_runner()
	_clear_active()
	GameState.move_farm_plot(_move_index, cell)
	cancel_move()
	_refresh_plots()


func _shake_moving_plot() -> void:
	if not is_moving() or _move_index < 0 or _move_index >= _plots.size():
		if _edit_mode:
			for dot in _dots:
				dot.modulate = Color.WHITE
		return
	var plot := _plots[_move_index]
	var base: Vector2 = plot.get_meta("base_pos", plot.position)
	plot.position = base + Vector2(sin(_edit_pulse * 16.0) * 4.0, 0.0)
	_place_plant_anchor(_move_index)
	var glow := 0.4 + 0.6 * absf(sin(_edit_pulse * 4.0))
	for dot in _dots:
		dot.modulate = Color(1, 1, 1, glow)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and _held_plot >= 0 and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_show_help_star(motion.position)
		accept_event()
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _edit_mode:
		if button.pressed:
			_edit_tap(button.position)
			accept_event()
		return
	if not button.pressed:
		if _held_plot >= 0:
			var released := _held_plot
			_held_plot = -1
			_hide_help_star()
			_update_shake(released)
			accept_event()
		elif _pressing:
			var released_plot := _press_plot
			_pressing = false
			_press_plot = -1
			if released_plot >= 0:
				_show_chip(released_plot)
			accept_event()
		return
	var point := get_global_transform_with_canvas() * button.position
	var tapped := _pet_at(point)
	if tapped != null:
		_pressing = false
		_press_plot = -1
		accept_event()
		pet_tapped.emit(tapped)
		return
	var plot := _plot_at(button.position)
	if plot < 0:
		_pressing = false
		_press_plot = -1
		_hide_chip()
		return
	_pressing = true
	_press_plot = plot
	_press_time = 0.0
	_press_pos = button.position
	accept_event()


func _show_help_star(local_pos: Vector2) -> void:
	if _help_star == null:
		return
	_help_star.show_at(local_pos)
	move_child(_help_star, get_child_count() - 1)


func _hide_help_star() -> void:
	if _help_star != null:
		_help_star.hide_star()


func _edit_tap(local_point: Vector2) -> void:
	if is_moving():
		var dest := _cell_at(local_point)
		if dest >= 0:
			_move_plot_to_cell(dest)
		else:
			cancel_move()
		return
	var point := get_global_transform_with_canvas() * local_point
	var tapped := _pet_at(point)
	if tapped != null:
		pet_tapped.emit(tapped)
		return
	var plot := _plot_at(local_point)
	if plot >= 0:
		begin_move(plot)
	else:
		_hide_chip()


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


## Plot under a field-local point, preferring a flower that sticks up over the
## plot below it.
func _plot_at(local_point: Vector2) -> int:
	var global_point := get_global_transform() * local_point
	for i in range(_plots.size() - 1, -1, -1):
		var plot := _plots[i]
		if not plot.visible:
			continue
		if plot.get_global_rect().has_point(global_point):
			return i
		var plant := _plant_node(i)
		if plant.visible and plant.get_global_rect().has_point(global_point):
			return i
	return -1


func _build_chip() -> void:
	_chip = Panel.new()
	_chip.name = "AssignmentChip"
	_chip.visible = false
	_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_chip.size = CHIP_SIZE
	_chip.custom_minimum_size = CHIP_SIZE
	_chip.z_index = 10
	var style := StyleBoxFlat.new()
	style.bg_color = CHIP_PAPER
	style.border_color = CHIP_INK
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_chip.add_theme_stylebox_override("panel", style)
	_chip.gui_input.connect(_on_chip_input)
	add_child(_chip)

	_chip_plus = Label.new()
	_chip_plus.name = "Plus"
	_chip_plus.text = "+"
	_chip_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip_plus.add_theme_font_size_override("font_size", 48)
	_chip_plus.add_theme_color_override("font_color", CHIP_INK)
	_chip_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip.add_child(_chip_plus)

	_chip_icon = TextureRect.new()
	_chip_icon.name = "Icon"
	_chip_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chip_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_icon.position = Vector2(16, 6)
	_chip_icon.size = Vector2(64, 64)
	_chip.add_child(_chip_icon)

	_chip_name = Label.new()
	_chip_name.name = "Name"
	_chip_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chip_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chip_name.clip_text = true
	_chip_name.add_theme_font_size_override("font_size", 14)
	_chip_name.add_theme_color_override("font_color", CHIP_INK)
	_chip_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_name.position = Vector2(6, 72)
	_chip_name.size = Vector2(CHIP_SIZE.x - 12, 34)
	_chip.add_child(_chip_name)


func _show_chip(index: int) -> void:
	var changed := _focus != index
	_focus = index
	_fill_chip()
	_chip.visible = true
	_place_chip()
	if changed:
		focus_changed.emit(index)


func refresh_assignment_chip() -> void:
	if _focus < 0 or _chip == null or not _chip.visible:
		return
	_fill_chip()


## Forgets the plot's seed and, if something is growing, puts that seed back
## in the bag. Returns false for an index that isn't a plot.
func clear_plot(index: int) -> bool:
	if index < 0 or index >= GameState.get_farm_plot_count():
		return false
	for i in _runners.size():
		if int(_runners[i]["task_plot"]) == index:
			_load_runner(i)
			_finish_task()
			_store_runner()
	_clear_active()
	if _harvest_left.has(index):
		_harvest_left.erase(index)
		_stop_plant_shake(index)
		if _held_plot == index:
			_held_plot = -1
			_hide_help_star()
	var seed_id := str(GameState.get_farm_plot(index).get("seed", ""))
	if not seed_id.is_empty():
		GameState.add_item(seed_id, 1)
		GameState.set_farm_plot(index, {})
		_refresh_plots()
	GameState.set_farm_assignment(index, "")
	if _focus == index:
		refresh_assignment_chip()
	return true


func dismiss_chip() -> void:
	_hide_chip()


func plot_node(index: int) -> Control:
	return _plots[index] if index >= 0 and index < _plots.size() else null


## The "+" / seed square while it's up, else null.
func shown_chip() -> Control:
	return _chip if _chip != null and _chip.visible else null


func _hide_chip() -> void:
	if _focus < 0 and (_chip == null or not _chip.visible):
		return
	_focus = -1
	if _chip != null:
		_chip.visible = false
	focus_changed.emit(-1)


func _fill_chip() -> void:
	var seed_id := GameState.get_farm_assignment(_focus) if _focus >= 0 else ""
	var crop := FarmCatalog.crop_for(seed_id)
	var chosen := not crop.is_empty()
	_chip_plus.visible = not chosen
	_chip_icon.visible = chosen
	_chip_name.visible = chosen
	if not chosen:
		return
	_chip_icon.texture = ItemCatalog.get_icon(crop)
	_chip_name.text = ItemCatalog.get_display_name(crop)


func _place_chip() -> void:
	if _chip == null or not _chip.visible or _focus < 0 or _focus >= _plots.size():
		return
	var plot := plot_rect(_focus)
	var pos := Vector2(
		plot.get_center().x - CHIP_SIZE.x * 0.5,
		plot.position.y - CHIP_SIZE.y - 6.0
	)
	if pos.y < 4.0:
		pos.y = plot.end.y + 6.0
	pos.x = clampf(pos.x, 4.0, maxf(4.0, size.x - CHIP_SIZE.x - 4.0))
	_chip.position = pos.round()


func _on_chip_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _focus < 0:
		return
	_chip.accept_event()
	assignment_requested.emit(_focus)

