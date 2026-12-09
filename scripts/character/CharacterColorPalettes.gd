class_name CharacterColorPalettes
extends RefCounted

## Columns: gray | warm skin | oranges | then rainbow hues.
const PALETTE_COLUMNS := 11
const PALETTE_ROWS := 10
const COLOR_COUNT := PALETTE_COLUMNS * PALETTE_ROWS
## Pre-oranges layout (10 cols) — used to remap saved color indices.
const LEGACY_PALETTE_COLUMNS := 10

## The appearance picker offers about half the palette: gray, skin and six
## hues (red, gold, green, blue, purple, pink) in seven shades. The full
## palette stays so saved characters and NPCs keep their colors.
const PICKER_COLUMNS: Array[int] = [0, 1, 3, 4, 6, 8, 9, 10]
const PICKER_COLUMN_COUNT := 8
const PICKER_ROWS: Array[int] = [0, 2, 3, 5, 6, 8, 9]

static var _master_palette: PackedColorArray = _generate_palette()


## Palette indices shown in the picker, row by row.
static func picker_indices() -> Array[int]:
	var out: Array[int] = []
	for row in PICKER_ROWS:
		for col in PICKER_COLUMNS:
			out.append(row * PALETTE_COLUMNS + col)
	return out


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
		## Warm skin: bright peach → rich tan → deep brown (more chroma, less dusty).
		return Color.from_hsv(
			lerpf(0.075, 0.045, row_t),
			lerpf(0.32, 0.78, row_t),
			lerpf(0.99, 0.30, row_t),
		)
	if column == 2:
		## Oranges: pale apricot → deep burnt orange.
		return Color.from_hsv(
			lerpf(0.08, 0.035, row_t),
			lerpf(0.42, 0.96, row_t),
			lerpf(0.98, 0.22, row_t),
		)
	var hue := float(column - 3) / float(PALETTE_COLUMNS - 3)
	var saturation := lerpf(0.40, 0.96, row_t)
	var value := lerpf(0.98, 0.20, row_t)
	return Color.from_hsv(hue, saturation, value)


## Shift rainbow columns right after inserting oranges (col 2).
static func migrate_legacy_color_index(index: int) -> int:
	var old_col := posmod(index, LEGACY_PALETTE_COLUMNS)
	var old_row := int(floor(float(index) / float(LEGACY_PALETTE_COLUMNS)))
	var new_col := old_col if old_col < 2 else old_col + 1
	return old_row * PALETTE_COLUMNS + new_col


## NPC skin: warm-skin column (1) or oranges column (2) only.
const NPC_SKIN_COLUMNS: Array[int] = [1, 2]


static func random_npc_skin_color_index(rng: RandomNumberGenerator) -> int:
	var col: int = NPC_SKIN_COLUMNS[rng.randi_range(0, NPC_SKIN_COLUMNS.size() - 1)]
	var row := rng.randi_range(0, PALETTE_ROWS - 1)
	return row * PALETTE_COLUMNS + col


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
