class_name MiscColorCatalog
extends RefCounted

## Howl's Moving Castle–inspired reference palette (100 colors).

const SWATCH_COLUMNS := 10

const SECTIONS: Array[Dictionary] = [
	{
		"title": "Calcifer's Hearth",
		"subtitle": "Fiery oranges, reds, and sulphur",
		"colors": [
			{"id": 1, "name": "Calcifer Core Blue", "hex": "#7BB4E3", "rgb": "123, 180, 227"},
			{"id": 2, "name": "Tearful Blue Spark", "hex": "#A3D5FF", "rgb": "163, 213, 255"},
			{"id": 3, "name": "Magic Sulphur Flame", "hex": "#FFF59D", "rgb": "255, 245, 157"},
			{"id": 4, "name": "Hungry Orange-Yellow", "hex": "#FFD54F", "rgb": "255, 213, 79"},
			{"id": 5, "name": "Bright Flame Orange", "hex": "#FF9100", "rgb": "255, 145, 0"},
			{"id": 6, "name": "Dancing Hearth Amber", "hex": "#FF6D00", "rgb": "255, 109, 0"},
			{"id": 7, "name": "Crackling Ember Red", "hex": "#E65100", "rgb": "230, 81, 0"},
			{"id": 8, "name": "Calcifer Crimson", "hex": "#DD2C00", "rgb": "221, 44, 0"},
			{"id": 9, "name": "Fire Demon Scarlet", "hex": "#B71C1C", "rgb": "183, 28, 28"},
			{"id": 10, "name": "Star-Fall Indigo", "hex": "#1A237E", "rgb": "26, 35, 126"},
			{"id": 11, "name": "Smoldering Log Maroon", "hex": "#4A148C", "rgb": "74, 20, 140"},
			{"id": 12, "name": "Ash Charcoal", "hex": "#37474F", "rgb": "55, 71, 79"},
			{"id": 13, "name": "Hearth Soot", "hex": "#212121", "rgb": "33, 33, 33"},
			{"id": 14, "name": "Burnt Oak Brown", "hex": "#3E2723", "rgb": "62, 39, 35"},
		],
	},
	{
		"title": "Sophie's Journey",
		"subtitle": "Hats, aprons, and silver hair",
		"colors": [
			{"id": 15, "name": "Sophie's Apron Blue", "hex": "#4B779A", "rgb": "75, 119, 154"},
			{"id": 16, "name": "Faded Dress Denim", "hex": "#607D8B", "rgb": "96, 125, 139"},
			{"id": 17, "name": "Diligent Straw Hat", "hex": "#E0C097", "rgb": "224, 192, 151"},
			{"id": 18, "name": "Hat Shop Velvet Ribbon", "hex": "#880E4F", "rgb": "136, 14, 79"},
			{"id": 19, "name": "Market Day Cherry Red", "hex": "#AD1457", "rgb": "173, 20, 87"},
			{"id": 20, "name": "Old Sophie Shawl", "hex": "#D7CCC8", "rgb": "215, 204, 200"},
			{"id": 21, "name": "Star-Struck Silver Hair", "hex": "#CFD8DC", "rgb": "207, 216, 220"},
			{"id": 24, "name": "Comfy Cardigan Knit", "hex": "#BCAAA4", "rgb": "188, 170, 164"},
			{"id": 25, "name": "Sweet Pastry Cream", "hex": "#FFF8E1", "rgb": "255, 248, 225"},
			{"id": 26, "name": "Teatime Steaming Mug", "hex": "#A1887F", "rgb": "161, 136, 127"},
			{"id": 27, "name": "Wandering Cane Ash", "hex": "#78909C", "rgb": "120, 144, 156"},
			{"id": 28, "name": "Old Age Wisdom Grey", "hex": "#9E9E9E", "rgb": "158, 158, 158"},
		],
	},
	{
		"title": "Howl's Vanity",
		"subtitle": "Jeweled pinks, golds, and slime green",
		"colors": [
			{"id": 29, "name": "Wizard's Diamond Pink", "hex": "#FF8A80", "rgb": "255, 138, 128"},
			{"id": 30, "name": "Romantic Satin Rose", "hex": "#FF5252", "rgb": "255, 82, 82"},
			{"id": 31, "name": "Howl's Coat Turquoise", "hex": "#4DB6AC", "rgb": "77, 182, 172"},
			{"id": 32, "name": "Royal Seafoam Silk", "hex": "#009688", "rgb": "0, 150, 136"},
			{"id": 33, "name": "Pendant Emerald", "hex": "#00C853", "rgb": "0, 200, 83"},
			{"id": 34, "name": "Magic Amulet Ruby", "hex": "#D50000", "rgb": "213, 0, 0"},
			{"id": 35, "name": "Vanity Blonde", "hex": "#FFF176", "rgb": "255, 241, 118"},
			{"id": 38, "name": "Dark Curse Shadow", "hex": "#121212", "rgb": "18, 18, 18"},
			{"id": 39, "name": "Despair Slime Green", "hex": "#7CB342", "rgb": "124, 179, 66"},
			{"id": 40, "name": "Tantrum Goo Olive", "hex": "#558B2F", "rgb": "85, 139, 47"},
			{"id": 41, "name": "Ruined Hair Ginger", "hex": "#D84315", "rgb": "216, 67, 21"},
			{"id": 42, "name": "Bathhouse Tiled Mint", "hex": "#E0F2F1", "rgb": "224, 242, 241"},
		],
	},
	{
		"title": "The Moving Castle",
		"subtitle": "Rusty iron, gears, and steampunk moss",
		"colors": [
			{"id": 43, "name": "Scrap Metal Iron", "hex": "#455A64", "rgb": "69, 90, 100"},
			{"id": 44, "name": "Rusty Sheet Metal", "hex": "#A73A24", "rgb": "167, 58, 36"},
			{"id": 45, "name": "Heavy Iron Gear", "hex": "#263238", "rgb": "38, 50, 56"},
			{"id": 46, "name": "Castle Turret Copper", "hex": "#B26A4A", "rgb": "178, 106, 74"},
			{"id": 48, "name": "Turret Shingle Teal", "hex": "#2E7D32", "rgb": "46, 125, 50"},
			{"id": 49, "name": "Steampunk Rivet Gold", "hex": "#C5A059", "rgb": "197, 160, 89"},
			{"id": 50, "name": "Overgrown Wall Moss", "hex": "#33691E", "rgb": "51, 105, 30"},
			{"id": 51, "name": "Front Door Dial Red", "hex": "#C62828", "rgb": "198, 40, 40"},
			{"id": 52, "name": "Front Door Dial Blue", "hex": "#1565C0", "rgb": "21, 101, 192"},
			{"id": 54, "name": "Front Door Dial Black", "hex": "#0D47A1", "rgb": "13, 71, 161"},
			{"id": 55, "name": "Timber Beams", "hex": "#4E342E", "rgb": "78, 52, 46"},
			{"id": 56, "name": "Squeaking Floorboard", "hex": "#8D6E63", "rgb": "141, 110, 99"},
		],
	},
	{
		"title": "Secret Meadow & Waste Lands",
		"subtitle": "Wildflowers and scorched earth",
		"colors": [
			{"id": 57, "name": "Alpine Meadow Grass", "hex": "#66BB6A", "rgb": "102, 187, 106"},
			{"id": 60, "name": "Secret Garden Aster", "hex": "#BA68C8", "rgb": "186, 104, 200"},
			{"id": 61, "name": "Valley Orchid Violet", "hex": "#AB47BC", "rgb": "171, 71, 188"},
			{"id": 62, "name": "Buttercup Yellow", "hex": "#FFEE58", "rgb": "255, 238, 88"},
			{"id": 63, "name": "Popping Poppy Red", "hex": "#EF5350", "rgb": "239, 83, 80"},
			{"id": 64, "name": "Fluffy Sheep Wool", "hex": "#FFF9C4", "rgb": "255, 249, 196"},
			{"id": 65, "name": "Waste Land Mud", "hex": "#5D4037", "rgb": "93, 64, 55"},
			{"id": 68, "name": "Magic Fog Lavender", "hex": "#E1BEE7", "rgb": "225, 190, 231"},
			{"id": 69, "name": "Evening Ridge Shadow", "hex": "#311B92", "rgb": "49, 27, 146"},
			{"id": 70, "name": "Puffy Summer Cloud", "hex": "#FFFFFF", "rgb": "255, 255, 255"},
		],
	},
	{
		"title": "Kingsbury and War",
		"subtitle": "Royal gold, navy, and burning cities",
		"colors": [
			{"id": 71, "name": "Palace Gate Gold", "hex": "#FFD700", "rgb": "255, 215, 0"},
			{"id": 72, "name": "Royal Guard Crimson", "hex": "#990000", "rgb": "153, 0, 0"},
			{"id": 73, "name": "Madam Suliman's Emerald", "hex": "#004D40", "rgb": "0, 77, 64"},
			{"id": 74, "name": "Grand Courtyard Marble", "hex": "#F5F5DC", "rgb": "245, 245, 220"},
			{"id": 77, "name": "Incendiary Sky Red", "hex": "#FF3D00", "rgb": "255, 61, 0"},
			{"id": 81, "name": "Signal Flare Violet", "hex": "#AA00FF", "rgb": "170, 0, 255"},
			{"id": 83, "name": "City Brick Terracotta", "hex": "#BF360C", "rgb": "191, 54, 12"},
		],
	},
	{
		"title": "Supporting Cast",
		"subtitle": "Markl, Turnip Head, Heen, and the Witch",
		"colors": [
			{"id": 85, "name": "Markl's Cloak Sage", "hex": "#81C784", "rgb": "129, 199, 132"},
			{"id": 90, "name": "Turnip Trousers Plaid", "hex": "#E0E0E0", "rgb": "224, 224, 224"},
			{"id": 96, "name": "Jewels of the Waste", "hex": "#00E676", "rgb": "0, 230, 118"},
			{"id": 97, "name": "Pouch Magic Dust", "hex": "#651FFF", "rgb": "101, 31, 255"},
			{"id": 99, "name": "Palace Sedan Chair Silk", "hex": "#D81B60", "rgb": "216, 27, 96"},
			{"id": 100, "name": "Stolen Heart Glow", "hex": "#FF1744", "rgb": "255, 23, 68"},
		],
	},
	{
		"title": "Palette Accents",
		"subtitle": "Extra bright greens and muted yellows, purples, and pinks",
		"colors": [
			{"id": 101, "name": "Meadow Spark Green", "hex": "#76FF03", "rgb": "118, 255, 3"},
			{"id": 103, "name": "Flying Garden Glow", "hex": "#69F0AE", "rgb": "105, 240, 174"},
			{"id": 104, "name": "Garden Gate Ivy", "hex": "#00E5A0", "rgb": "0, 229, 160"},
			{"id": 105, "name": "Wind-Swept Clover", "hex": "#39FF14", "rgb": "57, 255, 20"},
			{"id": 106, "name": "Morning Dew Leaf", "hex": "#1DE9B6", "rgb": "29, 233, 182"},
			{"id": 107, "name": "Hayloft Straw", "hex": "#C9B458", "rgb": "201, 180, 88"},
			{"id": 110, "name": "Wilted Aster Purple", "hex": "#6A5A7B", "rgb": "106, 90, 123"},
			{"id": 112, "name": "Faded Velvet Plum", "hex": "#4E3A54", "rgb": "78, 58, 84"},
			{"id": 113, "name": "Blushing Tea Rose", "hex": "#C9A9A6", "rgb": "201, 169, 166"},
			{"id": 115, "name": "Dusty Petal Pink", "hex": "#BC8F8F", "rgb": "188, 143, 143"},
			{"id": 116, "name": "Coral Reef Spark", "hex": "#FF6E40", "rgb": "255, 110, 64"},
			{"id": 117, "name": "Sapphire Sky Flash", "hex": "#448AFF", "rgb": "68, 138, 255"},
			{"id": 118, "name": "Citrus Zest Burst", "hex": "#FFEA00", "rgb": "255, 234, 0"},
			{"id": 119, "name": "Magenta Firefly", "hex": "#F50057", "rgb": "245, 0, 87"},
			{"id": 120, "name": "Tropical Lagoon", "hex": "#00B8D4", "rgb": "0, 184, 212"},
			{"id": 121, "name": "Spring Bud Neon", "hex": "#64DD17", "rgb": "100, 221, 23"},
			{"id": 122, "name": "Sunset Magenta", "hex": "#FF4081", "rgb": "255, 64, 129"},
			{"id": 123, "name": "Mossy Stone Green", "hex": "#5D6B5A", "rgb": "93, 107, 90"},
			{"id": 124, "name": "Weathered Brass", "hex": "#8C7A56", "rgb": "140, 122, 86"},
			{"id": 128, "name": "Old Letter Parchment", "hex": "#BFB59A", "rgb": "191, 181, 154"},
			{"id": 129, "name": "Dried Lilac Mist", "hex": "#8E7C96", "rgb": "142, 124, 150"},
			{"id": 131, "name": "Honeyed Café Skin", "hex": "#C49A6C", "rgb": "196, 154, 108"},
			{"id": 132, "name": "Soft Mocha Latte", "hex": "#A67B5B", "rgb": "166, 123, 91"},
			{"id": 133, "name": "Butterscotch Cream", "hex": "#D4A574", "rgb": "212, 165, 116"},
			{"id": 134, "name": "Toasted Almond", "hex": "#B8956A", "rgb": "184, 149, 106"},
			{"id": 136, "name": "Warm Biscuit Beige", "hex": "#D9C4A8", "rgb": "217, 196, 168"},
			{"id": 137, "name": "Roasted Pecan Skin", "hex": "#8F6A4F", "rgb": "143, 106, 79"},
		],
	},
]


static func all_colors() -> Array[Dictionary]:
	var bright := bright_colors()
	var muted := muted_colors()
	bright.append_array(muted)
	return bright


static func bright_colors() -> Array[Dictionary]:
	return _sorted_palette(_collect_colors(false))


static func muted_colors() -> Array[Dictionary]:
	return _sorted_palette(_collect_colors(true))


static func _collect_colors(want_muted: bool) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for section: Dictionary in SECTIONS:
		for entry_variant in section.get("colors", []):
			if entry_variant is not Dictionary:
				continue
			var entry: Dictionary = entry_variant
			if _is_muted(entry) == want_muted:
				entries.append(entry)
	return entries


static func _sorted_palette(entries: Array[Dictionary]) -> Array[Dictionary]:
	var sorted := entries.duplicate()
	sorted.sort_custom(_compare_green_blue)
	return sorted


static func _compare_green_blue(a: Dictionary, b: Dictionary) -> bool:
	var group_a := _green_blue_group(color_from_entry(a))
	var group_b := _green_blue_group(color_from_entry(b))
	if group_a != group_b:
		return group_a < group_b
	return _compare_lightness_then_hue(a, b)


static func _compare_lightness_then_hue(a: Dictionary, b: Dictionary) -> bool:
	var color_a := color_from_entry(a)
	var color_b := color_from_entry(b)
	if not is_equal_approx(color_a.v, color_b.v):
		return color_a.v > color_b.v
	return _hue_sort_key(a) < _hue_sort_key(b)


static func _hue_sort_key(entry: Dictionary) -> int:
	var color := color_from_entry(entry)
	if color.s < 0.14:
		return int(color.v * 10000.0)
	return int(color.h * 10000.0) + int(color.s * 100.0)


static func _normalized_hue(hue: float) -> float:
	return hue - floor(hue)


static func _green_blue_group(color: Color) -> int:
	if color.s < 0.14:
		return 0
	var hue := _normalized_hue(color.h)
	if hue < 0.08 or hue >= 0.94:
		return 1
	if hue < 0.16:
		return 2
	if hue < 0.24:
		return 3
	if hue < 0.50:
		return 4
	if hue < 0.72:
		return 5
	if hue < 0.84:
		return 6
	return 7


static func _is_muted(entry: Dictionary) -> bool:
	var color := color_from_entry(entry)
	var saturation := color.s
	var value := color.v

	if value >= 0.88 and saturation < 0.18:
		return false
	if saturation < 0.40:
		return true
	if value < 0.40:
		return true
	return saturation * value < 0.45


static func color_count() -> int:
	var total := 0
	for section: Dictionary in SECTIONS:
		total += (section.get("colors", []) as Array).size()
	return total


static func color_from_entry(entry: Dictionary) -> Color:
	return Color.html(entry.get("hex", "#FFFFFF"))


static func entry_tooltip(entry: Dictionary) -> String:
	return "#%d  %s\n%s  RGB %s" % [
		int(entry.get("id", 0)),
		str(entry.get("name", "")),
		str(entry.get("hex", "")),
		str(entry.get("rgb", "")),
	]
