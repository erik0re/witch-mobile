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


## Medium skin is the player-picked tone. Light/dark are derived for the
## human body pack's three skin masks (highlight / mid / shade).
static func skin_light_from_medium(medium: Color) -> Color:
	return Color.from_hsv(
		medium.h,
		clampf(medium.s * 0.78, 0.0, 1.0),
		clampf(medium.v * 1.22 + 0.06, 0.0, 1.0),
		medium.a,
	)


static func skin_dark_from_medium(medium: Color) -> Color:
	# Slight hue nudge toward warm shadows; softer shade than a hard contour.
	var hue := medium.h + 0.02
	if hue >= 1.0:
		hue -= 1.0
	return Color.from_hsv(
		hue,
		clampf(medium.s * 1.10, 0.0, 1.0),
		clampf(medium.v * 0.70, 0.08, 1.0),
		medium.a,
	)


## Soft dark contour derived from skin — for silhouette outlines.
static func skin_outline_from_medium(medium: Color) -> Color:
	var hue := medium.h + 0.01
	if hue >= 1.0:
		hue -= 1.0
	return Color.from_hsv(
		hue,
		clampf(medium.s * 0.85, 0.0, 1.0),
		clampf(medium.v * 0.42, 0.12, 0.48),
		medium.a,
	)

static func skin_light_color(index: int) -> Color:
	return skin_light_from_medium(skin_color(index))


static func skin_dark_color(index: int) -> Color:
	return skin_dark_from_medium(skin_color(index))


static func skin_outline_color(index: int) -> Color:
	return skin_outline_from_medium(skin_color(index))


static func hair_color(index: int) -> Color:
	return palette_color(index)


## Medium hair is player-picked; light/dark derive like skin tones.
static func hair_light_from_medium(medium: Color) -> Color:
	return Color.from_hsv(
		medium.h,
		clampf(medium.s * 0.72, 0.0, 1.0),
		clampf(medium.v * 1.24 + 0.05, 0.0, 1.0),
		medium.a,
	)


static func hair_dark_from_medium(medium: Color) -> Color:
	var hue := medium.h + 0.015
	if hue >= 1.0:
		hue -= 1.0
	return Color.from_hsv(
		hue,
		clampf(medium.s * 1.12, 0.0, 1.0),
		clampf(medium.v * 0.68, 0.06, 1.0),
		medium.a,
	)


static func hair_light_color(index: int) -> Color:
	return hair_light_from_medium(hair_color(index))


static func hair_dark_color(index: int) -> Color:
	return hair_dark_from_medium(hair_color(index))


## Independent highlight swatch (light hair mask) when highlights are enabled.
static func hair_highlight_color(index: int) -> Color:
	return palette_color(index)


static func eye_color(index: int) -> Color:
	return palette_color(index)


static func shoe_color(index: int) -> Color:
	return palette_color(index)


static func top_color(index: int) -> Color:
	return palette_color(index)


static func bottoms_color(index: int) -> Color:
	return palette_color(index)
