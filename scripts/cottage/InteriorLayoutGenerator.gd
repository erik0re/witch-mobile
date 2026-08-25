class_name InteriorLayoutGenerator
extends RefCounted
## Procedural cottage interiors from interior_tiles_a (src 9) + interior_tiles_b (src 10).
## Matches HomeInterior scale: 16×12 walkable, walls stacked above (negative Y).

const SRC_A := 9
const SRC_B := 10
const TILE := TileMath.TILE_PX
const BED_SCRIPT := preload("res://scenes/cottage/HomeInteriorBed.gd")

## 2×2 wood floor segments on sheet A (atlas cells).
const FLOOR_TEXTURED: Array[Array] = [
	[Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)],
	[Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5)],
	[Vector2i(6, 2), Vector2i(7, 2), Vector2i(6, 3), Vector2i(7, 3)],
	[Vector2i(8, 4), Vector2i(9, 4), Vector2i(8, 5), Vector2i(9, 5)],
]
const FLOOR_PLAIN: Array[Vector2i] = [
	Vector2i(10, 2), Vector2i(11, 2), Vector2i(10, 3), Vector2i(11, 3),
]

## Border / moon trim on sheet A.
const BORDER_VERTICAL := Vector2i(1, 16)
const BORDER_CORNER := Vector2i(1, 18)
## Waning moons continue right of full moon on the sheet.
const MOON_FULL: Array[Vector2i] = [Vector2i(2, 18), Vector2i(3, 18)]
const MOON_WANING_34: Array[Vector2i] = [Vector2i(4, 18), Vector2i(5, 18)]
const MOON_WANING_HALF: Array[Vector2i] = [Vector2i(6, 18), Vector2i(7, 18)]
const MOON_WANING_14: Array[Vector2i] = [Vector2i(8, 18), Vector2i(9, 18)]
const MOON_NEW: Array[Vector2i] = [Vector2i(10, 18), Vector2i(11, 18)]
## Waxing moons on row 15 (3/4 at 4–5; half/1/4 continue right to match painted home).
const MOON_WAXING_34: Array[Vector2i] = [Vector2i(4, 15), Vector2i(5, 15)]
const MOON_WAXING_HALF: Array[Vector2i] = [Vector2i(6, 15), Vector2i(7, 15)]
const MOON_WAXING_14: Array[Vector2i] = [Vector2i(8, 15), Vector2i(9, 15)]

## Poles sheet A — 2×8.
const POLE_TOP := Vector2i(13, 1)
const POLE_H := 8

## Flat walls sheet B — 2×6.
const WALL_TOP := Vector2i(12, 10)
const WALL_H := 6

## Bottom paneling sheet B — pairs of 2×2 along wall foot.
const PANEL_ROW0 := 12
const PANEL_ROW1 := 13
const PANEL_XS: Array[int] = [2, 4, 6, 8]

## Diagonal walls sheet B — 2×7.
const DIAG_BL_TR := Vector2i(10, 1)
const DIAG_BR_TL := Vector2i(14, 1)
const DIAG_H := 7

enum WindowKind { WREATH, STONE, WOOD }


static func generate(
	floor_layer: TileMapLayer,
	walls_layer: TileMapLayer,
	foreground_layer: TileMapLayer,
	map_size: Vector2i,
	seed_value: int = 0,
	opts: Dictionary = {},
	detail_layer: TileMapLayer = null,
	furniture_layer: TileMapLayer = null,
) -> void:
	if floor_layer == null or walls_layer == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else hash(str(opts))
	## Paneling above flat wall; windows / poles / bed on furniture.
	var decor := detail_layer if detail_layer != null else walls_layer
	var furniture := furniture_layer if furniture_layer != null else decor

	_clear_layer(floor_layer)
	_clear_layer(walls_layer)
	if decor != walls_layer:
		_clear_layer(decor)
	if furniture != decor and furniture != walls_layer:
		_clear_layer(furniture)
	if foreground_layer != null:
		_clear_layer(foreground_layer)
	var host := floor_layer.get_parent() as Node2D
	if host != null:
		var old_borders := host.get_node_or_null("GeneratedBorderSprites")
		if old_borders != null:
			old_borders.free()
		var old_bed := host.get_node_or_null("HomeBed")
		if old_bed != null and bool(opts.get("spawn_bed", false)):
			old_bed.free()

	## Walkable wood fills the map; walls stack above (negative Y), like HomeInterior.
	var floor_x0 := 0
	var floor_y0 := int(opts.get("floor_y0", 0))
	var floor_w := map_size.x
	var floor_h := int(opts.get("floor_h", map_size.y))
	floor_h = maxi(4, floor_h - (floor_h % 2))
	floor_w = maxi(4, floor_w - (floor_w % 2))

	_paint_floor(floor_layer, rng, floor_x0, floor_y0, floor_w, floor_h)

	var wall_bottom := floor_y0
	var wall_top := wall_bottom - WALL_H
	var use_paneling := bool(opts.get("paneling", rng.randf() < 0.55))
	var use_nooks := bool(opts.get("nooks", rng.randf() < 0.35))
	_paint_back_walls(walls_layer, floor_x0, wall_top, floor_w, use_nooks)
	## Paneling end-to-end on wall detail (poles no longer punch holes in it).
	if use_paneling:
		_paint_wall_paneling(decor, floor_x0, wall_top, floor_w, rng)
	## Poles on furniture layer, raised one tile.
	_paint_poles(furniture, floor_x0, floor_x0 + floor_w - 2, wall_top - 1, wall_bottom)

	## Top moon trim + corners sit one row above the flat wall top.
	var trim_y := wall_top
	var top_border_y := trim_y - 1
	var border_bottom_y := floor_y0 + floor_h
	var border_layer := foreground_layer if foreground_layer != null else floor_layer
	## Verticals fill under the raised top corners down to above the bottom corners.
	_paint_side_borders(
		border_layer,
		floor_x0,
		trim_y,
		floor_w,
		border_bottom_y - trim_y,
	)
	_paint_bottom_border(border_layer, floor_x0, border_bottom_y, floor_w)
	_paint_top_trim(border_layer, floor_x0, top_border_y, floor_w, rng)
	## Right vertical border is flipped (closes corner seams).
	_place_flipped_vertical_border(
		floor_layer.get_parent() as Node2D,
		floor_x0 + floor_w,
		trim_y,
		border_bottom_y - 1,
	)
	_paint_windows(furniture, floor_x0, wall_top, floor_w, rng, opts)

	_place_flipped_corners(
		floor_layer.get_parent() as Node2D,
		floor_x0,
		floor_x0 + floor_w - 1,
		border_bottom_y,
		top_border_y,
	)

	if bool(opts.get("spawn_bed", false)):
		var bed_tile: Vector2i = opts.get("bed_tile", Vector2i(12, 4)) as Vector2i
		_spawn_bed(floor_layer.get_parent() as Node2D, furniture, bed_tile)


static func _clear_layer(layer: TileMapLayer) -> void:
	layer.clear()


static func _paint_floor(
	layer: TileMapLayer,
	rng: RandomNumberGenerator,
	x0: int,
	y0: int,
	w: int,
	h: int,
) -> void:
	var chunks_x := int(w / 2.0)
	var chunks_y := int(h / 2.0)
	## Checkerboard: half the chunks are plain wood; textured half is randomized.
	for cy in chunks_y:
		for cx in chunks_x:
			var plain := ((cx + cy) % 2) == 0
			var cells: Array
			if plain:
				cells = FLOOR_PLAIN
			else:
				cells = FLOOR_TEXTURED[rng.randi_range(0, FLOOR_TEXTURED.size() - 1)]
			var ox := x0 + cx * 2
			var oy := y0 + cy * 2
			_set_tile(layer, Vector2i(ox, oy), SRC_A, cells[0])
			_set_tile(layer, Vector2i(ox + 1, oy), SRC_A, cells[1])
			_set_tile(layer, Vector2i(ox, oy + 1), SRC_A, cells[2])
			_set_tile(layer, Vector2i(ox + 1, oy + 1), SRC_A, cells[3])


static func _paint_side_borders(
	layer: TileMapLayer,
	x0: int,
	y0: int,
	_w: int,
	h: int,
) -> void:
	## Left vertical only as tiles; right column is flipped sprites (see _place_flipped_vertical_border).
	if h <= 0:
		return
	for y in range(y0, y0 + h):
		_set_tile(layer, Vector2i(x0 - 1, y), SRC_A, BORDER_VERTICAL)


static func _paint_bottom_border(
	layer: TileMapLayer,
	x0: int,
	y: int,
	w: int,
) -> void:
	## Left corner (unflipped). Right corner placed as flipped sprite.
	_set_tile(layer, Vector2i(x0 - 1, y), SRC_A, BORDER_CORNER)
	## Row-18 moons only — art sits in the TOP half of the cell, flush under the floor.
	## Row-15 waxing moons have art in the BOTTOM half and leave a 1-tile gap under the floor.
	var moons: Array = [
		MOON_FULL, MOON_WANING_34, MOON_WANING_HALF, MOON_WANING_14, MOON_NEW,
	]
	var x := x0
	var end_x := x0 + w
	var mi := 0
	while x < end_x:
		var pair: Array = moons[mi % moons.size()]
		mi += 1
		if x + 1 < end_x:
			_set_tile(layer, Vector2i(x, y), SRC_A, pair[0])
			_set_tile(layer, Vector2i(x + 1, y), SRC_A, pair[1])
			x += 2
		else:
			_set_tile(layer, Vector2i(x, y), SRC_A, pair[0])
			x += 1


static func _paint_back_walls(
	layer: TileMapLayer,
	x0: int,
	wall_top: int,
	w: int,
	use_nooks: bool,
) -> void:
	var x := x0
	var end_x := x0 + w
	while x + 1 < end_x:
		for row in WALL_H:
			_set_tile(layer, Vector2i(x, wall_top + row), SRC_B, Vector2i(WALL_TOP.x, WALL_TOP.y + row))
			_set_tile(layer, Vector2i(x + 1, wall_top + row), SRC_B, Vector2i(WALL_TOP.x + 1, WALL_TOP.y + row))
		x += 2

	if use_nooks and w >= 10:
		## Diagonal | ≥1 flat column | diagonal near center-back.
		var mid := x0 + int(w / 2.0) - 3
		mid = clampi(mid, x0 + 2, x0 + w - 8)
		_paint_diag(layer, mid, wall_top, DIAG_BL_TR)
		_paint_diag(layer, mid + 4, wall_top, DIAG_BR_TL)


static func _paint_wall_paneling(
	layer: TileMapLayer,
	x0: int,
	wall_top: int,
	w: int,
	rng: RandomNumberGenerator,
) -> void:
	## Full wall width, end to end (2-wide stamps).
	var x := x0
	var end_x := x0 + w
	var foot := wall_top + WALL_H - 2
	while x + 1 < end_x:
		var panel_x: int = PANEL_XS[rng.randi_range(0, PANEL_XS.size() - 1)]
		_set_tile(layer, Vector2i(x, foot), SRC_B, Vector2i(panel_x, PANEL_ROW0))
		_set_tile(layer, Vector2i(x + 1, foot), SRC_B, Vector2i(panel_x + 1, PANEL_ROW0))
		_set_tile(layer, Vector2i(x, foot + 1), SRC_B, Vector2i(panel_x, PANEL_ROW1))
		_set_tile(layer, Vector2i(x + 1, foot + 1), SRC_B, Vector2i(panel_x + 1, PANEL_ROW1))
		x += 2


static func _paint_diag(layer: TileMapLayer, x: int, wall_top: int, origin: Vector2i) -> void:
	var y0 := wall_top + WALL_H - DIAG_H
	for row in DIAG_H:
		_set_tile(layer, Vector2i(x, y0 + row), SRC_B, Vector2i(origin.x, origin.y + row))
		_set_tile(layer, Vector2i(x + 1, y0 + row), SRC_B, Vector2i(origin.x + 1, origin.y + row))


static func _paint_poles(
	layer: TileMapLayer,
	left_x: int,
	right_x: int,
	pole_top: int,
	wall_bottom: int,
) -> void:
	## Poles sit just inside the side walls and overlap onto the floor a bit.
	var overlap := 2
	for row in POLE_H:
		var y := pole_top + row
		if y > wall_bottom + overlap - 1:
			break
		_set_tile(layer, Vector2i(left_x, y), SRC_A, Vector2i(POLE_TOP.x, POLE_TOP.y + row))
		_set_tile(layer, Vector2i(left_x + 1, y), SRC_A, Vector2i(POLE_TOP.x + 1, POLE_TOP.y + row))
		_set_tile(layer, Vector2i(right_x, y), SRC_A, Vector2i(POLE_TOP.x, POLE_TOP.y + row))
		_set_tile(layer, Vector2i(right_x + 1, y), SRC_A, Vector2i(POLE_TOP.x + 1, POLE_TOP.y + row))


static func _paint_top_trim(layer: TileMapLayer, x0: int, y: int, w: int, rng: RandomNumberGenerator) -> void:
	## Row-15 waxing moons — art sits in the BOTTOM half, flush on top of the wall.
	var moons: Array = [
		MOON_WAXING_14, MOON_WAXING_HALF, MOON_WAXING_34,
	]
	var x := x0
	var end_x := x0 + w
	var mi := rng.randi_range(0, moons.size() - 1)
	while x < end_x:
		var pair: Array = moons[mi % moons.size()]
		mi += 1
		if x + 1 < end_x:
			_set_tile(layer, Vector2i(x, y), SRC_A, pair[0])
			_set_tile(layer, Vector2i(x + 1, y), SRC_A, pair[1])
			x += 2
		else:
			_set_tile(layer, Vector2i(x, y), SRC_A, pair[0])
			x += 1


static func _paint_windows(
	layer: TileMapLayer,
	x0: int,
	wall_top: int,
	w: int,
	rng: RandomNumberGenerator,
	opts: Dictionary,
) -> void:
	var kind := int(opts.get("window_kind", rng.randi_range(0, 2)))
	var count := int(opts.get("window_count", 1 if w < 12 else rng.randi_range(1, 2)))
	var slots: Array[int] = []
	if count <= 1:
		slots.append(x0 + int(w / 2.0) - 2)
	else:
		slots.append(x0 + 3)
		slots.append(x0 + w - 7)
	for sx in slots:
		match kind:
			WindowKind.STONE:
				_stamp_stone_window(layer, sx, wall_top + 1)
			WindowKind.WOOD:
				_stamp_wood_window(layer, sx, wall_top + 1)
			_:
				_stamp_wreath_window(layer, sx, wall_top + 1)


static func _stamp_wreath_window(layer: TileMapLayer, x: int, y: int) -> void:
	_set_tile(layer, Vector2i(x, y + 1), SRC_A, Vector2i(2, 7))
	_set_tile(layer, Vector2i(x, y + 2), SRC_A, Vector2i(2, 8))
	for row in range(4):
		_set_tile(layer, Vector2i(x + 1, y + row), SRC_A, Vector2i(3, 6 + row))
		_set_tile(layer, Vector2i(x + 2, y + row), SRC_A, Vector2i(4, 6 + row))
	_set_tile(layer, Vector2i(x + 3, y + 1), SRC_A, Vector2i(5, 7))
	_set_tile(layer, Vector2i(x + 3, y + 2), SRC_A, Vector2i(5, 8))


static func _stamp_stone_window(layer: TileMapLayer, x: int, y: int) -> void:
	_set_tile(layer, Vector2i(x, y + 1), SRC_A, Vector2i(6, 7))
	_set_tile(layer, Vector2i(x, y + 2), SRC_A, Vector2i(6, 8))
	for row in range(4):
		_set_tile(layer, Vector2i(x + 1, y + row), SRC_A, Vector2i(7, 6 + row))
		_set_tile(layer, Vector2i(x + 2, y + row), SRC_A, Vector2i(8, 6 + row))
	_set_tile(layer, Vector2i(x + 3, y + 1), SRC_A, Vector2i(9, 7))
	_set_tile(layer, Vector2i(x + 3, y + 2), SRC_A, Vector2i(9, 8))


static func _stamp_wood_window(layer: TileMapLayer, x: int, y: int) -> void:
	## Sheet rows 11–13 only. (5,14) is empty and (5,15) is waxing-moon border trim —
	## stamping those punched a 1-tile gap and dropped a border piece into the paneling.
	for row in range(3):
		_set_tile(layer, Vector2i(x, y + row), SRC_A, Vector2i(2, 11 + row))
		_set_tile(layer, Vector2i(x + 1, y + row), SRC_A, Vector2i(3, 11 + row))
		_set_tile(layer, Vector2i(x + 2, y + row), SRC_A, Vector2i(4, 11 + row))
		_set_tile(layer, Vector2i(x + 3, y + row), SRC_A, Vector2i(5, 11 + row))


static func _set_tile(layer: TileMapLayer, cell: Vector2i, source: int, atlas: Vector2i) -> void:
	if layer == null:
		return
	layer.set_cell(cell, source, atlas, 0)


static func _spawn_bed(host: Node2D, furniture_layer: TileMapLayer, bed_tile: Vector2i) -> void:
	if host == null:
		return
	var old := host.get_node_or_null("HomeBed")
	if old != null:
		old.free()
	var bed: HomeInteriorBed = BED_SCRIPT.new() as HomeInteriorBed
	bed.name = "HomeBed"
	bed.position = Vector2(
		float(bed_tile.x * TILE) + float(TILE) * 0.5,
		float(bed_tile.y * TILE) + float(TILE) * 0.5,
	)
	## Match furniture band so bed y-sorts with poles / room props.
	bed.z_index = furniture_layer.z_index if furniture_layer != null else 5
	host.add_child(bed)


static func _border_sprite_root(host: Node2D) -> Node2D:
	var old := host.get_node_or_null("GeneratedBorderSprites")
	if old != null:
		return old as Node2D
	var root := Node2D.new()
	root.name = "GeneratedBorderSprites"
	root.z_index = 7
	host.add_child(root)
	return root


static func _place_flipped_vertical_border(
	host: Node2D,
	x: int,
	y0: int,
	y1: int,
) -> void:
	if host == null:
		return
	var root := _border_sprite_root(host)
	## Clear prior vertical strip sprites (keep name prefix).
	for child in root.get_children():
		if str(child.name).begins_with("VBorder_"):
			child.free()
	var tex := load("res://assets/home/craftpix/sprites/interior_tiles_a.png") as Texture2D
	if tex == null:
		return
	if y1 < y0:
		return
	for y in range(y0, y1 + 1):
		var spr := _make_border_sprite(tex, BORDER_VERTICAL, true, false)
		spr.name = "VBorder_%d" % y
		## 1px toward the room closes the seam after mirroring the left-side vertical piece.
		spr.position = Vector2(float(x * TILE - 1), float(y * TILE))
		root.add_child(spr)


static func _place_flipped_corners(
	host: Node2D,
	left_x: int,
	right_x: int,
	bottom_y: int,
	top_y: int,
) -> void:
	if host == null:
		return
	var root := _border_sprite_root(host)
	for child in root.get_children():
		if str(child.name).begins_with("Corner_"):
			child.free()
	var tex := load("res://assets/home/craftpix/sprites/interior_tiles_a.png") as Texture2D
	if tex == null:
		return
	## Bottom-left is a tile; other corners flip that piece.
	## Mirrored corner art is inset 1px toward the seams.
	_add_flipped_corner_sprite(root, tex, "Corner_BR", Vector2i(right_x + 1, bottom_y), true, false)
	_add_flipped_corner_sprite(root, tex, "Corner_TL", Vector2i(left_x - 1, top_y), false, true)
	_add_flipped_corner_sprite(root, tex, "Corner_TR", Vector2i(right_x + 1, top_y), true, true)


static func _add_flipped_corner_sprite(
	root: Node2D,
	sheet: Texture2D,
	spr_name: String,
	cell: Vector2i,
	flip_h: bool,
	flip_v: bool,
) -> void:
	var spr := _make_border_sprite(sheet, BORDER_CORNER, flip_h, flip_v)
	spr.name = spr_name
	var px := float(cell.x * TILE)
	var py := float(cell.y * TILE)
	if flip_h:
		px -= 1.0
	if flip_v:
		py += 1.0
	spr.position = Vector2(px, py)
	root.add_child(spr)


static func _make_border_sprite(
	sheet: Texture2D,
	atlas_cell: Vector2i,
	flip_h: bool,
	flip_v: bool,
) -> Sprite2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(Vector2(atlas_cell.x * TILE, atlas_cell.y * TILE), Vector2(TILE, TILE))
	var spr := Sprite2D.new()
	spr.texture = atlas
	spr.centered = false
	spr.flip_h = flip_h
	spr.flip_v = flip_v
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return spr
