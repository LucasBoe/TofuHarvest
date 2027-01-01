class_name BogIron
extends RefCounted
## Iron in the ground (the user, 2026-12-25): some bogs and waters are red
## with it, and it runs on under the grass, where nobody sees it. It lies in
## patches, often several cells side by side, and is dug out in time: the red
## clears as it goes (Cell.iron, VegetationMasks.paint_iron).
##   BogIron.spread(gen, village, barred)   lays it out on a new map
##   BogIron.left(gen, id)                  what a pit on cell `id` can reach
##   BogIron.take(gen, id)                  one lump out: the cell it came from
## A pit reaches its own cell and those beside it - so also the iron under a
## meadow next to the bog.

## Lumps in one cell, from .. to.
const PER_CELL := Vector2i(25, 45)
## Cells to a patch, one drawn for each (mostly several).
const SIZES := [1, 2, 3, 3, 4, 4, 5, 6]
## The patch nearest each village's fire: this many cells, begun within
## HOME_REACH cells of it (inside the first workshops' range, BuildRange).
const HOME_SIZES := [3, 4]
const HOME_REACH := 2.6
## One more patch for every so many cells of bog a pit could stand on, and
## how far apart (cells) patches begin.
const BOG_PER_PATCH := 18
const APART := 2.6
## How readily a patch grows into bog and water / under grass, and how many
## of them begin under grass (beside a bog).
const GROW_WET := 1.0
const GROW_GRASS := 0.45
const HIDDEN := 0.25

const WET := [Cell.Terrain.SWAMP, Cell.Terrain.LAKE]
const GRASS := [Cell.Terrain.MEADOW, Cell.Terrain.FLOWERS]


## Whether iron in cell `c` shows: only where water stands or runs.
static func seen(c: Cell) -> bool:
	return c.iron > 0 and (WET.has(c.terrain) or c.has_river)


## Whether shore cell `c` has iron one can see: in its own river, or in the
## lake it borders.
static func on_shore(gen: LandGenerator, c: Cell) -> bool:
	if seen(c):
		return true
	for nb in c.neighbors:
		if gen.cells[nb].terrain == Cell.Terrain.LAKE and gen.cells[nb].iron > 0:
			return true
	return false


## How red cell `c` is, 0 .. 1.
static func redness(c: Cell) -> float:
	return lerpf(0.35, 1.0, float(c.iron) / maxi(c.iron_full, 1)) if seen(c) else 0.0


## The lumps in reach of a pit on cell `id`; `in_sight`: only what shows.
static func left(gen: LandGenerator, id: int, in_sight := false) -> int:
	if id < 0 or id >= gen.cells.size():
		return 0
	var c := gen.cells[id]
	var n := c.iron if not in_sight or seen(c) else 0
	for nb in c.neighbors:
		if not in_sight or seen(gen.cells[nb]):
			n += gen.cells[nb].iron
	return n


## A lump out of the ground round cell `id`: its own first, then the richest
## beside it. The cell it came from, -1 if there is none left.
static func take(gen: LandGenerator, id: int) -> int:
	if id < 0 or id >= gen.cells.size():
		return -1
	var from := gen.cells[id]
	if from.iron <= 0:
		for nb in gen.cells[id].neighbors:
			if gen.cells[nb].iron > from.iron:
				from = gen.cells[nb]
	if from.iron <= 0:
		return -1
	from.iron -= 1
	return from.id


## Lays the iron out on a new map (its village planned). `barred`: ground
## nothing is built on (map point -> bool). Every patch stays in reach of
## bog a pit can stand on.
static func spread(gen: LandGenerator, village: Village, barred: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.settings.world_seed, "iron"])
	var open := {} # cells it may lie in
	var pits: Array[Cell] = [] # bog a pit can stand on
	for c in gen.cells:
		c.iron = 0
		c.iron_full = 0
		if not c.playable or c.rim or c.deck or c.kept or c.cell_type != Buildings.CellType.NONE \
				or village.foreign(c.id) or c.id == village.hearth_cell or barred.call(c.centroid):
			continue
		if c.terrain == Cell.Terrain.SWAMP and not c.rock and village.suitable(c):
			pits.append(c)
		if WET.has(c.terrain) or GRASS.has(c.terrain) or c.has_river:
			open[c.id] = true
	var by_pit := {}
	for c in pits:
		by_pit[c.id] = true
		for nb in c.neighbors:
			by_pit[nb] = true
	for id: int in open.keys():
		if not by_pit.has(id):
			open.erase(id)
	if pits.is_empty():
		return
	var s := gen.settings.cell_size
	var begun := PackedVector2Array()
	# One close to each village, so that its first tools are never far off.
	var homes := PackedVector2Array([village.fire_pos])
	for pl: Dictionary in village.places:
		homes.append(pl.center)
	for home in homes:
		if begun.size() > 0 and _nearest(begun, home) <= HOME_REACH * s:
			continue
		var near := pits.filter(func(c: Cell) -> bool:
			return c.iron == 0 and c.centroid.distance_to(home) <= HOME_REACH * s)
		if near.is_empty():
			continue
		near.sort_custom(func(a: Cell, b: Cell) -> bool:
			return a.centroid.distance_squared_to(home) < b.centroid.distance_squared_to(home))
		var first: Cell = near[rng.randi() % mini(near.size(), 4)]
		_grow(gen, rng, first, HOME_SIZES[rng.randi() % HOME_SIZES.size()], open)
		begun.append(first.centroid)
	# The rest out in the bogs, some of it begun under the grass beside them.
	var hidden: Array[Cell] = []
	for id: int in open:
		if not seen_ground(gen.cells[id]):
			hidden.append(gen.cells[id])
	for i in maxi(2, roundi(float(pits.size()) / BOG_PER_PATCH)):
		var from := hidden if not hidden.is_empty() and rng.randf() < HIDDEN else pits
		for attempt in 24:
			var c: Cell = from[rng.randi() % from.size()]
			if c.iron > 0 or _nearest(begun, c.centroid) < APART * s:
				continue
			_grow(gen, rng, c, SIZES[rng.randi() % SIZES.size()], open)
			begun.append(c.centroid)
			break


## Whether iron would show in this cell's ground.
static func seen_ground(c: Cell) -> bool:
	return WET.has(c.terrain) or c.has_river


static func _nearest(points: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for q in points:
		best = minf(best, q.distance_to(p))
	return best


## A patch of up to `size` cells from `first` on, each beside another of it.
static func _grow(gen: LandGenerator, rng: RandomNumberGenerator, first: Cell, size: int, open: Dictionary) -> void:
	var patch: Array[int] = [first.id]
	while patch.size() < size:
		var ids := PackedInt32Array()
		var weights := PackedFloat32Array()
		for id in patch:
			for nb in gen.cells[id].neighbors:
				var c := gen.cells[nb]
				if open.has(nb) and c.iron == 0 and not patch.has(nb) and not ids.has(nb):
					ids.append(nb)
					weights.append(GROW_WET if seen_ground(c) else GROW_GRASS)
		if ids.is_empty():
			break
		patch.append(ids[rng.rand_weighted(weights)])
	for id in patch:
		gen.cells[id].iron_full = rng.randi_range(PER_CELL.x, PER_CELL.y)
		gen.cells[id].iron = gen.cells[id].iron_full
