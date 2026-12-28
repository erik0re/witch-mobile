class_name FarmCatalog
extends RefCounted
## Farm layout, growth timing, and what each seed grows into.
##
## A plot's growth is derived from how long ago it was watered, so it keeps
## growing while the player is away:
##   0–10 s water + seeds, 10–20 s wet dirt + seeds, 20–30 s sprouts,
##   30–40 s buds, 40 s+ full flower (ready to harvest).

enum Stage { EMPTY, DRY, WATER, WET, SPROUT, BUD, READY }

## Fills the farm screen left to right, then top to bottom. The farm starts
## with START_PLOTS; the rest are bought from the upgrades panel.
const COLS := 6
const ROWS := 7
const PLOT_COUNT := COLS * ROWS
const START_PLOTS := 4
const PLOT_PRICE := 1000
const STAGE_SECONDS := 10.0

## Every plot is dry dirt at rest; watering and growth stack on top.
const DRY_DIRT_TEX := preload("res://assets/farm/dry_dirt.png")
const WATER_TEX := preload("res://assets/farm/water.png")
const WET_DIRT_TEX := preload("res://assets/farm/wet_dirt.png")

const SEED_TEX := preload("res://assets/farm/seed.png")
## The plant art (sprout / bud / flower) is drawn at this scale instead of the
## farm's ART_SCALE, standing on the plot's bottom edge.
const PLANT_ART_SCALE := 2

## seed item id -> crop. Filled from ForageCatalog.HERBS (common to rare).
static var SEEDS: Dictionary = {}


static func _ensure_seeds() -> void:
	if not SEEDS.is_empty():
		return
	for plant in ForageCatalog.HERBS:
		SEEDS["%s_seed" % plant] = {
			"crop_item_id": plant,
			"seed_chance": 0.5,
			"sprout_tex": load("res://assets/plants/%s_1.png" % plant),
			"bud_tex": load("res://assets/plants/%s_2.png" % plant),
			"flower_tex": load("res://assets/plants/%s_3.png" % plant),
		}


static func all_seed_ids() -> Array[String]:
	_ensure_seeds()
	var ids: Array[String] = []
	for plant in ForageCatalog.HERBS:
		ids.append("%s_seed" % plant)
	return ids


static func is_seed(item_id: String) -> bool:
	_ensure_seeds()
	return SEEDS.has(item_id)


static func crop_for(seed_id: String) -> String:
	_ensure_seeds()
	return str(SEEDS.get(seed_id, {}).get("crop_item_id", ""))


static func seed_chance(seed_id: String) -> float:
	_ensure_seeds()
	return float(SEEDS.get(seed_id, {}).get("seed_chance", 0.0))


static func stage_of(plot: Dictionary, now: float, growth: float = 1.0) -> Stage:
	var seed_id := str(plot.get("seed", ""))
	if seed_id.is_empty():
		return Stage.EMPTY
	var watered_at := float(plot.get("watered_at", -1.0))
	if watered_at < 0.0:
		return Stage.DRY
	var steps := floori((now - watered_at) * maxf(growth, 0.01) / STAGE_SECONDS)
	match steps:
		0:
			return Stage.WATER
		1:
			return Stage.WET
		2:
			return Stage.SPROUT
		3:
			return Stage.BUD
	return Stage.READY if steps > 3 else Stage.WATER


## Ground layer between the dry dirt and the plant, or null.
static func ground_tex(stage: Stage) -> Texture2D:
	match stage:
		Stage.WATER:
			return WATER_TEX
		Stage.WET, Stage.SPROUT, Stage.BUD, Stage.READY:
			return WET_DIRT_TEX
	return null


static func plant_tex(seed_id: String, stage: Stage) -> Texture2D:
	_ensure_seeds()
	var entry: Dictionary = SEEDS.get(seed_id, {})
	match stage:
		Stage.DRY, Stage.WATER, Stage.WET:
			return SEED_TEX if not entry.is_empty() else null
		Stage.SPROUT:
			return entry.get("sprout_tex")
		Stage.BUD:
			return entry.get("bud_tex")
		Stage.READY:
			return entry.get("flower_tex")
	return null
