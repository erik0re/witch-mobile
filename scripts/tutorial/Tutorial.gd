class_name Tutorial
extends RefCounted
## Tutorials: ordered tracks of steps, each a popup to read or a thing to tap.
## The main track is the new-player tutorial. The others start when renown
## unlocks a place or workshop station (unlock_level); a track that comes up
## while another is running waits in GameState.tutorial_queue.
## GameState.tutorial_step holds the current step ("" when none is running).
## TutorialGuide (one per hub) shows the popups and makes the next tap glow.

## --- Main (new player) ----------------------------------------------------------

const WELCOME := "welcome"
const ADOPT_INTRO := "adopt_intro"
const ADOPT := "adopt"
const FORAGE_INTRO := "forage_intro"
const CHOOSE_PET := "choose_pet"
## The first path appears: pause and explain the gather radius and holding.
const FIRST_PATH := "first_path"
## Still paused; one plant glows until the player holds it.
const HOLD_PLANT := "hold_plant"
## Waiting for the first harvest, by the player or the pet.
const FIRST_ITEM := "first_item"
const SHOP_INTRO := "shop_intro"
const GOLD := "gold"
const RENOWN := "renown"
## Put something on a table: the table, then its + square, then the list's top item.
const SELL := "sell"
const SELL_INFO := "sell_info"
## Choose a pet to run the shop: "Choose a pet", then the pet in the list.
const SHOPKEEPER := "shopkeeper"
const SHOP_UPGRADES := "shop_upgrades"
## The upgrades panel is open; waiting for the player to close it.
const UPGRADES_VIEW := "upgrades_view"
const REQUESTS := "requests"
const HOME_INTRO := "home_intro"
## Buy the free stump in the fashion store.
const FASHION_BUY := "fashion_buy"
## Place the stump from the Inventory list.
const STUMP := "stump"
const HOTBAR_INTRO := "hotbar_intro"
const EDIT_HOTBAR := "edit_hotbar"
## Edit Hotbar is choosing; waiting for it to finish or the menu to close.
const HOTBAR_CHOOSE := "hotbar_choose"
const FINAL := "final"

## --- Unlocks ----------------------------------------------------------------------
## Each: an intro popup in the new place, a pet for the job (skipped when one is
## already working there), then the place's first action.

const FARM_INTRO := "farm_intro"
const FARM_PET := "farm_pet"
## A plot, its + square, then the seed list's top row.
const FARM_PLANT := "farm_plant"
const FARM_INFO := "farm_info"

const WORKSHOP_INTRO := "workshop_intro"
const WORKSHOP_PET := "workshop_pet"
## A table of the station, its + square, then the recipe list's top row.
const DRY_ASSIGN := "dry_assign"
const DRY_INFO := "dry_info"
const TINCTURE_INTRO := "tincture_intro"
const TINCTURE_PET := "tincture_pet"
const TINCTURE_ASSIGN := "tincture_assign"
const CANDLE_INTRO := "candle_intro"
const CANDLE_PET := "candle_pet"
const CANDLE_ASSIGN := "candle_assign"
const JAR_INTRO := "jar_intro"
const JAR_PET := "jar_pet"
const JAR_ASSIGN := "jar_assign"

const RANCH_INTRO := "ranch_intro"
const RANCH_PET := "ranch_pet"
## The upgrades arrow; its panel is where animals are bought.
const RANCH_UPGRADES := "ranch_upgrades"
const RANCH_INFO := "ranch_info"

const MINE_INTRO := "mine_intro"
const MINE_PET := "mine_pet"
## The Levels drop-up's header.
const MINE_LEVELS := "mine_levels"
const MINE_LEVELS_INFO := "mine_levels_info"

## --- Tracks -----------------------------------------------------------------------

const MAIN := "main"
const FARM := "farm"
const WORKSHOP := "workshop"
const TINCTURES := "tinctures"
const CANDLES := "candles"
const JARS := "jars"
const RANCH := "ranch"
const MINING := "mining"

const FIRST_STEP := WELCOME
const TRACKS := {
	MAIN: [
		WELCOME, ADOPT_INTRO, ADOPT, FORAGE_INTRO, CHOOSE_PET, FIRST_PATH,
		HOLD_PLANT, FIRST_ITEM, SHOP_INTRO, GOLD, RENOWN, SELL, SELL_INFO,
		SHOPKEEPER, SHOP_UPGRADES, UPGRADES_VIEW, REQUESTS, HOME_INTRO, FASHION_BUY, STUMP,
		HOTBAR_INTRO, EDIT_HOTBAR, HOTBAR_CHOOSE, FINAL,
	],
	FARM: [FARM_INTRO, FARM_PET, FARM_PLANT, FARM_INFO],
	WORKSHOP: [WORKSHOP_INTRO, WORKSHOP_PET, DRY_ASSIGN, DRY_INFO],
	TINCTURES: [TINCTURE_INTRO, TINCTURE_PET, TINCTURE_ASSIGN],
	CANDLES: [CANDLE_INTRO, CANDLE_PET, CANDLE_ASSIGN],
	JARS: [JAR_INTRO, JAR_PET, JAR_ASSIGN],
	RANCH: [RANCH_INTRO, RANCH_PET, RANCH_UPGRADES, RANCH_INFO],
	MINING: [MINE_INTRO, MINE_PET, MINE_LEVELS, MINE_LEVELS_INFO],
}

## Steps that are just a popup, shown as soon as the player is in the step's place.
const POPUP_STEPS: Array[String] = [
	WELCOME, ADOPT_INTRO, FORAGE_INTRO, SHOP_INTRO, SELL_INFO, REQUESTS,
	HOME_INTRO, HOTBAR_INTRO, FINAL,
	FARM_INTRO, FARM_INFO, WORKSHOP_INTRO, DRY_INFO, TINCTURE_INTRO,
	CANDLE_INTRO, JAR_INTRO, RANCH_INTRO, RANCH_INFO, MINE_INTRO, MINE_LEVELS_INFO,
]

## Choose a pet for the job here (PetJobHubBase points at "Choose a pet" and
## moves on once a pet has the job).
const PET_STEPS: Array[String] = [
	CHOOSE_PET, SHOPKEEPER, FARM_PET, WORKSHOP_PET, TINCTURE_PET, CANDLE_PET,
	JAR_PET, RANCH_PET, MINE_PET,
]

## Workshop station each assign step sets up.
const ASSIGN_KINDS := {
	DRY_ASSIGN: "dry",
	TINCTURE_ASSIGN: "tincture",
	CANDLE_ASSIGN: "candle",
	JAR_ASSIGN: "jar",
}

## Home-menu button each step happens at: a place (a screen) or a menu page.
## Anywhere else, the hotbar's home button and then that menu button glow to
## lead the player there. Steps not listed happen on any screen.
const PLACES := {
	ADOPT_INTRO: HomeButtonCatalog.PET_ADOPTION,
	ADOPT: HomeButtonCatalog.PET_ADOPTION,
	CHOOSE_PET: HomeButtonCatalog.FORAGING,
	FIRST_PATH: HomeButtonCatalog.FORAGING,
	HOLD_PLANT: HomeButtonCatalog.FORAGING,
	FIRST_ITEM: HomeButtonCatalog.FORAGING,
	SHOP_INTRO: HomeButtonCatalog.SHOP,
	GOLD: HomeButtonCatalog.SHOP,
	RENOWN: HomeButtonCatalog.SHOP,
	SELL: HomeButtonCatalog.SHOP,
	SELL_INFO: HomeButtonCatalog.SHOP,
	SHOPKEEPER: HomeButtonCatalog.SHOP,
	SHOP_UPGRADES: HomeButtonCatalog.SHOP,
	UPGRADES_VIEW: HomeButtonCatalog.SHOP,
	REQUESTS: HomeButtonCatalog.REQUESTS,
	HOME_INTRO: HomeButtonCatalog.GO_HOME,
	FASHION_BUY: HomeButtonCatalog.FASHION,
	STUMP: HomeButtonCatalog.GO_HOME,
	EDIT_HOTBAR: HomeButtonCatalog.EDIT_HOTBAR,
	FARM_INTRO: HomeButtonCatalog.FARM,
	FARM_PET: HomeButtonCatalog.FARM,
	FARM_PLANT: HomeButtonCatalog.FARM,
	FARM_INFO: HomeButtonCatalog.FARM,
	WORKSHOP_INTRO: HomeButtonCatalog.WORKSHOP,
	WORKSHOP_PET: HomeButtonCatalog.WORKSHOP,
	DRY_ASSIGN: HomeButtonCatalog.WORKSHOP,
	DRY_INFO: HomeButtonCatalog.WORKSHOP,
	TINCTURE_INTRO: HomeButtonCatalog.WORKSHOP,
	TINCTURE_PET: HomeButtonCatalog.WORKSHOP,
	TINCTURE_ASSIGN: HomeButtonCatalog.WORKSHOP,
	CANDLE_INTRO: HomeButtonCatalog.WORKSHOP,
	CANDLE_PET: HomeButtonCatalog.WORKSHOP,
	CANDLE_ASSIGN: HomeButtonCatalog.WORKSHOP,
	JAR_INTRO: HomeButtonCatalog.WORKSHOP,
	JAR_PET: HomeButtonCatalog.WORKSHOP,
	JAR_ASSIGN: HomeButtonCatalog.WORKSHOP,
	RANCH_INTRO: HomeButtonCatalog.APIARY,
	RANCH_PET: HomeButtonCatalog.APIARY,
	RANCH_UPGRADES: HomeButtonCatalog.APIARY,
	RANCH_INFO: HomeButtonCatalog.APIARY,
	MINE_INTRO: HomeButtonCatalog.MINING,
	MINE_PET: HomeButtonCatalog.MINING,
	MINE_LEVELS: HomeButtonCatalog.MINING,
	MINE_LEVELS_INFO: HomeButtonCatalog.MINING,
}

const ONE_JOB_PAGE := "Every job needs a pet to do the work, and a pet can only do one job at a time. Adopt more pets to keep every job going."

const PAGES := {
	WELCOME: [
		"Welcome to Witchy Woods! It's time to start your new witchy life. Start by adopting your first pet!",
	],
	ADOPT_INTRO: [
		"This is the pet adoption center. Your first adoption is free! Pets will help you with tasks around the woods, like foraging and shopkeeping.",
	],
	FORAGE_INTRO: [
		"Now that you have a pet, they can help you forage throughout the forest, collecting plants and items.",
	],
	FIRST_PATH: [
		"Your pet has a foraging radius around it. It will pick any plant it touches. As your pet gains more foraging experience, its foraging radius will increase. You can see a pet's stats by tapping on the pet.",
		"You can help your pet forage by tapping and holding a resource on the screen.",
	],
	FIRST_ITEM: [
		"You've harvested your first item! Now you can sell it in your shop.",
	],
	SHOP_INTRO: [
		"This is your shop! You'll sell goods you find and craft here. For every good sold, you'll earn gold and renown.",
	],
	GOLD: [
		"You can earn gold by selling items at your shop and by filling requests.",
	],
	RENOWN: [
		"You can earn renown by selling items at your shop and filling requests. The higher your renown, the higher the sell price of your goods, and the more things you'll unlock.",
	],
	SELL_INFO: [
		"Your shop starts with 2 tables to sell 2 goods at a time, but over time you can buy more tables. Goods out on shop tables are sold automatically over time, as long as a pet is there to run the shop.",
		"Choose a pet to run your shop. A pet can only do one job at a time, so your forager will come work here instead. Adopt more pets to keep every job going.",
	],
	REQUESTS: [
		"These are the requests of the woods. Fill them to earn gold and renown more quickly.",
	],
	HOME_INTRO: [
		"This is your home forest grove. Your pets who aren't out working will hang out here. You can decorate this grove as you please.",
	],
	HOTBAR_INTRO: [
		"Lastly, customize your hotbar with whatever icons suit you.",
	],
	FINAL: [
		"Now off to your witchy woods life!",
	],
	FARM_INTRO: [
		"You unlocked the farm! Plant the seeds you find while foraging, and your pet will grow them into crops.",
		ONE_JOB_PAGE,
		"Tap a plot, then its square, to choose which seed grows there.",
	],
	FARM_INFO: [
		"Your pet plants that seed whenever the plot is empty, waters it, and harvests the crop once it's ripe. You can hold a ripe plant to harvest it yourself. Buy more plots with the upgrades arrow.",
	],
	WORKSHOP_INTRO: [
		"You unlocked the workshop! Your pet crafts goods here at stations. Your first station is the drying rack, which turns fresh plants into dried plants. They sell for more and go into later crafts.",
		ONE_JOB_PAGE,
		"Tap a table, then its square, to choose what's made there.",
	],
	DRY_INFO: [
		"Your pet hangs the plant to dry whenever you have one in your bag, and collects it when it's done. Each drying rack has two hooks. Buy more tables with the upgrades arrow.",
	],
	TINCTURE_INTRO: [
		"You unlocked teas! A tea table is now in your workshop. Teas are brewed from dried plants.",
		"Tap the tea table, then its square, to choose a tea.",
	],
	CANDLE_INTRO: [
		"You unlocked candles! A candle table is now in your workshop. Candles are poured from wax, which your ranch's beehives make.",
		"Tap the candle table, then its square, to choose a candle.",
	],
	JAR_INTRO: [
		"You unlocked spell jars! A jar table is now in your workshop. Spell jars are filled with your other goods and are your most valuable crafts.",
		"Each jar's list opens up as you unlock everything it needs. Tap the jar table, then its square, to see the jars.",
	],
	RANCH_INTRO: [
		"You unlocked the ranch! Beehives make honey and wax, and chickens lay eggs. Your pet tends the animals and collects what they make.",
		ONE_JOB_PAGE,
	],
	RANCH_INFO: [
		"Buy more beehives and chickens here. More animals means more honey, wax, and eggs.",
	],
	MINE_INTRO: [
		"You unlocked the mines! Your pet digs up ores, stones, and fossils here, just like foraging. Tap and hold a find to help.",
		ONE_JOB_PAGE,
	],
	MINE_LEVELS_INFO: [
		"Choose which mine level to dig in here. Each new renown level opens a deeper mine with rarer finds.",
	],
}


static func current() -> String:
	return GameState.tutorial_step


static func is_at(step: String) -> bool:
	return GameState.tutorial_step == step


static func place_for(step: String) -> StringName:
	return PLACES.get(step, &"")


static func pages(step: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(PAGES.get(step, []))
	return out


static func track_of(step: String) -> String:
	for track in TRACKS:
		if (TRACKS[track] as Array).has(step):
			return track
	return ""


## Moves on from `step` if it's the current one: the next step of its track,
## else the first step of the next waiting track.
static func finish(step: String) -> void:
	if GameState.tutorial_step != step:
		return
	var steps: Array = TRACKS.get(track_of(step), [])
	var i := steps.find(step)
	if i >= 0 and i + 1 < steps.size():
		GameState.set_tutorial_step(steps[i + 1])
		return
	GameState.set_tutorial_step(first_step(GameState.pop_tutorial_track()))


static func first_step(track: String) -> String:
	var steps: Array = TRACKS.get(track, [])
	return str(steps[0]) if not steps.is_empty() else ""


## Tracks for what reaching renown `level` unlocks.
static func tracks_for_level(level: int) -> Array[String]:
	var out: Array[String] = []
	if level == RenownUnlocks.FARM_LEVEL:
		out.append(FARM)
	if level == RenownUnlocks.DRYING_LEVEL:
		out.append(WORKSHOP)
	if level == RenownUnlocks.TINCTURE_LEVEL:
		out.append(TINCTURES)
	if level == RenownUnlocks.APIARY_LEVEL:
		out.append(RANCH)
	if level == RenownUnlocks.CANDLE_LEVEL:
		out.append(CANDLES)
	if level == RenownUnlocks.JAR_LEVEL:
		out.append(JARS)
	if level == RenownUnlocks.mining_place_level():
		out.append(MINING)
	return out


## Renown just reached `level`: start (or queue) its unlock tracks.
## Renown was set back to `level`: drops unlock tutorials for anything above it.
static func relock_above(level: int) -> void:
	var stale: Array[String] = []
	for above in range(level + 1, RenownLevels.MAX_LEVEL + 1):
		stale.append_array(tracks_for_level(above))
	for track in stale:
		GameState.tutorial_queue.erase(track)
	if stale.has(track_of(GameState.tutorial_step)):
		GameState.set_tutorial_step(first_step(GameState.pop_tutorial_track()))


static func unlock_level(level: int) -> void:
	for track in tracks_for_level(level):
		if GameState.tutorial_step.is_empty():
			GameState.set_tutorial_step(first_step(track))
		else:
			GameState.queue_tutorial_track(track)
