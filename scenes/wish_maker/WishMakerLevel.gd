extends Control
## Wish Maker. Celestial bodies ride one vertical rope. Tap one and it falls
## toward the black hole, keeping its rope speed, as if the screen were turned
## on its side and the hole were the bottom. A fast body arcs up or down. A
## slow one falls straighter. Sun, moon, and planet goo fill their own bars.
## An order names the next wish; it leaves the small portal once the bars can
## pay, one wish at a time, and the portal flashes white as each one is made.
## It scores only after it slides off the right edge. A miss, or goo
## past a full bar, fills chaos. A full chaos bar ends the run. A darking can
## climb up and steal a hanging wish.

const _UI := preload("res://scripts/ui/MiniGameUi.gd")
const _THEME := preload("res://scripts/ui/MiniGameTheme.gd")
const _DARKING_SCRIPT := preload("res://scripts/pets/DarkingSprite.gd")

const KIND_SUN := 0
const KIND_MOON := 1
const KIND_PLANET := 2
const KIND_NAME: Array[String] = ["Sun", "Moon", "Planet"]
const TIER_NAME: Array[String] = ["Small", "Medium", "Large"]
## Ticks a body adds to its goo bar. A bar holds BAR_MAX.
const TIER_FILL: Array[int] = [1, 3, 5]
const BAR_MAX := 10
const CHAOS_MAX := 10
const WISH_SCORE: Array[int] = [10, 25, 50]
const BODY_HEIGHT: Array[float] = [34.0, 50.0, 70.0]
const WISH_HEIGHT: Array[float] = [28.0, 42.0, 60.0]
const BODY_MAX := 4
## Pull toward the black hole (left). Rope speed stays on Y, so the hole is
## the bottom of a sideways fall.
const GRAVITY_X := -720.0
const HOLE_HEIGHT := 168.0
## Ellipse of the hole's mouth, as a share of the drawn sprite.
const MOUTH_X := 0.42
const MOUTH_Y := 0.30
## Circle around a body's center, as a share of its height. A bigger body
## reaches the hole sooner.
const BODY_RADIUS_SHARE := 0.42
## The hole flashes white when it catches a body. The body itself is not shown.
const SUCK_FLASH := 0.22
## A new wish flashes white as it leaves the portal.
const WISH_FLASH := 0.28
## The portal flashes white for this long when a wish is produced.
const PORTAL_FLASH := 0.22
## A wish must travel this far past the portal before the next one is made.
## Large enough that a large wish has cleared the portal sprite.
const PORTAL_CLEAR := 56.0
const SPAWN_START := 1.4
const SPAWN_MIN := 0.55
const WISH_SPEED := 48.0
## Short wires. The hang leans opposite the travel direction and springs back.
## Body wires point left, toward the hole. A longer wire hangs lower.
const BODY_WIRE_MIN := 8.0
const BODY_WIRE_MAX := 40.0
const WISH_WIRE_MIN := 8.0
const WISH_WIRE_MAX := 28.0
const SWING_LAG := 0.07
const SWING_LIMIT := 13.0
const SWING_STIFF := 18.0
const SWING_DAMP := 4.2
const WIRE_COLOR := Color(0.86, 0.68, 0.32)
const DARK_INTERVAL_START := 11.0
const DARK_INTERVAL_MIN := 3.0
const DARK_CLIMB := 36.0
const DARK_RETREAT := 48.0
## How close a wish must pass for a waiting darking to grab it.
const DARK_GRAB_X := 30.0
const DARK_CHANCE_ALONE := 0.4
const DARK_CHANCE_WISH := 0.85

@onready var _hud: MiniGamePlayHud = %MiniGamePlayHud
@onready var _arena: Control = %Arena
@onready var _result_panel: Control = %ResultPanel
@onready var _result_label: Label = %ResultLabel
@onready var _retry_button: Button = %RetryButton
@onready var _continue_button: Button = %ContinueButton

var _rng := RandomNumberGenerator.new()
var _result_dimmer: ColorRect
var _darking: DarkingSprite
var _carried: Sprite2D
var _dark_carrying := false
var _carried_tier := 0
var _tex_rope_v: Texture2D
var _tex_rope_h: Texture2D
var _tex_hole: Texture2D
var _tex_portal: Texture2D
var _tex_wish: Texture2D
var _tex_kind: Array[Texture2D] = []
var _round_active := false
var _score := 0
var _elapsed := 0.0
var _spawn_timer := 0.4
var _chaos := 0
## Wishes that have left the screen since chaos last dropped. Every 2, chaos loses a tick.
var _granted_pair := 0
var _flash_left := 0.0
var _portal_flash := 0.0
var _goo: Array[int] = [0, 0, 0]
var _need: Array[int] = [3, 0, 0]
var _order_tier := 0
## Each body: kind, tier, pos, vel, falling.
var _bodies: Array[Dictionary] = []
## Each wish: tier, pos.
var _wishes: Array[Dictionary] = []
var _dark_target: Dictionary = {}
var _dark_home_x := 0.0
var _dark_timer := 7.0
var _touch_frame := -10


func _ready() -> void:
	_rng.randomize()
	var palette := _THEME.wish_maker_palette()
	_UI.decorate_play_screen(self, palette)
	_result_dimmer = _UI.elevate_result_panel(self, _result_panel)
	_UI.decorate_result_panel(_result_panel, palette)
	_UI.configure_play_chrome(self)
	_load_art()
	_arena.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_arena.draw.connect(_paint)
	_darking = _DARKING_SCRIPT.new()
	_darking.name = "Darking"
	_arena.add_child(_darking)
	_darking.setup(_rng.randi_range(1, 5))
	_darking.enable_feet_shadow()
	_darking.scale = Vector2(2.2, 2.2)
	_darking.visible = false
	_darking.set_moving(false)
	_carried = Sprite2D.new()
	_carried.name = "CarriedWish"
	_carried.centered = true
	_carried.texture = _tex_wish
	_carried.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_carried.visible = false
	_arena.add_child(_carried)
	_hud.restart_pressed.connect(_start_run)
	_retry_button.pressed.connect(_start_run)
	_continue_button.pressed.connect(func() -> void: SceneManager.go_to_adventure_menu())
	call_deferred("_start_run")


func _load_art() -> void:
	var root := "res://assets/mini_games/wish_maker/"
	_tex_rope_v = load(root + "rope_vertical.png")
	_tex_rope_h = load(root + "rope_horizontal.png")
	_tex_hole = load(root + "black_hole.png")
	_tex_portal = load(root + "portal.png")
	_tex_wish = load(root + "wish.png")
	_tex_kind = [
		load(root + "sun.png"),
		load(root + "moon.png"),
		load(root + "planet.png"),
	]


func _start_run() -> void:
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, false)
	_score = 0
	_elapsed = 0.0
	_chaos = 0
	_granted_pair = 0
	_flash_left = 0.0
	_portal_flash = 0.0
	_goo[0] = 0
	_goo[1] = 0
	_goo[2] = 0
	_bodies.clear()
	_wishes.clear()
	_clear_darking()
	_dark_timer = _rng.randf_range(2.4, 6.5)
	_spawn_timer = 0.3
	_roll_order()
	for _i in 3:
		_spawn_body(true)
	_hud.start_round()
	_hud.set_score(_score)
	_round_active = true
	_arena.queue_redraw()


func play_rect() -> Rect2:
	var top := float(_UI.chrome_top_inset(get_viewport()))
	var bottom := size.y - float(_UI.chrome_bottom_inset(get_viewport()))
	return Rect2(0.0, top, size.x, maxf(bottom - top, 1.0))


func _hole_center() -> Vector2:
	var rect := play_rect()
	return Vector2(rect.position.x + 58.0, rect.position.y + rect.size.y * 0.50)


func _hole_size() -> Vector2:
	var aspect := 19.0 / 51.0
	if _tex_hole != null:
		aspect = _tex_hole.get_width() / float(_tex_hole.get_height())
	return Vector2(HOLE_HEIGHT * aspect, HOLE_HEIGHT)


func _rope_x() -> float:
	return size.x - 12.0


func _rope_span() -> Vector2:
	var rect := play_rect()
	return Vector2(rect.position.y + 4.0, rect.end.y - 4.0)


func _wish_rope_y() -> float:
	return play_rect().end.y - 108.0


func _portal_x() -> float:
	return play_rect().position.x + 28.0


func _portal_center() -> Vector2:
	return Vector2(_portal_x(), _wish_rope_y() + 36.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _round_active:
		return
	var pressed := false
	if event is InputEventScreenTouch:
		pressed = (event as InputEventScreenTouch).pressed
		if pressed:
			_touch_frame = Engine.get_process_frames()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if Engine.get_process_frames() - _touch_frame <= 1:
			return
		pressed = (event as InputEventMouseButton).pressed
	else:
		return
	if not pressed:
		return
	_press(_arena.make_input_local(event).position)


func _press(point: Vector2) -> void:
	if _darking.visible and not _dark_carrying and _point_hits_darking(point):
		_shoo_darking()
		return
	var body := _body_at(point)
	if body.is_empty():
		return
	var vy: float = body.vel.y
	body.pos = _body_visual(body)
	body.falling = true
	body.vel = Vector2(0.0, vy)


func _point_hits_darking(point: Vector2) -> bool:
	var center := _darking.position + Vector2(0.0, -16.0 * _darking.scale.y)
	return point.distance_to(center) <= 36.0


func _body_at(point: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 100000.0
	for body in _bodies:
		if body.falling:
			continue
		var reach := BODY_HEIGHT[int(body.tier)] * 0.55
		var dist: float = point.distance_to(_body_visual(body))
		if dist <= reach and dist < best_d:
			best = body
			best_d = dist
	return best


func _process(delta: float) -> void:
	if not _round_active:
		return
	_step(delta)
	_arena.queue_redraw()


func _step(delta: float) -> void:
	if not _round_active:
		return
	_elapsed += delta
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
	if _portal_flash > 0.0:
		_portal_flash = maxf(0.0, _portal_flash - delta)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = _spawn_interval()
		if _hanging_count() < BODY_MAX:
			_spawn_body(false)
	_move_bodies(delta)
	if not _round_active:
		return
	_move_wishes(delta)
	_move_darking(delta)
	_try_serve()


func _spawn_interval() -> float:
	var t := clampf(_elapsed / 90.0, 0.0, 1.0)
	return lerpf(SPAWN_START, SPAWN_MIN, t)


func _rope_speed() -> float:
	var t := clampf(_elapsed / 90.0, 0.0, 1.0)
	var slow := lerpf(52.0, 78.0, t)
	return _rng.randf_range(slow, slow + 150.0)


func _hanging_count() -> int:
	var count := 0
	for body in _bodies:
		if not body.falling:
			count += 1
	return count


func _roll_tier() -> int:
	var roll := _rng.randf()
	if roll < 0.50:
		return 0
	if roll < 0.80:
		return 1
	return 2


func _spawn_body(along_rope: bool) -> void:
	var going_down := _rng.randf() < 0.5
	var span := _rope_span()
	var y := span.x if going_down else span.y
	if along_rope:
		y = _rng.randf_range(span.x + 8.0, span.y - 8.0)
	var speed := _rope_speed()
	var vy := speed if going_down else -speed
	_bodies.append({
		"kind": _rng.randi_range(0, 2),
		"tier": _roll_tier(),
		"pos": Vector2(_rope_x(), y),
		"vel": Vector2(0.0, vy),
		"falling": false,
		"swing": Vector2.ZERO,
		"swing_vel": Vector2.ZERO,
		"wire": _rng.randf_range(BODY_WIRE_MIN, BODY_WIRE_MAX),
	})


func _move_bodies(delta: float) -> void:
	var span := _rope_span()
	var kept: Array[Dictionary] = []
	for body in _bodies:
		var pos: Vector2 = body.pos
		var vel: Vector2 = body.vel
		if body.falling:
			vel.x += GRAVITY_X * delta
			pos += vel * delta
			body.pos = pos
			body.vel = vel
			if _circle_touches_hole(pos, _body_radius(int(body.tier))):
				_suck(body)
				if not _round_active:
					_bodies = kept
					return
				continue
			if _missed(pos, vel):
				_add_chaos(TIER_FILL[int(body.tier)])
				if not _round_active:
					_bodies = kept
					return
				continue
		else:
			pos.y += vel.y * delta
			if (vel.y > 0.0 and pos.y > span.y) or (vel.y < 0.0 and pos.y < span.x):
				continue
			body.pos = pos
			_step_swing(body, vel, delta)
		kept.append(body)
	_bodies = kept


func _body_radius(tier: int) -> float:
	return BODY_HEIGHT[tier] * BODY_RADIUS_SHARE


## The circle around the body's center touches the hole's mouth.
func _circle_touches_hole(pos: Vector2, radius: float) -> bool:
	var hole := _hole_size()
	var d := pos - _hole_center()
	var rx := maxf(hole.x * MOUTH_X, 8.0) + radius
	var ry := maxf(hole.y * MOUTH_Y, 8.0) + radius
	var nx := d.x / rx
	var ny := d.y / ry
	return nx * nx + ny * ny <= 1.0


func _suck(body: Dictionary) -> void:
	_flash_left = SUCK_FLASH
	_add_goo(int(body.kind), TIER_FILL[int(body.tier)])


func _hole_flashing() -> bool:
	return _flash_left > 0.0


## A wish that leaves the screen. Every second one takes a tick off chaos.
func _grant_wish(tier: int) -> void:
	_score += WISH_SCORE[tier]
	_hud.set_score(_score)
	_granted_pair += 1
	if _granted_pair < 2:
		return
	_granted_pair = 0
	if _chaos > 0:
		_chaos -= 1


func _missed(pos: Vector2, vel: Vector2) -> bool:
	var rect := play_rect()
	if pos.y < rect.position.y - 24.0 or pos.y > rect.end.y + 24.0:
		return true
	if pos.x < _hole_center().x - _hole_size().x * 0.5 and vel.x < 0.0:
		return true
	return false


func _add_goo(kind: int, amount: int) -> void:
	var room := BAR_MAX - _goo[kind]
	var kept := mini(amount, maxi(room, 0))
	_goo[kind] = _goo[kind] + kept
	_add_chaos(amount - kept)


func _add_chaos(amount: int) -> void:
	if amount <= 0 or not _round_active:
		return
	_chaos = mini(CHAOS_MAX, _chaos + amount)
	if _chaos >= CHAOS_MAX:
		_end_run()


func _order_ready() -> bool:
	for i in 3:
		if _goo[i] < _need[i]:
			return false
	return true


func _try_serve() -> void:
	if not _round_active or not _order_ready() or not _portal_clear():
		return
	for i in 3:
		_goo[i] = _goo[i] - _need[i]
	_spawn_wish(_order_tier)
	_portal_flash = PORTAL_FLASH
	_roll_order()


## One wish at a time: the last one has to clear the portal before another is made.
func _portal_clear() -> bool:
	var limit := _portal_x() + PORTAL_CLEAR
	for wish in _wishes:
		if float(wish.pos.x) < limit:
			return false
	return true


func _roll_order() -> void:
	var t := clampf(_elapsed / 80.0, 0.0, 1.0)
	var small_w := lerpf(0.70, 0.25, t)
	var med_w := lerpf(0.24, 0.45, t)
	var roll := _rng.randf()
	_need[0] = 0
	_need[1] = 0
	_need[2] = 0
	if roll < small_w:
		_order_tier = 0
		_need[_rng.randi_range(0, 2)] = 3
	elif roll < small_w + med_w:
		_order_tier = 1
		if _rng.randf() < 0.5:
			_need[_rng.randi_range(0, 2)] = 8
		else:
			var first := _rng.randi_range(0, 2)
			var second := (first + 1 + _rng.randi_range(0, 1)) % 3
			_need[first] = 3
			_need[second] = 3
	else:
		_order_tier = 2
		_need[0] = 3
		_need[1] = 3
		_need[2] = 3


func _spawn_wish(tier: int) -> void:
	_wishes.append({
		"tier": tier,
		"pos": Vector2(_portal_x(), _wish_rope_y()),
		"swing": Vector2.ZERO,
		"swing_vel": Vector2.ZERO,
		"wire": _rng.randf_range(WISH_WIRE_MIN, WISH_WIRE_MAX),
		"flash": WISH_FLASH,
	})


func _move_wishes(delta: float) -> void:
	var limit := play_rect().end.x
	var kept: Array[Dictionary] = []
	for wish in _wishes:
		var pos: Vector2 = wish.pos
		pos.x += WISH_SPEED * delta
		wish.pos = pos
		var flash := float(wish.get("flash", 0.0))
		if flash > 0.0:
			wish.flash = maxf(0.0, flash - delta)
		_step_swing(wish, Vector2(WISH_SPEED, 0.0), delta)
		var visual := _wish_visual(wish)
		var half := WISH_HEIGHT[int(wish.tier)] * 0.45
		if visual.x - half > limit:
			if _dark_target == wish:
				_clear_darking()
			_grant_wish(int(wish.tier))
			continue
		kept.append(wish)
	_wishes = kept
	if not _dark_target.is_empty() and not _wishes.has(_dark_target):
		_clear_darking()


func _dark_interval() -> float:
	var t := clampf(_elapsed / 100.0, 0.0, 1.0)
	var base := lerpf(DARK_INTERVAL_START, DARK_INTERVAL_MIN, t)
	var delay := _rng.randf_range(base * 0.45, base * 1.35)
	if not _wishes.is_empty():
		delay *= 0.55
	return delay


func _dark_appear_chance() -> float:
	if _wishes.is_empty():
		return DARK_CHANCE_ALONE
	return DARK_CHANCE_WISH


func _dark_wait_y() -> float:
	return _wish_rope_y() + 22.0


func _move_darking(delta: float) -> void:
	if _dark_carrying:
		var feet := _darking.position
		feet.y += DARK_RETREAT * delta
		_darking.position = feet
		_place_carried()
		if feet.y >= play_rect().end.y + 20.0:
			_clear_darking()
			_dark_timer = _dark_interval()
		return
	if _darking.visible:
		var climb := _darking.position
		climb.x = _dark_home_x
		var wait_y := _dark_wait_y()
		if climb.y > wait_y:
			climb.y = maxf(wait_y, climb.y - DARK_CLIMB * delta)
			_darking.set_moving(true)
		else:
			climb.y = wait_y
			_darking.set_moving(false)
		_darking.position = climb
		var grabbed := _wish_in_reach()
		if not grabbed.is_empty() and climb.y <= wait_y + 4.0:
			var tier := int(grabbed.tier)
			_wishes.erase(grabbed)
			_begin_carry(tier)
		return
	_dark_timer -= delta
	if _dark_timer > 0.0:
		return
	if _rng.randf() > _dark_appear_chance():
		_dark_timer = _rng.randf_range(0.7, 1.8)
		return
	_appear_darking()


## Pops up at a random spot on the lower rope and waits, even with no wish out.
func _appear_darking() -> void:
	var rect := play_rect()
	var left := rect.position.x + 78.0
	var right := rect.end.x - 36.0
	_dark_home_x = _rng.randf_range(left, maxf(left + 8.0, right))
	_dark_target = {}
	_darking.position = Vector2(_dark_home_x, rect.end.y - 8.0)
	_darking.visible = true
	_darking.set_moving(true)


func _wish_in_reach() -> Dictionary:
	var best: Dictionary = {}
	var best_d := DARK_GRAB_X
	for wish in _wishes:
		var dist := absf(float(wish.pos.x) - _dark_home_x)
		if dist <= best_d:
			best = wish
			best_d = dist
	return best


func _begin_carry(tier: int) -> void:
	_dark_carrying = true
	_carried_tier = tier
	_dark_target = {}
	_darking.set_moving(true)
	var tex_h := float(_tex_wish.get_height())
	var wish_scale := WISH_HEIGHT[tier] / tex_h
	_carried.scale = Vector2(wish_scale, wish_scale)
	_carried.visible = true
	_place_carried()


func _place_carried() -> void:
	_carried.position = _darking.position + Vector2(26.0, -16.0)


func _shoo_darking() -> void:
	_clear_darking()
	_dark_timer = _dark_interval()


func _clear_darking() -> void:
	_dark_target = {}
	_dark_carrying = false
	_darking.visible = false
	_darking.set_moving(false)
	if _carried != null:
		_carried.visible = false


func _end_run() -> void:
	_round_active = false
	_clear_darking()
	_hud.stop_timer()
	var new_high_score := GameState.record_wish_maker_run(_score)
	_result_label.text = _UI.with_high_score_headline(
		"Chaos swallowed the sky!\nScore: %d\nBest: %d\n+%d gold" % [
			_score,
			GameState.wish_maker_best_score,
			GameState.gold_for_score(_score),
		],
		new_high_score
	)
	_UI.set_result_panel_visible(_result_panel, _result_dimmer, true)
	_arena.queue_redraw()


func settle_run() -> void:
	if not _round_active:
		return
	_round_active = false
	GameState.record_wish_maker_run(_score)


func _paint() -> void:
	var rect := play_rect()
	_paint_rope()
	for body in _bodies:
		if not body.falling:
			_paint_body(body)
	for body in _bodies:
		if body.falling:
			_paint_body(body)
	_paint_hole()
	if _hole_flashing():
		_paint_hole_flash()
	_paint_wish_rope(rect)
	_paint_portal()
	for wish in _wishes:
		_paint_wish(wish)
	_paint_order(rect)
	_paint_bars(rect)


func _paint_rope() -> void:
	var x := _rope_x()
	_arena.draw_texture_rect(_tex_rope_v, Rect2(x - 4.0, 0.0, 8.0, size.y), false)


func _paint_hole() -> void:
	var sz := _hole_size()
	_arena.draw_texture_rect(_tex_hole, Rect2(_hole_center() - sz * 0.5, sz), false)


func _paint_hole_flash() -> void:
	var center := _hole_center()
	var sz := _hole_size()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var steps := 28
	for i in steps:
		var angle := TAU * float(i) / float(steps)
		points.append(center + Vector2(cos(angle) * sz.x * 0.5, sin(angle) * sz.y * 0.5))
		colors.append(Color(1, 1, 1, 0.94))
	_arena.draw_polygon(points, colors)


func _paint_body(body: Dictionary) -> void:
	var tex: Texture2D = _tex_kind[int(body.kind)]
	var height := BODY_HEIGHT[int(body.tier)]
	if body.falling:
		_paint_sprite(tex, body.pos, height)
		return
	var knot := _body_knot(body)
	_arena.draw_line(_body_attach(body), knot, WIRE_COLOR, 2.0)
	_paint_sprite(tex, _body_center_from_knot(body, knot), height)


func _paint_wish_rope(rect: Rect2) -> void:
	var y := _wish_rope_y()
	_arena.draw_texture_rect(
		_tex_rope_h,
		Rect2(rect.position.x + 8.0, y - 3.0, rect.size.x - 16.0, 6.0),
		false
	)


func _paint_portal() -> void:
	_paint_sprite(_tex_portal, _portal_center(), 40.0, _portal_flash_color())


func _portal_flash_color() -> Color:
	if _portal_flash <= 0.0:
		return Color.WHITE
	var hot := clampf(_portal_flash / PORTAL_FLASH, 0.0, 1.0)
	return Color(1.0 + hot * 8.0, 1.0 + hot * 8.0, 1.0 + hot * 8.0)


func _paint_wish(wish: Dictionary) -> void:
	var height := WISH_HEIGHT[int(wish.tier)]
	var knot := _wish_knot(wish)
	_arena.draw_line(_wish_attach(wish), knot, WIRE_COLOR, 2.0)
	_paint_sprite(_tex_wish, knot + Vector2(0.0, height * 0.42), height, _wish_flash_color(wish))


func _step_swing(item: Dictionary, travel: Vector2, delta: float) -> void:
	var swing: Vector2 = item.get("swing", Vector2.ZERO)
	var swing_vel: Vector2 = item.get("swing_vel", Vector2.ZERO)
	var target := (-travel * SWING_LAG).limit_length(SWING_LIMIT)
	swing_vel += (target - swing) * SWING_STIFF * delta
	swing_vel *= exp(-SWING_DAMP * delta)
	swing += swing_vel * delta
	item.swing = swing.limit_length(SWING_LIMIT + 4.0)
	item.swing_vel = swing_vel


func _wire_end(attach: Vector2, rest: Vector2, swing: Vector2) -> Vector2:
	var offset := rest + swing
	if offset.length_squared() < 1.0:
		offset = rest
	return attach + offset.normalized() * rest.length()


func _body_attach(body: Dictionary) -> Vector2:
	return Vector2(_rope_x(), float(body.pos.y))


func _body_wire(body: Dictionary) -> Vector2:
	return Vector2(-float(body.get("wire", 18.0)), 0.0)


func _body_knot(body: Dictionary) -> Vector2:
	var swing: Vector2 = body.get("swing", Vector2.ZERO)
	return _wire_end(_body_attach(body), _body_wire(body), swing)


## The wire meets the right edge, which is the top while the hole is down.
func _body_center_from_knot(body: Dictionary, knot: Vector2) -> Vector2:
	var tex: Texture2D = _tex_kind[int(body.kind)]
	var draw_size := _sprite_size(tex, BODY_HEIGHT[int(body.tier)])
	return knot + Vector2(-draw_size.x * 0.5, 0.0)


func _body_visual(body: Dictionary) -> Vector2:
	if body.falling:
		return body.pos
	return _body_center_from_knot(body, _body_knot(body))


func _sprite_size(tex: Texture2D, height: float) -> Vector2:
	if tex == null or tex.get_height() <= 0:
		return Vector2(height, height)
	return tex.get_size() * (height / float(tex.get_height()))


func _wish_attach(wish: Dictionary) -> Vector2:
	return Vector2(float(wish.pos.x), _wish_rope_y())


func _wish_wire(wish: Dictionary) -> Vector2:
	return Vector2(0.0, float(wish.get("wire", 14.0)))


func _wish_knot(wish: Dictionary) -> Vector2:
	var swing: Vector2 = wish.get("swing", Vector2.ZERO)
	return _wire_end(_wish_attach(wish), _wish_wire(wish), swing)


func _wish_visual(wish: Dictionary) -> Vector2:
	var knot := _wish_knot(wish)
	return knot + Vector2(0.0, WISH_HEIGHT[int(wish.tier)] * 0.42)


func _wish_flash_color(wish: Dictionary) -> Color:
	var flash := float(wish.get("flash", 0.0))
	if flash <= 0.0:
		return Color.WHITE
	var hot := clampf(flash / WISH_FLASH, 0.0, 1.0)
	return Color(1.0 + hot * 8.0, 1.0 + hot * 8.0, 1.0 + hot * 8.0)


func _paint_sprite(tex: Texture2D, center: Vector2, height: float, tint := Color.WHITE) -> void:
	if tex == null or tex.get_height() <= 0:
		return
	var art_scale := height / float(tex.get_height())
	var sz := tex.get_size() * art_scale
	_arena.draw_texture_rect(tex, Rect2(center - sz * 0.5, sz), false, tint)


func _paint_order(rect: Rect2) -> void:
	var font := ThemeDB.fallback_font
	var text := _order_text()
	var font_size := 15
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(rect.position.x + 10.0, rect.position.y + 22.0)
	_arena.draw_rect(Rect2(pos.x - 6.0, pos.y - 16.0, width + 12.0, 24.0), Color(0.02, 0.02, 0.06, 0.55))
	_arena.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.96, 0.94, 0.88))


func _order_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i in 3:
		if _need[i] > 0:
			parts.append("%d %s" % [_need[i], KIND_NAME[i]])
	var recipe := "3 of each" if _order_tier == 2 else ", ".join(parts)
	return "%s wish   %s" % [TIER_NAME[_order_tier], recipe]


func _paint_bars(rect: Rect2) -> void:
	var origin := Vector2(rect.position.x + 12.0, rect.position.y + 40.0)
	var colors: Array[Color] = [
		Color(0.95, 0.72, 0.28),
		Color(0.93, 0.9, 0.62),
		Color(0.86, 0.58, 0.48),
	]
	_arena.draw_rect(Rect2(origin + Vector2(-6.0, -4.0), Vector2(96.0, 118.0)), Color(0.02, 0.02, 0.06, 0.45))
	for i in 3:
		_paint_meter(origin + Vector2(0.0, float(i) * 24.0), KIND_NAME[i], _goo[i], colors[i])
	_paint_meter(origin + Vector2(0.0, 72.0), "Chaos", _chaos, Color(0.62, 0.16, 0.32))


func _paint_meter(origin: Vector2, label: String, filled: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	_arena.draw_string(font, origin + Vector2(0.0, 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.9, 0.88, 0.82))
	for tick in BAR_MAX:
		var box := Rect2(origin.x + float(tick) * 8.0, origin.y + 13.0, 6.0, 7.0)
		var on := tick < filled
		_arena.draw_rect(box, color if on else Color(0.25, 0.24, 0.32, 0.9))
