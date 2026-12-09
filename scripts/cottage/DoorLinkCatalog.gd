class_name DoorLinkCatalog
extends RefCounted
## One parent record per crossing. Both ends read this — no duplicated spawn tiles.

const FOREST_TWO_HUB := "res://scenes/cottage/ForestTwoHub.tscn"
const SHOP_HOME_HUB := "res://scenes/cottage/ShopHomeHub.tscn"
const SHOP_INTERIOR_HUB := "res://scenes/cottage/ShopInteriorHub.tscn"


static func all_links() -> Array[Dictionary]:
	return [
		{
			"id": &"witch_shop",
			"title": "Door",
			"prompt": "Go into the Witch Shop?",
			"go_label": "Go in",
			"stay_label": "Stay",
			"shop_name": "Witch Shop",
			"a": {
				"scene": &"forest_two",
				"hub": FOREST_TWO_HUB,
				"trigger_tiles": Rect2i(26, 421, 5, 4),
				"spawn_tile": Vector2i(28, 424),
				"facing": CottagePlayer.Facing.FORWARD,
			},
			"b": {
				"scene": &"shop_home",
				"hub": SHOP_HOME_HUB,
				"trigger_tiles": Rect2i(7, 22, 2, 2),
				"spawn_tile": Vector2i(8, 20),
				"facing": CottagePlayer.Facing.BACKWARD,
			},
		},
		{
			"id": &"builder_shop",
			"title": "Door",
			"prompt": "Go into the Builder Shop?",
			"go_label": "Go in",
			"stay_label": "Stay",
			"shop_name": "Builder Shop",
			"a": {
				"scene": &"forest_two",
				"hub": FOREST_TWO_HUB,
				"trigger_tiles": Rect2i(26, 371, 5, 4),
				"spawn_tile": Vector2i(28, 374),
				"facing": CottagePlayer.Facing.FORWARD,
			},
			"b": {
				"scene": &"shop_interior",
				"hub": SHOP_INTERIOR_HUB,
				"trigger_tiles": Rect2i(7, 10, 2, 2),
				"spawn_tile": Vector2i(8, 8),
				"facing": CottagePlayer.Facing.BACKWARD,
			},
		},
		{
			"id": &"plant_shop",
			"title": "Door",
			"prompt": "Go into the Plant Shop?",
			"go_label": "Go in",
			"stay_label": "Stay",
			"shop_name": "Plant Shop",
			"a": {
				"scene": &"forest_two",
				"hub": FOREST_TWO_HUB,
				"trigger_tiles": Rect2i(50, 397, 5, 4),
				"spawn_tile": Vector2i(52, 400),
				"facing": CottagePlayer.Facing.FORWARD,
			},
			"b": {
				"scene": &"shop_interior",
				"hub": SHOP_INTERIOR_HUB,
				"trigger_tiles": Rect2i(7, 10, 2, 2),
				"spawn_tile": Vector2i(8, 8),
				"facing": CottagePlayer.Facing.BACKWARD,
			},
		},
		{
			"id": &"whatever_shop",
			"title": "Door",
			"prompt": "Go into the Whatever Shop?",
			"go_label": "Go in",
			"stay_label": "Stay",
			"shop_name": "Whatever Shop",
			"a": {
				"scene": &"forest_two",
				"hub": FOREST_TWO_HUB,
				"trigger_tiles": Rect2i(84, 397, 5, 4),
				"spawn_tile": Vector2i(86, 400),
				"facing": CottagePlayer.Facing.FORWARD,
			},
			"b": {
				"scene": &"shop_interior",
				"hub": SHOP_INTERIOR_HUB,
				"trigger_tiles": Rect2i(7, 10, 2, 2),
				"spawn_tile": Vector2i(8, 8),
				"facing": CottagePlayer.Facing.BACKWARD,
			},
		},
		{
			"id": &"pet_ranch",
			"title": "Door",
			"prompt": "Go into the Pet Ranch?",
			"go_label": "Go in",
			"stay_label": "Stay",
			"shop_name": "Pet Ranch",
			"a": {
				"scene": &"forest_two",
				"hub": FOREST_TWO_HUB,
				"trigger_tiles": Rect2i(50, 455, 5, 4),
				"spawn_tile": Vector2i(52, 458),
				"facing": CottagePlayer.Facing.FORWARD,
			},
			"b": {
				"scene": &"shop_interior",
				"hub": SHOP_INTERIOR_HUB,
				"trigger_tiles": Rect2i(7, 10, 2, 2),
				"spawn_tile": Vector2i(8, 8),
				"facing": CottagePlayer.Facing.BACKWARD,
			},
		},
	]


static func link(link_id: StringName) -> Dictionary:
	for raw in all_links():
		if raw.get("id") == link_id:
			return raw
	return {}


static func other_end_key(from_end: String) -> String:
	return "b" if from_end == "a" else "a"


static func end_data(link_id: StringName, end_key: String) -> Dictionary:
	var rec := link(link_id)
	if rec.is_empty():
		return {}
	var data: Variant = rec.get(end_key, {})
	return data if data is Dictionary else {}
