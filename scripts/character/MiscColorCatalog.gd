class_name MiscColorCatalog
extends RefCounted

## Howl's Moving Castle–inspired misc palette (reference colors #85–#100).

const SWATCH_COLUMNS := 4

const SECTIONS: Array[Dictionary] = [
	{
		"title": "Markl & Disguises",
		"colors": [
			{"id": 85, "name": "Markl's Cloak Sage", "hex": "#81C784", "rgb": "129, 199, 132"},
			{"id": 86, "name": "Markl's Tunic Olive", "hex": "#A1887F", "rgb": "161, 136, 127"},
			{"id": 87, "name": "Disguise Mustache Brown", "hex": "#5D4037", "rgb": "93, 64, 55"},
		],
	},
	{
		"title": "Turnip Head & Gentleman",
		"colors": [
			{"id": 88, "name": "Turnip Head Wood Stem", "hex": "#D7CCC8", "rgb": "215, 204, 200"},
			{"id": 89, "name": "Gentleman's Top Hat", "hex": "#37474F", "rgb": "55, 71, 79"},
			{"id": 90, "name": "Turnip Trousers Plaid", "hex": "#E0E0E0", "rgb": "224, 224, 224"},
		],
	},
	{
		"title": "Heen",
		"colors": [
			{"id": 91, "name": "Heen's Shaggy Cream", "hex": "#FFF9C4", "rgb": "255, 249, 196"},
			{"id": 92, "name": "Heen's Ear Caramel", "hex": "#BCAAA4", "rgb": "188, 170, 164"},
			{"id": 93, "name": "Doggy Nose Pink", "hex": "#FF8A80", "rgb": "255, 138, 128"},
		],
	},
	{
		"title": "Witch & Magic",
		"colors": [
			{"id": 94, "name": "Witch's Furs Black", "hex": "#121212", "rgb": "18, 18, 18"},
			{"id": 95, "name": "Witch's Silk Maroon", "hex": "#4A148C", "rgb": "74, 20, 140"},
			{"id": 96, "name": "Jewels of the Waste", "hex": "#00E676", "rgb": "0, 230, 118"},
			{"id": 97, "name": "Pouch Magic Dust", "hex": "#651FFF", "rgb": "101, 31, 255"},
		],
	},
	{
		"title": "Passion & Palace",
		"colors": [
			{"id": 98, "name": "Red-Faced Exhaustion", "hex": "#FF5252", "rgb": "255, 82, 82"},
			{"id": 99, "name": "Palace Sedan Chair Silk", "hex": "#D81B60", "rgb": "216, 27, 96"},
			{"id": 100, "name": "Stolen Heart Glow", "hex": "#FF1744", "rgb": "255, 23, 68"},
		],
	},
]


static func color_from_entry(entry: Dictionary) -> Color:
	return Color.html(entry.get("hex", "#FFFFFF"))


static func entry_tooltip(entry: Dictionary) -> String:
	return "#%d  %s\n%s  RGB %s" % [
		int(entry.get("id", 0)),
		str(entry.get("name", "")),
		str(entry.get("hex", "")),
		str(entry.get("rgb", "")),
	]
