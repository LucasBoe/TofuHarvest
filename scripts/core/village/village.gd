@tool
class_name Village
extends Node3D
## The starting settlement (Buildings.START): the central fire cell with the
## clan hall. Further cells are settled by the lord's orders (Zones).
##
## Two phases:
##   plan(gen)  - picks the cells, sets their gameplay type, buildings and the
##                terrain they show. Runs before the
##                vegetation is baked, so the painting follows the plan.
##   build(gen) - places the building models (+ clutter) inside their cells.

## Buildings turn their front (+Z, the entrance side) toward the default
## camera, which looks from +Z (yaw 0, CameraController default).
const FRONT_YAW := 0.0
## Model scale relative to cell_size / 6 (models are ~1 unit per tile).
const SCALE := 1.1
## A camp in the wild (Buildings.is_wild) clears this much ground round it
## (map units).
const WILD_CLEAR := 1.6

var gen: LandGenerator
## Cells without trees / rocks (settlement + farm + fields): id -> true.
var cells: Dictionary = {}
## Planned cells in START order (then the field cells).
var plan_ids := PackedInt32Array()
var field_ids := PackedInt32Array()
var center := Vector2.ZERO
## The central cell with the fire, and where in it the fire burns.
var hearth_cell: int = -1
var fire_pos := Vector2.ZERO
## Where else the first carpenter's workshop may go (BuildRange: within its
## range of these as of the fire): Splintered Bog's old tower, its fire being
## the circle's (ThreePlaces).
var first_shop_from := PackedVector2Array()
## Open ground next to the fire (opposite the hall) for the player to start on.
var spawn_pos := Vector2.ZERO
## Spots props must keep clear of (woodcamp in the forest): [[Vector2, r]].
var clear_spots: Array = []
## Ground kept open to the eye where men fight (add_camp): x, z, radius, the
## tallest grass (m; 0: grass as it is). No trees or bushes there but in
## forest nobody walks through (it still hides what lies behind it), and no
## say in where one walks or how far one sees, unlike clear_spots.
var open_spots: Array[Vector4] = []
## Walkable spots for villagers (settlement + farm cells): ids.
var settlement_cells := PackedInt32Array()
## Every placed building as its own selectable object.
var buildings: Array[PlacedBuilding] = []
## Holes cut into the terrain (dig pits): x, z, radius in world units, and 0
## for a round one or the phase of an uneven one (BuildingGen.pit_uneven).
var holes := PackedVector4Array()
## Site `b`'s pit (null: that of a building that stands) was opened or closed.
signal holes_changed(b: PlacedBuilding, open: bool)
## Footprints of the placed deco items (grass and paths keep clear of them).
var deco_footprints: Array[PackedVector2Array] = []
## The boulders walkers go round too (Vegetation's; building clears them).
var boulders: Boulders
## What deco must not overlap: building footprints without the spacing
## margin buildings keep among themselves, the fire, benches, other deco.
var _solid: Array[PackedVector2Array] = []
var _last_node: MeshInstance3D
## Model path _last_node was placed with (the shore search may pick the
## fishers hut's mirror image, SHORE_HUT_LEFT).
var _last_path := ""
## Building slots per cell and type (key id * 16 + type): see slot_points.
var _slot_cache: Dictionary = {}
## The building each cached slot was tested with (same keys): free_slots.
var _slot_builds: Dictionary = {}
## Slot tests with a time limit (slots_ready): the deadline (0: none); set
## when a search ran out of time; the searches of unfinished slot tests
## (slot key -> {building index: ShoreScan / SpotSearch}), kept until the
## test is done, so going on repeats none of them; the search each test
## waits on (slot key -> search; the last to run out of time: _scan_waiting).
var _deadline := 0
var _scan_pending := false
var _scans := {}
var _waiting := {}
var _scan_waiting: RefCounted
## The slot test running (_slots): Vector2i(slot key, building index), x -1
## if none. Only its searches can stop and go on later.
var _slot_test := Vector2i(-1, -1)

## The neighbouring hamlet a few cells off: its cells (hearth first), its
## middle, and the old road (road graph edge ids) that joins it to the
## village. Its folk are not the clan's, so its buildings stay out of
## `buildings` (no housing, jobs, raids, picking).
var hamlet_ids := PackedInt32Array()
var hamlet_center := Vector2.ZERO
var hamlet_buildings: Array[PlacedBuilding] = []
## The hamlet grown into a town (Jon's village, the reed folk's): of
## hamlet_ids, the cells inside its palisade (the well's first), its farm's
## cell (-1: none), its fields and its other work outside the wall
## (woodcamp, reedcamp).
var hamlet_walled := PackedInt32Array()
var hamlet_farm := -1
var hamlet_fields := PackedInt32Array()
var hamlet_out := PackedInt32Array()
## The map's other places the player can come to run (Places), their cells
## while still closed to building (id -> true), and whether more than one
## settlement shares `buildings` now (Settlement).
var places: Array[Dictionary] = []
var closed_ids: Dictionary = {}
var shared := false
## Every settlement's fire (map points), the home one first (Land).
var fires := PackedVector2Array()
## The small fires burning out in the wild now (ForwardFires: each lights
## its own cell) - fire_near counts them too.
var small_fires := PackedVector2Array()
## Footpaths that lead out through a palisade (pairs of points: from, to):
## it leaves a gate where one crosses it (Palisades). The town's, out to
## its work.
var gate_ways := PackedVector2Array()
## Footpaths between the town's work outside (pairs): to one that doesn't
## touch the town, from the farm or field it does.
var _hamlet_trails := PackedVector2Array()
## Other folks' places laid out once the map is made (add_outpost - a
## story's, e.g. Chapter I's smiths): each {cell, center, buildings
## (Array[PlacedBuilding], the centerpiece first), fires (Array[ForgeFire])}.
## Not the clan's either, so out of `buildings` as the hamlet's.
var outposts: Array[Dictionary] = []
var _outpost_night := 0.0
## Camps in old ruins laid once the map is made (add_camp - a story's,
## e.g. Chapter I's outlaws): each as add_camp returns it. Not the clan's.
var camps: Array[Dictionary] = []
var road_edges := PackedInt32Array()
## The long road in from the rim (settings.road_in_sweep; empty without):
## its edges, and its whole line in order, from the rim to the village.
var road_in_edges := PackedInt32Array()
var road_in_line := PackedVector2Array()
## A clearing beside the road in, a resting place on the way (Chapter I's
## camp): its middle (x, y) and radius (z; 0: none), and where along the
## road (share of its length) it lies. No trees or rocks in it, the grass
## thin, walkable (clear_spots).
var road_in_clearing := Vector3.ZERO
var road_in_clearing_at := 0.0
## The trees cut back on the camera's side of it (middle, radius).
var road_in_clearing_view := Vector3.ZERO
## A wagon wrecked on the road in by a monster nest (Chapter I's
## travellers; plan_road_in_wagon): its spot on the road (x, y) and the
## clearing round it (z; 0: none), where along the road it lies (share of
## its length), and the nest's middle.
var road_in_wagon := Vector3.ZERO
var road_in_wagon_at := 0.0
var road_in_wagon_nest := Vector2.INF
## The village as a story finds it, half burned (set before plan): the
## cells round the hearth where it burned (cleared as the village's are; the
## first with STANDING still standing) and its ruins - the ash and charred
## beams where buildings stood (Ruins), a few still burning. Building over
## a ruin clears it away.
var ruined := false
var ruin_ids := PackedInt32Array()
## Each: {pos, shape (its footprint), node, fire (CentralFire or null),
## building (what stood there)}.
var ruins: Array[Dictionary] = []
## The ruins decay now (RUIN_FADE_AFTER on): set by the story.
var ruins_fade := false
var _ruin_clock := 0.0

## A cell needs at least this share of land to take fields, and to count as
## free room around the farm.
const FIELD_LAND := 0.5
## Settling needs at least this share of land (plus room for the slots).
const SETTLE_LAND := 0.35
## Share of the road that should run through woods (forest on both sides).
const ROAD_FOREST := 0.25
## The stretch of the road (from, to: share of its length) that is wooded.
const ROAD_WOODS := Vector2(0.3, 0.75)
## The road in: its ring round the village (share of the distance from the
## village to the rim), how many points steer it along the ring, where on
## it the road starts (share of that distance) and its wooded stretch.
const ROAD_IN_RING := 0.6
const ROAD_IN_STEPS := 5
const ROAD_IN_START := 0.97
const ROAD_IN_WOODS := Vector2(0.38, 0.62)
## The clearing by the road in: where along it, its radius, how far its
## middle lies off the road (less than the radius: the road runs along its
## edge, so it is reached from the road).
const ROAD_IN_CLEARING_AT := 0.44
const ROAD_IN_CLEARING_R := 7.5
const ROAD_IN_CLEARING_OFF := 5.0
## Its trampled middle (a share of its radius): a camping place.
const ROAD_IN_CLEARING_YARD := 0.4
## The way the camera looks at it: from +Z turned by this yaw (Chapter1's
## START_YAW). A 40-degree camera loses about 1.2 tree heights past a wood's
## edge, so on that side the trees are cut back further (a second clear
## spot this far out and this big, shares of the radius), and the clearing
## goes on the road's far side if it can.
const ROAD_IN_VIEW_YAW := 30.0
const ROAD_IN_CLEARING_VIEW := Vector2(0.95, 0.8)
## The wagon on the road in: by the nest nearest the road (within
## WAGON_NEST_ROAD of it) along WAGON_AT of it (share of its length; the
## one nearest WAGON_AT_BEST), WAGON_NEST from the nest back toward the
## rim, in a clearing of WAGON_CLEARING_R (cut back on the camera's side
## as the camp's).
const WAGON_AT := Vector2(0.52, 0.86)
const WAGON_AT_BEST := 0.65
const WAGON_NEST_ROAD := 10.0
const WAGON_NEST := 7.0
const WAGON_CLEARING_R := 7.0
## Aremol's start on the lake shore, round the hall: a fishers hut on the
## water's edge, a carpenter's workshop (the build range: BuildRange) and a
## hut beside it - each in a neighbouring cell, if one fits.
func _plan_lake_town(taken: Dictionary) -> void:
	var around: Array[int] = [hearth_cell]
	var shore := _pick_adjacent(around, taken, func(c: Cell) -> float:
		if not c.playable or c.rim or c.has_river or c.land_share < 0.4 or c.deck:
			return -1.0
		var w := _wet_share(c)
		return 1.0 - absf(w - 0.3) if w >= 0.05 and w <= 0.7 else -1.0)
	if shore >= 0:
		_plan_start_cell(shore, taken, Buildings.CellType.SHORE, ["fishers"])
	var yard := _pick_adjacent(around, taken, func(c: Cell) -> float:
		return 1.0 if _suitable(c, false) and c.terrain != Cell.Terrain.SWAMP and not c.deck else -1.0)
	if yard >= 0:
		_plan_start_cell(yard, taken, Buildings.CellType.SETTLEMENT, ["carpenter", "hut"])


## Aremol itself, the reed folk's town out on the lake's wooden decks
## (LandGenerator.deck_cells): its hall on the first deck, the decks round
## it (AREMOL of them, nearest first) packed with townhouses (TownHouses,
## built with the hamlet) - four fishers huts (the user, 2026-12-18: "add
## some fishing huts with boats"), up on the decks among the houses with only
## their piers over the water ("they reach out very far"), grouped round the
## town's south side, and a boatyard each take a townhouse's place on their deck's open-water
## rim (AREMOL_RIM). It is a
## neighbour's town, as Jon's (hamlet_ids, HamletFolk), with no wall and no
## road. A row for every deck (settings.deck_cells): none stands empty.
const AREMOL := [
	["clan_hall"],
	["fishers"],
	["boatyard"],
	["fishers"],
	[],
	["fishers"],
	["fishers"],
	[],
]
const AREMOL_RIM := ["fishers", "boatyard"]
## The boats' size against the buildings' (Boats.size_scale).
const HULL_SIZE := 0.7
## Open water past a hut's pier (world units): its boats lie out there.
const PIER_WATER := 5.0
## How much of a hut's shed stands on the deck (the rest and the pier out
## over the water), and how far the huts look south (+z) rather than
## straight out from the hall.
const HUT_IN := 0.85
const HUT_SOUTH := 0.8
## Aremol's townhouses (TownHouses.plan), their homes (HamletFolk counts
## them as huts).
## Everything in the town's mesh (houses, clutter, railings: TownHouses).
var town_parts: Array[Dictionary] = []
var town_houses: Array[Dictionary] = []
var town_homes := 0
## Aremol's fishers huts: [{hut (PlacedBuilding), spot (rim_spot), y (the
## deck's top)}]. HamletFolk moors the town's boats at them (town_boats).
var town_piers: Array[Dictionary] = []
var town_boats: Boats


## What of Aremol's lies in the water (world outlines), for the clan's boats
## to keep clear of: its huts and yard, and its boats' moorings.
func town_in_water() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if town_piers.is_empty():
		return out
	for hb in hamlet_buildings:
		if AREMOL_RIM.has(hb.def_id):
			out.append(hb.footprint)
	if is_instance_valid(town_boats):
		for b in town_boats.fleet:
			out.append(town_boats.berth_shape(b))
	return out


func _plan_aremol(taken: Dictionary) -> void:
	var ids: Array[int] = []
	for id in gen.deck_cells:
		if ids.size() >= AREMOL.size():
			break
		if not taken.has(id):
			ids.append(id)
	for i in ids.size():
		var c := gen.cells[ids[i]]
		c.cell_type = Buildings.CellType.SETTLEMENT
		for b: String in AREMOL[i]:
			c.buildings.append(b)
		cells[c.id] = true
		taken[c.id] = true
		hamlet_ids.append(c.id)
	if not ids.is_empty():
		hamlet_center = gen.cells[ids[0]].land_center


## Aremol's road (settings.road_stops): in from the rim, by the old ferry,
## along the shore to the town - cheapest road graph paths between the
## stops (the graph keeps out of the lake).
func _plan_lake_road() -> void:
	var cs := gen.settings.cell_size
	var stops := PackedInt32Array()
	for q in gen.settings.road_stops:
		var n := gen.nearest_road_node(q * cs, cs * 3.0)
		if n >= 0 and (stops.is_empty() or n != stops[stops.size() - 1]):
			stops.append(n)
	if stops.is_empty():
		return
	stops.append(_road_node_toward(center, gen.road_nodes[stops[stops.size() - 1]]))
	var edges := PackedInt32Array()
	for i in range(1, stops.size()):
		edges.append_array(gen.road_path(stops[i - 1], stops[i]))
	if edges.is_empty():
		return
	gen.build_roads(edges)
	gen.trodden.append(center)
	gen.trodden.append(gen.road_nodes[stops[stops.size() - 1]])


## A cell of the player's start (as plan's START cells): its type, its
## buildings, cleared to meadow (a shore cell keeps its bog).
func _plan_start_cell(id: int, taken: Dictionary, type: int, buildings: Array) -> void:
	var c := gen.cells[id]
	taken[id] = true
	c.cell_type = type
	for b: String in buildings:
		c.buildings.append(b)
	if not (type == Buildings.CellType.SHORE and c.terrain == Cell.Terrain.SWAMP):
		c.terrain = Cell.Terrain.MEADOW
	cells[id] = true
	plan_ids.append(id)
	settlement_cells.append(id)


## The cell touches the lake: a neighbour of it holds water.
func _by_the_lake(c: Cell) -> bool:
	for nb in c.neighbors:
		var o := gen.cells[nb]
		if o.terrain == Cell.Terrain.LAKE or (o.playable and _wet_share(o) >= 0.1):
			return true
	return false


## The neutral craft villages' cells (LandSettings.craft_villages; built by
## CraftVillages), as many as there are crafts to be learned there.
var craft_ids := PackedInt32Array()
## The mercenary camps' (MercenaryCamps): one for each arm the lord's own men
## can't teach.
var camp_ids := PackedInt32Array()
const CAMPS := 3
const CAMP_FROM_HOME := 3.4
## With one lord alone on the map only so many (the user, 2026-12-30: "with so
## many camps the map feels so full of them"; how many: a guess).
const ALONE_TOWNS := 2
const ALONE_CAMPS := 1
## The crafts they teach (Buildings.CRAFTS); no boatwright on a map without
## water. (The ropemaker: the user, 2026-12-31 - trebuchets need rope, small boats nets.)
const CRAFTS_TAUGHT: Array[String] = ["smith", "mason", "boatwright", "charburner", "ropemaker"]
## None nearer to a home than this, nor to another (cells; less only where
## the map has no room for that).
const CRAFT_FROM_HOME := 4.0
const CRAFT_APART := 3.6
## A mercenary camp from a craft village.
const CAMP_APART := 2.4
## Either from any cell of the neighbours' hamlet.
const HAMLET_APART := 2.4
## Its cell is at least this wide from the middle to every side (cells: narrow
## ones have no room for the houses).
const CRAFT_ROOM := 0.4
## So many exchanges are tried to make the ways alike.
const CRAFT_ROUNDS := 6
## No nest within this of one, or of its yard's way in (cells).
const CRAFT_NO_NEST := 1.7


func _inner(c: Cell) -> float:
	var out := INF
	for k in c.outline.size():
		out = minf(out, c.centroid.distance_to(Geometry2D.get_closest_point_to_segment(c.centroid,
			c.outline[k], c.outline[(k + 1) % c.outline.size()])))
	return out


func near_craft_village(p: Vector2) -> bool:
	for id in craft_ids + camp_ids:
		if gen.cells[id].centroid.distance_to(p) < CRAFT_NO_NEST * gen.settings.cell_size:
			return true
	return false


func crafts_taught() -> Array[String]:
	var wet := not gen.river_paths.is_empty() or gen.cells.any(func(c: Cell) -> bool: return c.terrain == Cell.Terrain.LAKE)
	return CRAFTS_TAUGHT.filter(func(c: String) -> bool: return wet or c != "boatwright")


## Where they lie: far from every home, and so that everyone's nearest is about
## equally far away, everyone's second nearest too, and so on - by the roads
## there could be, not as the crow flies. Those roads are laid, old ones: nobody
## is cut off from any, nor must go round by another's home.
func _plan_neutral(taken: Dictionary, hearths: Array[int], want: int, from_home: float) -> PackedInt32Array:
	var s := gen.settings
	var cs := s.cell_size
	var far: Array[PackedFloat32Array] = [] # per home: way to every road node
	var vias: Array[PackedInt32Array] = []
	for h in hearths:
		var ways := gen.road_ways(gen.nearest_road_node(gen.cells[h].centroid, cs * 2.0))
		far.append(ways[0])
		vias.append(ways[1])
	var picked: Array[int] = []
	var node := {} # cell -> road node
	for ease: float in [1.0, 0.8, 0.6, 0.4]:
		var fit: Array[int] = []
		for c in gen.cells:
			if taken.has(c.id) or c.rim or c.has_river or c.land_share < 0.999 or not _suitable(c, false) or c.terrain == Cell.Terrain.SWAMP \
					or _inner(c) < CRAFT_ROOM * cs or hearths.any(func(h: int) -> bool:
						return gen.cells[h].centroid.distance_to(c.centroid) < from_home * ease * cs) \
					or Array(craft_ids).any(func(o: int) -> bool:
						return gen.cells[o].centroid.distance_to(c.centroid) < CAMP_APART * ease * cs) \
					or Array(hamlet_ids).any(func(o: int) -> bool:
						return gen.cells[o].centroid.distance_to(c.centroid) < HAMLET_APART * ease * cs):
				continue
			var n := gen.nearest_road_node(c.centroid, cs * 1.5)
			if n < 0 or far.any(func(f: PackedFloat32Array) -> bool: return not is_finite(f[n])):
				continue
			node[c.id] = n
			fit.append(c.id)
		picked = _spread_crafts(fit, node, far, want, CRAFT_APART * ease * cs)
		if picked.size() == want:
			break
	if picked.size() < want:
		push_warning("Village: room for %d of %d neutral places" % [picked.size(), want])
	var out := PackedInt32Array()
	for id in picked:
		var c := gen.cells[id]
		taken[id] = true
		cells[id] = true
		closed_ids[id] = true
		if c.terrain != Cell.Terrain.SWAMP:
			c.terrain = Cell.Terrain.MEADOW
		c.cell_type = Buildings.CellType.SETTLEMENT
		out.append(id)
	# The roads: each home's own best way to every village (many run together).
	# For one lord alone only what is needed of them: the bit before each gate and
	# the crossings and ways through the woods (the user, 2026-12-30: "far too many roads now"); the rest is
	# open country, theirs to lay roads through.
	for k in hearths.size():
		var edges := PackedInt32Array()
		for id in picked:
			var at: int = node[id]
			while vias[k][at] >= 0:
				var e := vias[k][at]
				if not edges.has(e) and (hearths.size() > 1 or at == node[id] or _road_needed(gen.road_edge_line[e])):
					edges.append(e)
				at = gen.road_edge_b[e] if gen.road_edge_a[e] == at else gen.road_edge_a[e]
		gen.build_roads(edges)
	return out


## On foot one gets no farther along `line` without a road: water, or dark woods on
## both sides of it.
func _road_needed(line: PackedVector2Array) -> bool:
	if _line_wet(line):
		return true
	var mid := line.size() / 2
	var across := (line[mini(mid + 1, line.size() - 1)] - line[maxi(mid - 1, 0)]).orthogonal().normalized() * gen.settings.cell_size * 0.25
	for side: float in [-1.0, 1.0]:
		var id := gen.cell_at(line[mid] + across * side)
		if id >= 0 and gen.cells[id].terrain != Cell.Terrain.FOREST:
			return false
	return true


func _line_wet(line: PackedVector2Array) -> bool:
	for k in line.size() - 1:
		var n := maxi(1, ceili(line[k].distance_to(line[k + 1])))
		for i in n + 1:
			if gen.is_water(line[k].lerp(line[k + 1], float(i) / n)):
				return true
	return false


## `want` of the cells `fit`, `apart` from each other, the ways from the homes
## alike: from a first spread, one is exchanged for a better one as long as that
## helps.
func _spread_crafts(fit: Array[int], node: Dictionary, far: Array[PackedFloat32Array], want: int, apart: float) -> Array[int]:
	var free := func(id: int, those: Array[int], but: int) -> bool:
		for k in those.size():
			if k != but and gen.cells[those[k]].centroid.distance_to(gen.cells[id].centroid) < apart:
				return false
		return true
	var out: Array[int] = []
	while out.size() < want:
		var best := -1
		var best_cost := INF
		for id in fit:
			if free.call(id, out, -1):
				var cost := _unfair(out + ([id] as Array[int]), node, far)
				if cost < best_cost:
					best_cost = cost
					best = id
		if best < 0:
			return out
		out.append(best)
	var now := _unfair(out, node, far)
	for round_ in CRAFT_ROUNDS:
		var better := false
		for k in want:
			for id in fit:
				if out.has(id) or not free.call(id, out, k):
					continue
				var other := out.duplicate()
				other[k] = id
				var cost := _unfair(other, node, far)
				if cost < now - 0.001:
					now = cost
					out = other
					better = true
		if not better:
			break
	return out


## How much the homes' ways to the villages `ids` differ (m): their nearest's,
## their second nearest's ..., the near ones counting most; and a little for
## ways that are long at all.
func _unfair(ids: Array[int], node: Dictionary, far: Array[PackedFloat32Array]) -> float:
	var ways: Array[PackedFloat32Array] = []
	for f in far:
		var w := PackedFloat32Array()
		for id in ids:
			w.append(f[node[id]])
		w.sort()
		ways.append(w)
	var sum := 0.0
	for k in ids.size():
		var lo := INF
		var hi := 0.0
		for w in ways:
			lo = minf(lo, w[k])
			hi = maxf(hi, w[k])
		sum += (hi - lo) * (2.5 if k == 0 else 1.0) + hi * 0.1
	return sum


## The burned village (ruined): RUIN_CELLS dry cells round the hearth, the
## first with STANDING in it (it did not burn: the food stores - every home
## burned, so a hut has to be built again); RUINS_PER_CELL ruins in
## each on its free settlement slots, RUIN_OFF_ROAD off the roads, of
## RUIN_OF's buildings in turn (one that needs solid ground waits for a dry
## cell: no workshop stood in the swamp); every RUIN_FIRE_EVERY-th still burning
## (RUIN_FIRE_SIZE: CentralFire's size).
const RUIN_CELLS := 3
const STANDING := ["food_storage"]
const RUINS_PER_CELL := 2
const RUIN_OF := ["hut", "carpenter", "storage", "hut", "hut"]
const RUIN_OFF_ROAD := 1.6
const RUIN_FIRE_EVERY := 2
const RUIN_FIRE_SIZE := 1.0
## Once the story lets them (ruins_fade: the fires are out) the ruins decay:
## after RUIN_FADE_AFTER s, each RUIN_FADE_LAG s after the one before, a
## ruin settles into the ground over RUIN_FADE s and is gone, its slot free.
const RUIN_FADE_AFTER := 240.0
const RUIN_FADE_LAG := 30.0
const RUIN_FADE := 240.0
const RUIN_SINK := 0.08
## The hamlet, a town (Jon's village, the reed folk's): its cells inside
## the palisade and what stands in each, the well's cell first (the well in
## its middle) - as many as find room round it, growing away from the old
## road in so the well's cell stays its front. Outside the wall: a farm with
## up to HAMLET_FIELDS fields by it, a woodcamp in the woods by the town and
## a reedcamp in a bog or at the water by it, where there are such cells.
const HAMLET := [
	["hut", "hut", "food_storage"],
	["hut", "hut", "storage"],
	["carpenter", "hut", "hut"],
	["hut", "gatherers", "hut"],
]
const HAMLET_FIELDS := 2
const PLACES := preload("res://scripts/core/village/places.gd")
## Trampled yards by the town's work outside (share of the cell size).
const HAMLET_OUT_YARD := 0.2
## A field joins the farm (or a field) along at least this much border (m).
const FIELD_TOUCH := 2.5
const WELL := "res://meshes/buildings/well_1x1.glb"
## A smithy hamlet (add_outpost) the outlaws raided: the forge by its
## yard, one hut still standing, two huts and the wood store burned down,
## then the clamps further out (those that fit; nearest the yard first, in
## this order).
const SMITHY := ["forge", "hut", "burned:hut", "burned:woodcamp", "burned:hut", "charcoal", "charcoal"]
## An outpost kind written BURNED + kind (add_outpost) stands as that
## building's ruin (Ruins: ash, charred posts and beams, a few embers),
## placed where the building would stand; every OUTPOST_SMOULDER-th ruin
## still smoulders (a thin smoke).
const BURNED := "burned:"
const OUTPOST_SMOULDER := 3
## An outpost (add_outpost): its middle kept open this far round (the yard
## where visitors come up), its trampled ground (share of the cell size),
## the trees cleared this far round it (share of the cell size) and cut back
## on the camera's side as the road in's clearing (ROAD_IN_CLEARING_VIEW);
## buildings keep OUTPOST_ROAD_GAP past a road's edge.
const OUTPOST_YARD := 1.0
const OUTPOST_TRODDEN := 0.36
const OUTPOST_CLEAR := 1.1
const OUTPOST_ROAD_GAP := 0.35
## No building on the yard's camera side: a lane this wide and long (m)
## from the yard toward the camera, so no roof hides who stands there.
const OUTPOST_VIEW := Vector2(5.0, 7.0)
## The other buildings stand within this of the yard (share of the cell
## size): past its cell if need be, inside the cleared ground, in rings
## OUTPOST_RING (m) apart, the nearest first; the footpath in from the
## road kept this wide (m).
const OUTPOST_REACH := 1.05
const OUTPOST_RING := 1.4
const OUTPOST_PATH := 1.4
## Trees kept this far (m) off an outpost's buildings, and cut back past
## that on their camera side, so no crown hides them.
const OUTPOST_TREE_GAP := 1.2


# ---------------------------------------------------------------------------
# Plan
# ---------------------------------------------------------------------------

func plan(p_gen: LandGenerator) -> void:
	gen = p_gen
	cells.clear()
	plan_ids = PackedInt32Array()
	field_ids = PackedInt32Array()
	farm_fields.clear()
	field_farm.clear()
	field_work.clear()
	field_drained.clear()
	field_was.clear()
	fallow.clear()
	field_slots.clear()
	gen.field_parts.clear()
	fences.clear()
	settlement_cells = PackedInt32Array()
	hearth_cell = -1
	first_shop_from = PackedVector2Array()
	_slot_cache.clear()
	_slot_builds.clear()
	_scans.clear()
	_waiting.clear()
	hamlet_ids = PackedInt32Array()
	hamlet_walled = PackedInt32Array()
	hamlet_farm = -1
	hamlet_fields = PackedInt32Array()
	hamlet_out = PackedInt32Array()
	gate_ways = PackedVector2Array()
	_hamlet_trails = PackedVector2Array()
	outposts.clear()
	camps.clear()
	road_edges = PackedInt32Array()
	road_in_edges = PackedInt32Array()
	road_in_line = PackedVector2Array()
	road_in_clearing = Vector3.ZERO
	road_in_clearing_at = 0.0
	road_in_clearing_view = Vector3.ZERO
	ruin_ids = PackedInt32Array()
	for c in gen.cells:
		c.cell_type = Buildings.CellType.NONE
		c.buildings.clear()
	var taken := {}
	craft_ids.clear()
	camp_ids.clear()

	# 1: a dry hearth close to the map center, with room for the settlement.
	var highland := gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	# Aremol: the town on the great lake's east shore (settings.town_at).
	var lake_town := gen.settings.map_type == LandSettings.MapType.LAKE_TOWN
	var wetland_start := gen.settings.swamp_amount > 0.0 and not highland and not lake_town
	var town_at := gen.settings.town_at * gen.settings.cell_size if lake_town or highland else Vector2.ZERO
	var hearth := -1
	var best := INF
	for c in gen.cells:
		var score := c.centroid.distance_to(town_at)
		# The hall needs the whole cell: no water in the fire cell.
		if score >= best or c.land_share < 0.999 or c.deck or not _suitable(c, false):
			continue
		if lake_town and not _by_the_lake(c):
			score += gen.settings.cell_size * 3.0
		if wetland_start or highland or lake_town:
			var room := 0
			for nb in c.neighbors:
				if _suitable(gen.cells[nb], true):
					room += 1
			score += maxi(0, 3 - room) * gen.settings.cell_size * 2.0
		elif c.terrain != Cell.Terrain.MEADOW and c.terrain != Cell.Terrain.FLOWERS:
			continue
		if score < best:
			best = score
			hearth = c.id
	if hearth < 0:
		return
	if wetland_start:
		gen.shape_starting_wetland(gen.cells[hearth])
	taken[hearth] = true
	var ids: Array[int] = [hearth]
	var roles: Array[int] = [0] # START entry per picked cell

	for i in ids.size():
		var c := gen.cells[ids[i]]
		var def: Dictionary = Buildings.START[roles[i]]
		c.cell_type = def.type
		for b: String in def.buildings:
			if b != "clan_hall" or gen.settings.town_hall:
				c.buildings.append(b)
		plan_ids.append(c.id)
		if def.type == Buildings.CellType.WOODLAND:
			c.terrain = Cell.Terrain.FOREST
		else:
			var hearth_swamp := wetland_start and c.id == hearth
			var shore_swamp: bool = def.type == Buildings.CellType.SHORE and c.terrain == Cell.Terrain.SWAMP
			if not (hearth_swamp or shore_swamp):
				c.terrain = Cell.Terrain.MEADOW
			cells[c.id] = true
			settlement_cells.append(c.id)
	hearth_cell = hearth
	for def in gen.settings.town_cells:
		var at: Vector2 = def.at * gen.settings.cell_size
		var id := _pick_adjacent(ids, taken, func(c: Cell) -> float:
			return 100.0 - c.centroid.distance_to(at) if _suitable(c, true) else -1.0)
		if id >= 0:
			_plan_start_cell(id, taken, Buildings.CellType.SETTLEMENT, def.buildings)
	center = gen.cells[hearth].centroid
	fire_pos = center
	if lake_town:
		_plan_lake_town(taken)
		_plan_aremol(taken)
		_plan_lake_road()
	if ruined:
		_plan_ruins(taken)

	if wetland_start:
		_add_meadow_clearings(taken)
	if not lake_town: # (Aremol stands alone on its shore)
		_plan_hamlet(taken)
	Places.plan(self, taken)
	# Repaint borders between the (changed) cell types.
	# Trampled paths from the fire cell to every other village cell (before
	# the vegetation bake, so the ground and grass follow them).
	gen.trodden = PackedVector2Array()
	gen.trodden_yards.clear()
	if hearth_cell >= 0:
		var hc := gen.cells[hearth_cell].centroid
		# Bare, trampled yards: the fire cell the most, the others less.
		for id in plan_ids:
			var cc := gen.cells[id].centroid
			var r := gen.settings.cell_size * (0.52 if id == hearth_cell else 0.3)
			gen.trodden_yards.append(Vector3(cc.x, cc.y, r))
		for id in plan_ids:
			if id != hearth_cell:
				gen.trodden.append(hc)
				gen.trodden.append(gen.cells[id].centroid)
		# The burned cells were the village too: trampled.
		for id in ruin_ids:
			if not plan_ids.has(id):
				var cc := gen.cells[id].centroid
				gen.trodden_yards.append(Vector3(cc.x, cc.y, gen.settings.cell_size * 0.3))
				gen.trodden.append(hc)
				gen.trodden.append(cc)
	if not hamlet_ids.is_empty():
		for id in hamlet_walled:
			var cc := gen.cells[id].centroid
			var r := gen.settings.cell_size * (0.42 if id == hamlet_walled[0] else 0.3)
			gen.trodden_yards.append(Vector3(cc.x, cc.y, r))
			if id != hamlet_walled[0]:
				gen.trodden.append(hamlet_center)
				gen.trodden.append(cc)
		# Out to its work: the footpaths (through gates), a yard by each,
		# and from the barn into the fields.
		gen.trodden.append_array(gate_ways)
		gen.trodden.append_array(_hamlet_trails)
		for id in hamlet_out:
			var cc := gen.cells[id].centroid
			gen.trodden_yards.append(Vector3(cc.x, cc.y, gen.settings.cell_size * HAMLET_OUT_YARD))
		if hamlet_farm >= 0:
			var fc := gen.cells[hamlet_farm].centroid
			for id in hamlet_fields:
				gen.trodden.append(fc)
				gen.trodden.append(gen.cells[id].centroid.lerp(fc, 0.35))
		if not lake_town and gen.settings.old_roads.is_empty(): # (Aremol lies out on the water)
			_plan_road(taken)
	Places.tread(self)
	if gen.settings.road_in_sweep > 0.0:
		_plan_road_in(taken)
	_lay_old_roads()
	if gen.settings.craft_villages and hearth_cell >= 0:
		var home: Array[int] = [hearth_cell]
		craft_ids = _plan_neutral(taken, home, mini(ALONE_TOWNS, crafts_taught().size()), CRAFT_FROM_HOME)
		camp_ids = _plan_neutral(taken, home, ALONE_CAMPS, CAMP_FROM_HOME)
	gen._build_type_borders()


## The burned village (ruined): RUIN_CELLS dry cells round the hearth,
## nearest first, kept clear of trees as the village's are; the first with
## STANDING in it, planned as a starting cell (its ruins: _build_ruins).
func _plan_ruins(taken: Dictionary) -> void:
	var hc := gen.cells[hearth_cell]
	var near: Array[Cell] = []
	for nb in hc.neighbors:
		var c := gen.cells[nb]
		if taken.has(nb) or not c.playable or c.rim or c.has_river or c.land_share < 0.9 or not _suitable(c, true):
			continue
		near.append(c)
	near.sort_custom(func(a: Cell, b: Cell) -> bool:
		return a.centroid.distance_squared_to(hc.centroid) < b.centroid.distance_squared_to(hc.centroid))
	for k in mini(RUIN_CELLS, near.size()):
		var c := near[k]
		taken[c.id] = true
		cells[c.id] = true
		ruin_ids.append(c.id)
		if c.terrain != Cell.Terrain.SWAMP:
			c.terrain = Cell.Terrain.MEADOW
		if k == 0:
			c.cell_type = Buildings.CellType.SETTLEMENT
			for b: String in STANDING:
				c.buildings.append(b)
			plan_ids.append(c.id)
			settlement_cells.append(c.id)


## Fairly flat, dry land: judged on the cell's land only, so a river through
## a cell does not count against it (its valley walls are not land). How
## many buildings actually fit is slot_capacity.
func _suitable(c: Cell, relaxed: bool) -> bool:
	if not c.playable or c.terrain == Cell.Terrain.LAKE or c.land_share < SETTLE_LAND:
		return false
	var lo := INF
	var hi := -INF
	var n := 0
	for p in c.outline:
		var q := p.lerp(c.centroid, 0.3)
		if c.land_share < 0.999 and not gen.on_land(c, q):
			continue
		var h := gen.surface_at(q)
		lo = minf(lo, h)
		hi = maxf(hi, h)
		n += 1
	if n < 3:
		return false
	return lo > gen.settings.water_level + 0.3 and hi - lo < gen.settings.cell_size * (0.25 if relaxed else 0.18)


## Fairly flat, dry land in the cell (room for buildings). Used by the zone
## orders (Zones) with the same rules as the starting village.
func suitable(c: Cell, relaxed := true) -> bool:
	return _suitable(c, relaxed)


# ---------------------------------------------------------------------------
# The neighbouring hamlet and the old road to it
# ---------------------------------------------------------------------------

## Picks the hamlet: a dry, flat cell settings.hamlet_dist cells from the
## fire (nearest settings.hamlet_dist_best) that the
## road reaches cheaply (few climbs, no river to bridge, no long detour) and
## on which it passes through a stretch of forest, preferably meadow, plus a
## neighbour cell for more huts.
func _plan_hamlet(taken: Dictionary) -> void:
	if hearth_cell < 0:
		return
	var cs := gen.settings.cell_size
	var dist := gen.settings.hamlet_dist
	var highland := gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	var best := -1
	var best_s := INF
	for c in gen.cells:
		if taken.has(c.id) or c.rim or c.has_river or c.land_share < 0.999 or not _suitable(c, false):
			continue
		var d := c.centroid.distance_to(center) / cs
		var wanted := gen.settings.hamlet_at * cs
		if wanted != Vector2.ZERO and c.centroid.distance_to(wanted) > cs * 2.0:
			continue
		if wanted == Vector2.ZERO and (d < dist.x or d > dist.y):
			continue
		var a := _road_node_toward(center, c.centroid)
		var b := _road_node_toward(c.centroid, center)
		var path := gen.road_path(a, b)
		if path.is_empty() and wanted == Vector2.ZERO:
			continue
		var crossing := _crosses_water(path)
		if crossing and not highland:
			continue # (no bridges yet)
		var cost := 0.0
		for e in path:
			cost += gen.road_edge_cost[e]
		var s := cost / (d * cs) + absf(d - gen.settings.hamlet_dist_best) * 0.6
		if c.terrain != Cell.Terrain.MEADOW and c.terrain != Cell.Terrain.FLOWERS:
			s += 0.4
		if highland:
			s = c.centroid.distance_to(wanted) / cs
		else:
			var forest := _forest_share(path)
			s += 2.0 if forest < ROAD_FOREST else 0.0
			s -= minf(forest, 0.6) * 4.0
		var room := 0
		for nb in c.neighbors:
			var o := gen.cells[nb]
			if not taken.has(nb) and _suitable(o, true):
				room += 1
			# Woods on the camera side (+Z) would hide the huts (a little:
			# the road through the woods matters more).
			if o.centroid.y > c.centroid.y and (o.terrain == Cell.Terrain.FOREST \
					or o.terrain == Cell.Terrain.LUSH_FOREST):
				s += 0.15
		if room == 0:
			s += 1.0
		if s < best_s:
			best_s = s
			best = c.id
	if best < 0:
		return
	var ids: Array[int] = [best]
	taken[best] = true
	var front := gen.cells[best].centroid
	var away := (front - center).normalized()
	# The town round the well's cell: flat, dry cells touching it (the more
	# of it the better), away from the old road in.
	var town := PLACES.hamlet_cells(gen.settings, HAMLET)
	while ids.size() < town.size():
		var next := _pick_adjacent(ids, taken, func(c: Cell) -> float:
			if c.has_river or c.rim or not _suitable(c, true):
				return -1.0
			var touch := 0
			for nb in c.neighbors:
				if ids.has(nb):
					touch += 1
			var s := 1.0 if c.terrain == Cell.Terrain.MEADOW or c.terrain == Cell.Terrain.FLOWERS else 0.6
			s += 0.4 * (touch - 1) + 0.5 * (c.centroid - front).normalized().dot(away)
			return maxf(s, 0.05))
		if next < 0:
			break
		ids.append(next)
		taken[next] = true
	for i in ids.size():
		var c := gen.cells[ids[i]]
		c.cell_type = Buildings.CellType.SETTLEMENT
		for b: String in town[i]:
			c.buildings.append(b)
		c.terrain = Cell.Terrain.MEADOW
		cells[c.id] = true
		taken[c.id] = true
		hamlet_ids.append(c.id)
		hamlet_walled.append(c.id)
	hamlet_center = front
	_plan_hamlet_work(ids, taken)


## The town's work outside its wall (HAMLET): a farm on a meadow by it with
## fields next to the farm, a woodcamp in the woods by it, a reedcamp in a
## bog or at the water by it - each where there is such a cell - and the
## footpaths out to them, from the town cell they touch (gate_ways).
func _plan_hamlet_work(town: Array[int], taken: Dictionary) -> void:
	var open := func(c: Cell) -> bool:
		return c.playable and not c.rim and not c.has_river and c.land_share >= 0.95
	var meadow := [Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS, Cell.Terrain.FIELD]
	var around := town.duplicate()
	# The farm: the meadow by the town with the most room for fields round
	# it (sharing a good stretch of border), its fields there. Where the
	# town has no meadow by it, open woods cleared for them (worth less).
	var worth := func(o: Cell) -> float:
		if not open.call(o) or wet_share(o) >= 0.03:
			return 0.0
		return 1.0 if o.terrain in meadow else (0.4 if o.terrain == Cell.Terrain.LUSH_FOREST else 0.0)
	var farm := -1
	var farm_s := 0.0
	for t in town:
		for nb in gen.cells[t].neighbors:
			var c := gen.cells[nb]
			if taken.has(nb) or float(worth.call(c)) <= 0.0 or not _suitable(c, true):
				continue
			var room := 0.0
			for o in c.neighbors:
				if not taken.has(o) and _shared_len(c, o) >= FIELD_TOUCH:
					room += float(worth.call(gen.cells[o]))
			if room <= 0.0:
				continue # (a farm without a field to it)
			var sc := float(worth.call(c)) * 2.0 + minf(room, HAMLET_FIELDS) - c.centroid.distance_to(hamlet_center) * 0.001
			if sc > farm_s:
				farm_s = sc
				farm = nb
	if farm >= 0:
		var c := gen.cells[farm]
		c.cell_type = Buildings.CellType.AGRICULTURE
		c.buildings.append("farm")
		c.terrain = Cell.Terrain.MEADOW
		_take_hamlet_cell(farm, taken, true)
		hamlet_farm = farm
		around.append(farm)
		var near: Array[int] = [farm]
		for i in HAMLET_FIELDS:
			var f := -1
			var f_s := 0.0
			for n in near:
				for o in gen.cells[n].neighbors:
					var w: float = worth.call(gen.cells[o])
					if taken.has(o) or w <= 0.0:
						continue
					var touch := _shared_len(gen.cells[o], n)
					if touch >= FIELD_TOUCH and touch * w > f_s:
						f_s = touch * w
						f = o
			if f < 0:
				break
			var fc := gen.cells[f]
			fc.cell_type = Buildings.CellType.FIELDS
			fc.terrain = Cell.Terrain.FIELD
			fc.field_grow = 1.0
			_take_hamlet_cell(f, taken, true)
			hamlet_fields.append(f)
			near.append(f)
			around.append(f)
	# The woodcamp: in the woods (its trees stand: not the village's cells).
	var wood := _pick_adjacent(around, taken, func(c: Cell) -> float:
		if not open.call(c) or not c.terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST]:
			return -1.0
		return 1.0 if c.terrain == Cell.Terrain.FOREST else 0.7)
	if wood >= 0:
		var c := gen.cells[wood]
		c.cell_type = Buildings.CellType.WOODLAND
		c.buildings.append("woodcamp")
		c.terrain = Cell.Terrain.FOREST
		_take_hamlet_cell(wood, taken, false)
	# The reedcamp: in a bog, else at the water.
	var reed := _pick_adjacent(around, taken, func(c: Cell) -> float:
		if not c.playable or c.rim or c.has_river or c.land_share < 0.6:
			return -1.0
		if c.terrain == Cell.Terrain.SWAMP:
			return 1.0
		var w := wet_share(c)
		return 0.8 if w >= 0.03 and w <= 0.55 else -1.0)
	if reed >= 0:
		var c := gen.cells[reed]
		c.cell_type = Buildings.CellType.SHORE
		c.buildings.append("reedcamp")
		_take_hamlet_cell(reed, taken, true)
	if gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS:
		var peat := _pick_adjacent(around, taken, func(c: Cell) -> float:
			if c.terrain != Cell.Terrain.SWAMP or not _suitable(c, true):
				return -1.0
			return 1.0 + wet_share(c))
		if peat >= 0:
			var c := gen.cells[peat]
			c.cell_type = Buildings.CellType.SETTLEMENT
			c.buildings.append("digpit")
			_take_hamlet_cell(peat, taken, true)
	# The footpaths out: from the town cell each touches (a gate between),
	# else from the farm or field it touches.
	for id in hamlet_out:
		if hamlet_fields.has(id):
			continue
		var to := gen.cells[id].centroid
		var from := -1
		var best_d := INF
		for pass_ in 2: # (a town cell first: the way out of the town)
			for t in (hamlet_walled if pass_ == 0 else PackedInt32Array(around)):
				var d := gen.cells[t].centroid.distance_to(to)
				if t != id and gen.cells[id].neighbors.has(t) and d < best_d:
					best_d = d
					from = t
			if from >= 0:
				break
		if from < 0:
			continue
		var at := hamlet_center if from == hamlet_walled[0] else gen.cells[from].centroid
		if hamlet_walled.has(from):
			gate_ways.append(at)
			gate_ways.append(to)
		else:
			_hamlet_trails.append(at)
			_hamlet_trails.append(to)


## How long a stretch of border cell `c` shares with cell `nb` (m).
static func _shared_len(c: Cell, nb: int) -> float:
	var n := c.outline.size()
	var l := 0.0
	for k in n:
		if c.outline_labels[k] == nb:
			l += c.outline[k].distance_to(c.outline[(k + 1) % n])
	return l


## A cell of the town's work outside its wall: the hamlet's (no orders
## there), taken; `clear`: the village's ground too (no trees on it).
func _take_hamlet_cell(id: int, taken: Dictionary, clear: bool) -> void:
	taken[id] = true
	hamlet_ids.append(id)
	hamlet_out.append(id)
	if clear:
		cells[id] = true


## The old road from the village to the hamlet (built on the road graph, so
## walkers prefer it and trees and grass keep off it), plus footpaths from
## its ends to the fire and the well. Its middle stretch runs through woods.
func _plan_road(taken: Dictionary) -> void:
	var a := _road_node_toward(center, hamlet_center)
	var b := _road_node_toward(hamlet_center, center)
	road_edges = gen.road_path(a, b)
	if road_edges.is_empty():
		return
	gen.build_roads(road_edges)
	gen.trodden.append(center)
	gen.trodden.append(gen.road_nodes[a])
	gen.trodden.append(hamlet_center)
	gen.trodden.append(gen.road_nodes[b])
	if gen.settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		_plant_road_woods(taken, road_edges, ROAD_WOODS)


## The roads and trails of the map's layout (settings.old_roads, old_trails).
func _lay_old_roads() -> void:
	var cs := gen.settings.cell_size
	for way in gen.settings.old_roads:
		var cur := -1
		for q in way:
			var n := gen.nearest_road_node(q * cs, cs * 2.0)
			# (A point no road can reach is passed over.)
			var path := gen.road_path(cur, n) if cur >= 0 else PackedInt32Array()
			gen.build_roads(path)
			if cur < 0 or not path.is_empty():
				cur = n
	gen.road_tails.clear()
	for way in gen.settings.road_tails:
		var line := PackedVector2Array()
		var ends := {} # (road nodes with one road only: where it stops)
		for e: int in gen.roads:
			for n: int in [gen.road_edge_a[e], gen.road_edge_b[e]]:
				ends[n] = int(ends.get(n, 0)) + 1
		var from := way[0] * cs
		for n: int in ends:
			if ends[n] == 1 and gen.road_nodes[n].distance_to(way[0] * cs) < cs * 1.5:
				from = gen.road_nodes[n]
		line.append(from)
		for k in range(1, way.size()):
			line.append(way[k] * cs)
		gen.road_tails.append(LandGenerator._chaikin(line, 3))
	for way in gen.settings.old_trails:
		for k in way.size() - 1:
			gen.trodden.append(way[k] * cs)
			gen.trodden.append(way[k + 1] * cs)


## The long road in (settings.road_in_sweep): from the rim on the side
## settings.road_in_from turns away from the hamlet, round the village on a
## ring (ROAD_IN_RING) and in to the fire cell - cheapest road graph paths
## between points steering it, so it follows the land. Its middle runs
## through woods (ROAD_IN_WOODS: there is wood to gather by it).
func _plan_road_in(taken: Dictionary) -> void:
	var reach := 0.0
	for p in gen.road_nodes:
		reach = maxf(reach, p.distance_to(center))
	var away := (hamlet_center - center).angle() if not hamlet_ids.is_empty() else 0.0
	var from := away + deg_to_rad(gen.settings.road_in_from)
	var sweep := deg_to_rad(gen.settings.road_in_sweep)
	var stops := PackedInt32Array()
	stops.append(_rim_node(from, reach))
	for k in ROAD_IN_STEPS + 1:
		var a := from + sweep * k / float(ROAD_IN_STEPS)
		var n := gen.nearest_road_node(center + Vector2.from_angle(a) * reach * ROAD_IN_RING, reach)
		if n >= 0 and n != stops[stops.size() - 1]:
			stops.append(n)
	var last := gen.road_nodes[stops[stops.size() - 1]]
	stops.append(_road_node_toward(center, last))
	var cur := stops[0]
	road_in_line.append(gen.road_nodes[cur])
	for i in range(1, stops.size()):
		for e in gen.road_path(cur, stops[i]):
			var line := gen.road_edge_line[e]
			var forward := gen.road_edge_a[e] == cur
			cur = gen.road_edge_b[e] if forward else gen.road_edge_a[e]
			road_in_edges.append(e)
			for k in range(1, line.size()):
				road_in_line.append(line[k] if forward else line[line.size() - 1 - k])
	if road_in_edges.is_empty():
		return
	gen.build_roads(road_in_edges)
	gen.trodden.append(center)
	gen.trodden.append(gen.road_nodes[cur])
	if gen.settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		_plant_road_woods(taken, road_in_edges, ROAD_IN_WOODS)
	_plan_road_in_clearing()


## The clearing by the road in (ROAD_IN_CLEARING_AT, in its woods): on the
## side of the road with the most dry, playable ground round it.
func _plan_road_in_clearing() -> void:
	var at: Array = road_in_at(ROAD_IN_CLEARING_AT)
	var p: Vector2 = at[0]
	var side := (at[1] as Vector2).orthogonal()
	var yaw := deg_to_rad(ROAD_IN_VIEW_YAW)
	var to_cam := Vector2(sin(yaw), cos(yaw))
	var best_s := -INF
	for sign in [1.0, -1.0]:
		var c: Vector2 = p + side * sign * ROAD_IN_CLEARING_OFF
		var s := -10.0 if gen.is_water(c, 0.3) else 0.0
		if (c - p).dot(to_cam) < 0.0:
			s += 3.0 # beyond the road, seen across it
		for k in 16:
			var q := c + Vector2.from_angle(k * TAU / 16.0) * ROAD_IN_CLEARING_R * 0.85
			var id := gen.cell_at(q)
			if id < 0 or not gen.cells[id].playable or gen.is_water(q, 0.3):
				s -= 1.0
		if s > best_s:
			best_s = s
			road_in_clearing = Vector3(c.x, c.y, ROAD_IN_CLEARING_R)
	road_in_clearing_at = ROAD_IN_CLEARING_AT
	var view := Vector2(road_in_clearing.x, road_in_clearing.y) + to_cam * ROAD_IN_CLEARING_R * ROAD_IN_CLEARING_VIEW.x
	road_in_clearing_view = Vector3(view.x, view.y, ROAD_IN_CLEARING_R * ROAD_IN_CLEARING_VIEW.y)
	gen.trodden_yards.append(Vector3(road_in_clearing.x, road_in_clearing.y,
		ROAD_IN_CLEARING_R * ROAD_IN_CLEARING_YARD))


## The road node farthest out (`reach` at most) toward angle `a` from the
## village: where the land meets the rim that way.
func _rim_node(a: float, reach: float) -> int:
	var dir := Vector2.from_angle(a)
	var best := -1
	var best_s := -INF
	for i in gen.road_nodes.size():
		var v := gen.road_nodes[i] - center
		var along := v.dot(dir)
		# Far out along the ray, little off to its side.
		var s := along - absf(v.cross(dir)) * 1.5
		if along > reach * 0.5 and s > best_s and v.length() <= reach * ROAD_IN_START:
			best_s = s
			best = i
	return best if best >= 0 else gen.nearest_road_node(center + dir * reach, reach)


## How far along the road in (0..1, by length) the point on it nearest `p`
## lies, and how far off it `p` is: Vector2(share, distance).
func road_in_progress(p: Vector2) -> Vector2:
	var total := 0.0
	var best_d := INF
	var best_at := 0.0
	for k in road_in_line.size() - 1:
		var a := road_in_line[k]
		var b := road_in_line[k + 1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := q.distance_to(p)
		if d < best_d:
			best_d = d
			best_at = total + a.distance_to(q)
		total += a.distance_to(b)
	return Vector2(best_at / maxf(total, 0.001), best_d)


## The point on the road in at share `t` of its length (0 the rim, 1 the
## village), and the way it runs there: [point, direction].
func road_in_at(t: float) -> Array:
	var total := 0.0
	for k in road_in_line.size() - 1:
		total += road_in_line[k].distance_to(road_in_line[k + 1])
	var want := clampf(t, 0.0, 1.0) * total
	for k in road_in_line.size() - 1:
		var a := road_in_line[k]
		var b := road_in_line[k + 1]
		var l := a.distance_to(b)
		if want <= l or k == road_in_line.size() - 2:
			return [a.lerp(b, clampf(want / maxf(l, 0.001), 0.0, 1.0)), (b - a).normalized()]
		want -= l
	return [center, Vector2.RIGHT]


## Length of the road in (map units).
func road_in_length() -> float:
	var total := 0.0
	for k in road_in_line.size() - 1:
		total += road_in_line[k].distance_to(road_in_line[k + 1])
	return total


## Dark forest in the open cells on both sides of a road's stretch `span`
## (share of its length), so it always crosses a wood. Settled cells, the
## village's clearings and ponds stay as they are; swamp cells may turn
## (each remaining swamp still gets its nest, see Nests).
func _plant_road_woods(taken: Dictionary, edges: PackedInt32Array, span: Vector2) -> void:
	var lens := PackedFloat32Array()
	var total := 0.0
	for e in edges:
		var line := gen.road_edge_line[e]
		var l := 0.0
		for k in line.size() - 1:
			l += line[k].distance_to(line[k + 1])
		lens.append(l)
		total += l
	var at := 0.0
	for i in edges.size():
		var mid := (at + lens[i] * 0.5) / maxf(total, 0.001)
		at += lens[i]
		if mid < span.x or mid > span.y:
			continue
		var line := gen.road_edge_line[edges[i]]
		for k in line.size() - 1:
			var m := (line[k] + line[k + 1]) * 0.5
			var side := (line[k + 1] - line[k]).orthogonal().normalized() * 1.5
			for p: Vector2 in [m + side, m - side]:
				var id := gen.cell_at(p)
				if id < 0 or taken.has(id) or cells.has(id):
					continue
				var c := gen.cells[id]
				if c.playable and not c.rim and c.terrain in [Cell.Terrain.MEADOW,
						Cell.Terrain.FLOWERS, Cell.Terrain.LUSH_FOREST, Cell.Terrain.FIELD,
						Cell.Terrain.SWAMP]:
					c.terrain = Cell.Terrain.FOREST


## Share of a road's length (edge ids) with woods on both sides: dark forest
## counts fully, the looser lush forest half.
func _forest_share(edges: PackedInt32Array) -> float:
	var total := 0.0
	var wooded := 0.0
	for e in edges:
		var line := gen.road_edge_line[e]
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var seg := a.distance_to(b)
			var side := (b - a).orthogonal().normalized() * 1.5
			var m := (a + b) * 0.5
			total += seg
			wooded += seg * minf(_forest_at(m + side), _forest_at(m - side))
	return wooded / maxf(total, 0.001)


## Whether a road (edge ids) runs through a river or pond anywhere.
func _crosses_water(edges: PackedInt32Array) -> bool:
	for e in edges:
		for p in gen.road_edge_line[e]:
			if gen.is_water(p, 0.0):
				return true
	return false


## How wooded the cell at p is: 1 dark forest, 0.5 lush forest, else 0.
func _forest_at(p: Vector2) -> float:
	var id := gen.cell_at(p)
	if id < 0:
		return 0.0
	match gen.cells[id].terrain:
		Cell.Terrain.FOREST:
			return 1.0
		Cell.Terrain.LUSH_FOREST:
			return 0.5
	return 0.0


## The road node on the border of the cell around `from` that lies closest
## to `to` (where a road from there toward `to` sets off).
func _road_node_toward(from: Vector2, to: Vector2) -> int:
	var r := gen.settings.cell_size * 0.8
	var best := -1
	var best_d := INF
	for i in gen.road_nodes.size():
		var p := gen.road_nodes[i]
		if p.distance_to(from) > r:
			continue
		var d := p.distance_to(to)
		if d < best_d:
			best_d = d
			best = i
	return best if best >= 0 else gen.nearest_road_node(from, r * 3.0)


# ---------------------------------------------------------------------------
# Building slots
# ---------------------------------------------------------------------------

## Where buildings of `type` go in cell c: one spot per slot (at most
## Buildings.slots(type)) on the cell's dry land, so the count is how many
## slots the cell really has. Found by test-placing the type's fullest
## starting set (_slot_set, biggest first) with the same search that places
## the buildings later, which then starts at these spots. Cached per map.
func slot_points(c: Cell, type: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s in _slots(c, type):
		out.append(Vector2(s.x, s.y))
	return out


## Slots as Vector3(x, z, yaw): the spot and the turn its building was
## tested with (the build reuses both, so the test placement repeats).
func _slots(c: Cell, type: int) -> PackedVector3Array:
	var key := c.id * 16 + type
	if _slot_cache.has(key):
		return _slot_cache[key]
	var out := PackedVector3Array()
	var tested: Array[String] = []
	var set := _slot_set(type)
	if not set.is_empty() and c.playable and c.terrain != Cell.Terrain.LAKE and not c.land.is_empty():
		var area := build_area(c)
		if area.size() >= 3:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector2i(gen.settings.world_seed, key))
			var shore := type == Buildings.CellType.SHORE
			var base := _slot_base(c, shore)
			var n := set.size()
			var placed: Array = gen.cliff_footprints.get(c.id, []).duplicate()
			placed.append_array(_way_feet(c))
			for i in n:
				var b: String = set[i]
				var path := _variants_by_size(b, _platform_hut(c, b))[0]
				var sc := gen.settings.cell_size / 6.0 * SCALE * _style_scale(b)
				var st: Resource = BuildingGen.style(b)
				var facing: float = st.yaw if st else 0.0
				_slot_test = Vector2i(key, i)
				var spot := _find_spot(c, area, path, sc, base + TAU * i / n, n == 1, rng, placed,
					true, facing, shore)
				_slot_test = Vector2i(-1, -1)
				if _scan_pending:
					return PackedVector3Array() # out of time (slots_ready): not cached yet
				if spot.is_empty() and path == SHORE_HUT:
					continue # no open water: the other shore buildings may still fit
				if spot.is_empty() and b != set[n - 1]:
					# The set's bigger building doesn't fit any more: the
					# smallest may (the user, 2026-12-22: ground that looks
					# buildable takes what fits). Its own search (index n + i).
					b = set[n - 1]
					path = _variants_by_size(b, _platform_hut(c, b))[0]
					sc = gen.settings.cell_size / 6.0 * SCALE * _style_scale(b)
					st = BuildingGen.style(b)
					facing = st.yaw if st else 0.0
					_slot_test = Vector2i(key, n + i)
					spot = _find_spot(c, area, path, sc, base + TAU * i / n, n == 1, rng, placed,
						true, facing, shore)
					_slot_test = Vector2i(-1, -1)
					if _scan_pending:
						return PackedVector3Array()
				if spot.is_empty():
					break
				placed.append(spot[2])
				out.append(Vector3(spot[0].x, spot[0].y, spot[1]))
				tested.append(b)
	_slot_cache[key] = out
	_slot_builds[key] = tested
	_scans.erase(key)
	_waiting.erase(key)
	return out


## The running slot test's search for its building (_slot_test), made by
## `make` the first time; it goes on from where it stopped.
func _test_search(make: Callable) -> RefCounted:
	var per: Dictionary = _scans.get_or_add(_slot_test.x, {})
	if not per.has(_slot_test.y):
		per[_slot_test.y] = make.call()
	return per[_slot_test.y]


## Goes on with a slot test's search (ShoreScan or SpotSearch) until it is
## done (true) or past `deadline` (false; 0: no limit).
func _run_search(s: RefCounted, deadline: int) -> bool:
	return _shore_scan(s, deadline) if s is ShoreScan else _spot_search(s, deadline)


## Works on cell c's slots of `type` until `deadline` (Time.get_ticks_usec):
## true once they are cached (slot_points etc. then answer at once), false
## if time ran out - call again later, it goes on where it stopped. The
## search for a fishers hut spot on the bank takes up to 150 ms, a building
## that fits nowhere 25 ms, so callers that can wait (BuildSpots) spread
## them over frames this way.
func slots_ready(c: Cell, type: int, deadline: int) -> bool:
	var key := c.id * 16 + type
	if _slot_cache.has(key):
		return true
	# On with the search it left off first, without setting the slot test
	# up again (that alone can take up the time).
	if _waiting.has(key):
		if not _run_search(_waiting[key], deadline):
			return false
		_waiting.erase(key)
	_deadline = deadline
	_scan_pending = false
	_slots(c, type)
	_deadline = 0
	var done := not _scan_pending
	if not done:
		_waiting[key] = _scan_waiting
	_scan_pending = false
	return done


## Whether cell c's slots of `type` were worked out already.
func knows_slots(c: Cell, type: int) -> bool:
	return _slot_cache.has(c.id * 16 + type)


## The cell's ground changed (a huge rock): its slots are searched anew.
func forget_slots(c: Cell) -> void:
	for type: int in Buildings.SLOTS:
		for known: Dictionary in [_slot_cache, _slot_builds, _scans, _waiting]:
			known.erase(c.id * 16 + type)
	_own_slots.erase(c.id)


## Spots for a building without a cell type of its own (storage, pantry:
## Buildings.is_storage) in cell c: where one really fits on its own, up to
## Buildings.slots(SETTLEMENT), searched like _slots. Cached per cell.
func own_slots(c: Cell, b: String) -> PackedVector3Array:
	var per: Dictionary = _own_slots.get_or_add(c.id, {})
	if per.has(b):
		return per[b]
	var out := PackedVector3Array()
	var area := build_area(c)
	if c.playable and c.terrain != Cell.Terrain.LAKE and area.size() >= 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(gen.settings.world_seed, c.id * 16 + 15))
		var n := Buildings.slots(Buildings.CellType.SETTLEMENT)
		var base := _slot_base(c, false)
		var placed: Array = gen.cliff_footprints.get(c.id, []).duplicate()
		placed.append_array(_way_feet(c))
		var path := _variants_by_size(b)[0]
		var sc := gen.settings.cell_size / 6.0 * SCALE * _style_scale(b)
		var st: Resource = BuildingGen.style(b)
		var facing: float = st.yaw if st else 0.0
		for i in n:
			var spot := _find_spot(c, area, path, sc, base + TAU * i / n, n == 1, rng, placed, true, facing)
			if spot.is_empty():
				break
			placed.append(spot[2])
			out.append(Vector3(spot[0].x, spot[0].y, spot[1]))
	per[b] = out
	return out
var _own_slots := {} # cell id -> {building: PackedVector3Array} (own_slots)


## Where building b goes for each free slot of cell c (fit_near; the farm
## is longer than the slots are laid for: about where the slot is).
func slots_for(c: Cell, b: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for at in free_slots(c, Buildings.PLACEABLE[b].type):
		var spot := fit_near(c.id, b, at)
		if spot != Vector3.INF:
			out.append(spot)
	return out


## How far (m) a building may stand off the slot it was ordered on when it
## does not fit on it exactly (the user, 2026-12-27: "all shift to fit"; the
## slots are laid for a bog pit and huts, the ones on the bank for a fishers
## hut or a reed camp).
const FIT_NEAR_REACH := [0.6, 1.2, 1.8]


## Building b may stand a little off its slot: all but those that search the
## shoreline by themselves, and a story's own (a camp in the wild, a bridge).
static func shifts(b: String) -> bool:
	return not (b in ["fishers", "boatyard", "sawmill"] or Buildings.is_wild(b))


## Where building b ordered on slot `at` stands: on it, else (shifts) the
## nearest spot round it it fits (Vector3(x, z, yaw)); INF: nowhere.
func fit_near(cell_id: int, b: String, at: Vector3) -> Vector3:
	if fits_at(cell_id, b, at):
		return at
	if not shifts(b):
		return Vector3.INF
	# (What is the same for every try is worked out once: _site_frame.)
	var frame := _site_frame(cell_id, b)
	if frame.is_empty():
		return Vector3.INF
	for r: float in FIT_NEAR_REACH:
		for k in 8:
			var d := Vector2.from_angle(TAU * k / 8.0 + r) * r
			var q := Vector3(at.x + d.x, at.y + d.y, at.z)
			if gen.cell_at(Vector2(q.x, q.y)) == cell_id and not _site_spot(cell_id, b, q, frame).is_empty():
				return q
	return Vector3.INF


## Slots of cell c taken: its buildings (storage aside) and a field on part
## of it (field_size).
func slots_used(c: Cell) -> int:
	var n := c.buildings.size() - Buildings.storage_count(c.buildings)
	if gen.field_parts.has(c.id):
		n += field_size(c.id)
	return n


## own_slots that are free right now: the building still fits there exactly,
## beside what stands and is planned.
func free_own_slots(c: Cell, b: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in own_slots(c, b):
		if fits_at(c.id, b, s):
			out.append(s)
	return out


## How many buildings of `type` fit in cell c (0..Buildings.slots(type)).
func slot_capacity(c: Cell, type: int) -> int:
	return _slots(c, type).size()


## Where a cell's buildings may stand: its largest land piece, inset a little.
func build_area(c: Cell) -> PackedVector2Array:
	var inset := gen.settings.cell_size * 0.03
	if c.land.is_empty():
		return PackedVector2Array()
	if c.land[0] == c.outline:
		return VegetationMasks._inset(c.outline, inset)
	var best := PackedVector2Array()
	var best_a := 0.0
	for r in Geometry2D.offset_polygon(c.land[0], -inset):
		if Geometry2D.is_polygon_clockwise(r):
			continue
		var a := absf(LandGenerator.polygon_area(r))
		if a > best_a:
			best_a = a
			best = r
	return best


## The buildings a full cell of this type holds, biggest first: its fullest
## (then roomiest) starting set, padded to Buildings.slots(type) with its
## smallest building. E.g. settlement: digpit, hut, hut.
static func _slot_set(type: int) -> Array[String]:
	var best: Array[String] = []
	var best_a := 0.0
	for def: Dictionary in Buildings.SLOT_SETS:
		if def.type != type:
			continue
		var a := 0.0
		for b: String in def.buildings:
			a += _footprint_area(b)
		if def.buildings.size() > best.size() or (def.buildings.size() == best.size() and a > best_a):
			best.assign(def.buildings)
			best_a = a
	best.sort_custom(func(x: String, y: String) -> bool: return _footprint_area(x) > _footprint_area(y))
	var n := Buildings.slots(type)
	while not best.is_empty() and best.size() < n:
		best.append(best[best.size() - 1])
	var out: Array[String] = []
	if n > 0:
		out.assign(best.slice(0, n)) # (slice and [] come back untyped)
	return out


## Mesh paths of a building's variants, smallest footprint first. Slots are
## tested with the smallest; the build falls back to it when the variant it
## rolled does not fit the slot.
static func _variants_by_size(b: String, platform_only := false) -> Array[String]:
	var path: String = Buildings.DEFS[b].mesh
	var out: Array[String] = []
	if not Buildings.DEFS[b].has("variants"):
		out.append(path)
		return out
	for v in int(Buildings.DEFS[b].variants):
		if platform_only and b == "hut" and v < 2:
			continue
		out.append(path + "/%d" % v)
	out.sort_custom(func(x: String, y: String) -> bool:
		var fx := _footprint(x)
		var fy := _footprint(y)
		return fx.x * fx.y < fy.x * fy.y)
	return out


## Swamp and shore huts use the deck-and-stilts variants (2-3).
## Builds the models the slot tests measure (every variant of the slot
## sets' buildings) now, while the map loads: the first test would take
## ~30 ms more for them in play.
static func warm_slot_models() -> void:
	for def: Dictionary in Buildings.SLOT_SETS:
		for b: String in def.buildings:
			for path in _variants_by_size(b):
				_footprint(path)


func _platform_hut(c: Cell, b: String) -> bool:
	if b != "hut":
		return false
	var wet := wet_share(c)
	return c.terrain == Cell.Terrain.SWAMP or (wet >= 0.03 and wet <= 0.55)


static func _footprint_area(b: String) -> float:
	var f := _footprint(_variants_by_size(b)[0]) * _style_scale(b)
	return f.x * f.y


## Direction the first slot points: toward the water at the shore, else
## toward the map center (where the village sits).
func _slot_base(c: Cell, shore: bool) -> float:
	if shore:
		var wd := _wet_dir(c)
		if wd != Vector2.ZERO:
			return wd.angle()
	return (-c.land_center).angle()


## Share of a cell's area that is water.
func wet_share(c: Cell) -> float:
	return _wet_share(c)


func _add_meadow_clearings(taken: Dictionary) -> void:
	var origins: Array[int] = []
	for id in settlement_cells:
		origins.append(id)
	var clearings: Array[int] = []
	for i in 3:
		var meadow := _pick_adjacent(origins, taken, func(c: Cell) -> float:
			if not _suitable(c, false):
				return -1.0
			var score := 0.5 if c.terrain == Cell.Terrain.FOREST else 1.0
			for nb in c.neighbors:
				if clearings.has(nb):
					return score - 0.25
			return score)
		if meadow < 0:
			break
		taken[meadow] = true
		clearings.append(meadow)
		gen.cells[meadow].terrain = Cell.Terrain.MEADOW


## Water at p: a lake (below the water level) or a river over the ground.
func _wet(p: Vector2) -> bool:
	return gen.is_water(p, 0.05)


## Share of a cell's area that is water (sampled between center and outline).
func _wet_share(c: Cell) -> float:
	var n := 0
	var wet := 0
	for p in c.outline:
		for k: float in [0.25, 0.55, 0.85]:
			n += 1
			if _wet(c.centroid.lerp(p, k)):
				wet += 1
	return float(wet) / maxf(n, 1)


## Direction from a cell's center toward its water (ZERO if dry).
func _wet_dir(c: Cell) -> Vector2:
	var sum := Vector2.ZERO
	for p in c.outline:
		for k: float in [0.4, 0.7, 1.0]:
			var q := c.centroid.lerp(p, k)
			if _wet(q):
				sum += (q - c.centroid).normalized()
	return sum.normalized() if sum.length() > 0.01 else Vector2.ZERO


func _by_distance(ids: PackedInt32Array, from: Vector2) -> Array:
	var arr := Array(ids)
	arr.sort_custom(func(a: int, b: int) -> bool:
		return gen.cells[a].centroid.distance_to(from) < gen.cells[b].centroid.distance_to(from))
	return arr


func _free_neighbors(c: Cell, taken: Dictionary) -> int:
	var n := 0
	for nb in c.neighbors:
		var o := gen.cells[nb]
		if not taken.has(nb) and o.playable and o.land_share >= FIELD_LAND and o.terrain != Cell.Terrain.LAKE:
			n += 1
	return n


## Best-scoring free cell adjacent to any of `ids` (score < 0 = unusable).
func _pick_adjacent(ids: Array[int], taken: Dictionary, score: Callable) -> int:
	var best := -1
	var best_s := -1.0
	for id in ids:
		for nb in gen.cells[id].neighbors:
			if taken.has(nb):
				continue
			var s: float = score.call(gen.cells[nb])
			# Prefer cells close to the fire on ties.
			s -= gen.cells[nb].centroid.distance_to(gen.cells[ids[0]].centroid) * 0.001
			if s > best_s:
				best_s = s
				best = nb
	return best if best_s >= 0.0 else -1


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func build(p_gen: LandGenerator) -> void:
	gen = p_gen
	for c in get_children():
		c.queue_free()
	clear_spots.clear()
	open_spots.clear()
	for cs: Vector3 in [road_in_clearing, road_in_clearing_view]:
		if cs.z > 0.0:
			clear_spots.append([Vector2(cs.x, cs.y), cs.z])
	buildings.clear()
	holes.clear()
	deco_footprints.clear()
	_solid.clear()
	deco_footprints.append_array(gen.cliff_solids)
	_solid.append_array(gen.cliff_solids)
	_site_shapes.clear()
	_shore_cache.clear()
	_yard_cache.clear()
	_yard_scans.clear()
	_yard_fits.clear()
	ruins.clear() # (their nodes went with the children)
	if hearth_cell < 0:
		return
	var s := gen.settings
	var rng := RandomNumberGenerator.new()
	rng.seed = s.world_seed + 4242
	var sc := s.cell_size / 6.0 * SCALE
	fire_pos = Vector2.INF
	var placed: Array = [] # [Vector2 pos, float radius]
	for id in plan_ids:
		_build_cell(id, rng, placed, sc, buildings)
	# The hamlet: a well in the middle, then its buildings around it (on its
	# own dice: the town can change without moving the ruins').
	if not hamlet_ids.is_empty():
		var town_rng := RandomNumberGenerator.new()
		town_rng.seed = s.world_seed + 4343
		if s.map_type != LandSettings.MapType.LAKE_TOWN: # (Aremol: its hall)
			_place(WELL, hamlet_center, deg_to_rad(20.0), sc, placed, 0.75 * sc)
			_contact_shadow(_last_node)
			deco_footprints.append(_circle(hamlet_center, 0.6 * sc))
		var lake_town := s.map_type == LandSettings.MapType.LAKE_TOWN
		for id in hamlet_ids:
			var bs := gen.cells[id].buildings
			if bs.is_empty() or (lake_town and bs.all(func(x: String) -> bool: return AREMOL_RIM.has(x))):
				continue # (Aremol's rim buildings: with the townhouses)
			_build_cell(id, town_rng, placed, sc, hamlet_buildings)
		_build_town_houses(s.world_seed + 4545, sc, placed)
		# Not the clan's, but solid: walkers and grass keep off them.
		for hb in hamlet_buildings:
			var grown := Geometry2D.offset_polygon(hb.footprint, 0.3)
			if not grown.is_empty():
				deco_footprints.append(grown[0])
				for pl in places:
					if bool(pl.get("hamlet", false)):
						pl.deco.append(grown[0])
		_fence_hamlet_fields()
	Places.build(self, placed, sc)
	if ruined:
		_build_ruins(rng)


## Aremol's decks (hamlet_ids, LAKE_TOWN) packed with townhouses round its
## hall: one mesh; walkers pass through them (TownHouses: passages), the
## clan's buildings keep off (_solid).
func _build_town_houses(seed_: int, sc: float, placed: Array) -> void:
	town_houses.clear()
	town_homes = 0
	town_piers.clear()
	if gen.settings.map_type != LandSettings.MapType.LAKE_TOWN or gen.decks.is_empty():
		return
	var rim := _place_rim_buildings(sc, placed)
	var solids: Array = []
	for hb in hamlet_buildings:
		if not AREMOL_RIM.has(hb.def_id):
			solids.append(hb.footprint)
	town_houses = TownHouses.plan(gen, hamlet_ids, solids, seed_, rim)
	var all := town_houses.duplicate()
	for pier in town_piers:
		solids.append(TownHouses.landing(pier.spot))
	all.append_array(TownHouses.clutter(gen, hamlet_ids, town_houses, solids, seed_))
	all.append_array(TownHouses.fishing(gen, town_piers, town_houses))
	var standing: Array = []
	for hb in hamlet_buildings:
		standing.append(hb.footprint)
	all.append_array(TownHouses.railings(gen, all, standing))
	town_parts = all
	var mi := TownHouses.build(gen, all, seed_)
	if mi == null:
		return
	add_child(mi)
	# Walkers pass through them (the ground storeys have passages); the
	# clan builds round them.
	for h in town_houses:
		if h.has("poly"):
			_solid.append(h.poly)
	for id in hamlet_ids:
		var bs := gen.cells[id].buildings
		if not bs.has("clan_hall"):
			town_homes += TownHouses.PER_DECK - (1 if rim.has(id) else 0)


## Aremol's fishers huts and boatyard (AREMOL_RIM) on their decks: out on
## the water at the deck's open rim (TownHouses.rim_spot), the hut's floor
## and the yard's slip at the lake, their backs to the deck. Deck id -> the
## spot (with its width "w" and "down", the drop to their floor) for
## TownHouses.plan.
func _place_rim_buildings(sc: float, placed: Array) -> Dictionary:
	var out := {}
	var wl := gen.settings.water_level
	for id in hamlet_ids:
		var c := gen.cells[id]
		for b: String in c.buildings:
			if not AREMOL_RIM.has(b):
				continue
			var deck := {}
			for d in gen.decks:
				if d.id == id:
					deck = d
			if deck.is_empty():
				continue
			# (Every other hut mirrored.)
			var path := BOATYARD
			if b == "fishers":
				path = SHORE_HUT if town_piers.size() % 2 == 0 else SHORE_HUT_LEFT
			# (The hut a size up: it stands among tall townhouses.)
			var bsc := sc * _style_scale(b) * (1.4 if b == "fishers" else 1.0)
			var fp := _footprint(path) * bsc
			var hut_st := BuildingGen.style("fishers")
			var hut_w: float = (float(hut_st.shed_depth) + 0.15 + BuildingGen.FISHERS_PIER_W) * bsc
			var in_deck: float = float(hut_st.length) * bsc * HUT_IN
			var need := Vector2(fp.x + 0.4, fp.y)
			if b == "fishers":
				need = Vector2(hut_w + 0.4, fp.y - in_deck)
			var spot := TownHouses.rim_spot(gen, deck, need.x, need.y,
				((c.land_center - hamlet_center).normalized() + Vector2.DOWN * HUT_SOUTH).normalized() if b == "fishers" else Vector2.DOWN,
				PIER_WATER if b == "fishers" else 0.0)
			if spot.is_empty():
				push_warning("Village: no open rim for %s on deck %d" % [b, id])
				continue
			var at: Vector2 = spot.at
			var o: Vector2 = spot.out
			var p: Vector2
			var yaw: float
			var floor_y: float
			if b == "fishers":
				# Local +z out over the water, its shed up on the deck.
				yaw = atan2(o.x, o.y)
				var bb := Vegetation.model_mesh(path).get_aabb()
				p = at - o * (bb.position.z * bsc - 0.05 + in_deck)
				floor_y = float(deck.y)
			else:
				# Local +z (the bank) toward the deck, the slip out: the bank
				# under the deck's rim.
				yaw = atan2(-o.x, -o.y)
				var dims := _yard_dims(bsc)
				p = at - o * (dims[2] * 0.5) + o * dims[1]
				floor_y = wl + BuildingGen.style("boatyard").deck_height * bsc
			var shape := _shape(path, p, bsc, yaw, 0.0)
			_place(path, p, yaw, bsc, placed, -1.0, shape)
			_last_node.position.y = wl - 0.02
			if b == "fishers":
				_last_node.position.y = float(deck.y) - float(hut_st.deck_height) * bsc * 0.6
			var roof := Buildings.roof_material(b)
			var def: Dictionary = Buildings.DEFS[b]
			if roof and Buildings.ROOF_SURFACE.has(def.mesh):
				_last_node.set_surface_override_material(Buildings.ROOF_SURFACE[def.mesh], roof)
			_add_attached(path, _last_node, b == "fishers")
			_solid.append(shape)
			if b == "boatyard":
				_hull_on_stocks(_last_node, bsc / sc)
			hamlet_buildings.append(PlacedBuilding.new(b, id, _last_node, _last_node.mesh.get_aabb(), shape))
			spot["w"] = fp.x + 0.6
			if b == "fishers":
				# (Room beside it for its nets: TownHouses.fishing.)
				spot["w"] = hut_w + 1.8
				spot["hut"] = [p, hut_w, fp.y]
			var grown := Geometry2D.offset_polygon(shape, 0.25)
			spot["shape"] = grown[0] if not grown.is_empty() else shape
			spot["down"] = maxf(0.2, float(deck.y) - floor_y)
			out[id] = spot
			if b == "fishers":
				town_piers.append({"hut": hamlet_buildings.back(), "spot": spot, "y": float(deck.y)})
	return out


## A boat half built on a neighbour's yard: nobody of the player's works
## there (CraftSteps shows the hulls of those who do). `size`: the yard's
## model against the other buildings'.
func _hull_on_stocks(yard: MeshInstance3D, size: float) -> void:
	if not yard.mesh.has_meta("stocks"):
		return
	var stocks: Dictionary = yard.mesh.get_meta("stocks")
	var full := BoatGen.build(&"fisher", 0)
	var k := HULL_SIZE / size
	var out := ((stocks.mouth as Vector3) - (stocks.inner as Vector3)).normalized()
	var mi := MeshInstance3D.new()
	mi.name = "Hull"
	mi.mesh = BoatGen.build_stage(&"fisher", 5)
	mi.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)).scaled(Vector3.ONE * k),
		(stocks.inner as Vector3) + Vector3(out.x, 0, out.z) * float(full.get_meta("length")) * 0.5 * k
		+ Vector3.UP * float(full.get_meta("draft")) * k)
	yard.add_child(mi)


# ---------------------------------------------------------------------------
# Other folks' places (outposts), laid once the map is made
# ---------------------------------------------------------------------------

## Lays other folks' place at `at` on the made map (a story's, as it starts;
## Land.add_outpost repaints and clears the ground round it): its cell turns
## settled meadow without trees - cut back further on the camera's side
## (the camera looking from +Z turned by `view_yaw`) - with a trampled yard
## round `at` and a footpath to it from the nearest road. kinds[0] stands
## by the yard, behind it as the camera sees it, front to the camera and
## turned toward the road; the rest beside the yard (_place_beside: those
## that fit), all clear of the road, the yard (OUTPOST_YARD) and its
## camera side (OUTPOST_VIEW).
## Buildings whose model has a hearth (meta "hearth") get its fire
## (ForgeFire), those with meta "smoke" their smoke. The outpost (as in
## outposts), or {} if `at` is in no cell.
func add_outpost(at: Vector2, kinds: Array, view_yaw := 0.0) -> Dictionary:
	var id := gen.cell_at(at)
	if id < 0 or kinds.is_empty():
		return {}
	var c := gen.cells[id]
	var s := gen.settings
	var cs := s.cell_size
	c.cell_type = Buildings.CellType.SETTLEMENT
	if c.terrain != Cell.Terrain.SWAMP:
		c.terrain = Cell.Terrain.MEADOW
	cells[id] = true
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	clear_spots.append([at, cs * OUTPOST_CLEAR])
	var view := at + to_cam * cs * OUTPOST_CLEAR * ROAD_IN_CLEARING_VIEW.x
	clear_spots.append([view, cs * OUTPOST_CLEAR * ROAD_IN_CLEARING_VIEW.y])
	gen.trodden_yards.append(Vector3(at.x, at.y, cs * OUTPOST_TRODDEN))
	var road := _road_point_near(at, cs * 1.2)
	if road.is_finite():
		gen.trodden.append(road)
		gen.trodden.append(at)
	var placed: Array = _placed_shapes()
	placed.append_array(_road_strips(at, cs * 1.2))
	placed.append_array(_yard_shapes(at, to_cam, road))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(s.world_seed, id, 77))
	# All of it within reach of the yard (past the cell's own build area,
	# which is too tight for more than a hut or two).
	var reach := _circle(at, cs * OUTPOST_REACH)
	var out: Array[PlacedBuilding] = []
	var first: String = kinds[0]
	var main := _place_centerpiece(c, reach, first, at, to_cam, road, placed)
	if main:
		out.append(main)
	var ruined: Array[PlacedBuilding] = []
	for k in range(1, kinds.size()):
		var kind := String(kinds[k])
		var burned := kind.begins_with(BURNED)
		kind = kind.trim_prefix(BURNED)
		var pb := _place_beside(c, reach, kind, at, to_cam, placed, rng, rng if burned else null)
		if pb == null:
			continue
		if burned:
			ruined.append(pb)
		else:
			out.append(pb)
			_place_pool(reach, kind, String(pb.node.get_meta("model_path")), pb.node, rng, placed)
	if main:
		_place_pool(reach, first, String(main.node.get_meta("model_path", Buildings.DEFS[first].mesh)), main.node, rng, placed)
	c.buildings.clear()
	var fires: Array[ForgeFire] = []
	var smokes: Array[CPUParticles3D] = []
	for b in out:
		c.buildings.append(b.def_id)
		# Not the clan's, but solid: walkers and grass keep off them.
		var grown := Geometry2D.offset_polygon(b.footprint, 0.3)
		if not grown.is_empty():
			deco_footprints.append(grown[0])
		var bp := Vector2(b.node.position.x, b.node.position.z)
		var br := 0.0
		for q in b.footprint:
			br = maxf(br, q.distance_to(bp))
		if b != main and bp.distance_to(at) > OUTPOST_YARD + br:
			# A trodden path from its door to the yard (from its side, when
			# its door faces away).
			var fwd := _turned(Vector2(0, 1), b.node.rotation.y)
			if fwd.dot(at - bp) < 0.0:
				fwd = (at - bp).normalized()
			var door := bp + fwd * (br * 0.8)
			gen.trodden.append(door)
			gen.trodden.append(at + (door - at).normalized() * OUTPOST_YARD * 0.5)
		clear_spots.append([bp, br + OUTPOST_TREE_GAP])
		clear_spots.append([bp + to_cam * (br + 2.5), br + 1.5])
		var m: Mesh = (b.node as MeshInstance3D).mesh
		var xf := b.node.transform
		if m.has_meta("hearth"):
			var f := ForgeFire.new()
			f.name = "ForgeFire%d" % outposts.size()
			add_child(f)
			var hearth: Vector3 = xf * (m.get_meta("hearth") as Vector3)
			f.build(hearth, xf * (m.get_meta("chimney", m.get_meta("hearth")) as Vector3), hash(hearth))
			f.night = _outpost_night
			fires.append(f)
		for q: Vector3 in m.get_meta("smoke", []):
			var sm := ForgeFire.smoke_column(0.6, 12)
			add_child(sm)
			sm.position = xf * q
			sm.color = ForgeFire.smoke_tint(_outpost_night)
			smokes.append(sm)
	for i in ruined.size():
		var r := ruined[i]
		var rp := Vector2(r.node.position.x, r.node.position.z)
		var rr := 0.0
		for q in r.footprint:
			rr = maxf(rr, q.distance_to(rp))
		clear_spots.append([rp, rr + OUTPOST_TREE_GAP])
		clear_spots.append([rp + to_cam * (rr + 2.5), rr + 1.5])
		if i % OUTPOST_SMOULDER == 0:
			var sm := ForgeFire.smoke_column(0.45, 7)
			add_child(sm)
			sm.position = r.node.position + Vector3(rng.randf_range(-0.4, 0.4), 0.15, rng.randf_range(-0.4, 0.4))
			sm.color = ForgeFire.smoke_tint(_outpost_night)
			smokes.append(sm)
	var op := {"cell": id, "center": at, "buildings": out, "ruins": ruined, "fires": fires, "smokes": smokes}
	outposts.append(op)
	return op


## Lays a dense little town in cell `id` (CraftTown.lay; Land.add_craft_town),
## its wall still to go up: an outpost as add_outpost's, with "town" (all of it).
func add_craft_town(id: int, view_yaw: float) -> Dictionary:
	var c := gen.cells[id]
	var cs := gen.settings.cell_size
	c.cell_type = Buildings.CellType.SETTLEMENT
	c.terrain = Cell.Terrain.MEADOW
	cells[id] = true
	var town := CraftTown.lay(self, palisades, id, view_yaw)
	if town.is_empty():
		return {}
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	clear_spots.append([town.mid, cs * 0.75])
	for k in 3: # (nothing before it: the wall and the gate are seen)
		clear_spots.append([(town.mid as Vector2) + to_cam * cs * (0.6 + k * 0.4), cs * (0.65 - k * 0.08)])
	clear_spots.append([(town.gate as Vector2) + town.out * 2.0, 3.5])
	gen.trodden_yards.append(Vector3(town.center.x, town.center.y, cs * 0.4))
	gen.trodden.append(town.center)
	gen.trodden.append(town.gate)
	CraftTown.open_lane(self, town.way)
	var all: Array[PlacedBuilding] = []
	var fires: Array[ForgeFire] = []
	var forge: PlacedBuilding = town.forge
	if forge:
		all.append(forge)
		c.buildings.assign(["forge"])
		var grown := Geometry2D.offset_polygon(forge.footprint, 0.2)
		if not grown.is_empty():
			deco_footprints.append(grown[0])
		var m: Mesh = (forge.node as MeshInstance3D).mesh
		var f := ForgeFire.new()
		add_child(f)
		var hearth: Vector3 = forge.node.transform * (m.get_meta("hearth") as Vector3)
		f.build(hearth, forge.node.transform * (m.get_meta("chimney", m.get_meta("hearth")) as Vector3), hash(hearth))
		f.night = _outpost_night
		fires.append(f)
	var clamp_: PlacedBuilding = town.clamp
	if clamp_:
		all.append(clamp_)
		var grown := Geometry2D.offset_polygon(clamp_.footprint, 0.2)
		if not grown.is_empty():
			deco_footprints.append(grown[0])
		var at := Vector2(clamp_.node.position.x, clamp_.node.position.z)
		clear_spots.append([at, 2.6])
		gen.trodden.append(at)
		gen.trodden.append(town.gate + town.out * 1.2)
		for q: Vector3 in (clamp_.node as MeshInstance3D).mesh.get_meta("smoke", []):
			var sm := ForgeFire.smoke_column(0.6, 12)
			add_child(sm)
			sm.position = clamp_.node.transform * q
			sm.color = ForgeFire.smoke_tint(_outpost_night)
			town.smokes.append(sm)
	var op := {"cell": id, "center": town.center, "buildings": all, "ruins": [] as Array[PlacedBuilding], "fires": fires,
		"smokes": town.smokes, "town": town}
	outposts.append(op)
	return op


## Lays a mercenary camp in cell `id` (MercCamp.lay; Land.add_merc_camp).
func add_merc_camp(id: int, view_yaw: float) -> Dictionary:
	var c := gen.cells[id]
	var cs := gen.settings.cell_size
	c.cell_type = Buildings.CellType.SETTLEMENT
	c.terrain = Cell.Terrain.MEADOW
	cells[id] = true
	var camp := MercCamp.lay(self, palisades, id, view_yaw)
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	clear_spots.append([camp.mid, cs * 0.75])
	clear_spots.append([(camp.gate as Vector2) + camp.out * 2.0, 3.5])
	for k in 3: # (nothing before it)
		clear_spots.append([(camp.mid as Vector2) + to_cam * cs * (0.6 + k * 0.4), cs * (0.6 - k * 0.08)])
	gen.trodden_yards.append(Vector3(camp.mid.x, camp.mid.y, float(camp.radius) * 0.95))
	gen.trodden.append(camp.mid)
	gen.trodden.append(camp.gate)
	CraftTown.open_lane(self, camp.way)
	return camp


## What an outpost's buildings leave free: its yard at `at`, the camera's side of
## it, the way in from `road` (INF: none).
func _yard_shapes(at: Vector2, to_cam: Vector2, road: Vector2) -> Array:
	var out := [_circle(at, OUTPOST_YARD),
		_rect(at + to_cam * OUTPOST_VIEW.y * 0.5, OUTPOST_VIEW, atan2(to_cam.x, to_cam.y), 0.0)]
	if road.is_finite() and road.distance_to(at) > 0.1:
		var way := at - road
		out.append(_rect((at + road) * 0.5, Vector2(OUTPOST_PATH, way.length()), atan2(way.x, way.y), 0.0))
	return out


## The place nearest to `at` in its cell (up to 2.4 m off) for the yard of an
## outpost whose first building, `kind`, fits by it (add_outpost); else `at`.
func outpost_spot(at: Vector2, kind: String, view_yaw: float) -> Vector2:
	var id := gen.cell_at(at)
	var cs := gen.settings.cell_size
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	for ring in 5:
		for k in 1 if ring == 0 else 8:
			var q := at + Vector2.from_angle(TAU * k / 8.0) * ring * 0.6
			if gen.cell_at(q) != id:
				continue
			var road := _road_point_near(q, cs * 1.2)
			var placed: Array = _placed_shapes()
			placed.append_array(_road_strips(q, cs * 1.2))
			placed.append_array(_yard_shapes(q, to_cam, road))
			var pb := _place_centerpiece(gen.cells[id], _circle(q, cs * OUTPOST_REACH), kind, q, to_cam, road, placed, true)
			if pb != null:
				pb.node.free()
				return q
	return at


## An outpost's first building (add_outpost): behind its yard as the camera
## sees it (`to_cam`: the way to the camera), a little to the side away from
## the footpath in from `road`, front to the camera turned the building's
## three-quarter way (its style's yaw) toward `road` (INF: either way), on
## the nearest spot to there that fits. Null if none does.
func _place_centerpiece(c: Cell, area: PackedVector2Array, b: String, at: Vector2, to_cam: Vector2,
		road: Vector2, placed: Array, trial := false) -> PlacedBuilding:
	if area.size() < 3:
		return null
	var path: String = Buildings.DEFS[b].mesh
	var sc := gen.settings.cell_size / 6.0 * SCALE * _style_scale(b)
	var st: Resource = BuildingGen.style(b)
	var turn: float = st.yaw if st else 0.0
	var base := atan2(to_cam.x, to_cam.y)
	var yaws: Array[float] = [base + turn, base - turn]
	if road.is_finite():
		var way := (road - at).normalized()
		yaws.sort_custom(func(x: float, y: float) -> bool:
			return Vector2(sin(x), cos(x)).dot(way) > Vector2(sin(y), cos(y)).dot(way))
	var fp := _footprint(path) * sc
	var start := at - to_cam * (OUTPOST_YARD + fp.y * 0.5 + 0.4)
	if road.is_finite():
		# Off to the side away from the footpath in, so it stays close.
		var side := Vector2(to_cam.y, -to_cam.x)
		if side.dot(road - at) > 0.0:
			side = -side
		start += side * fp.x * 0.3
	var pb := _place_near(c, area, b, path, sc, start, yaws, 10, placed)
	if pb == null and not trial:
		push_warning("Village: no room for %s in cell %d" % [b, c.id])
	return pb


## An outpost's other buildings (add_outpost): round its yard, ring by
## ring outward (OUTPOST_RING), on each ring beside the yard first, then
## behind it, then at its front corners as the camera sees it (never in
## OUTPOST_VIEW, kept in `placed`), front to the camera turned the
## three-quarter way; the smaller variants when the rolled one does not
## fit. Null if none does.
func _place_beside(c: Cell, area: PackedVector2Array, b: String, at: Vector2, to_cam: Vector2,
		placed: Array, rng: RandomNumberGenerator, ruin_rng: RandomNumberGenerator = null) -> PlacedBuilding:
	if area.size() < 3:
		return null
	var paths: Array[String] = []
	for vp in _variants_by_size(b, _platform_hut(c, b)):
		# Ground huts on dry ground (the stilted ones are 2 and up).
		if b == "hut" and not _platform_hut(c, b) and int(vp.get_slice("/", vp.get_slice_count("/") - 1)) >= 2:
			continue
		paths.append(vp + "/1" if b == "charcoal" else vp) # (with stacks of its own: nobody of ours builds them there)
	if paths.size() > 1:
		# The rolled one first, then the smaller ones.
		var roll := rng.randi_range(0, paths.size() - 1)
		paths = paths.slice(0, roll + 1)
		paths.reverse()
	var sc := gen.settings.cell_size / 6.0 * SCALE * _style_scale(b)
	var st: Resource = BuildingGen.style(b)
	var turn: float = st.yaw if st else 0.0
	var base := atan2(to_cam.x, to_cam.y)
	var hand := 1.0 if rng.randf() < 0.5 else -1.0
	var yaws: Array[float] = [base + turn * hand, base - turn * hand]
	var far := gen.settings.cell_size * OUTPOST_REACH
	for path in paths:
		var fp := _footprint(path) * sc
		var r := maxf(fp.x, fp.y) * 0.5
		var reach := OUTPOST_YARD + r + 0.5
		while reach + r * 0.5 <= far:
			for a: float in [0.5, -0.5, 0.33, -0.33, 0.66, -0.66, 0.15, -0.15, 0.8, -0.8, 0.0]:
				var dir := (-to_cam).rotated(PI * a * hand)
				var pb := _place_near(c, area, b, path, sc, at + dir * reach, yaws, 2, placed, ruin_rng)
				if pb:
					return pb
			reach += OUTPOST_RING
	push_warning("Village: no room for %s in cell %d" % [b, c.id])
	return null


## Places `b` (model `path` at scale `sc`) on the first spot that fits
## in rings round `start` (`rings` of them, 0.45 m apart), turned the first
## of `yaws` that fits there; with `ruin_rng` its ruin instead (Ruins, as
## big as it would stand). Null if none does.
func _place_near(c: Cell, area: PackedVector2Array, b: String, path: String, sc: float,
		start: Vector2, yaws: Array[float], rings: int, placed: Array,
		ruin_rng: RandomNumberGenerator = null) -> PlacedBuilding:
	for ring in rings:
		var n := 1 if ring == 0 else 12
		for k in n:
			var p := start + Vector2.from_angle(TAU * k / n + ring * 0.7) * ring * 0.45
			for yaw in yaws:
				if not _fits(c, area, path, p, sc, yaw, 0.3, placed):
					continue
				_place(path, p, yaw, sc, placed, -1.0, _shape(path, p, sc, yaw, 0.3))
				var node := _last_node
				var shape := _shape(path, p, sc, yaw, 0.0)
				if ruin_rng:
					node.name = "Ruin_" + node.name
					node.mesh = Ruins.mesh(_footprint(path) * sc, ruin_rng)
					node.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gen.surface_at(p), p.y))
					return PlacedBuilding.new(b, c.id, node, node.mesh.get_aabb(), shape)
				node.set_meta("model_path", path)
				_solid.append(shape)
				_add_attached(path, node)
				_contact_shadow(node)
				return PlacedBuilding.new(b, c.id, node, node.mesh.get_aabb(), shape)
	return null


## The nearest point on a built road within `r` of `p` (INF: none).
func _road_point_near(p: Vector2, r: float) -> Vector2:
	var best := Vector2.INF
	var best_d := r
	for e: int in gen.roads:
		var line: PackedVector2Array = gen.road_edge_line[e]
		for k in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])
			var d := q.distance_to(p)
			if d < best_d:
				best_d = d
				best = q
	return best


## Strips along the built roads within `r` of `p`, as wide as the road and
## OUTPOST_ROAD_GAP more on each side: what buildings keep off.
func _road_strips(p: Vector2, r: float) -> Array:
	var out: Array = []
	var half := gen.settings.road_width * 0.5 + OUTPOST_ROAD_GAP
	for e: int in gen.roads:
		var line: PackedVector2Array = gen.road_edge_line[e]
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var d := b - a
			if d.length() < 0.01 or Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) > r + half:
				continue
			out.append(_rect((a + b) * 0.5, Vector2(half * 2.0, d.length() + half), atan2(d.x, d.y), 0.0))
	return out


## The outposts' and camps' fires glow as the night goes
## (Land.set_light_level).
func set_outpost_night(v: float) -> void:
	_outpost_night = v
	for o: Dictionary in outposts:
		for f: ForgeFire in o.fires:
			if is_instance_valid(f):
				f.night = v
		for sm: CPUParticles3D in o.smokes:
			if is_instance_valid(sm):
				sm.color = ForgeFire.smoke_tint(v)
	for cp: Dictionary in camps:
		for f: WatchFire in cp.fires:
			if is_instance_valid(f):
				f.night = v
		if is_instance_valid(cp.plume):
			(cp.plume as SmokePlume).night = v


# ---------------------------------------------------------------------------
# A camp in an old ruin (a story's, laid once the map is made)
# ---------------------------------------------------------------------------

## A camp (add_camp): this many sleep there - two lean-tos' worth, the rest
## on bedrolls round the fire in the open.
const CAMP_SLEEP := 8
## Its fires: the one in the yard and those by the gaps (WatchFire size),
## their stone rings (the campfire's model, times this).
const CAMP_FIRE := 1.2
const CAMP_WATCH := 0.6
const CAMP_FIRE_STONES := 1.35
const CAMP_WATCH_STONES := 0.7
## Model units (BuildingGen fort_ruin): the yard's fire off its middle, the
## bedrolls this far round it (and this far apart at least), the captive's
## stake this far off it: in front (+Z), a little to the right.
const CAMP_FIRE_AT := Vector2(-0.12, -0.18)
const CAMP_RING := Vector2(1.12, 1.4)
const CAMP_ROLL_GAP := 0.52
const CAMP_STAKE := Vector2(0.62, 1.3)
## Trees cleared this far (m) past the walls, and on the way out of each
## gap; the camp's trodden ways run this far (m) out of its gaps.
const CAMP_CLEAR := 2.2
const CAMP_WAY_OUT := 3.0
## Round a camp the reeds are trodden down to CAMP_STUBBLE (m) as far as
## CAMP_OPEN (m) from its middle, and the trees and bushes gone - on the
## camera's side to CAMP_VIEW.x + CAMP_VIEW.y: the fight there stays in sight.
const CAMP_OPEN := 13.0
const CAMP_VIEW := Vector2(9.0, 9.0)
const CAMP_STUBBLE := 0.12


## Lays a camp in an old watch fort fallen to ruin at `at` on the made map
## (a story's, as it starts; Land.add_camp clears and repaints the ground
## round it): the ruin (BuildingGen fort_ruin) with its front to the camera
## (from +Z turned by `view_yaw`), its standing walls kept off by walkers
## (deco_footprints) - one comes in by its gaps -, its yard trodden and the
## trees cleared round it and on its camera side. In the yard a fire
## (WatchFire) and the smoke trail over it (SmokePlume); a watch fire
## outside each gap; `sleepers` places to sleep - two lean-tos against the
## walls, bedrolls round the fire -, a guard's place in each gap, the
## leader's place by the tower, a captive's stake in front of the fire.
## The camp (as in camps): {cell, center, yaw, scale, ruin (MeshInstance3D),
## walls (Array of world polygons), fires (Array[WatchFire], the yard's
## first), plume (SmokePlume), gaps, gap_out (PackedVector2Array: the gaps'
## middles, their way out), sleep (the leader's furs first), sleep_face,
## guard, guard_face (PackedVector2Array: places, the way each faces),
## leader, leader_face,
## captive, captive_face, post (Vector2)}; {} if `at` is in no cell.
func add_camp(at: Vector2, view_yaw := 0.0, sleepers := CAMP_SLEEP) -> Dictionary:
	var id := gen.cell_at(at)
	if id < 0:
		return {}
	var cs := gen.settings.cell_size
	var sc := cs / 6.0 * SCALE
	var mesh := BuildingGen.mesh("fort_ruin")
	var xf := Transform3D(Basis(Vector3.UP, view_yaw).scaled(Vector3.ONE * sc), Vector3(at.x, gen.surface_at(at) - 0.02, at.y))
	var ruin := MeshInstance3D.new()
	ruin.name = "FortRuin%d" % camps.size()
	ruin.mesh = _drape(mesh, xf)
	ruin.transform = xf
	add_child(ruin)
	var w := func(q: Vector2) -> Vector2: return at + _turned(q, view_yaw) * sc
	var turn := func(d: Vector2) -> Vector2: return _turned(d, view_yaw).normalized()
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	var wall_t: float = mesh.get_meta("wall_t", 0.3)
	var yard: float = mesh.get_meta("yard", 2.5)
	var tw: Vector3 = mesh.get_meta("tower", Vector3.ZERO)
	var tower := Vector2(tw.x, tw.y)
	var outer: float = (mesh.get_meta("footprint", Vector2.ONE) as Vector2).x * 0.5
	# The standing walls and the tower: walkers keep off them.
	var walls: Array[PackedVector2Array] = []
	for run: PackedVector2Array in mesh.get_meta("walls", []):
		var pts := PackedVector2Array()
		for q in run:
			pts.append(w.call(q))
		# Butt ends: square caps would reach into the gaps by the offset on
		# each side and shut the narrow ones on the walk grid.
		for poly in Geometry2D.offset_polyline(pts, wall_t * sc * 0.5 + 0.12,
				Geometry2D.JOIN_SQUARE, Geometry2D.END_BUTT):
			walls.append(poly)
	walls.append(_circle(w.call(tower), tw.z * sc + 0.1))
	for poly in walls:
		deco_footprints.append(poly)
		_solid.append(poly)
	# Model space from here: the yard's fire, the gaps' ways in (from each
	# gap's middle to the fire: kept open), what is laid (centers, radii).
	var fire := CAMP_FIRE_AT
	var gaps: Array = mesh.get_meta("gaps", [])
	var lanes: Array = []
	for g: Vector3 in gaps:
		lanes.append([Vector2(g.x, g.y), fire])
	var taken: Array = [[fire, 0.5], [tower, tw.z + 0.15]]
	var free := func(p: Vector2, r: float) -> bool:
		if p.length() > yard - r * 0.6:
			return false
		for t: Array in taken:
			if p.distance_to(t[0]) < r + float(t[1]):
				return false
		for l: Array in lanes:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])) < r + 0.22:
				return false
		return true
	# The captive's stake in front of the fire, a little to the right.
	var post := fire + CAMP_STAKE
	var stake := BuildingGen.item("stake")
	taken.append([post, 0.35])
	# The leader's place before the tower's broken side, facing the fire.
	var lead := tower + (fire - tower).normalized() * (tw.z + 0.5)
	var bed := BuildingGen.item("leader_bed")
	taken.append([lead, 0.45])
	# Two lean-tos against the walls, one each side, facing the fire (not in
	# front: the yard stays open toward the camera).
	var leantos: Array = []
	var lean := BuildingGen.item("leanto")
	var lean_r: float = (lean.get_meta("footprint", Vector2.ONE) as Vector2).length() * 0.5
	for side: float in [-1.0, 1.0]:
		var best := Vector2.INF
		var best_s := -INF
		for k in 36:
			var a := TAU * k / 36.0
			var d := Vector2(cos(a), sin(a))
			if d.x * side < 0.2 or d.y > 0.35:
				continue
			var p := d * (yard - 0.5)
			if not free.call(p, lean_r * 0.75):
				continue
			var s := absf(d.x) - absf(d.y + 0.2) * 0.3
			if s > best_s:
				best_s = s
				best = p
		if best.is_finite():
			leantos.append(best)
			taken.append([best, lean_r * 0.75])
	# Bedrolls round the fire for the rest, spread out (the farthest from
	# those laid first).
	var rolls := PackedVector2Array()
	var want := maxi(0, sleepers - leantos.size() * 2)
	var cands := PackedVector2Array()
	for ring: float in [CAMP_RING.x, CAMP_RING.y]:
		for k in 30:
			var a := TAU * (k + (0.5 if ring > CAMP_RING.x else 0.0)) / 30.0
			cands.append(fire + Vector2(cos(a), sin(a)) * ring)
	while rolls.size() < want:
		var best := Vector2.INF
		var best_d := -INF
		for p in cands:
			if not free.call(p, 0.3):
				continue
			var d := INF
			for q in rolls:
				d = minf(d, p.distance_to(q))
			if d < CAMP_ROLL_GAP:
				continue
			# Behind and to the sides of the fire first (the front stays open).
			var s := minf(d, 2.0) - maxf((p - fire).normalized().y, 0.0) * 0.8
			if s > best_d:
				best_d = s
				best = p
		if not best.is_finite():
			break
		rolls.append(best)
		taken.append([best, 0.22])
	# Lay it all (world space).
	var face := func(p: Vector2, to: Vector2) -> float:
		var d: Vector2 = turn.call(to - p)
		return atan2(d.x, d.y)
	var sleep := PackedVector2Array()
	var sleep_face := PackedVector2Array()
	for p: Vector2 in leantos:
		var y: float = face.call(p, fire)
		var pw: Vector2 = w.call(p)
		_place_item("leanto", lean, pw, y, sc)
		for q: Vector2 in lean.get_meta("sleep", PackedVector2Array()):
			sleep.append(pw + _turned(q, y) * sc)
			sleep_face.append(Vector2(sin(y), cos(y)))
	for i in rolls.size():
		var p := rolls[i]
		var key := "bedroll_furs" if i % 3 == 1 else "bedroll"
		var y: float = face.call(p, fire) + _rng_jitter(p) * 0.25
		_place_item(key, BuildingGen.item(key), w.call(p), y, sc)
		sleep.append(w.call(p))
		sleep_face.append(Vector2(sin(y), cos(y)))
	var lead_y: float = face.call(lead, fire)
	var lead_w: Vector2 = w.call(lead)
	_place_item("leader_bed", bed, lead_w, lead_y, sc)
	var seat: Vector2 = bed.get_meta("seat", Vector2.ZERO)
	# His furs the first place to sleep (Outlaws.spawn_band: the leader takes
	# the one nearest his place).
	sleep.insert(0, lead_w + _turned(bed.get_meta("bed", Vector2.ZERO), lead_y) * sc)
	sleep_face.insert(0, Vector2(sin(lead_y), cos(lead_y)))
	var post_y := view_yaw
	var post_w: Vector2 = w.call(post)
	_place_item("stake", stake, post_w, post_y, sc)
	var held: Vector2 = stake.get_meta("captive", Vector2(0, 0.16))
	var wood := fire + (Vector2(-0.6, -0.55)).normalized() * 0.85
	_place_item("log_pyramid", BuildingGen.item("log_pyramid"), w.call(wood), face.call(wood, fire), sc)
	# The fires: the yard's, then one outside each gap, beside its mouth (on
	# the side toward the camera), the gap itself open.
	var fires: Array[WatchFire] = []
	var spots := [[fire, CAMP_FIRE, CAMP_FIRE_STONES]]
	var gap_w := PackedVector2Array()
	var gap_out := PackedVector2Array()
	var guard := PackedVector2Array()
	var guard_face := PackedVector2Array()
	for g: Vector3 in gaps:
		var mid := Vector2(g.x, g.y)
		var out := mid.normalized()
		var along := Vector2(-out.y, out.x)
		if along.y < 0.0:
			along = -along
		spots.append([mid + out * 0.6 + along * (g.z * 0.5 + 0.12), CAMP_WATCH, CAMP_WATCH_STONES])
		gap_w.append(w.call(mid))
		gap_out.append(turn.call(out))
		guard.append(w.call(mid - out * 0.12))
		guard_face.append(turn.call(out))
		gen.trodden.append(w.call(fire))
		gen.trodden.append(w.call(mid) + turn.call(out) * CAMP_WAY_OUT)
		clear_spots.append([w.call(mid) + turn.call(out) * (CAMP_WAY_OUT * 0.6), CAMP_CLEAR])
	for i in spots.size():
		var p: Vector2 = w.call(spots[i][0])
		_place_item("campfire", BuildingGen.mesh("campfire"), p, view_yaw + i, sc * float(spots[i][2]))
		var f := WatchFire.new()
		f.name = "CampFire%d_%d" % [camps.size(), i]
		add_child(f)
		f.build(Vector3(p.x, gen.surface_at(p), p.y), float(spots[i][1]), hash(Vector3i(camps.size(), i, gen.settings.world_seed)), gen)
		f.night = _outpost_night
		fires.append(f)
	var plume := SmokePlume.new()
	plume.name = "SmokePlume%d" % camps.size()
	add_child(plume)
	plume.build(fires[0].position + Vector3(0, 1.6, 0))
	plume.night = _outpost_night
	# The ground: trodden, the trees off it and its camera side.
	gen.trodden_yards.append(Vector3(at.x, at.y, yard * sc * 0.9))
	clear_spots.append([at, outer * sc + CAMP_CLEAR])
	clear_spots.append([at + to_cam * (outer * sc + CAMP_CLEAR * 1.5), outer * sc * 0.9])
	open_spots.append(Vector4(at.x, at.y, CAMP_OPEN, CAMP_STUBBLE))
	var front := at + to_cam * CAMP_VIEW.x
	open_spots.append(Vector4(front.x, front.y, CAMP_VIEW.y, 0.0))
	var cp := {"cell": id, "center": at, "yaw": view_yaw, "scale": sc, "ruin": ruin, "walls": walls,
		"fires": fires, "plume": plume, "gaps": gap_w, "gap_out": gap_out,
		"sleep": sleep, "sleep_face": sleep_face, "guard": guard, "guard_face": guard_face,
		"leader": lead_w + _turned(seat, lead_y) * sc, "leader_face": Vector2(sin(lead_y), cos(lead_y)),
		"captive": post_w + _turned(held, post_y) * sc, "captive_face": Vector2(sin(post_y), cos(post_y)),
		"post": post_w}
	camps.append(cp)
	return cp


## A small turn (-1..1) for a thing laid at `p`, the same every time.
static func _rng_jitter(p: Vector2) -> float:
	return float(hash(Vector2i(roundi(p.x * 100.0), roundi(p.y * 100.0))) % 2001) / 1000.0 - 1.0


# ---------------------------------------------------------------------------
# The burned village (ruined)
# ---------------------------------------------------------------------------

## The ruins: in each burned cell, its first free settlement slots off the
## roads (RUINS_PER_CELL), each the ash and charred beams of one of RUIN_OF
## (as big as it stood there, turned as it would stand: _site_spot); every
## RUIN_FIRE_EVERY-th still burning. They leave the slot free: a peg stands
## in each, and building there clears it (_clear_ruins).
func _build_ruins(rng: RandomNumberGenerator) -> void:
	var due: Array = [] # RUIN_OF's buildings still to burn, in turn
	for id in ruin_ids:
		var made := 0
		for s: Vector3 in _slots(gen.cells[id], Buildings.CellType.SETTLEMENT):
			if made >= RUINS_PER_CELL:
				break
			if due.is_empty():
				due.append_array(RUIN_OF)
			var k := 0
			while k < due.size() and not _ruin_ground_ok(due[k], gen.cells[id]):
				k += 1
			var b: String = due[k] if k < due.size() else "hut"
			var found := _site_spot(id, b, s)
			if found.is_empty():
				continue
			var spot: Array = found[3]
			var p: Vector2 = spot[0]
			if gen.road_distance(p) < RUIN_OFF_ROAD:
				continue
			var yaw: float = spot[1]
			var path: String = spot[3] if spot.size() > 3 else found[1]
			var sc: float = found[2]
			var node := MeshInstance3D.new()
			node.name = "Ruin%d" % ruins.size()
			node.mesh = Ruins.mesh(_footprint(path) * sc, rng)
			node.position = Vector3(p.x, gen.surface_at(p), p.y)
			node.rotation.y = yaw
			node.add_child(FireLook.scorch_ruin(gen, p, _footprint(path) * sc, yaw))
			add_child(node)
			var fire: CentralFire = null
			if ruins.size() % RUIN_FIRE_EVERY == 0:
				fire = CentralFire.new()
				fire.name = "RuinFire%d" % ruins.size()
				add_child(fire)
				fire.build(gen, id, p, RUIN_FIRE_SIZE, true, _footprint(path) * sc, yaw)
			ruins.append({"pos": p, "shape": _shape(path, p, sc, yaw, 0.0), "node": node, "fire": fire, "building": b,
				"cell": id, "slot": s})
			if k < due.size():
				due.remove_at(k)
			made += 1


## Whether `b` could have stood on cell `c`: not in the swamp if it needs
## solid ground (Buildings.PLACEABLE `avoid`).
func _ruin_ground_ok(b: String, c: Cell) -> bool:
	var avoid: Array = Buildings.PLACEABLE.get(b, {}).get("avoid", [])
	return not (avoid.has("swamp") and c.terrain == Cell.Terrain.SWAMP)


func _process(delta: float) -> void:
	if ruins_fade and not ruins.is_empty():
		_fade_ruins(delta)


## The ruins settle into the ground, one after another (RUIN_FADE...);
## a burning one waits until its fire is out.
func _fade_ruins(delta: float) -> void:
	_ruin_clock += delta
	for i in range(ruins.size() - 1, -1, -1):
		var r: Dictionary = ruins[i]
		if r.fire != null or not is_instance_valid(r.node):
			continue
		var k := clampf((_ruin_clock - RUIN_FADE_AFTER - RUIN_FADE_LAG * i) / RUIN_FADE, 0.0, 1.0)
		if k <= 0.0:
			continue
		var node: Node3D = r.node
		if not r.has("ground"):
			r.ground = node.position.y
		node.scale.y = maxf(1.0 - k, 0.02)
		node.position.y = float(r.ground) - RUIN_SINK * k
		FireLook.scorch_fade(node.get_node("Scorch"), 1.0 - k)
		if k >= 1.0:
			node.queue_free()
			ruins.remove_at(i)


## What stands of the building `fire` burns on, for its outline: its ruin
## and the roof frame over it.
func burning_parts(fire: CentralFire) -> Array:
	var out: Array = []
	for r: Dictionary in ruins:
		if r.fire == fire and is_instance_valid(r.node):
			out.append(r.node)
	if fire.roof_frame():
		out.append(fire.roof_frame())
	return out


## Ruins under a new building's ground (`shape`) are cleared away.
func _clear_ruins(shape: PackedVector2Array) -> void:
	for r: Dictionary in ruins.duplicate():
		if not Geometry2D.is_point_in_polygon(r.pos, shape) and Geometry2D.intersect_polygons(shape, r.shape).is_empty():
			continue
		for n: Variant in [r.node, r.fire]:
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
		ruins.erase(r)


## The ruins' fires glow as the night goes (Land.set_light_level).
func set_ruin_night(v: float) -> void:
	for r: Dictionary in ruins:
		if r.fire != null and is_instance_valid(r.fire):
			(r.fire as CentralFire).night = v


## The wagon on the road in (Chapter I's travellers), once the nests are
## known (Land: after Nests.build): by the nest nearest the road along
## WAGON_AT of it (the one nearest WAGON_AT_BEST), WAGON_NEST from it back
## toward the rim; its clearing kept clear of trees (clear_spots), cut
## back on the camera's side as the camp's. None without such a nest.
func plan_road_in_wagon(nests: Nests) -> void:
	road_in_wagon = Vector3.ZERO
	road_in_wagon_at = 0.0
	road_in_wagon_nest = Vector2.INF
	if road_in_line.size() < 2 or nests == null:
		return
	var best := INF
	var at := 0.0
	for n in nests.list():
		var pr := road_in_progress(n.pos)
		if pr.x < WAGON_AT.x or pr.x > WAGON_AT.y or pr.y > WAGON_NEST_ROAD:
			continue
		var score := absf(pr.x - WAGON_AT_BEST) * 100.0 + pr.y
		if score < best:
			best = score
			at = pr.x
			road_in_wagon_nest = n.pos
	if best == INF:
		return
	var step := 0.5 / maxf(road_in_length(), 1.0)
	var p: Vector2 = road_in_at(at)[0]
	while at > step and p.distance_to(road_in_wagon_nest) < WAGON_NEST:
		at -= step
		p = road_in_at(at)[0]
	road_in_wagon = Vector3(p.x, p.y, WAGON_CLEARING_R)
	road_in_wagon_at = at
	clear_spots.append([p, WAGON_CLEARING_R])
	var yaw := deg_to_rad(ROAD_IN_VIEW_YAW)
	var view := p + Vector2(sin(yaw), cos(yaw)) * WAGON_CLEARING_R * ROAD_IN_CLEARING_VIEW.x
	clear_spots.append([view, WAGON_CLEARING_R * ROAD_IN_CLEARING_VIEW.y])


## Places the planned buildings of cell `id` (hall and fire in the hearth
## cell, the others in their slots) plus their props and deco; the new
## PlacedBuildings go to `into`.
func _build_cell(id: int, rng: RandomNumberGenerator, placed: Array, sc: float,
		into: Array[PlacedBuilding]) -> void:
	var s := gen.settings
	var c := gen.cells[id]
	var area := build_area(c)
	if area.size() < 3:
		push_warning("Village: no dry land in cell %d" % id)
		return
	# Slot spots found while planning (biggest building first, like here).
	var slots := _slots(c, c.cell_type) if id != hearth_cell else PackedVector3Array()
	var base := (center - c.land_center).angle() if slots.is_empty() else _slot_base(c, false)
	var n := c.buildings.size()
	# At the shore the slots start toward the water, and buildings go as
	# close to it as the dry ground allows.
	var shore := c.cell_type == Buildings.CellType.SHORE
	if shore:
		var wd := _wet_dir(c)
		if wd != Vector2.ZERO:
			base = wd.angle()
	# Slots are spread evenly around the cell center; the first one points
	# toward the fire (or away from it, for the fire cell itself).
	# Biggest first, so they get the roomiest slot.
	var order := c.buildings.duplicate()
	order.sort_custom(func(x: String, y: String) -> bool:
		var fx: Vector2 = _footprint(Buildings.DEFS[x].mesh) * _style_scale(x)
		var fy: Vector2 = _footprint(Buildings.DEFS[y].mesh) * _style_scale(y)
		return fx.x * fx.y > fy.x * fy.y)
	var decorate: Array = [] # [building id, position] - props after all buildings
	for bi in n:
		var b: String = order[bi]
		var def: Dictionary = Buildings.DEFS[b]
		var slot_angle := base + TAU * bi / maxf(n, 1)
		var single := n == 1 and id != hearth_cell
		var mesh_path: String = def.mesh
		if def.has("variants"):
			mesh_path += "/%d" % rng.randi_range(2 if _platform_hut(c, b) else 0, int(def.variants) - 1)
		# Crowded cell: retry a little smaller before giving up.
		# Front to the camera matters more than size: try front-facing at
		# full and reduced size before allowing a sideways turn.
		var p: Variant = null
		# Three-quarter view: turned left or right (the hall one fixed way).
		var st: Resource = BuildingGen.style(b)
		var turn: float = (st.yaw if st else 0.0) * (1.0 if b == "clan_hall" or rng.randf() < 0.5 else -1.0)
		var bsc := sc * _style_scale(b)
		if id == hearth_cell and b == "clan_hall":
			p = _place_hall(c, area, mesh_path, bsc, turn, rng, placed)
		else:
			var at := slots[bi] if bi < slots.size() else Vector3.INF
			# Its slot first: the rolled variant, else a smaller one (the
			# slot was tested with the smallest), so the slots planned for
			# the cell all get their building.
			if at != Vector3.INF:
				var options: Array[String] = [mesh_path]
				for vp in _variants_by_size(b, _platform_hut(c, b)):
					if vp != mesh_path:
						options.append(vp)
				for vp in options:
					if _footprint(vp).x * _footprint(vp).y > _footprint(mesh_path).x * _footprint(mesh_path).y:
						continue # only fall back to smaller variants
					p = _place_building(c, area, vp, bsc, slot_angle, single, rng, placed, true, turn, shore, at, false)
					if p != null:
						mesh_path = vp
						break
			if p == null:
				for side: bool in [false, true]:
					for shrink: float in [1.0, 0.9, 0.8]:
						p = _place_building(c, area, mesh_path, bsc * shrink, slot_angle, single, rng, placed, side, turn, shore, at)
						if p != null:
							break
					if p != null:
						break
		if p == null:
			push_warning("Village: no room for %s in cell %d" % [b, id])
			continue
		mesh_path = _last_path
		var roof := Buildings.roof_material(b)
		if roof and Buildings.ROOF_SURFACE.has(def.mesh):
			_last_node.set_surface_override_material(Buildings.ROOF_SURFACE[def.mesh], roof)
		if PITS.has(b):
			_fit_pit(_last_node, b)
			if b == "quarry": # (no bush over its edge)
				clear_spots.append([p, float(BuildingGen.style(b).width) * 0.5 * _last_node.basis.get_scale().x + 0.6])
		_solid.append(_shape(mesh_path, p as Vector2, _last_node.basis.get_scale().x, _last_node.rotation.y, 0.0))
		_add_attached(mesh_path, _last_node)
		decorate.append([b, p, mesh_path, _last_node])
		_contact_shadow(_last_node)
		var mesh_box := _last_node.mesh.get_aabb()
		into.append(PlacedBuilding.new(b, id, _last_node, mesh_box,
			_shape(mesh_path, p as Vector2, _last_node.basis.get_scale().x, _last_node.rotation.y, 0.0)))
		if b == "woodcamp":
			clear_spots.append([p, s.cell_size * 0.3])
	if id == hearth_cell and fire_pos == Vector2.INF:
		# No room for the hall: the fire in the middle of the cell.
		_fire_place(c.centroid, Vector2(0, 1), sc, rng, placed)
	# Signature props next to their building, once every building has room.
	for dec: Array in decorate:
		for prop: String in Buildings.DEFS[dec[0]].get("props", []):
			var pp: Variant = _near(dec[1] as Vector2, area, s.cell_size * 0.16, rng)
			if pp != null and _free(pp as Vector2, 0.25 * sc, placed):
				_place(prop, pp as Vector2, rng.randf() * TAU, sc, placed, 0.25 * sc)
	# Deco from each building's pool where the cell still has room.
	for dec: Array in decorate:
		_place_pool(area, dec[0], dec[2], dec[3], rng, placed)


## Places a building in its slot (direction `slot_angle` from the cell center,
## pushed out as far as needed), front toward the camera, turned by `facing`
## (three-quarter view), on dry ground. `far`: as far out along the slot as
## it fits (shore buildings, right at the water). Returns its position.
## `at`: the slot (Vector3(x, z, yaw) from _slots), tried first.
func _place_building(c: Cell, area: PackedVector2Array, path: String, sc: float,
		slot_angle: float, single: bool, rng: RandomNumberGenerator, placed: Array, allow_side := true,
		facing := 0.0, far := false, at := Vector3.INF, search := true) -> Variant:
	var spot := _find_spot(c, area, path, sc, slot_angle, single, rng, placed, allow_side, facing, far, at, search)
	if spot.is_empty():
		return null
	_place(spot[3] if spot.size() > 3 else path, spot[0], spot[1], sc, placed, -1.0, spot[2])
	return spot[0]


## Searches a spot for a building in the cell's build area (see
## _place_building) without placing it: [position, yaw, footprint with
## spacing margin], or [] if it does not fit anywhere.
func _find_spot(c: Cell, area: PackedVector2Array, path: String, sc: float,
		slot_angle: float, single: bool, rng: RandomNumberGenerator, placed: Array, allow_side := true,
		facing := 0.0, far := false, at := Vector3.INF, search := true) -> Array:
	if path.begins_with(SHORE_HUT):
		return _find_shore_spot(c, area, path, sc, placed, at, search)
	if path == BOATYARD:
		return _yard_spot(c, area, sc, placed, at, search)
	if path == SAWMILL:
		return _mill_spot(c, sc, placed, Vector3.INF if search else at)
	if at != Vector3.INF:
		# First exactly as tested, then this building's own turns (both
		# three-quarter sides).
		var turns: Array = [0.0, 0.35, -0.35, PI * 0.5, -PI * 0.5] if allow_side else [0.0, 0.35, -0.35]
		var p := Vector2(at.x, at.y)
		var jitter := rng.randf_range(-0.12, 0.12)
		var yaws: Array[float] = [at.z]
		for f: float in [facing, -facing]:
			for turn: float in turns:
				yaws.append(FRONT_YAW + f + jitter + turn)
		for yaw in yaws:
			if _fits(c, area, path, p, sc, yaw, 0.35, placed):
				return [p, yaw, _shape(path, p, sc, yaw, 0.35)]
		# A slot the sweep found keeps its own (smaller) spacing (_spot_search).
		if _fits(c, area, path, p, sc, at.z, 0.2, placed):
			return [p, at.z, _shape(path, p, sc, at.z, 0.2)]
	if not search:
		return []
	# Inside a slot test the search may run out of time (slots_ready) and go
	# on from there next call - with its own copy of rng, handed back once it
	# is done; anywhere else it runs to the end.
	if _slot_test.x < 0:
		var once := SpotSearch.new(c, area, path, sc, slot_angle, single, rng, placed, allow_side, facing, far)
		_spot_search(once, 0)
		return once.found
	var s: SpotSearch = _test_search(func() -> SpotSearch:
		var own := RandomNumberGenerator.new()
		own.state = rng.state
		return SpotSearch.new(c, area, path, sc, slot_angle, single, own, placed.duplicate(), allow_side, facing, far))
	if not _spot_search(s, _deadline):
		_scan_pending = true
		_scan_waiting = s
		return []
	rng.state = s.rng.state
	return s.found


## _find_spot's search: 48 tries around the slot angle, then a sweep of 8
## rings x 24 points around the cell.
const SPOT_TRIES := 48 + 8 * 24


## A building's spot search (_find_spot) that can stop and go on later:
## its arguments, the next try (SPOT_TRIES) and the spot found.
class SpotSearch:
	var c: Cell
	var area: PackedVector2Array
	var path: String
	var sc: float
	var slot_angle: float
	var single: bool
	var rng: RandomNumberGenerator
	var placed: Array
	var allow_side: bool
	var facing: float
	var far: bool
	var next := 0
	var found := []

	func _init(p_c: Cell, p_area: PackedVector2Array, p_path: String, p_sc: float, p_slot_angle: float,
			p_single: bool, p_rng: RandomNumberGenerator, p_placed: Array, p_allow_side: bool,
			p_facing: float, p_far: bool) -> void:
		c = p_c
		area = p_area
		path = p_path
		sc = p_sc
		slot_angle = p_slot_angle
		single = p_single
		rng = p_rng
		placed = p_placed
		allow_side = p_allow_side
		facing = p_facing
		far = p_far


## Goes on with the search's tries until a spot is found or none is left
## (true) or past `deadline` (false; 0: no limit).
func _spot_search(s: SpotSearch, deadline: int) -> bool:
	var cs := gen.settings.cell_size
	var origin := s.c.land_center
	var turns: Array = [0.0, 0.35, -0.35, PI * 0.5, -PI * 0.5] if s.allow_side else [0.0, 0.35, -0.35]
	var sweep_turns: Array = [0.0, 0.4, -0.4, 0.8, -0.8, PI * 0.5, -PI * 0.5] if s.allow_side else [0.0, 0.4, -0.4]
	while s.next < SPOT_TRIES:
		var attempt := s.next
		s.next += 1
		if attempt < 48:
			var step := 11 - attempt % 12 if s.far else attempt % 12
			var dist := 0.0 if s.single and attempt < 6 and not s.far else cs * (0.12 + 0.03 * step)
			var a := s.slot_angle + (attempt / 12) * 0.35 * (1.0 if attempt % 2 == 0 else -1.0)
			var p := origin + Vector2(cos(a), sin(a)) * dist
			# Front toward the camera with a little natural jitter; if it does
			# not fit, turned a bit further, then sideways - never the back.
			var yaw := FRONT_YAW + s.facing + s.rng.randf_range(-0.12, 0.12)
			for turn: float in turns:
				if _fits(s.c, s.area, s.path, p, s.sc, yaw + turn, 0.35, s.placed):
					s.found = [p, yaw + turn, _shape(s.path, p, s.sc, yaw + turn, 0.35)]
					s.next = SPOT_TRIES
					return true
		else:
			# Fallback: sweep the whole cell (any direction, any rotation).
			var ring := (attempt - 48) / 24
			var a := TAU * ((attempt - 48) % 24) / 24.0
			var p := origin + Vector2(cos(a), sin(a)) * cs * (0.05 + 0.05 * ring)
			for turn: float in sweep_turns:
				var yaw := FRONT_YAW + s.facing + turn
				if _fits(s.c, s.area, s.path, p, s.sc, yaw, 0.2, s.placed):
					s.found = [p, yaw, _shape(s.path, p, s.sc, yaw, 0.2)]
					s.next = SPOT_TRIES
					return true
		if deadline > 0 and Time.get_ticks_usec() > deadline:
			return false
	return true


## The fishers hut stands ON the shoreline, built lengthwise out into the
## water: the land end of its shed (local -z) on the bank, the rest of it and
## the pier (local +z) out over the water.
const SHORE_HUT := "gen://fishers"
## Its mirror image: the pier on the shed's left.
const SHORE_HUT_LEFT := "gen://fishers/1"
## Water depth under the pier end (shallower is a puddle or a wet bank).
const SHORE_DEPTH := 0.15


## Searches the cell for a shoreline spot for the fishers hut: every point of
## the build area, turned so the pier points at the water nearby, with the
## pier on the shed's right (SHORE_HUT) or left (SHORE_HUT_LEFT). Prefers the
## pier toward the camera, the deepest reach out over the water, and (where
## both fit) the cell's own side, so huts mix. [position, yaw, footprint with
## margin, model path] or []. `at` is tried first; with `search` off it is
## the only spot tried.
func _find_shore_spot(c: Cell, area: PackedVector2Array, path: String, sc: float,
		placed: Array, at := Vector3.INF, search := true) -> Array:
	var sides := [SHORE_HUT, SHORE_HUT_LEFT]
	if at != Vector3.INF:
		var ap := Vector2(at.x, at.y)
		for sp: String in sides:
			if _fits_shore(c, area, sp, ap, sc, at.z, placed) >= 0.0:
				return [ap, at.z, _shape(sp, ap, sc, at.z, 0.35), sp]
	if not search:
		return []
	# Inside a slot test the search may run out of time (slots_ready) and go
	# on from there next call; anywhere else it runs to the end.
	if _slot_test.x < 0:
		var once := ShoreScan.new(self, c, area, sc, placed)
		_shore_scan(once, 0)
		return once.best
	var scan: ShoreScan = _test_search(func() -> ShoreScan: return ShoreScan.new(self, c, area, sc, placed))
	if not _shore_scan(scan, _deadline):
		_scan_pending = true
		_scan_waiting = scan
		return []
	return scan.best


## A bank search for the fishers hut (_find_shore_spot) that can stop and go
## on later: where it is on its grid of points, and the best spot so far.
class ShoreScan:
	var c: Cell
	var area: PackedVector2Array
	var sc: float
	var placed: Array
	var lo: Vector2
	var hi: Vector2
	var step: float
	var own: String
	var x: float
	var y: float
	var best := []
	var best_score := -INF
	## _shore_dims of both mirror images (SHORE_HUT, SHORE_HUT_LEFT).
	var dims: Array[PackedFloat64Array] = []
	## Per mirror image and turn (index side * 24 + turn): the pier end's
	## offset from the hut's position, in two parts (as _fits_shore adds them).
	var tip_side := PackedVector2Array()
	var tip_fwd := PackedVector2Array()

	func _init(v: Village, p_c: Cell, p_area: PackedVector2Array, p_sc: float, p_placed: Array) -> void:
		c = p_c
		area = p_area
		sc = p_sc
		dims = [v._shore_dims(Village.SHORE_HUT, sc), v._shore_dims(Village.SHORE_HUT_LEFT, sc)]
		for d in dims:
			for k in 24:
				var yaw := TAU * k / 24.0
				tip_side.append(Village._turned(Vector2(1, 0), yaw) * d[3])
				tip_fwd.append(Village._turned(Vector2(0, 1), yaw) * (d[0] * 0.5 - 0.1 * sc))
		placed = p_placed.duplicate()
		lo = area[0]
		hi = area[0]
		for q in area:
			lo = lo.min(q)
			hi = hi.max(q)
		step = v.gen.settings.cell_size * 0.035
		own = [Village.SHORE_HUT, Village.SHORE_HUT_LEFT][hash(Vector2i(v.gen.settings.world_seed, c.id)) % 2]
		x = lo.x
		y = lo.y


## Searches on through the scan's grid, row by row (every point, every turn,
## both mirror images), until done (true) or past `deadline` (false; 0:
## no limit).
func _shore_scan(s: ShoreScan, deadline: int) -> bool:
	var sides := [SHORE_HUT, SHORE_HUT_LEFT]
	while s.y <= s.hi.y:
		while s.x <= s.hi.x:
			var p := Vector2(s.x, s.y)
			if Geometry2D.is_point_in_polygon(p, s.c.outline):
				for k in 24:
					var yaw := TAU * k / 24.0
					for i in 2:
						# Pier end on open water? (_fits_shore's first test, on
						# its own: most spots fail it.)
						if not _deep(p + s.tip_side[i * 24 + k] + s.tip_fwd[i * 24 + k]):
							continue
						var sp: String = sides[i]
						var score := _fits_shore(s.c, s.area, sp, p, s.sc, yaw, s.placed, s.dims[i])
						if score < 0.0:
							continue
						# Pier toward the camera (+z) reads best; then how far
						# out over the water it reaches; then the cell's side.
						score += 0.6 * cos(yaw) + (0.3 if sp == s.own else 0.0)
						if score > s.best_score:
							s.best_score = score
							s.best = [p, yaw, _shape(sp, p, s.sc, yaw, 0.35), sp]
			s.x += s.step
			if deadline > 0 and Time.get_ticks_usec() > deadline:
				return false
		s.x = s.lo.x
		s.y += s.step
	return true


## The fishers hut's layout for _fits_shore, by model path and scale:
## [footprint length, shed length, pier width, pier x, shed depth, shed x].
## BuildingGen._fishers: the shed on the left, the pier on its right running
## from the shed's middle on past its water end.
func _shore_dims(path: String, sc: float) -> PackedFloat64Array:
	var fp := _footprint(path) * sc
	var st: Resource = BuildingGen.style("fishers")
	var pw := BuildingGen.FISHERS_PIER_W * sc
	var px := BuildingGen.fishers_pier_x() * sc * (-1.0 if path == SHORE_HUT_LEFT else 1.0)
	var dw := (float(st.shed_depth) + 0.15) * sc
	return PackedFloat64Array([fp.y, float(st.length) * sc, pw, px, dw, px - signf(px) * (dw + pw) * 0.5])


## Score >= 0 if the fishers hut fits at p turned by yaw (see SHORE_HUT):
## shed strip on dry land in the build area, pier end over open water (it may
## reach over a river on the cell border), clear of everything placed; -1 if
## it does not fit.
## `dims`: _shore_dims(path, sc) if worked out already (the bank search
## tries tens of thousands of spots).
func _fits_shore(c: Cell, area: PackedVector2Array, path: String, p: Vector2, sc: float,
		yaw: float, placed: Array, dims := PackedFloat64Array()) -> float:
	if dims.is_empty():
		dims = _shore_dims(path, sc)
	var fp_y := dims[0]
	var sl := dims[1]
	var pw := dims[2]
	var px := dims[3]
	var dw := dims[4]
	var shed_x := dims[5]
	var fwd := _turned(Vector2(0, 1), yaw)
	var side := _turned(Vector2(1, 0), yaw)
	var z_back := -fp_y * 0.5
	# Pier end: in open water (not a puddle), and beside it on one side.
	var tip := p + side * px + fwd * (fp_y * 0.5 - 0.1 * sc)
	if not _deep(tip):
		return -1.0
	var wet_sides := 0
	for sx: float in [-1.0, 1.0]:
		if _deep(tip + side * sx * (pw * 0.5 + 0.25 * sc)):
			wet_sides += 1
	if wet_sides == 0:
		return -1.0
	# The part of the pier past the shed stands in the water: already wet
	# beside the shed's water end, open water along its middle.
	var pier0 := p + side * px + fwd * (z_back + sl)
	if not _wet(pier0) or not _deep(pier0.lerp(tip, 0.5)):
		return -1.0
	# On land: the shed's land half, dry, its back in the build area (the
	# area is inset from the waterline, so the front may reach to the bank).
	var shed := sl * 0.5
	var back := p + side * shed_x + fwd * (z_back + shed * 0.5)
	var strip := _rect(back, Vector2(dw, shed), yaw, 0.0)
	var rear := _rect(back - fwd * shed * 0.25, Vector2(dw, shed * 0.5), yaw, 0.0)
	if not _inside(area, rear) or not _dry(strip):
		return -1.0
	var rect := _shape(path, p, sc, yaw, 0.35)
	if not _free_poly(rect, placed):
		return -1.0
	for h in c.land_holes:
		if not Geometry2D.intersect_polygons(strip, h).is_empty():
			return -1.0
	# Better still when the shed's water end stands in the water too, and
	# the pier reaches deep.
	var shed_wet := 1.0 if _wet(p + side * shed_x + fwd * (z_back + sl * 0.85)) else 0.0
	var deep_start := 0.5 if _deep(pier0) else 0.0
	return 0.5 * wet_sides + shed_wet + deep_start


## A fishers hut fits on one of cell c's free shore slots (with what stands
## there now). Cached per cell until its building count changes.
func fits_on_shore(c: Cell) -> bool:
	var key := Vector2i(c.id, c.buildings.size())
	if _shore_cache.has(key):
		return _shore_cache[key]
	# On one of its free shore slots - the bank spots the pegs show
	# (BuildSpots); cached, so no new search along the whole bank.
	var ok := false
	for s: Vector3 in free_slots(c, Buildings.CellType.SHORE):
		if fits_at(c.id, "fishers", s):
			ok = true
			break
	_shore_cache[key] = ok
	return ok


var _shore_cache := {}


## Open water at p: a river at least SHORE_DEPTH deep, or a lake.
func _deep(p: Vector2) -> bool:
	var g := gen.surface_at(p)
	return g < gen.settings.water_level - SHORE_DEPTH or gen.water_at(p) - g > SHORE_DEPTH


## Ground height under the fishers hut's shed (the pier stands at that
## height out over the water instead of sinking to the riverbed).
func _shore_height(p: Vector2, yaw: float, sc: float) -> float:
	var fp := _footprint(SHORE_HUT) * sc
	var back := p + _turned(Vector2(0, 1), yaw) * (-fp.y * 0.35)
	return gen.surface_at(back)


## The boatyard stands on the shore like the fishers hut: its bank (and its
## door, local +z) on dry land, the slip and the piers round it (local -z)
## out over open water. BuildingGen._boatyard's mesh meta "shore": (the
## bank's middle z, its depth, the piers' far end z), model units.
const BOATYARD := "gen://boatyard"


## [width, bank middle z, bank depth, far end z], scaled.
func _yard_dims(sc: float) -> PackedFloat64Array:
	var sh: Vector3 = Vegetation.model_mesh(BOATYARD).get_meta("shore", Vector3(0.6, 0.3, -0.8))
	var fp := _footprint(BOATYARD) * sc
	return PackedFloat64Array([fp.x, sh.x * sc, sh.y * sc, sh.z * sc])


## Score >= 0 if the boatyard fits at p turned by yaw: the far end of its
## piers over open water, most of the slip wet, the back of its bank dry and
## in the build area, clear of everything placed; -1 if it does not fit.
func _fits_yard(c: Cell, area: PackedVector2Array, p: Vector2, sc: float, yaw: float,
		placed: Array, dims: PackedFloat64Array, dug := true) -> float:
	var fwd := _turned(Vector2(0, 1), yaw)
	var side := _turned(Vector2(1, 0), yaw)
	if not _roomy(p + fwd * (dims[3] + 0.15 * sc), -fwd):
		return _fits_dug_yard(c, area, p, sc, yaw, placed, dims) if dug else -1.0
	# The bank's back on dry land, its middle in the build area (the yard is
	# about a cell wide: its ends may reach past the area, like the fishers
	# hut's pier).
	var rear := _rect(p + fwd * (dims[1] + dims[2] * 0.25), Vector2(dims[0] * 0.85, dims[2] * 0.5), yaw, 0.0)
	var mid := _rect(p + fwd * (dims[1] + dims[2] * 0.25), Vector2(dims[0] * 0.35, dims[2] * 0.5), yaw, 0.0)
	if not _inside(area, mid) or not _dry(rear):
		return -1.0
	var wet := 0
	var deep := 0
	var z0 := dims[1] - dims[2] * 0.5
	for i in 3:
		for j in 3:
			var q := p + side * (dims[0] * 0.35 * (j - 1)) + fwd * lerpf(z0, dims[3] + 0.1 * sc, (i + 1) / 3.0)
			if _wet(q):
				wet += 1
			if _deep(q):
				deep += 1
	if wet < 7:
		return -1.0
	if not _free_poly(_shape(BOATYARD, p, sc, yaw, 0.35), placed):
		return -1.0
	for h in c.land_holes:
		if not Geometry2D.intersect_polygons(rear, h).is_empty():
			return -1.0
	return (wet + deep) / 9.0


## Open water from `p` on along `dir`, YARD_ROOM far: a lake or a wide river.
func _roomy(p: Vector2, dir: Vector2) -> bool:
	for i in 8:
		if not _deep(p + dir * (YARD_ROOM * i / 7.0)):
			return false
	return true


## Free water a yard standing out in it leaves before its piers (m); with
## less, it stands back on the bank and has its slip dug (the user, 2026-12-29:
## yards on small rivers reached across them).
const YARD_ROOM := 7.0
## Such a yard's front: this far (m) from the river at best - its channel is
## where the boats turn - and at most; its floor over the water at most, and
## how much higher the ground it is cut into may be.
const YARD_BACK := 1.4
const YARD_BACK_MAX := 2.8
const YARD_OVER := 0.75
const YARD_CUT := 2.2


## The same for a yard on a small river's bank: all of it on dry, fairly level
## land, the river close before its front.
func _fits_dug_yard(c: Cell, area: PackedVector2Array, p: Vector2, sc: float, yaw: float,
		placed: Array, dims: PackedFloat64Array) -> float:
	var fwd := _turned(Vector2(0, 1), yaw)
	var side := _turned(Vector2(1, 0), yaw)
	var front := p + fwd * dims[3]
	if _wet(front) or not _deep(front - fwd * (YARD_BACK_MAX + 0.9)) and not _deep(front - fwd * (YARD_BACK + 0.9)):
		return -1.0
	var back := 0.0
	while back <= YARD_BACK_MAX and not _wet(front - fwd * back):
		back += 0.4
	if back > YARD_BACK_MAX:
		return -1.0
	var mid := _rect(p + fwd * (dims[1] + dims[2] * 0.25), Vector2(dims[0] * 0.35, dims[2] * 0.5), yaw, 0.0)
	if not _inside(area, mid):
		return -1.0
	var level := river_level(front - fwd * (back + 0.8))
	var rear := dims[1] + dims[2] * 0.5
	var high := -INF
	for i in 3:
		for j in 4:
			var q := p + side * (dims[0] * 0.48 * (i - 1)) + fwd * lerpf(dims[3], rear, j / 3.0)
			if _wet(q):
				return -1.0
			var id := gen.cell_at(q)
			if id < 0 or not gen.cells[id].playable or gen.cells[id].terrain == Cell.Terrain.FIELD \
					or gen.is_terrace_wall(q):
				return -1.0
			high = maxf(high, gen.surface_at(q))
	if high - level > YARD_CUT:
		return -1.0
	var shape := _shape(BOATYARD, p, sc, yaw, 0.35)
	if not _free_poly(shape, placed):
		return -1.0
	for h in c.land_holes:
		if not Geometry2D.intersect_polygons(shape, h).is_empty():
			return -1.0
	return 0.9 - absf(back - YARD_BACK) * 0.25 - maxf(high - level - YARD_OVER, 0.0) * 0.3


## Height of the water at p, a river's or the lakes'.
func river_level(p: Vector2) -> float:
	return maxf(gen.settings.water_level, gen.water_at(p))


## The water a yard at `p` has its slip dug down to (NAN: it stands out over
## open water, nothing to dig).
func slip_water(p: Vector2, yaw: float, sc: float) -> float:
	var dims := _yard_dims(sc)
	var fwd := _turned(Vector2(0, 1), yaw)
	var front := p + fwd * dims[3]
	if _wet(front):
		return NAN
	for i in 12:
		var q := front - fwd * (i * 0.4)
		if _deep(q):
			return river_level(q)
	return NAN


## A shore spot for the boatyard: [position, yaw, footprint with margin] or
## []. `at` (a slot or a peg, e.g. one tested with the fishers hut) is
## searched round first; with `search` off only round it, else on along the
## whole cell. Prefers the bank toward the camera (+z), then the most water.
## Cached per cell, `at` and what stands near. Takes some 70 ms: BuildSpots
## has it worked out ahead in slices (yard_ready).
func _yard_spot(c: Cell, area: PackedVector2Array, sc: float, placed: Array, at := Vector3.INF,
		search := true) -> Array:
	var dims := _yard_dims(sc)
	# Only what stands about the cell counts (a building elsewhere does not
	# undo the search).
	var box := Rect2(c.outline[0], Vector2.ZERO)
	for v in c.outline:
		box = box.expand(v)
	if at != Vector3.INF:
		box = box.expand(Vector2(at.x, at.y))
	box = box.grow((dims[0] + dims[2] + absf(dims[3])) * 2.0)
	var near := placed.filter(func(shape: PackedVector2Array) -> bool:
		if shape.is_empty():
			return false
		var b := Rect2(shape[0], Vector2.ZERO)
		for p in shape:
			b = b.expand(p)
		return b.intersects(box, true))
	var key := [c.id, at, sc, hash(near), search]
	if _yard_cache.has(key):
		return _yard_cache[key]
	var scan: YardScan = _yard_scans.get(key)
	if scan == null:
		scan = YardScan.new()
		scan.c = c
		scan.area = area
		scan.sc = sc
		scan.near = near
		scan.at = at
		scan.search = search
		scan.dims = dims
		_yard_points(scan)
		_yard_scans[key] = scan
	if not _yard_scan(scan, _yard_deadline):
		_yard_pending = true
		return []
	_yard_scans.erase(key)
	_yard_cache[key] = scan.best
	return scan.best


## A boatyard spot's search under way (_yard_spot): the points to try, how
## far it is, the best so far. `whole`: along the whole cell by now.
class YardScan:
	var c: Cell
	var area: PackedVector2Array
	var sc := 1.0
	var near: Array = []
	var at := Vector3.INF
	var search := true
	var dims: PackedFloat64Array
	var points := PackedVector2Array()
	var i := 0
	var whole := false
	var best := []
	var best_s := -INF


## The points round `at`, or (`whole`) all over the cell.
func _yard_points(s: YardScan) -> void:
	var step := gen.settings.cell_size * 0.04
	s.points = PackedVector2Array()
	s.i = 0
	if not s.whole:
		if s.at == Vector3.INF:
			return
		var ap := Vector2(s.at.x, s.at.y)
		var r := s.dims[2] + absf(s.dims[3])
		var n := ceili(r / step)
		for ix in range(-n, n + 1):
			for iy in range(-n, n + 1):
				var q := ap + Vector2(ix, iy) * step
				if q.distance_to(ap) <= r:
					s.points.append(q)
		return
	var lo := s.c.outline[0]
	var hi := s.c.outline[0]
	for v in s.c.outline:
		lo = lo.min(v)
		hi = hi.max(v)
	var y := lo.y
	while y <= hi.y:
		var x := lo.x
		while x <= hi.x:
			if Geometry2D.is_point_in_polygon(Vector2(x, y), s.c.outline):
				s.points.append(Vector2(x, y))
			x += step
		y += step


## Goes on with search `s` till it is done (true) or past `deadline`
## (Time.get_ticks_usec, false; 0: no limit).
func _yard_scan(s: YardScan, deadline: int) -> bool:
	while true:
		while s.i < s.points.size():
			if deadline > 0 and Time.get_ticks_usec() > deadline:
				return false
			var q := s.points[s.i]
			s.i += 1
			for k in 24:
				var yaw := TAU * k / 24.0
				var score := _fits_yard(s.c, s.area, q, s.sc, yaw, s.near, s.dims, s.i % 3 == 0)
				if score < 0.0:
					continue
				score += 0.6 * cos(yaw)
				if s.at != Vector3.INF and not s.whole:
					score -= q.distance_to(Vector2(s.at.x, s.at.y)) / (s.dims[2] + absf(s.dims[3]))
				if score > s.best_s:
					s.best_s = score
					s.best = [q, yaw, _shape(BOATYARD, q, s.sc, yaw, 0.35)]
		if s.whole or not s.best.is_empty() or not s.search:
			return true
		s.whole = true # (nothing round `at`: the whole cell)
		_yard_points(s)
	return true


## Works out whether a boatyard fits cell `c` and its peg `at` till
## `deadline`: true once both answers are at hand (Zones.options_at asks
## them), false if time ran out - it goes on from there next call.
func yard_ready(c: Cell, at: Vector3, deadline: int) -> bool:
	_yard_deadline = deadline
	_yard_pending = false
	fits_yard_on_shore(c)
	if not _yard_pending:
		fits_at(c.id, "boatyard", at)
	_yard_deadline = 0
	var done := not _yard_pending
	_yard_pending = false
	return done


var _yard_cache := {}
## Searches under way, by the cache's key; the time limit while yard_ready
## asks (0: none), and whether it ran out.
var _yard_scans := {}
var _yard_deadline := 0
var _yard_pending := false


## The boatyard fits on cell c's shore (its next slot, else anywhere along the
## bank; with what stands there now): where an order would put it
## (add_site). Cached per cell until its building count changes.
func fits_yard_on_shore(c: Cell) -> bool:
	var key := Vector2i(c.id, c.buildings.size())
	if not _yard_fits.has(key):
		var fits := not _site_spot(c.id, "boatyard").is_empty()
		if _yard_pending: # (out of time: not known yet)
			return false
		_yard_fits[key] = fits
	return _yard_fits[key]


var _yard_fits := {}


## The boatyard's height: the highest ground under its bank (the piers stand
## at that height out over the water, like the fishers hut's).
func _yard_height(p: Vector2, yaw: float, sc: float) -> float:
	var dims := _yard_dims(sc)
	var fwd := _turned(Vector2(0, 1), yaw)
	var side := _turned(Vector2(1, 0), yaw)
	var y := -INF
	for i in 3:
		for j in 2:
			var q := p + side * (dims[0] * 0.4 * (i - 1)) + fwd * (dims[1] + dims[2] * (0.4 * j - 0.1))
			y = maxf(y, gen.surface_at(q))
	var w := slip_water(p, yaw, sc)
	return y if is_nan(w) else minf(y, w + YARD_OVER) # (cut into the bank)


## The sawmill stands on a river's bank, its back (local -z) and its wheel out
## over the water; no lake, nothing turns the wheel there.
const LOG_DRIVE := preload("res://scripts/core/village/log_drive.gd")
const SAWMILL := "gen://sawmill"
const SAWMILL_GEN := preload("res://scripts/core/village/sawmill_gen.gd")
## How far (m) from its peg it may stand, how much of it hangs over the water,
## and the most its bank may rise over the river.
const MILL_NEAR := 6.0
const MILL_OVER := 0.45
const MILL_RISE := 1.7
## Its floor over the water (m), at least and at most.
const MILL_FLOOR := Vector2(0.3, 1.0)


## [position, yaw, footprint with margin] on the river nearest `at` (INF:
## anywhere in the cell), [] if it fits nowhere. Best with the wheel behind it as
## the camera sees it: in front it would hide the saw.
func _mill_spot(c: Cell, sc: float, placed: Array, at := Vector3.INF) -> Array:
	var found := []
	var peg := Vector2(at.x, at.y)
	var half := SAWMILL_GEN.DEEP * 0.5 * sc
	for r in gen.river_paths.size():
		var path := gen.river_paths[r]
		for k in range(6, path.size() - 8):
			var q := path[k]
			if q.distance_to(peg if at != Vector3.INF else c.centroid) > (MILL_NEAR + 4.0 if at != Vector3.INF else gen.settings.cell_size):
				continue
			var t := (path[k + 3] - path[k - 3]).normalized()
			for n: Vector2 in [Vector2(-t.y, t.x), Vector2(t.y, -t.x)]:
				var e := 0.0
				while e < 5.0 and _wet(q + n * e):
					e += 0.15
				var p := q + n * (e + half - MILL_OVER)
				if e < 0.6 or e >= 5.0 or gen.cell_at(p) != c.id:
					continue
				var s := n.dot(Vector2(0.5, 0.866)) * 0.8
				if at != Vector3.INF:
					if p.distance_to(peg) > MILL_NEAR:
						continue
					s -= p.distance_to(peg) / MILL_NEAR
				found.append([s, p, n, q - n * (e + 1.2)])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	# (Where nobody gets to: spots by one that failed are not tried again.)
	var cut_off: Array[Array] = []
	for f: Array in found:
		var p: Vector2 = f[1]
		var n: Vector2 = f[2]
		if cut_off.any(func(o: Array) -> bool: return p.distance_to(o[0]) < 1.6 and n.dot(o[1]) > 0.0) \
				or not _fits_mill(c, p, sc, n, placed):
			continue
		var yaw := atan2(n.x, n.y)
		var shape := _shape(SAWMILL, p, sc, yaw, 0.35)
		if on_foot.is_valid() and not on_foot.call(p + n * (half + 1.3), f[3], shape):
			cut_off.append([p, n])
			continue
		return [p, yaw, shape]
	return []


## (land side, other bank, shape) -> whether people still get to a mill's land
## side with it standing there, and it shuts no crossing (LogDrive).
var on_foot: Callable
## () -> WalkPaths of the whole land for villagers (Land.foot_paths).
var foot_paths: Callable


## (Any dry strip of the bank will do, not only the cell's build area: that is
## its largest piece of land, and a river often leaves the near one smaller.)
func _fits_mill(c: Cell, p: Vector2, sc: float, out: Vector2, placed: Array) -> bool:
	var yaw := atan2(out.x, out.y)
	if not _wet(p + out * SAWMILL_GEN.WHEEL_Z * sc):
		return false
	var size := _footprint(SAWMILL) * sc
	var rear := _rect(p + out * size.y * 0.27, Vector2(size.x, size.y * 0.42), yaw, 0.0)
	if not _dry(rear) or not _free_poly(_shape(SAWMILL, p, sc, yaw, 0.35), placed):
		return false
	if _on_bridge(_shape(SAWMILL, p, sc, yaw, 0.6)):
		return false
	var level := river_level(p + out * SAWMILL_GEN.WHEEL_Z * sc)
	for v in rear:
		var id := gen.cell_at(v)
		if id < 0 or not gen.cells[id].playable or gen.cells[id].terrain == Cell.Terrain.FIELD or gen.surface_at(v) - level > MILL_RISE:
			return false
	for h in c.land_holes:
		if not Geometry2D.intersect_polygons(rear, h).is_empty():
			return false
	return true


## Whether a footbridge runs through `poly` or ends in it (its boards lie over
## the bank a good way).
func _on_bridge(poly: PackedVector2Array) -> bool:
	for d in gen.bridge_decks:
		if not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(d.pts), poly).is_empty():
			return true
	return false


func _mill_height(p: Vector2, yaw: float, sc: float) -> float:
	var out := _turned(Vector2(0, 1), yaw)
	var level := river_level(p + out * SAWMILL_GEN.WHEEL_Z * sc)
	return clampf(gen.surface_at(p + out * SAWMILL_GEN.DEEP * 0.4 * sc) + 0.05, level + MILL_FLOOR.x, level + MILL_FLOOR.y)


## Cells with ground on a river's bank, whether or not it runs through them.
func on_river(c: Cell) -> bool:
	if _on_river.is_empty():
		_on_river[-1] = true
		for path in gen.river_paths:
			for k in range(3, path.size() - 3, 2):
				var t := (path[k + 3] - path[k - 3]).normalized()
				for n: Vector2 in [Vector2(-t.y, t.x), Vector2(t.y, -t.x)]:
					_on_river[gen.cell_at(path[k] + n * 3.6)] = true
	return _on_river.has(c.id)


var _on_river := {}


func fits_mill_on_shore(c: Cell) -> bool:
	return _mill_peg(c) != Vector3.INF


## Where in cell `c` a sawmill would stand (x, y, yaw), INF: nowhere. Asked
## again now and then: a bridge opens the other bank.
func _mill_peg(c: Cell) -> Vector3:
	var key := Vector2i(c.id, c.buildings.size())
	if not _mill_fits.has(key) or Time.get_ticks_msec() > int(_mill_fits[key][1]):
		var f := _site_frame(c.id, "sawmill")
		var spot := [] if f.is_empty() or not on_river(c) else _mill_spot(c, f[2], f[3])
		_mill_fits[key] = [Vector3.INF if spot.is_empty() else Vector3(spot[0].x, spot[0].y, spot[1]),
			Time.get_ticks_msec() + 10000 + c.id * 37]
	return _mill_fits[key][0]


var _mill_fits := {}


## The building fits at p: inside the build area, on dry ground, clear of a
## pond hole in the cell and of everything placed (with `margin` spacing).
## Either side of a way up's trail kept free of buildings (m): the trail
## drawn on the ground; the rest of the cell fills like any other, people
## walk round (the user, 2026-12-21: "Build right up to the path").
const WAY_KEEP := 0.5


## The trail over the ways up through cell c, WAY_KEEP either side, as
## shapes buildings keep off (none off the ways up).
func _way_feet(c: Cell) -> Array:
	var out: Array = []
	for r: LandGenerator.HIGHLAND_CLIFFS.Ramp in gen.cliff_ramps:
		if (r.cells.has(c.id) or r.from == c.id or r.to == c.id) and r.line.size() >= 2:
			out.append_array(Geometry2D.offset_polyline(r.line, WAY_KEEP, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND))
	return out


func _fits(c: Cell, area: PackedVector2Array, path: String, p: Vector2, sc: float, yaw: float,
		margin: float, placed: Array) -> bool:
	if not _inside(area, _shape(path, p, sc, yaw, 0.0)):
		return false
	var rect := _shape(path, p, sc, yaw, margin)
	if not _free_poly(rect, placed) or not _dry(rect):
		return false
	for h in c.land_holes:
		if not Geometry2D.intersect_polygons(rect, h).is_empty():
			return false
	return _even(rect, YARD_RISE if path.begins_with("gen://training_camp") else MAX_RISE)


## On a map with cliffs, the most the ground may rise under a building and
## its margin (m): it stands on the lowest of it, so a cliff's foot in there
## swallows it, and who works there can't get out (the user, 2026-12-22: "my
## new training camp landed inside the hill"). A gentle way up passes. A
## training camp is an open yard, men drill all over it: less.
const MAX_RISE := 1.1
const YARD_RISE := 0.9


## No more than `most` between the lowest and the highest ground in `poly`.
func _even(poly: PackedVector2Array, most: float) -> bool:
	if gen.settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		return true
	var mid := Vector2.ZERO
	for q in poly:
		mid += q / poly.size()
	var lo := gen.surface_at(mid)
	var hi := lo
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var n := maxi(ceili(a.distance_to(b) / 0.8), 1)
		for k in n:
			var edge := a.lerp(b, float(k) / n)
			for y: float in [gen.surface_at(edge), gen.surface_at(edge.lerp(mid, 0.5))]:
				lo = minf(lo, y)
				hi = maxf(hi, y)
		if hi - lo > most:
			return false
	return true


## The clan hall in the fire cell: roughly in the middle of the cell, its L
## around the yard (mesh meta "yard") where the fire burns, the yard open to
## the camera; then the two are set apart (_set_apart). Places the fire and
## its benches too. Returns the hall's position, null if it does not fit.
func _place_hall(c: Cell, area: PackedVector2Array, path: String, sc: float, facing: float,
		rng: RandomNumberGenerator, placed: Array) -> Variant:
	var cs := gen.settings.cell_size
	var yard: Vector2 = Vegetation.model_mesh(path).get_meta("yard", Vector2.ZERO)
	for shrink: float in [1.0, 0.94, 0.88]:
		for ring in 6:
			for k in (1 if ring == 0 else 8):
				var off := Vector2.from_angle(TAU * k / 8.0) * cs * 0.05 * ring
				var p := c.centroid + Vector2(0, -cs * 0.03) + off
				for turn: float in [0.0, 0.12, -0.12]:
					var yaw := FRONT_YAW + facing + turn
					var shape := _shape(path, p, sc * shrink, yaw, 0.0)
					var fire := p + _turned(yard, yaw) * sc * shrink
					if _inside(area, shape) and _dry(shape) and Geometry2D.is_point_in_polygon(fire, area) \
							and _free_poly(shape, placed):
						# Apart from each other, as far as the cell has room. (The
						# cells round it are laid out as if they stood close:
						# `placed` keeps those spots, `_solid` has the true ones.)
						var open := _turned(Vector2(0, 1), yaw)
						var apart := _set_apart(c, area, shape, fire, open)
						var hall_at: Vector2 = p + apart[0]
						_place(path, hall_at, yaw, sc * shrink, [])
						var hall := _last_node
						placed.append(_shape(path, p, sc * shrink, yaw, 0.3))
						_fire_place(fire + apart[1], open, sc, rng, placed, fire)
						_last_node = hall # the benches are placed after it
						_last_path = path
						return hall_at
	return null


## The fire's ring of stones (radius, m) and how near its middle may come to
## the cell's border (the user, 2026-12-27: as far from the hall as it goes,
## right up to the border).
const FIRE_STONES := 1.35
const FIRE_BORDER := 1.3
## How far the hall may step back / aside and the fire come forward / aside
## for it (m), tried in steps of APART_STEP.
const APART_HALL := Vector2(1.25, 1.0)
const APART_FIRE := Vector2(3.0, 1.0)
const APART_STEP := 0.25


## How far the hall (`shape`, its footprint) and its fire move apart: [the
## hall's move, the fire's], for the most clear ground between them the cell
## has room for. `open`: the way the hall faces.
func _set_apart(c: Cell, area: PackedVector2Array, shape: PackedVector2Array, fire: Vector2, open: Vector2) -> Array:
	var side := Vector2(open.y, -open.x)
	var fires: Array[Vector2] = [] # the fire's moves with room for it
	for f in int(APART_FIRE.x / APART_STEP) + 1:
		for a in range(-int(APART_FIRE.y / APART_STEP), int(APART_FIRE.y / APART_STEP) + 1):
			var move := (open * f + side * a) * APART_STEP
			var at := fire + move
			if move == Vector2.ZERO or (Geometry2D.is_point_in_polygon(at, c.outline)
					and _to_outline(at, c.outline) >= FIRE_BORDER and _dry(_circle(at, FIRE_STONES))):
				fires.append(move)
	var best := [Vector2.ZERO, Vector2.ZERO]
	var best_s := -INF
	for b in int(APART_HALL.x / APART_STEP) + 1:
		for a in range(-int(APART_HALL.y / APART_STEP), int(APART_HALL.y / APART_STEP) + 1):
			var back: Vector2 = (side * a - open * b) * APART_STEP
			var moved := Transform2D(0.0, back) * shape
			if not _inside(area, moved) or not _dry(moved):
				continue
			for move in fires:
				# (Of two as good, the smaller move.)
				var s := _to_outline(fire + move, moved) - 0.05 * (back.length() + move.length())
				if s > best_s:
					best_s = s
					best = [back, move]
	return best


## How far p is from a polygon's outline.
static func _to_outline(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for i in poly.size():
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])))
	return d


## The central fire at p and log benches around it on its open side (`open`:
## the direction the yard opens to), the player starting in front of it.
## `kept`: the spot to keep for it in `placed` instead (_place_hall).
func _fire_place(p: Vector2, open: Vector2, sc: float, rng: RandomNumberGenerator, placed: Array,
		kept := Vector2.INF) -> void:
	var cs := gen.settings.cell_size
	fire_pos = p
	spawn_pos = p + open * cs * 0.3
	var benches: Array[PackedVector2Array] = []
	for k in 3:
		var dir := open.rotated((k - 1) * 0.95 - 0.35 + rng.randf_range(-0.12, 0.12))
		var bp := p + dir * cs * 0.19
		var look := p - bp
		var foot := _circle(bp, 0.3 * sc)
		if bp.distance_to(spawn_pos) > cs * 0.1 and _free_poly(foot, placed):
			benches.append(foot)
			_place("gen://bench", bp, atan2(look.x, look.y) + PI * 0.5, sc, [], 0.3 * sc)
	var off := (kept - p) if kept.is_finite() else Vector2.ZERO
	placed.append(_circle(p + off, cs * 0.14))
	for b in benches:
		placed.append(Transform2D(0.0, off) * b)
	_solid.append(_circle(p, cs * 0.12))
	_solid.append(_circle(spawn_pos, cs * 0.06))
	_solid.append_array(benches)


## A building type's size from its style (1 without one).
static func _style_scale(id: String) -> float:
	var st: Resource = BuildingGen.style(id)
	return float(st.scale) if st else 1.0


static func _turned(q: Vector2, yaw: float) -> Vector2:
	return Vector2(q.x * cos(yaw) + q.y * sin(yaw), -q.x * sin(yaw) + q.y * cos(yaw))


## No water under a footprint (its corners, edge middles and center).
func _dry(poly: PackedVector2Array) -> bool:
	var mid := Vector2.ZERO
	for q in poly:
		mid += q
	mid /= maxf(poly.size(), 1)
	if _wet(mid):
		return false
	for i in poly.size():
		if _wet(poly[i].lerp(mid, 0.15)) or _wet((poly[i] + poly[(i + 1) % poly.size()]) * 0.5):
			return false
	return true


## Footprint outline of a building placed at p: its rotated rectangle, or the
## mesh's own outline (meta "footprint_poly", e.g. the clan hall's L), grown
## by `margin`.
func _shape(path: String, p: Vector2, sc: float, yaw: float, margin: float) -> PackedVector2Array:
	var mesh := Vegetation.model_mesh(path)
	var outline: PackedVector2Array = mesh.get_meta("footprint_poly", PackedVector2Array()) if mesh else PackedVector2Array()
	if outline.is_empty():
		return _rect(p, _footprint(path) * sc, yaw, margin)
	var out := PackedVector2Array()
	for q in outline:
		out.append(p + _turned(q, yaw) * sc)
	if margin > 0.0:
		var grown := Geometry2D.offset_polygon(out, margin)
		if not grown.is_empty():
			return grown[0]
	return out


static func _inside(area: PackedVector2Array, poly: PackedVector2Array) -> bool:
	for q in poly:
		if not Geometry2D.is_point_in_polygon(q, area):
			return false
	return true


## Buildings that are a real hole in the ground.
const PITS := ["digpit", "quarry"]
## The terrain shader's array of holes (terrain.gdshader, outline_occluder).
const MAX_HOLES := 24


## A pit (`id`, PITS) is a real hole: its walls follow the ground around the rim, and
## the terrain is cut away above it (`holes`, passed to the terrain shader).
func _fit_pit(node: MeshInstance3D, id: String) -> void:
	node.mesh = BuildingGen.pit_mesh(pit_rim(node, id), id)
	open_pit(node, id, true)


## The ground round pit `id` at `node` (BuildingGen.pit_mesh).
func pit_rim(node: MeshInstance3D, id: String) -> PackedFloat32Array:
	var t := node.transform
	var sc := t.basis.get_scale().x
	var st: Resource = BuildingGen.style(id)
	var n: int = st.sides
	var r: float = st.radius
	var rim := PackedFloat32Array()
	# (The quarry's: no two alike.)
	var phase := _pit_phase(id, t.origin)
	var outline := PackedFloat32Array()
	for i in n:
		var a := TAU * i / n
		var w := t * (Vector3(cos(a), 0, sin(a)) * r)
		var f := 1.0
		if phase > 0.0:
			f = BuildingGen.pit_uneven(atan2(w.z - t.origin.z, w.x - t.origin.x), phase)
			outline.append(f)
			w = t * (Vector3(cos(a), 0, sin(a)) * r * f)
		rim.append((gen.surface_at(Vector2(w.x, w.z)) - t.origin.y) / sc)
	rim.append_array(outline)
	return rim


static func _pit_phase(id: String, at: Vector3) -> float:
	return 0.0 if id == "digpit" else 0.1 + fposmod(at.x * 1.7 + at.z * 2.9, 6.0)


## The ground over pit `id` at `node` cut away, or (not `open`) closed again.
## `site`: that of an unfinished one, `wide` of its width open yet (QuarryDig).
func open_pit(node: Node3D, id: String, open: bool, site: PlacedBuilding = null, wide := 1.0) -> void:
	var at := node.position
	for i in range(holes.size() - 1, -1, -1):
		if Vector2(holes[i].x, holes[i].y).distance_to(Vector2(at.x, at.z)) < 0.05:
			holes.remove_at(i)
	if open:
		var st: Resource = BuildingGen.style(id)
		# (Inside the walls all the way between their corners.)
		holes.append(Vector4(at.x, at.z, float(st.radius) * wide * node.transform.basis.get_scale().x * cos(PI / int(st.sides))
			- (0.02 if id == "digpit" else 0.09), _pit_phase(id, at)))
	holes_changed.emit(site, open)


## Holes for the terrain shader's fixed array (unused ones zero).
func terrain_holes() -> PackedVector4Array:
	var out := holes.duplicate()
	out.resize(MAX_HOLES)
	return out


## The parts fixed to a building (BuildingGen.attached: awnings, pools,
## winches ...) as their own node with it, not part of the building itself
## (no selection outline). `afloat`: it stands out on the lake (Aremol's
## huts) - its parts stay on its floor instead of following the lake bed.
func _add_attached(path: String, node: MeshInstance3D, afloat := false) -> void:
	if not path.begins_with("gen://"):
		return
	if path == "gen://quarry":
		QuarryCrane.raise(node, gen)
		QuarryDig.raise(node, self)
	var am: ArrayMesh = node.mesh.get_meta("parts", null) if node.mesh.has_meta("parts") else BuildingGen.attached(path.trim_prefix("gen://"))
	if am == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = String(node.name) + "_attached"
	mi.mesh = _drape(am, node.transform, afloat)
	mi.transform = node.transform
	add_child(mi)
	node.set_meta("attached_part", mi) # outlined with the building (Main)


## Free-standing deco from a building's pool (its style's deco entries: item
## and chance), in order, around it wherever the cell still has room: inside
## the cell, on dry ground, clear of everything placed and of the way to its
## door. Mostly in front and to the sides, where the camera sees it.
func _place_pool(area: PackedVector2Array, id: String, path: String, node: MeshInstance3D,
		rng: RandomNumberGenerator, placed: Array) -> void:
	var sc := node.basis.get_scale().x
	var yaw := node.rotation.y
	var at := Vector2(node.position.x, node.position.z)
	var fp := _footprint(path)
	var reach := fp.length() * 0.5
	var st: Resource = BuildingGen.style(id)
	if st == null:
		return
	for entry: Resource in st.deco:
		if entry == null or rng.randf() > float(entry.chance):
			continue
		var key: String = entry.item
		var mesh := BuildingGen.item(key)
		var size: Vector2 = mesh.get_meta("footprint", Vector2(0.3, 0.3))
		for attempt in 64:
			# Close by first, then further out.
			var phi := rng.randf_range(-2.0, 2.0) if attempt % 4 != 3 else rng.randf_range(-PI, PI)
			var spread := 1.1 + 0.6 * float(attempt) / 64.0
			var local := Vector2(sin(phi), cos(phi)) * (reach * rng.randf_range(0.55, spread) + size.length() * 0.5 + 0.08)
			if absf(local.x) < 0.35 + size.x * 0.5 and local.y > 0.0 and local.y < fp.y * 0.5 + 1.0:
				continue # the way to the door
			var p := at + _turned(local, yaw) * sc
			var iyaw := yaw + rng.randf_range(-0.6, 0.6)
			var rect := _rect(p, size * sc, iyaw, 0.0)
			if not (_inside(area, rect) and _dry(rect) and _free_poly(_rect(p, size * sc, iyaw, 0.08), _solid)):
				continue
			_place_item(key, mesh, p, iyaw, sc)
			get_child(get_child_count() - 1).set_meta("deco_rect", rect) # (swap_model clears it)
			placed.append(rect)
			_solid.append(rect)
			deco_footprints.append(rect)
			var own: Array = node.get_meta("deco", []) # (goes with the building: remove_building)
			own.append([get_child(get_child_count() - 1), rect])
			node.set_meta("deco", own)
			break


## The work place `key` (BuildingGen.item "yard_...") by building `b`: near
## `by` on dry, even ground clear of everything placed, with room to stand
## round it (`ok`: map point -> bool). It goes with the building. Null: no
## room there.
func lay_yard(b: PlacedBuilding, key: String, by: Vector2, ok: Callable, loose := false) -> MeshInstance3D:
	var node := b.node as MeshInstance3D
	var mesh := BuildingGen.item(key)
	var size: Vector2 = mesh.get_meta("footprint")
	var sc := gen.settings.cell_size / 6.0 * SCALE
	# (First where no building stands before it as the camera looks now; off
	# the door itself, where loads are set down.)
	var cam := get_viewport().get_camera_3d()
	var front := Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized() if cam else Vector2.ZERO
	for n in 320 if loose else 128:
		var k := n % 16
		var ring: float = [2.1, 1.5, 2.8, 3.6, 4.6][(n >> 4) % 5] if loose else [2.1, 1.5, 2.8, 3.6][(n >> 4) % 4]
		var yaw := node.rotation.y + (PI * 0.5 if loose and n >= 160 else 0.0)
		var p := by + Vector2.from_angle(node.rotation.y + PI * 0.5 + (ceilf(k * 0.5) * (1.0 if k % 2 == 0 else -1.0)) * TAU / 16.0) * ring
		var rect := _rect(p, size * sc, yaw, 0.0)
		if Geometry2D.is_point_in_polygon(by, _rect(p, size * sc, yaw, 0.7)) \
				or not _dry(rect) or not _free_poly(_rect(p, size * sc, yaw, 0.15), _solid):
			continue
		if not loose and n < 64 and buildings.any(func(o: PlacedBuilding) -> bool:
				return o.footprint.size() > 2 and (Geometry2D.is_point_in_polygon(p + front * 1.0, o.footprint) \
					or Geometry2D.is_point_in_polygon(p + front * 2.2, o.footprint))):
			continue
		var h := gen.walk_at(p)
		var even := true
		for q in _rect(p, size * sc, yaw, 0.15 if loose else 0.5):
			even = even and absf(gen.walk_at(q) - h) < (0.45 if loose else 0.3) and ok.call(q)
		if not even or not ok.call(p):
			continue
		var mi := _put_by(node, key, p, yaw, rect)
		mi.mesh.set_meta("yard", mesh.get_meta("yard"))
		return mi
	return null


## Item `key` set down at `p` taking up `rect`, `node`'s building's: it goes with it.
func _put_by(node: Node3D, key: String, p: Vector2, yaw: float, rect: PackedVector2Array) -> MeshInstance3D:
	_place_item(key, BuildingGen.item(key), p, yaw, gen.settings.cell_size / 6.0 * SCALE)
	var mi := get_child(get_child_count() - 1) as MeshInstance3D
	mi.set_meta("deco_rect", rect)
	_solid.append(rect)
	deco_footprints.append(rect)
	var own: Array = node.get_meta("deco", [])
	own.append([mi, rect])
	node.set_meta("deco", own)
	return mi


const SAW := preload("res://scripts/core/village/woodcamp_gen.gd")
## How high the ground may differ under a saw place, and how far from the
## camp's middle it may lie (m).
const SAW_EVEN: Array[float] = [0.35, 0.35, 0.6, 0.9]
const SAW_FAR: Array[float] = [3.4, 4.0, 4.8, 5.8]


## The saw's place of woodcamp `b` (WoodcampGen): beside it or before it, in
## sight, or else behind it. `trees` stand near: clear of them, and of any
## before it as the camera looks, if it can be; else they make way - what it
## returns is the ground to clear. So do the odds and ends lying round the
## camp. There is always a place: in the end the nearest one.
func lay_saw(b: PlacedBuilding, trees: Array, ok: Callable) -> PackedVector2Array:
	var node := b.node as MeshInstance3D
	var sc := gen.settings.cell_size / 6.0 * SCALE
	var yaw := node.rotation.y
	var c := Vector2(node.position.x, node.position.z)
	var cam := get_viewport().get_camera_3d()
	var front := Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized() if cam else Vector2.from_angle(PI * 0.5 - yaw)
	var shape := func(p: Vector2, r: Rect2, grow: float) -> PackedVector2Array:
		return _rect(p + (r.get_center() * sc).rotated(-yaw), r.size * sc, yaw, grow)
	var own: Array = node.get_meta("deco", [])
	var odds := own.filter(func(it: Array) -> bool:
		return is_instance_valid(it[0]) and not String((it[0] as Node).get_meta("item", "yard_")).begins_with("yard_"))
	var solid: Array[PackedVector2Array] = _solid.duplicate()
	for it: Array in odds:
		solid.erase(it[1])
	# (Its roof hides what is behind it.)
	var hidden := b.footprint.duplicate()
	for q in b.footprint:
		hidden.append(q - front * 2.0)
	hidden = Geometry2D.convex_hull(hidden)
	var best := c + Vector2(-SAW_FAR[0], 0.0).rotated(-yaw)
	var found := false
	for strict in 4: # (0: nothing before it, 1: clear of trees, 2: whatever grows there, 3: out of sight too)
		for n in 64:
			# (From the left and the right side on round to the front, last behind.)
			var k := (n % 16) >> 1
			var turn := (k if k <= 4 else 4 - k) * TAU / 16.0
			var a := PI - turn if n % 2 == 0 else turn
			var p := c + (Vector2(cos(a), sin(a)) * SAW_FAR[n >> 4]).rotated(-yaw)
			var room: PackedVector2Array = shape.call(p, SAW.ROOM, 0.0)
			if not _dry(room) or not _free_poly(room, solid):
				continue
			if strict < 3 and not Geometry2D.intersect_polygons(shape.call(p, SAW.TRESTLE_GROUND, 0.0), hidden).is_empty():
				continue
			var h := gen.walk_at(p)
			if not Array(room).all(func(q: Vector2) -> bool: return absf(gen.walk_at(q) - h) < SAW_EVEN[strict] and ok.call(q)):
				continue
			if strict < 2:
				var wide: PackedVector2Array = shape.call(p, SAW.ROOM, 1.5 if strict == 0 else 0.35) # (1.5: out of their branches)
				if strict == 0: # (and a strip before it)
					var all := wide.duplicate()
					for q in wide:
						all.append(q + front * 3.5)
					wide = Geometry2D.convex_hull(all)
				if trees.any(func(t: Vector2) -> bool: return Geometry2D.is_point_in_polygon(t, wide)):
					continue
			best = p
			found = true
			break
		if found:
			break
	var taken: PackedVector2Array = shape.call(best, SAW.ROOM, 0.0)
	for it: Array in odds:
		if Geometry2D.intersect_polygons(taken, it[1]).is_empty():
			continue
		(it[0] as Node).queue_free()
		_solid.erase(it[1])
		deco_footprints.erase(it[1])
		own.erase(it)
	node.set_meta("deco", own)
	_put_by(node, "saw_trestle", best, yaw, shape.call(best, SAW.TRESTLE_GROUND, 0.0))
	_put_by(node, "saw_rack", best, yaw, shape.call(best, SAW.RACK_GROUND, 0.0))
	return shape.call(best, SAW.ROOM, 0.35)


## A deco item (BuildingGen.item `key`) set down by a story at `p`, turned
## `yaw`, at the settlement's scale (e.g. Chapter I's spike); its node.
func place_item(key: String, p: Vector2, yaw := 0.0) -> MeshInstance3D:
	_place_item(key, BuildingGen.item(key), p, yaw, gen.settings.cell_size / 6.0 * SCALE)
	return get_child(get_child_count() - 1) as MeshInstance3D


func _place_item(key: String, mesh: ArrayMesh, p: Vector2, yaw: float, sc: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(p.x, gen.surface_at(p) - 0.03, p.y))
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = _drape(mesh, xf)
	mi.transform = xf
	mi.set_meta("item", key) # (a saved game puts it down again)
	add_child(mi)


## A copy of a deco mesh laid onto the ground: every vertex lifted by the
## terrain height under it (above the building's base), so gardens, pools
## and piles follow slopes instead of sinking in; poles stay upright.
## `afloat`: left as it is, only its painted water sunk out of sight (the
## lake is there).
func _drape(mesh: ArrayMesh, xf: Transform3D, afloat := false) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var sc := xf.basis.get_scale().x
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if afloat else PackedColorArray()
	for i in verts.size():
		if afloat:
			if int(cols[i].a * BuildingGen.MAT_SLOTS) == BuildingGen.Mat.WATER:
				verts[i].y -= 3.0
			continue
		var w := xf * verts[i]
		verts[i].y += (gen.surface_at(Vector2(w.x, w.z)) - xf.origin.y - 0.02) / sc
	arr[Mesh.ARRAY_VERTEX] = verts
	var out := ArrayMesh.new()
	# Keep the source's custom formats (CUSTOM0/1: BuildingGen build timeline).
	var fmt: int = mesh.surface_get_format(0) & ((Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


func _near(p: Vector2, area: PackedVector2Array, r: float, rng: RandomNumberGenerator) -> Variant:
	for _t in 10:
		var q := p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * r
		if Geometry2D.is_point_in_polygon(q, area):
			return q
	return null


## Soft dark patch on the ground under a building (ambient occlusion where it
## meets the terrain), so it sits in the world instead of floating on it.
func _contact_shadow(node: MeshInstance3D) -> void:
	var f: Vector2 = node.mesh.get_meta("footprint", Vector2(node.mesh.get_aabb().size.x, node.mesh.get_aabb().size.z))
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.set_meta("no_outline", true) # the hover outline traces the building, not this
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	q.size = f * 1.45
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.06, 0.04, 0.42)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_SQUARE
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	m.albedo_texture = tex
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	mi.position = Vector3(0, 0.12 / maxf(node.basis.get_scale().x, 0.01), 0)


## Model footprint (x, z) at scale 1.
static func _footprint(path: String) -> Vector2:
	var bb := Vegetation.model_mesh(path).get_aabb()
	var m := Vegetation.model_mesh(path)
	# Procedural buildings know their core (walls without roof overhang and
	# clutter): neighbors' eaves and woodpiles may reach over each other.
	if m.has_meta("footprint"):
		return m.get_meta("footprint")
	return Vector2(bb.size.x, bb.size.z)


## Occupied footprints are polygons (rotated rectangles for buildings,
## octagons for round things). `placed` holds them.
static func _free(p: Vector2, radius: float, placed: Array) -> bool:
	return _free_poly(_circle(p, radius), placed)


static func _free_poly(poly: PackedVector2Array, placed: Array) -> bool:
	for q: PackedVector2Array in placed:
		if not Geometry2D.intersect_polygons(poly, q).is_empty():
			return false
	return true


static func _circle(p: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 8:
		out.append(p + Vector2(cos(TAU * k / 8.0), sin(TAU * k / 8.0)) * r)
	return out


## Rotated footprint rectangle (+ margin) of a model placed at p.
static func _rect(p: Vector2, size: Vector2, yaw: float, margin: float) -> PackedVector2Array:
	var ax := Vector2(cos(yaw), -sin(yaw)) * (size.x * 0.5 + margin)
	var az := Vector2(sin(yaw), cos(yaw)) * (size.y * 0.5 + margin)
	return PackedVector2Array([p + ax + az, p + ax - az, p - ax - az, p - ax + az])


static func _random_point(poly: PackedVector2Array, rng: RandomNumberGenerator) -> Variant:
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	for _try in 30:
		var p := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		if Geometry2D.is_point_in_polygon(p, poly):
			return p
	return null


func _place(path: String, p: Vector2, yaw: float, sc: float, placed: Array, radius := -1.0,
		footprint := PackedVector2Array()) -> void:
	if path == SAWMILL and _runs_left(p, yaw):
		path += "/1"
	_last_path = path
	var mesh := Vegetation.model_mesh(path)
	var bb := mesh.get_aabb()
	# Sit on the lowest ground under the footprint so nothing floats.
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc))
	var y := INF
	for cx in [-0.5, 0.5]:
		for cz in [-0.5, 0.5]:
			var off := basis * Vector3(bb.position.x + bb.size.x * (cx + 0.5), 0, bb.position.z + bb.size.z * (cz + 0.5))
			y = minf(y, gen.surface_at(p + Vector2(off.x, off.z)))
	y = minf(y, gen.surface_at(p))
	if path.begins_with(SHORE_HUT):
		y = _shore_height(p, yaw, sc)
	elif path == BOATYARD:
		y = _yard_height(p, yaw, sc)
	elif path.begins_with(SAWMILL):
		y = _mill_height(p, yaw, sc)
	elif path.begins_with("gen://storage") or path.begins_with("gen://food_storage"):
		y = _deck_ground(p, yaw, _footprint(path) * sc)
	var mi := MeshInstance3D.new()
	mi.name = path.trim_prefix("gen://").replace("/", "_") if path.begins_with("gen://") else path.get_file().get_basename()
	mi.mesh = mesh
	mi.set_meta("placed_path", path) # (a saved game puts it up again)
	mi.transform = Transform3D(basis, Vector3(p.x, y - 0.05, p.y))
	add_child(mi)
	_last_node = mi
	if footprint.is_empty():
		footprint = _circle(p, radius) if radius > 0.0 else _rect(p, Vector2(bb.size.x, bb.size.z) * sc, yaw, 0.1)
	placed.append(footprint)


## Whether the river by a sawmill at `p` runs toward its left (local -x): then it
## stands the other way round, its log end up the river.
func _runs_left(p: Vector2, yaw: float) -> bool:
	var at: Array = LOG_DRIVE.nearest(gen, p)
	if int(at[0]) < 0:
		return false
	var path := gen.river_paths[at[0]]
	var k: int = at[1]
	return (path[mini(k + 3, path.size() - 1)] - path[maxi(k - 3, 0)]).dot(Vector2(cos(yaw), -sin(yaw))) < 0.0


## The highest ground under a raised deck `size` big: a storage or pantry on
## the lowest, like other buildings, sinks its low deck into any slope (the
## user, 2026-12-22: "storage is stuck in the ground. needs to be further
## up"). Its posts reach down to the low side (BuildingGen.DECK_LEGS).
func _deck_ground(p: Vector2, yaw: float, size: Vector2) -> float:
	var y := -INF
	for i in 7:
		for j in 7:
			y = maxf(y, gen.surface_at(p + _turned(Vector2(i / 6.0 - 0.5, j / 6.0 - 0.5) * size, yaw)))
	return y


# ---------------------------------------------------------------------------
# Construction (buildings the lord orders, see Construction)
# ---------------------------------------------------------------------------

## Footprints of buildings under construction (not in `buildings` yet).
var _site_shapes: Array[PackedVector2Array] = []


## A cell of other folk (the hamlet, a place not joined yet): nothing of the
## player's goes there.
func foreign(id: int) -> bool:
	return hamlet_ids.has(id) or closed_ids.has(id)


## The settlements' fire nearest to `p` (or a small fire burning in the
## wild, small_fires).
func fire_near(p: Vector2) -> Vector2:
	var best := fire_pos
	for f in fires + small_fires:
		if f.distance_squared_to(p) < best.distance_squared_to(p):
			best = f
	return best


## Footprints of the unfinished sites (they block paths like buildings).
func site_shapes() -> Array[PackedVector2Array]:
	return _site_shapes


## Footprints of everything standing or planned (what a new site must keep
## clear of).
func _placed_shapes() -> Array:
	var placed: Array = []
	for o in buildings:
		placed.append(o.footprint)
	placed.append_array(_site_shapes)
	placed.append_array(gen.field_parts.values()) # (fields on some of a cell's slots: raise_field)
	return placed


## Where add_site would put b in the cell: [type, model path, scale, spot
## ([position, yaw, footprint(, model path)]), placed shapes], or [] if it
## does not fit. `at` (Vector3(x, z, yaw)): exactly this spot or nowhere
## (the spot pegs, BuildSpots); unset: the cell's next free slot, searched
## on from there if it is blocked.
## `frame`: _site_frame's, if at hand.
func _site_spot(cell_id: int, b: String, at := Vector3.INF, frame := []) -> Array:
	if frame.is_empty():
		frame = _site_frame(cell_id, b)
	if frame.is_empty():
		return []
	var c := gen.cells[cell_id]
	var storage := Buildings.is_storage(b)
	var type: int = frame[0]
	var path: String = frame[1]
	var bsc: float = frame[2]
	var placed: Array = frame[3]
	var area: PackedVector2Array = frame[4]
	var slots := _slots(c, type)
	var i := Buildings.storage_count(c.buildings) if storage else slots_used(c)
	var exact := at != Vector3.INF
	if not storage and not exact and i >= slots.size():
		return [] # every slot is taken
	var n := maxi(slots.size(), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(gen.settings.world_seed, cell_id, i))
	var shore := not storage and type == Buildings.CellType.SHORE
	var st: Resource = BuildingGen.style(b)
	var turn: float = (st.yaw if st else 0.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	if not exact:
		at = slots[i] if not storage and i < slots.size() else Vector3.INF
	var spot := _find_spot(c, area, path, bsc, _slot_base(c, shore) + TAU * i / n,
		n == 1, rng, placed, true, turn, shore, at, not exact)
	if spot.is_empty():
		return []
	return [type, path, bsc, spot, placed]


## What _site_spot goes by wherever in the cell b is tried: [type, model
## path, scale, placed shapes, build area], [] if b can't go there at all.
func _site_frame(cell_id: int, b: String) -> Array:
	var c := gen.cells[cell_id]
	var storage := Buildings.is_storage(b)
	if storage and (c.has_river or Buildings.storage_count(c.buildings) >= Buildings.slots(Buildings.CellType.SETTLEMENT)):
		return []
	var area := build_area(c)
	if area.size() < 3:
		return []
	var type: int = c.cell_type if storage and c.cell_type != Buildings.CellType.NONE else Buildings.PLACEABLE[b].type
	var path: String = _variants_by_size(b, _platform_hut(c, b))[0]
	var bsc := gen.settings.cell_size / 6.0 * SCALE * _style_scale(b)
	var placed := _placed_shapes()
	for o in outposts: # (a neutral town's clamp stands outside its wall)
		for q: PlacedBuilding in o.buildings:
			placed.append(q.footprint)
	placed.append_array(gen.cliff_footprints.get(cell_id, []))
	placed.append_array(_way_feet(c))
	return [type, path, bsc, placed, area]


## Building b fits exactly on `at` (Vector3(x, z, yaw)) in the cell now.
func fits_at(cell_id: int, b: String, at: Vector3) -> bool:
	return not _site_spot(cell_id, b, at).is_empty()


## The ground (map space) building b would stand on, ordered exactly on
## `at` (Vector3(x, z, yaw)) - as add_site would place it; empty if it does
## not fit there.
func site_footprint(cell_id: int, b: String, at: Vector3) -> PackedVector2Array:
	var found := _site_spot(cell_id, b, at)
	if found.is_empty():
		return PackedVector2Array()
	var spot: Array = found[3]
	var path: String = spot[3] if spot.size() > 3 else found[1]
	return _shape(path, spot[0], found[2], spot[1], 0.0)


## Slots of `type` in cell c that are free right now: the building tested
## there still fits exactly, beside what stands and is planned. Each is
## where a building ordered on it will stand: Vector3(x, z, yaw).
func free_slots(c: Cell, type: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var slots := _slots(c, type)
	var tested: Array = _slot_builds.get(c.id * 16 + type, [])
	for i in slots.size():
		if i < tested.size() and fits_at(c.id, tested[i], slots[i]):
			out.append(slots[i])
	return out


## Places building b in the next free slot of cell `cell_id` (same slot search
## as the starting village) - or exactly on `at` (Vector3(x, z, yaw), a free
## spot from free_slots) - as a construction site: the model stands there
## but is not a building yet (not selectable, no crew, villagers walk through
## it) until finish_site(). The cell takes on b's type. Returns the site's
## PlacedBuilding, or null if it does not fit.
func add_site(cell_id: int, b: String, at := Vector3.INF) -> PlacedBuilding:
	var c := gen.cells[cell_id]
	var found := _site_spot(cell_id, b, at)
	if found.is_empty():
		return null
	var type: int = found[0]
	var path: String = found[1]
	var spot: Array = found[3]
	_place(spot[3] if spot.size() > 3 else path, spot[0], spot[1], found[2], found[4], -1.0, spot[2])
	var p: Vector2 = spot[0]
	var def: Dictionary = Buildings.DEFS[b]
	var node := _last_node
	path = _last_path # e.g. the fishers hut's mirror image
	if path == BOATYARD:
		var w := slip_water(p, node.rotation.y, node.basis.get_scale().x)
		if not is_nan(w):
			node.set_meta("slip_water", w) # (dug as it is built: YardSlip)
	var roof := Buildings.roof_material(b)
	if roof and Buildings.ROOF_SURFACE.has(def.mesh):
		node.set_surface_override_material(Buildings.ROOF_SURFACE[def.mesh], roof)
	var shape := _shape(path, p, node.basis.get_scale().x, node.rotation.y, 0.0)
	_site_shapes.append(shape)
	_clear_ruins(shape)
	c.buildings.append(b)
	if Buildings.is_wild(b):
		# A camp in the wild: the cell stays as it is, only its own ground
		# is cleared.
		clear_spots.append([p, WILD_CLEAR])
	else:
		c.cell_type = type
		if type == Buildings.CellType.WOODLAND:
			clear_spots.append([p, gen.settings.cell_size * 0.3])
		else:
			cells[cell_id] = true # no trees in the cell (like the starting village)
	var wb := PlacedBuilding.new(b, cell_id, node, node.mesh.get_aabb(), shape)
	wb.node.set_meta("site_path", path)
	if b == "quarry":
		QuarryDig.raise(node, self, wb)
	return wb


## What a building `b` put at `at` in the cell would clear of trees and
## plants (add_site): Callable(p) -> bool.
func site_clears(cell_id: int, b: String, at: Vector2) -> Callable:
	if (Buildings.PLACEABLE.get(b, {}) as Dictionary).get("type", -1) == Buildings.CellType.WOODLAND:
		return func(p: Vector2) -> bool: return p.distance_to(at) < gen.settings.cell_size * 0.3
	return func(p: Vector2) -> bool: return gen.cell_at(p) == cell_id


# ---------------------------------------------------------------------------
# Fields
# ---------------------------------------------------------------------------

## A farm's field changed - raised, or ploughed further: Land spreads its
## ground, the villagers learn where to work.
signal field_changed(id: int)
## Field `id` is open ground again, its farm gone.
signal field_ended(id: int)

## Fields a farm raises round it at most, and how far out (cell sizes from
## the farm) the farthest may lie.
const FIELDS_MAX := 3
const FIELD_REACH := 1.9
## A field takes the free building slots of a cell (the user, 2026-12-22:
## "fields can be built on 1 or two slots too but 3 slots are preferred"): a
## whole empty cell (FIELD_SLOTS) as before, else the part of a cell round 2
## or 1 of its free slots (field_parts) - beside the huts, the farm itself,
## off the ways up and the water; its slots are offered no more. A farm
## works up to FARM_SLOTS slots of fields (FIELDS_MAX whole ones); yield,
## ploughing and farmers follow the slots (Villagers).
const FIELD_SLOTS := 3
const FARM_SLOTS := FIELDS_MAX * FIELD_SLOTS
## A field's part keeps this far (m) off buildings and sites, and is no
## smaller than FIELD_PART_MIN (m²) once cut out.
const FIELD_KEEP := 1.5
## Small fields chain on from the farm's other fields (any next to the farm
## or one of its fields), up to this far (cells) from the barn: a few cells
## more than whole fields reach (FIELD_REACH), the walk still short.
const FIELD_PART_REACH := 2.6
const FIELD_PART_MIN := 9.0
## The slots each field covers (cell id -> 1..3; whole cells not listed: 3).
var field_slots: Dictionary = {}

## Each farm's fields (PlacedBuilding -> PackedInt32Array, in the order
## raised) and each field's farm (cell id -> PlacedBuilding).
var farm_fields: Dictionary = {}
var field_farm: Dictionary = {}
## Fields still being ploughed: cell id -> share of the work done (0..1).
var field_work: Dictionary = {}
## Fields drained out of the swamp (cell id -> true).
var field_drained: Dictionary = {}


## What the ground was before it became a field (cell id -> Cell.Terrain),
## and the fields of a farm that is gone, their crop going back (cell id ->
## true): open ground again once it is (end_fallow, by Land).
var field_was: Dictionary = {}
var fallow: Dictionary = {}


## Farm `farm` is gone: its fence comes down and its fields are nobody's;
## their crop goes back until only open ground is left - but a wild golden
## field, which stays as it was found.
func _drop_fields(farm: PlacedBuilding) -> void:
	var fence := fence_of(farm)
	for p in fence:
		p.gone = true
	fences.erase(farm)
	var at := Vector2(farm.node.position.x, farm.node.position.z)
	for i in range(gen.trodden.size() - 2, -1, -2): # (the footpaths into them)
		if gen.trodden[i].is_equal_approx(at):
			gen.trodden.remove_at(i + 1)
			gen.trodden.remove_at(i)
	var own := fields_of(farm)
	farm_fields.erase(farm)
	for id in own:
		field_farm.erase(id)
		field_work.erase(id)
		var k := field_ids.find(id)
		if k >= 0:
			field_ids.remove_at(k)
		if not gen.field_parts.has(id) and field_was.get(id, Cell.Terrain.MEADOW) == Cell.Terrain.FIELD:
			gen.cells[id].cell_type = Buildings.CellType.NONE
			cells.erase(id)
			field_was.erase(id)
			field_ended.emit(id)
		else:
			fallow[id] = true
			field_changed.emit(id)
	fence_laid.emit(farm)
	if not fence.is_empty():
		fence_moved.emit(_fence_rect(fence))


## The last of field `id`'s crop is gone (Land): open ground, free for
## anything. (Drained swamp stays dry: meadow.)
func end_fallow(id: int) -> void:
	if not fallow.erase(id):
		return
	var c := gen.cells[id]
	c.field_grow = 1.0
	if gen.field_parts.has(id):
		gen.field_parts.erase(id)
		field_slots.erase(id)
	else:
		var was: int = field_was.get(id, Cell.Terrain.MEADOW)
		c.terrain = Cell.Terrain.MEADOW if was == Cell.Terrain.SWAMP else was
		c.cell_type = Buildings.CellType.NONE
		cells.erase(id)
		gen.update_type_borders(id)
	field_was.erase(id)
	field_ended.emit(id)


## The farm's fields, ploughed or not.
func fields_of(farm: PlacedBuilding) -> PackedInt32Array:
	return farm_fields.get(farm, PackedInt32Array())


## How many building slots field `id` covers (1..FIELD_SLOTS).
func field_size(id: int) -> int:
	return int(field_slots.get(id, FIELD_SLOTS))


## The slots the farm's fields cover in all.
func farm_slots(farm: PlacedBuilding) -> int:
	var n := 0
	for id in fields_of(farm):
		n += field_size(id)
	return n


## The ground of field `id`: its part of the cell (field_parts), else the
## whole cell.
func field_area(id: int) -> PackedVector2Array:
	return gen.field_parts.get(id, gen.cells[id].outline)


## The middle of field `id`'s ground.
func field_mid(id: int) -> Vector2:
	if not gen.field_parts.has(id):
		return gen.cells[id].centroid
	var sum := Vector2.ZERO
	var part: PackedVector2Array = gen.field_parts[id]
	for q in part:
		sum += q
	return sum / maxf(part.size(), 1.0)


## The farm's field being ploughed (-1: none).
func rising_field(farm: PlacedBuilding) -> int:
	for id in fields_of(farm):
		if field_work.has(id):
			return id
	return -1


## The farm's fields ready to harvest.
func ripe_fields(farm: PlacedBuilding) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in fields_of(farm):
		if not field_work.has(id):
			out.append(id)
	return out


## A new field for `farm` on the best open cell next to it (the nearest,
## joining its other fields): the cell becomes field ground and the farmers
## plough it (plough). A wild golden field taken in is ripe at once. Returns
## the cell, or -1 (the farm has all its fields, one is being ploughed, or
## there is no room).
func raise_field(farm: PlacedBuilding) -> int:
	var own := fields_of(farm)
	if farm_slots(farm) >= FARM_SLOTS or rising_field(farm) >= 0:
		return -1
	var id := _field_cell(farm) if FARM_SLOTS - farm_slots(farm) >= FIELD_SLOTS else -1
	if id < 0:
		return _raise_part(farm)
	var c := gen.cells[id]
	var wild := c.terrain == Cell.Terrain.FIELD
	field_was[id] = c.terrain
	if c.terrain == Cell.Terrain.SWAMP:
		field_drained[id] = true
	c.cell_type = Buildings.CellType.FIELDS
	c.terrain = Cell.Terrain.FIELD
	cells[id] = true
	field_ids.append(id)
	own.append(id)
	farm_fields[farm] = own
	field_farm[id] = farm
	if not wild:
		c.field_grow = 0.0
		field_work[id] = 0.0
	# A footpath from the barn out into the field.
	var fp := Vector2(farm.node.position.x, farm.node.position.z)
	gen.trodden.append(fp)
	gen.trodden.append(c.centroid.lerp(fp, 0.35))
	gen.update_type_borders(id)
	field_changed.emit(id)
	if wild:
		_lay_fence(farm)
	return id


## Ploughing on field `id`: `amount` more of its work done. True once it is
## ripe.
func plough(id: int, amount: float) -> bool:
	if not field_work.has(id):
		return true
	var done: float = float(field_work[id]) + amount
	if done >= 0.999:
		field_work.erase(id)
	else:
		field_work[id] = done
	field_changed.emit(id)
	if done >= 0.999 and field_farm.has(id):
		_lay_fence(field_farm[id]) # (round it too now)
	return done >= 0.999


## How far a field's crop should show (0..1, Cell.field_grow): a fresh
## field a ploughed patch, spreading with the work.
func field_shown(id: int) -> float:
	return 0.25 + 0.75 * float(field_work[id]) if field_work.has(id) else 1.0


## Whether `farm` could raise another field now (room next to it).
func field_room(farm: PlacedBuilding) -> bool:
	if farm_slots(farm) >= FARM_SLOTS:
		return false
	return (FARM_SLOTS - farm_slots(farm) >= FIELD_SLOTS and _field_cell(farm) >= 0) or not _part_pick(farm).is_empty()


## A field on part of a cell: where most free slots are (2 before 1), the
## nearest of those; its ground the part of the cell round them (_part_shape).
## Returns the cell, or -1.
func _raise_part(farm: PlacedBuilding) -> int:
	var pick := _part_pick(farm)
	if pick.is_empty():
		return -1
	var id: int = pick[0]
	var c := gen.cells[id]
	gen.field_parts[id] = pick[1]
	field_slots[id] = int(pick[2])
	field_ids.append(id)
	var own := fields_of(farm)
	own.append(id)
	farm_fields[farm] = own
	field_farm[id] = farm
	c.field_grow = 0.0
	field_work[id] = 0.0
	var fp := Vector2(farm.node.position.x, farm.node.position.z)
	gen.trodden.append(fp)
	gen.trodden.append(field_mid(id).lerp(fp, 0.35))
	field_changed.emit(id)
	return id


## The best part of a cell for the farm's next field: [cell, ground, slots]
## (empty: none) - in the farm's cell or one next to it or its fields, the
## most free slots first (up to what the farm still works), then nearest.
func _part_pick(farm: PlacedBuilding) -> Array:
	var left := FARM_SLOTS - farm_slots(farm)
	var fp := Vector2(farm.node.position.x, farm.node.position.z)
	var cs := gen.settings.cell_size
	var look: Array[int] = [farm.cell_id]
	for f in [farm.cell_id] + Array(fields_of(farm)):
		for nb in gen.cells[f].neighbors:
			if not look.has(nb):
				look.append(nb)
	var best: Array = []
	var best_score := INF
	for id in look:
		var c := gen.cells[id]
		if c.centroid.distance_to(fp) > cs * FIELD_PART_REACH or not _part_ok(c, farm):
			continue
		var free := free_slots(c, Buildings.CellType.SETTLEMENT)
		var k := mini(mini(free.size(), left), FIELD_SLOTS)
		if k <= 0:
			continue
		# (The free slots nearest the farm.)
		var chosen := Array(free)
		chosen.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return Vector2(a.x, a.y).distance_to(fp) < Vector2(b.x, b.y).distance_to(fp))
		chosen = chosen.slice(0, k)
		if -k * cs * 10.0 + c.centroid.distance_to(fp) >= best_score:
			continue
		var shape := _part_shape(c, chosen)
		if shape.is_empty():
			continue
		# Counted by the slots it really takes (its ground cut round what
		# stands can leave one of them free still).
		var size := clampi(free.size() - _free_beside(c, shape), 1, k)
		var score := -size * cs * 10.0 + c.centroid.distance_to(fp)
		if score >= best_score:
			continue
		best_score = score
		best = [id, shape, size]
	return best


## How many of cell c's slots would stay free beside a field on `shape`.
func _free_beside(c: Cell, shape: PackedVector2Array) -> int:
	var had: Variant = gen.field_parts.get(c.id)
	gen.field_parts[c.id] = shape
	var n := free_slots(c, Buildings.CellType.SETTLEMENT).size()
	if had == null:
		gen.field_parts.erase(c.id)
	else:
		gen.field_parts[c.id] = had
	return n


## A cell a field may take part of: open dry meadow (no swamp: drained only
## whole), no field yet, the farm's own folk's or nobody's.
func _part_ok(c: Cell, farm: PlacedBuilding) -> bool:
	if not c.playable or c.rim or c.has_river or c.rock or c.land_share < 0.95 or field_farm.has(c.id):
		return false
	if not c.cell_type in [Buildings.CellType.NONE, Buildings.CellType.SETTLEMENT] or foreign(c.id) or ruin_ids.has(c.id):
		return false
	if not c.terrain in [Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS, Cell.Terrain.FIELD]:
		return false
	for b in buildings:
		if b.cell_id == c.id and b.town != farm.town:
			return false
	return wet_share(c) < 0.03


## The ground round slots `chosen` (Vector3(x, z, yaw)) in cell c: the share
## of the cell nearer them than any other slot or building of it, clear of
## buildings, sites (FIELD_KEEP), the ways up, rocks and holes, its corners
## rounded. Empty if too little is left or something would lie inside it.
func _part_shape(c: Cell, chosen: Array) -> PackedVector2Array:
	var base := build_area(c)
	if base.size() < 3:
		return PackedVector2Array()
	var others: Array[Vector2] = []
	for q in _slots(c, Buildings.CellType.SETTLEMENT):
		others.append(Vector2(q.x, q.y))
	for b in buildings:
		if b.cell_id == c.id:
			others.append(Vector2(b.node.position.x, b.node.position.z))
	var mine: Array[Vector2] = []
	for q: Vector3 in chosen:
		mine.append(Vector2(q.x, q.y))
	var parts: Array[PackedVector2Array] = []
	for m in mine:
		var region := base
		for o in others:
			if mine.any(func(x: Vector2) -> bool: return x.distance_to(o) < 0.3):
				continue
			region = _half(region, m, o)
			if region.is_empty():
				break
		if not region.is_empty():
			parts.append(region)
	if parts.is_empty():
		return PackedVector2Array()
	var shape := parts[0]
	for i in range(1, parts.size()):
		var u := Geometry2D.merge_polygons(shape, parts[i])
		shape = _largest(u)
	var keep: Array = []
	for b in buildings:
		if b.footprint.size() >= 3 and b.footprint[0].distance_to(c.centroid) < gen.settings.cell_size * 2.0:
			keep.append_array(Geometry2D.offset_polygon(b.footprint, FIELD_KEEP, Geometry2D.JOIN_ROUND))
	for f in _site_shapes:
		if f.size() >= 3 and f[0].distance_to(c.centroid) < gen.settings.cell_size * 2.0:
			keep.append_array(Geometry2D.offset_polygon(f, FIELD_KEEP, Geometry2D.JOIN_ROUND))
	for w in _way_feet(c):
		keep.append_array(Geometry2D.offset_polygon(w, 0.6, Geometry2D.JOIN_ROUND))
	keep.append_array(gen.cliff_footprints.get(c.id, []))
	keep.append_array(c.land_holes)
	for d in deco_footprints:
		if d.size() >= 3 and d[0].distance_to(c.centroid) < gen.settings.cell_size * 2.0:
			keep.append(d)
	for k: PackedVector2Array in keep:
		if Geometry2D.intersect_polygons(shape, k).is_empty():
			continue
		var cut := Geometry2D.clip_polygons(shape, k)
		if cut.any(func(r: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(r)):
			return PackedVector2Array() # (it would lie inside the field)
		shape = _largest(cut)
		if shape.is_empty():
			return shape
	# Rounded off: in, then out again.
	shape = _largest(Geometry2D.offset_polygon(shape, -0.9, Geometry2D.JOIN_ROUND))
	if shape.is_empty():
		return shape
	shape = _largest(Geometry2D.offset_polygon(shape, 0.5, Geometry2D.JOIN_ROUND))
	if shape.is_empty() or absf(LandGenerator.polygon_area(shape)) < FIELD_PART_MIN:
		return PackedVector2Array()
	for k: PackedVector2Array in keep:
		if not Geometry2D.intersect_polygons(shape, k).is_empty():
			return PackedVector2Array()
	return shape


## `poly` cut to the side of the line between m and o that m lies on.
static func _half(poly: PackedVector2Array, m: Vector2, o: Vector2) -> PackedVector2Array:
	var mid := (m + o) * 0.5
	var n := (m - o).normalized()
	var t := n.orthogonal() * 1000.0
	var plane := PackedVector2Array([mid + t, mid + t + n * 1000.0, mid - t + n * 1000.0, mid - t])
	return _largest(Geometry2D.intersect_polygons(poly, plane))


## The largest outer ring of `polys` (empty: none).
static func _largest(polys: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_a := 0.0
	for r: PackedVector2Array in polys:
		if r.size() < 3 or Geometry2D.is_polygon_clockwise(r):
			continue
		var a := absf(LandGenerator.polygon_area(r))
		if a > best_a:
			best_a = a
			best = r
	return best


## The open cell next to the farm or its fields that suits a field best:
## close to the barn, touching the farm's own ground, dry before boggy.
func _field_cell(farm: PlacedBuilding) -> int:
	var own := fields_of(farm)
	var fp := Vector2(farm.node.position.x, farm.node.position.z)
	var cs := gen.settings.cell_size
	var from: Array[int] = [farm.cell_id]
	for id in own:
		from.append(id)
	var seen := {}
	var best := -1
	var best_score := INF
	for f in from:
		for nb in gen.cells[f].neighbors:
			if seen.has(nb):
				continue
			seen[nb] = true
			var c := gen.cells[nb]
			var d := c.centroid.distance_to(fp)
			if d > cs * FIELD_REACH or not _field_ok(c):
				continue
			var touch := 0
			for n2 in c.neighbors:
				if n2 == farm.cell_id or own.has(n2):
					touch += 1
			var score := d - touch * cs * 0.3 + (cs * 0.3 if c.terrain == Cell.Terrain.SWAMP else 0.0)
			if score < best_score:
				best_score = score
				best = nb
	return best


## Open, unclaimed land: meadow, wildflowers, a wild golden field or swamp
## (drained for it) nobody builds on, with no nest or camp in it.
func _field_ok(c: Cell) -> bool:
	if not c.playable or c.rim or c.has_river or c.rock or c.land_share < 0.95:
		return false
	if c.cell_type != Buildings.CellType.NONE or not c.buildings.is_empty() or cells.has(c.id) or field_farm.has(c.id) or fallow.has(c.id):
		return false
	if not _way_feet(c).is_empty():
		return false # (a way up's trail: only fields on part of the cell, beside it)
	if foreign(c.id) or ruin_ids.has(c.id):
		return false
	if not c.terrain in [Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS, Cell.Terrain.FIELD, Cell.Terrain.SWAMP]:
		return false
	for cs: Array in clear_spots:
		if Geometry2D.is_point_in_polygon(cs[0], c.outline):
			return false
	if c.terrain == Cell.Terrain.SWAMP and gen.in_small_swamp(c.centroid / gen.settings.cell_size):
		return false # (laid there for its reed and mud: LandSettings.small_swamps)
	return wet_share(c) < 0.03


# ---------------------------------------------------------------------------
# Fences
# ---------------------------------------------------------------------------
# Round a farm's ripe fields its farmers put up a fence: a farmer walks the
# field's edge from a gate and it goes up beside them, stretch by stretch,
# as far as the next gate (Villagers) - a gate where each footpath from the
# barn goes in. When another field turns ripe the fence
# is laid anew round all of them: stretches still on the new line stay up,
# those left inside the fields come down (Land, FieldFences), new ones fill
# the gaps.

## A farm's fence was laid anew (FieldFences shows its stretches).
signal fence_laid(farm: PlacedBuilding)
## The fence changed here for walkers (a stretch up, or laid anew): the walk
## grids weigh it again.
signal fence_moved(area: Rect2)

## One stretch of fence: rails from post a to post b; `inside` points into
## the field (unit). `done`: how far it is up (0 nothing; the rails reach
## along it from its first post, its last goes in at the end; 1 standing).
## A gate is a gap left for a way in: its posts stand with the stretches
## beside it, taller, no rails. `open`: a gap where the fence was never put
## (the fence covers only FENCE_COVER of the edge). `from_b`: put up from
## b's side (its rails reach from b over to a). `gone`: dropped from the
## fence (laid anew without it).
class FencePiece:
	var a: Vector2
	var b: Vector2
	var inside: Vector2
	var done := 0.0
	var gate := false
	var open := false
	var from_b := false
	var gone := false

	func _init(p_a: Vector2, p_b: Vector2, p_inside: Vector2) -> void:
		a = p_a
		b = p_b
		inside = p_inside

	## Never put up: a gate or a gap.
	func left_out() -> bool:
		return gate or open

## How far in from the fields' edge the fence runs (cell_size / 6 units: the
## crop starts about 0.75 in), how long a stretch is about (m), and how near
## (m) a standing stretch must lie to a fence laid anew to stay up (more
## than its posts stray off the line). The posts are set by eye: each up to
## FENCE_UNEVEN (of a stretch) along the line from where an even spacing
## puts it; off the line the fence meanders slowly (up to FENCE_WANDER m,
## over a few stretches) and each post strays up to FENCE_ASIDE (m) more.
const FENCE_IN := 0.62
## (A field on part of a cell: its ground is cut out already, the crop
## starts nearer its edge - LandGenerator.FIELD_PART_CROP.)
const FENCE_PART_IN := 0.18
const FENCE_STRETCH := 1.6
const FENCE_KEEP := 0.8
const FENCE_UNEVEN := 0.28
## How much of the fields' edge the fence covers (of its length); the rest
## is left open in a few longer gaps (gates count), where FENCE_GAPS (noise
## over the land, about this many m from one gap to the next) is lowest.
const FENCE_COVER := 0.6
const FENCE_GAPS := 16.0
const FENCE_WANDER := 0.38
const FENCE_ASIDE := 0.17

## Each farm's fence: PlacedBuilding -> Array of loops (one round each group
## of its ripe fields that touch), each an Array of FencePiece in order round
## it.
var fences: Dictionary = {}
## The palisades round whole cells (set by Land): their standing stakes
## block walkers (WalkPaths); they tell walkers of changes by fence_moved.
var palisades: Palisades


## All the stretches of the farm's fence.
func fence_of(farm: PlacedBuilding) -> Array[FencePiece]:
	var out: Array[FencePiece] = []
	for loop: Array in fences.get(farm, []):
		for p: FencePiece in loop:
			out.append(p)
	return out


## The farm's fence: how many stretches stand (x) of how many (y); gates
## and gaps not counted.
func fence_count(farm: PlacedBuilding) -> Vector2i:
	var n := Vector2i.ZERO
	for p in fence_of(farm):
		if not p.left_out():
			n.y += 1
			if p.done >= 1.0:
				n.x += 1
	return n


## The next run of the farm's fence to put up: the stretches not up yet
## one after another along a loop, from a gate (or a standing stretch) to
## the next, each set to go up in that direction (from_b) - a farmer walks
## it in one go. A half-done stretch first (on the way it went). Empty: the
## fence is up.
func fence_run(farm: PlacedBuilding) -> Array[FencePiece]:
	var loops: Array = fences.get(farm, [])
	for loop: Array in loops:
		var n := loop.size()
		for i in n:
			var p: FencePiece = loop[i]
			if not p.left_out() and p.done > 0.0 and p.done < 1.0:
				var start := p.b if p.from_b else p.a
				return _fence_run_from(loop, i, 1 if _end_toward(loop[(i + n - 1) % n], start) else -1)
	for gates_first in [true, false]:
		for loop: Array in loops:
			var n := loop.size()
			for i in n:
				var back: FencePiece = loop[i]
				var from_here := back.left_out() if gates_first else (back.done >= 1.0 and not back.left_out())
				if not from_here:
					continue
				for dir: int in [1, -1]:
					var p: FencePiece = loop[(i + dir + n) % n]
					if not p.left_out() and p.done < 1.0:
						return _fence_run_from(loop, (i + dir + n) % n, dir)
	return []


## The stretches from loop[i] on in direction `dir` (1 or -1) up to the next
## standing one or gate, each set to go up from the end it shares with the
## one before.
static func _fence_run_from(loop: Array, i: int, dir: int) -> Array[FencePiece]:
	var run: Array[FencePiece] = []
	var n := loop.size()
	var prev: FencePiece = loop[(i - dir + n) % n]
	var k := i
	while run.size() < n:
		var p: FencePiece = loop[k]
		if p.left_out() or p.done >= 1.0:
			break
		if p.done <= 0.0:
			p.from_b = minf(p.b.distance_to(prev.a), p.b.distance_to(prev.b)) \
				< minf(p.a.distance_to(prev.a), p.a.distance_to(prev.b))
		run.append(p)
		prev = p
		k = (k + dir + n) % n
	return run


## Whether stretch q ends at point `at` (one of its posts).
static func _end_toward(q: FencePiece, at: Vector2) -> bool:
	return minf(q.a.distance_to(at), q.b.distance_to(at)) < 0.05


## Puts stretch `p` up to `done` (0..1); fully up, walkers find it in their
## way.
func put_fence(p: FencePiece, done: float) -> void:
	var was := p.done
	p.done = clampf(maxf(done, p.done), 0.0, 1.0)
	if was < 1.0 and p.done >= 1.0 and not p.gone:
		fence_moved.emit(_fence_rect([p]))


## The standing stretches (no gates) near `area`: walkers go round them.
func fence_in(area: Rect2) -> Array[FencePiece]:
	var out: Array[FencePiece] = []
	for loops: Array in fences.values():
		for loop: Array in loops:
			for p: FencePiece in loop:
				if p.done >= 1.0 and not p.left_out() and area.intersects(Rect2(p.a, Vector2.ZERO).expand(p.b)):
					out.append(p)
	return out


## The town's farm (hamlet_farm): its fields its own, the fence round them
## standing from the start.
func _fence_hamlet_fields() -> void:
	var farm: PlacedBuilding = null
	for hb in hamlet_buildings:
		if hb.def_id == "farm":
			farm = hb
	if farm == null or hamlet_fields.is_empty():
		return # (no room for the barn: the fields lie open)
	farm_fields[farm] = hamlet_fields.duplicate()
	for id in hamlet_fields:
		field_farm[id] = farm
	_lay_fence(farm, true)
	for p in fence_of(farm):
		p.done = 1.0
		p.open = false # (an old farm's fence is whole: only its gates)


## Lays the farm's fence anew round its ripe fields (one turned ripe);
## `quiet`: no one told (the map still being made).
func _lay_fence(farm: PlacedBuilding, quiet := false) -> void:
	var old := fence_of(farm)
	var standing: Array[FencePiece] = []
	for p in old:
		if p.done > 0.0 and not p.left_out():
			standing.append(p)
	var barn := Vector2(farm.node.position.x, farm.node.position.z)
	# The footpaths from the barn into the fields (in the order raised): to
	# each field's middle, so they reach its edge however far it lies.
	var ways := PackedVector2Array()
	for id in fields_of(farm):
		ways.append(barn)
		ways.append(field_mid(id))
	var loops: Array = []
	var kept := {}
	for ring in _fence_rings(farm):
		var loop := _fence_loop(ring, standing, kept)
		_set_gate(loop, barn, ways)
		_leave_open(loop)
		loops.append(loop)
	for p in old:
		if not kept.has(p):
			p.gone = true
	fences[farm] = loops
	if quiet:
		return
	var all: Array = old.duplicate()
	all.append_array(fence_of(farm))
	fence_laid.emit(farm)
	if not all.is_empty():
		fence_moved.emit(_fence_rect(all))


## The lines the farm's fence runs along: the ground of its ripe fields
## (those touching merged), FENCE_IN in from its edge; closed rings.
func _fence_rings(farm: PlacedBuilding) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	var parts: Array[PackedVector2Array] = []
	for id in ripe_fields(farm):
		if gen.field_parts.has(id):
			parts.append(gen.field_parts[id]) # (fenced on their own, nearer their edge)
			continue
		var p := gen.cells[id].outline
		var i := 0
		while i < shapes.size():
			var m := Geometry2D.merge_polygons(shapes[i], p)
			if m.size() == 1:
				p = m[0]
				shapes.remove_at(i)
				i = 0
			else:
				i += 1
		shapes.append(p)
	var rings: Array[PackedVector2Array] = []
	var inset := FENCE_IN * gen.settings.cell_size / 6.0
	for s in shapes:
		var cw := Geometry2D.is_polygon_clockwise(s)
		for r in Geometry2D.offset_polygon(s, -inset, Geometry2D.JOIN_ROUND):
			if r.size() >= 3 and Geometry2D.is_polygon_clockwise(r) == cw:
				rings.append(r)
	for s in parts:
		var cw := Geometry2D.is_polygon_clockwise(s)
		for r in Geometry2D.offset_polygon(s, -FENCE_PART_IN * gen.settings.cell_size / 6.0, Geometry2D.JOIN_ROUND):
			if r.size() >= 3 and Geometry2D.is_polygon_clockwise(r) == cw:
				rings.append(r)
	return rings


## One loop of fence along `ring` (closed) in stretches about FENCE_STRETCH
## long: the stretches of `standing` still on it stay (marked in `kept`),
## new ones fill the gaps between them.
func _fence_loop(ring: PackedVector2Array, standing: Array[FencePiece], kept: Dictionary) -> Array:
	var line := ring.duplicate()
	line.append(ring[0])
	var acc := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		acc.append(acc[i - 1] + line[i].distance_to(line[i - 1]))
	var total := acc[acc.size() - 1]
	# Standing stretches on the line: [where it starts along it, its length,
	# the stretch, whether it runs b to a along it]; overlapping ones: the
	# first stays.
	var on: Array = []
	for p in standing:
		if kept.has(p):
			continue
		var ta := _along(line, acc, p.a)
		var tb := _along(line, acc, p.b)
		if ta.y > FENCE_KEEP or tb.y > FENCE_KEEP:
			continue
		var d := fposmod(tb.x - ta.x, total)
		var rev := d > total * 0.5
		if rev:
			d = total - d
		if d < FENCE_STRETCH * 0.3 or d > FENCE_STRETCH * 2.0:
			continue
		on.append([tb.x if rev else ta.x, d, p, rev])
	on.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var spans: Array = []
	for s: Array in on:
		if spans.is_empty() or s[0] >= spans[-1][0] + spans[-1][1] - 0.05:
			spans.append(s)
	if spans.size() > 1 and spans[-1][0] + spans[-1][1] - total > spans[0][0] - 0.05:
		spans.pop_back()
	var loop: Array = []
	if spans.is_empty():
		var n := maxi(4, roundi(total / FENCE_STRETCH))
		var first := _post_by_eye(line, acc, 0.0, total / n)
		var prev := first
		for k in range(1, n + 1):
			var q := first if k == n else _post_by_eye(line, acc, total * k / n, total / n)
			loop.append(_stretch(prev, q, ring))
			prev = q
		return loop
	for i in spans.size():
		var s: Array = spans[i]
		var p: FencePiece = s[2]
		kept[p] = true
		loop.append(p)
		var nx: Array = spans[(i + 1) % spans.size()]
		var np: FencePiece = nx[2]
		var from: float = s[0] + s[1]
		var gap: float = float(nx[0]) + (total if i == spans.size() - 1 else 0.0) - from
		if gap < 0.15:
			continue
		var prev: Vector2 = p.a if s[3] else p.b
		var end: Vector2 = np.b if nx[3] else np.a
		var n := maxi(1, roundi(gap / FENCE_STRETCH))
		for k in range(1, n + 1):
			var q := end if k == n else _post_by_eye(line, acc, from + gap * k / n, gap / n)
			loop.append(_stretch(prev, q, ring))
			prev = q
	return loop


## A post `t` along the closed line, set by eye: a little along it
## (FENCE_UNEVEN of `step`), off it where the fence meanders (FENCE_WANDER,
## slowly over the land) and by a stray of its own (FENCE_ASIDE) - the
## same for the same place.
static func _post_by_eye(line: PackedVector2Array, acc: PackedFloat32Array, t: float, step: float) -> Vector2:
	var rng := RandomNumberGenerator.new()
	var at := _at_along(line, acc, t)
	rng.seed = hash(Vector2i(roundi(at.x * 10.0), roundi(at.y * 10.0)))
	t += rng.randf_range(-FENCE_UNEVEN, FENCE_UNEVEN) * step
	var q := _at_along(line, acc, t)
	var across := (_at_along(line, acc, t + 0.3) - _at_along(line, acc, t - 0.3)).orthogonal().normalized()
	var wander := sin(q.x * 0.83 + q.y * 0.37) * 0.6 + sin(q.x * 0.29 - q.y * 0.71 + 1.7) * 0.4
	return q + across * (wander * FENCE_WANDER + rng.randf_range(-1.0, 1.0) * FENCE_ASIDE)


## A new stretch from a to b by `ring`, its inside toward the ring's (told
## at the ring where it passes nearest: the posts stray off it).
static func _stretch(a: Vector2, b: Vector2, ring: PackedVector2Array) -> FencePiece:
	var n := (b - a).orthogonal().normalized()
	var mid := (a + b) * 0.5
	var on := ring[0]
	for i in ring.size():
		var q := Geometry2D.get_closest_point_to_segment(mid, ring[i], ring[(i + 1) % ring.size()])
		if q.distance_squared_to(mid) < on.distance_squared_to(mid):
			on = q
	if not Geometry2D.is_point_in_polygon(on + n * 0.3, ring):
		n = -n
	return FencePiece.new(a, b, n)


## The ways in: where each footpath from the barn (`ways`, pairs) first
## crosses the loop the stretch is left open; none crosses it: the stretch
## nearest the barn.
static func _set_gate(loop: Array, barn: Vector2, ways: PackedVector2Array) -> void:
	var any := false
	for k in range(0, ways.size(), 2):
		var best: FencePiece = null
		var best_d := INF
		for p: FencePiece in loop:
			var x: Variant = Geometry2D.segment_intersects_segment(p.a, p.b, ways[k], ways[k + 1])
			if x != null and (x as Vector2).distance_to(barn) < best_d:
				best = p
				best_d = (x as Vector2).distance_to(barn)
		if best:
			best.gate = true
			any = true
	if any:
		return
	var near: FencePiece = null
	for p: FencePiece in loop:
		if near == null or barn.distance_to((p.a + p.b) * 0.5) < barn.distance_to((near.a + near.b) * 0.5):
			near = p
	if near:
		near.gate = true


## Leaves the loop open where the fence isn't put, till it covers only
## FENCE_COVER of its length: the stretches not up yet where a slow noise
## over the land is lowest, so the gaps come a few stretches long and stay
## where they were when the fence is laid anew.
static func _leave_open(loop: Array) -> void:
	var total := 0.0
	var gap := 0.0
	var can: Array[FencePiece] = []
	for p: FencePiece in loop:
		var l := p.a.distance_to(p.b)
		total += l
		if p.gate:
			gap += l
		elif p.done <= 0.0:
			can.append(p)
	can.sort_custom(func(x: FencePiece, y: FencePiece) -> bool:
		return _gap_noise((x.a + x.b) * 0.5) < _gap_noise((y.a + y.b) * 0.5))
	for p in can:
		if gap >= total * (1.0 - FENCE_COVER):
			break
		p.open = true
		gap += p.a.distance_to(p.b)


## A slow noise over the land (about FENCE_GAPS m from low to low).
static func _gap_noise(q: Vector2) -> float:
	var f := TAU / FENCE_GAPS
	return sin(q.x * f * 0.83 + q.y * f * 0.47 + 0.6) * 0.55 \
		+ sin(-q.x * f * 0.41 + q.y * f * 0.9 + 2.1) * 0.45


## Where p lies along the closed line (arc length, distance off it).
static func _along(line: PackedVector2Array, acc: PackedFloat32Array, p: Vector2) -> Vector2:
	var best := Vector2(0.0, INF)
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := p.distance_to(q)
		if d < best.y:
			best = Vector2(acc[i] + line[i].distance_to(q), d)
	return best


## The point `t` along the closed line (arc length, wrapping round).
static func _at_along(line: PackedVector2Array, acc: PackedFloat32Array, t: float) -> Vector2:
	t = fposmod(t, acc[acc.size() - 1])
	var i := clampi(acc.bsearch(t) - 1, 0, line.size() - 2)
	var seg := acc[i + 1] - acc[i]
	return line[i].lerp(line[i + 1], (t - acc[i]) / seg if seg > 1e-6 else 0.0)


## Bounding box of stretches (map space), a little grown.
static func _fence_rect(pieces: Array) -> Rect2:
	var p0: FencePiece = pieces[0]
	var r := Rect2(p0.a, Vector2.ZERO)
	for p: FencePiece in pieces:
		r = r.expand(p.a).expand(p.b)
	return r.grow(1.0)


## The site is built: it becomes a real building (selectable, blocks paths,
## gets its crew), with its pit cut, attached parts, shadow and deco.
func finish_site(wb: PlacedBuilding) -> void:
	var node := wb.node as MeshInstance3D
	var path: String = node.get_meta("site_path", "")
	_site_shapes.erase(wb.footprint)
	if PITS.has(wb.def_id):
		_fit_pit(node, wb.def_id)
	_solid.append(wb.footprint)
	_add_attached(path, node)
	_contact_shadow(node)
	buildings.append(wb)
	if not settlement_cells.has(wb.cell_id) and gen.cells[wb.cell_id].cell_type != Buildings.CellType.WOODLAND \
			and not Buildings.is_wild(wb.def_id):
		settlement_cells.append(wb.cell_id)
	var placed: Array = []
	for o in buildings:
		placed.append(o.footprint)
	placed.append_array(_site_shapes)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(gen.settings.world_seed, wb.cell_id * 31 + buildings.size()))
	_place_pool(build_area(gen.cells[wb.cell_id]), wb.def_id, path, node, rng, placed)


# --- a building built up to a better one (Construction.start_upgrade) ---

## The town house hut `b` can be built up to: [model path, footprint] - the
## biggest TownHouseGen size with room for it there, beside what stands, is
## planned, and the cell's free slots (a peg is a promise); the smallest
## stands on the hut's own ground, so every hut can be.
func house_plan(b: PlacedBuilding) -> Array:
	var node := b.node
	var c := gen.cells[b.cell_id]
	var sc := node.basis.get_scale().x
	var yaw := node.rotation.y
	var p := Vector2(node.position.x, node.position.z)
	var mesh := (node as MeshInstance3D).mesh
	var look := int(String(mesh.get_meta("gen_key", "hut/0")).get_slice("/", 1)) # (0-1 on the ground, 2-3 on stilts)
	var placed := _placed_shapes()
	placed.append_array(gen.cliff_footprints.get(b.cell_id, []))
	placed.append_array(_way_feet(c))
	for s in _solid:
		if not deco_footprints.has(s):
			placed.append(s) # (the fire and its benches, too)
	placed = placed.filter(func(q: PackedVector2Array) -> bool: return q != b.footprint)
	for s in _slots(c, c.cell_type):
		var spot := _rect(Vector2(s.x, s.y), _footprint(_variants_by_size("hut", _platform_hut(c, "hut"))[0]) * sc, s.z, 0.35)
		if Geometry2D.intersect_polygons(spot, b.footprint).is_empty() and _free_poly(spot, placed):
			placed.append(spot)
	var area := build_area(c)
	for size in range(HOUSE.SIZES.size() - 1, 0, -1):
		var path: String = "gen://town_house/%d" % (size * HOUSE.LOOKS + look)
		if area.size() >= 3 and _fits(c, area, path, p, sc, yaw, 0.35, placed):
			return [path, _shape(path, p, sc, yaw, 0.0)]
	var least := "gen://town_house/%d" % look
	return [least, _shape(least, p, sc, yaw, 0.0)]


const HOUSE := preload("res://scripts/core/village/town_house_gen.gd")


## Standing building `b` takes up `ground` from now on (paths go round it).
func set_ground(b: PlacedBuilding, ground: PackedVector2Array) -> void:
	_solid.erase(b.footprint)
	b.footprint = ground
	_solid.append(ground)


## The model `path` takes the place of building `b`'s, on the same spot; what
## stood about on its ground is cleared off.
func swap_model(b: PlacedBuilding, path: String) -> void:
	var node := b.node as MeshInstance3D
	var mesh := Vegetation.model_mesh(path) as ArrayMesh
	node.mesh = mesh
	var p := Vector2(node.position.x, node.position.z)
	var y := gen.surface_at(p) # (on the lowest ground under it, as _place)
	for q in b.footprint:
		y = minf(y, gen.surface_at(q))
	node.position.y = y - 0.05
	b.local_box = mesh.get_aabb()
	for ch in node.get_children():
		if String(ch.name).begins_with("ContactShadow"):
			node.remove_child(ch)
			ch.queue_free()
	_contact_shadow(node)
	if node.has_meta("attached_part"):
		(node.get_meta("attached_part") as Node).queue_free()
		node.remove_meta("attached_part")
	_add_attached(path, node)
	var grown := Geometry2D.offset_polygon(b.footprint, 0.2)
	var ground: PackedVector2Array = grown[0] if not grown.is_empty() else b.footprint
	for ch in get_children():
		if ch.has_meta("deco_rect") and Geometry2D.is_point_in_polygon(Vector2((ch as Node3D).position.x, (ch as Node3D).position.z), ground):
			var rect: PackedVector2Array = ch.get_meta("deco_rect")
			_solid.erase(rect)
			deco_footprints.erase(rect)
			ch.queue_free()


## `b` is a `to` from now on.
func become(b: PlacedBuilding, to: String) -> void:
	var of := gen.cells[b.cell_id].buildings
	of.erase(b.def_id)
	of.append(to)
	b.def_id = to


## Takes a finished building away: one the lord had taken down
## (Construction.take_down), or a story's (Chapter I's bridge timber yard,
## once its planks are the bridge). Its parts, its deco and a pit's hole go
## with it, a farm's fields turn to open ground again (_drop_fields). What
## was cleared for it stays cleared; its spot is free.
func remove_building(wb: PlacedBuilding) -> void:
	if not buildings.has(wb):
		return
	buildings.erase(wb)
	_solid.erase(wb.footprint)
	if wb.def_id == "farm":
		_drop_fields(wb)
	if is_instance_valid(wb.node):
		if wb.node.has_meta("attached_part") and is_instance_valid(wb.node.get_meta("attached_part")):
			(wb.node.get_meta("attached_part") as Node).queue_free()
		for d: Array in wb.node.get_meta("deco", []):
			if is_instance_valid(d[0]):
				(d[0] as Node).queue_free()
			_solid.erase(d[1])
			deco_footprints.erase(d[1])
		if PITS.has(wb.def_id):
			open_pit(wb.node, wb.def_id, false)
	var c := gen.cells[wb.cell_id]
	c.buildings.erase(wb.def_id)
	if c.buildings.is_empty() and not buildings.any(func(o: PlacedBuilding) -> bool: return o.cell_id == wb.cell_id):
		c.cell_type = Buildings.CellType.NONE
		settlement_cells.erase(wb.cell_id)
	if is_instance_valid(wb.node):
		wb.node.queue_free()


## Removes an unfinished site (its plan was cancelled).
func remove_site(wb: PlacedBuilding) -> void:
	if PITS.has(wb.def_id) and is_instance_valid(wb.node):
		open_pit(wb.node, wb.def_id, false, wb)
	_site_shapes.erase(wb.footprint)
	var c := gen.cells[wb.cell_id]
	c.buildings.erase(wb.def_id)
	if c.buildings.is_empty():
		c.cell_type = Buildings.CellType.NONE
	if is_instance_valid(wb.node):
		wb.node.queue_free()
