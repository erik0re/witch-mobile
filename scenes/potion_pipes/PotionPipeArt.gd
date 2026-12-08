class_name PotionPipeArt
extends RefCounted
## Named 32×32 glass + liquid frames from the numbered export.

const ROOT := "res://assets/potion_pipes/anim/"
const LIQUID_LAYERS := 7
const FUNNEL_FRAMES := 3
## The 4-way glass is a 15×15 plus at this origin. Tee N/S/E flanges already sit on these edges.
const TILE_REGION := Rect2(7, 9, 15, 15)
const TILE_SIZE := 15
## Funnel bowls sit at x=8–24 (outlet mid 16). The pipe crop starts on an empty column
## and clips the right rim, so the vat looks shifted. This window keeps the spout on
## the 4-way's dest edge and trims 1px from each side of the 17px bowl.
const FUNNEL_REGION := Rect2(9, 9, TILE_SIZE, TILE_SIZE)
## 2-way art is a subset of that plus, but the PNGs are shifted/inset. Crop the same 15×15
## window from each style so existing flanges land on the 4-way's dest edges. Do not scale.
const _STRAIGHT_REGIONS: Array[Rect2] = [
	Rect2(8, 8, TILE_SIZE, TILE_SIZE),
	Rect2(9, 8, TILE_SIZE, TILE_SIZE),
	Rect2(8, 9, TILE_SIZE, TILE_SIZE),
	Rect2(11, 9, TILE_SIZE, TILE_SIZE),
]
const _ELBOW_REGIONS: Array[Rect2] = [
	Rect2(10, 11, TILE_SIZE, TILE_SIZE),
	Rect2(11, 10, TILE_SIZE, TILE_SIZE),
	Rect2(10, 10, TILE_SIZE, TILE_SIZE),
	Rect2(10, 10, TILE_SIZE, TILE_SIZE),
]

static var _cached := false
static var _funnel_glass: Array[Texture2D] = []
static var _funnel_liquid: Array[Texture2D] = []
static var _glass: Dictionary = {} ## kind -> Array[Texture2D]
static var _liquid: Dictionary = {} ## kind -> Array of Array[Texture2D]


static func ensure() -> void:
	if _cached:
		return
	_cached = true
	_funnel_glass.clear()
	_funnel_liquid.clear()
	for i in FUNNEL_FRAMES:
		_funnel_glass.append(_load_tex("funnel_glass_%d.png" % i))
		_funnel_liquid.append(_load_tex("funnel_liquid_%d.png" % i))
	_load_kind(4, "cross", 6)
	_load_kind(3, "tee", 4)
	_load_kind(2, "elbow", 4)
	_load_kind(1, "straight", 4)


static func funnel_glass(frame: int) -> Texture2D:
	ensure()
	return _funnel_glass[posmod(frame, FUNNEL_FRAMES)]


static func funnel_liquid(frame: int) -> Texture2D:
	ensure()
	return _funnel_liquid[posmod(frame, FUNNEL_FRAMES)]


static func style_count(pipe_kind: int) -> int:
	ensure()
	match pipe_kind:
		4:
			return 6
		1, 2, 3, 6:
			return 4
		_:
			return 1


static func glass(pipe_kind: int, style: int) -> Texture2D:
	ensure()
	var lookup := _lookup_kind(pipe_kind)
	var list: Array = _glass.get(lookup, [])
	if list.is_empty():
		return null
	return list[posmod(style, list.size())] as Texture2D


static func liquid(pipe_kind: int, style: int, layer: int) -> Texture2D:
	ensure()
	var lookup := _lookup_kind(pipe_kind)
	var styles: Array = _liquid.get(lookup, [])
	if styles.is_empty():
		return null
	var layers: Array = styles[posmod(style, styles.size())]
	if layer < 0 or layer >= layers.size():
		return null
	return layers[layer] as Texture2D


static func tile_region(pipe_kind: int, style: int) -> Rect2:
	match _lookup_kind(pipe_kind):
		1:
			return _STRAIGHT_REGIONS[posmod(style, _STRAIGHT_REGIONS.size())]
		2:
			return _ELBOW_REGIONS[posmod(style, _ELBOW_REGIONS.size())]
		_:
			return TILE_REGION


static func _lookup_kind(pipe_kind: int) -> int:
	if pipe_kind == 6:
		return 1
	return pipe_kind


static func _load_kind(pipe_kind: int, prefix: String, versions: int) -> void:
	var glasses: Array[Texture2D] = []
	var liquids: Array = []
	for v in versions:
		glasses.append(_load_tex("%s_%d_glass.png" % [prefix, v]))
		var layers: Array[Texture2D] = []
		for k in LIQUID_LAYERS:
			layers.append(_load_tex("%s_%d_liquid_%d.png" % [prefix, v, k]))
		liquids.append(layers)
	_glass[pipe_kind] = glasses
	_liquid[pipe_kind] = liquids


static func _load_tex(file_name: String) -> Texture2D:
	return load(ROOT + file_name) as Texture2D
