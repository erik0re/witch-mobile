class_name GuideCatalog
extends RefCounted
## Pages for the home-menu guide. Topics follow renown: a locked place has
## no table-of-contents row.


static func topics_for(renown_level: int) -> Array[Dictionary]:
	var pinned: Array[Dictionary] = [
		{"id": "plants", "title": "Plants", "unlock": ""},
		{"id": "stones", "title": "Stones", "unlock": ""},
		{"id": "recipes", "title": "Recipes", "unlock": ""},
		{"id": "achievements", "title": "Achievements", "unlock": ""},
	]
	var all: Array[Dictionary] = [
		{"id": "apiary", "title": "Ranch", "unlock": "apiary"},
		{"id": "buffs", "title": "Buffs", "unlock": ""},
		{"id": "farming", "title": "Farming", "unlock": "farm"},
		{"id": "foraging", "title": "Foraging", "unlock": ""},
		{"id": "minigames", "title": "Mini games", "unlock": ""},
		{"id": "mining", "title": "Mining", "unlock": "mining"},
		{"id": "spells", "title": "Spells", "unlock": ""},
		{"id": "workshop", "title": "Workshop", "unlock": "workshop"},
	]
	var open: Array[Dictionary] = []
	for topic in all:
		if _unlocked(str(topic["unlock"]), renown_level):
			open.append(topic)
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["title"]) < str(b["title"])
	)
	pinned.append_array(open)
	return pinned


static func topic_body(id: String) -> String:
	match id:
		"foraging":
			return (
				"Send a pet into the forest. It comes in at the entrance and walks to the nearest plant, gathering whatever grows at your forage level, one plant at a time. "
				+ "Higher levels add new herbs. Every five levels, one stone can turn up as well: "
				+ "salt, then quartz, agate, and so on through obsidian. "
				+ "You can gather alongside your pet. What you pick up goes straight into your bag. "
				+ "A second pet slot opens at renown 10, and a third at renown 20. Buy each one from Upgrades for 1000 gold, then add the pet from the Pets list. Send home on that list sends a pet home."
			)
		"mining":
			return (
				"Mining opens at renown 25. Each renown level after that opens the next mine. "
				+ "Your pet comes in at the top of the mine, digs the nearest find, then the next, one at a time, and leaves at the bottom. "
				+ "Common ores show up first; rarer metals wait in the deeper levels. "
				+ "A fossil can also turn up, and which fossil it is changes every five levels. "
				+ "The second and third pet slots open with mining, at renown 25. Buy each one from Upgrades for 1000 gold, then add the pet from the Pets list. Send home on that list sends a pet home."
			)
		"farming":
			return (
				"Farming opens at renown 2. Buy plots, choose a seed for each one, and your pet plants, waters, and harvests them. "
				+ "A crop has to be watered or it dries out. Once it is ripe it waits until someone picks it. "
				+ "Seeds come from foraging. A harvest can drop another seed. "
				+ "A second pet slot opens at renown 10, and a third at renown 20. Buy each one from Upgrades for 1000 gold, then add the pet in Edit Mode. Removing a pet there sends it home."
			)
		"workshop":
			return "Each unlocked workshop table turns gathered ingredients into the recipes listed under it. The smelting table melts metal ore into ingots, and the jewelry table shapes those ingots. A second pet slot opens at renown 10, and a third at renown 20. Buy each one from Upgrades for 1000 gold, then add the pet in Edit Mode. Removing a pet there sends it home."
		"apiary":
			return (
				"The ranch opens at renown 6 with one beehive. "
				+ "Chickens can be bought at renown 8, and cows at renown 15. Buy more animals from Upgrades for 1000 gold each, until all %d spots on the grid are full. " % RanchCatalog.MAX_ANIMALS
				+ "Your pet tends each animal, waits, then comes back. A quarter of the time there is something to collect: "
				+ "a beehive makes honey or wax, a chicken lays an egg, and a cow gives milk."
			)
		"buffs":
			return buffs_text()
		"spells":
			return spells_text()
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


static func spells_text() -> String:
	var text := (
		"The Spells room is open from the start. Tap any floor circle to open the same cast menu. "
		+ "Each square's ingredient appears on its matching circle. "
		+ "A cast uses five different ingredients of one type. "
		+ "Each ingredient adds seconds from the level where the game first offers it: "
		+ "a forage or mine level, or the candle or incense level. "
		+ "A common item adds little time. A rare one adds a lot. "
		+ "The menu shows the benefit and the total seconds before you cast. "
		+ "Only one spell runs at a time. While it is casting, all five circles glow and slowly change color. "
		+ "A spell and a summoning-circle buff of the same kind stay at 2×. "
		+ "Set a count to cast the same spell that many times. "
		+ "If an ingredient runs out, the order waits and the menu status says Waiting for ingredients, then continues when the ingredients are back."
	)
	for id in SpellCatalog.TYPES:
		text += "\n\n%s\nUses %s. %s." % [
			SpellCatalog.title_of(id),
			SpellCatalog.type_label(id),
			SpellCatalog.benefit_of(id),
		]
	text += "\n\nEach ingredient adds %d seconds, plus %d seconds for each level of its rarity." % [
		SpellCatalog.BASE_SECONDS,
		SpellCatalog.SECONDS_PER_LEVEL,
	]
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
		{"id": "wish_maker", "title": "Wish Maker", "theme": "wish_maker"},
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
	if theme == "wish_maker":
		return (
			"Sun, moon, and planet ride the rope. Tap one and it falls into the black hole, keeping the speed it had on the rope. "
			+ "A slow body falls straighter. A fast one arcs up or down, so let it go early. "
			+ "A bigger body is caught as soon as its center reaches the hole, and the hole flashes white. "
			+ "Every two wishes that make it off the screen take one tick off chaos. "
			+ "Small bodies add 1 goo, medium 3, large 5. Each bar holds 10. "
			+ "Goo past 10, and any body that misses the hole, fills chaos. Chaos at 10 ends the run. "
			+ "The order names the next wish. A small wish needs 3 of one goo, a medium wish needs 8 of one or 3 each of two, "
			+ "and a large wish needs 3 of each. Wishes leave the little portal one at a time, and the portal flashes white for each one. "
			+ "A wish scores 10, 25, or 50 once it leaves the right side. "
			+ "A darking pops up somewhere along the lower rope and waits. Tap it before it grabs a wish. "
			+ "They can show up with no wish out, and they show up more often while one is hanging. "
			+ "If it grabs the wish, it carries it back down. Gold is a tenth of the score."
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
