@tool
class_name GatherersStyle
extends BuildingStyle
## Gatherers hut: a round wattle hut under a low cone of wooden shingles.

@export_group("Hut")
@export_range(0.3, 1.2, 0.01) var wall_radius := 0.56
@export_range(0.2, 1.0, 0.01) var wall_height := 0.42
@export_group("Roof")
@export_range(0.0, 0.5, 0.01) var roof_overhang := 0.09
@export_range(0.1, 1.0, 0.01) var roof_height := 0.27
@export var roof_tint := Color(1.0, 0.86, 0.7)
