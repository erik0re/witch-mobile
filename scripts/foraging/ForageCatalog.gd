class_name ForageCatalog
extends RefCounted
## Items a foraging pet can find. `item_id` is the ItemDefinition added to the
## bag; `gather_seconds` is how long the pet gathers before picking it up.
## Optional `seed_item_id` is also added to the bag with probability `seed_chance`.

const ITEMS: Array[Dictionary] = [
	{
		"item_id": "lavender",
		"tex": preload("res://assets/foraging/lavender.png"),
		"gather_seconds": 2.0,
		"weight": 1.0,
		"seed_item_id": "lavender_seed",
		"seed_chance": 0.5,
	},
]


## Weighted random entry from ITEMS.
static func pick(rng: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for entry in ITEMS:
		total += float(entry["weight"])
	var roll := rng.randf() * total
	for entry in ITEMS:
		roll -= float(entry["weight"])
		if roll <= 0.0:
			return entry
	return ITEMS[ITEMS.size() - 1]
