class_name ForagingField
extends Control
## The foraging screen's play area. A pet walks a generated left-to-right path;
## forage items scattered near the path are gathered when they come within the
## pet's gather radius (pet stops and the item shakes for its gather time, then
## the item goes into the bag).
##
## Run loop: the pet walks off the right edge, a new path + items appear, and the
## pet walks back in from the left along the path and off the right again.

signal pet_tapped
signal item_gathered(item_id: String)

enum State { NONE, LEAVING, FOLLOWING, GATHERING }

const PATH_TEX := preload("res://assets/foraging/path_tile.png")
const ART_SCALE := 4
const PET_SCALE := 3.0
const WALK_SPEED := 80.0
## Gathered item shake: horizontal jiggle of this many px, one swing per SHAKE_SWING_SEC.
const SHAKE_PX := 3.0
const SHAKE_SWING_SEC := 0.06
## Pet feet sit this far below a path tile's center (fraction of a tile).
const FEET_OFFSET_TILES := 0.3
## How far past the screen edges the pet starts / finishes.
const OFFSCREEN_PX := 64.0
## Gather radius from the pet to an item's center, in path tiles.
const GATHER_RADIUS_TILES := 1.5
## Chance of a vertical run in each column, and its max length in tiles.
const TURN_CHANCE := 0.45
const MAX_TURN_RUN := 3
const ITEMS_PER_PATH := 5
## Share of items placed right beside the path (the rest are one tile farther).
const NEAR_ITEM_SHARE := 0.7

## Region the path and items are generated in, in field-local px.
var play_rect := Rect2()

var _rng := RandomNumberGenerator.new()
var _path_layer: Control
var _item_layer: Control
var _pet_layer: Node2D
var _pet: ScriptedPet
var _state := State.NONE
var _paused := false
var _route: Array[Vector2] = []
var _route_index := 0
## { node: TextureRect, item_id, gather_seconds, seed_item_id, seed_chance, center }
var _items: Array[Dictionary] = []
var _gather_item: Dictionary = {}
var _gather_left := 0.0
var _shake_tween: Tween
var _leave_target := Vector2.ZERO


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_path_layer = _make_layer("PathLayer")
	_item_layer = _make_layer("ItemLayer")
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FORAGING, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FORAGING, false)


func _make_layer(layer_name: String) -> Control:
	var layer := Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


func has_pet() -> bool:
	return _pet != null


func get_state() -> State:
	return _state


func is_paused() -> bool:
	return _paused


## First send-off: the pet appears at `from`, walks off the right edge, and the
## path is revealed once it's gone.
func start(entry: Dictionary, from: Vector2) -> void:
	_spawn_pet(entry, from)
	_generate_path()
	_path_layer.visible = false
	_item_layer.visible = false
	_begin_leaving()


## Foraging already active (e.g. scene re-entered): path is shown and the pet
## walks in from the left.
func resume(entry: Dictionary) -> void:
	_generate_path()
	_spawn_pet(entry, _route[0])
	_state = State.FOLLOWING
	_route_index = 1


## Swap which pet is foraging without disturbing the run.
func replace_pet(entry: Dictionary) -> void:
	if _pet == null:
		return
	_spawn_pet(entry, _pet.position)
	if _paused or _state == State.GATHERING:
		_pet.stand()


func set_paused(paused: bool) -> void:
	_paused = paused
	if _shake_tween != null:
		if paused:
			_shake_tween.pause()
		else:
			_shake_tween.play()
	if _pet != null and paused:
		_pet.stand()


func _spawn_pet(entry: Dictionary, pos: Vector2) -> void:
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


func _begin_leaving() -> void:
	_state = State.LEAVING
	_leave_target = Vector2(size.x + OFFSCREEN_PX, _pet.position.y)


func _process(delta: float) -> void:
	if _pet == null or _paused:
		return
	match _state:
		State.LEAVING:
			if _pet.walk_toward(_leave_target, WALK_SPEED, delta):
				_enter_new_path(false)
		State.FOLLOWING:
			_follow(delta)
		State.GATHERING:
			_gather_left -= delta
			if _gather_left <= 0.0:
				_finish_gather()


func _follow(delta: float) -> void:
	var item := _item_in_range()
	if not item.is_empty():
		_state = State.GATHERING
		_gather_item = item
		_gather_left = float(item["gather_seconds"])
		_pet.stand()
		_start_item_shake(item["node"])
		return
	if _pet.walk_toward(_route[_route_index], WALK_SPEED, delta):
		_route_index += 1
		if _route_index >= _route.size():
			_enter_new_path(true)


## The pet is off the right edge: show a (new) path + items and walk back in.
func _enter_new_path(regenerate: bool) -> void:
	if regenerate:
		_generate_path()
	_path_layer.visible = true
	_item_layer.visible = true
	_pet.position = _route[0]
	_route_index = 1
	_state = State.FOLLOWING


func _item_in_range() -> Dictionary:
	if _pet.position.x < 0.0 or _pet.position.x > size.x:
		return {}
	var radius := GATHER_RADIUS_TILES * _tile_px()
	var body := _pet.position - Vector2(0.0, FEET_OFFSET_TILES * _tile_px())
	for item in _items:
		if body.distance_to(item["center"]) <= radius:
			return item
	return {}


func _start_item_shake(node: Control) -> void:
	var base := node.position
	_shake_tween = node.create_tween().set_loops()
	_shake_tween.tween_property(node, "position", base + Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC)
	_shake_tween.tween_property(node, "position", base - Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC * 2.0)
	_shake_tween.tween_property(node, "position", base, SHAKE_SWING_SEC)


func _finish_gather() -> void:
	if _shake_tween != null:
		_shake_tween.kill()
		_shake_tween = null
	var item := _gather_item
	_gather_item = {}
	_items.erase(item)
	(item["node"] as Node).queue_free()
	var item_id := str(item["item_id"])
	var center: Vector2 = item["center"]
	GameState.add_item(item_id, 1)
	PickupPopup.spawn(self, item_id, center)
	item_gathered.emit(item_id)
	var seed_id := str(item["seed_item_id"])
	if not seed_id.is_empty() and _rng.randf() < float(item["seed_chance"]):
		GameState.add_item(seed_id, 1)
		PickupPopup.spawn(self, seed_id, center, 1, 1)
		item_gathered.emit(seed_id)
	_state = State.FOLLOWING


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if _pet == null or not Rect2(Vector2.ZERO, size).has_point(_pet.position):
		return
	if _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		pet_tapped.emit()


## --- Path + item generation ---------------------------------------------------


func _tile_px() -> float:
	return float(PATH_TEX.get_width() * ART_SCALE)


func _generate_path() -> void:
	_clear_layer(_path_layer)
	_clear_layer(_item_layer)
	_items.clear()
	var tile := _tile_px()
	var area := play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)
	var cols := maxi(2, ceili(area.size.x / tile))
	var rows := maxi(3, floori(area.size.y / tile))
	var origin := Vector2(
		area.position.x + (area.size.x - cols * tile) * 0.5,
		area.position.y + (area.size.y - rows * tile) * 0.5
	)

	var cells: Array[Vector2i] = []
	var row := _rng.randi_range(floori(rows * 0.25), rows - 1 - floori(rows * 0.25))
	## Turns never happen in back-to-back columns (or the first / last one), so
	## the path stays one tile wide and enters / exits horizontally.
	var turned_last := true
	for col in cols:
		cells.append(Vector2i(col, row))
		if col == cols - 1 or turned_last or _rng.randf() >= TURN_CHANCE:
			turned_last = false
			continue
		turned_last = true
		var dir := -1 if _rng.randf() < 0.5 else 1
		for _i in _rng.randi_range(1, MAX_TURN_RUN):
			if row + dir < 0 or row + dir >= rows:
				break
			row += dir
			cells.append(Vector2i(col, row))

	var feet := Vector2(0.0, FEET_OFFSET_TILES * tile)
	_route.clear()
	_route.append(Vector2(-OFFSCREEN_PX, _cell_center(cells[0], origin, tile).y) + feet)
	for cell in cells:
		_add_tile(_path_layer, PATH_TEX, _cell_center(cell, origin, tile))
		_route.append(_cell_center(cell, origin, tile) + feet)
	_route.append(Vector2(size.x + OFFSCREEN_PX, _route[_route.size() - 1].y))

	_scatter_items(cells, cols, rows, origin, tile)


func _scatter_items(path: Array[Vector2i], cols: int, rows: int, origin: Vector2, tile: float) -> void:
	var near: Array[Vector2i] = []
	var far: Array[Vector2i] = []
	for col in cols:
		for row in rows:
			var cell := Vector2i(col, row)
			var dist := _distance_to_path(cell, path)
			if dist == 1:
				near.append(cell)
			elif dist == 2:
				far.append(cell)
	near.shuffle()
	far.shuffle()
	for _i in ITEMS_PER_PATH:
		var pool := near if (_rng.randf() < NEAR_ITEM_SHARE and not near.is_empty()) or far.is_empty() else far
		if pool.is_empty():
			break
		var cell: Vector2i = pool.pop_back()
		var forage := ForageCatalog.pick(_rng)
		var jitter := Vector2(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.15, 0.15)) * tile
		var center := _cell_center(cell, origin, tile) + jitter
		var node := _add_tile(_item_layer, forage["tex"], center)
		_items.append({
			"node": node,
			"item_id": str(forage["item_id"]),
			"gather_seconds": float(forage["gather_seconds"]),
			"seed_item_id": str(forage.get("seed_item_id", "")),
			"seed_chance": float(forage.get("seed_chance", 0.0)),
			"center": center,
		})


## Chebyshev distance from `cell` to the nearest path cell.
func _distance_to_path(cell: Vector2i, path: Array[Vector2i]) -> int:
	var best := 1 << 30
	for p in path:
		best = mini(best, maxi(absi(cell.x - p.x), absi(cell.y - p.y)))
	return best


func _cell_center(cell: Vector2i, origin: Vector2, tile: float) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * tile


func _add_tile(layer: Control, tex: Texture2D, center: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = tex.get_size() * ART_SCALE
	rect.position = center - rect.size * 0.5
	layer.add_child(rect)
	return rect


func _clear_layer(layer: Control) -> void:
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
