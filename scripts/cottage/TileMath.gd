class_name TileMath
extends RefCounted
## Single source of truth for the 16px world grid and tile/chunk conversions.
## Every map, actor, and streamer should use these instead of local copies.

## World tile edge in pixels (int and float forms so consts can reference either).
const TILE_PX := 16
const TILE_PX_F := 16.0


static func world_to_tile(world_pos: Vector2, tile_size: int = TILE_PX) -> Vector2i:
	return Vector2i(
		int(floor(world_pos.x / float(tile_size))),
		int(floor(world_pos.y / float(tile_size))),
	)


static func tile_origin(tile: Vector2i, tile_size: int = TILE_PX) -> Vector2:
	return Vector2(float(tile.x * tile_size), float(tile.y * tile_size))


static func tile_to_world_center(tile: Vector2i, tile_size: int = TILE_PX) -> Vector2:
	var half := float(tile_size) * 0.5
	return tile_origin(tile, tile_size) + Vector2(half, half)


static func tile_to_chunk(tile: Vector2i, chunk_size_tiles: int) -> Vector2i:
	var size := float(maxi(1, chunk_size_tiles))
	return Vector2i(
		int(floor(float(tile.x) / size)),
		int(floor(float(tile.y) / size)),
	)


static func cell_key(cell: Vector2i) -> StringName:
	return StringName("%d,%d" % [cell.x, cell.y])


static func parse_cell_key(key: StringName) -> Vector2i:
	var parts := String(key).split(",")
	if parts.size() < 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))


## Screen (viewport) position to a CanvasItem's local space, including camera
## and any map scale applied by hub fitting.
static func screen_to_local(item: CanvasItem, screen_pos: Vector2) -> Vector2:
	return item.get_global_transform_with_canvas().affine_inverse() * screen_pos
