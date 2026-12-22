@tool
class_name OxStationStyle
extends BuildingStyle
## Ox Carriers (OxStationGen): a thatched byre open to the yard, where the
## ox stands before its hay, and beside it the stand for its cart. The
## driver of the ox cart (OxCarts) works from here.

@export_group("Yard")
@export_range(1.0, 2.2, 0.01) var width := 1.6
@export_range(0.8, 1.8, 0.01) var depth := 1.16
@export_group("Byre")
## The byre's share of the yard's width, and its depth (at the back).
@export_range(0.4, 0.9, 0.01) var byre_width := 0.58
@export_range(0.3, 0.9, 0.01) var byre_depth := 0.5
@export_range(0.3, 0.9, 0.01) var wall_height := 0.5
@export_range(0.4, 1.1, 0.01) var roof_pitch := 0.72
