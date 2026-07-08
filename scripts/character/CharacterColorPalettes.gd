class_name CharacterColorPalettes
extends RefCounted

const PALETTE_COLUMNS := 10
const PALETTE_ROWS := 10
const COLOR_COUNT := PALETTE_COLUMNS * PALETTE_ROWS

static var _master_palette: PackedColorArray = _generate_palette()


static func _generate_palette() -> PackedColorArray:
	var palette: PackedColorArray = []
	palette.resize(COLOR_COUNT)
	var index := 0
	for row in PALETTE_ROWS:
		var row_t := 0.0 if PALETTE_ROWS <= 1 else float(row) / float(PALETTE_ROWS - 1)
		for col in PALETTE_COLUMNS:
			palette[index] = _gradient_color(col, row_t)
			index += 1
	return palette


static func _gradient_color(column: int, row_t: float) -> Color:
	if column == 0:
		var gray := lerpf(0.98, 0.08, row_t)
		return Color(gray, gray, gray)
	if column == 1:
		return Color(
			lerpf(1.0, 0.26, row_t),
			lerpf(0.93, 0.18, row_t),
			lerpf(0.86, 0.14, row_t),
		)
	var hue := float(column - 2) / float(PALETTE_COLUMNS - 2)
	var saturation := lerpf(0.40, 0.96, row_t)
	var value := lerpf(0.98, 0.20, row_t)
	return Color.from_hsv(hue, saturation, value)


static func palette_color(index: int) -> Color:
	return _master_palette[posmod(index, COLOR_COUNT)]


static func skin_color(index: int) -> Color:
	return palette_color(index)


static func hair_color(index: int) -> Color:
	return palette_color(index)


static func eye_color(index: int) -> Color:
	return palette_color(index)


static func shoe_color(index: int) -> Color:
	return palette_color(index)


static func top_color(index: int) -> Color:
	return palette_color(index)


static func bottoms_color(index: int) -> Color:
	return palette_color(index)
