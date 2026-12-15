class_name ApiaryCatalog
extends RefCounted
## Two hives to start. Four more can be bought, and each hive can have one
## flower plot beside it. The beekeeper tends a hive for TEND_SECONDS, it waits
## WAIT_SECONDS, then the pet tends it again. After a wait, PRODUCE_CHANCE of
## the time the hive has honey or wax (HONEY_CHANCE honey, otherwise wax).
## When that honey comes from a hive whose plot is fully grown, FLAVOR_CHANCE
## of it is that plant's honey. The pet harvests the product (TEND_SECONDS)
## before the next tend. Beekeeping level shortens tend, wait, and harvest.
## A flower plot is planted by the player and stays full-grown. It is not harvested.

const START_HIVES := 2
const MAX_HIVES := 6
const HIVE_PRICE := 1000
const PLOT_PRICE := 1000
const TEND_SECONDS := 10.0
const WAIT_SECONDS := 20.0
const PRODUCE_CHANCE := 0.25
const HONEY_CHANCE := 0.25
## Of the honey a grown plot's hive makes, this much is that plant's honey.
const FLAVOR_CHANCE := 0.5
const HONEY_ID := "honey"
const WAX_ID := "wax"
const PHASE_TEND := "tend"
const PHASE_WAIT := "wait"
const PHASE_HARVEST := "harvest"


static func flavored_honey_id(plant_id: String) -> String:
	return "honey_%s" % plant_id


static func plant_from_flavored_honey(item_id: String) -> String:
	if not item_id.begins_with("honey_"):
		return ""
	return item_id.substr("honey_".length())


static func is_flavored_honey(item_id: String) -> bool:
	var plant := plant_from_flavored_honey(item_id)
	return not plant.is_empty() and plant in ForageCatalog.HERBS


## Plain honey plus half the herb's sale price, rounded to the nearest 1.
static func flavored_sale(plant_id: String) -> int:
	var honey := ItemCatalog.get_item(HONEY_ID)
	var honey_cost := honey.sale_cost if honey != null else 0
	var herb := ForageCatalog.plant_sale(plant_id)
	return maxi(1, roundi(float(honey_cost) + float(herb) * 0.5))
