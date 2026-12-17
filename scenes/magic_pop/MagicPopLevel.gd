extends Control
## Magic Pop: the player's character slides along the floor and casts a spell
## straight up. A hit ball splits into two smaller ones; the smallest pops.
## Any ball touching the wizard ends the run.

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")

## Ball sizes, biggest first. Hitting size i makes two of size i + 1.
const BALL_RADIUS: Array[float] = [86.0, 66.0, 48.0, 32.0, 20.0, 12.0]
const BALL_POINTS: Array[int] = [5, 8, 10, 20, 30, 50]
## A size only drops in once the run's score reaches this.
const BALL_UNLOCK_SCORE: Array[int] = [2000, 1000, 0, 0, 0, 0]
const BALL_COLOR: Array[Color] = [
	Color(0.86, 0.26, 0.3),
	Color(0.96, 0.56, 0.24),
	Color(0.9, 0.36, 0.62),
	Color(0.5, 0.44, 0.94),
	Color(0.3, 0.76, 0.86),
	Color(0.98, 0.8, 0.3),
]
## Each size bounces back up to this share of the field's height.
const BOUNCE_HEIGHT: Array[float] = [0.86, 0.84, 0.82, 0.64, 0.48, 0.34]
## Low gravity keeps the bounce heights but makes balls float up and down slowly.
const GRAVITY := 400.0
const BALL_SPEED_X := 70.0
## A split ball's halves hop up this share of their normal bounce speed.
const SPLIT_HOP := 0.6
const WALK_SPEED := 320.0
const SPELL_SPEED := 950.0
const SPELL_WIDTH := 6.0
const WIZARD_HEIGHT := 52.0
## Hit box above the wizard's feet.
const WIZARD_HIT_SIZE := Vector2(22.0, 44.0)
const FIRST_BALL_DELAY := 1.5
## A new ball drops in every SPAWN_START seconds, shrinking to SPAWN_MIN as the run goes on.
const SPAWN_START := 15.0
const SPAWN_MIN := 7.0
const SPAWN_SPEEDUP_PER_SECOND := 0.04
@onready var _hud: MiniGamePlayHud = %MiniGamePlayHud
@onready var _arena: Control = %Arena
@onready var _result_panel: Control = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton

var _rng := RandomNumberGenerator.new()
var _wizard: Node2D
var _character: LayeredCharacterSprite
var _result_dimmer: ColorRect
var _round_active := false
var _score := 0
var _elapsed := 0.0
var _spawn_timer := 0.0
var _wizard_x := 0.0
var _target_x := 0.0
var _walking := false
var _facing := CharacterPartCatalog.FACING_FRONT
## Each ball: {"pos": Vector2, "vel": Vector2, "tier": int}
var _balls: Array[Dictionary] = []
var _spell_active := false
var _spell_x := 0.0
var _spell_tip_y := 0.0
var _pointer_down := false


func _ready() -> void:
	_rng.randomize()
	var palette := _THEME.magic_pop_palette()
	_UI.decorate_play_screen(self, palette)
	_result_dimmer = _UI.elevate_result_panel(self, _result_panel)
	_UI.decorate_result_panel(_result_panel, palette)
	_UI.configure_play_chrome(self)
	_arena.draw.connect(_draw_arena)
	_wizard = Node2D.new()
	_wizard.name = "Wizard"
	_arena.add_child(_wizard)
	_character = LayeredCharacterSprite.new()
	_character.name = "LayeredCharacterSprite"
	_wizard.add_child(_character)
	_character.setup(GameState.get_character_appearance())
	_character.set_sprite_height(WIZARD_HEIGHT)
	_hud.restart_pressed.connect(_start_run)
	_retry_button.pressed.connect(_start_run)
	_continue_button.pressed.connect(func() -> void: SceneManager.go_to_adventure_menu())
	call_deferred("_start_run")


func _start_run() -> void:
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	_score = 0
	_elapsed = 0.0
	_balls.clear()
	_spell_active = false
	_pointer_down = false
	_spawn_timer = FIRST_BALL_DELAY
	_wizard_x = play_rect().get_center().x
	_target_x = _wizard_x
	_set_walking(false, CharacterPartCatalog.FACING_FRONT)
	_hud.start_round()
	_hud.set_score(_score)
	_round_active = true
	_place_wizard()
	_arena.queue_redraw()


## The open field between the top boxes and the hotbar, in arena coordinates.
func play_rect() -> Rect2:
	var top := float(_UI.chrome_top_inset(get_viewport()))
	var bottom := size.y - float(_UI.chrome_bottom_inset(get_viewport()))
	return Rect2(0.0, top, size.x, maxf(bottom - top, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not _round_active:
		return
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		cast_spell()
		return
	var pressed := false
	var released := false
	if event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
		released = not pressed
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = (event as InputEventMouseButton).pressed
		released = not pressed
	elif not (event is InputEventScreenDrag or (event is InputEventMouseMotion and _pointer_down)):
		return
	## While the finger is down the wizard walks under it; lifting it casts.
	## Touch screens also send copies as mouse events; the repeats are ignored.
	if released:
		if _pointer_down:
			_pointer_down = false
			cast_spell()
		return
	if pressed:
		_pointer_down = true
	if _pointer_down:
		_target_x = _arena.make_input_local(event).position.x


func cast_spell() -> void:
	if not _round_active or _spell_active:
		return
	_spell_active = true
	_spell_x = _wizard_x
	_spell_tip_y = play_rect().end.y - WIZARD_HEIGHT


func _process(delta: float) -> void:
	if not _round_active:
		return
	_elapsed += delta
	var rect := play_rect()
	_move_wizard(delta, rect)
	_move_balls(delta, rect)
	_move_spell(delta, rect)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_next(rect)
	_check_wizard_hit(rect)
	_arena.queue_redraw()


func _move_wizard(delta: float, rect: Rect2) -> void:
	var key := Input.get_axis("ui_left", "ui_right")
	if not is_zero_approx(key):
		_target_x = _wizard_x + key * WALK_SPEED * delta
	var half := WIZARD_HIT_SIZE.x * 0.5
	_target_x = clampf(_target_x, rect.position.x + half, rect.end.x - half)
	var step := clampf(_target_x - _wizard_x, -WALK_SPEED * delta, WALK_SPEED * delta)
	_wizard_x += step
	if absf(step) > 0.5:
		_set_walking(true, CharacterPartCatalog.FACING_RIGHT if step > 0.0 else CharacterPartCatalog.FACING_LEFT)
	else:
		_set_walking(false, CharacterPartCatalog.FACING_FRONT)
	_place_wizard()


func _set_walking(walking: bool, facing: String) -> void:
	if walking == _walking and facing == _facing:
		return
	_walking = walking
	_facing = facing
	_character.set_walking(walking)
	_character.set_render_facing(facing)


func _place_wizard() -> void:
	_wizard.position = Vector2(_wizard_x, play_rect().end.y).round()


func _bounce_speed(size_index: int, rect: Rect2) -> float:
	return sqrt(2.0 * GRAVITY * BOUNCE_HEIGHT[size_index] * rect.size.y)


func _move_balls(delta: float, rect: Rect2) -> void:
	for ball in _balls:
		var radius := BALL_RADIUS[ball.tier]
		var vel: Vector2 = ball.vel
		var pos: Vector2 = ball.pos
		vel.y += GRAVITY * delta
		pos += vel * delta
		if pos.y + radius >= rect.end.y:
			pos.y = rect.end.y - radius
			vel.y = -_bounce_speed(ball.tier, rect)
		if pos.y - radius < rect.position.y and vel.y < 0.0:
			pos.y = rect.position.y + radius
			vel.y = 0.0
		if pos.x - radius < rect.position.x:
			pos.x = rect.position.x + radius
			vel.x = absf(vel.x)
		elif pos.x + radius > rect.end.x:
			pos.x = rect.end.x - radius
			vel.x = -absf(vel.x)
		ball.pos = pos
		ball.vel = vel


func _move_spell(delta: float, rect: Rect2) -> void:
	if not _spell_active:
		return
	_spell_tip_y -= SPELL_SPEED * delta
	if _spell_tip_y <= rect.position.y:
		_spell_active = false
		return
	for i in _balls.size():
		var ball := _balls[i]
		var radius := BALL_RADIUS[ball.tier]
		var pos: Vector2 = ball.pos
		if absf(pos.x - _spell_x) <= radius + SPELL_WIDTH * 0.5 and pos.y + radius >= _spell_tip_y:
			_spell_active = false
			_pop_ball(i, rect)
			return


func _pop_ball(index: int, rect: Rect2) -> void:
	var ball := _balls[index]
	_balls.remove_at(index)
	_score += BALL_POINTS[ball.tier]
	_hud.set_score(_score)
	var next: int = ball.tier + 1
	if next >= BALL_RADIUS.size():
		## Popping the last ball on screen brings the next one in right away.
		if _balls.is_empty():
			_spawn_next(rect)
		return
	var hop := -_bounce_speed(next, rect) * SPLIT_HOP
	for dir in [-1.0, 1.0]:
		_balls.append({"pos": ball.pos, "vel": Vector2(BALL_SPEED_X * dir, hop), "tier": next})


## Drops the next ball in and restarts the countdown to the one after.
func _spawn_next(rect: Rect2) -> void:
	_spawn_ball(rect)
	_spawn_timer = maxf(SPAWN_MIN, SPAWN_START - _elapsed * SPAWN_SPEEDUP_PER_SECOND)


## Drops a random ball, of a size this score has unlocked, in from the top
## near one side, heading inward.
func _spawn_ball(rect: Rect2) -> void:
	var biggest := 0
	while _score < BALL_UNLOCK_SCORE[biggest]:
		biggest += 1
	var size_index := _rng.randi_range(biggest, BALL_RADIUS.size() - 1)
	var radius := BALL_RADIUS[size_index]
	var from_left := _rng.randf() < 0.5
	var x := rect.position.x + radius + 4.0 if from_left else rect.end.x - radius - 4.0
	var pos := Vector2(x, rect.position.y + radius + 4.0)
	var vel := Vector2(BALL_SPEED_X * (1.0 if from_left else -1.0), 0.0)
	_balls.append({"pos": pos, "vel": vel, "tier": size_index})


func _check_wizard_hit(rect: Rect2) -> void:
	var hit_box := Rect2(
		Vector2(_wizard_x - WIZARD_HIT_SIZE.x * 0.5, rect.end.y - WIZARD_HIT_SIZE.y), WIZARD_HIT_SIZE
	)
	for ball in _balls:
		var pos: Vector2 = ball.pos
		var nearest := Vector2(
			clampf(pos.x, hit_box.position.x, hit_box.end.x),
			clampf(pos.y, hit_box.position.y, hit_box.end.y)
		)
		if pos.distance_to(nearest) < BALL_RADIUS[ball.tier]:
			_end_run()
			return


func _end_run() -> void:
	_round_active = false
	_spell_active = false
	_pointer_down = false
	_hud.stop_timer()
	_set_walking(false, CharacterPartCatalog.FACING_FRONT)
	var new_high_score := GameState.record_magic_pop_run(_score)
	_result_label.text = _UI.with_high_score_headline(
		"Bonked by a ball!\nScore: %d\nBest: %d\n+%d gold" % [
			_score,
			GameState.magic_pop_best_score,
			GameState.gold_for_magic_pop_score(_score),
		],
		new_high_score
	)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, true)
	_arena.queue_redraw()


## Leaving mid-run still pays out (MiniGamePlayHud calls this on exit).
func settle_run() -> void:
	if not _round_active:
		return
	_round_active = false
	GameState.record_magic_pop_run(_score)


func _draw_arena() -> void:
	var rect := play_rect()
	var palette := _THEME.magic_pop_palette()
	_arena.draw_rect(rect, palette.play_frame_fill)
	_arena.draw_line(Vector2(rect.position.x, rect.end.y), rect.end, palette.accent, 2.0)
	if _spell_active:
		var bottom := rect.end.y - WIZARD_HEIGHT * 0.6
		_arena.draw_line(Vector2(_spell_x, bottom), Vector2(_spell_x, _spell_tip_y), Color(0.74, 0.6, 1.0, 0.55), SPELL_WIDTH + 4.0)
		_arena.draw_line(Vector2(_spell_x, bottom), Vector2(_spell_x, _spell_tip_y), Color(0.96, 0.92, 1.0), SPELL_WIDTH * 0.5)
		_arena.draw_circle(Vector2(_spell_x, _spell_tip_y), SPELL_WIDTH, Color(1.0, 0.95, 0.7))
	for ball in _balls:
		var radius := BALL_RADIUS[ball.tier]
		var color := BALL_COLOR[ball.tier]
		var pos: Vector2 = ball.pos
		_arena.draw_circle(pos, radius, color.darkened(0.4))
		_arena.draw_circle(pos, radius - 2.5, color)
		_arena.draw_circle(pos + Vector2(-radius, -radius) * 0.35, radius * 0.22, Color(1.0, 1.0, 1.0, 0.6))
