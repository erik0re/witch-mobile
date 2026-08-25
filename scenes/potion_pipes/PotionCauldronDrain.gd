class_name PotionCauldronDrain
extends Control
## Locked drain from each requested column into the cauldron mouth.

var _board: PotionPipesBoard
var _mouth := Vector2.ZERO
var _fill_cols: Dictionary = {} ## int col -> int color mask


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind_board(board: PotionPipesBoard) -> void:
	_board = board
	queue_redraw()


func set_cauldron_mouth(global_pos: Vector2) -> void:
	_mouth = get_global_transform().affine_inverse() * global_pos
	queue_redraw()


func set_fill(col: int, color_mask: int) -> void:
	_fill_cols[col] = color_mask
	queue_redraw()


func clear_fill() -> void:
	_fill_cols.clear()
	queue_redraw()


func _draw() -> void:
	if _board == null:
		return
	var tile := _board.cell_side()
	if tile < 8.0:
		return
	for cell in _board.sink_cells():
		if cell == null or cell.bottle_color == PotionPipeCell.C_NONE:
			continue
		var ink := Color(1, 1, 1)
		if _fill_cols.has(cell.grid_pos.x):
			ink = PotionPipeCell.color_for_mask(int(_fill_cols[cell.grid_pos.x]))
		elif cell.color_mask != PotionPipeCell.C_NONE:
			ink = PotionPipeCell.color_for_mask(cell.color_mask)
		elif cell.bottle_color != PotionPipeCell.C_NONE:
			ink = PotionPipeCell.color_for_mask(cell.bottle_color)
			ink.a = 0.7
		_draw_column_drain(cell, tile, ink)


func _draw_column_drain(cell: PotionPipeCell, tile: float, ink: Color) -> void:
	var start: Vector2 = get_global_transform().affine_inverse() * (
		cell.global_position + Vector2(cell.size.x * 0.5, cell.size.y)
	)
	var mouth := _mouth
	if mouth == Vector2.ZERO:
		mouth = Vector2(size.x * 0.5, size.y * 0.92)
	var drop := start + Vector2(0.0, maxf(tile * 0.85, 12.0))
	if absf(start.x - mouth.x) <= tile * 0.35:
		_draw_span(start, Vector2(start.x, mouth.y), true, tile, ink)
		return
	var toward_right := mouth.x > start.x
	_draw_span(start, drop, true, tile, ink)
	## Down + toward center.
	PotionPipeCell.draw_fitting(
		self,
		drop,
		tile,
		PotionPipeCell.Kind.ELBOW,
		1 if toward_right else 2,
		ink
	)
	var corner := Vector2(mouth.x, drop.y)
	_draw_span(
		drop + Vector2(tile * 0.5 * (1.0 if toward_right else -1.0), 0.0),
		corner + Vector2(tile * -0.5 * (1.0 if toward_right else -1.0), 0.0),
		false,
		tile,
		ink
	)
	## Center + down into the pot.
	PotionPipeCell.draw_fitting(
		self,
		corner,
		tile,
		PotionPipeCell.Kind.ELBOW,
		2 if toward_right else 1,
		ink
	)
	_draw_span(corner, Vector2(mouth.x, mouth.y), true, tile, ink)


func _draw_span(from: Vector2, to: Vector2, vertical: bool, tile: float, ink: Color) -> void:
	var length := from.distance_to(to)
	if length < 4.0:
		return
	var count := maxi(1, int(round(length / tile)))
	for i in range(count):
		var t := (float(i) + 0.5) / float(count)
		PotionPipeCell.draw_fitting(
			self,
			from.lerp(to, t),
			tile,
			PotionPipeCell.Kind.STRAIGHT,
			1 if vertical else 0,
			ink
		)
