@tool
class_name CarpenterStyle
extends BuildingStyle
## Carpenter: a small plank workshop under a steep shingled gable, its long
## front open onto the yard - a workbench out front, sawn boards stacked
## beside it and leaning on the wall. The carpenters work from here: they
## build everything the lord orders. Never on swamp (Buildings.PLACEABLE).

@export_group("Yard")
@export_range(0.8, 2.0, 0.01) var width := 1.3
@export_range(0.6, 1.6, 0.01) var depth := 1.0
@export_group("Shop")
## The shop's share of the yard's width, and its depth (at the back).
@export_range(0.4, 1.0, 0.01) var shop_width := 0.78
@export_range(0.3, 0.9, 0.01) var shop_depth := 0.5
@export_range(0.25, 0.8, 0.01) var wall_height := 0.42
@export_range(0.4, 1.1, 0.01) var roof_pitch := 0.8
@export var roof_tint := Color(0.92, 0.86, 0.8)
@export_group("Boards")
@export_range(0, 8) var stacked_boards := 5
@export_range(0, 6) var leaning_boards := 3
