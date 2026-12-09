class_name PetList
extends CellList
## One cell per owned pet: pet icon, its name, and its species (or its job,
## "Foraging" / "Farming" / "Shopkeeping", while it has one). Cell keys are pet uids.


func refresh() -> void:
	_clear()
	var pets := GameState.get_owned_pets()
	if pets.is_empty():
		_add_empty_message("You don't have any pets yet")
	for pet in pets:
		var pet_type := str(pet.get("type", ""))
		var detail := PetCatalog.display_name(pet_type)
		match GameState.get_pet_location(pet):
			GameState.PET_LOCATION_FORAGING:
				detail = "Foraging"
			GameState.PET_LOCATION_FARMING:
				detail = "Farming"
			GameState.PET_LOCATION_SHOP:
				detail = "Shopkeeping"
		_add_cell(
			str(pet.get("uid", pet_type)),
			PetCatalog.icon_texture(pet_type),
			str(pet.get("name", "")),
			detail
		)
