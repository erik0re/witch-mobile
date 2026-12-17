class_name ForestDecorStump
extends Node2D
## Placeable hangout stump with optional garland / mushroom / stem+topper layers.
## The same node also carries the other outdoor décor: loose stump props, the
## summoning circle, furniture, and trees.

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
## Tree tap box at scale 1.0: half width and height above the feet (canopy art
## is about 138 x 157 px at full size).
const TREE_HIT_REACH := 60.0
const TREE_HIT_TOP := 155.0
## Trunk blocker for a tree drawn at scale 0.5 (grows with the tree's scale).
const TREE_TRUNK_SIZE_AT_HALF := Vector2(10.0, 4.0)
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
var _furniture: Sprite2D
var _tree: Node2D
var _tree_key := ""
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


## Whether pets hop up here: the hangout stump and seat furniture.
func can_seat_pet() -> bool:
	return _is_hangout() or _furniture_seat() != Vector2.INF


func get_sit_world_position() -> Vector2:
	## Forest-local point on the light circular stump top (or the furniture seat).
	if _is_furniture():
		return get_feet_world() + _furniture_seat()
	return get_feet_world() + DecorCatalog.PET_SIT_OFFSET


func get_enter_zone_world() -> Vector2:
	## Stand just left of the trunk — walk here before jumping on.
	return _pet_zone_world(-1.0)


func get_exit_zone_world() -> Vector2:
	## Stand just right of the trunk — land here after jumping off.
	return _pet_zone_world(1.0)


func _pet_zone_world(side: float) -> Vector2:
	var half_w := DecorCatalog.STUMP_COLLISION_SIZE.x * 0.5
	if _is_furniture():
		half_w = DecorCatalog.furniture_size(item_id).x * 0.5
	var s := -1.0 if side < 0.0 else 1.0
	return get_feet_world() + Vector2(s * (half_w + DecorCatalog.PET_ZONE_GAP_PX), 0.0)


func get_pet_slot() -> Node2D:
	return _pet_slot


func set_decoration(slot: String, decoration_item_id: String) -> void:
	if not decorations.has(slot):
		return
	decorations[slot] = decoration_item_id
	_refresh_visuals()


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
	if _is_floor():
		_colliding = false
		_update_edit_tint()
		return
	var half := DecorCatalog.STUMP_COLLISION_SIZE * 0.5
	var offset := Vector2(0.0, -half.y)
	if _is_prop():
		half = Vector2(14.0, 14.0)
		offset = Vector2(0.0, -16.0)
	elif _is_tree():
		half = _tree_trunk_half()
		offset = Vector2(0.0, -half.y)
	elif _is_furniture():
		half = _furniture_block_half()
		offset = Vector2(0.0, -half.y)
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
	if _is_furniture():
		var size := DecorCatalog.furniture_size(item_id)
		center = feet_global + Vector2(0.0, -size.y * 0.5) * _forest_scale()
		half = (size * 0.5 + Vector2(6.0, 6.0)) * _forest_scale()
	elif _is_tree():
		var s := DecorCatalog.tree_scale(item_id)
		center = feet_global + Vector2(0.0, -TREE_HIT_TOP * s * 0.5) * _forest_scale()
		half = Vector2(TREE_HIT_REACH * s, TREE_HIT_TOP * s * 0.5 + 8.0) * _forest_scale()
	var delta := world_pos - center
	return absf(delta.x) <= half.x and absf(delta.y) <= half.y


func contains_screen_point(screen_pos: Vector2) -> bool:
	return talk_hit_rect_screen().has_point(screen_pos)


## Roughly the drawn piece; a hangout stump is much shorter than its tap box.
func body_rect_screen() -> Rect2:
	if item_id != DecorCatalog.ITEM_STUMP:
		return talk_hit_rect_screen()
	var feet := _feet_local()
	var top_left := get_global_transform_with_canvas() * (feet + Vector2(-16.0, -26.0))
	var bottom_right := get_global_transform_with_canvas() * (feet + Vector2(16.0, 4.0))
	return Rect2(top_left, bottom_right - top_left).abs()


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
	elif _is_furniture():
		var size := DecorCatalog.furniture_size(item_id)
		reach = size.x * 0.5 + 6.0
		top = -size.y - 6.0
		bottom = 6.0
	elif _is_tree():
		var s := DecorCatalog.tree_scale(item_id)
		reach = TREE_HIT_REACH * s
		top = -TREE_HIT_TOP * s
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
	_circle.set_script(load("res://scripts/circle/SummoningCircleMark.gd"))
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
	_furniture = Sprite2D.new()
	_furniture.name = "Furniture"
	_furniture.centered = false
	_furniture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_furniture.visible = false
	_furniture.z_as_relative = true
	_furniture.z_index = 0
	add_child(_furniture)
	_rebuild_arrows()


## Called by ForestWind instead of rotating this whole node.
func play_wind_breeze(
	peak_deg: float = 0.7,
	seconds: float = 5.0,
	on_finished: Callable = Callable(),
) -> void:
	_decor_breeze_finished = on_finished
	var sway := _sway_node()
	if sway == null:
		_finish_decor_breeze()
		return
	if _decor_tween != null and is_instance_valid(_decor_tween):
		_decor_tween.kill()
	sway.rotation = 0.0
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
		_decor_tween.tween_property(sway, "rotation", target, dur)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_decor_tween.finished.connect(_finish_decor_breeze, CONNECT_ONE_SHOT)


## Trees tip whole from the feet, like the forest's own trees.
func _sway_node() -> Node2D:
	var node := _tree if _is_tree() else _decor_sway
	return node if node != null and is_instance_valid(node) else null


func _finish_decor_breeze() -> void:
	for node in [_decor_sway, _tree]:
		if node != null and is_instance_valid(node):
			(node as Node2D).rotation = 0.0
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


func _is_tree() -> bool:
	return DecorCatalog.is_tree(item_id)


func _is_furniture() -> bool:
	return DecorCatalog.is_furniture(item_id)


## Walk-over pieces: the summoning circle and flat furniture (picnic blanket).
func _is_floor() -> bool:
	return _is_circle() or DecorCatalog.is_floor_furniture(item_id)


func _is_hangout() -> bool:
	return not _is_circle() and not _is_prop() and not _is_tree() and not _is_furniture()


func _furniture_seat() -> Vector2:
	return DecorCatalog.furniture_seat_offset(item_id) if _is_furniture() else Vector2.INF


## The pet seat hangs under DecorSway on the stump (it tips in the wind and
## sits below the topper); on furniture it goes on top of the piece, and on
## the flat blanket it's lifted back onto the world sort band.
func _place_pet_slot() -> void:
	if _pet_slot == null:
		return
	var seat := _furniture_seat()
	var parent: Node = self if seat != Vector2.INF else _decor_sway
	if _pet_slot.get_parent() != parent:
		_pet_slot.get_parent().remove_child(_pet_slot)
		parent.add_child(_pet_slot)
	if seat != Vector2.INF:
		_pet_slot.position = _feet_local() + seat
		move_child(_pet_slot, _furniture.get_index() + 1)
		_pet_slot.z_index = WORLD_Y_SORT_Z - z_index if _is_floor() else 0
	else:
		_pet_slot.position = DecorCatalog.PET_SIT_OFFSET
		_decor_sway.move_child(_pet_slot, _topper.get_index())
		_pet_slot.z_index = 0


## The strip along a furniture piece's base that blocks feet.
func _furniture_block_half() -> Vector2:
	var size := DecorCatalog.furniture_size(item_id)
	return Vector2(maxf(size.x * 0.5 - 1.0, 2.0), minf(DecorCatalog.FURNITURE_BLOCK_DEPTH, size.y) * 0.5)


func _tree_trunk_half() -> Vector2:
	return TREE_TRUNK_SIZE_AT_HALF * (DecorCatalog.tree_scale(item_id) / 0.5) * 0.5


## Builds the tree art once per item id and uid. Flip comes from the uid so each
## placed tree keeps its facing between loads.
func _sync_tree() -> void:
	if not _is_tree():
		if _tree != null:
			_tree.queue_free()
			_tree = null
		_tree_key = ""
		return
	var key := "%s|%s" % [item_id, decor_uid]
	if _tree != null and _tree_key == key:
		return
	if _tree != null:
		_tree.queue_free()
	var flip := (hash(decor_uid) & 1) == 1
	_tree = ForestTreeArt.build_tree(
		DecorCatalog.tree_color_index(item_id), DecorCatalog.tree_scale(item_id), flip
	)
	_tree_key = key
	if _tree == null:
		return
	_tree.name = "Tree"
	_tree.position = _feet_local()
	_tree.z_as_relative = true
	_tree.z_index = 0
	add_child(_tree)
	if _arrows != null:
		move_child(_arrows, -1)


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
	elif _is_furniture():
		var size := DecorCatalog.furniture_size(item_id)
		reach = size.x * 0.5 + 12.0
		lift = -size.y * 0.5
	elif _is_tree():
		var s := DecorCatalog.tree_scale(item_id)
		reach = TREE_HIT_REACH * s + 12.0
		lift = -TREE_HIT_TOP * s * 0.5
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
	if _furniture != null:
		_furniture.visible = _is_furniture()
		if _is_furniture():
			var size := DecorCatalog.furniture_size(item_id)
			_furniture.texture = DecorCatalog.load_texture(DecorCatalog.furniture_texture_path(item_id))
			_furniture.position = _feet_local() + Vector2(-size.x * 0.5, -DecorCatalog.FURNITURE_CANVAS)
			_furniture.visible = _furniture.texture != null
	_sync_tree()
	_rebuild_arrows()
	_sync_body()
	_place_pet_slot()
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


## Stumps, furniture, and loose props block feet. The summoning circle and the
## picnic blanket lie flat on the ground.
func _sync_body() -> void:
	if _is_floor():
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
	elif _is_tree():
		half = _tree_trunk_half()
		offset = _feet_local() + Vector2(0.0, -half.y)
	elif _is_furniture():
		half = _furniture_block_half()
		offset = _feet_local() + Vector2(0.0, -half.y)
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
			_drag_grab_offset = get_feet_world() - _screen_to_feet_space(event.position)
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
	set_feet_world(_screen_to_feet_space(event.position) + _drag_grab_offset)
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
			_drag_grab_offset = get_feet_world() - _screen_to_feet_space(event.position)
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
	set_feet_world(_screen_to_feet_space(event.position) + _drag_grab_offset)
	get_viewport().set_input_as_handled()


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var canvas := get_canvas_transform()
	return canvas.affine_inverse() * screen_pos


## The forest-local space feet live in (the forest is fit-scaled).
func _screen_to_feet_space(screen_pos: Vector2) -> Vector2:
	var parent := get_parent() as CanvasItem
	if parent == null:
		return _screen_to_world(screen_pos)
	return parent.get_global_transform_with_canvas().affine_inverse() * screen_pos
