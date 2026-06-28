class_name LocationDefinition
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var map_position: Vector2 = Vector2.ZERO
@export var icon_path: String = ""
@export var challenges: Array[LevelDefinition] = []
@export var completion_bonus_gold: int = 200
