# Painting the cottage interior (Godot only)

## Setup

- TileSet: `assets/home/craftpix/interior_tileset.tres` (auto-built on first open)
- Scene: `scenes/cottage/CottageInterior.tscn` (instanced in `CottageInteriorHub`)
- Tile size: **16×16 px**

### Regenerate the TileSet after asset changes

```
Godot_v4.7-stable_win64.exe --headless --path . -s res://tools/build_interior_tileset_cli.gd
```

## Paint in the editor

1. Open **`scenes/cottage/CottageInteriorHub.tscn`** (or `CottageInterior.tscn` directly).
2. Select a **TileMapLayer** under `CottageInterior` (start with `Floor`).
3. Open the **TileSet** panel at the bottom.
4. Choose tiles from: **walls_floor**, **interior**, **doors_windows**.
5. Paint inside the **yellow rectangle** — that is your room bounds (16×20 tiles).

### Guides on screen

| Overlay | Color | Meaning |
|---------|-------|---------|
| Yellow rectangle | Warm yellow | Paint your room inside this area |
| Cyan rectangle | Light blue | Exit door — walk here to return outside |

On the **forest clearing** (`CottageHub`), a **green rectangle** marks the cottage front door — walk there to enter the interior.

### Layer order (bottom → top)

| Layer | Use |
|-------|-----|
| `Floor` | Wood / stone floor (`walls_floor` atlas) |
| `FloorDetail` | Rugs, floor accents |
| `Walls` | Wall tiles (`walls_floor` atlas) |
| `Windows` | Windows and doors (`doors_windows` atlas) |
| `Objects` | Furniture, clutter (`interior` atlas) |
| `Foreground` | Optional front props |

### Reference layout

See `assets/home/craftpix/tiled/interior1.tmx` in Tiled for a full example room from the Craftpix pack.

## Walking in and out

- **Outside → inside:** Walk to the green door zone on the cottage front, in `CottageHub`.
- **Inside → outside:** Walk to the cyan exit zone at the bottom of the interior map.

Adjust door zones on `ForestClearing` or `CottageInterior` in the Inspector:

- `door_zone_tiles` — which tiles trigger the transition
- `door_spawn_tile` — where the player appears after entering
