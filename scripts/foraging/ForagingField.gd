class_name ForagingField
extends Control
## The foraging screen's play area. Pets come in at the entrance, walk to the
## nearest free harvestable, pick that one item, then the next nearest. A pet
## with nothing free left walks over and helps finish an item another pet is
## already gathering. When nothing is left they walk out at the exit, a new
## scatter appears, and they come back in.
##
## Each item takes its plant's PlantCatalog harvest time. The player can help:
## pressing and holding an item gathers it too. Each gatherer ticks the item's
## time down at its own rate (the player at 1x, the pet at its farming level),
## so working together adds up. Letting go keeps the progress. The pet's
## foraging level and its shop level both speed up its walk (PetLevels).
## Tapping the pet opens its card.

signal pet_tapped(pet: ScriptedPet)
signal item_gathered(item_id: String)
## Items are on screen and a pet is walking in from the entrance.
signal path_shown
## The player pressed the item show_hold_hint() lit up (the field is unpaused).
signal hint_item_held

enum State { NONE, ENTERING, SEEKING, GATHERING, LEAVING, WAITING }

const PET_SCALE := 3.0
const WALK_SPEED := 80.0
## Gathered item shake: horizontal jiggle of this many px, one swing per SHAKE_SWING_SEC.
const SHAKE_PX := 3.0
const SHAKE_SWING_SEC := 0.06
## Pet feet sit this far below an item's center.
const FEET_OFFSET_PX := 18.0
## How close the pet must get before it starts harvesting.
const ARRIVE_PX := 8.0
## Placement tries per item before giving up on it.
const PLACE_ATTEMPTS := 60
const ITEMS_PER_FIELD := 5
## Blank gap kept between item art, and around the entrance and exit spots.
const ITEM_GAP_PX := 10.0
const SPOT_RADIUS := 16.0
## Region items are scattered in, in field-local px.
var play_rect := Rect2()

var _rng := RandomNumberGenerator.new()
## Plants and pets share this layer. Y-sort uses each plant's base and each pet's feet.
var _world_layer: Node2D
## Each runner: { pet, uid, state, target }
var _runners: Array[Dictionary] = []
var _paused := false
## { node: TextureRect, item_id, harvest_seconds, seed_item_id, seed_chance, center, rect, claimed }
## plus, once someone starts gathering it, "left" (seconds) and "shake" (Tween).
var _items: Array[Dictionary] = []
## Item the player is holding down on ({} when none).
var _held_item: Dictionary = {}
## Item lit up by show_hold_hint() ({} when none).
var _hint_item: Dictionary = {}
var _field_live := false
## Go was pressed: finds stay on screen, nobody harvests, pets walk to the exit.
var _leaving_level := false
var _help_star: HarvestHelpStar
const PATH_PART_PX := 16
const PATH_ART_SCALE := 2


func _ready() -> void:
	_rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_world_layer = Node2D.new()
	_world_layer.name = "WorldLayer"
	_world_layer.y_sort_enabled = true
	add_child(_world_layer)
	_help_star = HarvestHelpStar.new()
	_help_star.name = "HarvestHelpStar"
	_help_star.z_index = 12
	add_child(_help_star)


func _enter_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FORAGING, true)


func _exit_tree() -> void:
	GameState.set_job_live(IdleSim.JOB_FORAGING, false)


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


## First send-off: items appear and the pet walks in at the entrance.
func start(entry: Dictionary, _from: Vector2 = Vector2.ZERO) -> void:
	_begin_field()
	_add_runner(entry, entrance_point())
	path_shown.emit()


## Foraging already active (e.g. scene re-entered): items are shown and each
## pet walks in from the entrance.
func resume(entry: Dictionary) -> void:
	resume_pets([entry])


func resume_pets(entries: Array) -> void:
	_begin_field()
	for entry in entries:
		if entry is Dictionary and not (entry as Dictionary).is_empty():
			_add_runner(entry, entrance_point())
	if has_pet():
		path_shown.emit()


## Swap which pet is foraging without disturbing the run.
func replace_pet(entry: Dictionary, old_uid: String = "") -> void:
	var runner := _runner_for(old_uid)
	if runner.is_empty() and not _runners.is_empty():
		runner = _runners[0]
	if runner.is_empty():
		start(entry)
		return
	var pos: Vector2 = (runner["pet"] as ScriptedPet).position
	_free_runner_pet(runner)
	runner["uid"] = str(entry.get("uid", ""))
	runner["pet"] = _spawn_pet(entry, pos)
	if _paused or int(runner["state"]) == State.GATHERING:
		(runner["pet"] as ScriptedPet).stand()


## Adds another forager at the entrance. Already-present pets stay put.
func add_pet(entry: Dictionary) -> void:
	var uid := str(entry.get("uid", ""))
	if uid.is_empty() or not _runner_for(uid).is_empty():
		return
	if not _field_live:
		_begin_field()
	_add_runner(entry, entrance_point())


## Drops a forager who went home. The rest keep harvesting.
func remove_pet(uid: String) -> void:
	for i in range(_runners.size() - 1, -1, -1):
		if str(_runners[i]["uid"]) != uid:
			continue
		_release_claim(_runners[i])
		_free_runner_pet(_runners[i])
		_runners.remove_at(i)


## Match the field's pets to the pets currently assigned to the job.
func sync_pets(entries: Array) -> void:
	var want: Dictionary = {}
	for entry in entries:
		if entry is Dictionary:
			want[str((entry as Dictionary).get("uid", ""))] = entry
	for i in range(_runners.size() - 1, -1, -1):
		if not want.has(str(_runners[i]["uid"])):
			remove_pet(str(_runners[i]["uid"]))
	if not _field_live and not want.is_empty():
		_begin_field()
	for uid in want:
		if _runner_for(str(uid)).is_empty():
			_add_runner(want[uid], entrance_point())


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
	if paused:
		for runner in _runners:
			(runner["pet"] as ScriptedPet).stand()


func _begin_field() -> void:
	_scatter_items()
	_world_layer.visible = true
	_field_live = true


func _add_runner(entry: Dictionary, pos: Vector2) -> void:
	var pet := _spawn_pet(entry, pos)
	_runners.append({
		"pet": pet,
		"uid": str(entry.get("uid", "")),
		"state": State.ENTERING,
		"target": {},
	})


func _spawn_pet(entry: Dictionary, pos: Vector2) -> ScriptedPet:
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
	return pet


func _free_runner_pet(runner: Dictionary) -> void:
	var pet := runner.get("pet") as ScriptedPet
	if pet != null:
		pet.queue_free()
	runner["pet"] = null


func _runner_for(uid: String) -> Dictionary:
	if uid.is_empty():
		return {}
	for runner in _runners:
		if str(runner["uid"]) == uid:
			return runner
	return {}


func entrance_point() -> Vector2:
	var area := _area()
	return Vector2(area.position.x + SPOT_RADIUS, area.get_center().y)


func exit_point() -> Vector2:
	var area := _area()
	return Vector2(area.end.x - SPOT_RADIUS, area.get_center().y)


func _area() -> Rect2:
	return play_rect if play_rect.has_area() else Rect2(Vector2.ZERO, size)


func _process(delta: float) -> void:
	if _paused:
		return
	_tick_gathers(delta)
	for runner in _runners:
		_tick_runner(runner, delta)
	_sync_work_moons()
	_maybe_refresh_field()


func _tick_runner(runner: Dictionary, delta: float) -> void:
	var pet := runner["pet"] as ScriptedPet
	if pet == null:
		return
	var state := int(runner["state"])
	if state == State.GATHERING:
		var target: Dictionary = runner["target"]
		if target.is_empty() or not _items.has(target):
			runner["target"] = {}
			runner["state"] = State.SEEKING
		else:
			pet.stand()
			GameState.award_pet_skill_xp(
				str(runner["uid"]),
				PetLevels.gather_skill_for(str(target.get("item_id", ""))),
				delta
			)
			return
	if state == State.LEAVING:
		if pet.walk_toward(exit_point(), _walk_speed(runner), delta):
			runner["state"] = State.WAITING
			pet.stand()
		else:
			GameState.award_pet_skill_xp(str(runner["uid"]), PetLevels.SKILL_MOVE, delta)
		return
	if state == State.WAITING:
		_seek(runner, delta)
		return
	if state == State.ENTERING:
		var inside := entrance_point() + _inward()
		if pet.walk_toward(inside, _walk_speed(runner), delta):
			runner["state"] = State.SEEKING
		else:
			GameState.award_pet_skill_xp(str(runner["uid"]), PetLevels.SKILL_MOVE, delta)
		return
	var before := pet.position
	_seek(runner, delta)
	if pet.position.distance_squared_to(before) > 0.01:
		GameState.award_pet_skill_xp(str(runner["uid"]), PetLevels.SKILL_MOVE, delta)


func _inward() -> Vector2:
	return Vector2(SPOT_RADIUS + 8.0, 0.0)


func _seek(runner: Dictionary, delta: float) -> void:
	var pet := runner["pet"] as ScriptedPet
	if _leaving_level:
		if int(runner["state"]) == State.WAITING:
			pet.stand()
			return
		runner["state"] = State.LEAVING
		return
	var target: Dictionary = runner["target"]
	if target.is_empty() or not _items.has(target):
		_release_claim(runner)
		target = _nearest_free(pet.position, str(runner["uid"]))
		if target.is_empty():
			target = _nearest_help(pet.position, str(runner["uid"]))
		runner["target"] = target
		if target.is_empty():
			if _items.is_empty() and _held_item.is_empty():
				## Already at the exit: stay put so the field can refresh.
				## Sending a waiting pet back to LEAVING makes two pets
				## alternate and never both wait on the same frame.
				if int(runner["state"]) == State.WAITING:
					pet.stand()
					return
				runner["state"] = State.LEAVING
			else:
				runner["state"] = State.WAITING
				pet.stand()
			return
		if str(target.get("claimed", "")).is_empty():
			target["claimed"] = str(runner["uid"])
	runner["state"] = State.SEEKING
	var dest: Vector2 = (target["center"] as Vector2) + Vector2(0.0, FEET_OFFSET_PX)
	if pet.position.distance_to(dest) <= ARRIVE_PX or pet.walk_toward(dest, _walk_speed(runner), delta):
		runner["state"] = State.GATHERING
		pet.stand()
		_begin_gather(target)


## Closest unclaimed item, or one this pet already claimed. Distance is from
## the pet's feet to the item's center.
func _nearest_free(from: Vector2, uid: String) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for item in _items:
		var claimed := str(item.get("claimed", ""))
		if not claimed.is_empty() and claimed != uid:
			continue
		var d := from.distance_squared_to(item["center"] as Vector2)
		if d < best_d:
			best_d = d
			best = item
	return best


## Closest item another pet is already gathering, for a pet with nothing free.
func _nearest_help(from: Vector2, uid: String) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for item in _items:
		if not _item_being_gathered(item, uid):
			continue
		var d := from.distance_squared_to(item["center"] as Vector2)
		if d < best_d:
			best_d = d
			best = item
	return best


func _item_being_gathered(item: Dictionary, uid: String) -> bool:
	for runner in _runners:
		if str(runner["uid"]) == uid:
			continue
		if int(runner["state"]) == State.GATHERING and is_same(item, runner.get("target", {})):
			return true
	return false


func _release_claim(runner: Dictionary) -> void:
	var target: Dictionary = runner.get("target", {})
	if not target.is_empty() and str(target.get("claimed", "")) == str(runner["uid"]):
		target["claimed"] = ""
	runner["target"] = {}


func _maybe_refresh_field() -> void:
	if _leaving_level:
		if not _field_live or _runners.is_empty():
			return
		for runner in _runners:
			if int(runner["state"]) != State.WAITING:
				return
		_leaving_level = false
		_scatter_items()
		_world_layer.visible = true
		for runner in _runners:
			var pet := runner["pet"] as ScriptedPet
			pet.position = entrance_point()
			runner["state"] = State.ENTERING
			runner["target"] = {}
		path_shown.emit()
		return
	if not _field_live or not _items.is_empty() or not _held_item.is_empty():
		return
	if _runners.is_empty():
		return
	for runner in _runners:
		var state := int(runner["state"])
		if state != State.WAITING and state != State.LEAVING:
			return
		if state == State.LEAVING:
			return
	_scatter_items()
	_world_layer.visible = true
	for runner in _runners:
		var pet := runner["pet"] as ScriptedPet
		pet.position = entrance_point()
		runner["state"] = State.ENTERING
		runner["target"] = {}
	path_shown.emit()


## Stops every harvest on this screen and sends the pets out the exit.
## The current finds stay visible until the pets have left and the next
## scatter, on the level chosen before this call, replaces them.
func leave_for_new_level() -> void:
	_end_hold_hint()
	_held_item = {}
	_hide_help_star()
	_leaving_level = true
	for item in _items:
		_update_shake(item)
	for runner in _runners:
		_release_claim(runner)
		var pet := runner["pet"] as ScriptedPet
		if pet != null:
			pet.stand()
		runner["state"] = State.LEAVING
	if _runners.is_empty() and _field_live:
		_leaving_level = false
		_scatter_items()
		_world_layer.visible = true


## Puts a walking-in pet a short step inside the entrance.
func bring_pet_in() -> void:
	for runner in _runners:
		if int(runner["state"]) != State.ENTERING:
			continue
		var pet := runner["pet"] as ScriptedPet
		pet.position = entrance_point() + _inward()
		runner["state"] = State.SEEKING


## Pauses the field and makes one item glow until the player presses it.
## Returns false if there's no item to hint.
func show_hold_hint() -> bool:
	if _items.is_empty() or not _world_layer.visible:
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


## --- Gathering (pet and player) ---------------------------------------------------


func _circle_job() -> String:
	return CircleBuffs.FORAGE


func _reach_mult(_uid: String) -> float:
	return PetLevels.gather_radius_mult()


func _walk_speed(runner: Dictionary) -> float:
	var uid := str(runner["uid"])
	return WALK_SPEED * PetLevels.walk_speed_mult(uid) * GameState.circle_delta_pace(_circle_job())


## "left" counts down from the plant's harvest time, set by whoever starts first.
func _begin_gather(item: Dictionary) -> void:
	if not item.has("left"):
		item["left"] = float(item["harvest_seconds"])
	_update_shake(item)


## Seconds of harvest time removed per second: the player's rises with renown,
## each pet's as its farming level cuts its harvest time; 0 when nobody's on it.
func _gather_rate(item: Dictionary) -> float:
	if _leaving_level:
		return 0.0
	var rate := 0.0
	for runner in _runners:
		if int(runner["state"]) == State.GATHERING and is_same(item, runner["target"]):
			rate += 1.0 / PetLevels.gather_time_mult(str(runner["uid"]), str(item.get("item_id", "")))
	if is_same(item, _held_item):
		rate += GameState.get_harvest_speed()
	var work := "mine" if _circle_job() == CircleBuffs.MINE else "forage"
	return rate * GameState.challenge_mult(work) * GameState.circle_delta_pace(_circle_job())


func _tick_gathers(delta: float) -> void:
	var targets: Array[Dictionary] = []
	for item in _items:
		if item.has("left"):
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
		(item["node"] as Control).position = item["art_pos"] as Vector2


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
		_hide_help_star()
	for runner in _runners:
		if is_same(item, runner.get("target", {})):
			runner["target"] = {}
			if int(runner["state"]) == State.GATHERING:
				runner["state"] = State.SEEKING
	_items.erase(item)
	(item["anchor"] as Node).queue_free()
	var moon := item.get("moon") as WorkMoon
	if moon != null:
		moon.queue_free()
	var item_id := str(item["item_id"])
	var center: Vector2 = item["center"]
	var amount := 1
	if _circle_job() == CircleBuffs.FORAGE:
		amount = GameState.forage_harvest_count(item_id)
	GameState.add_item(item_id, amount)
	var gain_kind := "mine" if _circle_job() == CircleBuffs.MINE else "forage"
	GameState.note_challenge_gain(gain_kind, item_id, amount)
	item_gathered.emit(item_id)
	var seed_id := str(item["seed_item_id"])
	if not seed_id.is_empty() and _rng.randf() < float(item["seed_chance"]):
		GameState.add_item(seed_id, 1)
		PickupPopup.spawn_gain(self, seed_id, center, 1, 1)
		item_gathered.emit(seed_id)
	for runner in _runners:
		if int(runner["state"]) == State.WAITING:
			runner["state"] = State.SEEKING


func _item_at(local_point: Vector2) -> Dictionary:
	if not _world_layer.visible:
		return {}
	for i in range(_items.size() - 1, -1, -1):
		if (_items[i]["rect"] as Rect2).has_point(local_point):
			return _items[i]
	return {}


func _pet_at(local_point: Vector2) -> ScriptedPet:
	var screen := get_global_transform_with_canvas() * local_point
	var best: ScriptedPet = null
	var best_d := INF
	for runner in _runners:
		var pet := runner["pet"] as ScriptedPet
		if pet == null or not pet.contains_screen_point(screen):
			continue
		var d := pet.position.distance_squared_to(local_point)
		if d < best_d:
			best_d = d
			best = pet
	return best


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and not _held_item.is_empty() and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_show_help_star(motion.position)
		accept_event()
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if not button.pressed:
		if not _held_item.is_empty():
			var released := _held_item
			_held_item = {}
			_hide_help_star()
			_update_shake(released)
			accept_event()
		return
	var tapped := _pet_at(button.position)
	if tapped != null:
		accept_event()
		pet_tapped.emit(tapped)
		return
	var item := _item_at(button.position)
	if _paused:
		if item.is_empty() or not is_same(item, _hint_item):
			return
		_end_hold_hint()
		set_paused(false)
		hint_item_held.emit()
	if _leaving_level:
		return
	if not item.is_empty():
		accept_event()
		_held_item = item
		_begin_gather(item)
		_show_help_star(button.position)


## --- Item generation ---------------------------------------------------


func _show_help_star(local_pos: Vector2) -> void:
	if _help_star == null:
		return
	_help_star.show_at(local_pos)
	move_child(_help_star, get_child_count() - 1)


func _hide_help_star() -> void:
	if _help_star != null:
		_help_star.hide_star()


func _tile_px() -> float:
	return float(PATH_PART_PX * 2 * PATH_ART_SCALE)


func _roll_find() -> Dictionary:
	return ForageCatalog.pick(_rng, GameState.forage_level)


## Items grow anywhere in the play area, never overlapping each other and never
## covering the entrance or the exit. The pet walks to the nearest free one.
func _scatter_items() -> void:
	_end_hold_hint()
	_clear_items()
	_items.clear()
	_held_item = {}
	_hide_help_star()
	for runner in _runners:
		runner["target"] = {}
		if int(runner["state"]) == State.GATHERING:
			runner["state"] = State.SEEKING
	var area := _area()
	var keep_out: Array[Rect2] = [
		Rect2(entrance_point() - Vector2(SPOT_RADIUS, SPOT_RADIUS), Vector2(SPOT_RADIUS, SPOT_RADIUS) * 2.0).grow(ITEM_GAP_PX),
		Rect2(exit_point() - Vector2(SPOT_RADIUS, SPOT_RADIUS), Vector2(SPOT_RADIUS, SPOT_RADIUS) * 2.0).grow(ITEM_GAP_PX),
	]
	for _i in ITEMS_PER_FIELD:
		var forage := _roll_find()
		var tex: Texture2D = forage["tex"]
		var item_size := tex.get_size() * ForageCatalog.ITEM_ART_SCALE
		var room := area.size - item_size
		if room.x < 0.0 or room.y < 0.0:
			continue
		for _attempt in PLACE_ATTEMPTS:
			var top_left := area.position + Vector2(_rng.randf_range(0.0, room.x), _rng.randf_range(0.0, room.y))
			var rect := Rect2(top_left.floor(), item_size)
			if not area.encloses(rect) or _rect_hits(rect.grow(ITEM_GAP_PX), keep_out):
				continue
			keep_out.append(rect)
			var center := rect.get_center()
			var placed := _add_item(tex, rect)
			_items.append({
				"anchor": placed["anchor"],
				"node": placed["node"],
				"art_pos": placed["art_pos"],
				"item_id": str(forage["item_id"]),
				"harvest_seconds": PlantCatalog.harvest_seconds(str(forage["item_id"])),
				"seed_item_id": str(forage.get("seed_item_id", "")),
				"seed_chance": float(forage.get("seed_chance", 0.0)),
				"center": center,
				"rect": rect,
				"claimed": "",
				"moon": placed["moon"],
			})
			break


func _rect_hits(rect: Rect2, others: Array[Rect2]) -> bool:
	for other in others:
		if rect.intersects(other):
			return true
	return false


## Places plant art on a Y-sort anchor at the plant's base, so a pet whose
## feet are above that base draws behind the plant.
func _add_item(tex: Texture2D, rect: Rect2) -> Dictionary:
	var anchor := Node2D.new()
	anchor.name = "Item"
	anchor.position = Vector2(rect.get_center().x, rect.end.y)
	anchor.y_sort_enabled = false
	_world_layer.add_child(anchor)
	var art := TextureRect.new()
	art.texture = tex
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = rect.size
	var art_pos := Vector2(-rect.size.x * 0.5, -rect.size.y)
	art.position = art_pos
	anchor.add_child(art)
	var moon := WorkMoon.new()
	moon.name = "WorkMoon"
	add_child(moon)
	return {"anchor": anchor, "node": art, "art_pos": art_pos, "moon": moon}


## Crescent on a find only while a pet is gathering or mining it.
func _sync_work_moons() -> void:
	for item in _items:
		var moon := item.get("moon") as WorkMoon
		if moon == null:
			continue
		if _item_worked(item):
			moon.show_on(item["rect"] as Rect2)
		else:
			moon.hide_moon()


func _item_worked(item: Dictionary) -> bool:
	for runner in _runners:
		if int(runner["state"]) == State.GATHERING and is_same(item, runner.get("target", {})):
			return true
	return false


func _clear_items() -> void:
	for item in _items:
		var anchor := item.get("anchor") as Node
		if anchor != null:
			anchor.queue_free()
		var moon := item.get("moon") as WorkMoon
		if moon != null:
			moon.queue_free()
