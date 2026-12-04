@tool
class_name StorageStyle
extends BuildingStyle
## Storage: a plain plank platform on short posts where the clan keeps its
## building materials (WorldStorage stacks the stored goods on its deck).

@export_group("Platform")
@export_range(0.6, 2.5, 0.01) var width := 1.7
@export_range(0.5, 2.0, 0.01) var depth := 1.15
## Top of the deck above the ground.
@export_range(0.05, 0.5, 0.01) var deck_height := 0.15
@export_range(0.015, 0.08, 0.005) var post_radius := 0.035
