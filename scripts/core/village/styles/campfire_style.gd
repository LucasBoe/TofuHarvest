@tool
class_name CampfireStyle
extends BuildingStyle
## Campfire: a ring of stones round a little tipi of branches - a camp out in
## the wild (Buildings.PLACEABLE `wild`; the flames and light are CentralFire's,
## lit once it is built). Goes up stones first, then the branches.

@export_group("Fire")
## The stone ring's radius (to the stones' middles).
@export_range(0.2, 0.8, 0.01) var radius := 0.42
@export_range(5, 16) var stones := 10
## The branches leaning together in the middle, and how long each is.
@export_range(3, 9) var branches := 6
@export_range(0.2, 0.8, 0.01) var branch_length := 0.46
