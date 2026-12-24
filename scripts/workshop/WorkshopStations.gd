class_name WorkshopStations
extends RefCounted
## Every workshop table kind. Drying, tea, and candle tables have their own
## rules in GameState and WorkshopFloor. Every kind after them is a
## RecipeStation: add a new table type by writing one and listing it in
## recipe_stations().

const BUILT_IN_KINDS: Array[String] = ["dry", "tincture", "candle"]
const BUILT_IN_NAMES: Array[String] = ["Drying Table", "Tea Table", "Candle Table"]

static var _stations: Array[RecipeStation] = []


static func recipe_stations() -> Array[RecipeStation]:
	if _stations.is_empty():
		_stations.assign([
			JarStation.new(),
			BathStation.new(),
			SmudgeStation.new(),
			OilStation.new(),
			PoulticeStation.new(),
			RuneStation.new(),
			OvenStation.new(),
			SmelterStation.new(),
			SmeltStation.new(),
		])
	return _stations


static func recipe_kinds() -> Array[String]:
	var out: Array[String] = []
	for recipe_station in recipe_stations():
		out.append(recipe_station.kind)
	return out


## Built-in kinds first, then recipe tables, in the order they unlock.
static func all_kinds() -> Array[String]:
	var out: Array[String] = BUILT_IN_KINDS.duplicate()
	out.append_array(recipe_kinds())
	return out


## The recipe station for `kind`, or null for a built-in kind.
static func station(kind: String) -> RecipeStation:
	for s in recipe_stations():
		if s.kind == kind:
			return s
	return null


static func is_recipe_kind(kind: String) -> bool:
	return station(kind) != null


static func table_name(kind: String) -> String:
	var i := BUILT_IN_KINDS.find(kind)
	if i >= 0:
		return BUILT_IN_NAMES[i]
	var s := station(kind)
	return s.table_name if s != null else kind.capitalize()
