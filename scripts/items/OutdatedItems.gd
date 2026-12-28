class_name OutdatedItems
extends RefCounted
## Items from replaced recipes. Saves convert these to the closest current item.
## Match-3 tea is unrelated and is left alone.

const OIL_REPLACEMENTS := {
	"oil_air": "oil_lavender",
	"oil_water": "oil_jasmine",
	"oil_earth": "oil_sage",
	"oil_fire": "oil_cinnamon",
	"oil_spirit": "oil_frankincense",
}


## Current item id for `item_id`. Empty means the old item is dropped.
static func migrated_id(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	if item_id.begins_with("tincture_"):
		var plant := item_id.substr("tincture_".length())
		if plant not in ForageCatalog.HERBS:
			return ""
		var color := DyeCatalog.plant_color(plant)
		if color.is_empty():
			color = WorkshopCatalog.tincture_color(plant)
		if color in DyeCatalog.DYE_COLORS:
			return DyeCatalog.id_for(color)
		return ""
	if OIL_REPLACEMENTS.has(item_id):
		return str(OIL_REPLACEMENTS[item_id])
	if item_id == "smudge_dandelion":
		return SmudgeCatalog.id_for("thyme")
	if item_id == "candle_rainbow":
		return WorkshopCatalog.candle_id("purple")
	if RanchCatalog.is_flavored_honey(item_id):
		return RanchCatalog.HONEY_ID
	return item_id
