class_name ForestTileCollision
extends RefCounted
## Point/circle tests against TileSet physics layer 0 ("collision layer") on forest maps,
## plus trunk-base blockers (group "forest_trunk") and house base polygons (group "forest_house").

const PHYSICS_LAYER_INDEX := 0
## Horizontal feet reach around blockers.
const DEFAULT_RADIUS := 4.0
## Vertical feet reach — keep short so the head/body don't "feel" like the collider.
const DEFAULT_RADIUS_Y := 2.0
const TRUNK_GROUP := &"forest_trunk"
const HOUSE_GROUP := &"forest_house"
## Layers that should block only on opaque texels (not empty atlas padding).
const OPAQUE_OCCUPANCY_LAYERS := ["Furniture"]
const OPAQUE_ALPHA := 0.04
## "source_id|atlas_x|atlas_y" -> Rect2i in tile-local pixels (empty = fully transparent).
static var _tile_opaque_bounds_cache: Dictionary = {}
## texture.resource_path -> Image
static var _tile_image_cache: Dictionary = {}


static func resolve_move(
	map_root: Node2D,
	from: Vector2,
	motion: Vector2,
	radius: float = DEFAULT_RADIUS,
	radius_y: float = DEFAULT_RADIUS_Y,
	exclude: Node2D = null,
) -> Vector2:
	if map_root == null or motion.length_squared() < 0.0001:
		return from
	## `from` / `target` are actor feet positions (CottagePlayer.position).
	var target := from + motion
	if not is_blocked(map_root, target, radius, radius_y, exclude):
		return target
	## Slide on axes so corners don't fully stick the actor.
	var slid := from
	var x_only := Vector2(target.x, from.y)
	if not is_blocked(map_root, x_only, radius, radius_y, exclude):
		slid.x = target.x
	var y_only := Vector2(slid.x, target.y)
	if not is_blocked(map_root, y_only, radius, radius_y, exclude):
		slid.y = target.y
	return slid


static func is_blocked(
	map_root: Node2D,
	feet_pos: Vector2,
	radius: float = DEFAULT_RADIUS,
	radius_y: float = DEFAULT_RADIUS_Y,
	exclude: Node2D = null,
) -> bool:
	if map_root == null:
		return false
	if _trunk_blocks(map_root, feet_pos, radius, radius_y, exclude):
		return true
	if _house_blocks(map_root, feet_pos, radius, exclude):
		return true
	if _occupancy_blocks(map_root, feet_pos, radius, radius_y):
		return true
	for child in map_root.get_children():
		if child is TileMapLayer:
			if _layer_blocks(child as TileMapLayer, feet_pos, radius):
				return true
	return false


static func footprint_blocked(
	map_root: Node2D,
	feet_pos: Vector2,
	half_extents: Vector2,
	offset: Vector2 = Vector2(0.0, -2.0),
	exclude: Node2D = null,
) -> bool:
	## True if any sample inside a trunk-style AABB would be blocked by the world.
	if map_root == null:
		return false
	var center := feet_pos + offset
	var samples := [
		center,
		center + Vector2(-half_extents.x, 0.0),
		center + Vector2(half_extents.x, 0.0),
		center + Vector2(0.0, -half_extents.y),
		center + Vector2(0.0, half_extents.y),
		center + Vector2(-half_extents.x * 0.7, -half_extents.y * 0.7),
		center + Vector2(half_extents.x * 0.7, -half_extents.y * 0.7),
		center + Vector2(-half_extents.x * 0.7, half_extents.y * 0.7),
		center + Vector2(half_extents.x * 0.7, half_extents.y * 0.7),
	]
	for sample_v in samples:
		var sample: Vector2 = sample_v
		if is_blocked(map_root, sample, 1.0, 1.0, exclude):
			return true
	return false


static func _map_nodes_in_group(map_root: Node2D, group: StringName) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if map_root == null or not map_root.is_inside_tree():
		return out
	for node in map_root.get_tree().get_nodes_in_group(String(group)):
		if node is not Node2D:
			continue
		var n := node as Node2D
		if n == map_root or map_root.is_ancestor_of(n):
			out.append(n)
	return out


static func _map_local_pos(map_root: Node2D, node: Node2D) -> Vector2:
	if map_root == null or node == null:
		return Vector2.ZERO
	return map_root.to_local(node.global_position)


static func _trunk_blocks(
	map_root: Node2D,
	feet_pos: Vector2,
	radius: float,
	radius_y: float,
	exclude: Node2D = null,
) -> bool:
	for trunk in _map_nodes_in_group(map_root, TRUNK_GROUP):
		if exclude != null and (trunk == exclude or exclude.is_ancestor_of(trunk) or trunk.is_ancestor_of(exclude)):
			continue
		var origin := _map_local_pos(map_root, trunk)
		## Preferred: TileSet physics polygons baked into tree-local space (scale/flip matched).
		if trunk.has_meta("trunk_polygons"):
			var polys: Array = trunk.get_meta("trunk_polygons") as Array
			for poly_v in polys:
				var local_poly: PackedVector2Array = poly_v as PackedVector2Array
				if local_poly.size() < 3:
					continue
				var world_poly := PackedVector2Array()
				world_poly.resize(local_poly.size())
				for i in range(local_poly.size()):
					world_poly[i] = origin + local_poly[i]
				if _circle_hits_polygon(feet_pos, radius, world_poly):
					return true
			continue
		if not trunk.has_meta("trunk_half_extents"):
			continue
		var half: Vector2 = trunk.get_meta("trunk_half_extents", Vector2(5.0, 2.0)) as Vector2
		var offset: Vector2 = trunk.get_meta("trunk_offset", Vector2(0.0, -2.0)) as Vector2
		var center := origin + offset
		## Only the feet point is tested — short Y so body/head overlap doesn't block.
		var expanded := Vector2(half.x + radius, half.y + radius_y)
		var delta := feet_pos - center
		if absf(delta.x) <= expanded.x and absf(delta.y) <= expanded.y:
			return true
	return false


static func _house_blocks(
	map_root: Node2D,
	feet_pos: Vector2,
	radius: float,
	exclude: Node2D = null,
) -> bool:
	for house in _map_nodes_in_group(map_root, HOUSE_GROUP):
		if exclude != null and (house == exclude or exclude.is_ancestor_of(house) or house.is_ancestor_of(exclude)):
			continue
		if not house.has_meta("house_polygons"):
			continue
		var origin := _map_local_pos(map_root, house)
		var polys: Array = house.get_meta("house_polygons") as Array
		for poly_v in polys:
			var local_poly: PackedVector2Array = poly_v as PackedVector2Array
			if local_poly.size() < 3:
				continue
			var world_poly := PackedVector2Array()
			world_poly.resize(local_poly.size())
			for i in range(local_poly.size()):
				world_poly[i] = origin + local_poly[i]
			if _circle_hits_polygon(feet_pos, radius, world_poly):
				return true
	return false


## Maps may expose get_blocking_tile_layer_names() -> PackedStringArray / Array.
## Walls: any painted cell is a full-tile blocker.
## Furniture: only opaque texels inside the atlas tile block.
static func _occupancy_blocks(
	map_root: Node2D,
	feet_pos: Vector2,
	radius: float,
	radius_y: float,
) -> bool:
	if map_root == null or not map_root.has_method("get_blocking_tile_layer_names"):
		return false
	var names_v: Variant = map_root.call("get_blocking_tile_layer_names")
	if names_v == null:
		return false
	for name_v in names_v:
		var layer_name := String(name_v)
		var layer := map_root.get_node_or_null(layer_name) as TileMapLayer
		if layer_name in OPAQUE_OCCUPANCY_LAYERS:
			if _occupancy_layer_blocks_opaque(layer, feet_pos, radius, radius_y):
				return true
		elif _occupancy_layer_blocks(layer, feet_pos, radius, radius_y):
			return true
	return false


static func _occupancy_layer_blocks(
	layer: TileMapLayer,
	pos: Vector2,
	radius: float,
	radius_y: float,
) -> bool:
	if layer == null or not is_instance_valid(layer):
		return false
	if not layer.visible or not layer.collision_enabled:
		return false
	var half := 8.0
	if layer.tile_set != null:
		half = float(layer.tile_set.tile_size.x) * 0.5
	var center_cell := layer.local_to_map(pos)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := center_cell + Vector2i(dx, dy)
			if layer.get_cell_source_id(cell) < 0:
				continue
			## map_to_local returns the cell center for TileMapLayer.
			var origin := layer.map_to_local(cell)
			var delta := pos - origin
			if absf(delta.x) <= half + radius and absf(delta.y) <= half + radius_y:
				return true
	return false


static func _occupancy_layer_blocks_opaque(
	layer: TileMapLayer,
	pos: Vector2,
	radius: float,
	radius_y: float,
) -> bool:
	if layer == null or not is_instance_valid(layer) or layer.tile_set == null:
		return false
	if not layer.visible or not layer.collision_enabled:
		return false
	var tile_size: Vector2i = layer.tile_set.tile_size
	var half := Vector2(tile_size) * 0.5
	var center_cell := layer.local_to_map(pos)
	var samples := _feet_samples(pos, radius, radius_y)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := center_cell + Vector2i(dx, dy)
			var source_id := layer.get_cell_source_id(cell)
			if source_id < 0 or not layer.tile_set.has_source(source_id):
				continue
			var atlas_coords := layer.get_cell_atlas_coords(cell)
			var opaque := _tile_opaque_bounds(layer.tile_set, source_id, atlas_coords)
			if opaque.size.x <= 0 or opaque.size.y <= 0:
				continue
			var origin := layer.map_to_local(cell)
			var top_left := origin - half
			## Quick reject against opaque AABB (tile-local px → layer local).
			var opaque_min := top_left + Vector2(opaque.position)
			var opaque_max := opaque_min + Vector2(opaque.size)
			var expanded_min := opaque_min - Vector2(radius, radius_y)
			var expanded_max := opaque_max + Vector2(radius, radius_y)
			if (
				pos.x < expanded_min.x
				or pos.x > expanded_max.x
				or pos.y < expanded_min.y
				or pos.y > expanded_max.y
			):
				continue
			var image := _tile_atlas_image(layer.tile_set, source_id)
			if image == null:
				## Fallback: opaque AABB only.
				return true
			var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
			if source == null:
				return true
			var region: Rect2i = source.get_tile_texture_region(atlas_coords)
			for sample_v in samples:
				var sample: Vector2 = sample_v
				var local_px := sample - top_left
				var px := Vector2i(floori(local_px.x), floori(local_px.y))
				if px.x < 0 or px.y < 0 or px.x >= tile_size.x or px.y >= tile_size.y:
					continue
				var atlas_px := region.position + px
				if (
					atlas_px.x < 0
					or atlas_px.y < 0
					or atlas_px.x >= image.get_width()
					or atlas_px.y >= image.get_height()
				):
					continue
				if image.get_pixel(atlas_px.x, atlas_px.y).a > OPAQUE_ALPHA:
					return true
	return false


static func _feet_samples(pos: Vector2, radius: float, radius_y: float) -> Array[Vector2]:
	var samples: Array[Vector2] = [pos]
	if radius <= 0.0 and radius_y <= 0.0:
		return samples
	const RING := 4
	for i in range(RING):
		var angle := TAU * float(i) / float(RING)
		samples.append(pos + Vector2(cos(angle) * radius, sin(angle) * radius_y))
	return samples


static func _tile_opaque_bounds(
	tile_set: TileSet,
	source_id: int,
	atlas_coords: Vector2i,
) -> Rect2i:
	var key := "%d|%d|%d" % [source_id, atlas_coords.x, atlas_coords.y]
	if _tile_opaque_bounds_cache.has(key):
		return _tile_opaque_bounds_cache[key] as Rect2i
	var empty := Rect2i()
	var source := tile_set.get_source(source_id) as TileSetAtlasSource
	if source == null or not source.has_tile(atlas_coords):
		_tile_opaque_bounds_cache[key] = empty
		return empty
	var image := _tile_atlas_image(tile_set, source_id)
	if image == null:
		## Unknown art — treat the whole tile as solid.
		var full := Rect2i(Vector2i.ZERO, tile_set.tile_size)
		_tile_opaque_bounds_cache[key] = full
		return full
	var region: Rect2i = source.get_tile_texture_region(atlas_coords)
	var min_x := region.size.x
	var min_y := region.size.y
	var max_x := -1
	var max_y := -1
	for y in range(region.size.y):
		for x in range(region.size.x):
			var atlas_px := region.position + Vector2i(x, y)
			if (
				atlas_px.x < 0
				or atlas_px.y < 0
				or atlas_px.x >= image.get_width()
				or atlas_px.y >= image.get_height()
			):
				continue
			if image.get_pixel(atlas_px.x, atlas_px.y).a > OPAQUE_ALPHA:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	var bounds := empty if max_x < 0 else Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	_tile_opaque_bounds_cache[key] = bounds
	return bounds


static func _tile_atlas_image(tile_set: TileSet, source_id: int) -> Image:
	var source := tile_set.get_source(source_id) as TileSetAtlasSource
	if source == null or source.texture == null:
		return null
	var path := source.texture.resource_path
	var cache_key := path if not path.is_empty() else str(source.texture.get_instance_id())
	if _tile_image_cache.has(cache_key):
		return _tile_image_cache[cache_key] as Image
	var image := source.texture.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	_tile_image_cache[cache_key] = image
	return image


static func _layer_blocks(layer: TileMapLayer, pos: Vector2, radius: float) -> bool:
	if layer.tile_set == null:
		return false
	if not layer.collision_enabled:
		return false
	## TileSet may have no physics layers (or map cells pointing at removed atlases).
	if layer.tile_set.get_physics_layers_count() <= PHYSICS_LAYER_INDEX:
		return false
	var center_cell := layer.local_to_map(pos)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := center_cell + Vector2i(dx, dy)
			var source_id := layer.get_cell_source_id(cell)
			if source_id < 0 or not layer.tile_set.has_source(source_id):
				continue
			var atlas_coords := layer.get_cell_atlas_coords(cell)
			var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource
			if source == null or not source.has_tile(atlas_coords):
				continue
			var tile_data := layer.get_cell_tile_data(cell)
			if tile_data == null:
				continue
			var poly_count := tile_data.get_collision_polygons_count(PHYSICS_LAYER_INDEX)
			if poly_count <= 0:
				continue
			var origin := layer.map_to_local(cell)
			for pi in range(poly_count):
				var pts := tile_data.get_collision_polygon_points(PHYSICS_LAYER_INDEX, pi)
				if pts.size() < 3:
					continue
				var world_poly := PackedVector2Array()
				world_poly.resize(pts.size())
				for i in range(pts.size()):
					world_poly[i] = origin + pts[i]
				if _circle_hits_polygon(pos, radius, world_poly):
					return true
	return false


static func _circle_hits_polygon(center: Vector2, radius: float, polygon: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(center, polygon):
		return true
	if radius <= 0.0:
		return false
	## Sample the ring so thin trunks still catch a small feet radius.
	const SAMPLES := 8
	for i in range(SAMPLES):
		var angle := TAU * float(i) / float(SAMPLES)
		var sample := center + Vector2(cos(angle), sin(angle)) * radius
		if Geometry2D.is_point_in_polygon(sample, polygon):
			return true
	## Also reject if any polygon edge is closer than radius.
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		if _distance_to_segment(center, a, b) <= radius:
			return true
	return false


static func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / len_sq, 0.0, 1.0)
	return point.distance_to(a + ab * t)
