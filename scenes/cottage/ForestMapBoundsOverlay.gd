@tool
extends Node2D
## Yellow map-bounds guide for Forest Two. Lives in the scene so the 2D editor
## can show/select it (same pattern as ReturnZoneGuide).

@export var size_tiles: Vector2i = Vector2i(400, 800):
	set(value):
		size_tiles = Vector2i(maxi(1, value.x), maxi(1, value.y))
		queue_redraw()

@export var outline_color: Color = Color(1.0, 0.92, 0.35, 0.9):
	set(value):
		outline_color = value
		queue_redraw()

@export var fill_color: Color = Color(1.0, 0.92, 0.35, 0.07):
	set(value):
		fill_color = value
		queue_redraw()

@export var tile_size: int = 16:
	set(value):
		tile_size = maxi(1, value)
		queue_redraw()

@export var show_guide: bool = true:
	set(value):
		show_guide = value
		visible = value
		queue_redraw()


func _ready() -> void:
	z_as_relative = false
	z_index = 200
	visible = show_guide
	queue_redraw()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and show_guide:
		queue_redraw()


func configure(size_px: Vector2, fill: Color, outline: Color) -> void:
	## Kept for ForestTwo sync; size is stored in tiles for inspector editing.
	var ts := float(maxi(tile_size, 1))
	size_tiles = Vector2i(
		maxi(1, int(round(size_px.x / ts))),
		maxi(1, int(round(size_px.y / ts)))
	)
	fill_color = fill
	outline_color = outline
	queue_redraw()


func _draw() -> void:
	if not show_guide:
		return
	if size_tiles.x <= 0 or size_tiles.y <= 0:
		return
	var rect := Rect2(
		Vector2.ZERO,
		Vector2(float(size_tiles.x * tile_size), float(size_tiles.y * tile_size))
	)
	draw_rect(rect, fill_color, true)
	draw_rect(rect, outline_color, false, 2.0)
