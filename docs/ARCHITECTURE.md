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
| `scenes/world_map/` | Overworld map / level select |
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
  character appearance, pets, furniture per interior, tilled farm cells per
  scene, daily flags, plus *transient handoff* state used during scene changes
  (pending spawn tile/facing, pending return hub, pending shop name).
  `save()` / `_load_save_data()` serialize to JSON in `user://`.
- **`GameClock`** (`autoload/GameClock.gd`) — device-local wall clock. Emits
  `minute_changed` / `period_changed` (dawn/day/dusk/night); drives NPC
  schedules and forest UI tinting. Time is never saved — it is re-read from the
  device.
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
             │  exit zone east
             ▼
         ForestTwoHub (ForestTwo map, streamed 512×512 tiles)
             │  door zones
             ▼
         HomeInteriorHub / ShopHomeHub / ShopInteriorHub (interiors)
             │
         WorldMap ──► minigame setup scenes ──► minigames
```

Travel between maps is a *handoff*: the departing scene writes
`GameState.set_pending_spawn(tile)` / `set_pending_facing(...)` (and for shops,
`set_pending_return_*`), then calls `SceneManager.go_to(...)`. The destination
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
  map-scene behaviors used by interiors *and* forests:
  `sync_zone_guide(map, guide_name, rect, colors, show)` pushes zone data into
  a `ForestZoneGuide` child; `apply_pending_spawn(map, default_tile,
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

### Interiors (shared base classes)

- **`scenes/cottage/InteriorMapBase.gd`** (`class_name InteriorMapBase`) — the
  common interior map: exports (map size, screen tile size, bounds/exit-zone
  debug guides), tileset ensure, viewport fit, walkable-rect API consumed by
  the player (`get_walkable_rect_tiles`, `get_tile_size`,
  `get_blocking_tile_layer_names`, `get_camera_padding_tiles`), exit-zone
  edge-triggered travel, pending-spawn application, and furniture-manager
  setup. Subclasses override small hooks: `_build_interior()`,
  `_furniture_scene_id()`, `_furniture_bed_tile()`, `_default_spawn_tile()`,
  `_on_exit_zone_entered()`, `get_walkable_rect_tiles()`.
  - `HomeInterior.gd` — the player's home; exits to `CottageHub`.
  - `ShopHome.gd` — Ash's hand-painted shop; walkable rect can expand to
    painted Floor tiles; exits via pending-return.
  - `ShopInterior.gd` — generated shop interiors, layout seeded from the
    visited shop's name (`InteriorLayoutGenerator`); exits via pending-return.
  - Note: subclass export defaults that differ from the base are set in
    `_init()` (e.g. `ShopHome` map size 16×24). Scene files don't store values
    equal to script defaults, so `_init()` is what keeps them correct.
- **`scenes/cottage/InteriorHubBase.gd`** (`class_name InteriorHubBase`) — the
  common interior hub: gold/welcome labels, camera + profile buttons,
  `TouchJoystick` creation, furniture-manager signal wiring, placement
  locking. Subclasses only override `_map_node_name()` and `_welcome_text()`
  (`HomeInteriorHub`, `ShopHomeHub`, `ShopInteriorHub`).
- **`scenes/cottage/InteriorFurnitureManager.gd`** — owns movable furniture
  (bed etc.) per interior, persisting through `GameState` keyed by the map's
  `_furniture_scene_id()`.
- **`scripts/cottage/InteriorLayoutGenerator.gd`** — procedural interior
  floors/walls/windows used by generated interiors.

### Forests (exteriors)

`ForestHome.gd` (the cottage clearing) and `ForestTwo.gd` (the big streamed
forest) are standalone `@tool` maps sharing the same helpers (`TileMath`,
`CottageMapLib`, `Artwork16TileSetBuilder.ensure_map_tileset`) but keeping
their own exports and zone logic (ForestHome has an exit zone + a door zone;
ForestTwo has a return zone and plot/settlement systems).

Their hubs share chrome through **`ForestHubBase`**
(`scenes/cottage/ForestHubBase.gd`): adventure button, gold/top HUD, area-map
overlay, profile menu, camera zoom, and the touch joystick. Subclasses only
override hooks (`_map_node_name`, `_forest_area_id`, optional FPS / input
blocking) and keep map-specific systems locally:

- `CottageHub.gd` — thin; names Forest Home + area id `"home"`.
- `ForestTwoHub.gd` — dialogue, NPC talk prompts, pet-seller / Ash shop
  flows, and outdoor décor placement on top of the shared chrome.

Wand-mode HUD lives on `CottagePlayer` (not the hub), so both forests get it
automatically.

## 6. Chunk streaming (ForestTwo)

ForestTwo is 512×512 tiles; everything visual streams in around the player.

- **`scenes/cottage/ForestChunkStreamer.gd`** — divides the map into chunks
  (`chunk_size_tiles`), tracks the player's chunk, and loads/unloads
  TileMapLayer cells per chunk. Emits per-chunk callbacks that `ForestTwo.gd`
  forwards to the sub-systems below.
- **Scatters** — `ForestTreeScatter`, `ForestFlowerScatter`,
  `ForestEdgeBushScatter` (`scripts/cottage/`): deterministic, seed-based
  decoration per chunk (`scatter_chunk` / `clear_chunk`). Nothing scattered is
  saved — the seed regenerates it.
- **`scripts/cottage/FarmPlotTillage.gd`** — wand-hoe farm plots. Builds a
  private one-tile `TileSet` by downscaling the 32×32 `farm_plots.png` dirt
  cell to the 16px grid, paints a dedicated `FarmPlots` TileMapLayer, and
  persists tilled cells in `GameState.farm_tilled` (per scene id, coordinates
  as `cell_key` strings). In ForestTwo it runs in streaming mode (only cells
  in loaded chunks are painted); in ForestHome it paints everything at once.
- **`scripts/cottage/ForestPlotManager.gd` / `ForestPlotCatalog.gd`** — the
  NPC settlement: plot records, house props (`ForestHouseProp`), shop
  fronts, and NPC schedule data (windows come from `GameClock`). Houses and
  their NPCs stream with their chunk.
- **`scripts/cottage/ForestDecorManager.gd`** — player-placed outdoor decor,
  persisted through `GameState`.
- **`ForestTileCollision.gd`** — static blocked-tile queries against the
  map's blocking layers (walls, furniture, props).

The streaming rule of thumb: *visuals stream, state persists*. Any chunk
unload only frees nodes/cells; the authoritative data stays in `GameState` or
in deterministic seeds.

## 7. Actors

- **`scenes/cottage/CottagePlayer.gd`** — joystick/keyboard movement,
  map-bounds clamping (reads the walkable-rect API from whatever map it is
  parented to), camera zoom cycling, facing with hysteresis
  (`FACING_KEEP_BIAS` keeps the current axis so diagonals don't flicker), and
  **wand mode**: a 3×3 target-tile highlight around the player; tapping a tile
  faces the player toward it, plays the wand animation, and applies the
  current tool (currently the hoe → `FarmPlotTillage.toggle`).
- **`scenes/cottage/ForestNpc.gd`** — schedule-driven villagers (walk
  waypoints, talk bubbles). Facing uses the same
  `CharacterPartCatalog.human_walk_state()` mapping as the player, without
  hysteresis (waypoint motion doesn't jitter).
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

Used by: `CottagePlayer`, `ForestNpc`, character creation preview, match3
chase actors, and the witchy-wings rider.

## 9. Save system

`GameState` is the single owner of persistence:

- `_to_save_data()` / `_load_save_data()` map fields ⇄ one JSON dictionary.
- World state: gold, appearance, pets, per-interior furniture, outdoor decor,
  farm-tilled cells (`farm_tilled[scene_id][cell_key] = true`), daily flags.
- One-time migrations run on load (e.g. beds-right-wall migration, legacy
  palette remapping in `CharacterAppearance.from_dict`).
- Transient handoff fields (pending spawn/facing/return/shop-name) are *not*
  saved; they are consumed by the next scene's `_ready()`.

## 10. Minigames

Each minigame is self-contained under its scene folder, entered from setup
scenes routed by `SceneManager` consts:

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
- **`scripts/ui/ForestTopHud.gd`**, `scenes/ui/ForestAreaMapOverlay.gd`,
  `PlayerProfileMenu` — top status bar (incl. the broom adventure button),
  bottom hotbar, area map, profile/emote/inventory.
- **`scripts/ui/Hotbar.gd`** — bottom hotbar (home + up to 4 chosen buttons);
  tracks which buttons are shown and which are permanent (home can't be
  removed). Chosen buttons persist in `GameState.hotbar_buttons`.
- **`scripts/ui/HomeMenuOverlay.gd`** — home button's dimmed overlay with the
  centered HomeMenu button grid; closes on home again or a tap outside the
  panel. Edit Hotbar resets the hotbar and pulses choosable buttons until 4
  are picked. Inventory and My Pets swap the panel for a cell list page.
- **`scripts/ui/CellList.gd`** — drag-scrolled column of `inventory_cell`
  rows; `InventoryList` (items + quantities) and `PetList` (owned pets) fill it.
- **`scenes/pet_jobs/PetJobHubBase.gd`** — shared base for screens a pet is
  assigned to (Foraging, Farm): HUD + hotbar and a centered "Choose a pet"
  button while the job has no pet (the home menu's orange Home button, which
  can also go on the hotbar, returns to Forest One); picking from the My Pets list
  assigns it (`GameState.start_foraging` / `start_farming` set the pet's
  `location` and the job's active flag; the job's previous pet goes home).
  Pets whose location is `home` wander outside the stump house in Forest One.
  `scripts/cottage/ScriptedPet.gd` is a CottagePet without the wander AI.
- **`scenes/foraging/ForagingHub`** — Foraging screen: plain background.
  Tapping the pet pauses it and reopens the list to swap foragers.
- **`scripts/foraging/ForagingField.gd`** — generated left-to-right path
  (`path_tile.png`) + scattered forage items; the pet walks it on a loop and
  gathers items within its radius into the bag (the item shakes while
  gathered). `ForageCatalog` lists the items (lavender: 2 s, 50% seed).
- **`scenes/farm/FarmHub`** — Farm screen: forest grass, `FarmField` plot grid
  (4×5) and the `SeedMenu` drop-up above the hotbar (checked seeds are saved
  in `GameState.farm_seed_checks`).
- **`scripts/farm/FarmField.gd`** — farm pet loop: harvest ready plots, water
  dry ones, plant checked seeds into empty plots. Plot data is
  `GameState.farm_plots` (`{seed, watered_at}`); `FarmCatalog` derives the
  growth stage from time since watering (10 s per stage), so crops keep
  growing while the player is away.
- **`scripts/ui/HomeButtonCatalog.gd`** — home menu button ids/icons and which
  can go on the hotbar.

## 12. Tools and asset pipeline (`tools/`)

These are development-time scripts, not shipped code:

- `bake_character_anchors_cli.gd` / `verify_character_anchors_cli.gd` /
  `verify_npc_anchors_cli.gd` — measure and verify the character anchor store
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
  (`InteriorMapBase`, `InteriorHubBase`), static libraries for cross-family
  helpers (`TileMath`, `CottageMapLib`, `Artwork16TileSetBuilder`). Virtual
  hook methods are prefixed the same as private methods and documented at the
  bottom of the base class.
- **Character layout**: anchors only; re-bake with the CLI tools rather than
  nudging pixels in code.
- **Streaming**: visuals stream per chunk; persistent state lives in
  `GameState`; decorative state regenerates from seeds.
- **Exports + inheritance**: when a subclass needs a different default for an
  inherited `@export`, set it in `_init()` (scene files only store values
  that differ from script defaults).

## 14. Known trade-offs / future work

- `GameState` is intentionally a single god-object save file. If it keeps
  growing, split serialization into per-system sub-dictionaries.
- The SW `wand_wave` −1px compensation (`human_sw_wand_wave_body_nudge`)
  papers over a mirror offset in the source art; fixing the art would remove
  the code.
