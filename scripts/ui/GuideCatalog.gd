class_name GuideCatalog
extends RefCounted
## Pages for the home-menu guide. Topics follow renown: a locked place has
## no table-of-contents row.


static func topics_for(renown_level: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = [
		{"id": "apiary", "title": "Ranch", "unlock": "apiary"},
		{"id": "buffs", "title": "Buffs", "unlock": ""},
		{"id": "farming", "title": "Farming", "unlock": "farm"},
		{"id": "foraging", "title": "Foraging", "unlock": ""},
		{"id": "minigames", "title": "Mini games", "unlock": ""},
		{"id": "mining", "title": "Mining", "unlock": "mining"},
		{"id": "workshop", "title": "Workshop", "unlock": "workshop"},
	]
	var open: Array[Dictionary] = []
	for topic in all:
		if _unlocked(str(topic["unlock"]), renown_level):
			open.append(topic)
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["title"]) < str(b["title"])
	)
	return open


static func topic_body(id: String) -> String:
	match id:
		"foraging":
			return (
				"Send a pet into the forest and it walks the path, gathering whatever grows at your forage level. "
				+ "Higher levels add new herbs. Every five levels, one stone can turn up as well: "
				+ "salt, then quartz, agate, and so on through obsidian. "
				+ "You can gather alongside your pet. What you pick up goes straight into your bag."
			)
		"mining":
			return (
				"Mining opens at renown 15. Each renown level after that opens the next mine. "
				+ "Your pet walks a path from the top of the mine to the bottom and digs one find at a time. "
				+ "Common ores show up first; rarer metals wait in the deeper levels. "
				+ "A fossil can also turn up, and which fossil it is changes every five levels."
			)
		"farming":
			return (
				"Farming opens at renown 2. Buy plots, choose a seed for each one, and your pet plants, waters, and harvests them. "
				+ "A crop has to be watered or it dries out. Once it is ripe it waits until someone picks it. "
				+ "Seeds come from foraging. A harvest can drop another seed."
			)
		"workshop":
			return (
				"The workshop opens at renown 3, with drying racks. "
				+ "Teas open at renown 4, candles at 6, and spell jars at 7. "
				+ "Tick the recipes you want and your pet hangs herbs, brews bottles, pours candles, and seals jars when the ingredients are in your bag. "
				+ "Each station can be bought more than once."
			)
		"apiary":
			return (
				"The ranch opens at renown 5 with one beehive. "
				+ "Buy more beehives and chickens from the up arrow for 1000 gold each, until all %d spots on the grid are full. " % RanchCatalog.MAX_ANIMALS
				+ "Your pet tends each animal, waits, then comes back. A quarter of the time there is something to collect: "
				+ "a beehive makes honey or wax, and a chicken lays an egg."
			)
		"buffs":
			return buffs_text()
		"minigames":
			return "Pick a game to read how it plays."
		_:
			return ""


static func buffs_text() -> String:
	var text := (
		"Place one summoning circle in your home forest and it starts to charge. "
		+ "The bar in the middle fills over 10 minutes. When it fills, a random buff runs for 1 minute "
		+ "and the bar starts over. The next charge keeps going while a buff is still counting down, "
		+ "so more than one buff can be active together. Each one is listed on the left of the screen. "
		+ "The fashion store never runs out of circles; extra ones are only decoration. "
		+ "Taking every circle away stops the charge and ends the buffs."
	)
	if not GameState.has_summoning_circle():
		text += "\n\nNo summoning circle is placed right now."
	else:
		var now := Time.get_unix_time_from_system()
		var left := int(ceili(GameState.circle_charge_left(now)))
		text += "\n\nCharging. The next buff is in %d:%02d." % [int(float(left) / 60.0), left % 60]
		var names: PackedStringArray = PackedStringArray()
		for entry in GameState.circle_active_buffs(now):
			names.append(CircleBuffs.title_of(str(entry.get("id", ""))))
		if names.is_empty():
			text += "\n\nNo buff is active right now."
		else:
			text += "\n\nActive now: %s." % ", ".join(names)
	for id in CircleBuffs.ids():
		text += "\n\n%s\n%s" % [CircleBuffs.title_of(id), CircleBuffs.description_of(id)]
	return text


static func games() -> Array[Dictionary]:
	return [
		{"id": "wolf", "title": "Wolf", "theme": "wolf"},
		{"id": "broom", "title": "Broom", "theme": "broom"},
		{"id": "spells", "title": "Spells", "theme": "spell"},
		{"id": "wings", "title": "Witchy Wings", "theme": "wings"},
		{"id": "pipes", "title": "Pipes", "theme": "potion_pipes"},
		{"id": "jelly", "title": "Jelly Blobs of Doom", "theme": "jelly"},
		{"id": "magic_pop", "title": "Magic Pop", "theme": "magic_pop"},
		{"id": "poker", "title": "Poker", "theme": ""},
		{"id": "battleship", "title": "Battle Ship", "theme": ""},
	]


static func game_body(theme: String) -> String:
	if theme.is_empty():
		return "This game isn't playable yet."
	if theme == "wings":
		return (
			"Hold to dive and release to soar. Tap to start. "
			+ "Stay between the hills and fly as far as you can. Your best distance is saved."
		)
	if theme == "jelly":
		return (
			"Touch and hold to make your darking slide toward your finger. It keeps sliding after you let go, "
			+ "and it wraps around the edges of the screen. Eat jelly smaller than you to grow and score; "
			+ "bigger jelly ends the run. Eat a yellow jelly to win."
		)
	if theme == "magic_pop":
		return (
			"Hold your finger down and the wizard walks under it. Let go to cast a spell straight up. One spell flies at a time. "
			+ "A ball you hit splits into two smaller balls, and the smallest ones pop. "
			+ "A new ball drops in every few seconds. If any ball touches you, the run ends."
		)
	var parts: PackedStringArray = PackedStringArray()
	for entry in MiniGameEncyclopediaData.entries_for_theme(theme):
		parts.append(str(entry["title"]) + "\n" + str(entry["body"]))
	return "\n\n".join(parts)


static func _unlocked(unlock: String, renown_level: int) -> bool:
	match unlock:
		"farm":
			return RenownUnlocks.farm_unlocked(renown_level)
		"workshop":
			return RenownUnlocks.drying_unlocked(renown_level)
		"apiary":
			return RenownUnlocks.apiary_unlocked(renown_level)
		"mining":
			return RenownUnlocks.mining_unlocked(renown_level)
		_:
			return true
