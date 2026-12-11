@tool
class_name FoodStorageStyle
extends BuildingStyle
## Round food room on the same short-post plank platform as material storage.

@export_group("Platform")
@export_range(0.6, 1.5, 0.01) var radius := 0.92
@export_range(0.1, 0.5, 0.01) var deck_height := 0.24
@export_range(0.02, 0.08, 0.005) var post_radius := 0.035
@export_group("Room")
@export_range(0.4, 1.0, 0.01) var wall_radius := 0.64
@export_range(0.3, 1.2, 0.01) var wall_height := 0.65
@export_range(0.2, 0.8, 0.01) var roof_height := 0.42
