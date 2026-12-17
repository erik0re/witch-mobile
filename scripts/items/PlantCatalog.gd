class_name PlantCatalog
extends RefCounted
## Per-plant data shared by foraging and farming, keyed by the crop item id.
## `harvest_seconds`: how long one harvester takes to pick the plant at base
## speed (the player at renown 1, or a pet before its farming level cuts it;
## see RenownLevels.harvest_speed and PetLevels).

const DEFAULT_HARVEST_SECONDS := 5.0


## Common herbs are a little quicker to pick. The rarest takes longer.
## Minerals follow the same idea on their own list, a bit quicker than a plant.
static func harvest_seconds(item_id: String) -> float:
	var index := ForageCatalog.HERBS.find(item_id)
	if index >= 0:
		return 4.0 + float(index) * 0.25
	var mineral := ForageCatalog.MINERALS.find(item_id)
	if mineral >= 0:
		return 3.0 + float(mineral) * 0.2
	var ore := MineCatalog.ORES.find(item_id)
	if ore >= 0:
		return 4.0 + float(ore) * 0.25
	var fossil := MineCatalog.FOSSILS.find(item_id)
	if fossil >= 0:
		return 6.0 + float(fossil) * 0.5
	return DEFAULT_HARVEST_SECONDS
