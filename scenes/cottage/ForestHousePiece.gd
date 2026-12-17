class_name ForestHousePiece
extends ForestDecorStump
## Decorate-mode handle for the stump house. It has no art of its own: it moves
## the house node ForestHome spawned (ForestHouseProp) through the same tap /
## drag / Finish flow as the other décor, and ForestDecorManager saves its spot
## to GameState.home_house_feet instead of placed_decor.

const UID := "home_house"
## Grid step (px) when checking the house base against trunks and walls; finer
## than the smallest décor footprint.
const CHECK_STEP := 8.0
## How close the player's feet may come to the base before the spot is refused.
const PLAYER_CLEARANCE := 6.0

var house: Node2D
## The house base, feet-local (union of its collision polygons).
var _base_rect := Rect2()


func _ready() -> void:
	z_as_relative = true
	z_index = WORLD_Y_SORT_Z
	set_process_unhandled_input(true)


func configure_house(node: Node2D) -> void:
	house = node
	decor_uid = UID
	item_id = UID
	name = "HousePiece"
	position = node.position
	var first := true
	for poly_v in node.get_meta("house_polygons", []) as Array:
		for point in poly_v as PackedVector2Array:
			_base_rect = Rect2(point, Vector2.ZERO) if first else _base_rect.expand(point)
			first = false


func can_seat_pet() -> bool:
	return false


func get_feet_world() -> Vector2:
	return position


func set_feet_world(feet: Vector2) -> void:
	position = feet
	if house != null:
		ForestHouseProp.move(house, feet)


func set_edit_mode(enabled: bool) -> void:
	_edit_mode = enabled
	_update_edit_tint()


func refresh_collision_state(map_root: Node2D) -> void:
	_colliding = _spot_blocked(map_root)
	_update_edit_tint()


func contains_world_point(world_pos: Vector2) -> bool:
	var sprite := _sprite()
	return sprite != null and (sprite.get_global_transform() * sprite.get_rect()).has_point(world_pos)


func talk_hit_rect_screen() -> Rect2:
	var sprite := _sprite()
	if sprite == null:
		return Rect2()
	return sprite.get_global_transform_with_canvas() * sprite.get_rect()


func _sync_body() -> void:
	pass


func _update_edit_tint() -> void:
	if house == null:
		return
	if not _edit_mode:
		house.modulate = Color.WHITE
	else:
		house.modulate = EDIT_BAD if _colliding else EDIT_OK


func _sprite() -> Sprite2D:
	return house.get_node_or_null("Sprite") as Sprite2D if house != null else null


## Off the map, on a wall / trunk / other décor, or on top of the player.
func _spot_blocked(map_root: Node2D) -> bool:
	if map_root == null or house == null:
		return false
	var feet := get_feet_world()
	var sprite := _sprite()
	if sprite != null and map_root.has_method("get_map_size_pixels"):
		var art := sprite.transform * sprite.get_rect()
		art.position += feet
		var map_rect := Rect2(Vector2.ZERO, map_root.call("get_map_size_pixels") as Vector2)
		if not map_rect.encloses(art):
			return true
	var base := Rect2(_base_rect.position + feet, _base_rect.size)
	var player := map_root.get_node_or_null("Player") as Node2D
	if player != null and base.grow(PLAYER_CLEARANCE).has_point(player.position):
		return true
	var x := base.position.x
	while x <= base.end.x:
		var y := base.position.y
		while y <= base.end.y:
			if ForestTileCollision.is_blocked(map_root, Vector2(x, y), 1.0, 1.0, house):
				return true
			y += CHECK_STEP
		x += CHECK_STEP
	return false
