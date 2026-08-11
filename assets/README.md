# Art assets for Witch Mobile

Export finished art from Procreate as **PNG** and place files in the subfolders below.
Keep `.procreate` source files on your iPad only — Godot cannot import them.

## Folder guide

| Folder | Contents |
|---|---|
| `characters/` | Layered human body (`customization_v3/`) + face anchors |
| `tiles/` | Top-down world tiles (grass, dirt, paths, trees) |
| `match3/` | Gem sprites (`earth_sign.png`, etc.), potions in `match3/potions/` |
| `adventure/` | Pit backgrounds, lava overlays, hazard props |
| `map/` | Map background (`map_background.png`), location pins (`icon_frog.png`, `icon_crow.png`) |
| `home/craftpix/` | Craftpix top-down home pack — artwork16 TileSet (`artwork16_tileset.tres`) and sprites for Forest Home / Forest Two. Extra atlases: `interior_tiles_a/b.png` (16×16 interiors), `mushroom_house.png`, `hobbit_house_1/2/3.png`, `forest_tree_1..5.png` + matching `_shadow.png` |
| `cottage/pet_seller/` | Pet Keeper idle frames (`idle_1.png` … `idle_4.png`) |
| `cottage/pets/cat/` | Cat sit idle (`idle_1..3`) + walk-right (`walk_1..8`) |
| `cottage/pets/toad/` | Toad idle (`idle_1`) + jump-right (`jump_2..4`; cycle idle→2→3→4) |
| `cottage/npc/` | Forest Two villager idle frames (`idle_1.png` … `idle_4.png`) |
| `cottage/npc_villagers/` | Additional Forest Two talkable villagers (`villager_1.png` … `villager_5.png`) |
| `witchy_wings/` | Witchy Wings backdrop — `sky_texture.png`, `cloud.png`, `hills_background.png`, `fireflies.png`, cloud-ride textures |
| `ui/` | Buttons, panels, gold icon; stretchable menu frame (`menu_panel.png`); UI font Poco (`ui/fonts/poco/`); woodland UI kit (branches panels, wood/paper textboxes, signs, counters, buttons) |
| `fonts/` | Legacy optional fonts (unused; project uses `ui/fonts/poco/`) |

## Export sizes (recommended)

- **World tiles:** 48×48 or 64×64 px, seamless where tiles repeat
- **Match-3 gems:** 128×128 px square, transparent background (`gem_red`, `gem_blue`, `gem_green`, `gem_yellow`, `gem_purple`)
- **Human character layers:** 32×64 px PNGs under `characters/customization_v3/`
- **UI buttons:** 2× display size (e.g. 240 px wide for a 120 pt button)
- **Full backgrounds:** export at 780×1688 px or larger for Retina (390×844 logical ×2)

## Export checklist

1. Transparent PNG for characters, gems, UI, and props
2. Opaque PNG for full-screen backgrounds (if no transparency needed)
3. One asset per file, `snake_case` names with category prefix
4. Do not bake gameplay text into UI images — use Godot labels instead
5. Commit `.import` sidecar files alongside PNGs

## Swapping placeholders

Colored rectangles in scenes are placeholders. When art is ready:

1. Drop PNG into the matching `assets/` subfolder
2. In Godot, select the placeholder node and assign the texture on `Sprite2D`, or update TileSet tiles
3. Adjust scale/position in the scene if needed

## Character face anchors

`characters/anchors/human_anchors.tres` stores baked per-frame **face** and
**scalp** points (32x64 texture pixels) for the layered human body.

- Eyes: `face_anchor - eye opaque center`
- Hair: `scalp_anchor - top-hair opaque center` (keyed per hair style)

Re-exporting eye/hair art with different padding self-corrects against the
baked points. Edit Vector2 values in the `.tres` to tune; re-running bake
overwrites hand edits.

- Rebake: `Godot ... --headless --path . -s res://tools/bake_character_anchors_cli.gd`
- Verify: `... -s res://tools/verify_character_anchors_cli.gd`

Authoring contract: shared 32x64 canvas; keep face/scalp registration
consistent within a facing. Currently baked: front + SE/SW idle and
side-walk (hair styles 1–4). Other facings still use legacy nudge tables
in `CharacterPartCatalog.gd`.

## Forest TileMap atlases (scene builder)

Forest Home / Forest Two / Home Interior share `artwork16_tileset.tres`. Extra 16×16 sheets:

| Atlas id | Texture | Use |
|---|---|---|
| 9 | `sprites/interior_tiles_a.png` | Interior brick / windows / beams |
| 10 | `sprites/interior_tiles_b.png` | Interior walls / paneling |
| 11 | `sprites/mushroom_house.png` | Mushroom house prop |
| 12 | `sprites/hobbit_house_1.png` | Hobbit house variant 1 |
| 13 | `sprites/paths.png` | Transparent dirt paths (32×32 cells, 8×8 sheet) |
| 14 | `sprites/hobbit_house_2.png` | Hobbit house variant 2 |
| 15 | `sprites/hobbit_house_3.png` | Hobbit house variant 3 |
| 16 | `sprites/forest_tree_1.png` | Forest tree 1 — paint Physics layer 0 on trunk tiles |
| 17 | `sprites/forest_tree_2.png` | Forest tree 2 |
| 18 | `sprites/forest_tree_3.png` | Forest tree 3 |
| 19 | `sprites/forest_tree_4.png` | Forest tree 4 |
| 20 | `sprites/forest_tree_1_shadow.png` | Soft ground shadow for tree 1 |
| 21 | `sprites/forest_tree_2_shadow.png` | Soft ground shadow for tree 2 |
| 22 | `sprites/forest_tree_3_shadow.png` | Soft ground shadow for tree 3 |
| 23 | `sprites/forest_tree_4_shadow.png` | Soft ground shadow for tree 4 |
| 24 | `sprites/forest_tree_5.png` | Small flower tree |
| 25 | `sprites/forest_tree_5_shadow.png` | Soft ground shadow for flower tree |
| 26 | `sprites/farm_plots.png` | Transparent farm plots (32×32 cells) |

**One room home** (`scenes/cottage/HomeInterior.tscn`): open this scene (or `HomeInteriorHub.tscn`) to paint floors/walls with atlases 9–10. Walking into the orange door zone on Forest Home loads this map; its orange exit zone returns you outside. Generated Forest Two shops (Builder / Plant / Pet) use the same one-room layout at runtime.

**Shop home** (`scenes/cottage/ShopHome.tscn`): Ash’s editable shop interior (**16×24** tiles — twice as tall as one-room homes). Open `ShopHome.tscn` (or `ShopHomeHub.tscn`) and paint Floor / Walls / WallDetail / Furniture / Decor / Foreground. **Walls and Furniture layer tiles are solid** (player can’t walk through). Use WallDetail / Decor for non-blocking trim. Orange exit zone (south) returns to Forest Two. Enter via the Witch Shop door outdoors. After layout is painted, we can bake/strip like other authored maps if needed.

In the Godot TileMap editor, open the tileset atlas picker and select those sources to paint.

**Tree trunk collision:** open `artwork16_tileset.tres` → select atlas `forest_tree_1`…`forest_tree_5` → pick the trunk/base tile(s) → Paint → **Physics** (layer 0) and draw the collider. Scatter bakes those polygons onto each tree (matched to its scale/flip). Fallback stump box is used until a physics polygon exists.

## Animation (later)

For sprite sheets, export frames in a horizontal strip with equal frame sizes.
Use Godot `AnimatedSprite2D` or `SpriteFrames` resource.
