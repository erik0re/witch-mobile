class_name RanchCatalog
extends RefCounted
## The ranch: animals on a grid the same size as the farm's (FarmCatalog.COLS ×
## ROWS). It opens with one beehive; beehives, chickens, and cows are bought from the
## upgrades panel until the grid is full. The rancher pet tends an animal for
## TEND_SECONDS, it waits WAIT_SECONDS, then the pet tends it again. After a
## wait, PRODUCE_CHANCE of the time the animal has something to collect: a
## beehive makes honey (HONEY_CHANCE) or wax, a chicken makes an egg, a cow
## makes milk. The pet
## collects it (TEND_SECONDS) before the next tend. Ranching level shortens
## tend, wait, and collect.

const KIND_HIVE := "hive"
const KIND_CHICKEN := "chicken"
const KIND_COW := "cow"
const KINDS: Array[String] = [KIND_HIVE, KIND_CHICKEN, KIND_COW]
const START_HIVES := 1
const MAX_ANIMALS := FarmCatalog.PLOT_COUNT
const HIVE_PRICE := 1000
const CHICKEN_PRICE := 1000
const COW_PRICE := 1000
## Selling an animal pays half its buy price, the same split as a shop or workshop table.
const ANIMAL_SELL_PRICE := 500
const TEND_SECONDS := 10.0
const WAIT_SECONDS := 20.0
const PRODUCE_CHANCE := 0.25
const HONEY_CHANCE := 0.25
const HONEY_ID := "honey"
const WAX_ID := "wax"
const EGG_ID := "egg"
const MILK_ID := "milk"
const PHASE_TEND := "tend"
const PHASE_WAIT := "wait"
const PHASE_HARVEST := "harvest"

const HIVE_TEX := preload("res://assets/ranch/beehive.png")
const CHICKEN_TEX := preload("res://assets/ranch/chicken.png")
const COW_TEX := preload("res://assets/ranch/cow.png")
const BEE_TEX := preload("res://assets/ranch/bee.png")


static func animal_tex(kind: String) -> Texture2D:
	if kind == KIND_CHICKEN:
		return CHICKEN_TEX
	if kind == KIND_COW:
		return COW_TEX
	return HIVE_TEX


static func animal_name(kind: String) -> String:
	if kind == KIND_CHICKEN:
		return "Chicken"
	if kind == KIND_COW:
		return "Cow"
	return "Beehive"


static func animal_unlocked(kind: String, renown_level: int) -> bool:
	if kind == KIND_CHICKEN:
		return RenownUnlocks.chicken_unlocked(renown_level)
	if kind == KIND_COW:
		return RenownUnlocks.cow_unlocked(renown_level)
	return RenownUnlocks.apiary_unlocked(renown_level)


static func animal_price(kind: String) -> int:
	if kind == KIND_CHICKEN:
		return CHICKEN_PRICE
	if kind == KIND_COW:
		return COW_PRICE
	return HIVE_PRICE


## Flavored honey ("honey_<plant>") came from the old apiary flower plots. It
## is no longer made, but any left in the bag still shows and sells.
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
