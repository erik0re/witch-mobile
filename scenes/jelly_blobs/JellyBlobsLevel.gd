extends Control
## Jelly Blobs of Doom: steer a slippery darking, eat jelly smaller than it,
## and dodge anything bigger. Eating a yellow jelly (the biggest kind) wins.

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")
const _DARKING_SCRIPT := preload("res://scripts/pets/DarkingSprite.gd")

## Jelly kinds, smallest to biggest. The last one is yellow.
const TIER_RADIUS: Array[float] = [9.0, 13.0, 18.0, 24.0, 31.0, 39.0, 48.0, 59.0, 73.0, 92.0]
const TIER_POINTS: Array[int] = [10, 15, 20, 30, 40, 60, 80, 120, 160, 300]
const TIER_COLOR: Array[Color] = [
	Color(0.45, 0.82, 0.38), ## green
	Color(0.3, 0.78, 0.72), ## teal
	Color(0.9, 0.32, 0.3), ## red
	Color(0.96, 0.55, 0.75), ## pink
	Color(0.62, 0.38, 0.9), ## purple
	Color(0.7, 0.72, 0.78), ## silver
	Color(0.6, 0.4, 0.25), ## brown
	Color(0.96, 0.58, 0.2), ## orange
	Color(0.96, 0.96, 0.94), ## white
	Color(0.98, 0.86, 0.26), ## yellow
]
const TIER_WEIGHT: Array[float] = [6.0, 5.5, 5.0, 4.5, 4.0, 3.5, 3.0, 2.5, 2.0, 1.2]
const YELLOW_TIER := 9
const START_RADIUS := 13.0
## Share of an eaten jelly's area the darking gains.
const GROWTH := 0.22
const ACCEL := 900.0
const MAX_SPEED := 260.0
## With no input, speed falls to exp(-FRICTION) (about a fifth) each second.
const FRICTION := 1.6
const STEER_DEADZONE := 10.0
const MAX_JELLIES := 10
const START_JELLIES := 4
const START_JELLY_CLEARANCE := 140.0
const SPAWN_INTERVAL := 0.8
const JELLY_SPEED_MIN := 35.0
const JELLY_SPEED_MAX := 85.0
const FAST_CHANCE := 0.2
const FAST_MULT := 1.9
const DESPAWN_MARGIN := 30.0
## Two blobs touch once they overlap this share of their combined radius.
const TOUCH_FRACTION := 0.8
## The darking art's body is about this wide on its 32 px canvas, centered this far above its feet.
const DARKING_BODY_PX := 22.0
const DARKING_CENTER_ABOVE_FEET := 9.0

@onready var _hud: MiniGamePlayHud = %MiniGamePlayHud
@onready var _arena: Control = %Arena
@onready var _result_panel: Control = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton

var _rng := RandomNumberGenerator.new()
var _darking: Node2D
var _result_dimmer: ColorRect
var _round_active := false
var _score := 0
var _player_pos := Vector2.ZERO
var _player_vel := Vector2.ZERO
var _player_radius := START_RADIUS
var _pointer_down := false
var _pointer_pos := Vector2.ZERO
## Each jelly: {"pos": Vector2, "vel": Vector2, "tier": int, "phase": float}
var _jellies: Array[Dictionary] = []
var _spawn_timer := 0.0


func _ready() -> void:
	_rng.randomize()
	var palette := _THEME.jelly_palette()
	_UI.decorate_play_screen(self, palette)
	_result_dimmer = _UI.elevate_result_panel(self, _result_panel)
	_UI.decorate_result_panel(_result_panel, palette)
	_UI.configure_play_chrome(self)
	_arena.draw.connect(_draw_arena)
	_darking = _DARKING_SCRIPT.new()
	_darking.name = "Chomby"
	_arena.add_child(_darking)
	_hud.restart_pressed.connect(_start_run)
	_retry_button.pressed.connect(_start_run)
	_continue_button.pressed.connect(func() -> void: SceneManager.go_to_adventure_menu())
	call_deferred("_start_run")


func _start_run() -> void:
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	_score = 0
	_player_radius = START_RADIUS
	_player_vel = Vector2.ZERO
	_player_pos = play_rect().get_center()
	_pointer_down = false
	_jellies.clear()
	_spawn_timer = SPAWN_INTERVAL
	_darking.setup(_rng.randi_range(1, 5))
	(_darking as DarkingSprite).enable_feet_shadow()
	for i in START_JELLIES:
		_spawn_jelly(true, i == 0)
	_hud.start_round()
	_hud.set_score(_score)
	_round_active = true
	_place_darking()
	_arena.queue_redraw()


## The open field between the top boxes and the hotbar, in arena coordinates.
func play_rect() -> Rect2:
	var top := float(_UI.chrome_top_inset(get_viewport()))
	var bottom := size.y - float(_UI.chrome_bottom_inset(get_viewport()))
	return Rect2(0.0, top, size.x, maxf(bottom - top, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not _round_active:
		return
	if event is InputEventScreenTouch:
		_pointer_down = (event as InputEventScreenTouch).pressed
		_pointer_pos = _arena.make_input_local(event).position
	elif event is InputEventScreenDrag:
		_pointer_pos = _arena.make_input_local(event).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_pointer_down = (event as InputEventMouseButton).pressed
		_pointer_pos = _arena.make_input_local(event).position
	elif event is InputEventMouseMotion and _pointer_down:
		_pointer_pos = _arena.make_input_local(event).position


func _process(delta: float) -> void:
	if not _round_active:
		return
	var rect := play_rect()
	_move_player(delta, rect)
	_move_jellies(delta, rect)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		if _jellies.size() < MAX_JELLIES:
			_spawn_jelly(false)
	## There is always something to eat, even past MAX_JELLIES.
	if not _has_edible_jelly():
		_spawn_jelly(false, true)
	_check_contacts()
	_place_darking()
	_arena.queue_redraw()


func _move_player(delta: float, rect: Rect2) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if _pointer_down:
		var to_finger := _pointer_pos - _player_pos
		if to_finger.length() > STEER_DEADZONE:
			dir = to_finger.normalized()
	_player_vel += dir * ACCEL * delta
	_player_vel *= exp(-FRICTION * delta)
	_player_vel = _player_vel.limit_length(MAX_SPEED)
	_player_pos += _player_vel * delta
	_player_pos.x = rect.position.x + fposmod(_player_pos.x - rect.position.x, rect.size.x)
	_player_pos.y = rect.position.y + fposmod(_player_pos.y - rect.position.y, rect.size.y)


func _move_jellies(delta: float, rect: Rect2) -> void:
	for i in range(_jellies.size() - 1, -1, -1):
		var jelly := _jellies[i]
		jelly.pos += jelly.vel * delta
		jelly.phase += delta * 4.0
		var radius := TIER_RADIUS[jelly.tier]
		if not rect.grow(radius + DESPAWN_MARGIN).has_point(jelly.pos):
			_jellies.remove_at(i)


func _check_contacts() -> void:
	for i in range(_jellies.size() - 1, -1, -1):
		var jelly := _jellies[i]
		var radius := TIER_RADIUS[jelly.tier]
		if _player_pos.distance_to(jelly.pos) >= (_player_radius + radius) * TOUCH_FRACTION:
			continue
		if radius >= _player_radius:
			_end_run(false)
			return
		_jellies.remove_at(i)
		_score += TIER_POINTS[jelly.tier]
		_player_radius = sqrt(_player_radius * _player_radius + GROWTH * radius * radius)
		_hud.set_score(_score)
		if jelly.tier == YELLOW_TIER:
			_end_run(true)
			return


func _is_edible(tier: int) -> bool:
	return TIER_RADIUS[tier] < _player_radius


func _has_edible_jelly() -> bool:
	for jelly in _jellies:
		if _is_edible(jelly.tier):
			return true
	return false


## `inside` places it in the field away from the darking; otherwise it drifts in from an edge.
## `edible_only` picks a size smaller than the darking.
func _spawn_jelly(inside: bool, edible_only := false) -> void:
	var rect := play_rect()
	var tier := _pick_tier(edible_only)
	var radius := TIER_RADIUS[tier]
	var speed := _rng.randf_range(JELLY_SPEED_MIN, JELLY_SPEED_MAX)
	if _rng.randf() < FAST_CHANCE:
		speed *= FAST_MULT
	var pos := Vector2.ZERO
	var heading := Vector2.ZERO
	if inside:
		for attempt in 20:
			pos = Vector2(
				_rng.randf_range(rect.position.x + radius, rect.end.x - radius),
				_rng.randf_range(rect.position.y + radius, rect.end.y - radius)
			)
			if pos.distance_to(_player_pos) > START_JELLY_CLEARANCE + radius:
				break
		heading = Vector2.RIGHT.rotated(_rng.randf_range(0.0, TAU))
	else:
		var edge := _rng.randi_range(0, 3)
		var out := radius + 4.0
		match edge:
			0:
				pos = Vector2(rect.position.x - out, _rng.randf_range(rect.position.y, rect.end.y))
				heading = Vector2.RIGHT
			1:
				pos = Vector2(rect.end.x + out, _rng.randf_range(rect.position.y, rect.end.y))
				heading = Vector2.LEFT
			2:
				pos = Vector2(_rng.randf_range(rect.position.x, rect.end.x), rect.position.y - out)
				heading = Vector2.DOWN
			_:
				pos = Vector2(_rng.randf_range(rect.position.x, rect.end.x), rect.end.y + out)
				heading = Vector2.UP
		heading = heading.rotated(_rng.randf_range(-0.6, 0.6))
	_jellies.append({"pos": pos, "vel": heading * speed, "tier": tier, "phase": _rng.randf_range(0.0, TAU)})


## Weighted random size. The darking starts bigger than the smallest, so
## an edible pick always has at least one size to choose from.
func _pick_tier(edible_only := false) -> int:
	var count := TIER_WEIGHT.size()
	if edible_only:
		while count > 1 and not _is_edible(count - 1):
			count -= 1
	var total := 0.0
	for tier in count:
		total += TIER_WEIGHT[tier]
	var roll := _rng.randf() * total
	for tier in count:
		roll -= TIER_WEIGHT[tier]
		if roll <= 0.0:
			return tier
	return 0


func _end_run(won: bool) -> void:
	_round_active = false
	_pointer_down = false
	_hud.stop_timer()
	_darking.set_moving(false)
	var new_high_score := GameState.record_jelly_blobs_run(_score)
	var headline := "You ate all the jelly\nin jellyworld!" if won else "Squished by jelly!"
	_result_label.text = _UI.with_high_score_headline(
		"%s\nScore: %d\nBest: %d\n+%d gold" % [
			headline,
			_score,
			GameState.jelly_blobs_best_score,
			GameState.gold_for_score(_score),
		],
		new_high_score
	)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, true)


## Leaving mid-run still pays out (MiniGamePlayHud calls this on exit).
func settle_run() -> void:
	if not _round_active:
		return
	_round_active = false
	GameState.record_jelly_blobs_run(_score)


func _place_darking() -> void:
	var art_scale := 2.0 * _player_radius / DARKING_BODY_PX
	var facing := -1.0 if _player_vel.x < -1.0 else 1.0
	_darking.scale = Vector2(art_scale * facing, art_scale)
	_darking.position = _player_pos + Vector2(0.0, DARKING_CENTER_ABOVE_FEET * art_scale)
	_darking.set_moving(_player_vel.length() > 30.0)


func _draw_arena() -> void:
	_arena.draw_rect(play_rect(), _THEME.jelly_palette().play_frame_fill)
	for jelly in _jellies:
		var radius := TIER_RADIUS[jelly.tier]
		var color := TIER_COLOR[jelly.tier]
		var wobble := sin(float(jelly.phase)) * 0.07
		_arena.draw_set_transform(jelly.pos, 0.0, Vector2(1.0 + wobble, 1.0 - wobble))
		_arena.draw_circle(Vector2.ZERO, radius, color.darkened(0.4))
		_arena.draw_circle(Vector2.ZERO, radius - 2.5, color)
		_arena.draw_circle(Vector2(-radius, -radius) * 0.35, radius * 0.22, Color(1.0, 1.0, 1.0, 0.55))
	_arena.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
