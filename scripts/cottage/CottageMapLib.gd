class_name CottageMapLib
extends RefCounted
## Shared map-scene helpers used by every cottage map (interiors + forests):
## player spawn placement, home pets, and display filtering.

const _COTTAGE_PET_SCRIPT := preload("res://scenes/cottage/CottagePet.gd")


## Nearest-neighbor filtering on the map and its (grand)children so 16px art
## stays crisp at any zoom.
static func apply_nearest_filter(map: Node2D) -> void:
	map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for child in map.get_children():
		if child is CanvasItem:
			(child as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			for nested in child.get_children():
				if nested is CanvasItem:
					(nested as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Places the map's Player on `tile`, facing `facing` (a CottagePlayer.Facing).
static func place_player(map: Node2D, tile: Vector2i, facing: int) -> void:
	## Duck-typed: maps are @tool scripts and the Player isn't.
	var player := map.get_node_or_null("Player")
	if player == null or not player.has_method("apply_spawn_tile"):
		return
	player.call("apply_spawn_tile", tile)
	player.call("apply_spawn_facing", facing)


## Spawn every owned pet whose location is home onto `map`, wandering `home`.
static func spawn_owned_home_pets(map: Node2D, home: Vector2, radius_px: float) -> void:
	if map == null or Engine.is_editor_hint():
		return
	var pet_root := map.get_node_or_null("CottagePets") as Node2D
	if pet_root == null:
		pet_root = Node2D.new()
		pet_root.name = "CottagePets"
		pet_root.y_sort_enabled = true
		pet_root.z_index = 5
		map.add_child(pet_root)
	for child in pet_root.get_children():
		child.queue_free()
	var pets := GameState.get_pets_at(GameState.PET_LOCATION_HOME)
	var radius := maxf(radius_px, 16.0)
	for i in pets.size():
		var entry: Dictionary = pets[i]
		var pet: CottagePet = _COTTAGE_PET_SCRIPT.new() as CottagePet
		pet.name = "CottagePet_%d" % i
		pet_root.add_child(pet)
		var offset := Vector2(float((i % 5) - 2), floorf(float(i) / 5.0)) * float(TileMath.TILE_PX) * 1.2
		pet.setup(
			str(entry.get("type", "")),
			home + offset,
			str(entry.get("name", "")),
			str(entry.get("uid", ""))
		)
		pet.set_hat(str(entry.get("hat", "")))
		pet.configure_wander(home, radius)
