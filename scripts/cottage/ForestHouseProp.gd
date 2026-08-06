class_name ForestHouseProp
extends RefCounted
## Feet-anchored house sprite with opaque tile-row collision (not a forest trunk).
## Same y-sort band as trees/player so you can walk behind or in front.

const WORLD_Y_SORT_Z := 5
const HOUSE_GROUP := &"forest_house"
const TILE_PX := 16
const ALPHA := 0.04
## Entry strip at the door sill (world pixels). Was 10×4; now 3× wider, 2× taller.
const DOOR_ENTRY_W_PX := 30.0
const DOOR_ENTRY_H_PX := 8.0
## Extra height south of the sill so you can walk into the door from below.
const DOOR_ENTRY_DOWN_PX := 15.0
## Extra width on the west side of the sill.
const DOOR_ENTRY_LEFT_PX := 20.0


static func _door_zone_rect(sill_world: Vector2) -> Rect2:
	return Rect2(
		Vector2(
			sill_world.x - DOOR_ENTRY_W_PX * 0.5 - DOOR_ENTRY_LEFT_PX,
			sill_world.y - DOOR_ENTRY_H_PX,
		),
		Vector2(DOOR_ENTRY_W_PX + DOOR_ENTRY_LEFT_PX, DOOR_ENTRY_H_PX + DOOR_ENTRY_DOWN_PX),
	)

const SOURCE_TEXTURES := {
	12: "res://assets/home/craftpix/sprites/hobbit_house_1.png",
	14: "res://assets/home/craftpix/sprites/hobbit_house_2.png",
	15: "res://assets/home/craftpix/sprites/hobbit_house_3.png",
}

const MUSHROOM_HOUSE_PATH := "res://assets/home/craftpix/sprites/mushroom_house.png"


static func spawn(
	forest: Node2D,
	tex: Texture2D,
	feet_world: Vector2,
	house_name: String = "House",
) -> Node2D:
	if forest == null or tex == null:
		return null
	var region := SpriteRegionUtil.opaque_region(tex)
	var display_h := float(region.size.y) if region.size.y > 0 else float(tex.get_height())
	## Hobbit grass fringe hangs south of the door — y-sort at the door sill so a
	## character still south of the door draws in front. Visual art stays at feet_world.
	var sort_local_y := _y_sort_local_y(tex, region, display_h)

	var root := Node2D.new()
	root.name = house_name
	root.position = feet_world + Vector2(0.0, sort_local_y)
	root.z_index = WORLD_Y_SORT_Z
	root.y_sort_enabled = false
	root.add_to_group(String(HOUSE_GROUP))
	root.set_meta("ignore_wind", true)
	root.set_meta("house_texture", tex)
	root.set_meta("visual_feet_world", feet_world)

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.z_as_relative = true
	sprite.z_index = 0
	SpriteRegionUtil.setup_feet_anchored_sprite(sprite, tex, display_h, region, true)
	## Sprite was anchored for root-at-feet; shift so world art stays put after sort nudge.
	sprite.position -= Vector2(0.0, sort_local_y)
	root.add_child(sprite)

	var row_offset := _collision_tile_row_offset(tex)
	var polys: Array = _build_row_collision_polygons(tex, region, display_h, row_offset)
	if absf(sort_local_y) > 0.01:
		polys = _offset_polygons(polys, Vector2(0.0, -sort_local_y))
	root.set_meta("house_polygons", polys)
	root.set_meta("door_entry_zone", door_entry_zone_world(tex, feet_world))

	forest.add_child(root)
	return root


static func is_mushroom_house(tex: Texture2D) -> bool:
	if tex == null:
		return false
	var path := tex.resource_path
	return path.ends_with("mushroom_house.png") or path == MUSHROOM_HOUSE_PATH


static func _collision_tile_row_offset(tex: Texture2D) -> int:
	## 0 = bottom tile row of the opaque sprite; 1 = second-to-bottom.
	## Hobbit mounds: solid base is one tile above the grass fringe.
	## Mushroom: solid stem foot is on the bottom tile row.
	return 0 if is_mushroom_house(tex) else 1


static func _y_sort_local_y(tex: Texture2D, region: Rect2i, display_h: float) -> float:
	## Local Y of the y-sort point relative to visual feet (0). Negative = north.
	## Mushroom: sort at feet. Hobbit: sort at bottom of the dark door run (not grass tips).
	if tex == null or region.size.y < 1 or is_mushroom_house(tex):
		return 0.0
	var scale_factor := display_h / float(region.size.y)
	var feet_row := SpriteRegionUtil.opaque_bottom_row(tex, region, ALPHA)
	var feet_local_y := float(feet_row - region.position.y + 1) * scale_factor
	var door := _find_door_anchor(tex, region)
	var sort_tex_y := float(_door_plank_bottom_y(tex, region, door.x) + 1)
	var sort_local := _texture_point_to_local(
		Vector2(float(door.x) + 0.5, sort_tex_y),
		region,
		scale_factor,
		feet_local_y,
	)
	## Never push the sort point south of the feet (would invert front/behind).
	return minf(0.0, sort_local.y)


static func _offset_polygons(polys: Array, delta: Vector2) -> Array:
	var out: Array = []
	for poly_v in polys:
		var poly: PackedVector2Array = poly_v as PackedVector2Array
		var shifted := PackedVector2Array()
		shifted.resize(poly.size())
		for i in range(poly.size()):
			shifted[i] = poly[i] + delta
		out.append(shifted)
	return out


static func _build_row_collision_polygons(
	tex: Texture2D,
	region: Rect2i,
	display_h: float,
	rows_up_from_bottom: int,
) -> Array:
	var out: Array = []
	if tex == null or region.size.x < 1 or region.size.y < 1:
		return out
	var image := tex.get_image()
	if image == null or image.is_empty():
		return out
	if image.is_compressed():
		image.decompress()

	var feet_row := SpriteRegionUtil.opaque_bottom_row(tex, region, ALPHA)
	## Tile row that contains the bottommost opaque pixel, then step up.
	var bottom_tile_y := int(floor(float(feet_row) / float(TILE_PX))) * TILE_PX
	var tile_y0 := bottom_tile_y - rows_up_from_bottom * TILE_PX
	var tile_y1 := tile_y0 + TILE_PX - 1
	## Clip to opaque region.
	tile_y0 = clampi(tile_y0, region.position.y, region.position.y + region.size.y - 1)
	tile_y1 = clampi(tile_y1, region.position.y, region.position.y + region.size.y - 1)
	if tile_y1 < tile_y0:
		return out

	var scale_factor := display_h / float(region.size.y)
	var feet_local_y := float(feet_row - region.position.y + 1) * scale_factor

	## Contiguous opaque column runs inside the tile row → one box each.
	var run_x0 := -1
	var x_end := region.position.x + region.size.x
	for x in range(region.position.x, x_end + 1):
		var solid := false
		if x < x_end:
			for y in range(tile_y0, tile_y1 + 1):
				if image.get_pixel(x, y).a > ALPHA:
					solid = true
					break
		if solid:
			if run_x0 < 0:
				run_x0 = x
		elif run_x0 >= 0:
			var poly := _run_to_local_poly(
				run_x0, x - 1, tile_y0, tile_y1, image, region, scale_factor, feet_local_y
			)
			if poly.size() >= 3:
				out.append(poly)
			run_x0 = -1
	return out


static func _run_to_local_poly(
	x0: int,
	x1: int,
	y0: int,
	y1: int,
	image: Image,
	region: Rect2i,
	scale_factor: float,
	feet_local_y: float,
) -> PackedVector2Array:
	## Tighten vertical bounds to opaque pixels in this run (still within the tile row).
	var opaque_y0 := y1
	var opaque_y1 := y0
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			if image.get_pixel(x, y).a > ALPHA:
				opaque_y0 = mini(opaque_y0, y)
				opaque_y1 = maxi(opaque_y1, y)
	if opaque_y1 < opaque_y0:
		return PackedVector2Array()
	## Inclusive tex pixels → local quad (feet at origin, centered like the sprite).
	var tl := _texture_point_to_local(Vector2(float(x0), float(opaque_y0)), region, scale_factor, feet_local_y)
	var br := _texture_point_to_local(
		Vector2(float(x1) + 1.0, float(opaque_y1) + 1.0),
		region,
		scale_factor,
		feet_local_y,
	)
	return PackedVector2Array([
		Vector2(tl.x, tl.y),
		Vector2(br.x, tl.y),
		Vector2(br.x, br.y),
		Vector2(tl.x, br.y),
	])


static func door_entry_zone_world(tex: Texture2D, feet_world: Vector2) -> Rect2:
	## Wide sill strip centered on the door column, extended south for approach.
	if tex == null:
		return _door_zone_rect(feet_world)
	var region := SpriteRegionUtil.opaque_region(tex)
	if region.size.x < 1 or region.size.y < 1:
		return _door_zone_rect(feet_world)
	var display_h := float(region.size.y)
	var scale_factor := display_h / float(region.size.y)
	var feet_row := SpriteRegionUtil.opaque_bottom_row(tex, region)
	var feet_local_y := float(feet_row - region.position.y + 1) * scale_factor
	var door := _find_door_anchor(tex, region)
	var local := _texture_point_to_local(
		Vector2(float(door.x) + 0.5, float(door.y) + 1.0),
		region,
		scale_factor,
		feet_local_y,
	)
	return _door_zone_rect(feet_world + local)


static func _texture_point_to_local(
	tex_pt: Vector2,
	region: Rect2i,
	scale_factor: float,
	feet_local_y: float,
) -> Vector2:
	## Matches SpriteRegionUtil.setup_feet_anchored_sprite placement.
	var atlas := (tex_pt - Vector2(region.position)) * scale_factor
	return Vector2(
		atlas.x - float(region.size.x) * scale_factor * 0.5,
		atlas.y - feet_local_y,
	)


static func _find_door_anchor(tex: Texture2D, region: Rect2i) -> Vector2i:
	## Find the door by darkest vertical run in the bottom band near house center
	## (no color-name matching). Returns (column_x, bottommost_opaque_y in that column).
	var fallback_x := region.position.x + int(region.size.x / 2.0)
	var fallback_y := SpriteRegionUtil.opaque_bottom_row(tex, region, ALPHA)
	var image := tex.get_image()
	if image == null or image.is_empty():
		return Vector2i(fallback_x, fallback_y)
	if image.is_compressed():
		image.decompress()

	var x0 := region.position.x
	var x1 := region.position.x + region.size.x - 1
	var y_bottom := region.position.y + region.size.y - 1
	var band_h := maxi(16, int(float(region.size.y) * 0.28))
	var y0 := maxi(region.position.y, y_bottom - band_h + 1)
	var center_x := float(x0 + x1) * 0.5
	var half_w := maxf(1.0, float(x1 - x0) * 0.5)

	var best_x := fallback_x
	var best_score := -1.0
	var scores: Dictionary = {} ## x -> score
	for x in range(x0, x1 + 1):
		var center_bias := 1.0 - absf(float(x) - center_x) / half_w
		if center_bias < 0.45:
			continue
		var dark_run := 0
		var best_run := 0
		var lum_sum := 0.0
		var opaque_n := 0
		for y in range(y0, y_bottom + 1):
			var c := image.get_pixel(x, y)
			if c.a <= ALPHA:
				dark_run = 0
				continue
			opaque_n += 1
			var lum := (c.r + c.g + c.b) * (255.0 / 3.0)
			lum_sum += lum
			## Door planks / shadow are darker than grass, stem highlights, or cap.
			if lum < 115.0:
				dark_run += 1
				best_run = maxi(best_run, dark_run)
			else:
				dark_run = 0
		if opaque_n < 4:
			continue
		var avg_lum := lum_sum / float(opaque_n)
		var score := (float(best_run) * 4.0 + (130.0 - avg_lum) * 0.25) * (0.25 + 0.75 * center_bias)
		scores[x] = score
		if score > best_score:
			best_score = score
			best_x = x

	## Expand to a contiguous high-scoring band and use its center column.
	if best_score > 0.0:
		var thresh := best_score * 0.72
		var left := best_x
		var right := best_x
		while left - 1 >= x0 and float(scores.get(left - 1, -1.0)) >= thresh:
			left -= 1
		while right + 1 <= x1 and float(scores.get(right + 1, -1.0)) >= thresh:
			right += 1
		best_x = int(floor(float(left + right) * 0.5))

	var bottom_y := _bottommost_opaque_in_column(image, best_x, region)
	if bottom_y < 0:
		bottom_y = fallback_y
	return Vector2i(best_x, bottom_y)


static func _bottommost_opaque_in_column(image: Image, x: int, region: Rect2i) -> int:
	if image == null or x < 0 or x >= image.get_width():
		return -1
	var y1 := mini(region.position.y + region.size.y - 1, image.get_height() - 1)
	var y0 := maxi(region.position.y, 0)
	for y in range(y1, y0 - 1, -1):
		if image.get_pixel(x, y).a > ALPHA:
			return y
	return -1


static func _door_plank_bottom_y(tex: Texture2D, region: Rect2i, column_x: int) -> int:
	## Lowest dark (door-plank) pixel in the column's bottom band — above grass fringe.
	var fallback := SpriteRegionUtil.opaque_bottom_row(tex, region, ALPHA)
	var image := tex.get_image()
	if image == null or image.is_empty():
		return fallback
	if image.is_compressed():
		image.decompress()
	var y_bottom := region.position.y + region.size.y - 1
	var band_h := maxi(16, int(float(region.size.y) * 0.28))
	var y0 := maxi(region.position.y, y_bottom - band_h + 1)
	var found := -1
	for y in range(y0, y_bottom + 1):
		var c := image.get_pixel(column_x, y)
		if c.a <= ALPHA:
			continue
		var lum := (c.r + c.g + c.b) * (255.0 / 3.0)
		if lum < 115.0:
			found = y
	return found if found >= 0 else fallback


static func texture_for_source_id(source_id: int) -> Texture2D:
	if not SOURCE_TEXTURES.has(source_id):
		return null
	return load(String(SOURCE_TEXTURES[source_id])) as Texture2D


## Replace a TileMapLayer of hobbit-house tiles with one sorted sprite + house collider.
## Returns the spawned house, or null if the layer had no house tiles.
static func upgrade_tile_layer(forest: Node2D, layer: TileMapLayer) -> Node2D:
	if forest == null or layer == null:
		return null
	var used := layer.get_used_cells()
	if used.is_empty():
		return null
	var source_id := -1
	var min_x := 999999
	var max_x := -999999
	var max_y := -999999
	for cell in used:
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		max_y = maxi(max_y, cell.y)
		if source_id < 0:
			source_id = layer.get_cell_source_id(cell)
	var tex := texture_for_source_id(source_id)
	if tex == null and layer.tile_set != null and layer.tile_set.has_source(source_id):
		var atlas := layer.tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas != null:
			tex = atlas.texture
	if tex == null:
		return null
	## Feet sit on the bottom row of painted tiles, centered horizontally.
	var feet_tile := Vector2i(int(floor(float(min_x + max_x) * 0.5)), max_y)
	var tile_px := 16.0
	if layer.tile_set != null:
		var ts := layer.tile_set.tile_size
		tile_px = float(ts.x)
	var feet_world := Vector2(
		(float(feet_tile.x) + 0.5) * tile_px,
		(float(feet_tile.y) + 0.85) * tile_px,
	)
	for cell in used:
		layer.erase_cell(cell)
	return spawn(forest, tex, feet_world, "House_home")
