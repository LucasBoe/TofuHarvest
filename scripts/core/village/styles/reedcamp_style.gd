@tool
class_name ReedcampStyle
extends BuildingStyle
## Reedcamp: an open thatched shelter on a low deck over a reedy pool.

@export_group("Shelter")
@export_range(0.6, 2.5, 0.01) var width := 1.15
@export_range(0.5, 2.0, 0.01) var depth := 0.8
@export_range(0.0, 0.6, 0.01) var deck_height := 0.16
@export_range(0.2, 1.2, 0.01) var post_height := 0.4
@export_group("Roof")
@export_range(10.0, 70.0, 1.0) var roof_pitch := 28.0
@export_range(0.0, 0.6, 0.01) var roof_overhang := 0.3
@export_range(0.0, 1.5, 0.01) var horn_length := 0.45
@export_group("Pool")
@export_range(0.3, 2.0, 0.01) var pool_size := 1.0
