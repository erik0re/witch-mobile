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
| `scenes/cottage/` | The main world: hubs, maps, player, NPCs, pets, furniture |
| `scenes/character/` | `LayeredCharacterSprite` (composited character renderer) |
| `scenes/character_creation/` | Character creator flow |
| `scenes/ui/` | Shared world UI (HUDs, overlays, profile menu) |
| `scenes/match3/`, `scenes/broom_flight/`, `scenes/witchy_wings/`, `scenes/spell_seeker/` | Minigames |
| `scripts/cottage/` | World logic libraries (grid math, streaming, scatters, tilesets) |
| `scripts/character/` | Appearance model, part catalog, palettes, anchors |
| `scripts/ui/` | Theme + UI helper libraries |
| `scripts/items/`, `scripts/decor/` | Item and decor catalogs |
| `data/` | `.tres` content resources (levels, locations) |
| `assets/` | Textures, fonts, audio (with Godot `.import` files) |
| `tools/` | CLI pipeline scripts run with a desktop Godot binary (see §10) |

## 2. Autoloads (global singletons)

Declared in `project.godot`, available by name from any script:

- **`GameState`** (`autoload/GameState.gd`) — the save file in memory. Gold,
  character appearance, pets, outdoor stumps, tilled farm cells per scene,
  daily flags, plus *transient handoff* state used during scene changes
  (pending spawn tile/facing).
  `save()` / `_load_save_data()` serialize to JSON in `user://`.
- **`SceneManager`** (`autoload/SceneManager.gd`) — all scene changes go
  through `SceneManager.go_to(path)`. Threaded load behind a fade-to-black
  overlay, so destination `_ready()` work is hidden.
- **`LevelRegistry`** — loads `data/levels/` and `data/locations/` `.tres`
  resources for the world map / minigame select screens.
- **`ItemRegistry`** — thin facade over `ItemCatalog` (id → definition, name,
  icon).

## 3. Scene flow

```
Boot ──► CharacterCreation (first run)
  │
  └────► CottageHub (ForestHome map)
             │  home menu / hotbar
             ▼
         Foraging / Farm / Item shop / Pet shop hubs
         Adventure popup (home menu) ──► minigames (MiniGameLauncher)
```

Travel between maps is a *handoff*: the departing scene writes
`GameState.set_pending_spawn(tile)` / `set_pending_facing(...)`, then calls
`SceneManager.go_to(...)`. The destination
map consumes those in `_ready()` via `CottageMapLib.apply_pending_spawn(...)`.
Nothing about travel is persisted — it lives only across one transition.

## 4. The world grid — single source of truth

- **`scripts/cottage/TileMath.gd`** (`class_name TileMath`) — owns the 16px
  grid. `TILE_PX` / `TILE_PX_F` are *the* tile-size constants; every other
  `TILE_SIZE`-style const in the project references them. Static helpers:
  `world_to_tile`, `tile_to_world_center`, `tile_origin`, `tile_to_chunk`,
  `cell_key` / `parse_cell_key` (for dictionary persistence), and
  `screen_to_local` (screen → map-local, camera and map scale included).
- **`scripts/cottage/CottageMapLib.gd`** (`class_name CottageMapLib`) — shared
  map-scene behaviors: `apply_pending_spawn(map, default_tile,
  default_facing)` places the player (sentinels `NO_SPAWN_TILE` / `NO_FACING`
  mean "keep the scene-placed position"); `apply_nearest_filter(map)` applies
  crisp pixel filtering to a map and its children.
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

Wand-mode HUD lives on `CottagePlayer` (not the hub).

## 6. Forest systems

- **Scatters** — `ForestTreeScatter`, `ForestFlowerScatter`,
  `ForestEdgeBushScatter` (`scripts/cottage/`): deterministic, seed-based
  decoration. Nothing scattered is saved — the seed regenerates it.
- **`scripts/cottage/FarmPlotTillage.gd`** — wand-hoe farm plots. Builds a
  private one-tile `TileSet` by downscaling the 32×32 `farm_plots.png` dirt
  cell to the 16px grid, paints a dedicated `FarmPlots` TileMapLayer, and
  persists tilled cells in `GameState.farm_tilled` (per scene id, coordinates
  as `cell_key` strings).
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
  (`FACING_KEEP_BIAS` keeps the current axis so diagonals don't flicker), and
  **wand mode**: a 3×3 target-tile highlight around the player; tapping a tile
  faces the player toward it, plays the wand animation, and applies the
  current tool (currently the hoe → `FarmPlotTillage.toggle`).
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
   flips, walk/wand animation state machines, and the optional built-in
   preview shadow (actors in the world disable it and mount `GroundShadow2D`
   at actor level instead, so hops don't move the shadow).

Used by: `CottagePlayer`, character creation preview, match3
chase actors, and the witchy-wings rider.

## 9. Save system

`GameState` is the single owner of persistence:

- `_to_save_data()` / `_load_save_data()` map fields ⇄ one JSON dictionary.
- World state: gold, appearance, pets, outdoor stumps,
  farm-tilled cells (`farm_tilled[scene_id][cell_key] = true`), daily flags.
- Migrations run on load (e.g. legacy palette remapping in
  `CharacterAppearance.from_dict`; stumps from the removed Forest Two go back
  to the bag with their decorations).
- Transient handoff fields (pending spawn/facing) are *not*
  saved; they are consumed by the next scene's `_ready()`.

## 10. Minigames

Each minigame is self-contained under its scene folder. Play on the Adventure
popup starts it directly with fixed settings (`MiniGameLauncher`); leaving it
returns home with that popup open (`SceneManager.go_to_adventure_menu`):

- **Match-3** (`scenes/match3/`, `scripts/match3/`) — board logic
  (`Match3Board`), themed levels (forest chase with `ChaseActor`s, lava pit).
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
  claimed by furniture placement or wand targeting first.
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
  assigned to (Foraging, Farm): HUD + hotbar and a centered "Choose a pet"
  button while the job has no pet (the home menu's orange Home button, which
  can also go on the hotbar, returns to Forest One); picking from the My Pets list
  assigns it (`GameState.start_foraging` / `start_farming` set the pet's
  `location` and the job's active flag; the job's previous pet goes home).
  Pets whose location is `home` wander outside the stump house in Forest One.
  `scripts/cottage/ScriptedPet.gd` is a CottagePet without the wander AI.
- **`scripts/cottage/PetLevels.gd`** — per-job pet levels (foraging, farming,
  shop, crafting, beekeeping; max 20). Pets earn 10 XP per minute stationed on an active job,
  awarded from `GameState._tick_idle` (so offline time counts, up to the idle
  cap); totals live in each `owned_pets` entry's `"xp"`. The pet card
  (`PetInfoCard`) shows each job's level and XP bar. Each level gives a bonus
  that applies on every job and in `IdleSim`: foraging widens the gather
  radius, farming cuts harvest time, shop speeds up walking, crafting shortens
  drying time, and beekeeping shortens the hive cycle.
- **`scenes/workshop/WorkshopHub`** — Workshop (the crafting job): the same
  wood floor as the pet shop and item shop. Four tables in a row at the top
  are the drying station; tapping one opens the Drying Station drop-up
  (plants only, same checkboxes / order / random priority as the Seeds menu).
  A second row of tables is the tincture station; tapping one opens the
  Tinctures drop-up (dried herbs only, press-and-hold to reorder). Each
  tincture has a dye color (`WorkshopCatalog.TINCTURE_COLOR`), shown on its
  row. A third row is the candle station; tapping one opens the Candles
  drop-up (black, white, blue, green, pink, red, purple, gold, orange,
  yellow, brown, silver, rainbow). The crafter
  hangs up to 8 checked plants upside down above the drying tables (1 second
  at the line per plant). Rarer plants take longer
  (`WorkshopCatalog.drying_seconds`). When the time is up the hanging herb
  turns dark brown and shrinks, then the pet puts a dried herb in the bag at
  twice the fresh plant's sale price. Checked tinctures brew from one of that
  plant's dried herbs into a bottle worth three times the fresh plant; the pet
  spends 2 seconds setting the bottle up, then the brew timer runs on its own.
  A checked candle takes one wax plus the cheapest tincture of its color
  (white is wax only; rainbow is one each of red, orange, yellow, green,
  blue, and purple). The pet spends 2 seconds pouring (4 for rainbow), then
  the candle sets (16s white, 24s other colors, 40s rainbow). It sells for
  the wax plus those cheapest tinctures plus 120, so rainbow is worth the
  most. Tapping a herb, bottle, or candle that is still waiting shows a bar
  with the time left; tapping anywhere else closes it. Crafting level
  shortens the drying, brew, and candle timers. The pet picks up finished
  work first, then brews, then pours, then hangs.
- **`scenes/apiary/ApiaryHub`** — Apiary (the beekeeping job): the same grassy
  forest backdrop as the farm and foraging, with two hives. The pet tends a
  hive for 10 seconds (`ApiaryCatalog.TEND_SECONDS`), the hive waits 20
  (`WAIT_SECONDS`), then the pet tends it again. After a wait, 25% of the time
  the hive has produced something (25% honey, 75% wax); the pet spends 10
  seconds harvesting it, then 10 seconds tending, and the cycle starts over. Honey
  sells for 180 and wax for 60 before renown. Beekeeping level shortens tend,
  wait, and harvest together. Waits pause while no beekeeper is assigned.
- **`scripts/renown/`** — player renown: `RenownLevels` (50 levels, level L
  takes 10·L^1.5 XP rounded to 5), `GameState.renown_xp` (+1 per shop sale,
  added in `IdleSim._sim_shop`), `RenownBadge` (level + bar pinned top-left
  by `ForestTopHud.setup`), and `RenownMenu` (branch-framed page the badge
  opens: level, XP bar, XP until next level, sale multiplier, foraging
  level unlocked, total earned). Renown N unlocks foraging levels 1..N.
  Each level past 1 adds x0.1 to shop sale prices: a sale pays
  `ItemDefinition.sale_cost` (base price, set per item in `data/items`)
  x `GameState.get_sale_multiplier()` (`ItemShopCatalog.price_for`).
- **`scripts/plants/PlantCatalog.gd`** — each plant's harvest time (shared by
  foraging and farming; the player harvests at base time, pets faster with
  their farming level).
- **`scenes/foraging/ForagingHub`** — Foraging screen: plain background.
  Tapping the pet pauses it and reopens the list to swap foragers.
- **`scripts/foraging/ForagingField.gd`** — generated left-to-right path
  (two-wide dirt path drawn from `paths_large.png` parts) + scattered forage items; the pet walks it on a loop and
  gathers items within its radius into the bag (the item shakes while
  gathered). `ForageCatalog.HERBS` is the rarity order (common to rare). Each
  foraging level is three herbs in a row at 58/28/8, plus one mineral at 6%
  (`ForageCatalog.MINERALS`, salt on level 1 through opal on the last level).
  The next level drops the 58% herb and adds the next rarest at 8%. 45 herbs
  make 43 levels. Renown N unlocks levels 1..N (the Levels menu shows only
  those). A plant find also drops that herb's seed 50% of the time. Minerals
  are colored ovals in `assets/minerals/` until they have their own art.
  `FarmCatalog` grows the same plants from seed
  (art in `assets/plants/`, 1 = small, 2 = medium, 3 = full grown).
- **`scenes/farm/FarmHub`** — Farm screen: forest grass, `FarmField` plot grid
  (4×5) and the `SeedMenu` drop-up above the hotbar (checked seeds are saved
  in `GameState.farm_seed_checks`). Checked seeds sit in an Active section and
  can be press-and-hold dragged (`farm_seed_order`); unchecked seeds sit below
  in Inactive, A to Z (`seed_priority_order`). A finger drag scrolls the list.
  A "Priority: Ordered / Random" toggle above it (`farm_priority_random`)
  switches to an even pick among checked seeds. `ItemShopMenu` uses the same
  Active / Inactive split (`shop_item_order`, `shop_priority_order`): Ordered
  stocks the top active item and Random picks evenly among checked items
  (`shop_priority_random`). Pets and `IdleSim` pick via
  `GameState.pick_seed_to_plant` / `pick_shop_item`.
- **`scripts/farm/FarmField.gd`** — farm pet loop: harvest ready plots, water
  dry ones, plant checked seeds into empty plots. Plot data is
  `GameState.farm_plots` (`{seed, watered_at}`); `FarmCatalog` derives the
  growth stage from time since watering (10 s per stage), so crops keep
  growing while the player is away.
- **`scripts/ui/HomeButtonCatalog.gd`** — home menu button ids/icons and which
  can go on the hotbar. Requests reuses the inventory icon, tinted.
- **`scripts/requests/RequestBoard.gd`** — three requests (easy, medium, hard)
  for plants and seeds unlocked by the current renown. XP is the sum of the
  items: a plant is worth at least 2, rising with the foraging level where it
  is most common; a seed is worth half.
  Completing one (`GameState.complete_request`)
  spends the items, grants the XP, and posts a replacement.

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
- **Scene travel**: never `change_scene` directly — write pending spawn state
  to `GameState`, then `SceneManager.go_to`.
- **Shared behavior**: base classes for scene families
  (`CottagePlayHubBase`, `PetJobHubBase`), static libraries for cross-family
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
