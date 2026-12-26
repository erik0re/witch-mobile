class_name ShopFloorArt
extends Control
## Indoor floorboards from the top left of interior_tiles_a.png, drawn at 2x.
## Above the walkable floor, the off-white wall from interior_tiles_b.png
## replaces the floorboards, with the blue paneling drawn on top.

const ATLAS := preload("res://assets/home/craftpix/sprites/interior_tiles_a.png")
const TILE := 32
const SCALE := 2
## 32×32 floorboard blocks. Each one is four 16×16 atlas tiles.
const VARIANTS: Array[Rect2] = [
	Rect2(32, 32, TILE, TILE),
	Rect2(96, 32, TILE, TILE),
	Rect2(160, 32, TILE, TILE),
	Rect2(64, 64, TILE, TILE),
	Rect2(128, 64, TILE, TILE),
]
const WALL := preload("res://assets/home/craftpix/sprites/interior_tiles_b.png")
## Off-white tall rectangle.
const WALL_FILL := Rect2(192, 160, 32, 96)
## Blue back paneling. The opaque strip starts 4px into the tile row.
const PANEL := Rect2(32, 196, 128, 28)

## Bottom of the wall, in screen pixels. The walkable floor starts here.
var wall_bottom := 120.0


func set_wall_bottom(y: float) -> void:
	wall_bottom = y
	queue_redraw()


func _init() -> void:
	name = "FloorArt"
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var tile := float(TILE * SCALE)
	if tile <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return
	var cols := int(ceil(size.x / tile))
	var rows := int(ceil(size.y / tile))
	for row in rows:
		for col in cols:
			var src := VARIANTS[_variant_at(col, row)]
			draw_texture_rect_region(ATLAS, Rect2(col * tile, row * tile, tile, tile), src)
	var bottom := clampf(wall_bottom, 0.0, size.y)
	if bottom <= 0.0:
		return
	_draw_wall(bottom)
	_draw_panel(bottom)


func _draw_wall(bottom: float) -> void:
	var tile_w := WALL_FILL.size.x * float(SCALE)
	var tile_h := WALL_FILL.size.y * float(SCALE)
	var cols := int(ceil(size.x / tile_w))
	var rows := int(ceil(bottom / tile_h))
	for row in rows:
		for col in cols:
			var dest := Rect2(col * tile_w, row * tile_h, tile_w, tile_h)
			var clipped := dest.intersection(Rect2(0.0, 0.0, size.x, bottom))
			if clipped.size.x <= 0.0 or clipped.size.y <= 0.0:
				continue
			var src := WALL_FILL
			src.position.x += (clipped.position.x - dest.position.x) / float(SCALE)
			src.position.y += (clipped.position.y - dest.position.y) / float(SCALE)
			src.size.x = clipped.size.x / float(SCALE)
			src.size.y = clipped.size.y / float(SCALE)
			draw_texture_rect_region(WALL, clipped, src)


func _draw_panel(bottom: float) -> void:
	var tile_w := PANEL.size.x * float(SCALE)
	var tile_h := PANEL.size.y * float(SCALE)
	var top := bottom - tile_h
	var cols := int(ceil(size.x / tile_w))
	for col in cols:
		var dest := Rect2(col * tile_w, top, tile_w, tile_h)
		var clipped := dest.intersection(Rect2(0.0, 0.0, size.x, bottom))
		if clipped.size.x <= 0.0 or clipped.size.y <= 0.0:
			continue
		var src := PANEL
		src.position.x += (clipped.position.x - dest.position.x) / float(SCALE)
		src.position.y += (clipped.position.y - dest.position.y) / float(SCALE)
		src.size.x = clipped.size.x / float(SCALE)
		src.size.y = clipped.size.y / float(SCALE)
		draw_texture_rect_region(WALL, clipped, src)


## Stable pick so the floor does not reshuffle when the shop redraws.
func _variant_at(col: int, row: int) -> int:
	var n := (col * 73856093) ^ (row * 19349663)
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n) % VARIANTS.size()
