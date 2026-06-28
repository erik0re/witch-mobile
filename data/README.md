# Adding a new adventure level

1. In Godot: right-click `scenes/match3/Match3LevelBase.tscn` → **New Inherited Scene**
2. Save as `scenes/levels/your_level_name.tscn`
3. Customize pit art, board size, gem count, and lava tuning in the editor
4. Create `data/levels/your_level_name.tres` pointing at the new scene
5. Add the level resource to a `LocationDefinition` in `data/locations/`

Each level is its own scene. Shared logic lives in `Match3LevelBase` and its child scripts.
