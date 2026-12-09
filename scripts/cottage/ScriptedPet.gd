class_name ScriptedPet
extends CottagePet
## CottagePet visuals without the wander AI, for screens that drive the pet
## directly (foraging, farming). `position` is the pet's feet.


func _physics_process(_delta: float) -> void:
	pass


## Moves toward `target` at `speed` px/s. Returns true once it's there.
func walk_toward(target: Vector2, speed: float, delta: float) -> bool:
	var to_target := target - position
	var dist := to_target.length()
	var step := speed * delta
	if dist <= step:
		position = target
		return true
	_set_facing(to_target.x)
	position += to_target / dist * step
	_update_shadow(true)
	_play_move_anim()
	return false


func stand() -> void:
	_update_shadow(false)
	_play_idle()


func face(dx: float) -> void:
	_set_facing(dx)
