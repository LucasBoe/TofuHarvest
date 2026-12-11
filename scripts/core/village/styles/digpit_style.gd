@tool
class_name DigpitStyle
extends BuildingStyle
## Digpit: a round hole dug into the ground (the terrain is cut away there).

@export_group("Pit")
@export_range(0.3, 1.2, 0.01) var radius := 0.64
@export_range(0.15, 1.0, 0.01) var depth := 0.46
@export_range(8, 40) var sides := 20
## A step half way down along the back half.
@export var ledge := true
