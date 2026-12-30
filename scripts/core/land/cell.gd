@tool
class_name Cell
extends RefCounted
## One cell of the grid that lies on the terrain: a relaxed, area-equalized,
## wobbled Voronoi (power-diagram) cell.

enum Terrain { MEADOW, FOREST, FIELD, FLOWERS, ROCKY, LAKE, RIM, LUSH_FOREST, SWAMP }

const TERRAIN_NAMES := {
	Terrain.MEADOW: "Meadow",
	Terrain.FOREST: "Dark Forest",
	Terrain.LUSH_FOREST: "Lush Forest",
	Terrain.SWAMP: "Swampland",
	Terrain.FIELD: "Golden Field",
	Terrain.FLOWERS: "Wildflower Meadow",
	Terrain.ROCKY: "Rocky Ground",
	Terrain.LAKE: "Pond",
	Terrain.RIM: "Wild Hills",
}

var id: int = -1
## Voronoi site (seed point) in XZ map space.
var site: Vector2
## Raw convex power-diagram polygon (CCW).
var polygon: PackedVector2Array
## neighbor id for edge k (polygon[k] -> polygon[k+1]), -1 for the bounding box.
var edge_neighbors: PackedInt32Array
## Wobbled border shared exactly with the neighbors (CCW).
var outline: PackedVector2Array
## Neighbor id for outline segment k (outline[k] -> outline[k+1]).
var outline_labels: PackedInt32Array
var neighbors: PackedInt32Array
var area: float = 0.0
var centroid: Vector2
## Distance from map center, in cells.
var distance: float = 0.0
var playable: bool = false
var rim: bool = false
## Terrain height at the centroid.
var height: float = 0.0
var terrain: int = Terrain.MEADOW
## A field: how far its crop has spread over the cell (0..1; under 1 only
## while a farm raises it, see Village.raise_field and Land).
var field_grow := 1.0
## A forest felled to its last tree turned meadow: how much of its old dark
## floor still shows (1 at once, fading to 0, see Land and scar_at).
var forest_scar := 0.0
## Border segments (pairs of points) toward cells of a different type.
var type_border: PackedVector2Array
## Gameplay type (Buildings.CellType) and the buildings occupying its slots
## (Buildings ids, in placement order).
var cell_type: int = 0
var buildings: Array[String] = []
## Heat level from the central fire (FireHeat.Level; 0 = cold).
var heat: int = 0
## A river runs through this cell.
var has_river: bool = false
## Dry land of the cell: the outline minus river / pond water and its steep
## bank (LandGenerator._build_land). Largest piece first; usually just
## [outline]. A river can split a cell into several pieces; a pond inside it
## leaves a hole (land_holes). Buildings only go on land[0].
var land: Array[PackedVector2Array] = []
var land_holes: Array[PackedVector2Array] = []
## Share of the cell's area that is land (1.0 = no water at all).
var land_share: float = 1.0
## Center of the largest land piece (building slots spread around it).
var land_center: Vector2
## A wooden deck on posts out over the lake (LAKE_TOWN; LandGenerator
## decks): land for walking and building, drawn as planks over the water.
var deck := false
## A huge rock lies on one of its building slots (HugeRocks).
var rock := false
## A story's place stands here (Neskon's village): nothing is built on it.
var kept := false
## Lumps of bog ore in its ground, now and at first (BogIron).
var iron := 0
var iron_full := 0
## Where the rock comes up in it and a quarry can be dug: Vector3(x, z, yaw)
## (stone_ground.gd; INF: nowhere).
var stone_at := Vector3.INF


func terrain_name() -> String:
	var ground: String = TERRAIN_NAMES.get(terrain, "?")
	if BogIron.seen(self):
		ground = "Red " + ground if BogIron.WET.has(terrain) else ground + ", Red Water"
	if stone_at != Vector3.INF:
		ground += ", Bare Rock"
	return ground + ", Huge Rock" if rock else ground
