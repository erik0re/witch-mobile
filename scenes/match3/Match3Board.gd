class_name Match3Board
extends Control

signal match_resolved(gem_count: int, combo: int)
signal board_busy_changed(is_busy: bool)
signal drain_path_opened
signal move_committed

const EMPTY := -1
const LAVA_GEM := 5
const MATCH_GEM_TYPES := 5
const MIN_GRID_WIDTH := 6
const MAX_GRID_WIDTH := 48
const ENDLESS_MAX_GRID_WIDTH := 200
const MIN_GRID_HEIGHT := 6
const MAX_GRID_HEIGHT := 20
const MIN_CELL_SIZE := 32
const MAX_CELL_SIZE := 128
const GRID_GAP := 1
const GEM_DRAW_SCALE := 1.0
const GEM_ART_FILL_FALLBACK := 0.78
const DRAG_AXIS_LOCK := 6.0
const DRAG_COMMIT_RATIO := 0.25
const SWAP_ANIM_DURATION := 0.18
const SNAP_ANIM_DURATION := 0.12
const MATCH_FLASH_DURATION := 0.12
const MATCH_POP_DURATION := 0.18
## 1.0 = normal; 1.5 ≈ lighten halfway toward white (symbol stays readable).
const MATCH_FLASH_BRIGHTNESS := 1.5
const MATCH_FLASH_SCALE := 1.14
const BACKING_GRID := 3
const BACKING_SQUARE_COUNT := 9
const BACKING_BURST_DURATION := 0.24
const BACKING_BURST_DISTANCE := 0.28
const BACKING_BURST_ROTATION := 0.28
const FALL_ANIM_DURATION_PER_CELL := 0.11
const FALL_ANIM_MIN := 0.2
const CASCADE_PAUSE := 0.08
const DRAG_LIFT_Z_INDEX := 3
const SHUFFLE_HIDE_DURATION := 0.36
const SHUFFLE_REVEAL_DURATION := 0.42
const SHUFFLE_MID_MIN_DURATION := 0.24
const SHUFFLE_ANNOUNCE_DURATION := 0.28
## Shuffle hide/reveal only tweens on-screen columns (playable window) plus this pad.
const SHUFFLE_TWEEN_COL_PAD := 2
## Extra columns scanned beside the playable window so edge-straddling 3-runs are found.
const PLAYABLE_MATCH_SCAN_PAD := 2
const MAX_BOARD_BUILD_ATTEMPTS := 64
const MAX_SHUFFLE_ATTEMPTS := 64
const BRAMBLE_VARIANT_NONE := 0
const MUSHROOM_VARIANT_NONE := 0
## Special potions (unique art per effect). Each type equally likely on spawn.
const SPECIAL_NONE := 0
const SPECIAL_BOMB_RING := 1 ## Purple — clear self + 8 neighbors.
const SPECIAL_BOMB_RIGHT := 2 ## Blue — clear self + 5 tiles to the right.
const SPECIAL_BOMB_COLUMN := 3 ## Tea — clear 5 tiles in its column (self ± 2).
const SPECIAL_BOMB_PLUS := 4 ## Black — clear 2 up/down/left/right of self.
const SPECIAL_BOMB_X := 5 ## Pink — clear 2 on each diagonal (X).
const SPECIAL_BOMB_MIN := SPECIAL_BOMB_RING
const SPECIAL_BOMB_MAX := SPECIAL_BOMB_X
const SPIRIT_GEM_TYPE := 3
const POTION_PATHS := {
	SPECIAL_BOMB_RING: "res://assets/match3/potions/potion_1_purple.png",
	SPECIAL_BOMB_RIGHT: "res://assets/match3/potions/potion_2_blue.png",
	SPECIAL_BOMB_COLUMN: "res://assets/match3/potions/potion_3_tea.png",
	SPECIAL_BOMB_PLUS: "res://assets/match3/potions/potion_4_black.png",
	SPECIAL_BOMB_X: "res://assets/match3/potions/potion_5_pink.png",
}
## Idle bottle shake: tilt left ↔ middle ↔ right.
const SPECIAL_SHAKE_SPEED := 3.1
const SPECIAL_SHAKE_ANGLE := 0.16 ## ~9 degrees
const SPECIAL_SPAWN_DURATION := 0.58
const MUSHROOM_GLOW_REST := Color(0.5, 0.9, 0.56, 0.14)
const MUSHROOM_GLOW_PEAK := Color(0.52, 0.95, 0.6, 0.42)
const MUSHROOM_GROW_SCALE := 1.24
const MUSHROOM_FLASH_COLOR := Color(2.4, 2.6, 2.0, 1.0)
const MUSHROOM_TRANSFORM_GROW_DURATION := 0.24
const MUSHROOM_MUSHROOM_FLASH_DURATION := 0.14
const MUSHROOM_GEM_MORPH_DURATION := 0.34
const MUSHROOM_TRANSFORM_SETTLE_DURATION := 0.12
const RISING_TILES_RISE_DURATION := 0.34
const RISING_GRID_ROWS := 8
const RISING_COL_HEIGHT_MIN := 3
const RISING_COL_HEIGHT_MAX := 8

const GEM_PATHS: Array[String] = [
	"res://assets/match3/earth_sign.png",
	"res://assets/match3/water_sign.png",
	"res://assets/match3/air_sign.png",
	"res://assets/match3/spirit_sign.png",
	"res://assets/match3/fire_sign.png",
]
## Lava pit only: replace air + spirit runes with these stone sets (random variant).
const LAVA_COTTON_PATHS: Array[String] = [
	"res://assets/match3/lava/cotton_0.png",
	"res://assets/match3/lava/cotton_1.png",
	"res://assets/match3/lava/cotton_2.png",
	"res://assets/match3/lava/cotton_3.png",
	"res://assets/match3/lava/cotton_4.png",
	"res://assets/match3/lava/cotton_5.png",
]
const LAVA_COPPER_PATHS: Array[String] = [
	"res://assets/match3/lava/copper_0.png",
	"res://assets/match3/lava/copper_1.png",
	"res://assets/match3/lava/copper_2.png",
	"res://assets/match3/lava/copper_3.png",
	"res://assets/match3/lava/copper_4.png",
	"res://assets/match3/lava/copper_5.png",
]
const LAVA_STONE_AIR := 2
const LAVA_STONE_SPIRIT := 3

const GEM_FLASH_PATHS: Array[String] = [
	"res://assets/match3/earth_sign_flash.png",
	"res://assets/match3/water_sign_flash.png",
	"res://assets/match3/air_sign_flash.png",
	"res://assets/match3/spirit_sign_flash.png",
	"res://assets/match3/fire_sign_flash.png",
]

const SLOT_COLOR := Color(0.18, 0.2, 0.24, 0.55)
const BACKING_COLORS: Array[Color] = [
	Color(0.94, 0.9, 0.82),   # earth
	Color(0.88, 0.93, 0.97),  # water
	Color(0.91, 0.92, 0.95),  # air
	Color(0.93, 0.9, 0.96),   # spirit
	Color(0.96, 0.9, 0.86),   # fire
]
const LAVA_SQUARE_COLOR := Color(1.0, 0.48, 0.08, 0.95)
const LAVA_MICRO_POUR_BATCH := 3

@export var grid_width: int = 6
@export var grid_height: int = 9
@export var gem_type_count: int = 5
@export var cell_size: int = 44
@export var lava_refill_enabled: bool = false
@export var lava_stone_gems: bool = false
@export var gem_refill_enabled: bool = true
@export var show_cell_backgrounds: bool = false
@export var chase_hill_layout_enabled: bool = false
@export var brambles_enabled: bool = false
@export var bramble_count: int = 4
@export var mushrooms_enabled: bool = false
@export var rising_tiles_enabled: bool = false
@export var endless_terrain_enabled: bool = false

var _grid: Array[Array] = []
var _gem_views: Array[Sprite2D] = []
var _gem_grid: Array = []
var _backing_views: Array = []
var _backing_base_views: Array = []
var _lava_micro: Array = []
var _lava_micro_views: Array = []
var _gem_layer: Node2D = null
var _busy := false
var _match_clear_in_progress := false
var _input_enabled := true
var _gem_textures: Array[Texture2D] = []
var _gem_flash_textures: Array[Texture2D] = []
var _cotton_textures: Array[Texture2D] = []
var _copper_textures: Array[Texture2D] = []
var _potion_textures: Dictionary = {}
var _board_generation := 0
var _fit_area_size := Vector2.ZERO
var _active_tween: Tween = null
var _lava_tweens: Array[Tween] = []
var _lava_settle_animating := false
var _lava_settle_pending := false
var _shuffle_in_progress := false
var _shuffle_label: Label = null
var _pending_playability_recovery := false
var _starting_playability_ok := false
var _gem_art_fill_ratio := GEM_ART_FILL_FALLBACK
var _playable_col_min := -1
var _playable_col_max := -1
var _bramble_layer: Node2D = null
var _bramble_grid: Array = []
var _bramble_variants: Array = []
var _bramble_idle_turns: Array = []
var _bramble_rng := RandomNumberGenerator.new()
var _mushroom_layer: Node2D = null
var _mushroom_grid: Array = []
var _mushroom_highlight_grid: Array = []
var _mushroom_ring_grid: Array = []
var _mushroom_variants: Array = []
var _mushroom_idle_turns: Array = []
## Parallel to gems: SPECIAL_NONE or one of SPECIAL_BOMB_*.
var _special_flags: Array = []
var _last_swap_to: Vector2i = Vector2i(-1, -1)
var _chase_column_height_cache: Array[int] = []
## Running elevation bias for endless hills; cliffs bump this by ±2+.
var _chase_hill_cliff_offset := 0
var _mushroom_rng := RandomNumberGenerator.new()
var _juice: Match3Juice = null

var _drag_active := false
var _drag_from: Vector2i = Vector2i(-1, -1)
var _drag_to: Vector2i = Vector2i(-1, -1)
var _drag_pointer_start := Vector2.ZERO
var _drag_axis := Vector2i.ZERO
var _drag_offset := Vector2.ZERO
var _drag_pointer_is_touch := false
var _selected_cell: Vector2i = Vector2i(-1, -1)
var _special_shake_t := 0.0


func _ready() -> void:
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_input_enabled = false
	set_process(false)
	set_physics_process(true)
	resized.connect(_on_board_resized)
	for path in GEM_PATHS:
		var texture := load(path) as Texture2D
		if texture:
			_gem_textures.append(texture)
	for path in GEM_FLASH_PATHS:
		var flash_texture := load(path) as Texture2D
		if flash_texture:
			_gem_flash_textures.append(flash_texture)
	for path in LAVA_COTTON_PATHS:
		var tex := load(path) as Texture2D
		if tex:
			_cotton_textures.append(tex)
	for path in LAVA_COPPER_PATHS:
		var tex := load(path) as Texture2D
		if tex:
			_copper_textures.append(tex)
	for special in POTION_PATHS.keys():
		var potion_tex := load(str(POTION_PATHS[special])) as Texture2D
		if potion_tex:
			_potion_textures[int(special)] = potion_tex
	_cache_gem_art_fill_ratio()


func _cache_gem_art_fill_ratio() -> void:
	for tex in _gem_textures:
		var ratio := _measure_texture_art_fill(tex)
		if ratio > 0.0:
			_gem_art_fill_ratio = ratio
			return


func _measure_texture_art_fill(tex: Texture2D) -> float:
	var used := _texture_used_rect(tex)
	if used.size.x <= 0.0 or used.size.y <= 0.0:
		return 0.0
	var canvas := maxf(float(tex.get_width()), float(tex.get_height()))
	if canvas <= 0.0:
		return 0.0
	return maxf(used.size.x, used.size.y) / canvas


func _texture_used_rect(tex: Texture2D) -> Rect2:
	if tex == null:
		return Rect2()
	var img := tex.get_image()
	if img == null or img.is_empty():
		return Rect2(Vector2.ZERO, tex.get_size())
	return img.get_used_rect()


func clamp_grid_dimensions() -> void:
	var max_w := ENDLESS_MAX_GRID_WIDTH if endless_terrain_enabled else MAX_GRID_WIDTH
	grid_width = clampi(grid_width, MIN_GRID_WIDTH, max_w)
	grid_height = clampi(grid_height, MIN_GRID_HEIGHT, MAX_GRID_HEIGHT)


func reset_board(area_size: Vector2 = Vector2.ZERO, forced_cell_size: int = -1) -> void:
	clamp_grid_dimensions()
	grid_width = maxi(grid_width, MIN_GRID_WIDTH)
	grid_height = maxi(grid_height, MIN_GRID_HEIGHT)
	_fit_area_size = area_size
	_board_generation += 1
	_cancel_drag()
	_cancel_selection()
	_kill_tween()
	cancel_lava_animations()
	_busy = false
	_match_clear_in_progress = false
	_lava_settle_animating = false
	_lava_settle_pending = false
	_shuffle_in_progress = false
	_pending_playability_recovery = false
	_starting_playability_ok = false
	_set_busy(false)
	_input_enabled = true
	_chase_column_height_cache.clear()
	_chase_hill_cliff_offset = 0
	_clear_board_nodes()
	_apply_cell_size_for_area()
	if forced_cell_size > 0:
		cell_size = forced_cell_size
	_build_grid_data()
	if brambles_enabled:
		_spawn_initial_brambles()
	if mushrooms_enabled:
		_spawn_initial_mushrooms()
	_spawn_views()
	_update_board_size()
	_refresh_all_gems()
	_starting_playability_ok = _find_matches().is_empty() and _has_possible_moves()
	if not _starting_playability_ok:
		call_deferred("_deferred_ensure_starting_playability")


func refit_to_area(area_size: Vector2, forced_cell_size: int = -1) -> void:
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		return
	if _gem_views.is_empty():
		return
	_fit_area_size = area_size
	if forced_cell_size > 0:
		cell_size = forced_cell_size
	else:
		_apply_cell_size_for_area()
	_update_board_size()
	_update_cell_layouts()
	_reset_gem_positions()
	_refresh_all_gems()


func refit_layout() -> void:
	refit_to_area(_fit_area_size)


func _update_cell_layouts() -> void:
	var gem_draw_size := _gem_draw_size()
	for y in range(grid_height):
		for x in range(grid_width):
			var slot_pos := _cell_origin(Vector2i(x, y))
			var center := slot_pos + Vector2(cell_size, cell_size) * 0.5
			var slot := get_node_or_null("Slot_%d_%d" % [x, y]) as ColorRect
			if slot:
				slot.position = slot_pos
				slot.size = Vector2(cell_size, cell_size)
			var gem := _gem_at(Vector2i(x, y))
			if gem:
				gem.set_meta("base_pos", center)
				gem.set_meta("gem_size", gem_draw_size)
			var bramble := _bramble_at(Vector2i(x, y))
			if bramble:
				_refresh_bramble_at(Vector2i(x, y))
			var mushroom := _mushroom_at(Vector2i(x, y))
			if mushroom:
				_refresh_mushroom_at(Vector2i(x, y))
			var mushroom_highlight := _mushroom_highlight_at(Vector2i(x, y))
			if mushroom_highlight:
				mushroom_highlight.position = slot_pos
				mushroom_highlight.size = Vector2(cell_size, cell_size)
			if _lava_micro_views.size() > y and _lava_micro_views[y].size() > x:
				var micro_views: Array = _lava_micro_views[y][x]
				for sub_idx in range(LavaMicro.COUNT):
					var micro_view: ColorRect = micro_views[sub_idx]
					if micro_view:
						var sub := LavaMicro.sub_coords(sub_idx)
						var square := _lava_micro_rect(x, y, sub.x, sub.y)
						LavaVisuals.layout_lava_cell(micro_view, square)
			_refresh_backing_cell(Vector2i(x, y))


func set_input_enabled(enabled: bool) -> void:
	_input_enabled = enabled
	if not enabled:
		_cancel_drag()
		_cancel_selection()


func set_playable_column_range(min_x: int, max_x: int) -> void:
	_playable_col_min = min_x
	_playable_col_max = max_x


func clear_playable_column_range() -> void:
	_playable_col_min = -1
	_playable_col_max = -1


func _playable_range_active() -> bool:
	return _playable_col_min >= 0 and _playable_col_max >= _playable_col_min


func _column_in_playable_range(x: int) -> bool:
	if not _playable_range_active():
		return true
	return x >= _playable_col_min and x <= _playable_col_max


func _swap_in_playable_range(a: Vector2i, b: Vector2i) -> bool:
	if not _playable_range_active():
		return true
	return _column_in_playable_range(a.x) and _column_in_playable_range(b.x)


func is_busy() -> bool:
	return _busy or _match_clear_in_progress or _shuffle_in_progress


func is_shuffling() -> bool:
	return _shuffle_in_progress


func is_lava_animating() -> bool:
	if _lava_settle_animating:
		return true
	for tween in _lava_tweens:
		if tween and tween.is_valid() and tween.is_running():
			return true
	return false


func is_board_ready() -> bool:
	return _is_grid_valid() and not _gem_views.is_empty()


func has_playable_moves() -> bool:
	return _has_possible_moves()


func uses_skip_instead_of_shuffle() -> bool:
	return chase_hill_layout_enabled or rising_tiles_enabled or not gem_refill_enabled


func _grid_stride() -> float:
	return float(cell_size + GRID_GAP)


func _cell_gap() -> float:
	return float(GRID_GAP)


static func grid_gap() -> int:
	return GRID_GAP


func _gem_cell_inset() -> float:
	# Signs carry transparent padding in the PNG; layout gap supplies the rest.
	return 0.0


func _content_inset_ratio() -> float:
	return float(GRID_GAP) / maxf(1.0, float(cell_size))


func _gem_draw_size() -> float:
	return maxf(1.0, float(cell_size))


func _axis_span(cell_count: int) -> float:
	if cell_count <= 0:
		return 0.0
	var gap := _cell_gap()
	return float(cell_count * cell_size + maxi(0, cell_count - 1) * int(gap))


func get_board_pixel_size() -> Vector2:
	return Vector2(_axis_span(grid_width), _axis_span(grid_height))


func _cell_origin(grid_pos: Vector2i) -> Vector2:
	return Vector2(
		grid_pos.x * _grid_stride(),
		grid_pos.y * _grid_stride()
	)


func _apply_cell_size_for_area() -> void:
	var area := _fit_area_size
	if area.x <= 0.0 or area.y <= 0.0:
		var parent := get_parent() as Control
		if parent and parent.size.x > 0.0:
			area = parent.size
		else:
			area = Vector2(360, 420)
	var gap_x := maxi(0, grid_width - 1) * int(_cell_gap())
	var gap_y := maxi(0, grid_height - 1) * int(_cell_gap())
	var by_width := int(floor((area.x - float(gap_x)) / float(grid_width)))
	var by_height := int(floor((area.y - float(gap_y)) / float(grid_height)))
	cell_size = clampi(by_width, MIN_CELL_SIZE, MAX_CELL_SIZE)
	var board_h := _axis_span(grid_height)
	if board_h > area.y:
		cell_size = clampi(mini(by_width, by_height), MIN_CELL_SIZE, MAX_CELL_SIZE)
		while cell_size > MIN_CELL_SIZE and _axis_span(grid_height) > area.y:
			cell_size -= 1


func _update_board_size() -> void:
	var board_size := get_board_pixel_size()
	custom_minimum_size = board_size
	size = board_size
	_position_shuffle_label()


func _build_grid_data() -> void:
	_init_bramble_variants()
	_init_mushroom_variants()
	_init_special_flags()
	if chase_hill_layout_enabled or rising_tiles_enabled:
		_build_chase_terrain_grid()
		for _attempt in range(MAX_BOARD_BUILD_ATTEMPTS):
			_assign_chase_gem_types_without_matches()
			if _find_matches().is_empty() and _has_possible_moves():
				return
		if _force_playable_start():
			return
		_shuffle_until_playable()
		return
	for _attempt in range(MAX_BOARD_BUILD_ATTEMPTS):
		_fill_grid_without_matches()
		if _find_matches().is_empty() and _has_possible_moves():
			return
	if _force_playable_start():
		return
	_shuffle_until_playable()


func _init_bramble_variants() -> void:
	_bramble_variants.clear()
	_bramble_idle_turns.clear()
	for _y in range(grid_height):
		var row: Array[int] = []
		row.resize(grid_width)
		row.fill(BRAMBLE_VARIANT_NONE)
		_bramble_variants.append(row)
		var idle_row: Array[int] = []
		idle_row.resize(grid_width)
		idle_row.fill(0)
		_bramble_idle_turns.append(idle_row)


func _init_mushroom_variants() -> void:
	_mushroom_variants.clear()
	_mushroom_idle_turns.clear()
	for _y in range(grid_height):
		var row: Array[int] = []
		row.resize(grid_width)
		row.fill(MUSHROOM_VARIANT_NONE)
		_mushroom_variants.append(row)
		var idle_row: Array[int] = []
		idle_row.resize(grid_width)
		idle_row.fill(0)
		_mushroom_idle_turns.append(idle_row)


func _init_special_flags() -> void:
	_special_flags.clear()
	for _y in range(grid_height):
		var row: Array[int] = []
		row.resize(grid_width)
		row.fill(SPECIAL_NONE)
		_special_flags.append(row)


func _build_chase_terrain_grid() -> void:
	_grid.clear()
	for y in range(grid_height):
		var row: Array[int] = []
		for x in range(grid_width):
			row.append(EMPTY)
		_grid.append(row)
	var heights := _chase_column_heights()
	for x in range(grid_width):
		var stack_h: int = heights[x] if x < heights.size() else 0
		stack_h = clampi(stack_h, 0, grid_height)
		for i in range(stack_h):
			var y: int = grid_height - stack_h + i
			_grid[y][x] = EMPTY


func _chase_column_heights() -> Array[int]:
	if _chase_column_height_cache.size() == grid_width:
		return _chase_column_height_cache
	var heights: Array[int] = []
	heights.resize(grid_width)
	if rising_tiles_enabled:
		var min_h := mini(RISING_COL_HEIGHT_MIN, grid_height)
		var max_h := mini(RISING_COL_HEIGHT_MAX, grid_height)
		for x in range(grid_width):
			heights[x] = randi_range(min_h, max_h)
	elif endless_terrain_enabled:
		## Must walk left→right so cliff offsets accumulate in order.
		_chase_hill_cliff_offset = 0
		for x in range(grid_width):
			var prev_h := heights[x - 1] if x > 0 else 0
			heights[x] = _endless_hill_column_height_at(x, prev_h)
	else:
		for x in range(grid_width):
			heights[x] = _hill_column_height_at(x, grid_width)
	_chase_column_height_cache = heights
	return heights


func _endless_hill_column_height_at(x: int, prev_h: int = -1) -> int:
	if x == 0:
		_chase_hill_cliff_offset = 0
		return 1
	if x == 1:
		return 2
	const HILL_VALLEY_MIN := 3
	const PERIOD := 16
	const CLIFF_CHANCE := 0.5
	const CLIFF_JUMP_MIN := 3
	const CLIFF_JUMP_MAX := 5
	var hill_max := _endless_active_hill_max_at_column(x)
	var hill_min := mini(HILL_VALLEY_MIN, hill_max)
	var base := _endless_hill_wave_height(x, hill_min, hill_max, PERIOD)
	## Occasional cliff: jump ≥2 from the previous column, then keep that bias.
	if x >= 4 and prev_h >= hill_min:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("wolf_chase_cliff_%d" % x)
		if rng.randf() < CLIFF_CHANCE:
			var up_room := hill_max - prev_h
			var down_room := prev_h - hill_min
			var dirs: Array[int] = []
			if up_room >= CLIFF_JUMP_MIN:
				dirs.append(1)
			if down_room >= CLIFF_JUMP_MIN:
				dirs.append(-1)
			if not dirs.is_empty():
				var dir: int = dirs[rng.randi() % dirs.size()]
				var room := up_room if dir > 0 else down_room
				var jump := rng.randi_range(CLIFF_JUMP_MIN, mini(CLIFF_JUMP_MAX, room))
				var cliff_h := clampi(prev_h + dir * jump, hill_min, hill_max)
				_chase_hill_cliff_offset = cliff_h - base
				return cliff_h
	return clampi(base + _chase_hill_cliff_offset, hill_min, hill_max)


func _endless_hill_wave_height(x: int, hill_min: int, hill_max: int, period: int) -> int:
	var phase := float((x - 2) % period)
	var mid := float(period - 1) * 0.5
	var edge_t := absf(phase - mid) / maxf(mid, 1.0)
	var h := hill_max - int(round(edge_t * float(hill_max - hill_min)))
	return clampi(h, hill_min, hill_max)


## Peak stack height allowed at this column. Starts 5 below the cap, +1 per 200m
## until the cap, then each 200m band picks a random max in [cap-5, cap].
func _endless_active_hill_max_at_column(x: int) -> int:
	const HILL_MAX_CAP := 10
	const HILL_MAX_START_OFFSET := 5
	const STEP_METERS := 200
	const METERS_PER_COLUMN := 10
	var start_max := HILL_MAX_CAP - HILL_MAX_START_OFFSET
	var meters := maxi(0, x) * METERS_PER_COLUMN
	var step := int(float(meters) / float(STEP_METERS))
	var ramp_steps := HILL_MAX_CAP - start_max
	if step <= ramp_steps:
		return clampi(start_max + step, start_max, HILL_MAX_CAP)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wolf_chase_hill_max_%d" % step)
	return rng.randi_range(start_max, HILL_MAX_CAP)


func _hill_column_height_at(x: int, total_width: int) -> int:
	if total_width < 12:
		return 0
	if x == 0:
		return 1
	if x == 1:
		return 2
	if x == total_width - 2:
		return 2
	if x == total_width - 1:
		return 0
	const HILL_MIN := 3
	const HILL_MAX := 10
	var hill_start := 2
	var hill_end := total_width - 3
	if x < hill_start or x > hill_end:
		return 0
	var hill_count := hill_end - hill_start + 1
	var mid := float(hill_count - 1) * 0.5
	var edge_t := absf(float(x - hill_start) - mid) / maxf(mid, 1.0)
	var h := HILL_MAX - int(round(edge_t * float(HILL_MAX - HILL_MIN)))
	return clampi(h, HILL_MIN, HILL_MAX)


func extend_chase_columns(count: int) -> bool:
	if count <= 0 or is_busy():
		return false
	if not chase_hill_layout_enabled and not rising_tiles_enabled:
		return false
	if _grid.is_empty() or _gem_grid.is_empty():
		return false
	var max_width := ENDLESS_MAX_GRID_WIDTH if chase_hill_layout_enabled else MAX_GRID_WIDTH
	var old_width := grid_width
	grid_width = mini(old_width + count, max_width)
	if grid_width <= old_width:
		return false
	_extend_chase_grid_arrays(old_width)
	_fill_chase_terrain_columns(old_width, grid_width)
	_spawn_chase_column_views(old_width)
	_assign_chase_gems_for_columns(old_width, grid_width)
	_update_board_size()
	_update_cell_layouts()
	_reset_gem_positions()
	_refresh_all_gems()
	return true


func _extend_chase_grid_arrays(old_width: int) -> void:
	for y in range(grid_height):
		_grid[y].resize(grid_width)
		for x in range(old_width, grid_width):
			_grid[y][x] = EMPTY
		_bramble_variants[y].resize(grid_width)
		for x in range(old_width, grid_width):
			_bramble_variants[y][x] = BRAMBLE_VARIANT_NONE
		_bramble_idle_turns[y].resize(grid_width)
		for x in range(old_width, grid_width):
			_bramble_idle_turns[y][x] = 0
		_mushroom_variants[y].resize(grid_width)
		for x in range(old_width, grid_width):
			_mushroom_variants[y][x] = MUSHROOM_VARIANT_NONE
		_mushroom_idle_turns[y].resize(grid_width)
		for x in range(old_width, grid_width):
			_mushroom_idle_turns[y][x] = 0
		if _special_flags.size() == grid_height:
			_special_flags[y].resize(grid_width)
			for x in range(old_width, grid_width):
				_special_flags[y][x] = SPECIAL_NONE
		_gem_grid[y].resize(grid_width)
		_bramble_grid[y].resize(grid_width)
		_mushroom_grid[y].resize(grid_width)
		_mushroom_highlight_grid[y].resize(grid_width)
		_mushroom_ring_grid[y].resize(grid_width)
		_backing_views[y].resize(grid_width)
		_backing_base_views[y].resize(grid_width)
		_lava_micro[y].resize(grid_width)
		_lava_micro_views[y].resize(grid_width)
		for x in range(old_width, grid_width):
			_gem_grid[y][x] = null
			_bramble_grid[y][x] = null
			_mushroom_grid[y][x] = null
			_mushroom_highlight_grid[y][x] = null
			_mushroom_ring_grid[y][x] = null
			_backing_views[y][x] = null
			_backing_base_views[y][x] = null
			_lava_micro[y][x] = LavaMicro.new_slots()
			_lava_micro_views[y][x] = null
	if rising_tiles_enabled:
		_chase_column_height_cache.resize(grid_width)
		var min_h := mini(RISING_COL_HEIGHT_MIN, grid_height)
		var max_h := mini(RISING_COL_HEIGHT_MAX, grid_height)
		for x in range(old_width, grid_width):
			_chase_column_height_cache[x] = randi_range(min_h, max_h)
	elif chase_hill_layout_enabled or endless_terrain_enabled:
		_chase_column_height_cache.resize(grid_width)
		for x in range(old_width, grid_width):
			if endless_terrain_enabled:
				var prev_h := _chase_column_height_cache[x - 1] if x > 0 else 0
				_chase_column_height_cache[x] = _endless_hill_column_height_at(x, prev_h)
			else:
				_chase_column_height_cache[x] = _hill_column_height_at(x, grid_width)


func _fill_chase_terrain_columns(from_x: int, to_x: int) -> void:
	var heights := _chase_column_heights()
	for x in range(from_x, to_x):
		var stack_h: int = heights[x] if x < heights.size() else 0
		stack_h = clampi(stack_h, 0, grid_height)
		for i in range(stack_h):
			var y: int = grid_height - stack_h + i
			_grid[y][x] = EMPTY


func _spawn_chase_column_views(from_x: int) -> void:
	for y in range(grid_height):
		for x in range(from_x, grid_width):
			_spawn_cell_views(x, y)


func _assign_chase_gems_for_columns(from_x: int, to_x: int) -> void:
	var cells := _chase_occupied_cells_in_range(from_x, to_x)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	for pos: Vector2i in cells:
		var gem_type := _random_gem_type()
		var safety := 0
		while _would_create_match(pos.x, pos.y, gem_type, _grid[pos.y]) and safety < 32:
			gem_type = _random_gem_type()
			safety += 1
		_grid[pos.y][pos.x] = gem_type


func _chase_occupied_cells_in_range(from_x: int, to_x: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var heights := _chase_column_heights()
	for x in range(from_x, to_x):
		var stack_h: int = heights[x] if x < heights.size() else 0
		stack_h = clampi(stack_h, 0, grid_height)
		for i in range(stack_h):
			cells.append(Vector2i(x, grid_height - stack_h + i))
	return cells


func _assign_chase_gem_types_without_matches() -> void:
	var cells := _chase_occupied_cells()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	for pos: Vector2i in cells:
		var gem_type := _random_gem_type()
		var safety := 0
		while _would_create_match(pos.x, pos.y, gem_type, _grid[pos.y]) and safety < 32:
			gem_type = _random_gem_type()
			safety += 1
		_grid[pos.y][pos.x] = gem_type


func _chase_occupied_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var heights := _chase_column_heights()
	for x in range(grid_width):
		var stack_h: int = heights[x] if x < heights.size() else 0
		stack_h = clampi(stack_h, 0, grid_height)
		for i in range(stack_h):
			cells.append(Vector2i(x, grid_height - stack_h + i))
	return cells


func _fill_grid_without_matches() -> void:
	_grid.clear()
	for y in range(grid_height):
		var row: Array[int] = []
		for x in range(grid_width):
			var gem_type := _random_gem_type()
			var safety := 0
			while _would_create_match(x, y, gem_type, row) and safety < 32:
				gem_type = _random_gem_type()
				safety += 1
			row.append(gem_type)
		_grid.append(row)


func _clear_board_nodes() -> void:
	for child in get_children():
		child.queue_free()
	_gem_layer = null
	_gem_views.clear()
	_gem_grid.clear()
	_backing_views.clear()
	_backing_base_views.clear()
	_lava_micro.clear()
	_lava_micro_views.clear()
	_grid.clear()
	_bramble_grid.clear()
	_bramble_variants.clear()
	_bramble_idle_turns.clear()
	_mushroom_grid.clear()
	_mushroom_highlight_grid.clear()
	_mushroom_ring_grid.clear()
	_mushroom_variants.clear()
	_mushroom_idle_turns.clear()
	_shuffle_label = null


func _spawn_views() -> void:
	_gem_layer = Node2D.new()
	_gem_layer.name = "GemLayer"
	_gem_layer.z_index = 2
	add_child(_gem_layer)

	_bramble_layer = Node2D.new()
	_bramble_layer.name = "BrambleLayer"
	_bramble_layer.z_index = 4
	add_child(_bramble_layer)

	_mushroom_layer = Node2D.new()
	_mushroom_layer.name = "MushroomLayer"
	_mushroom_layer.z_index = 5
	add_child(_mushroom_layer)

	_juice = Match3Juice.new()
	_juice.name = "Match3Juice"
	add_child(_juice)

	_bramble_grid.clear()
	_mushroom_grid.clear()
	_mushroom_highlight_grid.clear()
	_mushroom_ring_grid.clear()
	_gem_grid.clear()
	_backing_views.clear()
	_backing_base_views.clear()
	_lava_micro.clear()
	_lava_micro_views.clear()
	for y in range(grid_height):
		var row: Array = []
		var bramble_row: Array = []
		var mushroom_row: Array = []
		var mushroom_highlight_row: Array = []
		var mushroom_ring_row: Array = []
		var backing_row: Array = []
		var backing_base_row: Array = []
		var micro_row: Array = []
		var micro_view_row: Array = []
		for x in range(grid_width):
			row.append(null)
			bramble_row.append(null)
			mushroom_row.append(null)
			mushroom_highlight_row.append(null)
			mushroom_ring_row.append(null)
			backing_row.append(null)
			backing_base_row.append(null)
			micro_row.append(LavaMicro.new_slots())
			micro_view_row.append(null)
		_gem_grid.append(row)
		_bramble_grid.append(bramble_row)
		_mushroom_grid.append(mushroom_row)
		_mushroom_highlight_grid.append(mushroom_highlight_row)
		_mushroom_ring_grid.append(mushroom_ring_row)
		_backing_views.append(backing_row)
		_backing_base_views.append(backing_base_row)
		_lava_micro.append(micro_row)
		_lava_micro_views.append(micro_view_row)

	for y in range(grid_height):
		for x in range(grid_width):
			_spawn_cell_views(x, y)


func _spawn_cell_views(x: int, y: int) -> void:
	var grid_pos := Vector2i(x, y)
	var slot_pos := _cell_origin(grid_pos)

	if show_cell_backgrounds:
		var slot := ColorRect.new()
		slot.name = "Slot_%d_%d" % [x, y]
		slot.position = slot_pos
		slot.size = Vector2(cell_size, cell_size)
		slot.color = SLOT_COLOR
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(slot)
		move_child(slot, 0)

	var gem_size := _gem_draw_size()
	var center := slot_pos + Vector2(cell_size, cell_size) * 0.5

	var micro_views: Array = []
	micro_views.resize(LavaMicro.COUNT)
	for sub_y in range(LavaMicro.STRIDE):
		for sub_x in range(LavaMicro.STRIDE):
			var micro_rect := ColorRect.new()
			micro_rect.name = "LavaMicro_%d_%d_%d_%d" % [x, y, sub_x, sub_y]
			var square := _lava_micro_rect(x, y, sub_x, sub_y)
			micro_rect.color = LAVA_SQUARE_COLOR
			micro_rect.visible = false
			micro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(micro_rect)
			LavaVisuals.style_lava_cell(micro_rect)
			LavaVisuals.layout_lava_cell(micro_rect, square)
			micro_views[LavaMicro.sub_index(sub_x, sub_y)] = micro_rect
	_lava_micro_views[y][x] = micro_views
	_lava_micro[y][x] = LavaMicro.new_slots()

	var gem := Sprite2D.new()
	gem.name = "Gem_%d_%d" % [x, y]
	gem.centered = true
	gem.position = center
	gem.set_meta("grid_pos", grid_pos)
	gem.set_meta("base_pos", center)
	gem.set_meta("gem_size", gem_size)
	gem.z_index = 1
	_gem_layer.add_child(gem)
	_gem_views.append(gem)
	_gem_grid[y][x] = gem

	var bramble := AnimatedSprite2D.new()
	bramble.name = "Bramble_%d_%d" % [x, y]
	bramble.centered = true
	bramble.position = center
	bramble.sprite_frames = BrambleArt.sprite_frames()
	bramble.visible = false
	bramble.z_index = 1
	_bramble_layer.add_child(bramble)
	_bramble_grid[y][x] = bramble
	_refresh_bramble_at(grid_pos)

	var mushroom_highlight := ColorRect.new()
	mushroom_highlight.name = "MushroomHighlight_%d_%d" % [x, y]
	mushroom_highlight.position = slot_pos
	mushroom_highlight.size = Vector2(cell_size, cell_size)
	mushroom_highlight.color = MUSHROOM_GLOW_REST
	mushroom_highlight.visible = false
	mushroom_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mushroom_highlight.z_index = 3
	add_child(mushroom_highlight)
	_mushroom_highlight_grid[y][x] = mushroom_highlight

	var mushroom_ring := MushroomPulseRing.new()
	mushroom_ring.name = "MushroomRing_%d_%d" % [x, y]
	mushroom_ring.position = slot_pos
	mushroom_ring.size = Vector2(cell_size, cell_size)
	mushroom_ring.modulate = Color(1.0, 1.0, 1.0, 0.0)
	mushroom_ring.visible = false
	mushroom_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mushroom_ring.z_index = 4
	add_child(mushroom_ring)
	_mushroom_ring_grid[y][x] = mushroom_ring

	var mushroom := Sprite2D.new()
	mushroom.name = "Mushroom_%d_%d" % [x, y]
	mushroom.centered = true
	mushroom.position = center
	mushroom.set_meta("base_pos", center)
	mushroom.visible = false
	mushroom.z_index = 1
	_mushroom_layer.add_child(mushroom)
	_mushroom_grid[y][x] = mushroom
	_refresh_mushroom_at(grid_pos)


func _refresh_backing_cell(_pos: Vector2i) -> void:
	pass


func _reset_backing_cell(_pos: Vector2i) -> void:
	pass


func _start_backing_burst(_matches: Array[Vector2i], _generation: int) -> Tween:
	return null


func _finalize_backing_burst(_matches: Array[Vector2i], _generation: int) -> void:
	pass


func _gui_input(event: InputEvent) -> void:
	if not _input_enabled or is_busy() or not is_board_ready():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not _drag_active:
			_drag_pointer_is_touch = true
			if _try_begin_drag_at(event.position):
				accept_event()
		elif not event.pressed and _drag_active:
			_finish_drag()
			accept_event()
	elif event is InputEventScreenDrag and _drag_active:
		_update_drag(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _drag_active:
			_drag_pointer_is_touch = false
			if _try_begin_drag_at(event.position):
				accept_event()
		elif not event.pressed and _drag_active:
			_finish_drag()
			accept_event()
	elif event is InputEventMouseMotion and _drag_active:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_update_drag(event.position)


func _process(_delta: float) -> void:
	if not _drag_active:
		set_process(false)
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if not _drag_pointer_is_touch:
			_finish_drag()
			return
	_update_drag(get_local_mouse_position())


func _physics_process(delta: float) -> void:
	_update_special_potion_shake(delta)


func _update_special_potion_shake(delta: float) -> void:
	if not _is_grid_valid():
		return
	_special_shake_t += delta
	## Pause the idle tilt while matches / falls / clears own gem transforms.
	if _busy or _match_clear_in_progress or _lava_settle_animating or _shuffle_in_progress:
		return
	## Smooth left → center → right → center shake (sin wave).
	var tilt := sin(_special_shake_t * SPECIAL_SHAKE_SPEED) * SPECIAL_SHAKE_ANGLE
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if not _is_special_bomb(_get_special(pos)):
				continue
			var gem := _gem_at(pos)
			if gem == null or not gem.visible:
				continue
			if _drag_active and pos == _drag_from:
				continue
			gem.rotation = tilt
			if gem.has_meta("base_scale"):
				gem.scale = gem.get_meta("base_scale")


func _try_begin_drag_at(local_pos: Vector2) -> bool:
	if not _is_local_on_board(local_pos):
		return false
	var grid_pos := _local_to_grid(local_pos)
	if not _is_in_bounds(grid_pos):
		return false
	if _gem_at(grid_pos) == null:
		return false
	var is_bomb := _is_special_bomb(_get_special(grid_pos))
	if not is_bomb and not _is_match_gem(_get_gem(grid_pos)):
		return false
	if _has_bramble(grid_pos):
		return false
	if not _column_in_playable_range(grid_pos.x):
		return false
	_start_drag(grid_pos, local_pos)
	return true


func _is_local_on_board(local_pos: Vector2) -> bool:
	return local_pos.x >= 0.0 and local_pos.y >= 0.0 and local_pos.x < size.x and local_pos.y < size.y


func _local_to_grid(local_pos: Vector2) -> Vector2i:
	var stride := _grid_stride()
	var gx := -1
	var gy := -1
	for x in range(grid_width):
		var ox := float(x) * stride
		if local_pos.x >= ox and local_pos.x < ox + float(cell_size):
			gx = x
			break
	for y in range(grid_height):
		var oy := float(y) * stride
		if local_pos.y >= oy and local_pos.y < oy + float(cell_size):
			gy = y
			break
	if gx < 0 or gy < 0:
		return Vector2i(-1, -1)
	return Vector2i(gx, gy)


func _start_drag(grid_pos: Vector2i, local_pos: Vector2) -> void:
	_clear_selection()
	_drag_active = true
	_drag_from = grid_pos
	_drag_to = grid_pos
	_drag_axis = Vector2i.ZERO
	_drag_offset = Vector2.ZERO
	_drag_pointer_start = local_pos
	_set_gem_highlight(_drag_from, true)
	_apply_drag_visuals()
	set_process(true)


func _on_board_resized() -> void:
	pass


func _update_drag(local_pos: Vector2) -> void:
	var delta := local_pos - _drag_pointer_start
	if _drag_axis == Vector2i.ZERO:
		if delta.length() < DRAG_AXIS_LOCK:
			_drag_offset = delta
			_drag_to = _drag_from
			_apply_drag_visuals()
			return
		if absf(delta.x) > absf(delta.y):
			_drag_axis = Vector2i(1, 0) if delta.x > 0.0 else Vector2i(-1, 0)
		else:
			_drag_axis = Vector2i(0, 1) if delta.y > 0.0 else Vector2i(0, -1)

	var axis_vec := Vector2(_drag_axis)
	var projected := axis_vec * delta.dot(axis_vec)
	projected = projected.limit_length(float(cell_size))
	_drag_offset = projected

	var target := _drag_from + _drag_axis
	if _is_in_bounds(target) and _swap_in_playable_range(_drag_from, target):
		_drag_to = target
	else:
		_drag_to = _drag_from
		_drag_offset = Vector2.ZERO
	_apply_drag_visuals()


func _apply_drag_visuals() -> void:
	var offset := _drag_offset
	_reset_gem_positions(false)
	_reset_mushroom_positions(false)
	var from_gem := _gem_at(_drag_from)
	if from_gem:
		from_gem.position = from_gem.get_meta("base_pos") + offset
		from_gem.z_index = DRAG_LIFT_Z_INDEX
		from_gem.modulate = Color(1.22, 1.22, 1.18, 1.0)
		if _juice:
			_juice.apply_drag_lift(from_gem, true)
	var from_mushroom := _mushroom_at(_drag_from)
	if from_mushroom and from_mushroom.visible:
		from_mushroom.position = from_mushroom.get_meta("base_pos") + offset
		from_mushroom.z_index = DRAG_LIFT_Z_INDEX
	if _drag_to != _drag_from:
		var to_gem := _gem_at(_drag_to)
		if to_gem:
			to_gem.position = to_gem.get_meta("base_pos") - offset
			to_gem.z_index = DRAG_LIFT_Z_INDEX
			to_gem.modulate = Color(1.12, 1.12, 1.08, 1.0)
			if _juice:
				_juice.apply_drag_lift(to_gem, true)
		var to_mushroom := _mushroom_at(_drag_to)
		if to_mushroom and to_mushroom.visible:
			to_mushroom.position = to_mushroom.get_meta("base_pos") - offset
			to_mushroom.z_index = DRAG_LIFT_Z_INDEX


func _finish_drag() -> void:
	if not _drag_active or _busy:
		return
	set_process(false)
	var from := _drag_from
	var to := _drag_to
	var offset := _drag_offset
	_drag_active = false
	_set_gem_highlight(from, false)
	var should_swap := to != from and offset.length() >= float(cell_size) * DRAG_COMMIT_RATIO
	if should_swap:
		_run_swap(from, to)
	elif offset.length() < DRAG_AXIS_LOCK:
		_reset_gem_positions()
		_handle_tap(from)
	else:
		_run_snap_back(from, to)


func _handle_tap(grid_pos: Vector2i) -> void:
	if not _is_in_bounds(grid_pos):
		return
	if not _column_in_playable_range(grid_pos.x):
		return
	if _has_bramble(grid_pos):
		return
	if _is_special_bomb(_get_special(grid_pos)):
		_clear_selection()
		_activate_bomb_tap(grid_pos)
		return
	if not _is_match_gem(_get_gem(grid_pos)):
		return
	if _selected_cell.x < 0:
		_selected_cell = grid_pos
		_set_gem_highlight(grid_pos, true)
		return
	if _selected_cell == grid_pos:
		_clear_selection()
		return
	if _is_adjacent(_selected_cell, grid_pos):
		var from := _selected_cell
		var to := grid_pos
		_clear_selection()
		_run_swap(from, to)
		return
	_clear_selection()
	_selected_cell = grid_pos
	_set_gem_highlight(grid_pos, true)


func _clear_selection() -> void:
	if _is_in_bounds(_selected_cell):
		_set_gem_highlight(_selected_cell, false)
	_selected_cell = Vector2i(-1, -1)


func _run_snap_back(from: Vector2i, to: Vector2i) -> void:
	_set_busy(true)
	await _animate_gems_to_bases(from, to, SNAP_ANIM_DURATION)
	_reset_gem_positions()
	_set_busy(false)


func _run_swap(from: Vector2i, to: Vector2i) -> void:
	_clear_selection()
	if not _is_adjacent(from, to):
		_reset_gem_positions()
		return
	if not _swap_in_playable_range(from, to):
		_reset_gem_positions()
		return
	if _has_bramble(from) or _has_bramble(to):
		_reset_gem_positions()
		return
	var generation := _board_generation
	_set_busy(true)
	_last_swap_to = to
	await _animate_gem_positions(from, to, SWAP_ANIM_DURATION)
	_swap_gems(from, to)
	_swap_mushroom_variants(from, to)
	_swap_special_flags(from, to)
	_reset_gem_positions()
	_refresh_all_gems()
	if _find_matches().is_empty():
		await _animate_gem_positions(from, to, SWAP_ANIM_DURATION)
		_swap_gems(from, to)
		_swap_mushroom_variants(from, to)
		_swap_special_flags(from, to)
		_reset_gem_positions()
		_refresh_all_gems()
		if _juice:
			await _juice.play_invalid_swap(_gem_at(from), _gem_at(to))
		else:
			_reset_gem_positions()
		_set_busy(false)
		return
	move_committed.emit()
	await _resolve_board(generation)
	if not _is_generation_current(generation):
		return
	_set_busy(false)
	if lava_refill_enabled and has_drain_path():
		await get_tree().process_frame
		if _is_generation_current(generation):
			drain_path_opened.emit()


func _animate_gem_positions(from: Vector2i, to: Vector2i, duration: float) -> void:
	var from_gem := _gem_at(from)
	var to_gem := _gem_at(to)
	if from_gem == null or to_gem == null:
		return
	_kill_tween()
	var from_target: Vector2 = to_gem.get_meta("base_pos")
	var to_target: Vector2 = from_gem.get_meta("base_pos")
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(from_gem, "position", from_target, duration)
	_active_tween.tween_property(to_gem, "position", to_target, duration)
	if mushrooms_enabled:
		var from_mushroom := _mushroom_at(from)
		if from_mushroom and from_mushroom.visible:
			_active_tween.tween_property(from_mushroom, "position", from_target, duration)
		var to_mushroom := _mushroom_at(to)
		if to_mushroom and to_mushroom.visible:
			_active_tween.tween_property(to_mushroom, "position", to_target, duration)
	await _active_tween.finished
	_active_tween = null


func _animate_gems_to_bases(from: Vector2i, to: Vector2i, duration: float) -> void:
	var from_gem := _gem_at(from)
	var to_gem := _gem_at(to)
	if from_gem == null and (to_gem == null or to == from):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if from_gem:
		_active_tween.tween_property(from_gem, "position", from_gem.get_meta("base_pos"), duration)
	if to_gem and to != from:
		_active_tween.tween_property(to_gem, "position", to_gem.get_meta("base_pos"), duration)
	if mushrooms_enabled:
		var from_mushroom := _mushroom_at(from)
		if from_mushroom and from_mushroom.visible:
			_active_tween.tween_property(from_mushroom, "position", from_mushroom.get_meta("base_pos"), duration)
		if to != from:
			var to_mushroom := _mushroom_at(to)
			if to_mushroom and to_mushroom.visible:
				_active_tween.tween_property(to_mushroom, "position", to_mushroom.get_meta("base_pos"), duration)
	await _active_tween.finished
	_active_tween = null


func _reset_gem_positions(clear_drag_offset: bool = true) -> void:
	for gem in _gem_views:
		gem.position = gem.get_meta("base_pos")
		gem.z_index = 1
		if gem.has_meta("base_scale"):
			gem.scale = gem.get_meta("base_scale")
		if not _drag_active:
			var pos: Vector2i = gem.get_meta("grid_pos")
			if _is_in_bounds(pos):
				gem.modulate = _gem_modulate_for_pos(pos)
				gem.visible = _get_gem(pos) != EMPTY
	_reset_mushroom_positions(clear_drag_offset)
	if clear_drag_offset:
		_drag_offset = Vector2.ZERO


func _reset_mushroom_positions(clear_drag_offset: bool = true) -> void:
	if not mushrooms_enabled:
		return
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			var mushroom := _mushroom_at(pos)
			if mushroom == null:
				continue
			var center := _cell_center(pos)
			mushroom.set_meta("base_pos", center)
			if not _drag_active or clear_drag_offset:
				mushroom.position = center
				mushroom.z_index = 1
				if not _drag_active:
					mushroom.modulate = Color.WHITE


func _cancel_drag() -> void:
	_drag_active = false
	_drag_pointer_is_touch = false
	_drag_from = Vector2i(-1, -1)
	_drag_to = Vector2i(-1, -1)
	_drag_axis = Vector2i.ZERO
	set_process(false)
	_reset_gem_positions()


func _cancel_selection() -> void:
	_clear_selection()


func _kill_tween() -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func cancel_lava_animations() -> void:
	for tween in _lava_tweens:
		if tween and tween.is_valid():
			tween.kill()
	_lava_tweens.clear()
	_lava_settle_animating = false


func _try_run_pending_lava_settle() -> void:
	if not _lava_settle_pending:
		return
	if is_busy() or _shuffle_in_progress or is_lava_animating():
		return
	_lava_settle_pending = false
	call_deferred("settle_all_lava")


func _track_lava_tween(tween: Tween) -> Tween:
	if tween == null:
		return null
	_lava_tweens.append(tween)
	tween.finished.connect(func() -> void:
		_lava_tweens.erase(tween)
	)
	return tween


func _swap_gems(a: Vector2i, b: Vector2i) -> void:
	var temp := _get_gem(a)
	_set_gem(a, _get_gem(b))
	_set_gem(b, temp)


func _swap_mushroom_variants(a: Vector2i, b: Vector2i) -> void:
	if not mushrooms_enabled or not _is_in_bounds(a) or not _is_in_bounds(b):
		return
	if _mushroom_variants.size() != grid_height:
		return
	var temp: int = int(_mushroom_variants[a.y][a.x])
	_mushroom_variants[a.y][a.x] = _mushroom_variants[b.y][b.x]
	_mushroom_variants[b.y][b.x] = temp
	if _mushroom_idle_turns.size() == grid_height:
		var idle_temp: int = int(_mushroom_idle_turns[a.y][a.x])
		_mushroom_idle_turns[a.y][a.x] = _mushroom_idle_turns[b.y][b.x]
		_mushroom_idle_turns[b.y][b.x] = idle_temp
	_refresh_mushroom_at(a)
	_refresh_mushroom_at(b)


func _swap_special_flags(a: Vector2i, b: Vector2i) -> void:
	if not _is_in_bounds(a) or not _is_in_bounds(b):
		return
	if _special_flags.size() != grid_height:
		return
	var temp: int = int(_special_flags[a.y][a.x])
	_special_flags[a.y][a.x] = _special_flags[b.y][b.x]
	_special_flags[b.y][b.x] = temp


func _resolve_board(generation: int) -> void:
	var combo := 0
	var had_special_shape := false
	var bombs_spawned := 0
	while _is_generation_current(generation):
		var matches := _find_matches()
		if matches.is_empty():
			break
		combo += 1
		if _matches_include_special_shape(matches):
			had_special_shape = true
		var bramble_match_cells: Array[Vector2i] = []
		var mushrooms_on_matches: Array[Vector2i] = []
		var gem_clear_matches: Array[Vector2i] = []
		for pos in matches:
			if _has_mushroom(pos):
				mushrooms_on_matches.append(pos)
			if _has_bramble(pos):
				bramble_match_cells.append(pos)
			elif _is_match_gem(_get_gem(pos)):
				gem_clear_matches.append(pos)
		var bomb_spawns := _plan_reward_bomb_spawns(
			gem_clear_matches, combo, had_special_shape, bombs_spawned
		)
		bombs_spawned += bomb_spawns.size()
		if not bramble_match_cells.is_empty():
			await _animate_bramble_clear(bramble_match_cells, generation)
			if not _is_generation_current(generation):
				return
		if not mushrooms_on_matches.is_empty():
			await _animate_mushroom_clear(mushrooms_on_matches, generation)
			if not _is_generation_current(generation):
				return
		await _play_match_anticipation(matches, generation)
		if not _is_generation_current(generation):
			return
		var cleared := 0
		for pos in gem_clear_matches:
			if _get_gem(pos) != EMPTY:
				_set_gem(pos, EMPTY)
				_set_special(pos, SPECIAL_NONE)
				cleared += 1
		## Clear every matched cell first (including where the reward orb will land).
		await _animate_match_clear(gem_clear_matches, generation)
		if not _is_generation_current(generation):
			return
		## Then play the chosen spawn transition into the new potion(s).
		await _animate_bomb_spawns(bomb_spawns, generation)
		if not _is_generation_current(generation):
			return
		_refresh_all_gems()
		if _juice and cleared > 0:
			var points := cleared * 10 * combo
			var score_center := _juice.match_cluster_center(
				gem_clear_matches if not gem_clear_matches.is_empty() else matches,
				Callable(self, "_cell_center")
			)
			_juice.show_score_popup(points, score_center)
		if _juice and combo >= 2:
			var combo_center := _juice.match_cluster_center(matches, Callable(self, "_cell_center"))
			_juice.show_combo_callout(combo, combo_center)
		var cascade_pause := CASCADE_PAUSE
		if _juice:
			cascade_pause = _juice.cascade_pause_for_combo(combo)
		await _wait_if_current(generation, cascade_pause)
		if not _is_generation_current(generation):
			return
		match_resolved.emit(cleared, combo)
		await _animate_gravity_and_refill(generation)
		if not _is_generation_current(generation):
			return
	if _is_generation_current(generation):
		await _ensure_playable_board(generation)


func _cell_center(grid_pos: Vector2i) -> Vector2:
	return _cell_origin(grid_pos) + Vector2(cell_size, cell_size) * 0.5


func _fall_duration(cell_distance: int) -> float:
	return maxf(FALL_ANIM_MIN, float(cell_distance) * FALL_ANIM_DURATION_PER_CELL)


func _lava_micro_rect(macro_x: int, macro_y: int, sub_x: int, sub_y: int) -> Rect2:
	var local := LavaMicro.square_rect(cell_size, _content_inset_ratio(), 0, 0, sub_x, sub_y)
	return Rect2(_cell_origin(Vector2i(macro_x, macro_y)) + local.position, local.size)


func _lava_micro_square_pos(macro_x: int, macro_y: int, sub_x: int, sub_y: int) -> Vector2:
	return _lava_micro_rect(macro_x, macro_y, sub_x, sub_y).position


func _lava_square_pos(x: int, y: int) -> Vector2:
	return _lava_micro_square_pos(x, y, 0, 0)


func _animate_match_clear(matches: Array[Vector2i], generation: int) -> void:
	if matches.is_empty() or not _is_generation_current(generation):
		return
	_match_clear_in_progress = true
	_kill_tween()
	var flash_targets: Array[Dictionary] = []
	for pos in matches:
		var gem := _gem_at(pos)
		if gem == null:
			continue
		var base_scale := gem.scale
		gem.visible = true
		gem.modulate = Color.WHITE
		gem.scale = base_scale
		gem.rotation = 0.0
		flash_targets.append({
			"gem": gem,
			"base_scale": base_scale,
			"gem_type": gem.get_meta("gem_type", 0),
		})
	if flash_targets.is_empty():
		_match_clear_in_progress = false
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		var gem_type: int = entry.gem_type
		## Keep current art (rune or potion) so the symbol stays readable; only lighten via modulate.
		if not gem.has_meta("potion_special"):
			_apply_gem_texture(gem, gem_type, false)
		gem.modulate = Color(
			MATCH_FLASH_BRIGHTNESS,
			MATCH_FLASH_BRIGHTNESS,
			MATCH_FLASH_BRIGHTNESS,
			1.0
		)
		var flash_scale := gem.scale
		entry["flash_scale"] = flash_scale
		_active_tween.tween_property(
			gem, "scale", flash_scale * MATCH_FLASH_SCALE, MATCH_FLASH_DURATION
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		_match_clear_in_progress = false
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		var flash_scale: Vector2 = entry.get("flash_scale", entry.base_scale)
		_active_tween.tween_property(gem, "modulate:a", 0.0, MATCH_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(gem, "scale", flash_scale * 0.5, MATCH_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		_match_clear_in_progress = false
		return
	for entry in flash_targets:
		var gem: Sprite2D = entry.gem
		if gem:
			gem.visible = false
			gem.modulate = Color.WHITE
			gem.scale = entry.base_scale
	_match_clear_in_progress = false


func _compute_gravity_moves_for_column(x: int) -> Array:
	var gems: Array = []
	for y in range(grid_height):
		var pos := Vector2i(x, y)
		var gem_type := _get_gem(pos)
		if not _cell_participates_in_gravity(pos, gem_type):
			continue
		var entry := {
			"from_y": y,
			"type": gem_type,
			"special": _get_special(pos),
		}
		if mushrooms_enabled:
			entry["mushroom"] = _get_mushroom_variant(pos)
			entry["mushroom_idle"] = _get_mushroom_idle_turns(pos)
		if brambles_enabled:
			entry["bramble"] = _get_bramble_variant(pos)
		gems.append(entry)
	var slots: Array[int] = []
	for y in range(grid_height - 1, -1, -1):
		if _get_gem(Vector2i(x, y)) != LAVA_GEM:
			slots.append(y)
	var moves: Array = []
	var count := mini(gems.size(), slots.size())
	for i in range(count):
		var gem_entry: Dictionary = gems[gems.size() - 1 - i]
		var from_y: int = gem_entry.from_y
		var to_y: int = slots[i]
		if from_y != to_y:
			var move := {
				"from_y": from_y,
				"to_y": to_y,
				"type": gem_entry.type,
				"special": int(gem_entry.get("special", SPECIAL_NONE)),
			}
			if mushrooms_enabled:
				move["mushroom"] = gem_entry.get("mushroom", MUSHROOM_VARIANT_NONE)
				move["mushroom_idle"] = int(gem_entry.get("mushroom_idle", 0))
			if brambles_enabled:
				move["bramble"] = gem_entry.get("bramble", BRAMBLE_VARIANT_NONE)
			moves.append(move)
	return moves


func _compute_refill_spawns_for_column(x: int) -> Array:
	var spawns: Array = []
	if not gem_refill_enabled or lava_refill_enabled:
		return spawns
	for y in range(grid_height):
		if _get_gem(Vector2i(x, y)) != EMPTY:
			continue
		var gem_type := _random_gem_type()
		var safety := 0
		while _would_create_match(x, y, gem_type) and safety < 32:
			gem_type = _random_gem_type()
			safety += 1
		spawns.append({"to_y": y, "type": gem_type})
	return spawns


func _animate_gravity_and_refill(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	var gravity_moves: Array = []
	for x in range(grid_width):
		var column_moves := _compute_gravity_moves_for_column(x)
		for move in column_moves:
			gravity_moves.append({
				"x": x,
				"from_y": move.from_y,
				"to_y": move.to_y,
				"type": move.type,
				"special": move.get("special", SPECIAL_NONE),
				"mushroom": move.get("mushroom", MUSHROOM_VARIANT_NONE),
				"bramble": move.get("bramble", BRAMBLE_VARIANT_NONE),
			})
		_apply_gravity_column(x)
	if not gravity_moves.is_empty():
		await _animate_gravity_moves(gravity_moves, generation)
		if not _is_generation_current(generation):
			return
		_sync_gems_after_gravity(gravity_moves)
	_refresh_all_mushrooms()
	if brambles_enabled:
		_refresh_all_brambles()
	var refill_spawns: Array = []
	for x in range(grid_width):
		var column_spawns := _compute_refill_spawns_for_column(x)
		for spawn in column_spawns:
			refill_spawns.append({"x": x, "to_y": spawn.to_y, "type": spawn.type})
			_set_gem(Vector2i(x, spawn.to_y), spawn.type)
	if refill_spawns.is_empty():
		_refresh_all_gems()
		_reset_gem_positions()
		if lava_refill_enabled:
			await _settle_all_lava_internal(generation)
		return
	await _animate_refill_spawns(refill_spawns, generation)
	if not _is_generation_current(generation):
		return
	_refresh_all_gems()
	_reset_gem_positions()
	if lava_refill_enabled:
		await _settle_all_lava_internal(generation)


func _animate_gravity_moves(moves: Array, generation: int) -> void:
	if moves.is_empty() or not _is_generation_current(generation):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	var fall_sources: Dictionary = {}
	for move in moves:
		fall_sources[Vector2i(move.x, move.from_y)] = true
	for move in moves:
		var x: int = move.x
		var from_y: int = move.from_y
		var to_y: int = move.to_y
		var gem := _gem_at(Vector2i(x, from_y))
		if gem == null:
			continue
		_apply_cell_visual(gem, int(move.type), int(move.get("special", SPECIAL_NONE)))
		gem.visible = true
		gem.modulate = Color.WHITE
		gem.rotation = 0.0
		gem.position = _cell_center(Vector2i(x, from_y))
		var target := _cell_center(Vector2i(x, to_y))
		var distance := absi(to_y - from_y)
		var duration := _fall_duration(distance)
		_active_tween.tween_property(gem, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if mushrooms_enabled and int(move.get("mushroom", MUSHROOM_VARIANT_NONE)) != MUSHROOM_VARIANT_NONE:
			var mushroom := _mushroom_at(Vector2i(x, from_y))
			if mushroom:
				mushroom.visible = true
				mushroom.modulate = Color.WHITE
				mushroom.position = _cell_center(Vector2i(x, from_y))
				_active_tween.tween_property(mushroom, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if brambles_enabled and int(move.get("bramble", BRAMBLE_VARIANT_NONE)) != BRAMBLE_VARIANT_NONE:
			var bramble := _bramble_at(Vector2i(x, from_y))
			if bramble:
				bramble.visible = true
				bramble.modulate = Color.WHITE
				bramble.position = _cell_center(Vector2i(x, from_y))
				_active_tween.tween_property(bramble, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if to_y != from_y:
			var dest_key := Vector2i(x, to_y)
			if fall_sources.has(dest_key):
				continue
			var dest := _gem_at(dest_key)
			if dest and dest != gem:
				dest.visible = false
	await _active_tween.finished
	_active_tween = null


func _sync_gems_after_gravity(moves: Array) -> void:
	var source_cells: Dictionary = {}
	for move in moves:
		source_cells[Vector2i(move.x, move.from_y)] = true
	_refresh_all_gems()
	_reset_gem_positions()
	for key in source_cells.keys():
		if _get_gem(key) == EMPTY:
			var gem := _gem_at(key)
			if gem:
				gem.visible = false


func _animate_refill_spawns(spawns: Array, generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	var gem_spawns: Array = []
	var lava_spawns: Array = []
	for spawn in spawns:
		if spawn.type == LAVA_GEM:
			lava_spawns.append(spawn)
		else:
			gem_spawns.append(spawn)
	if not gem_spawns.is_empty():
		await _animate_gem_refill_spawns(gem_spawns, generation)
		if not _is_generation_current(generation):
			return
	if not lava_spawns.is_empty():
		_animate_lava_refill_spawns(lava_spawns, generation)


func _animate_gem_refill_spawns(spawns: Array, generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for spawn in spawns:
		var x: int = spawn.x
		var to_y: int = spawn.to_y
		var gem := _gem_at(Vector2i(x, to_y))
		if gem == null:
			continue
		_set_gem_visual_type(gem, spawn.type)
		var target := _cell_center(Vector2i(x, to_y))
		var start_y := to_y - grid_height
		var start := _cell_center(Vector2i(x, start_y))
		gem.position = start
		gem.visible = true
		gem.modulate = Color.WHITE
		var distance := absi(to_y - start_y)
		var duration := _fall_duration(distance)
		_active_tween.tween_property(gem, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null


func _animate_lava_refill_spawns(spawns: Array, generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	for spawn in spawns:
		var x: int = spawn.x
		var to_y: int = spawn.to_y
		_refresh_lava_micro_cell(x, to_y)
	if not _is_generation_current(generation):
		return
	_refresh_all_gems()
	_reset_gem_positions()


func _apply_gravity_column(x: int) -> void:
	var gems: Array = []
	for y in range(grid_height):
		var pos := Vector2i(x, y)
		var gem_type := _get_gem(pos)
		if not _cell_participates_in_gravity(pos, gem_type):
			continue
		var entry := {
			"from_y": y,
			"type": gem_type,
			"special": _get_special(pos),
		}
		if mushrooms_enabled:
			entry["mushroom"] = _get_mushroom_variant(pos)
			entry["mushroom_idle"] = _get_mushroom_idle_turns(pos)
		if brambles_enabled:
			entry["bramble"] = _get_bramble_variant(pos)
		gems.append(entry)
	for entry in gems:
		var from_pos := Vector2i(x, entry.from_y)
		_set_gem(from_pos, EMPTY)
		_set_special(from_pos, SPECIAL_NONE)
		if mushrooms_enabled:
			_mushroom_variants[from_pos.y][from_pos.x] = MUSHROOM_VARIANT_NONE
			if _mushroom_idle_turns.size() == grid_height:
				_mushroom_idle_turns[from_pos.y][from_pos.x] = 0
		if brambles_enabled:
			_bramble_variants[from_pos.y][from_pos.x] = BRAMBLE_VARIANT_NONE
			if _bramble_idle_turns.size() == grid_height:
				_bramble_idle_turns[from_pos.y][from_pos.x] = 0
	var slots: Array[int] = []
	for y in range(grid_height - 1, -1, -1):
		if _get_gem(Vector2i(x, y)) != LAVA_GEM:
			slots.append(y)
	for i in range(mini(gems.size(), slots.size())):
		var gem_entry: Dictionary = gems[gems.size() - 1 - i]
		var dest_pos := Vector2i(x, slots[i])
		_set_gem(dest_pos, gem_entry.type)
		_set_special(dest_pos, int(gem_entry.get("special", SPECIAL_NONE)))
		if mushrooms_enabled:
			_mushroom_variants[dest_pos.y][dest_pos.x] = gem_entry.get("mushroom", MUSHROOM_VARIANT_NONE)
			if _mushroom_idle_turns.size() == grid_height:
				_mushroom_idle_turns[dest_pos.y][dest_pos.x] = int(gem_entry.get("mushroom_idle", 0))
		if brambles_enabled:
			_bramble_variants[dest_pos.y][dest_pos.x] = gem_entry.get("bramble", BRAMBLE_VARIANT_NONE)


func _cell_participates_in_gravity(pos: Vector2i, gem_type: int) -> bool:
	if _is_special_bomb(_get_special(pos)):
		return true
	return _is_match_gem(gem_type)


func _find_matches() -> Array[Vector2i]:
	# Union of every horizontal and vertical run of 3+ (includes L and T shapes).
	var matched: Dictionary = {}
	if not _is_grid_valid():
		return []
	_mark_line_runs(matched, true)
	_mark_line_runs(matched, false)
	var result: Array[Vector2i] = []
	for key in matched.keys():
		result.append(key)
	return result


func _has_matches_in_playable_range() -> bool:
	return _has_matches_in_playable_window()


func _board_has_matches_for_shuffle() -> bool:
	## Shuffle only cares about matches the player can interact with.
	return _has_matches_in_playable_window()


## Fast match probe: scan the playable column window (plus a small pad), not the full endless board.
func _has_matches_in_playable_window() -> bool:
	if not _is_grid_valid():
		return false
	var lo := 0
	var hi := grid_width - 1
	if _playable_range_active():
		lo = _playable_col_min
		hi = _playable_col_max
	return _has_matches_intersecting_columns(lo, hi)


func _has_matches_intersecting_columns(lo: int, hi: int) -> bool:
	if lo > hi or grid_width <= 0 or grid_height <= 0:
		return false
	lo = clampi(lo, 0, grid_width - 1)
	hi = clampi(hi, 0, grid_width - 1)
	var scan_lo := maxi(0, lo - PLAYABLE_MATCH_SCAN_PAD)
	var scan_hi := mini(grid_width - 1, hi + PLAYABLE_MATCH_SCAN_PAD)
	## Horizontal runs: pad the scan, but only count runs that touch [lo, hi].
	for y in range(grid_height):
		var x := scan_lo
		while x <= scan_hi:
			var run_type := _gem_type_for_matching(Vector2i(x, y))
			if not _is_matching_run_type(run_type):
				x += 1
				continue
			var start := x
			x += 1
			while x <= scan_hi and _gem_type_for_matching(Vector2i(x, y)) == run_type:
				x += 1
			if x - start >= 3:
				for rx in range(start, x):
					if rx >= lo and rx <= hi:
						return true
	## Vertical runs: only columns inside the playable span can count.
	for x in range(lo, hi + 1):
		var y := 0
		while y < grid_height:
			var run_type := _gem_type_for_matching(Vector2i(x, y))
			if not _is_matching_run_type(run_type):
				y += 1
				continue
			var start := y
			y += 1
			while y < grid_height and _gem_type_for_matching(Vector2i(x, y)) == run_type:
				y += 1
			if y - start >= 3:
				return true
	return false


func _mark_line_runs(matched: Dictionary, horizontal: bool) -> void:
	if horizontal:
		for y in range(grid_height):
			var run_start := 0
			var run_type := _gem_type_for_matching(Vector2i(0, y))
			for x in range(1, grid_width + 1):
				var curr_type := _gem_type_for_matching(Vector2i(x, y)) if x < grid_width else EMPTY - 1
				if x < grid_width and curr_type == run_type and _is_match_gem(run_type):
					continue
				if x - run_start >= 3 and _is_match_gem(run_type):
					for rx in range(run_start, x):
						matched[Vector2i(rx, y)] = true
				if x < grid_width:
					run_start = x
					run_type = curr_type
	else:
		for x in range(grid_width):
			var run_start := 0
			var run_type := _gem_type_for_matching(Vector2i(x, 0))
			for y in range(1, grid_height + 1):
				var curr_type := _gem_type_for_matching(Vector2i(x, y)) if y < grid_height else EMPTY - 1
				if y < grid_height and curr_type == run_type and _is_match_gem(run_type):
					continue
				if y - run_start >= 3 and _is_match_gem(run_type):
					for ry in range(run_start, y):
						matched[Vector2i(x, ry)] = true
				if y < grid_height:
					run_start = y
					run_type = curr_type


func _matches_include_special_shape(matches: Array[Vector2i]) -> bool:
	if matches.is_empty():
		return false
	var matched: Dictionary = {}
	for pos in matches:
		matched[pos] = true
	for run in _collect_line_runs(4):
		for cell in run.get("cells", []):
			if matched.has(cell):
				return true
	# T / L / cross: a matched cell that sits in both a horizontal and vertical 3+ run.
	for pos in matches:
		if _axis_run_length(pos, Vector2i(1, 0)) >= 3 and _axis_run_length(pos, Vector2i(0, 1)) >= 3:
			return true
	return false


func _axis_run_length(pos: Vector2i, axis: Vector2i) -> int:
	var gem_type := _gem_type_for_matching(pos)
	if not _is_match_gem(_get_gem(pos)):
		return 0
	var count := 1
	var cursor := pos + axis
	while _is_in_bounds(cursor) and _gem_type_for_matching(cursor) == gem_type:
		count += 1
		cursor += axis
	cursor = pos - axis
	while _is_in_bounds(cursor) and _gem_type_for_matching(cursor) == gem_type:
		count += 1
		cursor -= axis
	return count


func _collect_line_runs(min_length: int) -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	if not _is_grid_valid():
		return runs
	# Horizontal
	for y in range(grid_height):
		var run_start := 0
		var run_type := _gem_type_for_matching(Vector2i(0, y))
		for x in range(1, grid_width + 1):
			var curr_type := _gem_type_for_matching(Vector2i(x, y)) if x < grid_width else EMPTY - 1
			if x < grid_width and curr_type == run_type and _is_matching_run_type(run_type):
				continue
			var length := x - run_start
			if length >= min_length and _is_matching_run_type(run_type):
				var cells: Array[Vector2i] = []
				for rx in range(run_start, x):
					cells.append(Vector2i(rx, y))
				runs.append({
					"cells": cells,
					"gem_type": run_type,
					"horizontal": true,
					"length": length,
				})
			if x < grid_width:
				run_start = x
				run_type = curr_type
	# Vertical
	for x in range(grid_width):
		var run_start := 0
		var run_type := _gem_type_for_matching(Vector2i(x, 0))
		for y in range(1, grid_height + 1):
			var curr_type := _gem_type_for_matching(Vector2i(x, y)) if y < grid_height else EMPTY - 1
			if y < grid_height and curr_type == run_type and _is_matching_run_type(run_type):
				continue
			var length := y - run_start
			if length >= min_length and _is_matching_run_type(run_type):
				var cells: Array[Vector2i] = []
				for ry in range(run_start, y):
					cells.append(Vector2i(x, ry))
				runs.append({
					"cells": cells,
					"gem_type": run_type,
					"horizontal": false,
					"length": length,
				})
			if y < grid_height:
				run_start = y
				run_type = curr_type
	return runs


func _is_matching_run_type(gem_type: int) -> bool:
	## Exclude bomb sentinel types (negative) and empty.
	return gem_type >= 0 and _is_match_gem(gem_type)


func _bomb_reward_count(combo: int, had_special_shape: bool) -> int:
	## 2x → 1 orb, 3x → 2 orbs, … Special 4+/T with no cascade still awards 1.
	var count := maxi(0, combo - 1)
	if had_special_shape:
		count = maxi(count, 1)
	return count


func _roll_bomb_special() -> int:
	return randi_range(SPECIAL_BOMB_MIN, SPECIAL_BOMB_MAX)


func _plan_reward_bomb_spawns(
	clear_cells: Array[Vector2i],
	combo: int,
	had_special_shape: bool,
	already_spawned: int
) -> Array[Dictionary]:
	var need := _bomb_reward_count(combo, had_special_shape) - already_spawned
	if need <= 0 or clear_cells.is_empty():
		return []
	var candidates: Array[Vector2i] = clear_cells.duplicate()
	for i in range(candidates.size() - 1, 0, -1):
		var j := randi_range(0, i)
		var tmp: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	# Prefer the swapped-to cell when it was part of this clear.
	if candidates.has(_last_swap_to):
		candidates.erase(_last_swap_to)
		candidates.insert(0, _last_swap_to)
	var spawns: Array[Dictionary] = []
	for i in range(mini(need, candidates.size())):
		spawns.append({
			"pos": candidates[i],
			"special": _roll_bomb_special(),
		})
	return spawns


func _convert_cell_to_bomb(pos: Vector2i, special: int) -> void:
	if not _is_in_bounds(pos) or not _is_special_bomb(special):
		return
	_set_gem(pos, SPIRIT_GEM_TYPE)
	_set_special(pos, special)
	if mushrooms_enabled:
		_set_mushroom_variant(pos, MUSHROOM_VARIANT_NONE)
	if brambles_enabled:
		_set_bramble_variant(pos, BRAMBLE_VARIANT_NONE)


func _animate_bomb_spawns(spawns: Array[Dictionary], generation: int) -> void:
	if spawns.is_empty() or not _is_generation_current(generation):
		return
	## Brief beat after the clear pop so the new potion reads as a separate beat.
	await _wait_if_current(generation, 0.08)
	if not _is_generation_current(generation):
		return
	_match_clear_in_progress = true
	var entries: Array[Dictionary] = []
	for spawn in spawns:
		var pos: Vector2i = spawn.pos
		_convert_cell_to_bomb(pos, int(spawn.special))
		var gem := _gem_at(pos)
		if gem == null:
			continue
		_update_gem_visual(gem)
		var base_scale: Vector2 = gem.get_meta("base_scale", gem.scale)
		var rest_pos := _cell_center(pos)
		var target_modulate := _gem_modulate_for_pos(pos)
		gem.visible = true
		gem.position = rest_pos
		gem.rotation = -TAU
		gem.scale = Vector2.ZERO
		gem.modulate = target_modulate
		gem.z_index = 0
		entries.append({
			"gem": gem,
			"base_scale": base_scale,
			"rest_pos": rest_pos,
			"target_modulate": target_modulate,
		})
	if entries.is_empty():
		_match_clear_in_progress = false
		return
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	var duration := SPECIAL_SPAWN_DURATION
	for entry in entries:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_active_tween.tween_property(gem, "rotation", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(gem, "scale", base_scale, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		_match_clear_in_progress = false
		return
	for entry in entries:
		var gem: Sprite2D = entry.gem
		if gem != null and is_instance_valid(gem):
			gem.rotation = 0.0
			gem.position = entry.rest_pos
			gem.scale = entry.base_scale
			gem.modulate = entry.target_modulate
	_match_clear_in_progress = false


func _is_special_bomb(special: int) -> bool:
	return special >= SPECIAL_BOMB_MIN and special <= SPECIAL_BOMB_MAX


func _activate_bomb_tap(origin: Vector2i) -> void:
	if is_busy() or not is_board_ready():
		return
	if not _is_special_bomb(_get_special(origin)):
		return
	var generation := _board_generation
	_set_busy(true)
	move_committed.emit()
	await _detonate_bombs([origin], generation)
	if not _is_generation_current(generation):
		return
	await _animate_gravity_and_refill(generation)
	if not _is_generation_current(generation):
		return
	await _resolve_board(generation)
	if not _is_generation_current(generation):
		return
	_set_busy(false)
	if lava_refill_enabled and has_drain_path():
		await get_tree().process_frame
		if _is_generation_current(generation):
			drain_path_opened.emit()


func _detonate_bombs(origins: Array[Vector2i], generation: int) -> void:
	var clear_set: Dictionary = {}
	var bomb_queue: Array[Vector2i] = []
	var queued: Dictionary = {}
	for origin in origins:
		if not queued.has(origin):
			queued[origin] = true
			bomb_queue.append(origin)
	var i := 0
	while i < bomb_queue.size():
		var pos: Vector2i = bomb_queue[i]
		i += 1
		var special := _get_special(pos)
		if not _is_special_bomb(special):
			continue
		for cell in _bomb_clear_cells(pos, special):
			clear_set[cell] = true
			if cell != pos and _is_special_bomb(_get_special(cell)) and not queued.has(cell):
				queued[cell] = true
				bomb_queue.append(cell)
	var clear_cells: Array[Vector2i] = []
	for key in clear_set.keys():
		clear_cells.append(key)
	if clear_cells.is_empty():
		return
	var bramble_cells: Array[Vector2i] = []
	var mushroom_cells: Array[Vector2i] = []
	var gem_cells: Array[Vector2i] = []
	for pos in clear_cells:
		if _has_mushroom(pos):
			mushroom_cells.append(pos)
		if _has_bramble(pos):
			bramble_cells.append(pos)
		elif _get_gem(pos) != EMPTY and _get_gem(pos) != LAVA_GEM:
			gem_cells.append(pos)
	if not bramble_cells.is_empty():
		await _animate_bramble_clear(bramble_cells, generation)
		if not _is_generation_current(generation):
			return
	if not mushroom_cells.is_empty():
		await _animate_mushroom_clear(mushroom_cells, generation)
		if not _is_generation_current(generation):
			return
	await _play_match_anticipation(clear_cells, generation)
	if not _is_generation_current(generation):
		return
	var cleared := 0
	for pos in gem_cells:
		if _get_gem(pos) != EMPTY and _get_gem(pos) != LAVA_GEM:
			_set_gem(pos, EMPTY)
			_set_special(pos, SPECIAL_NONE)
			cleared += 1
	await _animate_match_clear(gem_cells, generation)
	if not _is_generation_current(generation):
		return
	_refresh_all_gems()
	if _juice and cleared > 0:
		var points := cleared * 10
		var score_center := _juice.match_cluster_center(gem_cells, Callable(self, "_cell_center"))
		_juice.show_score_popup(points, score_center)
	if cleared > 0:
		match_resolved.emit(cleared, 1)


func _bomb_clear_cells(origin: Vector2i, special: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var seen: Dictionary = {}
	var offsets: Array[Vector2i] = [Vector2i.ZERO]
	match special:
		SPECIAL_BOMB_RING:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					offsets.append(Vector2i(dx, dy))
		SPECIAL_BOMB_RIGHT:
			for step in range(1, 6):
				offsets.append(Vector2i(step, 0))
		SPECIAL_BOMB_COLUMN:
			for step in range(-2, 3):
				if step == 0:
					continue
				offsets.append(Vector2i(0, step))
		SPECIAL_BOMB_PLUS:
			for step in range(1, 3):
				offsets.append(Vector2i(step, 0))
				offsets.append(Vector2i(-step, 0))
				offsets.append(Vector2i(0, step))
				offsets.append(Vector2i(0, -step))
		SPECIAL_BOMB_X:
			for step in range(1, 3):
				offsets.append(Vector2i(step, step))
				offsets.append(Vector2i(step, -step))
				offsets.append(Vector2i(-step, step))
				offsets.append(Vector2i(-step, -step))
	for offset in offsets:
		var p: Vector2i = origin + offset
		if not _is_in_bounds(p) or seen.has(p):
			continue
		if _playable_range_active() and not _column_in_playable_range(p.x):
			continue
		seen[p] = true
		cells.append(p)
	return cells


func _get_special(pos: Vector2i) -> int:
	if not _is_in_bounds(pos) or _special_flags.size() != grid_height:
		return SPECIAL_NONE
	if _special_flags[pos.y].size() <= pos.x:
		return SPECIAL_NONE
	return int(_special_flags[pos.y][pos.x])


func _set_special(pos: Vector2i, special: int) -> void:
	if not _is_in_bounds(pos) or _special_flags.size() != grid_height:
		return
	if _special_flags[pos.y].size() <= pos.x:
		return
	_special_flags[pos.y][pos.x] = special


func _clear_all_specials() -> void:
	if _special_flags.size() != grid_height:
		return
	for y in range(grid_height):
		for x in range(grid_width):
			_special_flags[y][x] = SPECIAL_NONE


func _gem_modulate_for_pos(_pos: Vector2i) -> Color:
	## Potions use their own art colors; runes stay untinted.
	return Color.WHITE


func _would_create_match(x: int, y: int, gem_type: int, row: Array[int] = []) -> bool:
	if gem_type == EMPTY:
		return false
	if x >= 2 and row.size() >= x:
		if row[x - 1] == gem_type and row[x - 2] == gem_type:
			return true
	if y >= 2 and _is_grid_valid() and _grid.size() > y - 1 and _grid[y - 1].size() > x:
		if not row.is_empty():
			if int(_grid[y - 1][x]) == gem_type and _grid.size() > y - 2 and _grid[y - 2].size() > x and int(_grid[y - 2][x]) == gem_type:
				return true
		elif _get_gem(Vector2i(x, y - 1)) == gem_type and _get_gem(Vector2i(x, y - 2)) == gem_type:
			return true
	return false


func _has_possible_moves() -> bool:
	if not _is_grid_valid():
		return false
	## Tapping a bomb counts as a move.
	for y in range(grid_height):
		for x in range(grid_width):
			if not _column_in_playable_range(x):
				continue
			var pos := Vector2i(x, y)
			if _has_bramble(pos):
				continue
			if _is_special_bomb(_get_special(pos)):
				return true
	for y in range(grid_height):
		for x in range(grid_width):
			if not _column_in_playable_range(x):
				continue
			var pos := Vector2i(x, y)
			if not _cell_can_swap(pos):
				continue
			for offset in [Vector2i(1, 0), Vector2i(0, 1)]:
				var neighbor: Vector2i = pos + offset
				if not _is_in_bounds(neighbor):
					continue
				if not _swap_in_playable_range(pos, neighbor):
					continue
				if not _cell_can_swap(neighbor):
					continue
				if _swap_would_create_match(pos, neighbor):
					return true
	return false


func _cell_can_swap(pos: Vector2i) -> bool:
	if _has_bramble(pos):
		return false
	if _is_special_bomb(_get_special(pos)):
		return true
	return _is_match_gem(_get_gem(pos))


func _swap_would_create_match(a: Vector2i, b: Vector2i) -> bool:
	_swap_gems(a, b)
	_swap_special_flags(a, b)
	## Local check: a swap can only create matches that include a and/or b.
	var creates_match := _cells_form_playable_match(a, b)
	_swap_gems(a, b)
	_swap_special_flags(a, b)
	return creates_match


func _cells_form_playable_match(a: Vector2i, b: Vector2i) -> bool:
	if _axis_run_is_playable_match(a, Vector2i(1, 0)) or _axis_run_is_playable_match(a, Vector2i(0, 1)):
		return true
	if b != a and (
		_axis_run_is_playable_match(b, Vector2i(1, 0)) or _axis_run_is_playable_match(b, Vector2i(0, 1))
	):
		return true
	return false


## True when pos sits in a 3+ run whose every cell is inside the playable column window
## (matches the old full-board rule used by _match_counts_as_playable_move).
func _axis_run_is_playable_match(pos: Vector2i, axis: Vector2i) -> bool:
	if _axis_run_length(pos, axis) < 3:
		return false
	if not _playable_range_active():
		return true
	if not _column_in_playable_range(pos.x):
		return false
	var gem_type := _gem_type_for_matching(pos)
	var cursor := pos + axis
	while _is_in_bounds(cursor) and _gem_type_for_matching(cursor) == gem_type:
		if not _column_in_playable_range(cursor.x):
			return false
		cursor += axis
	cursor = pos - axis
	while _is_in_bounds(cursor) and _gem_type_for_matching(cursor) == gem_type:
		if not _column_in_playable_range(cursor.x):
			return false
		cursor -= axis
	return true


func _match_counts_as_playable_move() -> bool:
	## Legacy helper: prefer _cells_form_playable_match after a known swap.
	return _has_matches_in_playable_window()


func _collect_gem_types() -> Array[int]:
	var types: Array[int] = []
	for y in range(grid_height):
		for x in range(grid_width):
			if not _column_in_playable_range(x):
				continue
			var gem_type := _get_gem(Vector2i(x, y))
			if _is_match_gem(gem_type):
				types.append(gem_type)
	return types


func _apply_gem_types(types: Array[int]) -> void:
	var index := 0
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if not _column_in_playable_range(x):
				continue
			if _has_bramble(pos):
				continue
			if not _is_match_gem(_get_gem(pos)):
				continue
			_set_gem(pos, types[index])
			index += 1


func _force_playable_start() -> bool:
	for _attempt in range(MAX_BOARD_BUILD_ATTEMPTS):
		_fill_grid_without_matches()
		if _board_has_matches_for_shuffle():
			continue
		if _has_possible_moves():
			return true
		var pairs := _collect_playable_swap_pairs()
		pairs.shuffle()
		for entry in pairs:
			if _try_create_swap_move(entry[0], entry[1], entry[2]):
				if not _board_has_matches_for_shuffle() and _has_possible_moves():
					return true
	return _shuffle_until_playable()


func _collect_playable_swap_pairs() -> Array:
	var pairs: Array = []
	if not _playable_range_active():
		for y in range(grid_height):
			for x in range(grid_width):
				_append_swap_pair_candidates(pairs, Vector2i(x, y))
		return pairs
	for y in range(grid_height):
		for x in range(_playable_col_min, _playable_col_max + 1):
			_append_swap_pair_candidates(pairs, Vector2i(x, y))
	return pairs


func _append_swap_pair_candidates(pairs: Array, a: Vector2i) -> void:
	if not _is_match_gem(_get_gem(a)):
		return
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		var b: Vector2i = a + offset
		if not _is_in_bounds(b):
			continue
		if _playable_range_active() and not _swap_in_playable_range(a, b):
			continue
		if not _is_match_gem(_get_gem(b)):
			continue
		var before: Vector2i = a - offset
		if not _is_in_bounds(before):
			continue
		if _playable_range_active() and not _column_in_playable_range(before.x):
			continue
		pairs.append([a, b, offset])


func _try_create_swap_move(a: Vector2i, b: Vector2i, offset: Vector2i) -> bool:
	var types := _active_gem_type_indices()
	if types.size() < 2:
		return false
	var before: Vector2i = a - offset
	var match_type: int = types[randi() % types.size()]
	var other_type: int = types[0]
	for gem_type in types:
		if gem_type != match_type:
			other_type = gem_type
			break
	_set_gem(before, match_type)
	_set_gem(a, other_type)
	_set_gem(b, match_type)
	if _board_has_matches_for_shuffle():
		return false
	_swap_gems(a, b)
	var creates_match := _cells_form_playable_match(a, b)
	_swap_gems(a, b)
	return creates_match and _has_possible_moves()


func _shuffle_until_playable() -> bool:
	var types := _collect_gem_types()
	if types.is_empty():
		return false
	for _attempt in range(MAX_SHUFFLE_ATTEMPTS):
		types.shuffle()
		_apply_gem_types(types)
		_clear_all_specials()
		if not _board_has_matches_for_shuffle() and _has_possible_moves():
			_refresh_all_gems()
			return true
	return false


## Same as _shuffle_until_playable, but yields frames so hide/mid tweens keep running.
func _shuffle_until_playable_async(generation: int) -> bool:
	var types := _collect_gem_types()
	if types.is_empty():
		return false
	for attempt in range(MAX_SHUFFLE_ATTEMPTS):
		if not _is_generation_current(generation):
			return false
		types.shuffle()
		_apply_gem_types(types)
		_clear_all_specials()
		if not _board_has_matches_for_shuffle() and _has_possible_moves():
			return true
		## Spread heavy move-checks across frames so the spin-out never freezes.
		await get_tree().process_frame
	return false


func ensure_starting_playability_silent() -> bool:
	if not is_board_ready():
		return false
	if _starting_playability_ok:
		return true
	if _find_matches().is_empty() and _has_possible_moves():
		_starting_playability_ok = true
		return true
	if _shuffle_until_playable():
		_refresh_all_gems()
		_reset_gem_positions()
		_starting_playability_ok = true
		return true
	if _force_playable_start():
		_refresh_all_gems()
		_reset_gem_positions()
		_starting_playability_ok = true
		return true
	return false


func _deferred_ensure_starting_playability() -> void:
	if not is_inside_tree() or not is_board_ready():
		return
	ensure_starting_playability_silent()


func _deferred_ensure_playable_board() -> void:
	if not is_inside_tree() or not is_board_ready():
		return
	if _has_possible_moves():
		return
	if uses_skip_instead_of_shuffle():
		ensure_starting_playability_silent()
		return
	await _ensure_playable_board(_board_generation)


func _run_immediate_chase_playability_recovery() -> void:
	if not is_inside_tree() or not is_board_ready():
		return
	if _has_possible_moves():
		return
	_pending_playability_recovery = false
	await _animate_board_shuffle(_board_generation)


func run_pending_playability_recovery() -> void:
	if not _pending_playability_recovery:
		return
	_pending_playability_recovery = false
	if not is_board_ready():
		return
	if _has_possible_moves():
		return
	await _animate_board_shuffle(_board_generation)


func _ensure_playable_board(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	if has_drain_path():
		return
	if _has_possible_moves():
		return
	await _wait_for_lava_idle(generation)
	if not _is_generation_current(generation):
		return
	if has_drain_path():
		return
	if _has_possible_moves():
		return
	if uses_skip_instead_of_shuffle():
		_pending_playability_recovery = true
		return
	await _animate_board_shuffle(generation)


func _try_recover_playability_without_fill(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	if _has_possible_moves():
		return
	if _shuffle_until_playable():
		_refresh_all_gems()
		_reset_gem_positions()


func _wait_for_lava_idle(generation: int) -> void:
	while _is_generation_current(generation) and is_lava_animating():
		await get_tree().process_frame


func _animate_board_shuffle(generation: int) -> void:
	_shuffle_in_progress = true
	board_busy_changed.emit(is_busy())
	if not _is_generation_current(generation):
		_end_board_shuffle()
		return
	if has_drain_path():
		_end_board_shuffle()
		return
	await _animate_shuffle_announcement(generation)
	if not _is_generation_current(generation):
		_end_board_shuffle()
		return
	cancel_lava_animations()
	_refresh_all_lava_visuals(true)
	await _wait_for_lava_idle(generation)
	if not _is_generation_current(generation):
		_end_board_shuffle()
		return
	## Start hide tween, then compute the new layout while it (and later a mid hold) runs.
	_start_shuffle_hide_tween()
	var mid_started_msec := Time.get_ticks_msec()
	await _shuffle_until_playable_async(generation)
	if not _is_generation_current(generation):
		_end_board_shuffle()
		return
	if _active_tween != null and is_instance_valid(_active_tween) and _active_tween.is_running():
		await _active_tween.finished
	_active_tween = null
	var mid_elapsed := (Time.get_ticks_msec() - mid_started_msec) / 1000.0
	var mid_remaining := SHUFFLE_MID_MIN_DURATION - mid_elapsed
	if mid_remaining > 0.0:
		await _wait_if_current(generation, mid_remaining)
	if not _is_generation_current(generation):
		_end_board_shuffle()
		return
	_refresh_all_gems()
	_reset_gem_positions()
	_prepare_shuffle_reveal_gems()
	if lava_refill_enabled:
		await _settle_all_lava_internal(generation)
		if not _is_generation_current(generation):
			_end_board_shuffle()
			return
		_prepare_shuffle_reveal_gems()
	await _animate_shuffle_reveal_spin_drop(generation)
	_end_board_shuffle()


func _end_board_shuffle() -> void:
	_shuffle_in_progress = false
	_set_shuffle_label_visible(false)
	_try_run_pending_lava_settle()
	board_busy_changed.emit(is_busy())


func _animate_shuffle_announcement(generation: int) -> void:
	_ensure_shuffle_label()
	_set_shuffle_label_visible(true)
	await _wait_if_current(generation, SHUFFLE_ANNOUNCE_DURATION)


func _ensure_shuffle_label() -> void:
	if _shuffle_label != null and is_instance_valid(_shuffle_label):
		_position_shuffle_label()
		return
	_shuffle_label = Label.new()
	_shuffle_label.name = "ShuffleLabel"
	_shuffle_label.text = "Shuffling"
	_shuffle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shuffle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shuffle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shuffle_label.add_theme_font_size_override("font_size", 28)
	_shuffle_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82, 1.0))
	_shuffle_label.add_theme_color_override("font_outline_color", Color(0.12, 0.1, 0.08, 1.0))
	_shuffle_label.add_theme_constant_override("outline_size", 6)
	_shuffle_label.z_index = 20
	add_child(_shuffle_label)
	_position_shuffle_label()


func _position_shuffle_label() -> void:
	if _shuffle_label == null:
		return
	_shuffle_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shuffle_label.set_offsets_preset(Control.PRESET_FULL_RECT)


func _set_shuffle_label_visible(is_visible: bool) -> void:
	if _shuffle_label == null or not is_instance_valid(_shuffle_label):
		return
	_shuffle_label.visible = is_visible


func _random_gem_type() -> int:
	var active := _active_gem_type_indices()
	if active.is_empty():
		return 0
	return active[randi() % active.size()]


func _active_gem_type_indices() -> Array[int]:
	var active: Array[int] = []
	var want := clampi(gem_type_count, 0, GEM_PATHS.size())
	for gem_type in range(GEM_PATHS.size()):
		if gem_type == SPIRIT_GEM_TYPE and want < MATCH_GEM_TYPES:
			continue
		active.append(gem_type)
		if active.size() >= want:
			break
	return active


func get_cell_top_center(grid_pos: Vector2i) -> Vector2:
	return position + _cell_origin(grid_pos) + Vector2(float(cell_size) * 0.5, 0.0)


func get_cell_foot_center(grid_pos: Vector2i) -> Vector2:
	return position + _cell_origin(grid_pos) + Vector2(float(cell_size) * 0.5, float(cell_size))


## Walkable floor row for chase actors when a column has no gems.
## Empty columns are elevation 0 — always the bottom grid row (not cached hill height).
func get_chase_walk_row(_x: int) -> int:
	return maxi(0, grid_height - 1)


func _chase_height_to_walk_row(h: int) -> int:
	h = clampi(h, 0, grid_height)
	return maxi(0, grid_height - maxi(1, h))


func get_gem_at(pos: Vector2i) -> int:
	return _get_gem(pos)


func punch_destroy_at(pos: Vector2i) -> void:
	if not is_board_ready() or is_busy():
		return
	if not _is_in_bounds(pos) or not _is_match_gem(_get_gem(pos)):
		return
	var generation := _board_generation
	_set_busy(true)
	if _has_bramble(pos):
		await _animate_bramble_clear([pos], generation)
		if not _is_generation_current(generation):
			_set_busy(false)
			return
		_set_busy(false)
		return
	if _has_mushroom(pos):
		_set_mushroom_variant(pos, MUSHROOM_VARIANT_NONE)
	_set_gem(pos, EMPTY)
	_set_special(pos, SPECIAL_NONE)
	await _animate_match_clear([pos], generation)
	if not _is_generation_current(generation):
		_set_busy(false)
		return
	await _animate_gravity_and_refill(generation)
	if not _is_generation_current(generation):
		_set_busy(false)
		return
	await _resolve_board(generation)
	if not _is_generation_current(generation):
		return
	_set_busy(false)


func _get_gem(pos: Vector2i) -> int:
	if not _is_in_bounds(pos) or not _is_grid_valid():
		return EMPTY - 1
	return int(_grid[pos.y][pos.x])


func _set_gem(pos: Vector2i, gem_type: int) -> void:
	if not _is_in_bounds(pos) or not _is_grid_valid():
		return
	_grid[pos.y][pos.x] = gem_type


func _is_match_gem(gem_type: int) -> bool:
	return gem_type >= 0 and gem_type < MATCH_GEM_TYPES and gem_type in _active_gem_type_indices()


func count_lava_cells() -> int:
	if not is_board_ready():
		return 0
	var total := 0
	for y in range(grid_height):
		for x in range(grid_width):
			if _get_gem(Vector2i(x, y)) == LAVA_GEM:
				total += 1
	return total


func has_drain_path() -> bool:
	if not lava_refill_enabled:
		return false
	if not is_board_ready():
		return false
	return get_drain_column() >= 0


func get_drain_column() -> int:
	if not is_board_ready():
		return -1
	for x in range(grid_width):
		var column_open := true
		for y in range(grid_height):
			if _is_match_gem(_get_gem(Vector2i(x, y))):
				column_open = false
				break
		if column_open:
			return x
	return -1


func clear_match_signs_for_transition() -> void:
	if not is_board_ready():
		return
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if _is_match_gem(_get_gem(pos)):
				_set_gem(pos, EMPTY)
				_set_special(pos, SPECIAL_NONE)
	_refresh_all_gems()


func animate_clear_all_tiles(fall_duration: float = 0.26, row_stagger: float = 0.01) -> void:
	if not is_board_ready():
		return
	var generation := _board_generation
	var specs: Array = []
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			var gem_type := _get_gem(pos)
			if gem_type == EMPTY or gem_type == LAVA_GEM:
				continue
			var gem := _gem_at(pos)
			if gem == null or not gem.visible:
				continue
			specs.append({
				"gem": gem,
				"home": gem.position,
				"y": y,
			})
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if _get_gem(pos) != EMPTY:
				_set_gem(pos, EMPTY)
			_lava_micro[y][x] = LavaMicro.new_slots()
	if specs.is_empty():
		_refresh_all_gems()
		return
	var max_finish := 0.0
	var fall_stride := _grid_stride()
	for spec in specs:
		var gem: Sprite2D = spec.gem
		if not is_instance_valid(gem):
			continue
		var delay := float(spec.y) * row_stagger
		var duration := fall_duration
		max_finish = maxf(max_finish, delay + duration)
		var home: Vector2 = spec.home
		var fall_cells := (grid_height - int(spec.y)) + 1
		var target := home + Vector2(0.0, float(fall_cells) * fall_stride)
		gem.visible = true
		gem.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var tween := create_tween().bind_node(self)
		tween.set_parallel(true)
		tween.tween_property(gem, "position", target, duration)\
			.set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(gem, "modulate:a", 0.0, duration).set_delay(delay)
	if max_finish > 0.0:
		await get_tree().create_timer(max_finish).timeout
	if generation != _board_generation:
		return
	for spec in specs:
		var gem: Sprite2D = spec.gem
		if not is_instance_valid(gem):
			continue
		gem.visible = false
		gem.modulate = Color(1.0, 1.0, 1.0, 1.0)
		gem.position = spec.home
	_refresh_all_gems()


func accept_lava_from_above(x: int) -> bool:
	return accept_lava_into_column(x)


func accept_lava_into_column(x: int) -> bool:
	if not is_board_ready() or is_busy() or is_lava_animating() or x < 0 or x >= grid_width:
		return false
	var poured := false
	for _i in range(LAVA_MICRO_POUR_BATCH):
		var entry := _find_pour_target_in_column(x)
		if entry.x < 0:
			break
		if _pour_lava_micro_into_cell(entry):
			poured = true
		else:
			break
	return poured


func _pour_lava_micro_into_cell(cell: Vector2i) -> bool:
	if not _is_in_bounds(cell) or _is_match_gem(_get_gem(cell)):
		return false
	if _get_gem(cell) == EMPTY:
		_set_gem(cell, LAVA_GEM)
		_lava_micro[cell.y][cell.x] = LavaMicro.new_slots()
	if LavaMicro.filled_count(_lava_micro[cell.y][cell.x]) >= LavaMicro.COUNT:
		return false
	for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
		for sub_x in range(LavaMicro.STRIDE):
			var idx := LavaMicro.sub_index(sub_x, sub_y)
			if _lava_micro[cell.y][cell.x][idx]:
				continue
			_lava_micro[cell.y][cell.x][idx] = true
			_refresh_lava_micro_cell(cell.x, cell.y)
			return true
	return false


func _find_pour_target_in_column(x: int) -> Vector2i:
	# First gap or partial lava below the orb stack (top-down), skipping orb cells.
	for y in range(grid_height):
		var pos := Vector2i(x, y)
		var gem_type := _get_gem(pos)
		if _is_match_gem(gem_type):
			continue
		if gem_type == EMPTY:
			return pos
		if gem_type == LAVA_GEM and LavaMicro.filled_count(_lava_micro[y][x]) < LavaMicro.COUNT:
			return pos
	return Vector2i(-1, -1)


func _find_lava_entry_cell(x: int) -> Vector2i:
	return _find_pour_target_in_column(x)


func settle_lava_column(x: int) -> void:
	_settle_lava_micro_column(x)


func _settle_lava_micro_column(x: int) -> Array:
	if x < 0 or x >= grid_width:
		return []
	var moves: Array = []
	var guard := 0
	while guard < 512:
		guard += 1
		var changed := false
		var gap_move := _try_gap_fill_move(x)
		if not gap_move.is_empty():
			moves.append(gap_move)
			changed = true
		var spill_move := _micro_spill_step_column(x)
		if not spill_move.is_empty():
			moves.append(spill_move)
			changed = true
		if not changed:
			break
	return moves


func _try_gap_fill_move(x: int) -> Dictionary:
	return _try_gap_fill_up_move(x)


func _try_gap_fill_up_move(x: int) -> Dictionary:
	for y in range(grid_height - 1):
		var gap := Vector2i(x, y)
		if _get_gem(gap) != EMPTY:
			continue
		var source_y := -1
		for sy in range(y + 1, grid_height):
			if _get_gem(Vector2i(x, sy)) == LAVA_GEM and LavaMicro.filled_count(_lava_micro[sy][x]) > 0:
				source_y = sy
				break
		if source_y < 0:
			continue
		var from := Vector2i(x, source_y)
		var from_sub := _topmost_filled_micro_index(_lava_micro[source_y][x])
		if from_sub < 0:
			continue
		var sub_x: int = LavaMicro.sub_coords(from_sub).x
		_set_gem(gap, LAVA_GEM)
		_lava_micro[gap.y][gap.x] = LavaMicro.new_slots()
		var land_sub_y := LavaMicro.lowest_empty_sub_y(_lava_micro[gap.y][gap.x], sub_x)
		if land_sub_y < 0:
			_sync_lava_macro_from_micro(gap)
			continue
		var to_sub := LavaMicro.sub_index(sub_x, land_sub_y)
		_lava_micro[from.y][from.x][from_sub] = false
		_lava_micro[gap.y][gap.x][to_sub] = true
		_sync_lava_macro_from_micro(from)
		_sync_lava_macro_from_micro(gap)
		return {"from": from, "from_sub": from_sub, "to": gap, "to_sub": to_sub}
	return {}


func _topmost_filled_micro_index(slots: Array) -> int:
	for sub_y in range(LavaMicro.STRIDE):
		for sub_x in range(LavaMicro.STRIDE):
			var idx := LavaMicro.sub_index(sub_x, sub_y)
			if bool(slots[idx]):
				return idx
	return -1


func _micro_spill_step_column(x: int) -> Dictionary:
	for macro_y in range(grid_height):
		if _get_gem(Vector2i(x, macro_y)) != LAVA_GEM:
			continue
		var slots: Array = _lava_micro[macro_y][x]
		for sub_y in range(1, LavaMicro.STRIDE):
			for sub_x in range(LavaMicro.STRIDE):
				var idx := LavaMicro.sub_index(sub_x, sub_y)
				if not slots[idx]:
					continue
				var above_idx := LavaMicro.sub_index(sub_x, sub_y - 1)
				if not slots[above_idx]:
					continue
				for dir in [1, -1]:
					var nx: int = sub_x + dir
					if nx < 0 or nx >= LavaMicro.STRIDE:
						continue
					var spill_idx := LavaMicro.sub_index(nx, sub_y)
					if slots[spill_idx]:
						continue
					slots[idx] = false
					slots[spill_idx] = true
					var cell := Vector2i(x, macro_y)
					return {"from": cell, "from_sub": idx, "to": cell, "to_sub": spill_idx}
	return {}


func _sync_lava_macro_from_micro(cell: Vector2i) -> void:
	if not _is_in_bounds(cell):
		return
	if LavaMicro.filled_count(_lava_micro[cell.y][cell.x]) <= 0:
		_set_gem(cell, EMPTY)
		_lava_micro[cell.y][cell.x] = LavaMicro.new_slots()
	else:
		_set_gem(cell, LAVA_GEM)


func settle_all_lava() -> void:
	if not is_board_ready():
		return
	if is_busy() or _shuffle_in_progress or is_lava_animating():
		_lava_settle_pending = true
		return
	_run_lava_settle_animation(-1)


func _settle_all_lava_internal(generation: int) -> void:
	await _wait_for_lava_idle(generation)
	if generation >= 0 and not _is_generation_current(generation):
		return
	await _run_lava_settle_animation(generation)


func _refresh_lava_micro_cell(x: int, y: int) -> void:
	if not _is_in_bounds(Vector2i(x, y)):
		return
	var micro_views: Array = _lava_micro_views[y][x]
	var slots: Array = _lava_micro[y][x]
	var gem_type := _get_gem(Vector2i(x, y))
	for sub_idx in range(LavaMicro.COUNT):
		var view: ColorRect = micro_views[sub_idx]
		if view == null:
			continue
		var filled: bool = gem_type == LAVA_GEM and bool(slots[sub_idx])
		view.visible = filled
		if filled:
			var sub := LavaMicro.sub_coords(sub_idx)
			var square := _lava_micro_rect(x, y, sub.x, sub.y)
			view.modulate = Color(1.0, 1.0, 1.0, 1.0)
			LavaVisuals.layout_lava_cell(view, square)

	var gem := _gem_at(Vector2i(x, y))
	if gem:
		_set_gem_visual_type(gem, gem_type)


func _refresh_lava_column_visuals(x: int, force: bool = false) -> void:
	if _lava_settle_animating and not force:
		return
	for y in range(grid_height):
		_refresh_lava_micro_cell(x, y)


func _run_lava_settle_animation(generation: int) -> void:
	if not is_board_ready():
		return
	if generation >= 0 and not _is_generation_current(generation):
		return
	while _lava_settle_animating or is_lava_animating():
		await get_tree().process_frame
		if generation >= 0 and not _is_generation_current(generation):
			return
	_lava_settle_animating = true
	var all_moves: Array = []
	for x in range(grid_width):
		all_moves.append_array(_settle_lava_micro_column(x))
	if not all_moves.is_empty() and _is_lava_settle_generation_valid(generation):
		await _animate_lava_settle_moves(all_moves, generation)
	else:
		_refresh_all_lava_visuals(true)
	_lava_settle_animating = false
	_try_run_pending_lava_settle()


func _animate_lava_settle_moves(moves: Array, generation: int) -> void:
	if moves.is_empty() or not _is_lava_settle_generation_valid(generation):
		return
	# Sync to settled physics first so emptied sources hide before we tween destinations.
	_refresh_all_lava_visuals(true)
	var tween := create_tween().bind_node(self).set_parallel(true)
	for move in moves:
		var from: Vector2i = move.from
		var to: Vector2i = move.to
		var from_sub: int = move.from_sub
		var to_sub: int = move.to_sub
		var view := _micro_view_at(to, to_sub)
		if view == null:
			continue
		var from_coords := LavaMicro.sub_coords(from_sub)
		var to_coords := LavaMicro.sub_coords(to_sub)
		var start_square := _lava_micro_rect(
			from.x, from.y, from_coords.x, from_coords.y
		)
		var end_square := _lava_micro_rect(
			to.x, to.y, to_coords.x, to_coords.y
		)
		var start_drawn := LavaVisuals.expanded_rect(start_square)
		var end_drawn := LavaVisuals.expanded_rect(end_square)
		view.position = start_drawn.position
		view.size = end_drawn.size
		LavaVisuals.layout_lava_overlay(view)
		view.visible = true
		view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var row_dist := maxi(1, absi(to.y - from.y))
		var duration := _fall_duration(row_dist)
		tween.tween_property(view, "position", end_drawn.position, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tracked := _track_lava_tween(tween)
	await tracked.finished
	if not _is_lava_settle_generation_valid(generation):
		return
	_refresh_all_lava_visuals(true)


func refresh_lava_visuals() -> void:
	_refresh_all_lava_visuals()


func _refresh_all_lava_visuals(force: bool = false) -> void:
	if not is_board_ready():
		return
	for x in range(grid_width):
		_refresh_lava_column_visuals(x, force)


func step_lava_gravity() -> Dictionary:
	if not is_board_ready() or _busy:
		return {"result": "none"}
	settle_all_lava()
	return {"result": "settled"}


func _find_bottom_micro_in_column(x: int) -> Dictionary:
	for y in range(grid_height - 1, -1, -1):
		if _get_gem(Vector2i(x, y)) != LAVA_GEM:
			continue
		var slots: Array = _lava_micro[y][x]
		for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
			for sub_x in range(LavaMicro.STRIDE):
				var idx := LavaMicro.sub_index(sub_x, sub_y)
				if slots[idx]:
					return {"macro": Vector2i(x, y), "sub_idx": idx}
	return {}


func _micro_view_at(macro: Vector2i, sub_idx: int) -> ColorRect:
	if not _is_in_bounds(macro):
		return null
	if _lava_micro_views.size() <= macro.y or _lava_micro_views[macro.y].size() <= macro.x:
		return null
	var micro_views: Array = _lava_micro_views[macro.y][macro.x]
	if sub_idx < 0 or sub_idx >= micro_views.size():
		return null
	return micro_views[sub_idx] as ColorRect


func _remove_micro_unit(macro: Vector2i, sub_idx: int) -> void:
	if not _is_in_bounds(macro):
		return
	_lava_micro[macro.y][macro.x][sub_idx] = false
	_sync_lava_macro_from_micro(macro)


func _transfer_one_micro_unit(from: Vector2i, to: Vector2i, from_sub_idx: int, to_sub_idx: int) -> bool:
	if _get_gem(from) != LAVA_GEM or not _lava_micro[from.y][from.x][from_sub_idx]:
		return false
	if _get_gem(to) == EMPTY:
		_set_gem(to, LAVA_GEM)
		_lava_micro[to.y][to.x] = LavaMicro.new_slots()
	elif _get_gem(to) != LAVA_GEM:
		return false
	if _lava_micro[to.y][to.x][to_sub_idx]:
		return false
	_lava_micro[from.y][from.x][from_sub_idx] = false
	_lava_micro[to.y][to.x][to_sub_idx] = true
	_sync_lava_macro_from_micro(from)
	_sync_lava_macro_from_micro(to)
	return true


func _pick_spill_micro_from_src(src_x: int, y: int, drain_x: int) -> int:
	var edge_sub_x: int = LavaMicro.STRIDE - 1 if src_x < drain_x else 0
	for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
		var idx := LavaMicro.sub_index(edge_sub_x, sub_y)
		if _lava_micro[y][src_x][idx]:
			return idx
	return -1


func _pick_spill_micro_into_dest(dest_x: int, y: int, src_x: int) -> int:
	var edge_sub_x: int = 0 if src_x < dest_x else LavaMicro.STRIDE - 1
	for sub_y in range(LavaMicro.STRIDE - 1, -1, -1):
		var idx := LavaMicro.sub_index(edge_sub_x, sub_y)
		if not _lava_micro[y][dest_x][idx]:
			return idx
	return -1


func drain_lava_from_column(x: int) -> bool:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return false
	var found := _find_bottom_micro_in_column(x)
	if found.is_empty():
		return false
	var macro: Vector2i = found.macro
	var sub_idx: int = found.sub_idx
	_remove_micro_unit(macro, sub_idx)
	_refresh_lava_micro_cell(macro.x, macro.y)
	return true


func peek_bottom_lava_in_column(x: int) -> Vector2i:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return Vector2i(-1, -1)
	var found := _find_bottom_micro_in_column(x)
	if found.is_empty():
		return Vector2i(-1, -1)
	return found.macro


func spill_lava_toward_column(drain_x: int) -> bool:
	if not is_board_ready() or drain_x < 0 or drain_x >= grid_width:
		return false
	for y in range(grid_height - 1, -1, -1):
		var drain_pos := Vector2i(drain_x, y)
		var drain_type := _get_gem(drain_pos)
		if drain_type != EMPTY and drain_type != LAVA_GEM:
			continue
		if drain_type == LAVA_GEM and LavaMicro.filled_count(_lava_micro[y][drain_x]) >= LavaMicro.COUNT:
			continue
		for offset in [-1, 1]:
			var src := Vector2i(drain_x + offset, y)
			if _get_gem(src) != LAVA_GEM:
				continue
			var from_sub := _pick_spill_micro_from_src(src.x, y, drain_x)
			if from_sub < 0:
				continue
			var to_sub := _pick_spill_micro_into_dest(drain_x, y, src.x)
			if to_sub < 0:
				continue
			var from_view := _micro_view_at(src, from_sub)
			var start_pos := from_view.position if from_view else Vector2.ZERO
			if not _transfer_one_micro_unit(src, drain_pos, from_sub, to_sub):
				continue
			var to_view := _micro_view_at(drain_pos, to_sub)
			if to_view:
				var sub := LavaMicro.sub_coords(to_sub)
				var end_square := _lava_micro_rect(drain_x, y, sub.x, sub.y)
				var end_drawn := LavaVisuals.expanded_rect(end_square)
				to_view.position = start_pos
				to_view.size = end_drawn.size
				LavaVisuals.layout_lava_overlay(to_view)
				to_view.visible = true
				var spill_tween := create_tween().bind_node(self)
				spill_tween.tween_property(to_view, "position", end_drawn.position, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_track_lava_tween(spill_tween)
			_refresh_lava_micro_cell(src.x, y)
			_refresh_lava_micro_cell(drain_x, y)
			return true
	return false


func settle_lava_toward_drain(drain_x: int, max_passes: int = 32) -> void:
	if not is_board_ready() or drain_x < 0:
		return
	for _pass in range(max_passes):
		var spilled := false
		while spill_lava_toward_column(drain_x):
			spilled = true
		settle_all_lava()
		if not spilled:
			break


func animate_lava_fall_out(pos: Vector2i, fall_duration: float = 0.58) -> void:
	if not is_board_ready():
		return
	var generation := _board_generation
	var found := _find_bottom_micro_in_column(pos.x)
	if found.is_empty():
		if _is_in_bounds(pos):
			_set_gem(pos, EMPTY)
			_refresh_cell_visual(pos)
		return
	var macro: Vector2i = found.macro
	var sub_idx: int = found.sub_idx
	var view := _micro_view_at(macro, sub_idx)
	var sub := LavaMicro.sub_coords(sub_idx)
	var home_square := _lava_micro_rect(macro.x, macro.y, sub.x, sub.y)
	_remove_micro_unit(macro, sub_idx)
	if view == null:
		_refresh_lava_micro_cell(macro.x, macro.y)
		return
	var fall_cells := (grid_height - macro.y) + 2
	var fall_pixels := float(fall_cells) * _grid_stride()
	var home_drawn := LavaVisuals.expanded_rect(home_square)
	var target := home_drawn.position + Vector2(0.0, fall_pixels)
	LavaVisuals.layout_lava_cell(view, home_square)
	view.visible = true
	view.modulate = Color(1.0, 1.0, 1.0, 1.0)
	var tween := _track_lava_tween(create_tween().bind_node(self))
	tween.set_parallel(true)
	tween.tween_property(view, "position", target, fall_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(view, "modulate:a", 0.0, fall_duration)
	await tween.finished
	if generation != _board_generation or not is_instance_valid(view):
		return
	view.visible = false
	view.modulate = Color(1.0, 1.0, 1.0, 1.0)
	LavaVisuals.layout_lava_cell(view, home_square)
	_refresh_lava_micro_cell(macro.x, macro.y)


func has_board_lava() -> bool:
	if not is_board_ready():
		return false
	for y in range(grid_height):
		for x in range(grid_width):
			if _get_gem(Vector2i(x, y)) != LAVA_GEM:
				continue
			if LavaMicro.filled_count(_lava_micro[y][x]) > 0:
				return true
	return false


func gather_flush_lava_specs() -> Array:
	var specs: Array = []
	if not is_board_ready():
		return specs
	for y in range(grid_height):
		for x in range(grid_width):
			if _get_gem(Vector2i(x, y)) != LAVA_GEM:
				continue
			var slots: Array = _lava_micro[y][x]
			for sub_idx in range(LavaMicro.COUNT):
				if not slots[sub_idx]:
					continue
				var macro := Vector2i(x, y)
				var view := _micro_view_at(macro, sub_idx)
				if view == null:
					continue
				var sub := LavaMicro.sub_coords(sub_idx)
				var home_square := _lava_micro_rect(x, y, sub.x, sub.y)
				var fall_cells := (grid_height - y) + 2
				var fall_pixels := float(fall_cells) * _grid_stride()
				specs.append({
					"view": view,
					"home": home_square,
					"fall": fall_pixels,
					"y": y,
				})
	return specs


func start_flush_lava_tweens(specs: Array, fall_duration: float, row_stagger: float) -> float:
	var max_finish := 0.0
	for spec in specs:
		var view: ColorRect = spec.view
		if not is_instance_valid(view):
			continue
		view.visible = true
		view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		var delay := float(spec.y) * row_stagger
		var duration := fall_duration
		max_finish = maxf(max_finish, delay + duration)
		var home: Rect2 = spec.home
		var home_drawn := LavaVisuals.expanded_rect(home)
		LavaVisuals.layout_lava_cell(view, home)
		var target := home_drawn.position + Vector2(0.0, spec.fall)
		var tween := create_tween().bind_node(self)
		tween.set_parallel(true)
		tween.tween_property(view, "position", target, duration)\
			.set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(view, "modulate:a", 0.0, duration).set_delay(delay)
		_track_lava_tween(tween)
	return max_finish


func finish_flush_lava_specs(specs: Array) -> void:
	for spec in specs:
		var view: ColorRect = spec.view
		if not is_instance_valid(view):
			continue
		var home: Rect2 = spec.home
		view.visible = false
		view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		LavaVisuals.layout_lava_cell(view, home)
	refresh_lava_visuals()


func clear_all_board_lava_data() -> void:
	if not is_board_ready():
		return
	for y in range(grid_height):
		for x in range(grid_width):
			if _get_gem(Vector2i(x, y)) == LAVA_GEM:
				_set_gem(Vector2i(x, y), EMPTY)
			_lava_micro[y][x] = LavaMicro.new_slots()


func settle_lava_in_column(x: int) -> void:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return
	for _i in range(grid_height):
		settle_lava_column(x)


func animate_lava_drain(pos: Vector2i, _extra_cells: int = 2) -> void:
	await animate_lava_fall_out(pos)


func column_has_match_gems(x: int) -> bool:
	if not is_board_ready() or x < 0 or x >= grid_width:
		return true
	for y in range(grid_height):
		if _is_match_gem(_get_gem(Vector2i(x, y))):
			return true
	return false


func _refresh_cell_visual(pos: Vector2i) -> void:
	var gem := _gem_at(pos)
	if gem:
		_update_gem_visual(gem)


func _is_in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < grid_width and pos.y >= 0 and pos.y < grid_height


func _is_grid_valid() -> bool:
	if _grid.size() != grid_height:
		return false
	for y in range(grid_height):
		if _grid[y].size() != grid_width:
			return false
	return true


func _is_generation_current(generation: int) -> bool:
	return generation == _board_generation and _is_grid_valid()


func _is_lava_settle_generation_valid(generation: int) -> bool:
	# Pit-driven settle passes -1; cascade passes the active board generation.
	return generation < 0 or _is_generation_current(generation)


func _wait_if_current(generation: int, seconds: float) -> void:
	if not _is_generation_current(generation):
		return
	await get_tree().create_timer(seconds).timeout


func _refresh_all_gems() -> void:
	for gem in _gem_views:
		_update_gem_visual(gem)


func _refresh_matched_gems(matches: Array[Vector2i]) -> void:
	for pos in matches:
		var gem := _gem_at(pos)
		if gem:
			_update_gem_visual(gem)


func _update_gem_visual(gem: Sprite2D) -> void:
	if not _is_grid_valid():
		return
	var pos: Vector2i = gem.get_meta("grid_pos")
	if not _is_in_bounds(pos):
		return
	_apply_cell_visual(gem, _get_gem(pos), _get_special(pos))


func _apply_cell_visual(gem: Sprite2D, gem_type: int, special: int = SPECIAL_NONE) -> void:
	## Prefer potion art whenever a special is set — never show the spirit rune stand-in.
	if _is_special_bomb(special):
		_apply_potion_texture(gem, special)
		gem.visible = true
		gem.modulate = Color.WHITE
		return
	_set_gem_visual_type(gem, gem_type)


func _apply_potion_texture(gem: Sprite2D, special: int) -> void:
	var gem_size: float = float(gem.get_meta("gem_size", _gem_draw_size()))
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gem.set_meta("gem_type", SPIRIT_GEM_TYPE)
	gem.set_meta("potion_special", special)
	var texture: Texture2D = _potion_textures.get(special) as Texture2D
	if texture == null:
		gem.texture = null
		return
	gem.texture = texture
	var tex_size := texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		gem.offset = Vector2.ZERO
		return
	var used := _texture_used_rect(texture)
	## Fit to the opaque bottle, then shift so that art center sits on the cell center
	## (cancels uneven transparent padding in the PNG).
	var art_span := maxf(used.size.x, used.size.y)
	var art_fill := clampf(art_span / maxf(tex_size.x, tex_size.y), 0.5, 1.0)
	var fit := gem_size / (maxf(tex_size.x, tex_size.y) * art_fill) * GEM_DRAW_SCALE
	gem.scale = Vector2(fit, fit)
	gem.set_meta("base_scale", gem.scale)
	var tex_center := tex_size * 0.5
	var art_center := Vector2(used.position) + Vector2(used.size) * 0.5
	gem.offset = tex_center - art_center


func _set_gem_visual_type(gem: Sprite2D, gem_type: int) -> void:
	var pos: Vector2i = gem.get_meta("grid_pos")
	## Safety: if this cell is a potion, never fall through to spirit-rune art.
	if _is_in_bounds(pos) and _is_special_bomb(_get_special(pos)):
		_apply_potion_texture(gem, _get_special(pos))
		gem.visible = true
		gem.modulate = Color.WHITE
		return
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gem.set_meta("gem_type", gem_type)
	if gem.has_meta("potion_special"):
		gem.remove_meta("potion_special")
	gem.rotation = 0.0
	if not _lava_settle_animating and _is_in_bounds(pos):
		var micro_views: Array = _lava_micro_views[pos.y][pos.x]
		var slots: Array = _lava_micro[pos.y][pos.x]
		for sub_idx in range(LavaMicro.COUNT):
			var view: ColorRect = micro_views[sub_idx]
			if view == null:
				continue
			var filled: bool = gem_type == LAVA_GEM and bool(slots[sub_idx])
			view.visible = filled
			if filled:
				var sub := LavaMicro.sub_coords(sub_idx)
				var square := _lava_micro_rect(pos.x, pos.y, sub.x, sub.y)
				LavaVisuals.layout_lava_cell(view, square)
	if gem_type == EMPTY:
		gem.visible = false
		gem.texture = null
		gem.offset = Vector2.ZERO
	elif gem_type == LAVA_GEM:
		gem.visible = false
		gem.texture = null
		gem.offset = Vector2.ZERO
	elif _gem_textures.is_empty():
		gem.visible = false
		gem.texture = null
		gem.offset = Vector2.ZERO
	else:
		_apply_gem_texture(gem, gem_type, false)
		gem.visible = true
		gem.modulate = _gem_modulate_for_pos(pos)


func _apply_gem_texture(gem: Sprite2D, gem_type: int, use_flash: bool) -> void:
	var gem_size: float = float(gem.get_meta("gem_size", _gem_draw_size()))
	var textures := _gem_flash_textures if use_flash else _gem_textures
	if gem_type < 0 or gem_type >= MATCH_GEM_TYPES or textures.is_empty():
		gem.texture = null
		return
	var texture := _texture_for_gem_type(gem, gem_type, textures)
	if texture == null:
		gem.texture = null
		return
	gem.texture = texture
	if gem.has_meta("potion_special"):
		gem.remove_meta("potion_special")
	if lava_stone_gems and _is_lava_stone_type(gem_type):
		_fit_sprite_to_opaque(gem, texture, gem_size)
		return
	gem.region_enabled = false
	gem.offset = Vector2.ZERO
	var tex_size := texture.get_size()
	if tex_size.x > 0.0 and tex_size.y > 0.0:
		var art_fill := maxf(_gem_art_fill_ratio, 0.5)
		var fit := gem_size / (maxf(tex_size.x, tex_size.y) * art_fill) * GEM_DRAW_SCALE
		gem.scale = Vector2(fit, fit)
		gem.set_meta("base_scale", gem.scale)


func _is_lava_stone_type(gem_type: int) -> bool:
	return gem_type == LAVA_STONE_AIR or gem_type == LAVA_STONE_SPIRIT


func _texture_for_gem_type(gem: Sprite2D, gem_type: int, fallback: Array[Texture2D]) -> Texture2D:
	if lava_stone_gems:
		if gem_type == LAVA_STONE_AIR and not _cotton_textures.is_empty():
			return _cotton_textures[_pick_stone_variant(gem, gem_type, _cotton_textures.size())]
		if gem_type == LAVA_STONE_SPIRIT and not _copper_textures.is_empty():
			return _copper_textures[_pick_stone_variant(gem, gem_type, _copper_textures.size())]
	if fallback.is_empty():
		return null
	return fallback[gem_type % fallback.size()]


func _pick_stone_variant(gem: Sprite2D, gem_type: int, count: int) -> int:
	if count <= 1:
		return 0
	if int(gem.get_meta("stone_type", -1)) == gem_type and gem.has_meta("stone_variant"):
		return clampi(int(gem.get_meta("stone_variant")), 0, count - 1)
	var variant := randi() % count
	gem.set_meta("stone_type", gem_type)
	gem.set_meta("stone_variant", variant)
	return variant


func _fit_sprite_to_opaque(gem: Sprite2D, texture: Texture2D, gem_size: float) -> void:
	var tex_size := texture.get_size()
	var used := _texture_used_rect(texture)
	if used.size.x <= 0.0 or used.size.y <= 0.0:
		used = Rect2(Vector2.ZERO, tex_size)
	var art_span := maxf(used.size.x, used.size.y)
	var fit := gem_size / maxf(art_span, 1.0) * GEM_DRAW_SCALE
	gem.region_enabled = false
	gem.scale = Vector2(fit, fit)
	gem.set_meta("base_scale", gem.scale)
	var tex_center := tex_size * 0.5
	var art_center := Vector2(used.position) + Vector2(used.size) * 0.5
	gem.offset = tex_center - art_center


func _play_match_anticipation(matches: Array[Vector2i], generation: int) -> void:
	if not _is_generation_current(generation) or _juice == null:
		return
	var gems: Array[Sprite2D] = []
	for pos in matches:
		var gem := _gem_at(pos)
		if gem != null:
			gems.append(gem)
	await _juice.play_match_anticipation(gems)
	if not _is_generation_current(generation):
		return
	for pos in matches:
		var gem := _gem_at(pos)
		if gem != null and is_instance_valid(gem):
			gem.modulate = _gem_modulate_for_pos(pos)


func _set_gem_highlight(pos: Vector2i, enabled: bool) -> void:
	var gem := _gem_at(pos)
	if gem:
		gem.modulate = Color(1.2, 1.2, 1.2, 1.0) if enabled else _gem_modulate_for_pos(pos)


func _gem_at(pos: Vector2i) -> Sprite2D:
	if not _is_in_bounds(pos):
		return null
	if _gem_grid.size() != grid_height:
		return null
	if _gem_grid[pos.y].size() != grid_width:
		return null
	return _gem_grid[pos.y][pos.x]


func _is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return abs(a.x - b.x) + abs(a.y - b.y) == 1


func _set_busy(value: bool) -> void:
	_busy = value
	board_busy_changed.emit(value)


func _bramble_at(pos: Vector2i) -> AnimatedSprite2D:
	if not _is_in_bounds(pos):
		return null
	if _bramble_grid.size() != grid_height:
		return null
	if _bramble_grid[pos.y].size() != grid_width:
		return null
	return _bramble_grid[pos.y][pos.x] as AnimatedSprite2D


func _get_bramble_variant(pos: Vector2i) -> int:
	if not _is_in_bounds(pos) or _bramble_variants.size() != grid_height:
		return BRAMBLE_VARIANT_NONE
	return int(_bramble_variants[pos.y][pos.x])


func _set_bramble_variant(pos: Vector2i, variant: int) -> void:
	if not _is_in_bounds(pos) or _bramble_variants.size() != grid_height:
		return
	_bramble_variants[pos.y][pos.x] = variant
	if _bramble_idle_turns.size() == grid_height:
		_bramble_idle_turns[pos.y][pos.x] = 0
	_refresh_bramble_at(pos)


func _has_bramble(pos: Vector2i) -> bool:
	return _get_bramble_variant(pos) != BRAMBLE_VARIANT_NONE


func _gem_type_for_matching(pos: Vector2i) -> int:
	## Bombs never form matches; each type gets a unique sentinel.
	var special := _get_special(pos)
	if _is_special_bomb(special):
		return EMPTY - 100 - special
	return _get_gem(pos)


func _fit_texture_to_cell(texture: Texture2D, padding_ratio: float = 0.92) -> float:
	if texture == null:
		return 1.0
	var tex_size := texture.get_size()
	var max_dim := maxf(tex_size.x, tex_size.y)
	if max_dim <= 0.0:
		return 1.0
	return float(cell_size) / max_dim * padding_ratio


func _bramble_draw_scale(bramble: AnimatedSprite2D) -> float:
	if bramble == null or bramble.sprite_frames == null:
		return 1.0
	var anim := bramble.animation
	if anim.is_empty() or not bramble.sprite_frames.has_animation(anim):
		return 1.0
	var frame_tex := bramble.sprite_frames.get_frame_texture(anim, 0)
	return _fit_texture_to_cell(frame_tex)


func _refresh_bramble_at(pos: Vector2i) -> void:
	var bramble := _bramble_at(pos)
	if bramble == null:
		return
	var variant := _get_bramble_variant(pos)
	if variant == BRAMBLE_VARIANT_NONE:
		bramble.visible = false
		bramble.stop()
		return
	bramble.visible = true
	bramble.sprite_frames = BrambleArt.sprite_frames()
	bramble.animation = BrambleArt.animation_name(variant)
	if not bramble.is_playing():
		bramble.play()
	var center := _cell_origin(pos) + Vector2(cell_size, cell_size) * 0.5
	bramble.position = center
	var draw_scale := _bramble_draw_scale(bramble)
	bramble.scale = Vector2(draw_scale, draw_scale)
	bramble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bramble.modulate = Color.WHITE


func _refresh_all_brambles() -> void:
	if not brambles_enabled:
		return
	for y in range(grid_height):
		for x in range(grid_width):
			_refresh_bramble_at(Vector2i(x, y))


func _spawn_initial_brambles() -> void:
	if not brambles_enabled:
		return
	var candidates := _bramble_spawn_candidates()
	if candidates.is_empty():
		return
	candidates.shuffle()
	var variant: int = BrambleArt.VARIANT_A if _bramble_rng.randi() % 2 == 0 else BrambleArt.VARIANT_B
	_set_bramble_variant(candidates[0], variant)


func _bramble_spawn_candidates() -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if _can_host_bramble(pos):
				candidates.append(pos)
	return candidates


func _can_host_bramble(pos: Vector2i) -> bool:
	if not _is_in_bounds(pos):
		return false
	if not _column_in_playable_range(pos.x):
		return false
	if not _is_match_gem(_get_gem(pos)):
		return false
	if _has_bramble(pos) or _has_mushroom(pos):
		return false
	return true


func _animate_bramble_clear(cells: Array[Vector2i], generation: int) -> void:
	if cells.is_empty() or not _is_generation_current(generation):
		return
	_kill_tween()
	var targets: Array = []
	for pos in cells:
		var bramble := _bramble_at(pos)
		if bramble == null or not _has_bramble(pos):
			continue
		targets.append({"pos": pos, "sprite": bramble})
	if targets.is_empty():
		return
	_active_tween = create_tween().bind_node(_bramble_layer).set_parallel(true)
	for entry in targets:
		var bramble: AnimatedSprite2D = entry.sprite
		_active_tween.tween_property(bramble, "modulate:a", 0.0, MATCH_POP_DURATION)
		_active_tween.tween_property(bramble, "scale", bramble.scale * 0.5, MATCH_POP_DURATION)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		return
	for entry in targets:
		var pos: Vector2i = entry.pos
		var bramble: AnimatedSprite2D = entry.sprite
		_set_bramble_variant(pos, BRAMBLE_VARIANT_NONE)
		bramble.visible = false
		bramble.modulate = Color.WHITE
		bramble.stop()


func process_bramble_turn() -> void:
	if not brambles_enabled:
		return
	if _bramble_rng.randi_range(0, 1) == 0:
		return
	var candidates := _bramble_spawn_candidates()
	if candidates.is_empty():
		return
	candidates.shuffle()
	var variant: int = BrambleArt.VARIANT_A if _bramble_rng.randi() % 2 == 0 else BrambleArt.VARIANT_B
	_set_bramble_variant(candidates[0], variant)


func _animate_mushroom_clear(cells: Array[Vector2i], generation: int) -> void:
	if cells.is_empty() or not _is_generation_current(generation):
		return
	_kill_tween()
	var targets: Array = []
	for pos in cells:
		var mushroom := _mushroom_at(pos)
		if mushroom == null or not _has_mushroom(pos):
			continue
		targets.append({"pos": pos, "sprite": mushroom})
	if targets.is_empty():
		return
	_active_tween = create_tween().bind_node(_mushroom_layer).set_parallel(true)
	for entry in targets:
		var mushroom: Sprite2D = entry.sprite
		_active_tween.tween_property(mushroom, "modulate:a", 0.0, MATCH_POP_DURATION)
		_active_tween.tween_property(mushroom, "scale", mushroom.scale * 0.5, MATCH_POP_DURATION)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		return
	for entry in targets:
		var pos: Vector2i = entry.pos
		var mushroom: Sprite2D = entry.sprite
		_set_mushroom_variant(pos, MUSHROOM_VARIANT_NONE)
		mushroom.visible = false
		mushroom.modulate = Color.WHITE


func process_rising_tiles_turn() -> void:
	if not rising_tiles_enabled:
		return
	var generation := _board_generation
	_set_busy(true)
	await _animate_rising_tiles(generation)
	if _is_generation_current(generation) and not _find_matches().is_empty():
		await _resolve_board(generation)
	_set_busy(false)


func _snapshot_gem_grid() -> Array:
	var snapshot: Array = []
	for y in range(grid_height):
		var row: Array = []
		for x in range(grid_width):
			row.append(_get_gem(Vector2i(x, y)))
		snapshot.append(row)
	return snapshot


func _apply_rising_tiles_shift(snapshot: Array, new_bottom: Array[int]) -> void:
	for x in range(grid_width):
		for y in range(grid_height - 1):
			_grid[y][x] = snapshot[y + 1][x]
			if mushrooms_enabled and _mushroom_variants.size() == grid_height:
				_mushroom_variants[y][x] = _mushroom_variants[y + 1][x]
				if _mushroom_idle_turns.size() == grid_height:
					_mushroom_idle_turns[y][x] = _mushroom_idle_turns[y + 1][x]
			if brambles_enabled and _bramble_variants.size() == grid_height:
				_bramble_variants[y][x] = _bramble_variants[y + 1][x]
				_bramble_idle_turns[y][x] = _bramble_idle_turns[y + 1][x]
			if _special_flags.size() == grid_height:
				_special_flags[y][x] = _special_flags[y + 1][x]
		_grid[grid_height - 1][x] = new_bottom[x]
		if _special_flags.size() == grid_height:
			_special_flags[grid_height - 1][x] = SPECIAL_NONE
		if mushrooms_enabled and _mushroom_variants.size() == grid_height:
			_mushroom_variants[grid_height - 1][x] = MUSHROOM_VARIANT_NONE
			if _mushroom_idle_turns.size() == grid_height:
				_mushroom_idle_turns[grid_height - 1][x] = 0
		if brambles_enabled and _bramble_variants.size() == grid_height:
			_bramble_variants[grid_height - 1][x] = BRAMBLE_VARIANT_NONE
			_bramble_idle_turns[grid_height - 1][x] = 0


func _compute_rising_bottom_row() -> Array[int]:
	var new_bottom: Array[int] = []
	for x in range(grid_width):
		var gem_type := _random_gem_type()
		var safety := 0
		while _would_create_match(x, grid_height - 1, gem_type) and safety < 32:
			gem_type = _random_gem_type()
			safety += 1
		new_bottom.append(gem_type)
	return new_bottom


func _animate_rising_tiles(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	var snapshot := _snapshot_gem_grid()
	var new_bottom := _compute_rising_bottom_row()
	var stride := _grid_stride()
	var layer_base_y := _gem_layer.position.y
	clip_contents = true
	for x in range(grid_width):
		var bottom_gem := _gem_at(Vector2i(x, grid_height - 1))
		if bottom_gem == null:
			continue
		var new_type: int = new_bottom[x]
		if new_type == EMPTY:
			bottom_gem.visible = false
			continue
		_set_gem_visual_type(bottom_gem, new_type)
		bottom_gem.position = _cell_center(Vector2i(x, grid_height))
		bottom_gem.visible = true
		bottom_gem.modulate = Color.WHITE
	_kill_tween()
	_active_tween = create_tween().bind_node(self).set_parallel(true)
	_active_tween.tween_property(
		_gem_layer, "position:y", layer_base_y - stride, RISING_TILES_RISE_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for x in range(grid_width):
		var top_gem := _gem_at(Vector2i(x, 0))
		if top_gem == null or not top_gem.visible:
			continue
		_active_tween.tween_property(
			top_gem, "modulate:a", 0.0, RISING_TILES_RISE_DURATION * 0.8
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _active_tween.finished
	_active_tween = null
	_gem_layer.position.y = layer_base_y
	if not _is_generation_current(generation):
		clip_contents = false
		return
	_apply_rising_tiles_shift(snapshot, new_bottom)
	_reset_gem_positions()
	_refresh_all_gems()
	if mushrooms_enabled:
		_refresh_all_mushrooms()
	if brambles_enabled:
		_refresh_all_brambles()
	clip_contents = false


func process_mushroom_turn() -> void:
	if not mushrooms_enabled:
		return
	var generation := _board_generation
	_set_busy(true)
	_increment_mushroom_idle_turns()
	_try_spawn_mushroom_turn()
	var all_cells := _mushroom_occupied_cells()
	var transformed_cells: Array[Vector2i] = []
	var visible_cells := _filter_visible_mushroom_cells(all_cells)
	var offscreen_cells := _filter_offscreen_mushroom_cells(all_cells)
	if not offscreen_cells.is_empty():
		_apply_mushroom_transforms_silent(offscreen_cells)
		transformed_cells.append_array(offscreen_cells)
	if not visible_cells.is_empty():
		if _juice:
			var callout_center := _juice.match_cluster_center(visible_cells, Callable(self, "_cell_center"))
			_juice.show_mushroom_callout("Spores stir...", callout_center)
		await _animate_mushroom_transforms(visible_cells, generation)
		if _juice:
			_juice.hide_mushroom_callout()
		transformed_cells.append_array(visible_cells)
	if _is_generation_current(generation) and not _find_matches().is_empty():
		await _resolve_board(generation)
	if _is_generation_current(generation):
		_spread_mushrooms_from_unmatched(transformed_cells)
	_set_busy(false)


func _mushroom_at(pos: Vector2i) -> Sprite2D:
	if not _is_in_bounds(pos):
		return null
	if _mushroom_grid.size() != grid_height:
		return null
	if _mushroom_grid[pos.y].size() != grid_width:
		return null
	return _mushroom_grid[pos.y][pos.x] as Sprite2D


func _mushroom_highlight_at(pos: Vector2i) -> ColorRect:
	if not _is_in_bounds(pos):
		return null
	if _mushroom_highlight_grid.size() != grid_height:
		return null
	if _mushroom_highlight_grid[pos.y].size() != grid_width:
		return null
	return _mushroom_highlight_grid[pos.y][pos.x] as ColorRect


func _mushroom_ring_at(pos: Vector2i) -> Control:
	if not _is_in_bounds(pos):
		return null
	if _mushroom_ring_grid.size() != grid_height:
		return null
	if _mushroom_ring_grid[pos.y].size() != grid_width:
		return null
	return _mushroom_ring_grid[pos.y][pos.x] as Control


func _get_mushroom_variant(pos: Vector2i) -> int:
	if not _is_in_bounds(pos) or _mushroom_variants.size() != grid_height:
		return MUSHROOM_VARIANT_NONE
	return int(_mushroom_variants[pos.y][pos.x])


func _get_mushroom_idle_turns(pos: Vector2i) -> int:
	if not _is_in_bounds(pos) or _mushroom_idle_turns.size() != grid_height:
		return 0
	return int(_mushroom_idle_turns[pos.y][pos.x])


func _set_mushroom_variant(pos: Vector2i, variant: int) -> void:
	if not _is_in_bounds(pos) or _mushroom_variants.size() != grid_height:
		return
	_mushroom_variants[pos.y][pos.x] = variant
	if _mushroom_idle_turns.size() == grid_height:
		_mushroom_idle_turns[pos.y][pos.x] = 0
	_refresh_mushroom_at(pos)


func _increment_mushroom_idle_turns() -> void:
	if _mushroom_idle_turns.size() != grid_height:
		return
	for y in range(grid_height):
		for x in range(grid_width):
			if _has_mushroom(Vector2i(x, y)):
				_mushroom_idle_turns[y][x] += 1


func _has_mushroom(pos: Vector2i) -> bool:
	return _get_mushroom_variant(pos) != MUSHROOM_VARIANT_NONE


func _mushroom_draw_scale(texture: Texture2D) -> float:
	return _fit_texture_to_cell(texture)


func _refresh_mushroom_at(pos: Vector2i) -> void:
	var mushroom := _mushroom_at(pos)
	if mushroom == null:
		return
	var variant := _get_mushroom_variant(pos)
	if variant == MUSHROOM_VARIANT_NONE:
		mushroom.visible = false
		return
	var texture := MushroomArt.texture(variant)
	if texture == null:
		mushroom.visible = false
		return
	mushroom.visible = true
	mushroom.texture = texture
	var center := _cell_center(pos)
	mushroom.position = center
	mushroom.set_meta("base_pos", center)
	var draw_scale := _mushroom_draw_scale(texture)
	mushroom.scale = Vector2(draw_scale, draw_scale)
	mushroom.set_meta("base_scale", mushroom.scale)
	mushroom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mushroom.modulate = Color.WHITE


func _refresh_all_mushrooms() -> void:
	if not mushrooms_enabled:
		return
	for y in range(grid_height):
		for x in range(grid_width):
			_refresh_mushroom_at(Vector2i(x, y))


func _spawn_initial_mushrooms() -> void:
	if not mushrooms_enabled:
		return
	var candidates := _mushroom_spawn_candidates()
	if candidates.is_empty():
		return
	candidates.shuffle()
	_set_mushroom_variant(candidates[0], _random_mushroom_variant())


func _try_spawn_mushroom_turn() -> void:
	if _mushroom_rng.randi_range(0, 1) == 0:
		return
	var candidates := _mushroom_spawn_candidates()
	if candidates.is_empty():
		return
	candidates.shuffle()
	_set_mushroom_variant(candidates[0], _random_mushroom_variant())


func _random_mushroom_variant() -> int:
	var variants := MushroomArt.all_variants()
	if variants.is_empty():
		return MUSHROOM_VARIANT_NONE
	return variants[_mushroom_rng.randi_range(0, variants.size() - 1)]


func _can_host_mushroom(pos: Vector2i) -> bool:
	return _can_host_bramble(pos)


func _mushroom_spawn_candidates() -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if _can_host_mushroom(pos):
				candidates.append(pos)
	return candidates


func _adjacent_mushroom_spawn_candidates(source: Vector2i) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var offsets: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	for offset in offsets:
		var pos: Vector2i = source + offset
		if _can_host_mushroom(pos):
			candidates.append(pos)
	return candidates


func _spread_mushrooms_from_unmatched(transformed_cells: Array[Vector2i]) -> void:
	if transformed_cells.is_empty():
		return
	var claimed: Dictionary = {}
	for source in transformed_cells:
		if not _has_mushroom(source):
			continue
		if _get_mushroom_idle_turns(source) < 1:
			continue
		var adjacent := _adjacent_mushroom_spawn_candidates(source)
		if adjacent.is_empty():
			continue
		adjacent.shuffle()
		for pos in adjacent:
			var key := "%d,%d" % [pos.x, pos.y]
			if claimed.has(key):
				continue
			_set_mushroom_variant(pos, _random_mushroom_variant())
			claimed[key] = true
			break


func _mushroom_occupied_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(grid_height):
		for x in range(grid_width):
			var pos := Vector2i(x, y)
			if _has_mushroom(pos):
				cells.append(pos)
	return cells


func _is_mushroom_cell_visible(pos: Vector2i) -> bool:
	return _column_in_playable_range(pos.x)


func _filter_visible_mushroom_cells(cells: Array[Vector2i]) -> Array[Vector2i]:
	var visible_cells: Array[Vector2i] = []
	for pos in cells:
		if _is_mushroom_cell_visible(pos):
			visible_cells.append(pos)
	return visible_cells


func _filter_offscreen_mushroom_cells(cells: Array[Vector2i]) -> Array[Vector2i]:
	var offscreen: Array[Vector2i] = []
	for pos in cells:
		if not _is_mushroom_cell_visible(pos):
			offscreen.append(pos)
	return offscreen


func _apply_mushroom_transforms_silent(cells: Array[Vector2i]) -> void:
	for pos in cells:
		if not _has_mushroom(pos) or not _is_match_gem(_get_gem(pos)):
			continue
		_set_gem(pos, _random_different_gem_type(_get_gem(pos)))
		var gem := _gem_at(pos)
		if gem:
			_update_gem_visual(gem)
			gem.modulate = Color.WHITE
			gem.rotation = 0.0
		_reset_mushroom_transform_fx(pos)


func _reset_mushroom_transform_fx(pos: Vector2i) -> void:
	var highlight := _mushroom_highlight_at(pos)
	if highlight:
		highlight.visible = false
		highlight.color = MUSHROOM_GLOW_REST
	var ring := _mushroom_ring_at(pos)
	if ring:
		ring.visible = false
		ring.modulate = Color(1.0, 1.0, 1.0, 0.0)
		ring.scale = Vector2.ONE
	var gem := _gem_at(pos)
	if gem:
		gem.modulate = Color.WHITE
		gem.rotation = 0.0
		_update_gem_visual(gem)
	var mushroom := _mushroom_at(pos)
	if mushroom and mushroom.visible:
		mushroom.modulate = Color.WHITE
		var base_scale: Vector2 = mushroom.get_meta("base_scale", mushroom.scale)
		mushroom.scale = base_scale


func _spawn_gem_morph_overlay(pos: Vector2i, gem_type: int) -> Sprite2D:
	var source := _gem_at(pos)
	if source == null:
		return null
	var overlay := Sprite2D.new()
	overlay.name = "MorphOverlay_%d_%d" % [pos.x, pos.y]
	overlay.centered = true
	overlay.position = source.position
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.z_index = source.z_index + 1
	overlay.set_meta("gem_size", source.get_meta("gem_size", _gem_draw_size()))
	_apply_gem_texture(overlay, gem_type, false)
	var base_scale: Vector2 = overlay.get_meta("base_scale", overlay.scale)
	overlay.scale = base_scale * 0.62
	overlay.modulate = Color(1.0, 1.0, 1.0, 0.0)
	overlay.rotation = -0.12
	_gem_layer.add_child(overlay)
	return overlay


func _animate_mushroom_transforms(cells: Array[Vector2i], generation: int) -> void:
	await _animate_mushroom_transform_spiral_morph(cells, generation)


func _collect_mushroom_transform_entries(cells: Array[Vector2i]) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for pos in cells:
		if not _has_mushroom(pos) or not _is_match_gem(_get_gem(pos)):
			continue
		var gem := _gem_at(pos)
		if gem == null:
			continue
		var current_type := _get_gem(pos)
		entries.append({
			"pos": pos,
			"new_type": _random_different_gem_type(current_type),
			"current_type": current_type,
			"gem": gem,
			"mushroom": _mushroom_at(pos),
			"highlight": _mushroom_highlight_at(pos),
			"base_scale": gem.get_meta("base_scale", gem.scale),
		})
	return entries


func _shuffle_tween_column_bounds() -> Vector2i:
	if not _is_grid_valid():
		return Vector2i(0, -1)
	if _playable_range_active():
		return Vector2i(
			maxi(0, _playable_col_min - SHUFFLE_TWEEN_COL_PAD),
			mini(grid_width - 1, _playable_col_max + SHUFFLE_TWEEN_COL_PAD)
		)
	return Vector2i(0, grid_width - 1)


func _visible_shuffle_gems() -> Array[Sprite2D]:
	## Only gems in the on-screen column window (+ pad) — not the whole endless board.
	var gems: Array[Sprite2D] = []
	var bounds := _shuffle_tween_column_bounds()
	if bounds.y < bounds.x:
		return gems
	for y in range(grid_height):
		for x in range(bounds.x, bounds.y + 1):
			var gem := _gem_at(Vector2i(x, y))
			if gem != null and is_instance_valid(gem) and gem.visible:
				gems.append(gem)
	return gems


func _prepare_shuffle_reveal_gems() -> void:
	for gem in _visible_shuffle_gems():
		var base_scale: Vector2 = gem.get_meta("base_scale", gem.scale)
		gem.rotation = -PI * 0.5
		gem.scale = base_scale * 0.35
		gem.modulate = Color(gem.modulate.r, gem.modulate.g, gem.modulate.b, 0.0)


func _start_shuffle_hide_tween() -> void:
	_kill_tween()
	var gems := _visible_shuffle_gems()
	if gems.is_empty():
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for gem in gems:
		var base_scale: Vector2 = gem.get_meta("base_scale", gem.scale)
		_active_tween.tween_property(gem, "rotation", PI * 0.85, SHUFFLE_HIDE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(gem, "scale", base_scale * 0.3, SHUFFLE_HIDE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_active_tween.tween_property(gem, "modulate:a", 0.0, SHUFFLE_HIDE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func _animate_shuffle_hide_spin_drop(_generation: int) -> void:
	_start_shuffle_hide_tween()
	if _active_tween == null:
		return
	await _active_tween.finished
	_active_tween = null


func _animate_shuffle_reveal_spin_drop(generation: int) -> void:
	if not _is_generation_current(generation):
		return
	_kill_tween()
	var gems := _visible_shuffle_gems()
	if gems.is_empty():
		return
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for gem in gems:
		var base_scale: Vector2 = gem.get_meta("base_scale", gem.scale)
		gem.rotation = -PI * 0.65
		gem.scale = base_scale * 0.3
		gem.modulate.a = 0.0
		_active_tween.tween_property(gem, "rotation", 0.0, SHUFFLE_REVEAL_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(gem, "scale", base_scale, SHUFFLE_REVEAL_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(gem, "modulate:a", 1.0, SHUFFLE_REVEAL_DURATION * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	for gem in gems:
		if gem != null and is_instance_valid(gem):
			gem.rotation = 0.0
			if gem.has_meta("base_scale"):
				gem.scale = gem.get_meta("base_scale")
			gem.modulate.a = 1.0


func _animate_mushroom_transform_spiral_morph(cells: Array[Vector2i], generation: int) -> void:
	if cells.is_empty() or not _is_generation_current(generation):
		return
	var entries := _collect_mushroom_transform_entries(cells)
	if entries.is_empty():
		return
	if _juice:
		_juice.play_mushroom_warn_pulse(0)
	for entry in entries:
		entry["overlay"] = _spawn_gem_morph_overlay(entry.pos, entry.new_type)
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in entries:
		var gem: Sprite2D = entry.gem
		var overlay: Sprite2D = entry.get("overlay")
		var base_scale: Vector2 = entry.base_scale
		if overlay == null:
			continue
		var overlay_base: Vector2 = overlay.get_meta("base_scale", overlay.scale)
		overlay.rotation = -TAU
		overlay.modulate.a = 0.0
		_active_tween.tween_property(gem, "modulate:a", 0.0, MUSHROOM_GEM_MORPH_DURATION)
		_active_tween.tween_property(gem, "rotation", TAU * 0.35, MUSHROOM_GEM_MORPH_DURATION)
		_active_tween.tween_property(overlay, "modulate:a", 1.0, MUSHROOM_GEM_MORPH_DURATION)
		_active_tween.tween_property(overlay, "rotation", 0.0, MUSHROOM_GEM_MORPH_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(overlay, "scale", overlay_base, MUSHROOM_GEM_MORPH_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(gem, "scale", base_scale * 0.75, MUSHROOM_GEM_MORPH_DURATION)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		for entry in entries:
			var overlay: Sprite2D = entry.get("overlay")
			if overlay:
				overlay.queue_free()
		return
	if _juice:
		_juice.play_mushroom_transform()
	for entry in entries:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_set_gem(entry.pos, entry.new_type)
		_update_gem_visual(gem)
		gem.modulate = Color.WHITE
		gem.rotation = 0.0
		gem.scale = base_scale * 1.12
		var overlay: Sprite2D = entry.get("overlay")
		if overlay:
			overlay.queue_free()
	_kill_tween()
	_active_tween = create_tween().bind_node(_gem_layer).set_parallel(true)
	for entry in entries:
		var gem: Sprite2D = entry.gem
		var base_scale: Vector2 = entry.base_scale
		_active_tween.tween_property(gem, "scale", base_scale, MUSHROOM_TRANSFORM_SETTLE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _active_tween.finished
	_active_tween = null
	if not _is_generation_current(generation):
		return
	for entry in entries:
		_reset_mushroom_transform_fx(entry.pos)


func _random_different_gem_type(current: int) -> int:
	var options: Array[int] = []
	for gem_type in _active_gem_type_indices():
		if gem_type != current:
			options.append(gem_type)
	if options.is_empty():
		return current
	return options[_mushroom_rng.randi_range(0, options.size() - 1)]
