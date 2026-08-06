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


static func _trunk_blocks(
	map_root: Node2D,
	feet_pos: Vector2,
	radius: float,
	radius_y: float,
	exclude: Node2D = null,
) -> bool:
	for child in map_root.get_children():
		if child is not Node2D or not child.is_in_group(String(TRUNK_GROUP)):
			continue
		var trunk := child as Node2D
		if exclude != null and (trunk == exclude or exclude.is_ancestor_of(trunk) or trunk.is_ancestor_of(exclude)):
			continue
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
					world_poly[i] = trunk.position + local_poly[i]
				if _circle_hits_polygon(feet_pos, radius, world_poly):
					return true
			continue
		if not trunk.has_meta("trunk_half_extents"):
			continue
		var half: Vector2 = trunk.get_meta("trunk_half_extents", Vector2(5.0, 2.0)) as Vector2
		var offset: Vector2 = trunk.get_meta("trunk_offset", Vector2(0.0, -2.0)) as Vector2
		var center := trunk.position + offset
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
	for child in map_root.get_children():
		if child is not Node2D or not child.is_in_group(String(HOUSE_GROUP)):
			continue
		var house := child as Node2D
		if exclude != null and (house == exclude or exclude.is_ancestor_of(house) or house.is_ancestor_of(exclude)):
			continue
		if not house.has_meta("house_polygons"):
			continue
		var polys: Array = house.get_meta("house_polygons") as Array
		for poly_v in polys:
			var local_poly: PackedVector2Array = poly_v as PackedVector2Array
			if local_poly.size() < 3:
				continue
			var world_poly := PackedVector2Array()
			world_poly.resize(local_poly.size())
			for i in range(local_poly.size()):
				world_poly[i] = house.position + local_poly[i]
			if _circle_hits_polygon(feet_pos, radius, world_poly):
				return true
	return false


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
