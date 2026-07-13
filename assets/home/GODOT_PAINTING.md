# Painting the forest clearing (Godot only)

## Setup (already done in project)

- TileSet: `assets/home/craftpix/forest_tileset.tres`
- Scene: `scenes/cottage/ForestClearing.tscn` (instanced in `CottageHub`)
- Tile size: **16×16 px**

### Regenerate the TileSet after asset changes

From the project folder:

```
Godot_v4.7-stable_win64.exe --headless --path . -s res://tools/build_forest_tileset_cli.gd
```

Or in the editor: **File → Run…** → `tools/build_forest_tileset_cli.gd`

## Paint in the editor

1. Open `scenes/cottage/CottageHub.tscn` (or `ForestClearing.tscn` directly).
2. Select a **TileMapLayer** under `ForestClearing` (e.g. `Ground`).
3. At the bottom, open the **TileSet** panel (with that layer selected).
4. Choose tiles from the atlas tabs: **grass**, **exterior**, **house**, **trees**, plus your custom sheets:
   - **custom_ground** — ground / path / flowers
   - **custom_trees** — trees & large bushes
   - **custom_bushes_wall** — bushes & stone wall
5. Paint on the selected layer.

### Layer order (bottom → top)

| Layer | Use |
|-------|-----|
| `Ground` | Base grass / dirt |
| `GroundDetail` | Flowers, small grass clumps |
| `Paths` | Dirt paths (exterior atlas) |
| `Props` | Fences, rocks, outdoor clutter, bushes, stone wall |
| `House` | Cottage tiles |
| `Trees` | Tree trunks / canopies |
| `Foreground` | Optional front trees (draw over witch later) |

### Tips

- Start with **Ground** only — fill a 20×28 tile rectangle with grass.
- Add **Trees** on the left/right edges to frame a clearing.
- Put the **House** layer center-top; leave grass in front for a path.
- Use **View → Grid** and snap while painting.
- The map uses a fixed zoom (`ForestClearing → screen_tile_size`, default **48** = each 16px tile appears 48px on screen). Raise it for more zoom (e.g. 56–64).
- A **yellow guide rectangle** shows the target paint area in the editor (`ForestClearing → show_map_bounds`). Toggle **show map bounds in game** to preview it while running (F5).
- A **green guide rectangle** marks the cottage front door (`ForestClearing → door_zone_tiles`). Walk there in-game to enter the interior (`CottageInteriorHub`).

## Interior

See `assets/home/INTERIOR_PAINTING.md` for painting the inside of the cottage.

## Atlas guide

- **grass** → `ground_grass_details.png`
- **exterior** → paths, fences, outdoor props
- **house** → cottage walls/roof
- **trees** → animated tree sheet (wind frames can be set up later in TileSet editor)
- **custom_ground** → your ground / path / flower sheet (**10×10** atlas cells)
- **custom_trees** → your tree & bush sheet (**10×10** atlas cells)
- **custom_bushes_wall** → your bushes & stone wall sheet (**10×10** atlas cells)

> Note: Procreate exports these sheets upscaled (~14×). They are downscaled with a locked grid so each of your **10×10 art tiles** becomes exactly one **10×10** atlas cell. Craftpix atlases stay **16×16**. Map cells are still 16×16, so custom tiles sit centered in each cell.
