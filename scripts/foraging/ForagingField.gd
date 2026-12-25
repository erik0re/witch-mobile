class_name ForagingField
extends Control
## The foraging screen's play area. A pet walks a generated path; forage items
## scattered over the field are gathered when they come within the pet's gather
## radius (pet stops and the item shakes for its gather time, then the item goes
## into the bag).
##
## Run loop: the pet walks off the right edge, a new path + items appear, and the
## pet walks back in from the left along the path and off the right again.
##
## Each item takes its plant's PlantCatalog harvest time. The player can help:
## pressing and holding an item gathers it too. Each gatherer ticks the item's
## time down at its own rate (the player at 1x, the pet at its farming level),
## so working together adds up. Letting go keeps the progress. While the player
## holds an item, the pet waits on the last path tile instead of walking off. The
## pet's foraging level widens its gather radius and its shop level speeds up
## its walk (PetLevels). Tapping the pet draws that radius as a light circle
## that follows them until the next tap elsewhere.

signal pet_tapped(pet: ScriptedPet)
signal item_gathered(item_id: String)
## A path and its items are on screen and the pet is walking in.
signal path_shown
## The player pressed the item show_hold_hint() lit up (the field is unpaused).
signal hint_item_held

enum State { NONE, LEAVING, FOLLOWING, GATHERING }

## Two-wide dirt path sheet: each path cell is drawn as 2x2 PATH_PART_PX parts.
const PATH_SHEET := preload("res://assets/home/craftpix/sprites/paths_large.png")
const PATH_PART_PX := 16
const PATH_ART_SCALE := 2
## Sheet cell for each quarter of a path cell, indexed by quarter
## (top-left, top-right, bottom-left, bottom-right) then by which of the
## quarter's two outer sides connect to a neighbour cell:
## [neither, horizontal only, vertical only, both].
const PATH_PARTS := [
	[Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 1), Vector2i(3, 3)],
	[Vector2i(4, 7), Vector2i(5, 1), Vector2i(4, 0), Vector2i(4, 1)],
	[Vector2i(1, 4), Vector2i(2, 4), Vector2i(5, 5), Vector2i(5, 4)],
	[Vector2i(6, 6), Vector2i(7, 2), Vector2i(6, 5), Vector2i(6, 2)],
]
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
## Gather radius from the pet to the nearest edge of an item's art, in path tiles.
const GATHER_RADIUS_TILES := 1.5
## Blank gap kept between every path tile and any item's art, in path tiles.
const PATH_BUFFER_TILES := 0.5
## Placement tries per item before giving up on it.
const PLACE_ATTEMPTS := 60
## Chance of a vertical run in each column, and its max length in tiles.
const TURN_CHANCE := 0.45
const MAX_TURN_RUN := 3
const ITEMS_PER_PATH := 5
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
## { node: TextureRect, item_id, harvest_seconds, seed_item_id, seed_chance, center, rect }
## plus, once someone starts gathering it, "left" (seconds) and "shake" (Tween).
var _items: Array[Dictionary] = []
## Item the pet is gathering / the player is holding down on ({} when none).
var _gather_item: Dictionary = {}
var _held_item: Dictionary = {}
## Item lit up by show_hold_hint() ({} when none).
var _hint_item: Dictionary = {}
var _leave_target := Vector2.ZERO
## Pet is standing on the last path tile until the player lets go of an item.
var _waiting_at_exit := false
var _radius_layer: Control
var _show_radius := false
const RADIUS_FILL := Color(0.62, 0.84, 0.48, 0.28)
const RADIUS_EDGE := Color(0.93, 0.98, 0.78, 0.72)


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_path_layer = _make_layer("PathLayer")
	_item_layer = _make_layer("ItemLayer")
	_pet_layer = Node2D.new()
	_pet_layer.name = "PetLayer"
	add_child(_pet_layer)
	_radius_layer = Control.new()
	_radius_layer.name = "GatherRadius"
	_radius_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radius_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_radius_layer.draw.connect(_draw_gather_radius)
	add_child(_radius_layer)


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


func get_pet() -> ScriptedPet:
	return _pet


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
	path_shown.emit()


## Swap which pet is foraging without disturbing the run.
func replace_pet(entry: Dictionary) -> void:
	if _pet == null:
		return
	_spawn_pet(entry, _pet.position)
	if _paused or _state == State.GATHERING:
		_pet.stand()


## Unpausing waits while a hold hint is up; holding the hinted item unpauses.
func set_paused(paused: bool) -> void:
	if not paused and not _hint_item.is_empty():
		return
	_paused = paused
	for item in _items:
		var tween := item.get("shake") as Tween
		if tween != null:
			if paused:
				tween.pause()
			else:
				tween.play()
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
	if _show_radius and _radius_layer != null:
		_radius_layer.queue_redraw()
	if _paused:
		return
	_tick_gathers(delta)
	if _pet == null:
		return
	match _state:
		State.LEAVING:
			if _pet.walk_toward(_leave_target, _walk_speed(), delta):
				_enter_new_path(false)
		State.FOLLOWING:
			_follow(delta)


func _follow(delta: float) -> void:
	var item := _item_in_range()
	if not item.is_empty():
		_state = State.GATHERING
		_gather_item = item
		_pet.stand()
		_begin_gather(item)
		return
	## Walking off regenerates the path and clears its items, so wait on the
	## last path tile while the player is holding one.
	if _route_index == _route.size() - 1 and not _held_item.is_empty():
		if not _waiting_at_exit:
			_waiting_at_exit = true
			_pet.stand()
		return
	_waiting_at_exit = false
	if _pet.walk_toward(_route[_route_index], _walk_speed(), delta):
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
	path_shown.emit()


## Puts the walking-in pet on the first path point a tile in from the left
## edge at once.
func bring_pet_in() -> void:
	if _pet == null or _state != State.FOLLOWING or _route_index > 1:
		return
	for i in range(1, _route.size() - 1):
		if _route[i].x >= _tile_px():
			_pet.position = _route[i]
			_route_index = i + 1
			return


func show_gather_radius(on: bool) -> void:
	_show_radius = on
	if _radius_layer != null:
		_radius_layer.queue_redraw()


## Pauses the field and makes one item glow until the player presses it.
## Returns false if there's no item to hint.
func show_hold_hint() -> bool:
	if _items.is_empty() or not _item_layer.visible:
		return false
	set_paused(true)
	var mid := play_rect.get_center() if play_rect.has_area() else size * 0.5
	var best: Dictionary = _items[0]
	for item in _items:
		if (item["center"] as Vector2).distance_to(mid) < (best["center"] as Vector2).distance_to(mid):
			best = item
	_hint_item = best
	TutorialGlow.start(best["node"] as CanvasItem)
	return true


func hint_item_node() -> CanvasItem:
	return _hint_item.get("node") as CanvasItem


func _end_hold_hint() -> void:
	if _hint_item.is_empty():
		return
	var node := _hint_item["node"] as CanvasItem
	if is_instance_valid(node):
		TutorialGlow.stop(node)
	_hint_item = {}


func _gather_radius() -> float:
	if _pet == null:
		return 0.0
	return GATHER_RADIUS_TILES * _tile_px() * PetLevels.gather_radius_mult(_pet.pet_uid)


## Same point the gather check measures from: just above the pet's feet.
func _gather_center() -> Vector2:
	return _pet.position - Vector2(0.0, FEET_OFFSET_TILES * _tile_px())


func _item_in_range() -> Dictionary:
	if _pet.position.x < 0.0 or _pet.position.x > size.x:
		return {}
	var radius := _gather_radius()
	var body := _gather_center()
	for item in _items:
		var rect: Rect2 = item["rect"]
		if body.distance_to(body.clamp(rect.position, rect.end)) <= radius:
			return item
	return {}


## --- Gathering (pet and player) ---------------------------------------------------


func _circle_job() -> String:
	return CircleBuffs.FORAGE


func _walk_speed() -> float:
	return WALK_SPEED * PetLevels.walk_speed_mult(_pet.pet_uid) * GameState.circle_delta_pace(_circle_job())


## "left" counts down from the plant's harvest time, set by whoever starts first.
func _begin_gather(item: Dictionary) -> void:
	if not item.has("left"):
		item["left"] = float(item["harvest_seconds"])
	_update_shake(item)


## Seconds of harvest time removed per second: the player's rises with renown,
## the pet's as its farming level cuts its harvest time; 0 when nobody's on it.
func _gather_rate(item: Dictionary) -> float:
	var rate := 0.0
	if _state == State.GATHERING and is_same(item, _gather_item) and _pet != null:
		rate += 1.0 / PetLevels.harvest_time_mult(_pet.pet_uid)
	if is_same(item, _held_item):
		rate += GameState.get_harvest_speed()
	return rate * GameState.circle_delta_pace(_circle_job())


func _tick_gathers(delta: float) -> void:
	var targets: Array[Dictionary] = []
	for item in [_gather_item, _held_item]:
		## The same item can be in both slots; tick it once, for everyone on it.
		if item.has("left") and not targets.any(func(t: Dictionary) -> bool: return is_same(t, item)):
			targets.append(item)
	for item in targets:
		item["left"] = float(item["left"]) - delta * _gather_rate(item)
		if float(item["left"]) <= 0.0:
			_finish_gather(item)


## Shakes the item while anyone is gathering it.
func _update_shake(item: Dictionary) -> void:
	var tween := item.get("shake") as Tween
	if _gather_rate(item) > 0.0:
		if tween == null:
			_start_item_shake(item)
	elif tween != null:
		tween.kill()
		item.erase("shake")
		(item["node"] as Control).position = (item["rect"] as Rect2).position


func _start_item_shake(item: Dictionary) -> void:
	var node := item["node"] as Control
	var base := node.position
	var tween := node.create_tween().set_loops()
	tween.tween_property(node, "position", base + Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC)
	tween.tween_property(node, "position", base - Vector2(SHAKE_PX, 0.0), SHAKE_SWING_SEC * 2.0)
	tween.tween_property(node, "position", base, SHAKE_SWING_SEC)
	item["shake"] = tween


func _finish_gather(item: Dictionary) -> void:
	var tween := item.get("shake") as Tween
	if tween != null:
		tween.kill()
	if is_same(item, _held_item):
		_held_item = {}
	if is_same(item, _gather_item):
		_gather_item = {}
		if _state == State.GATHERING:
			_state = State.FOLLOWING
	_items.erase(item)
	(item["node"] as Node).queue_free()
	var item_id := str(item["item_id"])
	var center: Vector2 = item["center"]
	var amount := 1
	if _circle_job() == CircleBuffs.FORAGE:
		amount = GameState.forage_harvest_count(item_id)
	GameState.add_item(item_id, amount)
	PickupPopup.spawn(self, item_id, center, amount)
	item_gathered.emit(item_id)
	var seed_id := str(item["seed_item_id"])
	if not seed_id.is_empty() and _rng.randf() < float(item["seed_chance"]):
		GameState.add_item(seed_id, 1)
		PickupPopup.spawn(self, seed_id, center, 1, 1)
		item_gathered.emit(seed_id)


func _draw_gather_radius() -> void:
	if not _show_radius or _pet == null or _radius_layer == null:
		return
	var center := _gather_center()
	var radius := _gather_radius()
	_radius_layer.draw_circle(center, radius, RADIUS_FILL)
	_radius_layer.draw_arc(center, radius, 0.0, TAU, 72, RADIUS_EDGE, 2.5, true)


func _item_at(local_point: Vector2) -> Dictionary:
	if not _item_layer.visible:
		return {}
	for i in range(_items.size() - 1, -1, -1):
		if (_items[i]["rect"] as Rect2).has_point(local_point):
			return _items[i]
	return {}


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not button.pressed:
		if not _held_item.is_empty():
			var released := _held_item
			_held_item = {}
			_update_shake(released)
			accept_event()
		return
	if _pet != null and Rect2(Vector2.ZERO, size).has_point(_pet.position) \
			and _pet.contains_screen_point(get_global_transform_with_canvas() * button.position):
		accept_event()
		_show_radius = true
		if _radius_layer != null:
			_radius_layer.queue_redraw()
		pet_tapped.emit(_pet)
		return
	_show_radius = false
	if _radius_layer != null:
		_radius_layer.queue_redraw()
	var item := _item_at(button.position)
	if _paused:
		if item.is_empty() or not is_same(item, _hint_item):
			return
		_end_hold_hint()
		set_paused(false)
		hint_item_held.emit()
	if not item.is_empty():
		accept_event()
		_held_item = item
		_begin_gather(item)


## --- Path + item generation ---------------------------------------------------


func _tile_px() -> float:
	return float(PATH_PART_PX * 2 * PATH_ART_SCALE)


func _generate_path() -> void:
	_end_hold_hint()
	_clear_layer(_path_layer)
	_clear_layer(_item_layer)
	_items.clear()
	_held_item = {}
	_gather_item = {}
	var tile := _tile_px()
	var area := play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)
	var cols := maxi(2, ceili(area.size.x / tile))
	var rows := maxi(3, floori(area.size.y / tile))
	var origin := Vector2(
		area.position.x + (area.size.x - cols * tile) * 0.5,
		area.position.y + (area.size.y - rows * tile) * 0.5
	).round()

	var cells: Array[Vector2i] = []
	var feet := Vector2(0.0, FEET_OFFSET_TILES * tile)
	_route.clear()
	_layout_route(cells, cols, rows, origin, tile, feet)
	_scatter_items(cells, origin, tile, area)


func _layout_route(cells: Array[Vector2i], cols: int, rows: int, origin: Vector2, tile: float, feet: Vector2) -> void:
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

	_route.append(Vector2(-OFFSCREEN_PX, _cell_center(cells[0], origin, tile).y) + feet)
	for i in cells.size():
		var prev := cells[i] + Vector2i.LEFT if i == 0 else cells[i - 1]
		var next := cells[i] + Vector2i.RIGHT if i == cells.size() - 1 else cells[i + 1]
		_add_path_cell(cells[i], [prev - cells[i], next - cells[i]], origin, tile)
		_route.append(_cell_center(cells[i], origin, tile) + feet)
	_route.append(Vector2(size.x + OFFSCREEN_PX, _route[_route.size() - 1].y))


func _roll_find() -> Dictionary:
	return ForageCatalog.pick(_rng, GameState.forage_level)


## Items grow anywhere in `area`, never on the path or within PATH_BUFFER_TILES
## of it and never overlapping each other. Only those that end up within the
## pet's gather radius of the path get picked by the pet; the player can hold
## any of them.
func _scatter_items(path: Array[Vector2i], origin: Vector2, tile: float, area: Rect2) -> void:
	var buffer := PATH_BUFFER_TILES * tile
	var keep_out: Array[Rect2] = []
	for cell in path:
		keep_out.append(Rect2(origin + Vector2(cell) * tile, Vector2(tile, tile)).grow(buffer))
	for _i in ITEMS_PER_PATH:
		var forage := _roll_find()
		var tex: Texture2D = forage["tex"]
		var item_size := tex.get_size() * ForageCatalog.ITEM_ART_SCALE
		var room := area.size - item_size
		if room.x < 0.0 or room.y < 0.0:
			continue
		for _attempt in PLACE_ATTEMPTS:
			var top_left := area.position + Vector2(_rng.randf_range(0.0, room.x), _rng.randf_range(0.0, room.y))
			var rect := Rect2(top_left.floor(), item_size)
			if not area.encloses(rect) or _rect_hits(rect, keep_out):
				continue
			keep_out.append(rect)
			var center := rect.get_center()
			_items.append({
				"node": _add_tile(_item_layer, tex, center, ForageCatalog.ITEM_ART_SCALE),
				"item_id": str(forage["item_id"]),
				"harvest_seconds": PlantCatalog.harvest_seconds(str(forage["item_id"])),
				"seed_item_id": str(forage.get("seed_item_id", "")),
				"seed_chance": float(forage.get("seed_chance", 0.0)),
				"center": center,
				"rect": rect,
			})
			break


func _rect_hits(rect: Rect2, others: Array[Rect2]) -> bool:
	for other in others:
		if rect.intersects(other):
			return true
	return false


## Draws one path cell from four sheet parts, picked by which sides (`links`,
## unit offsets to the neighbouring path cells) the path continues through.
func _add_path_cell(cell: Vector2i, links: Array, origin: Vector2, tile: float) -> void:
	var part_px := tile * 0.5
	for quarter in 4:
		var q := Vector2i(quarter % 2, quarter >> 1)
		var h_open := links.has(Vector2i.LEFT if q.x == 0 else Vector2i.RIGHT)
		var v_open := links.has(Vector2i.UP if q.y == 0 else Vector2i.DOWN)
		var part: Vector2i = PATH_PARTS[quarter][int(h_open) + 2 * int(v_open)]
		var tex := AtlasTexture.new()
		tex.atlas = PATH_SHEET
		tex.region = Rect2(Vector2(part * PATH_PART_PX), Vector2(PATH_PART_PX, PATH_PART_PX))
		var top_left := origin + Vector2(cell) * tile + Vector2(q) * part_px
		_add_tile(_path_layer, tex, top_left + Vector2(part_px, part_px) * 0.5, PATH_ART_SCALE)


func _cell_center(cell: Vector2i, origin: Vector2, tile: float) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * tile


func _add_tile(layer: Control, tex: Texture2D, center: Vector2, art_scale: int = ART_SCALE) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = tex.get_size() * art_scale
	rect.position = center - rect.size * 0.5
	layer.add_child(rect)
	return rect


func _clear_layer(layer: Control) -> void:
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
