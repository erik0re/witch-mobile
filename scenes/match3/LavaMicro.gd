class_name LavaMicro
extends RefCounted

const STRIDE := 3
const COUNT := 9


static func sub_index(sub_x: int, sub_y: int) -> int:
	return sub_y * STRIDE + sub_x


static func sub_coords(sub_index_value: int) -> Vector2i:
	return Vector2i(sub_index_value % STRIDE, int(sub_index_value / float(STRIDE)))


static func macro_cell(micro: Vector2i) -> Vector2i:
	return Vector2i(int(micro.x / float(STRIDE)), int(micro.y / float(STRIDE)))


static func micro_cell(macro: Vector2i, sub_x: int, sub_y: int) -> Vector2i:
	return Vector2i(macro.x * STRIDE + sub_x, macro.y * STRIDE + sub_y)


static func new_slots() -> Array:
	var slots: Array = []
	slots.resize(COUNT)
	slots.fill(false)
	return slots


static func filled_count(slots: Array) -> int:
	var total := 0
	for filled in slots:
		if filled:
			total += 1
	return total


static func lowest_empty_sub_y(slots: Array, sub_x: int) -> int:
	for sub_y in range(STRIDE - 1, -1, -1):
		if not bool(slots[sub_index(sub_x, sub_y)]):
			return sub_y
	return -1


static func square_rect(cell_size: int, inset_ratio: float, macro_x: int, macro_y: int, sub_x: int, sub_y: int) -> Rect2:
	var inset := float(cell_size) * inset_ratio
	var inner := float(cell_size) - inset * 2.0
	var micro_size := inner / float(STRIDE)
	var origin := Vector2(
		float(macro_x * cell_size) + inset + float(sub_x) * micro_size,
		float(macro_y * cell_size) + inset + float(sub_y) * micro_size
	)
	return Rect2(origin, Vector2(micro_size, micro_size))
