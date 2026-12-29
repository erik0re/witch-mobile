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
| `scenes/foraging/`, `scenes/mining/`, `scenes/farm/`, `scenes/ranch/`, `scenes/item_shop/`, `scenes/workshop/`, `scenes/spells/` | Job screens and the spells room |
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
| `scripts/idle/`, `scripts/renown/`, `scripts/challenges/` | Offline sim, renown levels, challenges |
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
  `user://saves/`. Away time is applied by `IdleSim` in short frame slices
  after the save has loaded, without holding the loading screen. The save that
  follows a catch-up waits until the next frame. Generated shop items, the
  sorted sellable list, workshop recipe squares, long item lists, and guide
  recipe cards fill under a small per-frame budget. A long item list or recipe
  list builds the rows near the visible area and keeps the rest as scroll
  space. Closed item lists skip rebuilds until they open.
  `idle_sim_at` and the save file stay unchanged until that catch-up finishes,
  so quitting mid-catch-up replays the same gap instead of paying twice.
  Bag counts are kept in a map. The workshop queue schedules a collect when
  a craft starts and adds a start when the bag or that slot changes, then
  the pet takes jobs from the front of the list.
- **`SceneManager`** (`autoload/SceneManager.gd`) — all scene changes go
  through `SceneManager.go_to(path)`. Threaded load behind a fade-to-black
  overlay, so destination `_ready()` work is hidden. The overlay covers
  loading the save and the destination. Away catch-up then runs in the
  background. When that catch-up finishes and is applied, the While you were
  away popup opens. If a mini game is on screen, the popup waits until the
  mini game is left.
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
         Job hubs (Foraging, Mining, Farm, Ranch, Item shop, Workshop),
         Pet shop, Fashion store (decor; placeholder pieces unlock by renown)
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

- **Scatters** — `ForestFlowerScatter`, `ForestEdgeBushScatter`
  (`scripts/cottage/`): deterministic, seed-based decoration. Nothing
  scattered is saved — the seed regenerates it. Forest Home is an open
  clearing: the stump house in the middle, edge bushes around it, and the
  player's décor trees.
- **`scenes/cottage/ForestDecorManager.gd`** — player-placed hangout stumps
  in Forest Home: tap a `decor_stump` in the Inventory list to place it. The
  pencil button above the hotbar (`CottageHub`) toggles decorate mode and hides while the home menu or the character menu is open: the
  player stands still and tapping a piece offers Pick up / Move / Decorate
  (decorations come from the Inventory list); outside decorate mode pieces
  ignore taps. A tap outside that piece menu closes it and does not select
  another piece. In decorate mode a small inventory button above the pencil
  opens the Inventory held to décor (`InventoryList.lock_filter`, lifted when
  the menu closes). While a piece moves, the camera looks at it between drags.
  Persisted in `GameState.placed_decor` with scene `"forest_home"`.
  `ForestHousePiece` is a Move-only piece over the stump house; its spot is
  saved in `GameState.home_house_feet` (`Vector2.INF` = the map's default),
  and ForestHome moves the yard, pet home, and player spawn with it.
  The same pieces cover props, the summoning circle, furniture
  (`DecorCatalog.FURNITURE`: 64 px art in `assets/cottage/decor/furniture/`,
  drawn 1:1 and blocking along its base; `floor` pieces like the picnic
  blanket are walked over; pieces with a `seat` take a pet like the hangout
  stump, via `ForestDecorStump.can_seat_pet`), and décor trees
  (`decor_tree_<color>_<size>`, drawn with `ForestTreeArt.build_tree`).
  The first home load plants `DecorCatalog.STARTER_TREES` random trees and
  sets `GameState.starter_trees_placed`.
  The fashion store also sells ten placeholder pieces per renown level
  (`decor_prestige_<level>_<slot>`, art reused from furniture and trees).
  A piece unlocks at that renown, copies are not unique, and later levels
  cost more. The original shop stock stays available from the start.
- **Tutorial** (`scripts/tutorial/`) — `Tutorial` lists the steps in tracks
  (popup text, and the home-menu place each one happens in): the new-player
  track, set only for new characters, and one track per renown unlock (farm,
  workshop, each station, ranch, mining), started from
  `GameState.add_renown_xp` when that level is reached. One track runs at a
  time: `GameState.tutorial_step` saves the current step and
  `tutorial_queue` the tracks waiting their turn. Each play hub adds a
  `TutorialGuide` while a step is pending (or when one starts there): it
  shows the step's `TutorialPopup` and pulses the next thing to tap
  (`TutorialGlow`) with a red arrow on it (`TutorialArrows`), leading through
  the home button to the right place and greying out the other menu buttons.
  In its place, a hub names its own targets and moves steps on through
  `CottagePlayHubBase._tutorial_targets` / `_tutorial_poll`.
- **`ForestTileCollision.gd`** — static blocked-tile queries against the
  map's blocking layers (walls, furniture, props).

## 7. Actors

- **`scenes/cottage/CottagePlayer.gd`** — joystick/keyboard movement,
  map-bounds clamping (reads the walkable-rect API from whatever map it is
  parented to), camera zoom cycling, facing with hysteresis
  (`FACING_KEEP_*_BIAS` keeps the current axis so diagonals don't flicker),
  footsteps, and emote bubbles.
- **`scenes/cottage/CottagePet.gd`** — pets with follow/wander behavior and a
  feet shadow. Job pets (`ScriptedPet`) inherit that shadow. The oval stays on
  the pet's draw band so a job-screen backdrop cannot cover it.
- **`scripts/cottage/GroundShadow2D.gd`** — the single shared ground-shadow
  implementation. `ensure_child(parent)` mounts a soft elliptical shadow;
  `make_texture(...)` is the cached texture generator that *all* shadow
  presentation reuses (character sprite preview shadow, broom rider). Sizing
  helpers (`human_size`, `pet_size`) keep actors consistent. Wish Maker and
  Jelly Blobs mount the same pet oval on their darking via
  `DarkingSprite.enable_feet_shadow()`.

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
- **Spell Seeker** (`scenes/spell_seeker/`) — each run picks a factor from 2 through 9, different from the previous run. Chains follow that factor's multiples in order, and every tile is one of those multiples. The hint above the board names the factor.

Every minigame uses the same chrome, `scenes/ui/MiniGamePlayHud.gd`
(`MiniGamePlayHudBar.tscn`, its `game` picks the formulas):

- Top: two gold-counter boxes, this run's Score and the game's Best, which
  rises live once beaten. Wolf Chase, Broom Flight and Witchy Wings score the
  distance travelled (meters). Gold earned is shown on the end-of-run popup.
- Potion Pipes adds a third Time box (`set_time_left`): a countdown that
  starts at 60s, gains 60s per level, and ends the run at 0 ("Time's up!").
  Spell Seeker uses the same clock: 60s to start, +2s per tile in each cast.
- Jelly Blobs of Doom (`scenes/jelly_blobs/`): a random darking slides toward
  the held finger (or arrow keys) and wraps at the edges. Smaller jelly is
  eaten for points and growth; bigger jelly ends the run; a yellow jelly (the
  biggest of 10 sizes) wins.
- Magic Pop (`scenes/magic_pop/`): the player's character slides along the
  floor under the held finger (or arrow keys); lifting the finger casts one
  spell straight up at a time.
  Hit balls split into two of the next size down; the smallest pops. Four sizes
  drop in from the start, a bigger one at 1000 points and another at 2000.
  Popping the last ball on screen drops the next one in at once. A ball
  touching the wizard ends the run.
- Wish Maker (`scenes/wish_maker/`): sun, moon, and planet ride one vertical
  rope. A tap lets that body fall toward the black hole on the left. Gravity
  pulls sideways, into the hole, and the body's rope speed carries it up or
  down. A circle on the body touches the hole to catch it, so a larger body
  is caught sooner. The body vanishes and the hole flashes white. Every two
  wishes that leave the screen take one tick off chaos. Small / medium / large add 1 / 3 / 5
  to that body's goo bar (each bar
  holds 10). The order is paid in goo and the wish scores 10 / 25 / 50 only
  after it leaves the right edge. Overflow and misses fill a chaos bar of 10,
  which ends the run. A darking pops up at a random spot on the lower rope and
  can wait there before a wish appears. A wish on the rope makes one more
  likely. A stolen wish is carried back down. Gold is
  `gold_for_score` (score / 10). Minigame gold is then multiplied by the
  same renown sale multiplier the shop uses, so renown 1 keeps the old payout
  and later renown pays more.
- Bottom: the normal hotbar + home menu (`ForestTopHud.add_hotbar`) and the
  Character / Settings pages. Character and Settings use the same width and
  centering as the home menu. The top bar lets taps through its empty space,
  so the Settings back arrow still receives them. The Character page scrolls, with the emote
  buttons under the appearance controls. An open menu pauses the game; place buttons
  travel via `HomeButtonCatalog.scene_for`.
- There is no Pause button. Leaving the scene any way calls the level's
  `settle_run()` from the HUD's `_exit_tree`, so a run cut short still pays
  out and records its best.
- Play content stays between `MiniGameUi.chrome_top_inset` and
  `chrome_bottom_inset` (the hotbar).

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
  (incl. the broom adventure button), bottom hotbar, profile/inventory.
- **`scripts/ui/Hotbar.gd`** — bottom hotbar (home + up to 4 chosen buttons);
  tracks which buttons are shown and which are permanent (home can't be
  removed). Chosen buttons persist in `GameState.hotbar_buttons`. Each button
  is the shared base with its name centered on top, a shadow outline, and
  the pressed base while it is held.
- **`scripts/ui/HomeMenuOverlay.gd`** — home button's dimmed overlay with the
  centered HomeMenu button grid in the paper textbox outline; closes on home again or a tap outside the
  panel. Overlay menus and popups use that same paper textbox outline, with dark text on the cream fill. Overlay dims are half their old opacity. Opening this overlay closes
  any job menu under it so two dims do not stack. A tap outside a list page opened from the menu closes the whole
  overlay and returns to the scene. Edit Hotbar resets the hotbar and pulses choosable buttons until 4
  are picked. Inventory and My Pets swap the panel for a list page. Inventory
  and My Pets use the same paper panel, cells, and top cell as the shop table item list:
  Sort by and Filter by stay in that top cell, and the item rows scroll under
  it. Sort by is A to Z, Quantity, or Price. Filter by still uses the item
  categories. A tap outside an open Filter by or Sort by list closes that
  list; a tap outside the inventory panel closes the overlay and returns to
  the scene. Place, dress-up, and the décor-only bag keep working as before.
  A page opened from the home menu goes back to that menu. A page opened
  from the scene, including the job Pets list and a hotbar list, goes back
  to the scene.
- **`scripts/ui/CellList.gd`** — drag-scrolled column of `inventory_cell`
  rows. A press and drag scrolls even when it starts on a button in the row,
  and that drag does not press the button. The home Inventory and My Pets lists restyle those rows as the shop item list's paper
  cells. `InventoryList` (items + quantities) and `PetList` (owned pets: name, species, location; tapping one unfolds a
  `PetStatsPanel` with per-job level, XP bar and bonus, plus a `PetDressStrip`
  whose Dress up opens the Inventory to pick a hat) fill it. Tapping a pet at
  home or on a job shows the heart-eyes emote beside that pet. Home pet stats
  stay on the My Pets button.
  `GameState.pet_hat_changed` lets every `CottagePet` update its hat.
- **`scenes/pet_jobs/PetJobHubBase.gd`** — shared base for screens a pet is
  assigned to (Foraging, Mining, Farm, Ranch, Item shop, Workshop): HUD +
  hotbar and a centered "Choose a pet" button while the job has no pet (the
  home menu's orange Home button, which can also go on the hotbar, returns to
  Forest One); picking from the My Pets list assigns it (`GameState.start_*`
  set the pet's `location` and the job's active flag; the job's previous pet
  goes home). It also builds the shared pieces: the play area above the
  hotbar (`job_play_rect`), drop-up menus centered over the hotbar
  (`add_drop_up` / `place_drop_up`), and the small Upgrades rectangle above the
  hotbar that opens the job's `UpgradesPanel` (`add_upgrades`). A Pets button
  on that same bottom row opens one paper cell per unlocked pet job slot in that
  scene, in the same paper menu as My Pets. Back on that list returns to the job screen. A filled cell shows the pet and a Send home button
  on the right. After Send home the cell stays and shows + in the picture
  square and an Add pet button in the same place as Send home. Add pet
  opens My Pets so another pet can take that job. `MiningHub` extends `ForagingHub`
  and only swaps the field, level list, and ground. The Levels control is a
  small paper rectangle on the same row as Upgrades. The mining
  Levels list shows each floor's rocks and fossil, the same way the foraging
  Levels list shows that level's herbs and stone. The open list is a paper
  menu like the workshop ingredient list. Each row has a Go button. Go stops
  any harvest on that screen and leaves the current finds on screen while the
  pets walk out the exit. The finds are replaced when the next scatter appears
  on the chosen level.
  Pets whose location is `home` wander outside the stump house in Forest One.
  `scripts/pets/ScriptedPet.gd` is a CottagePet without the wander AI.
  A save can own 20 pets. The first adoption is free; each later pet costs
  more: 200, 500, 1000, 2000, 3500, 5500, 8000, 12000, 18000, 27000, 40000,
  60000, 90000, 135000, 200000, 300000, 450000, 675000, then 1000000 gold.
  The adoption card shows that next price even when the player cannot afford it.
  Pets already owned are not charged again.
- **`scripts/ui/UpgradesPanel.gd`** — base for the Farm, Shop, Ranch,
  Workshop, Foraging, and Mining upgrades panels: dimmer, paper textbox outline, title, and a list of buy
  cells (picture, name, price, owned count, and a Buy button that pops on a
  buy and wobbles when you can't pay; `add_buy_row` / `set_row`). Subclasses fill in `_title`, `_build_rows`, and
  `_refresh`.
- **`scripts/pets/PetLevels.gd`** — pet skill levels (mining speed, harvesting
  speed, move speed, ranching speed, workshop speed; max 60). Pets earn 1 XP
  per minute of that skill's work: mining a rock in foraging or mining,
  harvesting a plant in foraging or on the farm, walking while working in any
  scene except home, tending a ranch animal, or tending a workshop table.
  Live screens award that time, and `IdleSim` awards the same work while the
  pet is away, up to the idle cap. Totals live in each `owned_pets` entry's
  `"xp"`. Old job XP is folded into the matching skill on load. Level L keeps
  the old 600×1.05^(L-1) cost, eased from that full cost at level 1 to half
  of it at level 59. The first level is still 10 hours of that work. Older
  saves keep each skill's level and the fraction through that level. A level 1 pet works and walks slowly (the stats
  panel's +0%); each level adds 4%, so level 60 is +236%. Gather and mining
  radius stay one standard size. The pet card (`PetInfoCard`, which shares
  `FloatingPetCard` with the pet shop's `PetAdoptCard`) shows each skill's
  level and XP bar.
- **`scenes/workshop/WorkshopHub`** — Workshop (the crafting job): the same
  wood floorboard floor as the item shop, drawn by `ShopFloorArt` at 2x.
  Above the walkable floor, that art replaces the floorboards with the
  off-white tall wall from `interior_tiles_b.png`, and the blue paneling
  from that sheet is drawn on top of the wall. Every workshop table shares one 6×8 grid that fills the floor, with no built-in aisle: empty cells are the pet's paths, and the pet works a table from any of the eight cells around it. Drying racks, tea pots, candle pots, ovens, oil tables, rune tables, incense tables, smelting forges, poultice tables, and bath-bomb tables use their own station art; the other tables stay the shared square. A station with a craft still running slowly pulses larger and smaller. A crescent moon sits on a table only while a pet is working that table. A station starts with one table
  when it unlocks. Upgrades buys more of an unlocked station for 1000 gold
  until the grid is full, and sells the second and third pet slots for
  1000 gold each after renown 10 and 20 open them. Below those rows, each
  owned table has a speed row. Buy adds 10% crafting speed to that table.
  The first purchase costs 400 gold, and each later purchase on that table
  costs 200 gold more. A repeating craft stays armed when ingredients run
  out, shows Waiting for ingredients, and starts again when the bag can pay. The Pets list sends a pet
  home and fills an empty slot. The list scrolls when it is taller than the panel.
  Tapping a table opens a menu in the middle of the screen and tints
  the workshop darker. Pickup labels, such as Purple Dye +1, wrap onto two
  lines when they would cross the screen edge and shift inward if they still
  would clip. Those labels draw behind that menu. A line sits under the station name. An item-type choice
  sits above the ingredient squares when the table makes more than one item type.
  The list that opens from that choice draws above the rest of the table menu.
  One square is shown for each ingredient that
  product needs. The same ingredient more than once is still one square, with
  the quantity beside it in large letters, such as x 10. The square shows the item picture. Under it, a square that
  wants one item names that item and its type, such as Hemp (plant). A square
  that takes any item of a type keeps the type name. Tapping it opens a menu
  the same size, shape, and color as the table menu. The top cell stays put and
  holds Sort by. The cells under it are the bag items that fit that square.
  A square that names one item lists only that item. Filling the square does
  not narrow that list. Recipes opens the discovered
  recipes for that table. Start begins the craft when the filled squares match
  the recipe. A mismatch shows "Try different ingredients" above the menu for
  about a second and leaves the squares filled. If the squares still match the
  recipe but the bag no longer has an ingredient, Start instead shows
  "missing ingredients:" and that item's name and quantity. While a craft is running,
  Start becomes Stop, which clears the progress and returns the ingredients.
  A toggle chooses a counted craft or keeps crafting until Stop, and Start sits on
  its own line under that toggle. The counted button shows a quantity, starting at 1.
  Minus and plus sit under it and stay off while infinity is selected. A tap changes
  the quantity by 1. Holding the button steps by 1, then 5, 10, 100, and 1000.
  The quantity cannot go below 0, and Start does nothing at 0. Each finished counted
  craft lowers the quantity by 1. Recipes, the toggle, and Start are centered,
  and Recipes and Start are narrower than the product choice. Under the
  ingredient squares, an arrow points to the output square. That square shows
  the matched product when it is known, shows a question mark otherwise, and tapping a
  known product opens that recipe in the guide. The product name sits under
  that picture, underlined, or ??? when no recipe is known. Recipes start unknown and are
  discovered by making them once.
  Under Start, a status line reads "Status:" and then Idle, Waiting, In progress,
  or Finished. The jar table lays its six ingredient squares out as two rows of
  three. When the menu content is taller than the panel, the area under the
  station name scrolls so Start and Status stay reachable. A drying table still
  has two hooks. Its menu shows both hooks side
  by side, and each hook has its own squares, product name under the output picture, Recipes, repeat toggle, Start, and status.
  The drying menu leaves extra space under Recipes.
  An empty drying square shows a + so it is clear the square opens the ingredient list.
  Changing a square, or clearing it, drops the old recipe until the squares match one again.
  The output picture and the recipe name follow that match, so a cleared square leaves the output blank.
  If the crafter cannot reach that table, a red "station unreachable" alert
  shows under the station name. A back arrow like the item lists sits on the
  menu, and that arrow returns to the table menu. A tap on the dark background
  closes the open menus and returns to the workshop. Edit Mode and Upgrades are small
  rectangles just above the hotbar. Edit Mode is where tables move:
  the yellow dots come up as soon as edit mode starts, tapping a table shakes
  it, and choosing a different cell moves it, and a table already there trades
  places. While a table is shaking, a red Sell button sits beside Edit Mode.
  The first tap arms it and the second sells that table. The dots stay up after the move until Edit Mode is pressed again.   The pet only starts a table after Start, and only for the recipe those ingredient squares match. Dye tables brew dried herbs.
  Only plants that can make one of the eleven candle colors are listed. Two
  dried plants make that color's dye, such as Blue Dye, and several plants
  can make the same dye. A saved plant tea loads as the matching color dye.
  Candle is one
  item type: three wax are required, and a dye square and an infused oil
  square are optional with dashed borders. Empty optionals make a plain
  candle. A dye picks the color, and an oil adds that scent. A saved Rainbow
  Candle loads as a Purple Candle. Chaos Jar uses a Purple Candle.
  Jar tables seal spell jars
  (prosperity, love, healing, happiness, insight, success, protection,
  banishing, dreams, clarity, then strength, calm, creativity, catharsis,
  chaos, misfortune, illness, courage, fear, grounding, harmony, confidence,
  growth, renewal, boundaries, abundance, scarcity, focus, and trickery). A jar takes two stones,
  two dried plants, one candle, and one incense. Love's pink wax is the pink candle. The pet spends 4
  seconds assembling a jar, then it seals for 40 seconds, and it sells for
  twice its ingredients. Incense opens at renown 9, bath bombs at 11, oils at 13,
  poultices at 15, and spell jars at 17. Rune tables open at renown 19 and carve
  a rune set from five of one stone. It takes 3 seconds to lay out and 20 to set,
  sells for twice those stones, and joins the menu once that stone can be found. Bath tables press ten
  bath bombs, each one dried
  herb (lavender, peppermint, lemon balm, chamomile, rosemary, eucalyptus,
  jasmine, rose, hibiscus, yarrow) plus salt. A bomb takes 3 seconds to press
  and 20 to set, and sells for twice the herb and salt. It joins the menu once
  that herb can be dried. Incense is one item type. Hemp and one dried plant
  are required. A second dried plant is an optional square with a dashed
  border. Leaving it empty makes 1 scent incense; filling it makes 2 scent
  incense, and the two dried squares cannot hold the same plant. Each dried
  plant is one square with an x 3 label. A bundle takes 3 seconds to tie and
  20 to set, sells for twice its ingredients, and joins the menu once hemp
  and its plants can be gathered. A saved Dandelion Incense loads as Thyme
  Incense, and Scarcity Jar uses Thyme Incense. Oil tables press plain oil from ten fresh hemp plants, then blend an
  infused oil for each scent plant: one plain oil and five of that dried plant,
  shown as one square with an x 5 label. The dried square lists only scent
  plants: the 34 incense plants, plus catnip, garlic, turmeric, cayenne,
  lantana, hibiscus, and vervain. An oil takes 4 seconds to mix and 30 to set,
  and sells for twice those ingredients. Plain oil joins once hemp can be
  gathered. An infused oil joins once its plant can be gathered. A saved Air,
  Water, Earth, Fire, or Spirit Oil loads as Lavender, Jasmine, Sage,
  Cinnamon, or Frankincense Oil. Poultice tables press ten herb poultices, which take
  4 seconds to mix and 30 to set, and sell for twice their ingredients. The
  original is dried lavender, chamomile, and yarrow plus honey. The other nine
  are two dried herbs, one dye, and honey, named for that plant: peppermint,
  ginger, sage, eucalyptus, rose, juniper, mugwort, frankincense, and mandrake.
  A poultice joins the menu once its herbs can be dried and the ranch has honey.
  The oven opens at renown 8, with chickens. Bread, Pancakes, and Cake are
  each one item type. The base squares are required. Extra dried plants are
  optional squares with dashed borders, up to three for bread and cake and
  two for pancakes. Leaving them empty makes the plain bake; filling the
  extras of a known recipe makes that bake. Two extra squares cannot hold
  the same plant. Plain bread is an egg and dried wheat. Each of the ten
  magic breads adds two or three dried spices. Pancakes open with cows at
  renown 15. Plain pancakes are dried wheat, milk, and an egg. Each of the
  ten magic pancakes adds two dried spices or herbs. Cake opens when sugar
  cane does. Plain cake is dried sugar cane, milk, and two eggs. Each of the
  ten magic cakes adds two or three dried herbs. A bake takes 4 seconds to start and 30 to finish, and sells for
  twice its ingredients. Wheat and sugar cane keep the old plant ids
  `catnip` and `poinsettia`.
  The smelting table (renown 25) melts one metal ore into that metal's ingot
  (`ingot_copper`). Marble is not a metal and is not smelted. A melt takes 3
  seconds to start and 30 to finish, and the ingot sells for twice the ore.
  The jewelry table (renown 25) shapes ingots into a ring (1 ingot), base chain (2), or crown
  (10), 15 seconds plus 15 per ingot, worth twice the ingots. A ring or crown has an optional
  stone square. Leaving it empty makes the plain piece; filling it makes that piece with the stone.
  A necklace takes four base chains and one stone. A beaded bracelet takes
  one base chain and four of the same stone. A pendulum takes one base chain and one stone.
  Setting and assembling take 3 seconds of work and 30
  to finish, and sell for twice the pieces and stones used. Marble isn't a metal.
  Jewelry has no .tres files: `scripts/workshop/JewelryCatalog.gd` builds the
  item ("ring_gold", "chain_gold", "necklace_gold__ruby", "bracelet_gold__ruby", "pendulum_gold__ruby") and draws its icon from a pixel pattern
  tinted by metal and stone. The crafter
  lays up to 8 assigned plants on the drying tables, each centered in its
  half of the table (1 second at the line per plant). Rarer plants take longer
  (`WorkshopCatalog.drying_seconds`). When the time is up the herb
  turns dark brown and shrinks, then the pet puts a dried herb in the bag at
  twice the fresh plant's sale price. A dye brews from two dried plants of a
  dye herb into that color's bottle. The bottle is worth twice those dried
  plants, priced from the cheapest herb of that color. A level 1 pet works
  hemp for 30 seconds, then hemp brews for 3 minutes. Rarer plants scale both
  times by that plant's old brew time divided by hemp's old 15s.
  Pet workshop skill still shortens the work time.
  A candle takes three wax. A dye and an infused oil are optional. The dye
  picks the candle color, and the oil names the scent. The pet spends 2
  seconds pouring, then the candle sets (16s plain, 24s colored). It sells
  for twice the wax, dye, and oil it used. Tapping a herb, bottle, candle, or jar that is still waiting shows a bar
  with the time left; tapping anywhere else closes it. Crafting level
  shortens the drying, brew, candle, jar, and smelting timers. Adding a table
  that makes one recipe at a time: subclass `scripts/workshop/RecipeStation.gd`
  (kind, names, unlock level, tint, menu recipes, ingredients, timings) and
  list it in `WorkshopStations.recipe_stations()`. Saves (`recipe_tables`),
  the floor, the drop-up, the upgrades row, the idle sim, and the level-up
  popup all pick it up from there. Starting a craft schedules its collect on
  the workshop task list (`GameState.workshop_tasks`). A start joins that list
  when the slot is empty and the bag can pay for the recipe. A repeating
  table that is armed and short of ingredients stays off that list until
  the bag can pay. The pet works
  the list in order, skipping a job only while its table has no path.
- **`scenes/ranch/RanchHub`** — Ranch (formerly the apiary; save keys, the pet
  location, and the `beekeeping` job id keep the old names): the same grassy
  forest backdrop as the farm, with animals on a 5×9 grid
  (`RanchField`). Older saves used the farm's 6×7 grid; an animal that was on
  the removed right column moves to a free cell. It starts with one beehive; beehives are bought from
  `RanchUpgradesPanel` until the grid is full. Chickens can be bought from
  renown 8, and cows from renown 15. Each animal is a
  `GameState.apiary_hives` entry with a `kind`. The pet tends an animal for 10
  seconds (`RanchCatalog.TEND_SECONDS`), it waits 20 (`WAIT_SECONDS`), then the
  pet tends it again. A crescent moon sits on the pen only while the pet is
  tending or collecting there. After a wait, 25% of the time there is something to
  collect: a beehive makes honey (25%) or wax (75%), a chicken an egg, a cow milk. The pet
  spends 10 seconds collecting it, then 10 seconds tending. Ranching level
  shortens tend, wait, and collect together. Waits pause while no rancher is
  assigned. Edit Mode and Upgrades are small rectangles just above the hotbar.
  Edit Mode is where animals move: the yellow
  dots come up on every ranch cell as soon as edit mode starts, tapping an animal shakes it, and
  tapping another cell moves it there. An occupied cell swaps the two animals. While an animal is shaking,
  a red Sell button sits beside Edit Mode. The first tap arms it and the second
  sells that animal for 500 gold, and a ready product goes back in the bag.
  Older saves get their flower-plot seeds back in the bag.
- **`scripts/renown/`** — player renown: `RenownLevels` (55 levels, level L
  keeps the old 1100×1.09^(L-1) cost, eased from that full cost at level 1
  to half of it at level 78), `GameState.renown_xp`. Older saves keep the
  renown level and the fraction through that level. A shop sale
  grants 1 renown plus one for each time the item's base price doubles over a
  common plant's (a dandelion is 1, a love jar 10, a diamond 18; added in
  `IdleSim._sim_shop`). It's a log scale so pricey stones can't skip levels.
  A request pays twice the sum of those. `RenownBadge` (level + bar pinned top-left
  by `ForestTopHud.setup`; the gold counter on the top right matches its height), and `RenownMenu` (paper-framed page the badge
  opens: level, XP bar, XP until next level, sale multiplier, foraging
  level unlocked, total earned). Renown N unlocks foraging levels 1..N.
  Each level past 1 adds x0.1 to shop sale prices: a sale pays
  `ItemDefinition.sale_cost` (base price, set per item in `data/items`)
  x `GameState.get_sale_multiplier()` (`ItemShopCatalog.price_for`).
  A table tier then multiplies that by 1.0, 1.2, 1.4, 1.6, 1.8, or 2.0
  (`ItemShopCatalog.price_for_table`). Circle and Isis doubles apply after that.
  Live sales and away catch-up both use the table's saved tier.
  Every 60 seconds a stocked item has a chance to sell
  (`ItemShopCatalog.sale_chance`): 10% at renown 1, plus half a percent per
  level after that (37% at level 55).
- **`scripts/items/PlantCatalog.gd`** — each plant's harvest time (shared by
  foraging and farming; the player harvests at base time, pets faster with
  their farming level).
- **`scenes/foraging/ForagingHub`** — Foraging screen: plain background.
  Tapping a pet pauses the field and opens its card to swap that forager.
  Upgrades buys the second pet slot (renown 10) and the third (renown 20)
  for 1000 gold each, and the Upgrades button shows only while a slot can
  be bought. One pet forages until a slot is bought. The Pets list has one
  cell per bought slot: Send home on a filled cell, and Add pet on an empty
  cell to choose another pet. Foraging and mining have no Edit Mode button.
  Levels is a small paper rectangle on that same row. Opening it darkens the
  field and shows one paper row per unlocked level, each with a Go button.
  A tap outside an open overlay closes that overlay stack and returns to the
  scene. The tap does not also act on the scene.
- **`scripts/foraging/ForagingField.gd`** — entrance on the left, exit on the
  right, and scattered forage items. The entrance and exit are not drawn.
  Plants and pets share one Y-sorted layer: a pet whose feet are above a
  plant's base draws behind that plant, and a pet in front draws over it.
  Each pet walks to the nearest free item,
  harvests that one, then the next nearest (the item shakes while gathered).
  A crescent moon sits on the item only while a pet is gathering or mining it.
  Holding an item helps harvest it, and a gold star stays under that tap until the item is harvested or the hold ends.
  Each gain shows the item name with no outline, and successive labels cycle pastel yellow, blue, red, and purple. Shop sales use that same label for "Sold!" and the gold earned.
  A pet with no free item left walks over and helps finish an item another
  pet is already gathering.
  When the field is empty the pets leave at the exit and wait there. A pet
  already waiting at the exit stays put until every pet has arrived, then a
  new scatter appears. Mining uses the same loop with the entrance at the top and the
  exit at the bottom. Mining opens at renown 25 with one pet; the second and
  third mining slots can be bought then too, since renown 10 and 20 are already past.
  The mining Upgrades button shows only while one of those slots is still unbought. `ForageCatalog.HERBS` is the rarity order (common to rare). Each
  foraging level is three herbs in a row at 58/28/8, plus one mineral at 6%
  (`ForageCatalog.MINERALS`, salt on level 1 through diamond on the last level).
  The next level drops the 58% herb and adds the next rarest at 8%. 57 herbs
  make 55 levels. Renown N unlocks levels 1..N (the Levels menu shows only
  those). A plant find also drops that herb's seed 50% of the time. Minerals
  are colored ovals in `assets/minerals/` until they have their own art.
  `FarmCatalog` grows the same plants from seed
  (art in `assets/plants/`, 1 = small, 2 = medium, 3 = full grown).
- **`scenes/farm/FarmHub`** — Farm screen: forest grass, `FarmField` plot grid
  (6×7, left to right then down). The farm starts with 4 plots. Upgrades,
  a small rectangle above the hotbar, opens Farm Upgrades, where each new plot costs 1000 gold
  up to 42, and the second and third pet slots are bought for 1000 gold
  each after renown 10 and 20 open them. The Pets list sends a pet home
  and fills an empty slot. Tapping a plot pops a square above it (a plus until a seed is chosen,
  then that plant's picture and name). Tapping the square opens the seed list
  (`SeedMenu`, seeds in the bag) and the chosen seed is saved on that plot
  (`GameState.farm_assignments`). Edit Mode, beside Upgrades, is where
  plots move: the yellow dots come up on every farm cell as soon as edit mode starts,
  tapping a plot shakes it, and tapping another cell moves it there. An occupied cell swaps the two plots.
  The dots stay up after the swap until Edit Mode is pressed again.
  Plants and pets share one Y-sorted layer: a pet whose feet are above a
  plant's base draws behind that plant, and a pet in front draws over it.
  The pet plants that seed there whenever the plot is empty and the bag has
  one, and keeps the choice after harvest.
  Clear, at the top of that list, forgets the seed and puts a growing crop's
  seed back in the bag.
- **`scenes/spells/SpellsHub`** — Spells room, open from the start. Same floorboards and back wall as the shop. Five floor circles open the same cast menu. Each square's ingredient shows on its matching circle. While the spell is casting, all five circles glow and slowly fade through the rainbow together. A cast spends five different ingredients of one type and runs that spell's 2× benefit for seconds set by each item's rarity. The menu has the workshop count control, including 1, ∞, and the same hold steps. A counted order repeats the same ingredients, one cast after the previous ends. If an ingredient is short when the next cast is due, the order uses nothing, the 2× ends, and the menu status says Waiting for ingredients until the bag has them again. The room itself does not show that waiting line. Spell windows use the same away-work math as summoning-circle buffs, and overlap stays at 2×.
- **`scenes/item_shop/ItemShopHub`** — Item shop. The floor is the five wood
  floorboard variants from the top left of `interior_tiles_a.png`, drawn by
  `ShopFloorArt` at 2x. Above the walkable floor, the same back wall as the
  workshop replaces the floorboards. The pet and the tables share one Y-sorted layer:
  a pet whose feet are below a table's bottom edge draws in front of that
  table, and a pet behind that edge draws behind it. Tables sit on the same 6×8
  grid as the workshop, with no built-in aisle: empty cells are the pet's
  paths, and the pet stocks a table from any of the eight cells around it.
  A crescent moon sits on a table only while the pet is stocking it.
  A new game starts with 4 shop tables (`shop_table_count`). Saves that already
  stored a table count keep that count. Settings can put the shop back
  to those 4 tables; items on the bought ones return to the bag. Edit Mode
  shows Buy a table, which buys a regular Shop Table for 1000 gold, up to 48.
  Tables already bought at a higher tier keep that tier's sale bonus.
  Polished, Carved, Gilded, Crystal, and Royal tables add 20%, 40%, 60%, 80%,
  and 100% to the sale price, and each tier tints the table a different color.
  Each table can also raise its own sale price and renown per sale by 1% per
  purchase, from 100% up to 1000%. The next purchase costs 100 gold plus 1 gold
  for each level already bought on that upgrade. Fractional renown carries to
  the next sale. Tapping a table
  opens a menu the same size, shape, and color as a workshop table menu, and
  tints the shop darker. A back arrow like the item lists sits on the menu,
  and that arrow returns to the table menu. A tap outside the item list closes
  the list and the table menu and returns to the shop. The menu shows the table
  tier, the chosen item's name, the boosted sale price, owned quantity, and a
  square with the item picture, or a plus until an item is chosen. Upgrade table
  opens the sale and renown buttons. A table
  keeps the tier it was bought at. Edit Mode is where tables move:
  the yellow dots come up as soon as edit mode starts, tapping a table shakes
  it, and choosing a different cell moves it, or trades places with the table
  already there, so the player can leave a path. While a table is shaking, a
  red Sell button sits beside Edit Mode. The first tap arms it and the second
  sells that table. The dots stay up after the
  move until Edit Mode is pressed again.
  Sell pays half that table's tier price and puts anything on the table back
  in the bag. Table tiers are saved in `shop_table_tiers`; an older save with
  no tiers loads every table as a regular Shop Table. Per-table sale and renown
  levels are saved in `shop_sale_levels` and `shop_renown_levels`, and leftover
  renown in `shop_renown_carry`. Settings reset puts the
  shop back to 4 regular tables. Tapping
  the square opens `ShopItemList`, a paper menu the same size as the table
  menu. The top cell stays put and holds Filter by and Sort by. Filter by
  uses the item categories, plus Only items I have. That list stays inside
  the menu and scrolls when it is taller than the space left. A press and drag
  up or down anywhere on it, including on a filter button, scrolls the list
  with touch or mouse. A drag does not pick a filter; a plain tap still does.
  A tap on that open list does not also tap the item row under it.
  Sort by is A to Z,
  Quantity, or Price. The list shows every item this renown can produce
  (`ItemShopCatalog.sellable_ids`), including ones the bag has none of, at
  that table's sale price. The
  choice is saved on that table (`GameState.shop_assignments`). The pet
  stocks that item there when the table is empty, the bag has one, and a
  path reaches a cell beside it, and keeps the choice after it sells.
  Clear table, at the top of that list once the table has an item, forgets
  the item and puts whatever is on the table back in the bag.
- **`scripts/farm/FarmField.gd`** — farm pet loop: harvest ready plots, water
  dry ones, plant each empty plot's chosen seed. Plot growth is
  `GameState.farm_plots` (`{seed, watered_at}`); `FarmCatalog` derives the
  growth stage from time since watering (10 s per stage), so crops keep
  growing while the player is away. A short tap opens the plot's square;
  holding a ready flower harvests it, with a gold star under that tap.
  A crescent moon sits on a plot only while a pet is planting, watering, or
  harvesting it, clear of that star.
- **`scripts/ui/GuidePanel.gd`** — home-menu guide. The contents page is a list of
  topic buttons, including Achievements. That page lists each workshop station
  in its own card, with the discovered recipe count. A station with nothing
  made yet hides its name and count behind question marks.
- **`scripts/ui/HomeButtonCatalog.gd`** — home menu button ids and names, and which
  can go on the hotbar. The 4-column menu reads top to bottom: Home, Inventory,
  My Pets, Guide; Challenges, Adventure, Adopt, Foraging; Farm, Workshop, Ranch,
  Fashion; Mining, Shop, Spells, Boons; Character, Settings, Edit Hotbar.
- **`scripts/ui/BoonsPanel.gd`** — home-menu Boons page, locked until renown 50.
  Same size as the home menu. A tab appears for a god only after that god's
  statue stone can be harvested: Persephone, Selene, Isis, Diana, Hecate,
  Aphrodite. Opens on the first unlocked god. Each tab starts with
  a tall oval statue, dark grey until rocks fill it from the bottom in off-white.
  The line under the statue is rocks given over 10000. Build spends that god's
  stone; holding it ramps from 1 to 5, then 10, then 100. A god's tab stays
  hidden until that stone can be harvested. Persephone wants rose quartz,
  Selene moonstone, Isis lapis lazuli, Diana jade, Hecate obsidian, and Aphrodite
  amethyst. After the statue is built, the rock count and Build button go away.
  Each favorite item gets its own Offer button that spends a bundle of 100.
  The line under the statue then shows offering points toward the next level.
  Above the chance line, one short line names what that boon does. Small text
  at the bottom names the current and next level chances, such as 1% -> 2%,
  or "fully leveled up!". Levels, leftover XP, statue counts, favorite lists,
  and the XP curve live in `scripts/boons/BoonCatalog.gd` and save on `GameState`.
  Level L keeps the old 40×1.08^L cost, eased from that full cost at level 0
  to half of it at level 99. Older saves keep the boon level and the fraction
  through that level.
  God 1 doubles farm and forage plants, god 2 doubles forage rocks, god 3
  doubles a shop sale's gold, god 4 doubles ranch goods from hives, chickens,
  and cows, god 5 doubles output from every workshop table that makes
  items, and god 6 gives those same workshop tables a chance to run at 2x
  speed. Level N is an N% chance. Live screens and `IdleSim` catch-up both
  roll those chances.
- **`scripts/renown/RenownUnlocks.gd`** — for each renown level, which jobs are open
  and which items that level can produce. Foraging is open from level 1.
  Renown 2 opens the farm, 3 the workshop's drying station, 5 dyes, 6 the ranch,
  7 candles, 8 chickens and the oven, then incense at 9, bath bombs at 11, oils at 13, poultices and cows at 15,
  spell jars at 17, rune sets at 19, the smelting table and jewelry table at 25, and Boons at 50. Fresh plants, their
  seeds, and the minerals on foraging levels 1..N are available as soon as
  they drop. Dried plants, dyes, wax, honey, candles, and jars are added
  only after the station that makes them is open.
- **`scripts/challenges/ChallengeCatalog.gd`** — 500 challenges in a fixed order,
  starting with early forage and shop goals and adding each station as its
  renown unlock arrives. Counting goals (collect, sell, shop-table upgrades)
  track progress made while that challenge is active, including away progress.
  Ownership goals (pets, shop tables) complete if the count is already met.
  A challenge whose unlock renown is not reached stays current and the menu
  says it is waiting. Each finished challenge awards 1 challenge point.
  Nine repeatable benefits cost 1 point and add 1%, up to 500 purchases:
  sale price, renown earned, workshop speed, foraging speed, mining speed,
  farm growth, ranch speed, pet experience, and boon offering XP. They apply
  in the same live and away paths as the matching rates, and they are saved.
  Old saves that still have a requests board load with challenges at the start.
  A saved hotbar button `requests` becomes `challenges`.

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
