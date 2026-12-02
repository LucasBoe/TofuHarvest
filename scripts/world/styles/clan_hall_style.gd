@tool
class_name ClanHallStyle
extends BuildingStyle
## Clan hall: an L of a long main wing at the back and a side wing reaching
## forward on the right, on a stone platform, around the yard with the fire.

@export_group("Main wing")
@export_range(1.5, 4.0, 0.05) var main_length := 2.85
@export_range(0.8, 2.5, 0.05) var main_depth := 1.45
@export_range(0.4, 2.0, 0.02) var main_wall_height := 1.1
@export_group("Side wing")
@export_range(0.6, 2.0, 0.05) var wing_width := 1.05
@export_range(0.5, 2.5, 0.05) var wing_length := 1.35
@export_range(0.4, 2.0, 0.02) var wing_wall_height := 0.98
@export_group("Platform")
@export_range(0.0, 0.6, 0.01) var platform_height := 0.26
@export_range(0.0, 0.5, 0.01) var platform_margin := 0.16
@export_group("Roof")
@export_range(25.0, 70.0, 1.0) var roof_pitch := 47.0
@export_range(0.0, 0.6, 0.01) var roof_overhang := 0.22
@export_range(0.0, 1.5, 0.01) var horn_length := 0.62
@export var roof_tint := Color(0.6, 0.76, 1.0)
