class_name PotionCauldronDrain
extends Control
## Drain tubes are unused; the cauldron slides under the requested nozzle instead.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
