@tool
class_name WoodcampStyle
extends BuildingStyle
## Woodcamp: an open shed of rough boards under one long sloping roof.

@export_group("Shed")
@export_range(0.8, 2.5, 0.05) var width := 1.35
@export_range(0.5, 1.6, 0.02) var depth := 0.82
@export_range(0.5, 1.6, 0.01) var back_height := 0.95
@export_range(0.3, 1.2, 0.01) var front_height := 0.6
@export_range(0, 8) var loose_boards := 3
