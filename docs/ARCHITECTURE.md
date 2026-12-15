# Witch Mobile — Architecture

A Godot 4 mobile game (portrait, 390×844 canvas) about a witch, her cottage, a
streaming forest world, and a set of minigames. Everything is GDScript; art is
16px-grid pixel art rendered with nearest-neighbor filtering.

This document explains each system and how the pieces work together. File paths
are relative to the project root.

---

## 1. Project layout

| Folder | Contents |
| --- | --- |
| `autoload/` | Global singletons (see §2) |
| `scenes/boot/` | Boot scene (first scene, routes to creation or cottage) |
| `scenes/cottage/` | The main world: home hub, Forest Home map, player, pets, stumps |
| `scenes/pet_jobs/` | `PetJobHubBase`, the shared base for every job screen |
| `scenes/foraging/`, `scenes/mining/`, `scenes/farm/`, `scenes/apiary/`, `scenes/item_shop/`, `scenes/workshop/` | Job screens (one hub each) |
| `scenes/pet_shop/`, `scenes/fashion/` | Pet shop (plus the floating pet cards) and fashion store |
| `scenes/character/` | `LayeredCharacterSprite` (composited character renderer) |
| `scenes/character_creation/` | Character creator flow |
| `scenes/ui/` | Shared world UI (HUDs, overlays, profile menu) |
| `scenes/match3/`, `scenes/broom_flight/`, `scenes/witchy_wings/`, `scenes/spell_seeker/`, `scenes/potion_pipes/` | Minigames |
| `scripts/<job>/` | Each job's catalog, field or floor, drop-up menus, and upgrades panel |
| `scripts/cottage/` | World logic libraries (grid math, scatters, tilesets) |
| `scripts/pets/` | Pet catalog, hats, levels, and sprite helpers |
| `scripts/circle/` | Summoning circle mark and buffs |
| `scripts/character/` | Appearance model, part catalog, palettes, anchors |
| `scripts/ui/` | Theme + UI helper libraries, `UpgradesPanel` base |
| `scripts/items/`, `scripts/decor/` | Item, plant, and decor catalogs |
| `scripts/idle/`, `scripts/renown/`, `scripts/requests/` | Offline sim, renown levels, request board |
| `data/` | `.tres` content resources (items, levels, locations) |
| `assets/` | Textures, fonts, audio (with Godot `.import` files) |
| `tools/` | CLI pipeline scripts run with a desktop Godot binary (see §10) |

## 2. Autoloads (global singletons)

Declared in `project.godot`, available by name from any script:

- **`GameState`** (`autoload/GameState.gd`) — the save file in memory: gold,
  renown, character appearance, the bag, pets, stumps, every job's state, and
  the summoning circle. The file is split into labeled sections (lifecycle,
  player, gold and renown, bag, pets, one per job, circle, saving, save
  migrations). `save()` / `_apply_save_data()` serialize to JSON in
  `user://saves/`.
- **`SceneManager`** (`autoload/SceneManager.gd`) — all scene changes go
  through `SceneManager.go_to(path)`. Threaded load behind a fade-to-black
  overlay, so destination `_ready()` work is hidden.
- **`LevelRegistry`** — loads `data/levels/` and `data/locations/` `.tres`
  resources for the Adventure mini game list.
- **`ItemRegistry`** — thin facade over `ItemCatalog` (id → definition, name,
  icon).

## 3. Scene flow

```
Boot ──► CharacterCreation (first run)
  │
  └────► CottageHub (ForestHome map)
             │  home menu / hotbar
             ▼
         Job hubs (Foraging, Mining, Farm, Apiary, Item shop, Workshop),
         Pet shop, Fashion store
         Adventure popup (home menu) ──► minigames (MiniGameLauncher)
```

Forest Home always places the player just south of the stump-house door
(`CottageMapLib.place_player`).

## 4. The world grid — single source of truth

- **`scripts/cottage/TileMath.gd`** (`class_name TileMath`) — owns the 16px
  grid. `TILE_PX` / `TILE_PX_F` are *the* tile-size constants; every other
  `TILE_SIZE`-style const in the project references them. Static helpers:
  `world_to_tile`, `tile_to_world_center`, `tile_origin`, `tile_to_chunk`,
  `cell_key` / `parse_cell_key` (for dictionary persistence), and
  `screen_to_local` (screen → map-local, camera and map scale included).
- **`scripts/cottage/CottageMapLib.gd`** (`class_name CottageMapLib`) — shared
  map-scene behaviors: `place_player(map, tile, facing)`,
  `spawn_owned_home_pets(...)`, and `apply_nearest_filter(map)` (crisp pixel
  filtering on a map and its children).
- **`scripts/cottage/Artwork16TileSetBuilder.gd`** — builds/repairs the shared
  `artwork16_tileset.tres` (ground sheets + interior/house/paths atlases).
  `ensure_map_tileset(map, repair_field_animations)` is the one entry point:
  loads the hand-authored tileset (never regenerates unless missing, because
  regeneration would wipe hand-tuned y-sort origins), appends any missing
  atlas sources, and assigns it to every `TileMapLayer` child of the map.

## 5. Map scenes — the hub + map pattern

Every playable area is two scenes:

- a **hub** (`Control`) — screen chrome: buttons, labels, joystick, menus;
- a **map** (`Node2D`, usually `@tool`) — TileMapLayers, the `Player` node,
  zone guides. The hub embeds the map and calls `fit_to_viewport()` on it.

### Forest Home

`ForestHome.gd` (the cottage clearing) is a standalone `@tool` map using the
shared helpers (`TileMath`, `CottageMapLib`,
`Artwork16TileSetBuilder.ensure_map_tileset`). All play hubs share chrome
through **`CottagePlayHubBase`** (gold/top HUD, home menu, profile menu,
camera zoom, touch joystick, pet info card); **`ForestHubBase`** adds the
forest specifics, and `CottageHub.gd` names Forest Home and routes taps and
Inventory list picks to the stump décor manager and pet cards.

## 6. Forest systems

- **Scatters** — `ForestTreeScatter`, `ForestFlowerScatter`,
  `ForestEdgeBushScatter` (`scripts/cottage/`): deterministic, seed-based
  decoration. Nothing scattered is saved — the seed regenerates it.
- **`scenes/cottage/ForestDecorManager.gd`** — player-placed hangout stumps
  in Forest Home: tap a `decor_stump` in the Inventory list to place it, tap a
  stump for Pick up / Move / Decorate (decorations come from the Inventory
  list). Persisted in `GameState.placed_decor` with scene `"forest_home"`.
- **`ForestTileCollision.gd`** — static blocked-tile queries against the
  map's blocking layers (walls, furniture, props).

## 7. Actors

- **`scenes/cottage/CottagePlayer.gd`** — joystick/keyboard movement,
  map-bounds clamping (reads the walkable-rect API from whatever map it is
  parented to), camera zoom cycling, facing with hysteresis
  (`FACING_KEEP_*_BIAS` keeps the current axis so diagonals don't flicker),
  footsteps, and emote bubbles.
- **`scenes/cottage/CottagePet.gd`** — pets with follow/wander behavior.
- **`scripts/cottage/GroundShadow2D.gd`** — the single shared ground-shadow
  implementation. `ensure_child(parent)` mounts a soft elliptical shadow;
  `make_texture(...)` is the cached texture generator that *all* shadow
  presentation reuses (character sprite preview shadow, broom rider). Sizing
  helpers (`human_size`, `pet_size`) keep actors consistent.

## 8. Character rendering

The pipeline, from data to pixels:

1. **`scripts/character/CharacterAppearance.gd`** — plain data: art style
   (only `human` ships; old saves migrate on load), hair/bangs index, palette
   indices, top/bottoms. `from_dict`/`to_dict` handle save (de)serialization
   and legacy migrations.
2. **`scripts/character/CharacterPartCatalog.gd`** — the catalog: which
   texture belongs to each layer for a given pose (`front/back/sw/se`), stride
   (`idle/walk/wand_wave/...`), and frame; layer ordering; anim timing; and
   the direction → pose/stride mapping (`human_walk_state`). All layer
   positioning comes from **baked anchors**.
3. **`scripts/character/CharacterAnchorStore.gd`** +
   `assets/characters/anchors/human_anchors.tres` — per-pose/stride/frame
   anchor points (scalp, face, hand) measured by the bake tool. Runtime layer
   offsets are computed *only* from these anchors
   (`CharacterPartCatalog.human_layer_anchor_offset`) — no ad-hoc pixel
   nudges. (One documented exception: a 1px SW `wand_wave` compensation for a
   mirror discrepancy in the source art itself.)
4. **`scripts/character/CharacterColorPalettes.gd`** — palette definitions
   and recoloring (hue-preserving shading).
5. **`scenes/character/LayeredCharacterSprite.gd`** — the renderer: stacks
   `Sprite2D` layers (body, head, hair, outfit, wand), applies anchors,
   flips, walk and idle-breath animation, and the optional built-in
   preview shadow (actors in the world disable it and mount `GroundShadow2D`
   at actor level instead, so hops don't move the shadow).

Used by: `CottagePlayer`, character creation preview, match3
chase actors, and the witchy-wings rider.

## 9. Save system

`GameState` is the single owner of persistence:

- `save()` / `_apply_save_data()` map fields ⇄ one JSON dictionary per save
  slot. `begin_save_batch()` / `end_save_batch()` group many changes into one
  write.
- Migrations run on load (the "Save migrations" section of `GameState`, plus
  legacy palette remapping in `CharacterAppearance.from_dict`). Stumps from the
  removed Forest Two go back to the bag with their decorations.
- The bag has no hard limit: `add_item` grows it past `BAG_SLOT_COUNT`, so
  adding an item always succeeds.

## 10. Minigames

Each minigame is self-contained under its scene folder. Play on the Adventure
popup starts it directly with fixed settings (`MiniGameLauncher`); leaving it
returns home with that popup open (`SceneManager.go_to_adventure_menu`):

- **Match-3** (`scenes/match3/`, `scripts/match3/`) — board logic
  (`Match3Board`), used by forest chase (`ChaseActor`s).
- **Broom flight** (`scenes/broom_flight/`) — endless side-flier;
  `BroomRiderVisual` composits a mini rider and reuses
  `GroundShadow2D.make_texture` for its shadow.
- **Witchy Wings** (`scenes/witchy_wings/`) — flappy-style; terrain-projected
  shadow is intentionally bespoke (it projects onto sloped hills).
- **Spell Seeker** (`scenes/spell_seeker/`) — word/spell puzzle.

Shared minigame UI styling lives in `scripts/ui/MiniGameTheme.gd` (wood
buttons, palettes) and `scripts/ui/WoodlandUi.gd` (branch/paper/wood panel
textures and styleboxes).

## 11. UI

- **`scripts/ui/UiFontSettings.gd`** — font loading for the custom theme
  (`assets/ui/fonts/`; only the fonts actually shipped remain).
- **`scripts/ui/TouchJoystick.gd`** — floating virtual joystick as a
  `CanvasLayer`; binds to a player, supports a press filter so taps can be
  claimed by stump placement or other taps first.
- **`scripts/ui/ForestTopHud.gd`**, `PlayerProfileMenu` — top status bar
  (incl. the broom adventure button), bottom hotbar, profile/emote/inventory.
- **`scripts/ui/Hotbar.gd`** — bottom hotbar (home + up to 4 chosen buttons);
  tracks which buttons are shown and which are permanent (home can't be
  removed). Chosen buttons persist in `GameState.hotbar_buttons`.
- **`scripts/ui/HomeMenuOverlay.gd`** — home button's dimmed overlay with the
  centered HomeMenu button grid; closes on home again or a tap outside the
  panel. Edit Hotbar resets the hotbar and pulses choosable buttons until 4
  are picked. Inventory and My Pets swap the panel for a cell list page.
- **`scripts/ui/CellList.gd`** — drag-scrolled column of `inventory_cell`
  rows; `InventoryList` (items + quantities) and `PetList` (owned pets: name, species, location; tapping one unfolds a
  `PetStatsPanel` with per-job level, XP bar and bonus, plus a `PetDressStrip`
  whose Dress up opens the Inventory to pick a hat) fill it. `PetInfoCard`
  (tap a walking pet) is the same cell + drop-down floating over the pet.
  `GameState.pet_hat_changed` lets every `CottagePet` update its hat.
- **`scenes/pet_jobs/PetJobHubBase.gd`** — shared base for screens a pet is
  assigned to (Foraging, Mining, Farm, Apiary, Item shop, Workshop): HUD +
  hotbar and a centered "Choose a pet" button while the job has no pet (the
  home menu's orange Home button, which can also go on the hotbar, returns to
  Forest One); picking from the My Pets list assigns it (`GameState.start_*`
  set the pet's `location` and the job's active flag; the job's previous pet
  goes home). It also builds the shared pieces: the play area above the
  hotbar (`job_play_rect`), drop-up menus centered over the hotbar
  (`add_drop_up` / `place_drop_up`), and the top-right up arrow that opens the
  job's `UpgradesPanel` (`add_upgrades`). `MiningHub` extends `ForagingHub`
  and only swaps the field, level list, and ground.
  Pets whose location is `home` wander outside the stump house in Forest One.
  `scripts/pets/ScriptedPet.gd` is a CottagePet without the wander AI.
- **`scripts/ui/UpgradesPanel.gd`** — base for the Farm, Shop, Apiary, and
  Workshop upgrades panels: dimmer, branch frame, title, and buy rows
  (`add_buy_row` / `set_row`). Subclasses fill in `_title`, `_build_rows`, and
  `_refresh`.
- **`scripts/pets/PetLevels.gd`** — per-job pet levels (foraging, farming,
  shop, crafting, beekeeping; max 20). Pets earn 1 XP per minute stationed on an active job,
  awarded from `GameState._tick_idle` (so offline time counts, up to the idle
  cap); totals live in each `owned_pets` entry's `"xp"`. Level L costs
  600×1.13^(L-1) XP rounded to 10, so the first level is 10 hours on that job,
  level 10 is about 155 hours, and level 20 is about 708 hours. A level 1 pet has a short gather
  radius, harvests and crafts slowly, and walks slowly; level 20 is about
  twice the reach and a bit over half the work time. The pet card
  (`PetInfoCard`, which shares `FloatingPetCard` with the pet shop's
  `PetAdoptCard`) shows each job's level and XP bar. Each level gives a bonus
  that applies on every job and in `IdleSim`: foraging widens the gather
  radius, farming cuts harvest time, shop speeds up walking, crafting shortens
  drying time, and beekeeping shortens the hive cycle.
- **`scenes/workshop/WorkshopHub`** — Workshop (the crafting job): the same
  wood floor as the pet shop and item shop. Drying, tincture, candle, and jar
	tables share one 4×3 grid. A station starts with one table
  when it unlocks. The up arrow buys more of an unlocked station for 1000 gold
  until the grid is full. Tapping a table shows Swap at the bottom left and
  Sell for 500 at the bottom right (red, then orange, then it sells). Swap
  shakes that table and pulses a yellow dot on every grid cell; choosing a
  different cell moves it, and a table already there trades places. Tapping a
  table also shows a paper square per recipe
  (two on each drying table, one on every other table). Tapping the square
  opens that station's drop-up so the player picks one recipe, even at a count
  of 0. The pet only makes that recipe on that hook or table, and keeps the
  choice after it finishes. Tincture tables brew dried herbs.
  Each tincture has a dye color (`WorkshopCatalog.TINCTURE_COLOR`), shown on its
  bottle. Candle tables pour
  (black, white, blue, green, pink, red, purple, gold, orange, yellow, brown,
  silver, rainbow). Jar tables seal spell jars
  (prosperity, love, healing, happiness, insight, success, protection,
  banishing, dreams, clarity, then strength, calm, creativity, catharsis,
  chaos, misfortune, illness, courage, fear, grounding, harmony, confidence,
  growth, renewal, boundaries, abundance, scarcity, focus, and trickery). A jar takes one of each listed fresh herb,
  mineral, and candle. Love's pink wax is the pink candle. The pet spends 4
  seconds assembling a jar, then it seals for 40 seconds, and it sells for
  twice its ingredients. The crafter
  hangs up to 8 assigned plants upside down above the drying tables (1 second
  at the line per plant). Rarer plants take longer
  (`WorkshopCatalog.drying_seconds`). When the time is up the hanging herb
  turns dark brown and shrinks, then the pet puts a dried herb in the bag at
  twice the fresh plant's sale price. An assigned tincture brews from one of that
  plant's dried herbs into a bottle worth four times the fresh plant (drying
  doubles the herb, brewing doubles it again); the pet
  spends 2 seconds setting the bottle up, then the brew timer runs on its own.
  An assigned candle takes one wax plus the cheapest tincture of its color
  (white is wax only; rainbow is one each of red, orange, yellow, green,
  blue, and purple). The pet spends 2 seconds pouring (4 for rainbow), then
  the candle sets (16s white, 24s other colors, 40s rainbow). It sells for
  twice the wax and tinctures it used, so a rare dye makes a more valuable
  candle than a rainbow poured from common ones. Tapping a herb, bottle, candle, or jar that is still waiting shows a bar
  with the time left; tapping anywhere else closes it. Crafting level
  shortens the drying, brew, candle, and jar timers. The pet picks up finished
  work first (dried herbs, tinctures, candles, then jars), then brews, pours,
  seals jars, and hangs.
- **`scenes/apiary/ApiaryHub`** — Apiary (the beekeeping job): the same grassy
  forest backdrop as the farm and foraging, with two hives. The pet tends a
  hive for 10 seconds (`ApiaryCatalog.TEND_SECONDS`), the hive waits 20
  (`WAIT_SECONDS`), then the pet tends it again. After a wait, 25% of the time
  the hive has produced something (25% honey, 75% wax); the pet spends 10
  seconds harvesting it, then 10 seconds tending, and the cycle starts over. Honey
  sells for three times wax, and wax matches a dried common herb, before renown. Beekeeping level shortens tend,
  wait, and harvest together. Waits pause while no beekeeper is assigned.
- **`scripts/renown/`** — player renown: `RenownLevels` (55 levels, level L
  takes 1100×1.09^(L-1) XP rounded to 10), `GameState.renown_xp`. A shop sale
  grants renown equal to the item's base price divided by a common plant's
  price (at least 1, so a dandelion sale is still 1; added in `IdleSim._sim_shop`).
  A request pays twice the sum of those. `RenownBadge` (level + bar pinned top-left
  by `ForestTopHud.setup`), and `RenownMenu` (branch-framed page the badge
  opens: level, XP bar, XP until next level, sale multiplier, foraging
  level unlocked, total earned). Renown N unlocks foraging levels 1..N.
  Each level past 1 adds x0.1 to shop sale prices: a sale pays
  `ItemDefinition.sale_cost` (base price, set per item in `data/items`)
  x `GameState.get_sale_multiplier()` (`ItemShopCatalog.price_for`).
  Every 10 seconds a stocked item has a chance to sell
  (`ItemShopCatalog.sale_chance`): 10% at renown 1, plus half a percent per
  level after that (37% at level 55).
- **`scripts/items/PlantCatalog.gd`** — each plant's harvest time (shared by
  foraging and farming; the player harvests at base time, pets faster with
  their farming level).
- **`scenes/foraging/ForagingHub`** — Foraging screen: plain background.
  Tapping the pet pauses it and reopens the list to swap foragers.
- **`scripts/foraging/ForagingField.gd`** — generated left-to-right path
  (two-wide dirt path drawn from `paths_large.png` parts) + scattered forage items; the pet walks it on a loop and
  gathers items within its radius into the bag (the item shakes while
  gathered). `ForageCatalog.HERBS` is the rarity order (common to rare). Each
  foraging level is three herbs in a row at 58/28/8, plus one mineral at 6%
  (`ForageCatalog.MINERALS`, salt on level 1 through diamond on the last level).
  The next level drops the 58% herb and adds the next rarest at 8%. 57 herbs
  make 55 levels. Renown N unlocks levels 1..N (the Levels menu shows only
  those). A plant find also drops that herb's seed 50% of the time. Minerals
  are colored ovals in `assets/minerals/` until they have their own art.
  `FarmCatalog` grows the same plants from seed
  (art in `assets/plants/`, 1 = small, 2 = medium, 3 = full grown).
- **`scenes/farm/FarmHub`** — Farm screen: forest grass, `FarmField` plot grid
  (6×7, left to right then down). The farm starts with 4 plots. An up arrow
  at the top right opens Farm Upgrades, where each new plot costs 1000 gold
  up to 42. Tapping a plot pops a square above it (a plus until a seed is chosen,
  then that plant's picture and name). Tapping the square opens the seed list
  (`SeedMenu`, seeds in the bag) and the chosen seed is saved on that plot
  (`GameState.farm_assignments`). The pet plants that seed there whenever the
  plot is empty and the bag has one, and keeps the choice after harvest.
  Clear, at the top of that list, forgets the seed and puts a growing crop's
  seed back in the bag.
- **`scenes/item_shop/ItemShopHub`** — Item shop. Tables sit on a 4×6 grid
  across the floor, filled top to bottom then left to right. The shop starts
  with 2 (`shop_table_count`). Settings can put the shop back to those 2 tables;
  items on the bought ones return to the bag. An up arrow at the top right opens Shop
  Upgrades, the same branch-framed menu as the home screen, where each new
  table costs 1000 gold up to 24. Tapping a table pops the same kind of square
  (a plus until an item is chosen). Tapping it opens `ItemShopMenu`, every
  item this renown can produce (`ItemShopCatalog.sellable_ids`), including
  ones the bag has none of. The choice is saved on that table
  (`GameState.shop_assignments`). The pet stocks that item there when the table
  is empty and the bag has one, and keeps the choice after it sells.
  Clear, at the top of that list, forgets the item and puts whatever is on
  the table back in the bag.
- **`scripts/farm/FarmField.gd`** — farm pet loop: harvest ready plots, water
  dry ones, plant each empty plot's chosen seed. Plot growth is
  `GameState.farm_plots` (`{seed, watered_at}`); `FarmCatalog` derives the
  growth stage from time since watering (10 s per stage), so crops keep
  growing while the player is away. A short tap opens the plot's square;
  holding a ready flower harvests it.
- **`scripts/ui/HomeButtonCatalog.gd`** — home menu button ids/icons and which
  can go on the hotbar. Requests reuses the inventory icon, tinted.
- **`scripts/renown/RenownUnlocks.gd`** — for each renown level, which jobs are open
  and which items that level can produce. Foraging is open from level 1.
  Renown 2 opens the farm, 3 the workshop's drying station, 4 tinctures,
  5 the apiary, 6 candles, and 7 the jar crafting station. Fresh plants, their
  seeds, and the minerals on foraging levels 1..N are available as soon as
  they drop. Dried plants, tinctures, wax, honey, candles, and jars are added
  only after the station that makes them is open.
- **`scripts/requests/RequestBoard.gd`** — three requests (easy, medium, hard)
  drawn only from `RenownUnlocks` for the current renown. Easy is a mix of seeds and
  fresh plants, sometimes also a dried plant, wax, or honey. Medium is dried
  plants, stones, tinctures, or candles. Hard is stones, tinctures, candles,
  and spell jars, or a large stack of a common plant or dried plant. Each item
  is worth the renown a shop sale of it would grant, and the request pays
  twice that sum. It also pays the gold those items would sell for (base
  price times the renown sale multiplier) plus a per-item bonus that starts
  at 1 gold and rises by 1 every other renown level. Completing
  one (`GameState.complete_request`) spends the items, grants the XP and
  gold, and posts a replacement. An old request that no longer
  matches its difficulty is replaced the next time the board opens.

## 12. Tools and asset pipeline (`tools/`)

These are development-time scripts, not shipped code:

- `bake_character_anchors_cli.gd` / `verify_character_anchors_cli.gd` —
  measure and verify the character anchor store
  from the source sprites. Run with a desktop Godot:
  `godot --headless --path . -s res://tools/bake_character_anchors_cli.gd`.
  If character art changes, re-bake anchors instead of adjusting offsets in
  code.
- `*.ps1` importers — one-shot PowerShell scripts that sliced/copied vendor
  art into `assets/`. Kept for reference if art needs reimporting.

## 13. Conventions

- **Grid math**: never hand-roll `floor(pos / 16)` — use `TileMath`.
- **Scene travel**: never `change_scene` directly — use `SceneManager.go_to`.
- **Shared behavior**: base classes for scene families
  (`CottagePlayHubBase`, `PetJobHubBase`, `UpgradesPanel`, `FloatingPetCard`), static libraries for cross-family
  helpers (`TileMath`, `CottageMapLib`, `Artwork16TileSetBuilder`). Virtual
  hook methods are prefixed the same as private methods and documented at the
  bottom of the base class.
- **Character layout**: anchors only; re-bake with the CLI tools rather than
  nudging pixels in code.
- **Decorative state**: persistent state lives in `GameState`; scattered
  decoration regenerates from seeds.
- **Exports + inheritance**: when a subclass needs a different default for an
  inherited `@export`, set it in `_init()` (scene files only store values
  that differ from script defaults).

## 14. Known trade-offs / future work

- `GameState` is intentionally a single god-object save file. If it keeps
  growing, split serialization into per-system sub-dictionaries.
- The SW `wand_wave` −1px compensation (`human_sw_wand_wave_body_nudge`)
  papers over a mirror offset in the source art; fixing the art would remove
  the code.
