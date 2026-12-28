class_name SpellSeekerConfig
extends Resource

enum TileMode {
	NUMBERS,
	SYMBOLS,
}

enum StepMode {
	INTEGER_STEP,
	SEQUENCE_STEP,
}

@export var tile_mode: TileMode = TileMode.NUMBERS
@export var step_mode: StepMode = StepMode.INTEGER_STEP
@export var tile_values: Array[int] = []
@export var sequence_values: Array[int] = []
@export var tile_symbols: Array[String] = []
@export var sequence_symbols: Array[String] = []
@export var sequence_label: String = ""
## Each run follows one factor's multiples. Every tile is one of those multiples.
@export var multiples_mode: bool = false
@export var grid_cols: int = 6
@export var grid_rows: int = 7
@export var number_min: int = 1
@export var number_max: int = 4
@export var points_per_tile: int = 10
@export var score_goal: int = 2000
@export var endless_mode: bool = false
@export var curses_enabled: bool = false
@export var initial_cursed_count: int = 1
@export var shuffle_max_new_cursed: int = 3
@export var gold_tiles_enabled: bool = false
@export var gold_spawn_roll_max: int = 3
