class_name HomeInteriorBed
extends Node2D
## Bed base (below player) + blanket. Covers only draw above the player when
## their feet are up on the mattress (side entry); south of the bed = always in front.
## Supports stump-style move / inventory edit mode.

signal tapped(bed: HomeInteriorBed)

const TRUNK_GROUP := &"forest_trunk"
const TEX_BASE := "res://assets/cottage/interior/bed_base.png"
const TEX_BLANKET := "res://assets/cottage/interior/bed_blanket.png"
## Shared canvas feet (bottom-center of bed silhouette).
const FEET_TEX_PX := Vector2(246.5, 159.0)
## Mattress open area in local space (feet at origin) — walk in from the sides.
const MATTRESS_RECT := Rect2(-22.0, -54.0, 44.0, 48.0)
## Local Y at the foot of the mattress. Feet south of this (greater Y) draw over covers.
const COVER_SORT_LOCAL_Y := -8.0
const Z_BELOW_PLAYER := 4
const Z_ABOVE_PLAYER := 6
const EDIT_OK := Color(1.0, 1.0, 1.0, 0.55)
const EDIT_BAD := Color(1.0, 0.35, 0.35, 0.65)
## Footprint for placement samples (covers head + foot bars).
const PLACE_HALF := Vector2(24.0, 30.0)
const PLACE_OFFSET := Vector2(0.0, -28.0)
## How far each frame bar grows into the mattress (local px).
const FRAME_INSET := 15.0


var decor_uid: String = ""
var item_id: String = DecorCatalog.ITEM_BED
var scene_id: String = ""

var _base: Sprite2D
var _blanket: Sprite2D
var _arrows: Node2D
var _edit_mode := false
var _colliding := false


func _ready() -> void:
	y_sort_enabled = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build()
	add_to_group(String(TRUNK_GROUP))
	_apply_collision()
	set_process(true)
	set_process_unhandled_input(true)


func configure(uid: String, world_pos: Vector2, p_scene_id: String = "") -> void:
	decor_uid = uid
	position = world_pos
	if not p_scene_id.is_empty():
		scene_id = p_scene_id


func to_save_dict() -> Dictionary:
	return {
		"uid": decor_uid,
		"item_id": item_id,
		"scene": scene_id,
		"x": position.x,
		"y": position.y,
		"decorations": {},
	}


func contains_feet(feet_local_to_parent: Vector2) -> bool:
	if _edit_mode:
		return false
	var local := feet_local_to_parent - position
	return MATTRESS_RECT.has_point(local)


func set_edit_mode(enabled: bool) -> void:
	_edit_mode = enabled
	if _arrows != null:
		_arrows.visible = enabled
	_update_edit_tint()


func is_edit_mode() -> bool:
	return _edit_mode


func is_placement_valid() -> bool:
	return not _colliding


func refresh_collision_state(map_root: Node2D) -> void:
	_colliding = ForestTileCollision.footprint_blocked(
		map_root, position, PLACE_HALF, PLACE_OFFSET, self
	)
	_update_edit_tint()


func contains_world_point(world_pos: Vector2) -> bool:
	var center := global_position + Vector2(0.0, -30.0) * _map_scale()
	var half := Vector2(28.0, 38.0) * _map_scale()
	var delta := world_pos - center
	return absf(delta.x) <= half.x and absf(delta.y) <= half.y


func contains_screen_point(screen_pos: Vector2) -> bool:
	return talk_hit_rect_screen().has_point(screen_pos)


func talk_hit_rect_screen() -> Rect2:
	var top_left := get_global_transform_with_canvas() * Vector2(-28.0, -72.0)
	var bottom_right := get_global_transform_with_canvas() * Vector2(28.0, 8.0)
	return Rect2(top_left, bottom_right - top_left).abs()


func _process(_delta: float) -> void:
	_update_cover_sort()


func _update_cover_sort() -> void:
	if _blanket == null or _edit_mode:
		return
	var player := get_parent().get_node_or_null("Player") as Node2D if get_parent() != null else null
	if player == null:
		_blanket.z_index = Z_ABOVE_PLAYER
		return
	var local_y := player.position.y - position.y
	## South of the bed / foot of mattress → always render character on top of covers.
	## Higher up (side entry onto mattress) → covers can draw over the character.
	if local_y > COVER_SORT_LOCAL_Y:
		_blanket.z_index = Z_BELOW_PLAYER
	else:
		_blanket.z_index = Z_ABOVE_PLAYER


func _build() -> void:
	_base = _make_sprite("Base", TEX_BASE, Z_BELOW_PLAYER)
	_base.z_as_relative = false
	add_child(_base)
	_blanket = _make_sprite("Blanket", TEX_BLANKET, Z_ABOVE_PLAYER)
	_blanket.z_as_relative = false
	add_child(_blanket)
	_arrows = Node2D.new()
	_arrows.name = "EditArrows"
	_arrows.z_index = 10
	_arrows.z_as_relative = false
	_arrows.visible = false
	add_child(_arrows)
	_build_arrows()


func _make_sprite(layer_name: String, path: String, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = layer_name
	sprite.centered = false
	sprite.z_index = z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = load(path) as Texture2D
	sprite.position = -FEET_TEX_PX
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
		var tip := dir * 36.0 + Vector2(0.0, -28.0)
		var side := Vector2(-dir.y, dir.x) * 6.0
		arrow.polygon = PackedVector2Array([
			tip,
			tip - dir * 12.0 + side,
			tip - dir * 12.0 - side,
		])
		arrow.color = Color(1.0, 1.0, 1.0, 0.85)
		_arrows.add_child(arrow)


func _apply_collision() -> void:
	## Head/foot frame rectangles: rim outside + inset into the mattress.
	## Sides stay open so you can still walk onto the bed left/right.
	var foot_outer_y := 1.0
	var foot_inner_y := -3.0 - FRAME_INSET
	var head_outer_y := -58.0
	var head_inner_y := -54.0 + FRAME_INSET
	var foot := PackedVector2Array([
		Vector2(-24.0, foot_inner_y),
		Vector2(24.0, foot_inner_y),
		Vector2(24.0, foot_outer_y),
		Vector2(-24.0, foot_outer_y),
	])
	var head := PackedVector2Array([
		Vector2(-24.0, head_outer_y),
		Vector2(24.0, head_outer_y),
		Vector2(24.0, head_inner_y),
		Vector2(-24.0, head_inner_y),
	])
	set_meta("trunk_polygons", [foot, head])


func _update_edit_tint() -> void:
	if not _edit_mode:
		modulate = Color.WHITE
		return
	modulate = EDIT_BAD if _colliding else EDIT_OK


func _map_scale() -> float:
	var s := global_scale
	return maxf(maxf(absf(s.x), absf(s.y)), 0.001)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _edit_mode:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and contains_screen_point(touch.position):
			tapped.emit(self)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT and contains_screen_point(mouse.position):
			tapped.emit(self)
			get_viewport().set_input_as_handled()
