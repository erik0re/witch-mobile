class_name CottageMapLib
extends RefCounted
## Shared map-scene helpers used by every cottage map (interiors + forests):
## zone guide syncing, pending-spawn application, and display filtering.

## Sentinels: "no default" — keep the player's scene-placed position/facing.
const NO_SPAWN_TILE := Vector2i(-1, -1)
const NO_FACING := -1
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


## Push zone rect/colors/visibility into a ForestZoneGuide child (if present).
static func sync_zone_guide(
	map: Node2D,
	guide_name: String,
	zone_tiles: Rect2i,
	outline: Color,
	fill: Color,
	show_zone: bool,
) -> void:
	var guide := map.get_node_or_null(guide_name) as Node2D
	if guide == null:
		return
	if guide.has_method("set_zone_rect"):
		guide.set_zone_rect(zone_tiles)
	if "outline_color" in guide:
		guide.outline_color = outline
	if "fill_color" in guide:
		guide.fill_color = fill
	if "show_guide" in guide:
		guide.show_guide = show_zone
	if "tile_size" in guide:
		guide.tile_size = TileMath.TILE_PX
	guide.visible = show_zone
	guide.queue_redraw()


## Place the map's Player at the pending spawn tile (or a default) and apply
## pending facing. Consumes the GameState handoff either way. Pass NO_SPAWN_TILE
## / NO_FACING to keep the scene-placed position or facing when nothing pends.
static func apply_pending_spawn(map: Node2D, default_tile: Vector2i, default_facing: int) -> void:
	var player := map.get_node_or_null("Player") as Node2D
	if player == null:
		return
	var tile := GameState.consume_pending_spawn()
	if tile.x < 0 or tile.y < 0:
		tile = default_tile
	if tile.x >= 0 and tile.y >= 0 and player.has_method("apply_spawn_tile"):
		player.apply_spawn_tile(tile)
	var facing := GameState.consume_pending_facing()
	if facing < 0:
		facing = default_facing
	if facing >= 0 and player.has_method("apply_spawn_facing"):
		player.apply_spawn_facing(facing)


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
		var offset := Vector2(float((i % 3) - 1), floorf(float(i) / 3.0)) * float(TileMath.TILE_PX) * 1.5
		pet.setup(
			str(entry.get("type", "")),
			home + offset,
			str(entry.get("name", "")),
			str(entry.get("uid", ""))
		)
		pet.set_hat(str(entry.get("hat", "")))
		pet.configure_wander(home, radius)
