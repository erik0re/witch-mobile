class_name CottageMapLib
extends RefCounted
## Shared map-scene helpers used by every cottage map (interiors + forests):
## zone guide syncing, pending-spawn application, and display filtering.

## Sentinels: "no default" — keep the player's scene-placed position/facing.
const NO_SPAWN_TILE := Vector2i(-1, -1)
const NO_FACING := -1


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
