class_name ForestDecorStump
extends Node2D
## Placeable hangout stump with optional garland / mushroom / stem+topper layers.

signal tapped(stump: Node2D)

const TRUNK_GROUP := &"forest_trunk"
const EDIT_OK := Color(1.0, 1.0, 1.0, 0.55)
const EDIT_BAD := Color(1.0, 0.35, 0.35, 0.65)
const HIT_RADIUS := 36.0
## Same world Y-sort band as player / pets / trees / houses.
const WORLD_Y_SORT_Z := 5
const PIXEL_OUTLINE_FILL := preload("res://shaders/pixel_outline_fill_material.tres")
## Sort a couple px above visual trunk feet (negative = north). Feet still at the
## silhouette bottom for collision/save; characters at that bottom draw in front.
const SORT_NUDGE_Y := -3.0
## All stump visuals stay at relative z=0 so absolute z matches the player/trees
## (WORLD_Y_SORT_Z). Higher relative z was escaping the Y-sort band and painting
## stem/topper over characters standing south of the stump. Stack order is
## child order instead: base → garland → mushroom → stem → pet → topper.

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
var _circle: Node2D
var _prop: Sprite2D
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
	## Feet-anchored sort unit (like trees/houses). Parent forest y-sorts siblings
	## by position.y — no per-frame z hacks, or north-side actors draw over the stem.
	y_sort_enabled = false
	z_as_relative = true
	z_index = WORLD_Y_SORT_Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_layers()
	## Wind tips decor layers only — stump base stays planted (see play_wind_breeze).
	_refresh_visuals()
	set_process_unhandled_input(true)


func configure(uid: String, world_pos: Vector2, decor: Dictionary = {}) -> void:
	decor_uid = uid
	set_feet_world(world_pos)
	_apply_decorations_dict(decor)
	_refresh_visuals()


## Visual / collision / save feet (bottom of trunk). `position` is the Y-sort origin.
func get_feet_world() -> Vector2:
	return position - Vector2(0.0, SORT_NUDGE_Y)


func set_feet_world(feet: Vector2) -> void:
	position = feet + Vector2(0.0, SORT_NUDGE_Y)


func get_sit_world_position() -> Vector2:
	## Forest-local point on the light circular stump top.
	return get_feet_world() + DecorCatalog.PET_SIT_OFFSET


func get_enter_zone_world() -> Vector2:
	## Stand just left of the trunk — walk here before jumping on.
	return _pet_zone_world(-1.0)


func get_exit_zone_world() -> Vector2:
	## Stand just right of the trunk — land here after jumping off.
	return _pet_zone_world(1.0)


func _pet_zone_world(side: float) -> Vector2:
	var half_w := DecorCatalog.STUMP_COLLISION_SIZE.x * 0.5
	var s := -1.0 if side < 0.0 else 1.0
	return get_feet_world() + Vector2(s * (half_w + DecorCatalog.PET_ZONE_GAP_PX), 0.0)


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
	var feet := get_feet_world()
	return {
		"uid": decor_uid,
		"item_id": item_id,
		"scene": GameState.HOME_DECOR_SCENE,
		"x": feet.x,
		"y": feet.y,
		"decorations": decorations.duplicate(true),
	}


func set_edit_mode(enabled: bool) -> void:
	_edit_mode = enabled
	_dragging = false
	_pressing = false
	if _arrows != null:
		_arrows.visible = enabled
	_update_edit_tint()
	_sync_body()


func is_edit_mode() -> bool:
	return _edit_mode


func is_placement_valid() -> bool:
	return not _colliding


func refresh_collision_state(map_root: Node2D) -> void:
	## A floor drawing. People walk across it, and it can be painted anywhere.
	if _is_circle():
		_colliding = false
		_update_edit_tint()
		return
	var half := DecorCatalog.STUMP_COLLISION_SIZE * 0.5
	var offset := Vector2(0.0, -half.y)
	if _is_circle():
		half = Vector2(DecorCatalog.CIRCLE_RADIUS, DecorCatalog.CIRCLE_RADIUS)
		offset = Vector2.ZERO
	elif _is_prop():
		half = Vector2(14.0, 14.0)
		offset = Vector2(0.0, -16.0)
	_colliding = ForestTileCollision.footprint_blocked(map_root, get_feet_world(), half, offset, self)
	_update_edit_tint()


func contains_world_point(world_pos: Vector2) -> bool:
	## `world_pos` is global ; the forest may be scaled.
	## Hit box is authored relative to visual feet, not the raised sort origin.
	var feet_global := to_global(_feet_local())
	if _is_circle():
		return world_pos.distance_to(feet_global) <= DecorCatalog.CIRCLE_RADIUS * _forest_scale()
	if _is_prop():
		return world_pos.distance_to(feet_global + Vector2(0.0, -16.0) * _forest_scale()) <= 24.0 * _forest_scale()
	var center := feet_global + Vector2(0.0, -22.0) * _forest_scale()
	var half := Vector2(HIT_RADIUS, 40.0) * _forest_scale()
	var delta := world_pos - center
	return absf(delta.x) <= half.x and absf(delta.y) <= half.y


func contains_screen_point(screen_pos: Vector2) -> bool:
	return talk_hit_rect_screen().has_point(screen_pos)


func talk_hit_rect_screen() -> Rect2:
	## Screen-space tap target (accounts for camera + forest fit scale).
	var feet := _feet_local()
	var reach := 20.0
	var top := -72.0
	var bottom := 8.0
	if _is_circle():
		reach = DecorCatalog.CIRCLE_RADIUS
		top = -reach
		bottom = reach
	elif _is_prop():
		reach = 24.0
		top = -40.0
		bottom = 8.0
	var top_left := get_global_transform_with_canvas() * (feet + Vector2(-reach, top))
	var bottom_right := get_global_transform_with_canvas() * (feet + Vector2(reach, bottom))
	return Rect2(top_left, bottom_right - top_left).abs()


func _feet_local() -> Vector2:
	return Vector2(0.0, -SORT_NUDGE_Y)


func _forest_scale() -> float:
	var s := global_scale
	return maxf(maxf(absf(s.x), absf(s.y)), 0.001)


func _build_layers() -> void:
	_base = _make_layer_sprite("Base", DecorCatalog.TEX_STUMP)
	add_child(_base)
	## Pivot at visual stump feet so wind tips attachments without moving the wood.
	## Child order = paint order (all z=0). Pet sits under the stem topper.
	_decor_sway = Node2D.new()
	_decor_sway.name = "DecorSway"
	_decor_sway.z_as_relative = true
	_decor_sway.z_index = 0
	_decor_sway.position = _feet_local()
	add_child(_decor_sway)
	_garland = _make_layer_sprite("Garland", DecorCatalog.TEX_GARLAND)
	_decor_sway.add_child(_garland)
	_mushroom = _make_layer_sprite("Mushroom", DecorCatalog.TEX_MUSHROOM)
	_decor_sway.add_child(_mushroom)
	_stem = _make_layer_sprite("Stem", DecorCatalog.TEX_STEM)
	_decor_sway.add_child(_stem)
	_pet_slot = Node2D.new()
	_pet_slot.name = "PetSlot"
	_pet_slot.z_as_relative = true
	_pet_slot.z_index = 0
	_pet_slot.position = DecorCatalog.PET_SIT_OFFSET
	_decor_sway.add_child(_pet_slot)
	_topper = _make_layer_sprite("Topper", "")
	_decor_sway.add_child(_topper)
	_arrows = Node2D.new()
	_arrows.name = "EditArrows"
	_arrows.position = _feet_local()
	_arrows.z_as_relative = true
	_arrows.z_index = 0
	_arrows.visible = false
	add_child(_arrows)
	_circle = Node2D.new()
	_circle.name = "Circle"
	_circle.set_script(load("res://scripts/decor/SummoningCircleMark.gd"))
	_circle.position = _feet_local()
	_circle.z_as_relative = true
	_circle.z_index = 0
	_circle.visible = false
	add_child(_circle)
	_prop = Sprite2D.new()
	_prop.name = "Prop"
	_prop.centered = true
	_prop.position = _feet_local() + Vector2(0.0, -16.0)
	_prop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_prop.visible = false
	_prop.z_as_relative = true
	_prop.z_index = 0
	add_child(_prop)
	_rebuild_arrows()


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


func _make_layer_sprite(layer_name: String, path: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = layer_name
	sprite.centered = false
	sprite.z_as_relative = true
	## Keep absolute z on the world Y-sort band (parent z + 0).
	sprite.z_index = 0
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.material = PIXEL_OUTLINE_FILL
	## Feet pixel on visual feet. Base is a direct child of the sort root; sway
	## layers hang under DecorSway (already at feet), so only Base compensates.
	if layer_name == "Base":
		sprite.position = -DecorCatalog.FEET_TEX_PX + _feet_local()
	else:
		sprite.position = -DecorCatalog.FEET_TEX_PX
	if not path.is_empty():
		sprite.texture = DecorCatalog.load_texture(path)
	sprite.visible = sprite.texture != null
	return sprite


func _is_circle() -> bool:
	return item_id == DecorCatalog.ITEM_CIRCLE


func _is_prop() -> bool:
	return DecorCatalog.is_stump_decoration(item_id)


func _is_hangout() -> bool:
	return not _is_circle() and not _is_prop()


func _rebuild_arrows() -> void:
	if _arrows == null:
		return
	for child in _arrows.get_children():
		_arrows.remove_child(child)
		child.queue_free()
	var reach := 28.0
	var lift := -10.0
	if _is_circle():
		reach = DecorCatalog.CIRCLE_RADIUS + 16.0
		lift = 0.0
	elif _is_prop():
		reach = 26.0
		lift = -16.0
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
		var tip := dir * reach + Vector2(0.0, lift)
		var side := Vector2(-dir.y, dir.x) * 5.0
		arrow.polygon = PackedVector2Array([
			tip,
			tip - dir * 10.0 + side,
			tip - dir * 10.0 - side,
		])
		arrow.color = Color(1.0, 1.0, 1.0, 0.85)
		_arrows.add_child(arrow)


func _build_arrows() -> void:
	_rebuild_arrows()


func _apply_decorations_dict(decor: Dictionary) -> void:
	decorations = {
		DecorCatalog.SLOT_GARLAND: str(decor.get(DecorCatalog.SLOT_GARLAND, "")),
		DecorCatalog.SLOT_MUSHROOM: str(decor.get(DecorCatalog.SLOT_MUSHROOM, "")),
		DecorCatalog.SLOT_STEM: str(decor.get(DecorCatalog.SLOT_STEM, "")),
	}


func _refresh_visuals() -> void:
	var hangout := _is_hangout()
	if _base != null:
		_base.visible = hangout
	if _decor_sway != null:
		_decor_sway.visible = hangout
	if _circle != null:
		_circle.visible = _is_circle()
		_circle.queue_redraw()
	if _prop != null:
		_prop.visible = _is_prop()
		if _is_prop():
			_prop.texture = DecorCatalog.load_texture(DecorCatalog.prop_texture_path(item_id))
			_prop.visible = _prop.texture != null
	_rebuild_arrows()
	_sync_body()
	if not hangout:
		_update_edit_tint()
		return
	if _garland != null:
		var garland_id := str(decorations.get(DecorCatalog.SLOT_GARLAND, ""))
		if garland_id.is_empty():
			_garland.visible = false
		else:
			_garland.texture = DecorCatalog.load_texture(DecorCatalog.layer_texture_path(garland_id))
			_garland.visible = _garland.texture != null
	if _mushroom != null:
		var mushroom_id := str(decorations.get(DecorCatalog.SLOT_MUSHROOM, ""))
		if mushroom_id.is_empty():
			_mushroom.visible = false
		else:
			_mushroom.texture = DecorCatalog.load_texture(DecorCatalog.layer_texture_path(mushroom_id))
			_mushroom.visible = _mushroom.texture != null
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


## Stumps and loose props block feet. The summoning circle is only paint on the ground.
func _sync_body() -> void:
	if _is_circle():
		z_index = 1
		if is_in_group(String(TRUNK_GROUP)):
			remove_from_group(String(TRUNK_GROUP))
		if has_meta("trunk_half_extents"):
			remove_meta("trunk_half_extents")
		if has_meta("trunk_offset"):
			remove_meta("trunk_offset")
		if _arrows != null:
			_arrows.z_index = 5
		return
	z_index = WORLD_Y_SORT_Z
	if not is_in_group(String(TRUNK_GROUP)):
		add_to_group(String(TRUNK_GROUP))
	if _arrows != null:
		_arrows.z_index = 0
	_apply_collision_meta()


func _apply_collision_meta() -> void:
	var half := DecorCatalog.STUMP_COLLISION_SIZE * 0.5
	var offset := _feet_local() + Vector2(0.0, -half.y)
	if _is_prop():
		half = Vector2(14.0, 14.0)
		offset = _feet_local() + Vector2(0.0, -16.0)
	set_meta("trunk_half_extents", half)
	## Offset is from this node's origin (sort point) to the collision center.
	set_meta("trunk_offset", offset)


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
			_drag_grab_offset = get_feet_world() - world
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
	set_feet_world(world + _drag_grab_offset)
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
			_drag_grab_offset = get_feet_world() - world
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
	set_feet_world(world + _drag_grab_offset)
	get_viewport().set_input_as_handled()


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var canvas := get_canvas_transform()
	return canvas.affine_inverse() * screen_pos
