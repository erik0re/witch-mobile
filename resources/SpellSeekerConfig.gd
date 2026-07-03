class_name SpellSeekerConfig
extends Resource

enum TileMode {
	NUMBERS,
	SYMBOLS,
}

@export var tile_mode: TileMode = TileMode.NUMBERS
@export var grid_cols: int = 6
@export var grid_rows: int = 7
@export var number_min: int = 1
@export var number_max: int = 4
@export var points_per_tile: int = 100
@export var score_goal: int = 2000
@export var curses_enabled: bool = false
@export var initial_cursed_count: int = 1
@export var shuffle_max_new_cursed: int = 3
@export var gold_tiles_enabled: bool = false
@export var gold_spawn_roll_max: int = 3
