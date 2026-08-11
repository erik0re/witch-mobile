class_name ForestPlotCatalog
extends RefCounted
## Settled home/shop plots in Forest Two. Yards do not overlap; forest gaps sit between them.

enum YardSize { MEDIUM, LARGE, XL }

const TILE_PX := 16.0
const YARD_GAP_TILES := 8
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


static func yard_radius_px(size: YardSize) -> float:
	return float(YARD_RADIUS_TILES[size]) * TILE_PX


static func all_plots() -> Array[Dictionary]:
	## Placement relative to Forest Two west entry ~(1, 403):
	## Witch SE of entry; Builder N of witch; Plant NE of witch; Pet SE of witch.
	## Distances keep yard edges + YARD_GAP_TILES apart.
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
					"schedule": [
						{"start": "07:00", "end": "09:00", "action": "home"},
						{"start": "09:00", "end": "12:00", "action": "wander"},
						{"start": "12:00", "end": "13:00", "action": "stand", "offset": Vector2(0, 14)},
						{"start": "13:00", "end": "18:00", "action": "wander"},
						{"start": "18:00", "end": "20:00", "action": "stand", "offset": Vector2(8, 6)},
						{"start": "20:00", "end": "07:00", "action": "home"},
					],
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
					"schedule": [
						{"start": "06:00", "end": "07:30", "action": "home"},
						{"start": "07:30", "end": "12:00", "action": "wander"},
						{"start": "12:00", "end": "13:00", "action": "stand", "offset": Vector2(-10, 12)},
						{"start": "13:00", "end": "18:30", "action": "wander"},
						{"start": "18:30", "end": "06:00", "action": "home"},
					],
				},
				{
					"name": "Tess",
					"line": "Measure twice. Hammer once. Or twice. We're flexible.",
					"pet_seller": false,
					"schedule": [
						{"start": "07:00", "end": "09:00", "action": "wander"},
						{"start": "09:00", "end": "10:00", "action": "stand", "offset": Vector2(12, -8)},
						{"start": "10:00", "end": "17:00", "action": "wander"},
						{"start": "17:00", "end": "19:00", "action": "stand", "offset": Vector2(6, 10)},
						{"start": "19:00", "end": "07:00", "action": "home"},
					],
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
					"schedule": [
						{"start": "06:30", "end": "08:00", "action": "home"},
						{"start": "08:00", "end": "11:30", "action": "wander"},
						{"start": "11:30", "end": "12:30", "action": "stand", "offset": Vector2(-12, 10)},
						{"start": "12:30", "end": "17:30", "action": "wander"},
						{"start": "17:30", "end": "06:30", "action": "home"},
					],
				},
				{
					"name": "Lila",
					"line": "The ferns are chatty today.",
					"pet_seller": false,
					"schedule": [
						{"start": "08:00", "end": "10:00", "action": "wander"},
						{"start": "10:00", "end": "11:00", "action": "stand", "offset": Vector2(14, -6)},
						{"start": "11:00", "end": "19:00", "action": "wander"},
						{"start": "19:00", "end": "08:00", "action": "home"},
					],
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
					"schedule": [
						{"start": "08:00", "end": "12:00", "action": "wander"},
						{"start": "12:00", "end": "13:00", "action": "stand", "offset": Vector2(0, 16)},
						{"start": "13:00", "end": "19:00", "action": "wander"},
						{"start": "19:00", "end": "08:00", "action": "home"},
					],
				},
				{
					"name": "Ren",
					"line": "Easy, little one.",
					"pet_seller": false,
					"schedule": NpcSchedule.default_local_schedule(),
				},
				{
					"name": "Nova",
					"line": "They're soft AND sticky.",
					"pet_seller": false,
					"schedule": [
						{"start": "09:00", "end": "17:00", "action": "wander"},
						{"start": "17:00", "end": "09:00", "action": "home"},
					],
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
