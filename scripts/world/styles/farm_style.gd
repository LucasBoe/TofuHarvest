@tool
class_name FarmStyle
extends BuildingStyle
## Farm: a barn with dry-stone walls under a big thatched hip roof with an
## open ridge.

@export_group("Barn")
@export_range(1.0, 3.5, 0.05) var width := 2.0
@export_range(0.8, 2.5, 0.05) var depth := 1.3
@export_range(0.3, 1.5, 0.01) var wall_height := 0.7
@export_range(0.0, 1.0, 0.01) var stone_height := 0.34
@export_group("Roof")
@export_range(20.0, 65.0, 1.0) var roof_pitch := 42.0
@export_range(0.0, 0.6, 0.01) var roof_overhang := 0.24
## Share of the roof's height left open at the ridge (0 = closed).
@export_range(0.0, 0.8, 0.01) var open_ridge := 0.32
