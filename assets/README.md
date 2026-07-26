# Art assets for Witch Mobile

Export finished art from Procreate as **PNG** and place files in the subfolders below.
Keep `.procreate` source files on your iPad only — Godot cannot import them.

## Folder guide

| Folder | Contents |
|---|---|
| `characters/` | Witch poses (`witch_idle.png`, `witch_scared.png`) |
| `tiles/` | Top-down world tiles (grass, dirt, paths, trees) |
| `match3/` | Gem sprites (`earth_sign.png`, etc.), potions in `match3/potions/` |
| `adventure/` | Pit backgrounds, lava overlays, hazard props |
| `map/` | Map background (`map_background.png`), location pins (`icon_frog.png`, `icon_crow.png`) |
| `home/craftpix/` | Craftpix top-down home pack — artwork16 TileSet (`artwork16_tileset.tres`) and sprites for Forest Home / Forest Two. Extra atlases: `interior_tiles_a/b.png` (16×16 interiors), `mushroom_house.png`, `hobbit_houses.png` |
| `cottage/pet_seller/` | Pet Keeper idle frames (`idle_1.png` … `idle_4.png`) |
| `cottage/npc/` | Forest Two villager idle frames (`idle_1.png` … `idle_4.png`) |
| `cottage/npc_villagers/` | Additional Forest Two talkable villagers (`villager_1.png` … `villager_5.png`) |
| `witchy_wings/` | Witchy Wings backdrop — `sky_texture.png`, `cloud.png`, `hills_background.png`, `fireflies.png`, cloud-ride textures |
| `ui/` | Buttons, panels, gold icon; stretchable menu frame (`menu_panel.png`) |
| `fonts/` | Optional `.ttf` font |

## Export sizes (recommended)

- **World tiles:** 48×48 or 64×64 px, seamless where tiles repeat
- **Match-3 gems:** 128×128 px square, transparent background (`gem_red`, `gem_blue`, `gem_green`, `gem_yellow`, `gem_purple`)
- **Witch character:** 256×320 px (`witch_idle`, `witch_scared`)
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

## Forest TileMap atlases (scene builder)

Forest Home / Forest Two / Home Interior share `artwork16_tileset.tres`. Extra 16×16 sheets:

| Atlas id | Texture | Use |
|---|---|---|
| 9 | `sprites/interior_tiles_a.png` | Interior brick / windows / beams |
| 10 | `sprites/interior_tiles_b.png` | Interior walls / paneling |
| 11 | `sprites/mushroom_house.png` | Mushroom house prop |
| 12 | `sprites/hobbit_houses.png` | Hobbit mounds + door |

**Home Interior** (`scenes/cottage/HomeInterior.tscn`): open this scene (or `HomeInteriorHub.tscn`) to paint floors/walls with atlases 9–10. Walking into the orange door zone on Forest Home loads this map; its orange exit zone returns you outside.

In the Godot TileMap editor, open the tileset atlas picker and select those sources to paint.

## Animation (later)

For sprite sheets, export frames in a horizontal strip with equal frame sizes.
Use Godot `AnimatedSprite2D` or `SpriteFrames` resource.
