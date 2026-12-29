class_name SmeltStation
extends RecipeStation
## Jewelry table: shapes ingots into a ring, base chain, or crown. A ring or
## crown may take one optional stone. A necklace is four chains and one stone.
## A beaded bracelet is one chain and four stones. A pendulum is one chain and
## one stone. The save id stays "smelt".


func _init() -> void:
	kind = "smelt"
	table_name = "Jewelry Table"
	menu_title = "Jewelry"
	empty_text = "Nothing to make"
	unlock_text = "Jewelry table"
	unlock_level = RenownUnlocks.SMELT_LEVEL
	tint = Color(1.2, 0.8, 0.68)


func menu_recipes(level: int) -> Array[String]:
	var out: Array[String] = JewelryCatalog.unlocked_pieces(level).duplicate()
	out.append_array(JewelryCatalog.settings_in_bag(level))
	return out


func recipe_unlocked(level: int, recipe: String) -> bool:
	if JewelryCatalog.is_finished(recipe):
		return JewelryCatalog.finished_unlocked(level, recipe)
	return JewelryCatalog.piece_unlocked(level, recipe)


func ingredients(recipe: String) -> Array[String]:
	if JewelryCatalog.is_necklace(recipe):
		return JewelryCatalog.necklace_ingredients(recipe)
	if JewelryCatalog.is_bracelet(recipe):
		return JewelryCatalog.bracelet_ingredients(recipe)
	if JewelryCatalog.is_pendulum(recipe):
		return JewelryCatalog.pendulum_ingredients(recipe)
	if JewelryCatalog.is_set(recipe):
		var info := JewelryCatalog.parse(recipe)
		var plain := JewelryCatalog.piece_id(str(info.get("piece", "")), str(info.get("metal", "")))
		var out: Array[String] = JewelryCatalog.smelt_ingredients(plain)
		out.append(str(info.get("stone", "")))
		return out
	return JewelryCatalog.smelt_ingredients(recipe)


func setup_seconds(recipe: String) -> float:
	if JewelryCatalog.is_assembled(recipe):
		return JewelryCatalog.SET_SETUP_SECONDS
	if JewelryCatalog.is_piece(recipe) or JewelryCatalog.is_set(recipe):
		return JewelryCatalog.SMELT_SETUP_SECONDS
	return 0.0


func craft_seconds(recipe: String) -> float:
	if JewelryCatalog.is_assembled(recipe):
		return JewelryCatalog.SET_SECONDS
	if JewelryCatalog.is_set(recipe):
		var info := JewelryCatalog.parse(recipe)
		return JewelryCatalog.smelt_seconds(JewelryCatalog.piece_id(str(info.get("piece", "")), str(info.get("metal", ""))))
	if JewelryCatalog.is_piece(recipe):
		return JewelryCatalog.smelt_seconds(recipe)
	return 0.0
