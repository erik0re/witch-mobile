class_name WorkshopFloorArt
extends ShopFloorArt
## Workshop floorboards, with the back wall in the band above the walkable floor.
## The wall is the off-white tall rectangle from interior_tiles_b.png, with the
## blue paneling drawn on top of it.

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


func _draw() -> void:
	super._draw()
	var bottom := clampf(wall_bottom, 0.0, size.y)
	if bottom <= 0.0 or size.x <= 0.0:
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
