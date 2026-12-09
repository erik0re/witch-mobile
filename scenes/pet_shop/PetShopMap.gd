class_name PetShopMap
extends Node2D
## Full-screen wood-floor shop. Four random pets wander the carpet.
## The map runs at forest scale (so the player, pets, speed and tap boxes match
## Forest Home); only the floor art is stretched to fill the screen.

const FLOOR_TEX := preload("res://assets/cottage/pet_shop/floor.png")
const TILE_SIZE := TileMath.TILE_PX
const SHOP_PET_COUNT := 4
const WORLD_SCALE := 3.0
const PET_WANDER_RADIUS := 26.0
## Carpet in floor-texture pixels (maroon rug).
const CARPET := Rect2(8, 23, 76, 129)

var _floor: Sprite2D
var _pets_root: Node2D
var _shop_pets: Array[CottagePet] = []
var _world_size := Vector2.ZERO
var _populated := false


func _ready() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_floor()
	var parent := get_parent() as Control
	if parent != null and not parent.resized.is_connected(fit_to_viewport):
		parent.resized.connect(fit_to_viewport)
	fit_to_viewport()


func is_indoor_map() -> bool:
	return true


func get_tile_size() -> int:
	return TILE_SIZE


func get_walkable_rect_tiles() -> Rect2i:
	var size_px := _world_size if _world_size != Vector2.ZERO else FLOOR_TEX.get_size()
	return Rect2i(
		Vector2i.ZERO,
		Vector2i(
			maxi(1, int(floor(size_px.x / float(TILE_SIZE)))),
			maxi(1, int(floor(size_px.y / float(TILE_SIZE)))),
		)
	)


func get_map_origin_tiles() -> Vector2i:
	return Vector2i.ZERO


func get_map_size_tiles() -> Vector2i:
	return get_walkable_rect_tiles().size


func get_camera_padding_tiles() -> Vector4:
	return Vector4.ZERO


func get_shop_pets() -> Array[CottagePet]:
	return _shop_pets


func remove_shop_pet(pet: CottagePet) -> void:
	if pet == null:
		return
	_shop_pets.erase(pet)
	if is_instance_valid(pet):
		pet.queue_free()


func pet_at_screen(screen_pos: Vector2) -> CottagePet:
	var best: CottagePet = null
	var best_bottom := -INF
	for pet in _shop_pets:
		if pet == null or not is_instance_valid(pet) or not pet.visible:
			continue
		if not pet.contains_screen_point(screen_pos):
			continue
		var bottom := pet.talk_hit_rect_screen().end.y
		if bottom > best_bottom:
			best_bottom = bottom
			best = pet
	return best


func fit_to_viewport() -> void:
	var parent := get_parent() as Control
	if parent == null or parent.size.x <= 0.0 or parent.size.y <= 0.0:
		return
	var src := FLOOR_TEX.get_size()
	if src.x <= 0.0 or src.y <= 0.0:
		return
	scale = Vector2(WORLD_SCALE, WORLD_SCALE)
	position = Vector2.ZERO
	_world_size = parent.size / WORLD_SCALE
	_floor.scale = _world_size / src
	if not _populated:
		_populated = true
		_setup_player()
		_spawn_shop_pets()
	var player := get_node_or_null("Player") as CottagePlayer
	if player != null:
		player.refresh_map_bounds()
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam != null:
			cam.enabled = false


## Carpet rect in map (world) units for the current floor stretch.
func _carpet_world() -> Rect2:
	var k := _floor.scale
	return Rect2(CARPET.position * k, CARPET.size * k)


func _build_floor() -> void:
	_floor = Sprite2D.new()
	_floor.name = "Floor"
	_floor.texture = FLOOR_TEX
	_floor.centered = false
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.z_index = -1
	add_child(_floor)
	move_child(_floor, 0)


func _setup_player() -> void:
	var player := get_node_or_null("Player") as CottagePlayer
	if player == null:
		return
	var carpet := _carpet_world()
	player.position = (carpet.position + carpet.size * 0.5).round()
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.enabled = false


func _spawn_shop_pets() -> void:
	_pets_root = Node2D.new()
	_pets_root.name = "ShopPets"
	_pets_root.y_sort_enabled = true
	_pets_root.z_index = 5
	add_child(_pets_root)
	var carpet := _carpet_world()
	var inset := Vector2(minf(24.0, carpet.size.x * 0.25), minf(30.0, carpet.size.y * 0.2))
	var corners: Array[Vector2] = [
		carpet.position + inset,
		Vector2(carpet.end.x - inset.x, carpet.position.y + inset.y),
		Vector2(carpet.position.x + inset.x, carpet.end.y - inset.y),
		carpet.end - inset,
	]
	var types := PetCatalog.pick_shop_types(SHOP_PET_COUNT)
	var used_names: Dictionary = {}
	for i in types.size():
		var pet_name := PetCatalog.random_name()
		var guard := 0
		while used_names.has(pet_name) and guard < 12:
			pet_name = PetCatalog.random_name()
			guard += 1
		used_names[pet_name] = true
		var pet := CottagePet.new()
		pet.name = "ShopPet_%d" % i
		_pets_root.add_child(pet)
		var home: Vector2 = corners[i] if i < corners.size() else (carpet.position + carpet.size * 0.5)
		pet.setup(types[i], home.round(), pet_name)
		pet.configure_wander(home, PET_WANDER_RADIUS)
		_shop_pets.append(pet)
