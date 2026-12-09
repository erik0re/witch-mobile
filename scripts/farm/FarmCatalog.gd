class_name FarmCatalog
extends RefCounted
## Farm layout, growth timing, and what each seed grows into.
##
## A plot's growth is derived from how long ago it was watered, so it keeps
## growing while the player is away:
##   0–10 s water + seeds, 10–20 s wet dirt + seeds, 20–30 s sprouts,
##   30–40 s buds, 40 s+ full flower (ready to harvest).

enum Stage { EMPTY, DRY, WATER, WET, SPROUT, BUD, READY }

const COLS := 4
const ROWS := 5
const PLOT_COUNT := COLS * ROWS
const STAGE_SECONDS := 10.0
const HARVEST_SECONDS := 10.0

## Every plot is dry dirt at rest; watering and growth stack on top.
const DRY_DIRT_TEX := preload("res://assets/farm/dry_dirt.png")
const WATER_TEX := preload("res://assets/farm/water.png")
const WET_DIRT_TEX := preload("res://assets/farm/wet_dirt.png")

## seed item id -> crop. Stage textures share one 8×9 frame so they stack.
## `seed_chance`: odds a harvest also gives back one of the seed.
const SEEDS: Dictionary = {
	"lavender_seed": {
		"crop_item_id": "lavender",
		"seed_chance": 0.5,
		"seed_tex": preload("res://assets/farm/seed.png"),
		"sprout_tex": preload("res://assets/farm/sprout.png"),
		"bud_tex": preload("res://assets/farm/bud.png"),
		"flower_tex": preload("res://assets/farm/lavender.png"),
	},
}


static func is_seed(item_id: String) -> bool:
	return SEEDS.has(item_id)


static func crop_for(seed_id: String) -> String:
	return str(SEEDS.get(seed_id, {}).get("crop_item_id", ""))


static func seed_chance(seed_id: String) -> float:
	return float(SEEDS.get(seed_id, {}).get("seed_chance", 0.0))


static func stage_of(plot: Dictionary, now: float) -> Stage:
	var seed_id := str(plot.get("seed", ""))
	if seed_id.is_empty():
		return Stage.EMPTY
	var watered_at := float(plot.get("watered_at", -1.0))
	if watered_at < 0.0:
		return Stage.DRY
	var steps := floori((now - watered_at) / STAGE_SECONDS)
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
	var seed: Dictionary = SEEDS.get(seed_id, {})
	match stage:
		Stage.DRY, Stage.WATER, Stage.WET:
			return seed.get("seed_tex")
		Stage.SPROUT:
			return seed.get("sprout_tex")
		Stage.BUD:
			return seed.get("bud_tex")
		Stage.READY:
			return seed.get("flower_tex")
	return null
