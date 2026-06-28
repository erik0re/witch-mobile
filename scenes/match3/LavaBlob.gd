class_name LavaBlob
extends RefCounted

## Single lava unit in the pit grid. Extend with heat, viscosity, etc. as needed.

var cell: Vector2i = Vector2i.ZERO
var density: float = 1.0
var heat: float = 1.0
var viscosity: float = 1.0


func duplicate_blob() -> LavaBlob:
	var copy := LavaBlob.new()
	copy.cell = cell
	copy.density = density
	copy.heat = heat
	copy.viscosity = viscosity
	return copy
