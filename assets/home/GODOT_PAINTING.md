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
4. Choose tiles from the atlas tabs: **grass**, **exterior**, **house**, **trees**.
5. Paint on the selected layer.

### Layer order (bottom → top)

| Layer | Use |
|-------|-----|
| `Ground` | Base grass / dirt |
| `GroundDetail` | Flowers, small grass clumps |
| `Paths` | Dirt paths (exterior atlas) |
| `Props` | Fences, rocks, outdoor clutter |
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

## Atlas guide

- **grass** → `ground_grass_details.png`
- **exterior** → paths, fences, outdoor props
- **house** → cottage walls/roof
- **trees** → animated tree sheet (wind frames can be set up later in TileSet editor)
