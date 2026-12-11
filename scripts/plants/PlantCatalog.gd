class_name PlantCatalog
extends RefCounted
## Per-plant data shared by foraging and farming, keyed by the crop item id.
## `harvest_seconds`: how long one harvester takes to pick the plant at base
## speed (the player, or a pet before its farming level cuts it; see PetLevels).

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
	return DEFAULT_HARVEST_SECONDS
