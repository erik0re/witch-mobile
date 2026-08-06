class_name ForestDecorStump
extends Node2D
## Placeable hangout stump with optional garland / mushroom / stem+topper layers.

signal tapped(stump: ForestDecorStump)

const TRUNK_GROUP := &"forest_trunk"
const EDIT_OK := Color(1.0, 1.0, 1.0, 0.55)
const EDIT_BAD := Color(1.0, 0.35, 0.35, 0.65)
const HIT_RADIUS := 36.0

var decor_uid: String = ""
var item_id: String = DecorCatalog.ITEM_STUMP
var decorations: Dictionary = {
	DecorCatalog.SLOT_GARLAND: "",
	DecorCatalog.SLOT_MUSHROOM: "",
	DecorCatalog.SLOT_STEM: "",
}

var _base: Sprite2D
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


func _ready() -> void:
	y_sort_enabled = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_layers()
	_apply_collision_meta()
	add_to_group(String(TRUNK_GROUP))
	_refresh_visuals()
	set_process_unhandled_input(true)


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
	_garland = _make_layer_sprite("Garland", DecorCatalog.TEX_GARLAND, 1)
	add_child(_garland)
	_mushroom = _make_layer_sprite("Mushroom", DecorCatalog.TEX_MUSHROOM, 2)
	add_child(_mushroom)
	_stem = _make_layer_sprite("Stem", DecorCatalog.TEX_STEM, 3)
	add_child(_stem)
	_pet_slot = Node2D.new()
	_pet_slot.name = "PetSlot"
	_pet_slot.z_index = 4
	_pet_slot.position = DecorCatalog.PET_SIT_OFFSET
	add_child(_pet_slot)
	_topper = _make_layer_sprite("Topper", "", 5)
	add_child(_topper)
	_arrows = Node2D.new()
	_arrows.name = "EditArrows"
	_arrows.z_index = 10
	_arrows.visible = false
	add_child(_arrows)
	_build_arrows()


func _make_layer_sprite(layer_name: String, path: String, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = layer_name
	sprite.centered = false
	sprite.z_index = z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = -DecorCatalog.FEET_TEX_PX
	if not path.is_empty():
		sprite.texture = DecorCatalog.load_texture(path)
	sprite.visible = sprite.texture != null
	return sprite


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
