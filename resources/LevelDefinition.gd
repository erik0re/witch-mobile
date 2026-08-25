class_name LevelDefinition
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var location_id: String = ""
@export var challenge_index: int = 1
@export var scene_path: String = ""
@export var gold_reward: int = 50
@export var obstacle_goal: int = 0
@export var scroll_goal: int = 0
@export var score_goal: int = 0
@export var spell_seeker_config: SpellSeekerConfig
@export var broom_config: BroomConfig
@export var wolf_chase_config: WolfChaseConfig
@export var lava_config: LavaConfig
@export var potion_pipes_config: PotionPipesConfig
