class_name ForestPlotCatalog
extends RefCounted
## Settled home/shop plots in Forest Two. Yards do not overlap; forest gaps sit between them.

enum YardSize { MEDIUM, LARGE, XL }

const TILE_PX := TileMath.TILE_PX_F
const YARD_GAP_TILES := 8
## Extra tiles past the yard so scatter-tree canopies stay out of the open.
const TREE_CANOPY_PAD_TILES := 10
## Yard radii in tiles (from plot center).
const YARD_RADIUS_TILES := {
	YardSize.MEDIUM: 10,
	YardSize.LARGE: 16,
	YardSize.XL: 22,
}

## Visitor portal (east entry) — device-local hours they may arrive.
const VISITOR_HOURS_START := "08:00"
const VISITOR_HOURS_END := "20:00"
const VISITOR_PORTAL_TILE := Vector2i(399, 403)

const SHOP_INTERIOR_HUB := "res://scenes/cottage/ShopInteriorHub.tscn"
## Painted Ash shop (Shop home variant). Other plots keep the generated one-room hub.
const SHOP_HOME_HUB := "res://scenes/cottage/ShopHomeHub.tscn"
const HOUSE_WITCH := preload("res://assets/home/craftpix/sprites/hobbit_house_2.png")
const HOUSE_PLANT := preload("res://assets/home/craftpix/sprites/hobbit_house_1.png")
const HOUSE_PET := preload("res://assets/home/craftpix/sprites/hobbit_house_3.png")
const HOUSE_BUILDER := preload("res://assets/home/craftpix/sprites/mushroom_house.png")
const HOUSE_WHATEVER := preload("res://assets/home/craftpix/sprites/acorn_house.png")


static func yard_radius_px(size: YardSize) -> float:
	return float(YARD_RADIUS_TILES[size]) * TILE_PX


static func all_plots() -> Array[Dictionary]:
	## Placement relative to Forest Two west entry ~(1, 403):
	## Witch SE of entry; Builder N of witch; Plant NE of witch; Pet SE of witch;
	## Whatever due east of plant. Distances keep yard edges + YARD_GAP_TILES apart.
	var plots: Array[Dictionary] = [
		{
			"id": &"witch_shop",
			"display_name": "Witch Shop",
			"home_variant": "shop_home",
			"interior_hub": SHOP_HOME_HUB,
			"interior_spawn": Vector2i(8, 20),
			"yard_size": YardSize.MEDIUM,
			"center_tile": Vector2i(28, 422),
			"house_texture": HOUSE_WITCH,
			"locals": [
				{
					"name": "Ash",
					"line": "Welcome to the witch shop! I've got outdoor décor if you need a pet hangout.",
					"pet_seller": false,
					"decor_seller": true,
				},
			],
		},
		{
			"id": &"builder_shop",
			"display_name": "Builder Shop",
			"yard_size": YardSize.MEDIUM,
			## Due north of witch; cleared of plant shop yard + gap.
			"center_tile": Vector2i(28, 372),
			"house_texture": HOUSE_BUILDER,
			"locals": [
				{
					"name": "Indigo",
					"line": "Need a beam squared? We're your builders.",
					"pet_seller": false,
					## Short Swoop (CharacterPartCatalog.HUMAN_HAIR_LABELS index 2).
					"hair_style": 2,
				},
				{
					"name": "Tess",
					"line": "Measure twice. Hammer once. Or twice. We're flexible.",
					"pet_seller": false,
				},
			],
		},
		{
			"id": &"plant_shop",
			"display_name": "Plant Shop",
			"yard_size": YardSize.LARGE,
			"center_tile": Vector2i(52, 398),
			"house_texture": HOUSE_PLANT,
			"locals": [
				{
					"name": "Mira",
					"line": "Need a cutting?",
					"pet_seller": false,
				},
				{
					"name": "Lila",
					"line": "The ferns are chatty today.",
					"pet_seller": false,
				},
			],
		},
		{
			"id": &"whatever_shop",
			"display_name": "Whatever Shop",
			"yard_size": YardSize.MEDIUM,
			## Due east of plant; yard edges + YARD_GAP_TILES from plant's LARGE radius.
			"center_tile": Vector2i(86, 398),
			"house_texture": HOUSE_WHATEVER,
			"locals": [
				{
					"name": "Nim",
					"line": "Whatever you need, it's in here. Probably.",
					"pet_seller": false,
				},
			],
		},
		{
			"id": &"pet_ranch",
			"display_name": "Pet Ranch",
			"yard_size": YardSize.XL,
			"center_tile": Vector2i(52, 456),
			"house_texture": HOUSE_PET,
			"locals": [
				{
					"name": "Pet Keeper",
					"line": "Looking for a companion?",
					"pet_seller": true,
				},
				{
					"name": "Ren",
					"line": "Easy, little one.",
					"pet_seller": false,
				},
				{
					"name": "Nova",
					"line": "They're soft AND sticky.",
					"pet_seller": false,
				},
			],
		},
	]
	return plots


static func out_of_town_roster() -> Array[Dictionary]:
	return [
		{"name": "Elara", "line": "Just visiting the witch shop!"},
		{"name": "Bram", "line": "Heard there's good magic here."},
		{"name": "Cora", "line": "Passing through — nice woods."},
		{"name": "Jules", "line": "Do you smell cinnamon?"},
	]


static func visitors_allowed_now() -> bool:
	return GameClock.is_in_window(
		GameClock.parse_hm(VISITOR_HOURS_START),
		GameClock.parse_hm(VISITOR_HOURS_END),
	)
