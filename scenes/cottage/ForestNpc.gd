class_name ForestNpc
extends Node2D

## Layered human NPC. Uses NavigationAgent2D when a forest navmesh exists,
## with ForestTileCollision as a safety slide so trunks still feel solid.

const SPRITE_HEIGHT_PX := 28.0
const WANDER_SPEED := 34.0
const WANDER_RADIUS := 36.0
const IDLE_MIN := 2.0
const IDLE_MAX := 4.5
const WALK_STOP_DIST := 2.5
const PATH_DESIRED_DISTANCE := 6.0
const TARGET_DESIRED_DISTANCE := 8.0
const STUCK_FRAMES_BEFORE_REPATH := 18
const VISIT_ARRIVE_SLOP := 48.0
## Long visits only pathfind this far ahead so Godot won't route along the
## map edge around a forest the global target can't reach yet.
const VISIT_LOOKAHEAD_PX := 96.0
const VISIT_WAYPOINT_REACH_PX := 28.0
## Drop a nav waypoint if it aims more sideways/backward than toward the goal.
const VISIT_PATH_MIN_DOT := 0.15

const SPEECH_BUBBLE_SCRIPT := preload("res://scripts/cottage/NpcSpeechBubble.gd")

@export var speaker_name := "NPC"
@export var talk_line := "Hi!"
@export var appearance_seed := 0
## When >= 0, locks bangs/hair to this HUMAN_HAIR_LABELS index (ignores seed roll).
@export var forced_hair_style: int = -1

enum VisitPhase { NONE, TO_SHOP, BROWSING, LEAVING }

var _feet_shadow: GroundShadow2D
var _character: LayeredCharacterSprite
var _appearance: CharacterAppearance
var _portrait: ImageTexture
var _speech_bubble: NpcSpeechBubble
var _talk_prompt_visible := false
var _agent: NavigationAgent2D
var _home := Vector2.ZERO
var _target := Vector2.ZERO
var _moving := false
var _idle_timer := 0.0
var _human_pose := CharacterPartCatalog.FACING_HUMAN_FRONT
var _map_size_tiles := Vector2i(20, 24)
var _tile_size := 16
var _wander_enabled := true
var _wander_radius := WANDER_RADIUS
var _home_configured := false
var _visit_phase: VisitPhase = VisitPhase.NONE
var _visit_shop := Vector2.ZERO
var _visit_exit := Vector2.ZERO
var _browse_left := 0.0
var _stuck_frames := 0
var _nav_focus := Vector2.ZERO
var _schedule: Array = []
var _schedule_action := ""
var _schedule_key := "" ## distinguishes stand/home slots with different offsets
var _schedule_hold := false ## true = stay put after arriving (stand/home)
var _schedule_bound := false
var _schedule_move_delay := 0.0
var _schedule_pending_target := Vector2.ZERO
var _schedule_has_pending := false
const SCHEDULE_ARRIVE_PX := 18.0
## Min distance between idle/stand spots so NPCs don't stack on the same point.
const IDLE_OCCUPY_PX := 14.0


func _ready() -> void:
	## Feet at position — whole NPC sorts as one unit with world props.
	y_sort_enabled = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_refresh_map_bounds()
	_ensure_nav_agent()
	_build_visual()
	_setup_speech_bubble()
	_portrait = _make_portrait_texture()
	_idle_timer = randf_range(IDLE_MIN * 0.4, IDLE_MAX)
	call_deferred("_capture_home")
	set_physics_process(true)


func _exit_tree() -> void:
	if _schedule_bound and GameClock.minute_changed.is_connected(_on_clock_minute):
		GameClock.minute_changed.disconnect(_on_clock_minute)
	_schedule_bound = false


func _ensure_nav_agent() -> void:
	if _agent != null:
		return
	_agent = NavigationAgent2D.new()
	_agent.name = "NavigationAgent2D"
	_agent.path_desired_distance = PATH_DESIRED_DISTANCE
	_agent.target_desired_distance = TARGET_DESIRED_DISTANCE
	_agent.radius = 5.0
	_agent.neighbor_distance = 24.0
	_agent.max_neighbors = 4
	_agent.time_horizon_agents = 0.5
	_agent.avoidance_enabled = false
	_agent.debug_enabled = false
	add_child(_agent)


func _capture_home() -> void:
	_refresh_map_bounds()
	if _home_configured or _visit_phase != VisitPhase.NONE:
		return
	_home = position


func configure_local_home(home: Vector2, radius_px: float) -> void:
	_home = home
	_wander_radius = maxf(radius_px, 20.0)
	_home_configured = true
	_visit_phase = VisitPhase.NONE
	_refresh_map_bounds()


## slots: see NpcSchedule. Applied against GameClock (device local time).
func set_daily_schedule(slots: Array) -> void:
	_schedule = slots.duplicate(true)
	_bind_schedule_clock()
	_apply_schedule_for_now(true)


func _bind_schedule_clock() -> void:
	if _schedule_bound:
		return
	if not GameClock.minute_changed.is_connected(_on_clock_minute):
		GameClock.minute_changed.connect(_on_clock_minute)
	_schedule_bound = true


func _on_clock_minute(_hour: int, _minute: int, _mod: int) -> void:
	if _visit_phase != VisitPhase.NONE:
		return
	_apply_schedule_for_now(false)


func _apply_schedule_for_now(snap: bool) -> void:
	if _schedule.is_empty() or _visit_phase != VisitPhase.NONE:
		return
	var slot := NpcSchedule.active_slot(_schedule, GameClock.minute_of_day())
	if slot.is_empty():
		return
	if bool(slot.get("fire_once", false)):
		var tid := str(slot.get("trigger_id", ""))
		if not tid.is_empty():
			GameClock.try_fire_daily(tid)
	var action := str(slot.get("action", "wander"))
	var offset: Vector2 = slot.get("offset", Vector2.ZERO) as Vector2
	var key := "%s|%s|%.1f,%.1f" % [str(slot.get("start", "")), action, offset.x, offset.y]
	if key == _schedule_key and not snap:
		return
	_schedule_key = key
	_schedule_action = action
	match action:
		"stand", "home":
			_schedule_hold = true
			_wander_enabled = true
			var target := _resolve_unoccupied_idle(_clamp_point(_home + offset))
			_schedule_has_pending = false
			_schedule_move_delay = 0.0
			if snap or position.distance_to(target) <= SCHEDULE_ARRIVE_PX:
				position = target
				_stop_walk()
				_idle_timer = 99999.0
			else:
				## Stagger so a shared clock tick doesn't march everyone in sync.
				_schedule_pending_target = target
				_schedule_has_pending = true
				_schedule_move_delay = randf_range(0.15, 2.2)
		_:
			## wander
			_schedule_hold = false
			_wander_enabled = true
			_schedule_has_pending = false
			_schedule_move_delay = 0.0
			if snap and not _moving:
				_idle_timer = randf_range(IDLE_MIN * 0.3, IDLE_MAX * 0.6)


func begin_out_of_town_visit(shop_stand: Vector2, exit_pos: Vector2, browse_seconds: float) -> void:
	_visit_shop = shop_stand
	_visit_exit = exit_pos
	_browse_left = browse_seconds
	_visit_phase = VisitPhase.TO_SHOP
	_home = shop_stand
	_wander_radius = 28.0
	_home_configured = true
	_refresh_map_bounds()
	_start_move_to(shop_stand + Vector2(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0)))


func get_speaker_name() -> String:
	return speaker_name


func get_talk_line() -> String:
	return talk_line


func get_portrait_texture() -> Texture2D:
	return _portrait


func get_talk_daily_id() -> String:
	var key := speaker_name.strip_edges().to_lower().replace(" ", "_")
	if key.is_empty():
		key = "npc"
	if appearance_seed != 0:
		return "talk_npc_%s_%d" % [key, appearance_seed]
	return "talk_npc_%s" % key


func mark_talked_today() -> void:
	GameClock.try_fire_daily(get_talk_daily_id())


func has_talked_today() -> bool:
	return GameClock.has_fired_daily(get_talk_daily_id())


func set_talk_prompt_visible(show_prompt: bool) -> void:
	_talk_prompt_visible = show_prompt
	if _speech_bubble != null:
		_speech_bubble.visible = show_prompt
		## Already chatted today → keep the hover bubble, but fade it.
		_speech_bubble.modulate.a = 0.5 if show_prompt and has_talked_today() else 1.0


func is_talk_prompt_visible() -> bool:
	return _talk_prompt_visible


func body_hit_rect_global() -> Rect2:
	## Feet at origin; sprite stands above.
	return Rect2(global_position + Vector2(-9, -SPRITE_HEIGHT_PX - 2.0), Vector2(18, SPRITE_HEIGHT_PX + 6.0))


func talk_hit_rect_global() -> Rect2:
	var body := body_hit_rect_global()
	if _speech_bubble != null and _speech_bubble.visible:
		return body.merge(_speech_bubble.hit_rect_global())
	return body


func _setup_speech_bubble() -> void:
	_speech_bubble = SPEECH_BUBBLE_SCRIPT.new() as NpcSpeechBubble
	_speech_bubble.name = "SpeechBubble"
	add_child(_speech_bubble)
	_speech_bubble.set_anchor_y(-SPRITE_HEIGHT_PX - 6.0)
	## Sit right of the head so the left-facing tip points at them.
	_speech_bubble.position.x = 10.0
	_speech_bubble.visible = false


func set_wander_enabled(enabled: bool) -> void:
	_wander_enabled = enabled
	if not enabled and _moving:
		_stop_walk()


func _build_visual() -> void:
	_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")

	## Shared player pipeline: LayeredCharacterSprite + baked face/scalp anchors.
	CharacterPartCatalog.reload_anchor_store()
	CharacterPartCatalog.use_face_anchors = true
	_appearance = make_appearance_from_seed(
		appearance_seed if appearance_seed != 0 else hash(speaker_name),
		forced_hair_style,
	)
	_character = LayeredCharacterSprite.new()
	_character.name = "LayeredCharacterSprite"
	add_child(_character)
	_character.setup(_appearance)
	_character.set_sprite_height(SPRITE_HEIGHT_PX)
	_character.set_walk_speed_scale(0.7)
	_character.set_ground_shadow_enabled(false)
	_character.set_human_state(_human_pose, "idle")
	_character.set_walking(false)
	_update_feet_shadow(false)


static func make_appearance_from_seed(seed_value: int, hair_style_override: int = -1) -> CharacterAppearance:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value if seed_value != 0 else 1
	var appearance := CharacterAppearance.defaults()
	appearance.art_style = CharacterAppearance.ART_STYLE_HUMAN
	## Spread looks across the palette so villagers don't clone each other.
	appearance.set_index("skin_color", CharacterColorPalettes.random_npc_skin_color_index(rng))
	appearance.set_index("hair_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("eye_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	var hair_style := rng.randi_range(0, maxi(0, CharacterPartCatalog.HUMAN_HAIR_STYLE_COUNT - 1))
	if hair_style_override >= 0:
		hair_style = clampi(hair_style_override, 0, CharacterPartCatalog.HUMAN_HAIR_STYLE_COUNT - 1)
	appearance.set_index("bangs", hair_style)
	appearance.set_index("top", rng.randi())
	appearance.set_index("top_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("bottoms", rng.randi())
	appearance.set_index("bottoms_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	appearance.set_index("shoes_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	if rng.randf() < 0.35:
		appearance.set_index("hair_highlights", 1)
		appearance.set_index("hair_highlight_color", rng.randi_range(0, CharacterColorPalettes.COLOR_COUNT - 1))
	return appearance


func _physics_process(delta: float) -> void:
	if not _wander_enabled or _character == null:
		return
	if _schedule_has_pending:
		_schedule_move_delay -= delta
		if _schedule_move_delay <= 0.0:
			_schedule_has_pending = false
			_start_move_to(_schedule_pending_target)
		else:
			_update_feet_shadow(false)
			return
	if _visit_phase == VisitPhase.BROWSING:
		_browse_left -= delta
		_update_feet_shadow(false)
		if _browse_left <= 0.0:
			_visit_phase = VisitPhase.LEAVING
			_start_move_to(_visit_exit)
		elif not _moving:
			_idle_timer -= delta
			if _idle_timer <= 0.0:
				_pick_wander_target()
		if _moving:
			_advance_move(delta)
		return
	if _moving:
		_advance_move(delta)
		return

	if _schedule_hold:
		_update_feet_shadow(false)
		return

	_idle_timer -= delta
	if _idle_timer > 0.0:
		_update_feet_shadow(false)
		return
	_pick_wander_target()


func _start_move_to(world_pos: Vector2) -> void:
	_target = _clamp_point(world_pos)
	_moving = true
	_stuck_frames = 0
	_ensure_nav_agent()
	_retarget_nav_focus(true)
	if _character != null:
		_character.set_walking(true)
		_apply_walk_direction(_target - position)
	_update_feet_shadow(true)


func _is_long_visit_travel() -> bool:
	return _visit_phase == VisitPhase.TO_SHOP or _visit_phase == VisitPhase.LEAVING


func _retarget_nav_focus(force: bool = false) -> void:
	## Locals path to the real target. Visitors use a short look-ahead toward
	## the shop/exit so the agent never plans a map-edge detour around the forest.
	var focus := _target
	if _is_long_visit_travel():
		var to_goal := _target - position
		var dist := to_goal.length()
		if dist > VISIT_LOOKAHEAD_PX:
			focus = position + to_goal * (VISIT_LOOKAHEAD_PX / dist)
		focus = _clamp_point(focus)
	if not force and focus.distance_squared_to(_nav_focus) < 16.0:
		return
	_nav_focus = focus
	if _agent != null:
		_agent.target_position = _nav_focus


func _advance_move(delta: float) -> void:
	var map_root := get_parent() as Node2D
	if _is_long_visit_travel() and position.distance_to(_nav_focus) <= VISIT_WAYPOINT_REACH_PX:
		_retarget_nav_focus(true)
	var follow := _resolve_follow_point()
	var to_follow := follow - position
	var dist := to_follow.length()
	if _has_arrived(dist, follow):
		if not ForestTileCollision.is_blocked(map_root, _target):
			position = _target
		_on_arrived()
		return
	var step := to_follow.normalized() * WANDER_SPEED * delta
	if step.length() > dist:
		step = to_follow
	var next := ForestTileCollision.resolve_move(map_root, position, step)
	if next.distance_squared_to(position) < 0.01:
		_stuck_frames += 1
		if _stuck_frames >= STUCK_FRAMES_BEFORE_REPATH:
			_recover_stuck()
		_update_feet_shadow(true)
		return
	_stuck_frames = 0
	position = next
	_clamp_to_map()
	_apply_walk_direction(to_follow)
	_update_feet_shadow(true)


func _resolve_follow_point() -> Vector2:
	var toward_goal := _target - position
	if toward_goal.length_squared() < 0.0001:
		return _target
	## Locals stay in the yard — nav will route around the house and walk them out.
	if _should_stay_in_yard():
		return _target
	var goal_dir := toward_goal.normalized()
	if _agent == null or not _agent.is_inside_tree():
		return _target
	## Empty / unfinished map (bake pending): walk straight until nav is ready.
	if NavigationServer2D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return _target
	if _agent.is_navigation_finished():
		if _is_long_visit_travel():
			_retarget_nav_focus(true)
		return _nav_focus if _is_long_visit_travel() else _target
	var next_pos := _agent.get_next_path_position()
	if _is_long_visit_travel():
		var to_next := next_pos - position
		if to_next.length_squared() > 0.0001 and to_next.normalized().dot(goal_dir) < VISIT_PATH_MIN_DOT:
			## Path peeled off along the edge — keep pressing toward the shop.
			return position + goal_dir * minf(VISIT_LOOKAHEAD_PX * 0.5, toward_goal.length())
	return next_pos


func _has_arrived(dist_to_follow: float, follow: Vector2) -> bool:
	var dist_goal := position.distance_to(_target)
	if dist_goal <= WALK_STOP_DIST:
		return true
	if not _is_long_visit_travel():
		if _agent != null and _agent.is_navigation_finished() and dist_goal <= TARGET_DESIRED_DISTANCE:
			return true
		if dist_to_follow <= WALK_STOP_DIST and follow.distance_to(_target) <= TARGET_DESIRED_DISTANCE:
			return true
		return false
	## Visitors only finish when actually near the shop/exit — never at a
	## mid-route "closest nav point" on the east edge.
	if dist_goal <= VISIT_ARRIVE_SLOP and (
		_agent == null
		or _agent.is_navigation_finished()
		or dist_goal <= TARGET_DESIRED_DISTANCE
	):
		return true
	return false


func _recover_stuck() -> void:
	## Don't "arrive" into a tree — repath and nudge sideways around the blocker.
	_stuck_frames = 0
	var map_root := get_parent() as Node2D
	var toward := _target - position
	if toward.length_squared() < 0.0001:
		toward = Vector2.LEFT
	var side := Vector2(-toward.y, toward.x).normalized()
	for dir in [side, -side, toward.normalized()]:
		var nudged := ForestTileCollision.resolve_move(map_root, position, dir * 8.0)
		if nudged.distance_squared_to(position) > 1.0:
			position = nudged
			break
	_retarget_nav_focus(true)


func _on_arrived() -> void:
	match _visit_phase:
		VisitPhase.TO_SHOP:
			_visit_phase = VisitPhase.BROWSING
			_home = _visit_shop
			_stop_walk()
		VisitPhase.LEAVING:
			queue_free()
		_:
			_stop_walk()
			if _schedule_hold:
				_idle_timer = 99999.0


func _stop_walk() -> void:
	_moving = false
	_stuck_frames = 0
	_idle_timer = randf_range(IDLE_MIN, IDLE_MAX)
	if _character != null:
		_character.set_walking(false)
		_character.set_human_state(_human_pose, "idle")
	_update_feet_shadow(false)


func _pick_wander_target() -> void:
	var map_root := get_parent() as Node2D
	for _attempt in range(12):
		var angle := randf() * TAU
		var dist := randf_range(10.0, _wander_radius)
		var candidate := _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)
		if ForestTileCollision.is_blocked(map_root, candidate):
			continue
		if _idle_spot_taken(candidate):
			continue
		_start_move_to(candidate)
		return
	_target = position
	_stop_walk()


## Point another NPC is occupying or currently heading toward.
func _npc_claim_point(npc: ForestNpc) -> Vector2:
	if npc._schedule_has_pending:
		return npc._schedule_pending_target
	if npc._moving:
		return npc._target
	return npc.position


func _idle_spot_taken(point: Vector2) -> bool:
	var parent := get_parent()
	if parent == null:
		return false
	for child in parent.get_children():
		if child == self or not (child is ForestNpc):
			continue
		var other := child as ForestNpc
		if point.distance_to(_npc_claim_point(other)) < IDLE_OCCUPY_PX:
			return true
	return false


## Prefer the scheduled idle spot; if taken, fan out around it, then the yard.
func _resolve_unoccupied_idle(preferred: Vector2) -> Vector2:
	var map_root := get_parent() as Node2D
	if not _idle_spot_taken(preferred):
		if map_root == null or not ForestTileCollision.is_blocked(map_root, preferred):
			return preferred
	for radius in [16.0, 24.0, 32.0, 40.0]:
		var base_angle := randf() * TAU
		for i in 8:
			var ang := base_angle + TAU * float(i) / 8.0
			var candidate := _clamp_point(
				preferred + Vector2(cos(ang), sin(ang)) * radius
			)
			if _idle_spot_taken(candidate):
				continue
			if map_root != null and ForestTileCollision.is_blocked(map_root, candidate):
				continue
			return candidate
	for _attempt in 12:
		var angle := randf() * TAU
		var dist := randf_range(10.0, _wander_radius)
		var candidate := _clamp_point(_home + Vector2(cos(angle), sin(angle)) * dist)
		if _idle_spot_taken(candidate):
			continue
		if map_root != null and ForestTileCollision.is_blocked(map_root, candidate):
			continue
		return candidate
	return preferred


func _apply_walk_direction(direction: Vector2) -> void:
	if direction.length_squared() < 0.0001:
		return
	## NPCs walk on waypoints (no joystick jitter), so dominant axis is enough.
	var horizontal := absf(direction.x) > absf(direction.y)
	var state := CharacterPartCatalog.human_walk_state(direction, horizontal)
	_human_pose = state["pose"]
	_character.set_human_state(_human_pose, state["stride"])


func _refresh_map_bounds() -> void:
	var clearing := get_parent()
	if clearing == null:
		return
	if clearing.has_method("get_map_size_tiles"):
		_map_size_tiles = clearing.get_map_size_tiles()
	if clearing.has_method("get_tile_size"):
		_tile_size = int(clearing.get_tile_size())


func _clamp_to_map() -> void:
	position = _clamp_point(position)


func _should_stay_in_yard() -> bool:
	return _home_configured and not _is_long_visit_travel()


func _clamp_point(point: Vector2) -> Vector2:
	var map_w := float(_map_size_tiles.x * _tile_size)
	var map_h := float(_map_size_tiles.y * _tile_size)
	var margin := 10.0
	point.x = clampf(point.x, margin, map_w - margin)
	point.y = clampf(point.y, margin, map_h - margin)
	if _should_stay_in_yard():
		var offset := point - _home
		var max_r := _wander_radius
		if offset.length_squared() > max_r * max_r and max_r > 0.0:
			point = _home + offset.normalized() * max_r
	return point


func _update_feet_shadow(walking: bool) -> void:
	if _feet_shadow == null:
		_feet_shadow = GroundShadow2D.ensure_child(self, "FeetShadow")
	if _feet_shadow == null:
		return
	var frame := 0
	if walking and _character != null and _character.has_method("get_walk_frame"):
		frame = int(_character.get_walk_frame())
	var size := GroundShadow2D.human_size(SPRITE_HEIGHT_PX, walking, frame)
	var alpha := GroundShadow2D.walk_alpha() if walking else GroundShadow2D.idle_alpha()
	_feet_shadow.apply_size(size, alpha)


func _make_portrait_texture() -> ImageTexture:
	var size := 64
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.45, 0.55, 0.42, 1.0))
	if _appearance == null:
		return ImageTexture.create_from_image(out)
	var skin := CharacterColorPalettes.skin_color(_appearance.skin_color_index)
	var hair := CharacterColorPalettes.hair_color(_appearance.hair_color_index)
	var cx := int(size / 2.0)
	var cy := int(size / 2.0) + 4
	## Hair dome.
	_fill_circle(out, cx, cy - 6, 22, hair)
	## Face.
	_fill_circle(out, cx, cy + 2, 16, skin)
	return ImageTexture.create_from_image(out)


func _fill_circle(image: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	var r2 := radius * radius
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= r2:
				image.set_pixel(x, y, color)
