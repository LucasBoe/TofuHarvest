@tool
class_name FishersStyle
extends BuildingStyle
## Fishers hut: a long open shed under a curved thatch roof on a pier over
## the water.

@export_group("Pier")
@export_range(1.0, 4.0, 0.05) var length := 2.1
@export_range(0.8, 3.0, 0.05) var pier_length := 1.42
@export_range(0.0, 0.5, 0.01) var deck_height := 0.16
@export_group("Shed")
@export_range(0.4, 1.5, 0.01) var shed_depth := 0.72
@export_range(0.2, 1.2, 0.01) var post_height := 0.48
@export_range(0.1, 0.8, 0.01) var roof_rise := 0.34
@export_group("Water")
@export_range(0.3, 2.5, 0.05) var pool_size := 1.0
