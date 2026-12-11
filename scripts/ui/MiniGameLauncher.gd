class_name MiniGameLauncher
extends RefCounted
## Starts a mini game from the Adventure list straight into play, with fixed
## settings (there are no setup screens).

const LAVA_SCENE := "res://scenes/levels/whispering_woods_01.tscn"
const WOLF_CHASE_SCENE := "res://scenes/levels/forest_wolf_chase.tscn"
const BROOM_SCENE := "res://scenes/levels/broom_flight.tscn"
const BROOM_BASE_CONFIG := "res://data/broom_configs/broom_01.tres"
const WITCHY_WINGS_SCENE := "res://scenes/levels/witchy_wings.tscn"
const POTION_PIPES_SCENE := "res://scenes/levels/potion_pipes.tscn"
const SPELL_SEEKER_LEVEL := "res://data/levels/spell_seeker_prime.tres"


## `challenge` is a card from the mini_games location.
static func start(challenge: LevelDefinition) -> void:
	GameState.current_location = LevelRegistry.get_location("mini_games")
	var level: LevelDefinition
	match challenge.id:
		"whispering_woods_01":
			level = _lava_level()
		"forest_wolf_chase":
			level = _wolf_chase_level()
		"broom_flight":
			level = _broom_level()
		"spell_seeker":
			level = load(SPELL_SEEKER_LEVEL) as LevelDefinition
		"witchy_wings":
			GameState.witchy_wings_cloud_ride_layer = true
			level = _endless_level("witchy_wings_endless", "Witchy Wings", WITCHY_WINGS_SCENE)
		"potion_pipes":
			level = _endless_level("potion_pipes_run", "Potion Pipes", POTION_PIPES_SCENE)
			level.potion_pipes_config = PotionPipesConfig.new()
			level.potion_pipes_config.starting_level = 1
		_:
			level = challenge
	SceneManager.go_to_level(level)


## 5 orbs (4 signs + spirit orb), normal pour, normal drain.
static func _lava_level() -> LevelDefinition:
	var config := LavaConfig.new()
	config.endless_mode = true
	config.gem_type_count = 5
	config.pour_ticks_per_move = 15
	config.pour_interval = 0.38
	config.drain_interval = 0.08
	var level := _endless_level("lava_endless", "Lava Descent", LAVA_SCENE)
	level.lava_config = config
	return level


## 5 signs, brambles and mushrooms, wolf appears after 4 turns.
static func _wolf_chase_level() -> LevelDefinition:
	var config := WolfChaseConfig.new()
	config.endless_mode = true
	config.gem_type_count = 5
	config.mushrooms_enabled = true
	config.brambles_enabled = true
	config.gem_refill_enabled = false
	config.wolf_spawn_turn = 4
	config.endless_initial_width = 24
	config.endless_extend_chunk = 12
	var level := _endless_level("forest_wolf_chase_endless", "Wolf Chase", WOLF_CHASE_SCENE)
	level.wolf_chase_config = config
	return level


## Every obstacle type on.
static func _broom_level() -> LevelDefinition:
	var config := BroomConfig.new()
	var base := load(BROOM_BASE_CONFIG) as BroomConfig
	if base != null:
		config.gravity = base.gravity
		config.flap_velocity = base.flap_velocity
		config.max_fall_speed = base.max_fall_speed
		config.forward_speed = base.forward_speed
	config.endless_mode = true
	config.endless_initial_obstacles = 12
	config.endless_extend_chunk = 6
	config.gap_obstacles_enabled = true
	config.ceiling_obstacles_enabled = true
	config.tall_obstacles_enabled = true
	var level := _endless_level("broom_flight_endless", "Broom Flight", BROOM_SCENE)
	level.broom_config = config
	return level


static func _endless_level(id: String, display_name: String, scene_path: String) -> LevelDefinition:
	var level := LevelDefinition.new()
	level.id = id
	level.display_name = display_name
	level.location_id = "mini_games"
	level.scene_path = scene_path
	level.gold_reward = 0
	return level
