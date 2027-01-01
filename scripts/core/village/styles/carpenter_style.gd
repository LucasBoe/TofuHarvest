@tool
class_name CarpenterStyle
extends BuildingStyle
## Carpenter: its shape in carpenter_gen.gd. The carpenters work from here:
## they build everything the lord orders. Never on swamp (Buildings.PLACEABLE).

@export_group("Yard")
@export_range(0.8, 2.0, 0.01) var width := 1.3
@export_range(0.6, 1.6, 0.01) var depth := 1.0
@export_group("Boards")
@export_range(0, 8) var stacked_boards := 5
@export_range(0, 6) var leaning_boards := 3
