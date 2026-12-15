@tool
class_name LandSettings
extends Resource
## All tunables for the world generator.
## Distances are in world units unless noted as "cells" (multiples of cell_size).

@export var world_seed: int = 60094

@export_group("Layout")
## Target spacing between cell centers. Every cell ends up with roughly
## cell_size^2 * sqrt(3)/2 area.
@export_range(2.0, 20.0, 0.1) var cell_size: float = 9.8
## Radius of the playable area, in cells.
@export_range(3.0, 40.0, 0.5) var map_radius: float = 7.5
## How much the outer border wobbles (fraction of map_radius).
@export_range(0.0, 0.5, 0.01) var boundary_wobble: float = 0.16
## Width of the cliff ring around the playable area, in cells.
@export_range(0.0, 6.0, 0.5) var rim_width: float = 3.0

@export_group("Cell Shape")
enum SeedPattern { HEX_JITTER, POISSON }
## Where the Voronoi seeds start. Poisson gives the most natural, uneven tiling.
@export var seed_pattern: SeedPattern = SeedPattern.POISSON
## Random offset of seed points away from the hex lattice (fraction of cell_size).
## Only used by HEX_JITTER.
@export_range(0.0, 1.0, 0.01) var jitter: float = 1.0
## Lloyd relaxation passes. More = rounder cells (and more hex-like).
@export_range(0, 10) var relax_iterations: int = 2
## How far each relaxation pass moves a site toward its cell centroid.
@export_range(0.0, 1.0, 0.01) var relax_strength: float = 0.9
## Power-diagram passes that pull every cell toward the same area,
## independent of its shape. This is what keeps sizes consistent.
@export_range(0, 40) var area_equalize_iterations: int = 30
## Perpendicular wobble of shared cell edges (fraction of edge length).
@export_range(0.0, 0.3, 0.005) var edge_noise: float = 0.11
## Number of segments each edge is split into for the wobble.
@export_range(1, 8) var edge_subdivisions: int = 4

@export_group("Grid Overlay")
## Width of the grid lines (two neighboring cells' lines touch).
@export_range(0.02, 1.0, 0.01) var grid_line_width: float = 0.16
## Distance of each cell's outline from the shared border, so the outlines of
## neighbors never touch. The hovered / selected cell expands to the border.
@export_range(0.0, 2.0, 0.01) var grid_cell_gap: float = 0.45
## Corner radius of the cell shapes.
@export_range(0.0, 3.0, 0.05) var corner_radius: float = 1.65

@export_group("Landscape")
## Height of the large rolling hills (world units).
@export_range(0.0, 10.0, 0.05) var terrain_amplitude: float = 3.2
## Feature size of the large hills (per cell).
@export_range(0.005, 0.5, 0.005) var terrain_frequency: float = 0.07
## Small soft mounds on top of the hills.
@export_range(0.0, 4.0, 0.05) var hill_bumps: float = 0.9
## How much the land rises from the center toward the edge (bowl shape).
@export_range(0.0, 10.0, 0.05) var basin_lift: float = 1.5
## Water surface: everything below fills with ponds and lakes.
@export_range(-6.0, 4.0, 0.05) var water_level: float = -1.7
## Height of the hills ringing the playable area.
@export_range(0.0, 30.0, 0.1) var rim_height: float = 4.0
## Radius of a central hollow, in cells. 0 disables it.
@export_range(0.0, 6.0, 0.1) var crater_radius: float = 0.0
## Depth of the central hollow.
@export_range(0.0, 6.0, 0.05) var crater_depth: float = 1.8
## Spacing of the terrain mesh vertices (relative to a 6-unit cell).
@export_range(0.25, 4.0, 0.05) var terrain_resolution: float = 0.6

@export_group("Rivers")
## Number of river sources to try before laying out the grid.
@export_range(0, 8) var river_count: int = 4
@export_range(0.2, 6.0, 0.05) var river_width: float = 0.5
## How deep the river bed is carved into the terrain.
@export_range(0.05, 3.0, 0.05) var river_depth: float = 0.6
## How much rivers meander.
@export_range(0.0, 2.0, 0.05) var river_meander: float = 0.8

@export_group("Fire")
## Rings of cells around the central fire that receive heat.
@export_range(0, 6) var heat_rings: int = 1

@export_group("Roads")
@export_range(0.1, 3.0, 0.05) var road_width: float = 0.9
## A long road in from the map's rim to the village (Village.road_in_line;
## a chapter's journey follows it): it leaves the rim and sweeps this many
## degrees round the village before it turns in. 0: none.
@export_range(0.0, 300.0, 5.0) var road_in_sweep: float = 0.0
## Where the road in comes from (degrees from the hamlet's side, the way
## the sweep runs).
@export_range(0.0, 360.0, 5.0) var road_in_from: float = 100.0
## How far the neighbouring hamlet lies from the village's fire (cells):
## the range allowed (x to y), and the distance wanted most in it.
@export var hamlet_dist := Vector2(4.5, 7.0)
@export_range(1.0, 30.0, 0.5) var hamlet_dist_best: float = 6.5

@export_group("Nests")
## No monster nest within this many cells of the village's fire (Nests).
## 0: anywhere in a swamp.
@export_range(0.0, 15.0, 0.5) var nest_clear: float = 0.0
## The swamp within this many cells of the fire feeds no nest: no monster
## rises or hides there. 0: all of it.
@export_range(0.0, 15.0, 0.5) var nest_quiet: float = 0.0

@export_group("Vegetation")
## Share of the land covered by forest.
@export_range(0.0, 1.0, 0.01) var forest_amount: float = 0.46
## Share of the meadows bordering dark forest that become lush forest.
@export_range(0.0, 1.0, 0.01) var lush_amount: float = 0.6
## Swampland coverage on low ground and in meadows around rivers, ponds, and swamps.
@export_range(0.0, 1.0, 0.01) var swamp_amount: float = 0.55
## Share of the land that are golden fields.
@export_range(0.0, 1.0, 0.01) var field_amount: float = 0.16
## Share of the meadows with wildflowers.
@export_range(0.0, 1.0, 0.01) var flower_amount: float = 0.3
## Share of the land with rock outcrops.
@export_range(0.0, 1.0, 0.01) var rock_amount: float = 0.06
## Trees + rocks per square unit inside forests (performance knob).
@export_range(0.05, 1.5, 0.01) var tree_density: float = 0.48
