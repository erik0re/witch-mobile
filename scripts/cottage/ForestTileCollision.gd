class_name ForestTileCollision
extends RefCounted
## Point/circle tests against TileSet physics layer 0 ("collision layer") on forest maps.

const PHYSICS_LAYER_INDEX := 0
const DEFAULT_RADIUS := 5.0


static func resolve_move(
	map_root: Node2D,
	from: Vector2,
	motion: Vector2,
	radius: float = DEFAULT_RADIUS,
) -> Vector2:
	if map_root == null or motion.length_squared() < 0.0001:
		return from
	var target := from + motion
	if not is_blocked(map_root, target, radius):
		return target
	## Slide on axes so corners don't fully stick the actor.
	var slid := from
	var x_only := Vector2(target.x, from.y)
	if not is_blocked(map_root, x_only, radius):
		slid.x = target.x
	var y_only := Vector2(slid.x, target.y)
	if not is_blocked(map_root, y_only, radius):
		slid.y = target.y
	return slid


static func is_blocked(map_root: Node2D, pos: Vector2, radius: float = DEFAULT_RADIUS) -> bool:
	if map_root == null:
		return false
	for child in map_root.get_children():
		if child is TileMapLayer:
			if _layer_blocks(child as TileMapLayer, pos, radius):
				return true
	return false


static func _layer_blocks(layer: TileMapLayer, pos: Vector2, radius: float) -> bool:
	if layer.tile_set == null:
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
