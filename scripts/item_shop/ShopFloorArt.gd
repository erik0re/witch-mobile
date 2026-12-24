class_name ShopFloorArt
extends Control
## Item shop floor: the five wood floorboard variants from the top left of
## interior_tiles_a.png, drawn at 4x so the pixels stay square.

const ATLAS := preload("res://assets/home/craftpix/sprites/interior_tiles_a.png")
const TILE := 32
const SCALE := 4
## 32×32 floorboard blocks. Each one is four 16×16 atlas tiles.
const VARIANTS: Array[Rect2] = [
	Rect2(32, 32, TILE, TILE),
	Rect2(96, 32, TILE, TILE),
	Rect2(160, 32, TILE, TILE),
	Rect2(64, 64, TILE, TILE),
	Rect2(128, 64, TILE, TILE),
]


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


## Stable pick so the floor does not reshuffle when the shop redraws.
func _variant_at(col: int, row: int) -> int:
	var n := (col * 73856093) ^ (row * 19349663)
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n) % VARIANTS.size()
