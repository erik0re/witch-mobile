class_name ForestDecorStump
extends Node2D
## Placeable hangout stump with optional garland / mushroom / stem+topper layers.

signal tapped(stump: Node2D)

const TRUNK_GROUP := &"forest_trunk"
const EDIT_OK := Color(1.0, 1.0, 1.0, 0.55)
const EDIT_BAD := Color(1.0, 0.35, 0.35, 0.65)
const HIT_RADIUS := 36.0
## Absolute z when a character stands south of the stump (WORLD_Y_SORT_Z = 5).
const Z_BEHIND_CHARACTER := 4
## Feet south of this local Y → whole stump (base+decor) draws behind that character.
const FRONT_SORT_LOCAL_Y := 2.0
## Resting relative z inside the stump (decor stays painted on the stump face).
const Z_REL_BASE := 0
const Z_REL_GARLAND := 1
const Z_REL_MUSHROOM := 2
const Z_REL_STEM := 3
const Z_REL_PET_SLOT := 4
const Z_REL_TOPPER := 5

var decor_uid: String = ""
var item_id: String = "decor_stump"
var decorations: Dictionary = {
	"garland": "",
	"mushroom": "",
	"stem": "",
}

var _base: Sprite2D
var _decor_sway: Node2D
var _garland: Sprite2D
var _mushroom: Sprite2D
var _stem: Sprite2D
var _topper: Sprite2D
var _pet_slot: Node2D
var _arrows: Node2D
var _edit_mode := false
var _colliding := false
var _dragging := false
var _drag_grab_offset := Vector2.ZERO
var _pressing := false
var _press_start := Vector2.ZERO
var _moved_while_press := false
var _decor_tween: Tween
var _decor_breeze_finished: Callable = Callable()


func _ready() -> void:
	y_sort_enabled = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_layers()
	_apply_collision_meta()
	add_to_group(String(TRUNK_GROUP))
	## Wind tips decor layers only — stump base stays planted (see play_wind_breeze).
	_refresh_visuals()
	set_process(true)
	set_process_unhandled_input(true)


func _process(_delta: float) -> void:
	_update_front_decor_sort()


func configure(uid: String, world_pos: Vector2, decor: Dictionary = {}) -> void:
	decor_uid = uid
	position = world_pos
	_apply_decorations_dict(decor)
	_refresh_visuals()


func get_sit_world_position() -> Vector2:
	## ForestTwo-local point on the light circular stump top.
	return position + DecorCatalog.PET_SIT_OFFSET


func get_pet_slot() -> Node2D:
	return _pet_slot


func set_decoration(slot: String, decoration_item_id: String) -> void:
	if not decorations.has(slot):
		return
	decorations[slot] = decoration_item_id
	_refresh_visuals()


func clear_decoration(slot: String) -> void:
	set_decoration(slot, "")


func to_save_dict() -> Dictionary:
	return {
		"uid": decor_uid,
		"item_id": item_id,
		"x": position.x,
		"y": position.y,
		"decorations": decorations.duplicate(true),
	}


func set_edit_mode(enabled: bool) -> void:
	_edit_mode = enabled
	_dragging = false
	_pressing = false
	if _arrows != null:
		_arrows.visible = enabled
	_update_edit_tint()
	if enabled:
		## Soft collision while editing — still in group for other placement checks,
		## but manager excludes this node.
		pass
	_apply_collision_meta()


func is_edit_mode() -> bool:
	return _edit_mode


func is_placement_valid() -> bool:
	return not _colliding


func refresh_collision_state(map_root: Node2D) -> void:
	var half := DecorCatalog.STUMP_COLLISION_SIZE * 0.5
	var offset := Vector2(0.0, -half.y)
	_colliding = ForestTileCollision.footprint_blocked(map_root, position, half, offset, self)
	_update_edit_tint()


func contains_world_point(world_pos: Vector2) -> bool:
	## `world_pos` is global (same space as NPC talk hits). ForestTwo is scaled.
	var center := global_position + Vector2(0.0, -22.0) * _forest_scale()
	var half := Vector2(HIT_RADIUS, 40.0) * _forest_scale()
	var delta := world_pos - center
	return absf(delta.x) <= half.x and absf(delta.y) <= half.y


func contains_screen_point(screen_pos: Vector2) -> bool:
	return talk_hit_rect_screen().has_point(screen_pos)


func talk_hit_rect_screen() -> Rect2:
	## Screen-space tap target (accounts for camera + ForestTwo fit scale).
	var top_left := get_global_transform_with_canvas() * Vector2(-20.0, -72.0)
	var bottom_right := get_global_transform_with_canvas() * Vector2(20.0, 8.0)
	return Rect2(top_left, bottom_right - top_left).abs()


func _forest_scale() -> float:
	var s := global_scale
	return maxf(maxf(absf(s.x), absf(s.y)), 0.001)


func _build_layers() -> void:
	_base = _make_layer_sprite("Base", DecorCatalog.TEX_STUMP, 0)
	add_child(_base)
	## Pivot at stump feet so wind can tip attachments without moving the stump.
	_decor_sway = Node2D.new()
	_decor_sway.name = "DecorSway"
	add_child(_decor_sway)
	_garland = _make_layer_sprite("Garland", DecorCatalog.TEX_GARLAND, 1)
	_decor_sway.add_child(_garland)
	_mushroom = _make_layer_sprite("Mushroom", DecorCatalog.TEX_MUSHROOM, 2)
	_decor_sway.add_child(_mushroom)
	_stem = _make_layer_sprite("Stem", DecorCatalog.TEX_STEM, 3)
	_decor_sway.add_child(_stem)
	_pet_slot = Node2D.new()
	_pet_slot.name = "PetSlot"
	_pet_slot.z_as_relative = true
	_pet_slot.z_index = Z_REL_PET_SLOT
	_pet_slot.position = DecorCatalog.PET_SIT_OFFSET
	add_child(_pet_slot)
	_topper = _make_layer_sprite("Topper", "", Z_REL_TOPPER)
	_decor_sway.add_child(_topper)
	_arrows = Node2D.new()
	_arrows.name = "EditArrows"
	_arrows.z_index = 10
	_arrows.visible = false
	add_child(_arrows)
	_build_arrows()


## Called by ForestWind instead of rotating this whole node.
func play_wind_breeze(
	peak_deg: float = 0.7,
	seconds: float = 5.0,
	on_finished: Callable = Callable(),
) -> void:
	_decor_breeze_finished = on_finished
	if _decor_sway == null or not is_instance_valid(_decor_sway):
		_finish_decor_breeze()
		return
	if _decor_tween != null and is_instance_valid(_decor_tween):
		_decor_tween.kill()
	_decor_sway.rotation = 0.0
	var amp := deg_to_rad(peak_deg) * randf_range(0.85, 1.1)
	var beats: Array[Dictionary] = [
		{"to": amp, "t": 0.12},
		{"to": -amp * 0.72, "t": 0.16},
		{"to": amp * 0.48, "t": 0.18},
		{"to": -amp * 0.28, "t": 0.20},
		{"to": amp * 0.12, "t": 0.18},
		{"to": 0.0, "t": 0.16},
	]
	_decor_tween = create_tween()
	_decor_tween.set_parallel(false)
	for beat in beats:
		var target := float(beat["to"])
		var dur := seconds * float(beat["t"])
		_decor_tween.tween_property(_decor_sway, "rotation", target, dur)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_decor_tween.finished.connect(_finish_decor_breeze, CONNECT_ONE_SHOT)


func _finish_decor_breeze() -> void:
	if _decor_sway != null and is_instance_valid(_decor_sway):
		_decor_sway.rotation = 0.0
	var cb := _decor_breeze_finished
	_decor_breeze_finished = Callable()
	if cb.is_valid():
		cb.call()


func _make_layer_sprite(layer_name: String, path: String, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = layer_name
	sprite.centered = false
	sprite.z_as_relative = true
	sprite.z_index = z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = -DecorCatalog.FEET_TEX_PX
	if not path.is_empty():
		sprite.texture = DecorCatalog.load_texture(path)
	sprite.visible = sprite.texture != null
	return sprite


func _update_front_decor_sort() -> void:
	## Characters in front of the stump should draw over base+decor.
	## Keep decor's relative stack on the stump face — never drop decor under the wood.
	if _any_character_south_of_stump():
		_apply_behind_character_stack()
	else:
		_apply_default_stump_stack()


func _apply_default_stump_stack() -> void:
	## Root at world Y-sort band; layers relative so decor paints on the stump front.
	z_as_relative = true
	z_index = 5
	_set_layer_relative(_base, Z_REL_BASE)
	_set_layer_relative(_garland, Z_REL_GARLAND)
	_set_layer_relative(_mushroom, Z_REL_MUSHROOM)
	_set_layer_relative(_stem, Z_REL_STEM)
	_set_layer_relative(_topper, Z_REL_TOPPER)
	if _pet_slot != null:
		_pet_slot.z_as_relative = true
		_pet_slot.z_index = Z_REL_PET_SLOT


func _apply_behind_character_stack() -> void:
	## Flatten the whole stump under the character (z 4). Relative 0 children keep
	## tree draw order, so garland/mushroom/stem still sit on the stump face.
	z_as_relative = false
	z_index = Z_BEHIND_CHARACTER
	_set_layer_relative(_base, 0)
	_set_layer_relative(_garland, 0)
	_set_layer_relative(_mushroom, 0)
	_set_layer_relative(_stem, 0)
	_set_layer_relative(_topper, 0)
	if _pet_slot != null:
		_pet_slot.z_as_relative = true
		_pet_slot.z_index = 0


func _set_layer_relative(layer: CanvasItem, z: int) -> void:
	if layer == null:
		return
	layer.z_as_relative = true
	layer.z_index = z


func _any_character_south_of_stump() -> bool:
	var map_root := get_parent() as Node2D
	if map_root == null:
		return false
	for actor in _iter_sort_actors(map_root):
		if actor == null or not is_instance_valid(actor):
			continue
		if actor == self or is_ancestor_of(actor):
			continue
		if actor.position.y - position.y > FRONT_SORT_LOCAL_Y:
			return true
	return false


func _iter_sort_actors(map_root: Node2D) -> Array[Node2D]:
	var actors: Array[Node2D] = []
	var player := map_root.get_node_or_null("Player") as Node2D
	if player != null:
		actors.append(player)
	var pets := map_root.get_node_or_null("CottagePets")
	if pets != null:
		for child in pets.get_children():
			if child is Node2D:
				actors.append(child as Node2D)
	for child in map_root.get_children():
		if child is ForestNpc:
			actors.append(child as Node2D)
	return actors


func _build_arrows() -> void:
	var dirs := [
		{"name": "Up", "dir": Vector2(0, -1)},
		{"name": "Down", "dir": Vector2(0, 1)},
		{"name": "Left", "dir": Vector2(-1, 0)},
		{"name": "Right", "dir": Vector2(1, 0)},
	]
	for d in dirs:
		var arrow := Polygon2D.new()
		arrow.name = str(d["name"])
		var dir: Vector2 = d["dir"]
		var tip := dir * 28.0 + Vector2(0.0, -10.0)
		var side := Vector2(-dir.y, dir.x) * 5.0
		arrow.polygon = PackedVector2Array([
			tip,
			tip - dir * 10.0 + side,
			tip - dir * 10.0 - side,
		])
		arrow.color = Color(1.0, 1.0, 1.0, 0.85)
		_arrows.add_child(arrow)


func _apply_decorations_dict(decor: Dictionary) -> void:
	decorations = {
		DecorCatalog.SLOT_GARLAND: str(decor.get(DecorCatalog.SLOT_GARLAND, "")),
		DecorCatalog.SLOT_MUSHROOM: str(decor.get(DecorCatalog.SLOT_MUSHROOM, "")),
		DecorCatalog.SLOT_STEM: str(decor.get(DecorCatalog.SLOT_STEM, "")),
	}


func _refresh_visuals() -> void:
	if _garland != null:
		_garland.visible = not str(decorations.get(DecorCatalog.SLOT_GARLAND, "")).is_empty()
	if _mushroom != null:
		_mushroom.visible = not str(decorations.get(DecorCatalog.SLOT_MUSHROOM, "")).is_empty()
	var stem_item := str(decorations.get(DecorCatalog.SLOT_STEM, ""))
	var has_stem := not stem_item.is_empty()
	if _stem != null:
		_stem.visible = has_stem
	if _topper != null:
		if has_stem:
			var top_path := DecorCatalog.stem_top_texture_path(stem_item)
			_topper.texture = DecorCatalog.load_texture(top_path)
			_topper.visible = _topper.texture != null
		else:
			_topper.texture = null
			_topper.visible = false
	_update_edit_tint()


func _apply_collision_meta() -> void:
	var half := DecorCatalog.STUMP_COLLISION_SIZE * 0.5
	set_meta("trunk_half_extents", half)
	set_meta("trunk_offset", Vector2(0.0, -half.y))


func _update_edit_tint() -> void:
	if not _edit_mode:
		modulate = Color.WHITE
		return
	modulate = EDIT_BAD if _colliding else EDIT_OK


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and _dragging:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_touch(event: InputEventScreenTouch) -> void:
	var world := _screen_to_world(event.position)
	if event.pressed:
		if not contains_world_point(world):
			return
		_pressing = true
		_moved_while_press = false
		_press_start = world
		if _edit_mode:
			_dragging = true
			_drag_grab_offset = position - world
			get_viewport().set_input_as_handled()
		else:
			get_viewport().set_input_as_handled()
	else:
		if not _pressing:
			return
		_pressing = false
		if _edit_mode:
			_dragging = false
			if not _moved_while_press and contains_world_point(world):
				tapped.emit(self)
			get_viewport().set_input_as_handled()
		elif not _moved_while_press and contains_world_point(world):
			tapped.emit(self)
			get_viewport().set_input_as_handled()


func _handle_drag(event: InputEventScreenDrag) -> void:
	if not _edit_mode or not _dragging:
		return
	var world := _screen_to_world(event.position)
	if world.distance_to(_press_start) > 3.0:
		_moved_while_press = true
	position = world + _drag_grab_offset
	get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var world := _screen_to_world(event.position)
	if event.pressed:
		if not contains_world_point(world):
			return
		_pressing = true
		_moved_while_press = false
		_press_start = world
		if _edit_mode:
			_dragging = true
			_drag_grab_offset = position - world
		get_viewport().set_input_as_handled()
	else:
		if not _pressing:
			return
		_pressing = false
		_dragging = false
		if not _moved_while_press and contains_world_point(world):
			tapped.emit(self)
		get_viewport().set_input_as_handled()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if not _edit_mode or not _dragging:
		return
	if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
		return
	var world := _screen_to_world(event.position)
	if world.distance_to(_press_start) > 3.0:
		_moved_while_press = true
	position = world + _drag_grab_offset
	get_viewport().set_input_as_handled()


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var canvas := get_canvas_transform()
	return canvas.affine_inverse() * screen_pos
