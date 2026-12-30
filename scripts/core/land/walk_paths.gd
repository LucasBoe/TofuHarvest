class_name WalkPaths
extends RefCounted
## Walking paths on an A* grid (workers: the settlement area; the player:
## the whole playable map with forests blocked too).
## Blocked: water (rivers, ponds), building and deco footprints and the fire ring;
## optionally forest and everything outside the playable cells.
## Built roads are quicker to walk, so walkers take them where that saves
## time (and only there). Found paths are smoothed (string pulling over the
## grid), so walkers go straight wherever nothing is in the way and it is no
## slower, instead of zig-zagging along cells.
##
## Walking after someone (followers: spearmen, travellers, a recruit): plan
## the path to them, walk it no closer than their place in file (file_room,
## distance_along), so they walk the leader's way - his road, his bridge.
##
## A grid of what a walker knows (mirror(): the lord, the land he has seen)
## is the full one (`truth`) where the land is known, open ground elsewhere
## - no river, forest, building or road there - till reveal() shows it as
## it is; a walk that runs into land since learned to be blocked
## (learned_on) is to be planned anew (slow ground or a road found only
## weigh in the next plan).

const STEP := 0.4
## true: no straight-line fallback; unreachable targets snap to the nearest
## reachable cell (the player must never end up in a river or a forest).
var strict := false
var _step := STEP
## Cost of open ground vs. roads (roads = 1.0, keeps the heuristic admissible):
## the time it takes, as walkers go VegetationMasks.ROAD_SPEED times faster
## on roads (walk_factor) - a road is taken only where it is quicker.
const GROUND_COST := VegetationMasks.ROAD_SPEED
## Climbing over a field fence (its rails) costs this many times open ground.
const FENCE_COST := 25.0
## Smoothing takes a straight line instead of the grid route only if it is no
## slower than the route (cost) plus this (a fraction of a cell on a road:
## lets the line clip a road's edge on a bend).
const SHORTCUT_SLACK := 0.3
## Smoothing tries the straight line to the route's end first from its start
## and from every point within this many cells of the end.
const END_TRY := 60
## Followers walk in file behind their leader: the first FILE_FIRST behind
## him (along the way), each next FILE_GAP further; walking, one keeps
## FILE_HEELS behind any before it in the file.
const FILE_FIRST := 1.6
const FILE_GAP := 0.8
const FILE_HEELS := 0.6
## A follower that asked for no room for this many frames (of the file's
## own: none pass while nobody follows, e.g. paused) is out of the file
## (a short chase keeps the place).
const FILE_FORGET := 240
## leader -> {frame, tick, who: [followers in file], seen: [tick last
## asked], pos: [where], left: [how far from him along the way]}.
static var _files := {}

## The beasts' grids (Land.beast_paths): a palisade's gates are shut to them;
## with a wall_cost its stakes are passable at that many times open ground -
## the way through a wall for one that breaks it down (0: no way through).
## Set before build().
var gates_shut := false
var wall_cost := 0.0
## A palisade's wickets shut on this grid, its gates open: a cart's (one
## person wide, Palisades.WICKET_W). Set before build() / mirror().
var wickets_shut := false

## A knowing grid (mirror) on which open ground counts this many times as
## much: the way of a cart, which keeps to the roads even where that is
## longer (Land.cart_paths). Set before mirror().
var dear := 1.0

## Worn ways (WornGround) draw walkers: ground worn to a road counts this
## much less (a share) - so a detour along one is at most that much longer.
const PULL := 0.25
## Per grid point: how worn (0..255) its cost was last weighed with.
var _trod := PackedByteArray()

var _grid := AStarGrid2D.new()
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO
## What the last build used (refresh re-stamps with the same).
var _gen: LandGenerator
var _village: Village
var _overlay: VegetationMasks
var _block_forest := false
var _playable_only := false

## A knowing grid's full grid (mirror) and what the walker knows
## (Callable(p: Vector2) -> bool).
var _truth: WalkPaths
var _known: Callable
## Bumped by every reveal() that showed land blocked that was planned open.
var revision := 0
## Per grid point: planned as open ground (not known yet); the revision it
## was revealed blocked at.
var _hidden := PackedByteArray()
var _learned := PackedInt32Array()
## Per grid point: which stretch of connected ground it is part of (0: not
## asked for yet) - filled in by reaches(), empty after any change.
var _region := PackedInt32Array()
var _regions := 0


## `bounds`: the area (map space) to cover. `overlay`: slow ground (lush
## forest, swamp) costs more; with `block_forest` dark forest is blocked
## (except clearings). `playable_only`: block the rim.
func build(gen: LandGenerator, village: Village, bounds: Rect2, step := STEP,
		overlay: VegetationMasks = null, block_forest := false, playable_only := false) -> void:
	_gen = gen
	_village = village
	_overlay = overlay
	_block_forest = block_forest
	_playable_only = playable_only
	_step = step
	_origin = bounds.position
	_size = Vector2i(ceili(bounds.size.x / _step), ceili(bounds.size.y / _step))
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_truth = null
	_trod = PackedByteArray()
	_trod.resize(_size.x * _size.y)
	_stamp(_grid.region)


## A grid of what a walker knows: `truth` (a built grid: the same area and
## step) where `known_at` (Callable(p: Vector2) -> bool) knows the land,
## open ground elsewhere. `box`: where any land is known (map space).
func mirror(truth: WalkPaths, known_at: Callable, box: Rect2) -> void:
	if truth._gen == null:
		return
	_truth = truth
	_known = known_at
	_gen = truth._gen
	_village = truth._village
	_overlay = truth._overlay
	_block_forest = truth._block_forest
	_playable_only = truth._playable_only
	strict = truth.strict
	_step = truth._step
	_origin = truth._origin
	_size = truth._size
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_grid.fill_weight_scale_region(_grid.region, GROUND_COST)
	_hidden = PackedByteArray()
	_hidden.resize(_size.x * _size.y)
	_hidden.fill(1)
	_learned = PackedInt32Array()
	_learned.resize(_size.x * _size.y)
	revision += 1
	if box.has_area():
		_show(box, false)


## The area the grid covers (map space).
func bounds() -> Rect2:
	return Rect2(_origin, Vector2(_size) * _step)


## Recomputes only the grid points in `area` (map space), e.g. after a
## building went up there: much cheaper than a full build.
func refresh(area: Rect2) -> void:
	if _gen == null:
		return
	var c0 := _cell(area.position)
	var c1 := _cell(area.end)
	var r := Rect2i(c0, c1 - c0 + Vector2i.ONE)
	if _truth == null:
		_stamp(r)
		return
	# A knowing grid: the known points as the full grid has them now (it is
	# refreshed first).
	r = r.intersection(_grid.region)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _hidden[y * _size.x + x] == 0:
				_copy(Vector2i(x, y))
	_shut_wickets(area)


## Classifies every grid point in `r` (grid coords): ground, water, forest,
## building and deco footprints, roads.
func _stamp(r: Rect2i) -> void:
	r = r.intersection(_grid.region)
	if r.size.x <= 0 or r.size.y <= 0:
		return
	_region.clear()
	var gen := _gen
	var village := _village
	var highland := gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	_grid.fill_solid_region(r, false)
	_grid.fill_weight_scale_region(r, GROUND_COST)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p := _world(Vector2i(x, y))
			var solid := false
			if _playable_only:
				var id := gen.cell_at(p)
				solid = id < 0 or not gen.cells[id].playable
			# River banks stay walkable, but dry escarpment faces are walls.
			solid = solid or gen.is_water(p, 0.09) or (highland and gen.is_terrace_wall(p))
			var slow := Color(0, 0, 0, 0)
			if not solid and _overlay:
				slow = _overlay.sample_biome2(p)
			if not solid and _overlay and _block_forest and slow.r < 0.3 and _overlay.sample_biome(p).r > 0.45:
				solid = true
				for cs: Array in village.clear_spots:
					if p.distance_to(cs[0]) < cs[1]:
						solid = false
			if solid:
				_grid.set_point_solid(Vector2i(x, y))
			elif _overlay:
				# Lush forest and swamp: crossable but slow, so paths go
				# around them when that is quicker.
				var f := _overlay.walk_factor_on(p, slow)
				if f < 0.98:
					_grid.set_point_weight_scale(Vector2i(x, y), GROUND_COST / f)
	for b in village.buildings:
		var grown := Geometry2D.offset_polygon(b.footprint, 0.2)
		if not grown.is_empty():
			_fill_poly(grown[0], r)
	# Construction sites: nobody walks through a building going up.
	for fp in village.site_shapes():
		var grown := Geometry2D.offset_polygon(fp, 0.2)
		if not grown.is_empty():
			_fill_poly(grown[0], r)
	for fp in village.deco_footprints:
		_fill_poly(fp, r)
	if village.boulders != null:
		for fp in village.boulders.shapes_in(Rect2(_world(r.position), Vector2(r.size) * _step).grow(_step)):
			_fill_poly(fp, r)
	# Field fences: low enough to climb over, but slow to - walkers go in
	# and out by the gate. (Two points thick at least: no slipping through
	# diagonally.)
	var reach := _step * 0.75
	for p in village.fence_in(Rect2(_world(r.position), Vector2(r.size) * _step).grow(reach + _step)):
		var k := maxi(1, ceili(p.a.distance_to(p.b) / (_step * 0.5)))
		for i in k + 1:
			_mark_fence(p.a.lerp(p.b, float(i) / k), reach, r)
	# Roads are cheaper to walk. Burned crossings and terrace walls are blocked.
	var half := gen.settings.road_width * 0.5
	var area := Rect2(_world(r.position) - Vector2.ONE * (_step + half),
		Vector2(r.size) * _step + Vector2.ONE * (_step + half) * 2.0)
	for e: int in gen.roads:
		var line: PackedVector2Array = gen.road_edge_line[e]
		for k in line.size() - 1:
			var a := line[k]
			var bb := line[k + 1]
			if not area.intersects(Rect2(a, Vector2.ZERO).expand(bb)):
				continue
			var n := maxi(1, ceili(a.distance_to(bb) / (_step * 0.5)))
			for i in n + 1:
				var q := a.lerp(bb, float(i) / n)
				if area.has_point(q) and not (gen.burned_at(q) and gen.is_water(q, 0.09)):
					_mark_road(q, half, r)
	# Palisades: no way through but by the gates. (Last: a road under the
	# wall doesn't open it.) A wicket, one person wide, gets a way through
	# whatever the step (Palisades.wicket_ways) - but not where it is shut.
	if village.palisades != null:
		var box := Rect2(_world(r.position), Vector2(r.size) * _step).grow(_step * 3.0)
		var wall := village.palisades.blocking_in(box)
		var wr := _step * 0.8
		var ways := PackedVector2Array() if gates_shut or wickets_shut else village.palisades.wicket_ways(box)
		for i in range(0, wall.size(), 2):
			var a := wall[i]
			var bb := wall[i + 1]
			var k := maxi(1, ceili(a.distance_to(bb) / (_step * 0.5)))
			for j in k + 1:
				if wall_cost > 0.0:
					_mark_fence(a.lerp(bb, float(j) / k), wr, r, wall_cost)
				else:
					_mark_wall(a.lerp(bb, float(j) / k), wr, r, ways)
		if gates_shut:
			var shut := village.palisades.gates_in(box)
			for i in range(0, shut.size(), 2):
				for j in 9:
					_mark_wall(shut[i].lerp(shut[i + 1], j / 8.0), wr, r)
		elif wickets_shut:
			_shut_wickets(box)
	# (Stamped as if untrodden: the worn ways weigh in again.)
	for y in range(r.position.y, r.end.y):
		for i in range(y * _size.x + r.position.x, y * _size.x + r.end.x):
			_trod[i] = 0
	if _overlay != null and _overlay.worn != null and not gates_shut:
		var w: Node = _overlay.worn
		for b: int in w.blocks:
			tread(w.block_rect(b), r)


## The ground in `area` (map space; of it the grid points `within`) is worn
## more or less than before: its points cost up to PULL less for it. Roads
## are quick already, and fences stay fences.
func tread(area: Rect2, within := Rect2i()) -> void:
	if _gen == null or _truth != null or _overlay == null or _overlay.worn == null:
		return
	var c0 := ((area.position - _origin) / _step).floor()
	var c1 := ((area.end - _origin) / _step).ceil()
	var r := Rect2i(Vector2i(c0), Vector2i(c1 - c0)).intersection(within if within.has_area() else _grid.region)
	var w: Node = _overlay.worn
	var bytes: PackedByteArray = w.bytes
	var res: int = w.res
	var texel: float = w.TEXEL
	var off: Vector2 = (_origin - w.origin) / texel
	var k := _step / texel
	for y in range(r.position.y, r.end.y):
		var z0 := int(off.y + (y + 0.25) * k)
		var z1 := int(off.y + (y + 0.75) * k)
		if z0 < 0 or z1 >= res:
			continue
		for x in range(r.position.x, r.end.x):
			var x0 := int(off.x + (x + 0.25) * k)
			var x1 := int(off.x + (x + 0.75) * k)
			if x0 < 0 or x1 >= res:
				continue
			var v := maxi(maxi(bytes[z0 * res + x0], bytes[z0 * res + x1]), maxi(bytes[z1 * res + x0], bytes[z1 * res + x1]))
			var i := y * _size.x + x
			var had := _trod[i]
			if absi(v - had) < 6:
				continue
			var c := Vector2i(x, y)
			var cost := _grid.get_point_weight_scale(c) / (1.0 - PULL * had / 255.0)
			if cost < GROUND_COST * 0.97 or cost > GROUND_COST * 5.0:
				continue
			_trod[i] = v
			_grid.set_point_weight_scale(c, maxf(cost * (1.0 - PULL * v / 255.0), 1.0))


## The land in `area` (map space) became known: its points not known till
## now are planned as they are; those blocked (water, forest, a building,
## the rim) are learned (revision).
func reveal(area: Rect2) -> void:
	if _truth != null:
		_show(area, true)


func _show(area: Rect2, learn: bool) -> void:
	var c0 := _cell(area.position)
	var c1 := _cell(area.end)
	var r := Rect2i(c0, c1 - c0 + Vector2i.ONE).intersection(_grid.region)
	var learned := false
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := y * _size.x + x
			if _hidden[i] == 0:
				continue
			var c := Vector2i(x, y)
			if not _known.call(_world(c)):
				continue
			_hidden[i] = 0
			if not _copy(c) or not learn:
				continue
			if not learned:
				learned = true
				revision += 1
			_learned[i] = revision
	_shut_wickets(area)


## Point c as the full grid has it; whether it is blocked.
func _copy(c: Vector2i) -> bool:
	var solid := _truth._grid.is_point_solid(c)
	_grid.set_point_solid(c, solid)
	var cost := _truth._grid.get_point_weight_scale(c)
	_grid.set_point_weight_scale(c, cost if cost < 1.01 else cost * dear)
	return solid


## Whether a walk from `here` along `path` (from point i on) runs into land
## learned blocked since revision `since`: it was planned on what it is not.
func learned_on(here: Vector2, path: PackedVector2Array, i: int, since: int) -> bool:
	if revision == since or _learned.is_empty():
		return false
	var a := here
	for k in range(i, path.size()):
		var b := path[k]
		var n := maxi(1, ceili(a.distance_to(b) / (_step * 0.5)))
		for t in n + 1:
			var c := _cell(a.lerp(b, float(t) / n))
			if _learned[c.y * _size.x + c.x] > since:
				return true
		a = b
	return false


## Keep a position on walkable ground, snapping only when its grid cell is blocked.
func walkable_position(p: Vector2) -> Vector2:
	var cell := _cell(p)
	var free := _free_near(cell)
	return _world(free) if free.x >= 0 and free != cell else p


## Whether there is a way on foot from a to b, no straight line through what is
## in between, of at most `most` metres - also with `shut` (a building to be)
## standing there.
func reaches_by(a: Vector2, b: Vector2, shut := PackedVector2Array(), most := INF) -> bool:
	if _gen == null or _size == Vector2i.ZERO:
		return true
	if not bounds().has_point(a) or not bounds().has_point(b):
		return false
	var was: Array[Vector2i] = []
	if not shut.is_empty():
		var lo := shut[0]
		var hi := shut[0]
		for v in shut:
			lo = lo.min(v)
			hi = hi.max(v)
		var from := _cell(lo)
		var to := _cell(hi)
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				var c := Vector2i(x, y)
				if _grid.is_in_boundsv(c) and not _grid.is_point_solid(c) \
						and Geometry2D.is_point_in_polygon(_world(c), shut):
					_grid.set_point_solid(c, true)
					was.append(c)
	var ia := _free_near(_cell(a))
	var ib := _free_near(_cell(b), 2)
	var ok := ia.x >= 0 and ib.x >= 0
	if ok and ia != ib:
		var ids := _grid.get_id_path(ia, ib)
		ok = not ids.is_empty()
		if ok and most < INF:
			var long := 0.0
			for i in range(1, ids.size()):
				long += Vector2(ids[i] - ids[i - 1]).length() * _step
			ok = long <= most
	for c in was:
		_grid.set_point_solid(c, false)
	return ok


## Waypoints from a to b (excluding a, ending exactly at b). Falls back to a
## straight line when no path exists.
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ia := _free_near(_cell(a))
	var ib := _free_near(_cell(b), 30 if strict else 8)
	if ia.x < 0 or ib.x < 0:
		return PackedVector2Array() if strict else PackedVector2Array([b])
	var ids := _grid.get_id_path(ia, ib, true)
	if strict and (ids.is_empty() or ids[ids.size() - 1] != ib):
		var free := _way_out(ia)
		if free != ia:
			ia = free
			ids = _grid.get_id_path(ia, ib, true)
	if strict and ids.size() == 1 and ia != _cell(a):
		return PackedVector2Array([_world(ia)]) # (off blocked ground: one step)
	if ids.size() < 2:
		return PackedVector2Array() if strict else PackedVector2Array([b])
	var past := not strict and not bounds().has_point(b)
	# The route's cost up to each of its points (as _clear weighs a line).
	var acc := PackedFloat32Array()
	acc.resize(ids.size())
	acc[0] = 0.0
	for k in range(1, ids.size()):
		acc[k] = acc[k - 1] + Vector2(ids[k] - ids[k - 1]).length() * 0.5 \
			* (_grid.get_point_weight_scale(ids[k - 1]) + _grid.get_point_weight_scale(ids[k]))
	var out := PackedVector2Array()
	if strict:
		out.append(_world(ids[0])) # start via the cell center: never clip a corner
	var i := 0
	while i < ids.size() - 1:
		var j := _farthest(ids, acc, i)
		out.append(_world(ids[j]))
		i = j
	# End exactly on the clicked spot - unless that is blocked (strict), or
	# only part of the way was reachable: then stop at the reachable cell.
	# (A spot past the grid: straight on from its edge, as reaches() has it.)
	if past and ids[ids.size() - 1] == ib:
		out.append(b)
	elif ids[ids.size() - 1] == ib and not (strict and _grid.is_point_solid(_cell(b))):
		out[out.size() - 1] = b
	return out


## Whether path(a, b) is a way on foot, not the straight line it falls back
## to where none leads there: both ends on connected ground, and no open
## water between the grid and a `b` off it (past its edge, or on blocked
## ground). Cheap to ask for many spots: the connected ground is filled in
## once per change of the grid. (Not for a knowing grid, mirror().)
func reaches(a: Vector2, b: Vector2) -> bool:
	if _gen == null:
		return true
	var ia := _free_near(_cell(a))
	var ib := _free_near(_cell(b))
	if ia.x < 0 or ib.x < 0:
		return false
	if _region_at(ia) != _region_at(ib):
		return false
	# (On the grid's own free ground nothing is left to check: a deck is
	# walked on though there is water under it.)
	return (ib == _cell(b) and bounds().has_point(b)) or _dry_between(_world(ib), b)


## No open water on the straight line from p to q.
func _dry_between(p: Vector2, q: Vector2) -> bool:
	var n := ceili(p.distance_to(q) / (_step * 0.5))
	for i in range(1, n + 1):
		if _gen.is_water(p.lerp(q, float(i) / n), -0.08):
			return false
	return true


## The stretch of connected ground walkable point c is part of, filled in
## when first asked for. (Side by side only: a diagonal step needs both
## points beside it free, so it never leads anywhere else.)
func _region_at(c: Vector2i) -> int:
	var w := _size.x
	if _region.is_empty():
		_region.resize(w * _size.y)
		_regions = 0
	var at := c.y * w + c.x
	if _region[at] != 0:
		return _region[at]
	_regions += 1
	var id := _regions
	_region[at] = id
	var todo := PackedInt32Array([at])
	while not todo.is_empty():
		var i := todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		var x := i % w
		var y := i / w
		if x > 0 and _region[i - 1] == 0 and not _grid.is_point_solid(Vector2i(x - 1, y)):
			_region[i - 1] = id
			todo.append(i - 1)
		if x < w - 1 and _region[i + 1] == 0 and not _grid.is_point_solid(Vector2i(x + 1, y)):
			_region[i + 1] = id
			todo.append(i + 1)
		if y > 0 and _region[i - w] == 0 and not _grid.is_point_solid(Vector2i(x, y - 1)):
			_region[i - w] = id
			todo.append(i - w)
		if y < _size.y - 1 and _region[i + w] == 0 and not _grid.is_point_solid(Vector2i(x, y + 1)):
			_region[i + w] = id
			todo.append(i + w)
	return id


## How far follower `who` (at `pos`, `left` from `leader` along its way)
## may walk on toward him this frame: up to its place in his file (first
## come, nearest: FILE_FIRST + FILE_GAP per place before it), and not into
## the heels of one before it in the file (those walk first, so two set
## off from one spot fall into line). Followers of every kind (spearmen,
## travellers, a recruit) share one file, so none aims for the same spot.
## Ask every frame while following (standing too, to keep the place): one
## that stops asking drops out after FILE_FORGET frames, and those behind
## move up.
static func file_room(leader: Object, who: Object, pos: Vector2, left: float) -> float:
	var f: Dictionary = _files.get(leader, {})
	if f.is_empty():
		for gone: Variant in _files.keys(): # (leaders of a map left behind)
			if not is_instance_valid(gone):
				_files.erase(gone)
		f = {"frame": -1, "tick": 0, "who": [], "seen": [], "pos": [], "left": []}
		_files[leader] = f
	var frame := Engine.get_process_frames()
	if frame != f.frame:
		f.frame = frame
		f.tick += 1
		var keep := {"who": [], "seen": [], "pos": [], "left": []}
		for k in (f.who as Array).size():
			if int(f.seen[k]) >= int(f.tick) - FILE_FORGET:
				for key: String in keep:
					(keep[key] as Array).append(f[key][k])
		for key: String in keep:
			f[key] = keep[key]
	var who_list: Array = f.who
	var i := who_list.find(who)
	if i < 0:
		who_list.append(who)
		(f.seen as Array).append(0)
		(f.pos as Array).append(pos)
		(f.left as Array).append(left)
		i = who_list.size() - 1
	f.seen[i] = f.tick
	f.pos[i] = pos
	f.left[i] = left
	var room := left - (FILE_FIRST + FILE_GAP * i)
	for k in i:
		# (Only those that asked this frame or the last: where they are now.)
		if int(f.seen[k]) >= int(f.tick) - 1 and float(f.left[k]) <= left + 0.01 \
				and (f.pos[k] as Vector2).distance_to(pos) < FILE_GAP:
			room = minf(room, left - float(f.left[k]) - FILE_HEELS)
	return room


## How far it is from `pos` along `path` (waypoints from `i` on) and from
## its end on to `to` (a leader who walked on since it was planned).
static func distance_along(pos: Vector2, path: PackedVector2Array, i: int, to: Vector2) -> float:
	var d := 0.0
	var here := pos
	for k in range(i, path.size()):
		d += here.distance_to(path[k])
		here = path[k]
	return d + here.distance_to(to)


func _cell(p: Vector2) -> Vector2i:
	var c := ((p - _origin) / _step).floor()
	return Vector2i(clampi(int(c.x), 0, _size.x - 1), clampi(int(c.y), 0, _size.y - 1))


func _world(c: Vector2i) -> Vector2:
	return _origin + (Vector2(c) + Vector2(0.5, 0.5)) * _step


## Nearest walkable cell (doors sit right next to blocked footprints): on
## the same side of a palisade if there is one (a door close by the wall led
## people home to its outside).
func _free_near(c: Vector2i, max_r := 8) -> Vector2i:
	if not _grid.is_point_solid(c):
		return c
	var walls: Palisades = null if strict or _village == null else _village.palisades
	var over := Vector2i(-1, -1) # (the nearest beyond the wall)
	for r in range(1, max_r):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := c + Vector2i(dx, dy)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					if walls == null or r > 5 or not walls.bars(_world(c), _world(q)):
						return over if r > 5 and over.x >= 0 else q
					if over.x < 0:
						over = q
	return over


## Free ground of at most this many grid points with no way on is a pocket:
## shut in between a building, its props and what stands by it.
const POCKET := 40
## How far (grid points) the way out of one is looked for.
const POCKET_REACH := 10


## Where someone shut in a pocket at c gets out: the nearest open ground, past
## the props or the building's edge there (the user, 2026-12-30: "locked my
## fighters on a buildting site after it finished") - but not through a
## palisade, over water or down a cliff. c itself: not shut in, or no way.
func _way_out(c: Vector2i) -> Vector2i:
	if _truth != null: # (what bars the way is as it really is)
		var q := _truth._way_out(c)
		return c if _grid.is_point_solid(q) else q
	var seen := _pocket(c)
	if seen.is_empty():
		return c
	var around: Array[Vector2i] = []
	for dy in range(-POCKET_REACH, POCKET_REACH + 1):
		for dx in range(-POCKET_REACH, POCKET_REACH + 1):
			var q := c + Vector2i(dx, dy)
			if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q) and not seen.has(q):
				around.append(q)
	around.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - c).length_squared() < (b - c).length_squared())
	for q in around:
		if seen.has(q):
			continue
		var own := _pocket(q)
		if not own.is_empty():
			seen.merge(own)
		elif _may_squeeze(_world(c), _world(q)):
			return q
	return c


## The free ground joined to c, if it is no more than a POCKET ({}: it is).
func _pocket(c: Vector2i) -> Dictionary:
	var seen := {c: true}
	var todo: Array[Vector2i] = [c]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := at + d
			if seen.has(q) or not _grid.is_in_boundsv(q) or _grid.is_point_solid(q):
				continue
			seen[q] = true
			if seen.size() > POCKET:
				return {}
			todo.append(q)
	return seen


func _may_squeeze(a: Vector2, b: Vector2) -> bool:
	if _village != null and _village.palisades != null and _village.palisades.bars(a, b):
		return false
	if _gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS:
		var n := ceili(a.distance_to(b) / 0.25)
		for i in n + 1:
			if _gen.is_terrace_wall(a.lerp(b, float(i) / maxi(n, 1))):
				return false
	return _dry_between(a, b)


## Where someone at p stands clear: p, or the nearest open ground if something
## stands there now or shuts it in.
func clear_position(p: Vector2) -> Vector2:
	var c := _cell(p)
	var free := _free_near(c)
	if free.x < 0:
		return p
	free = _way_out(free)
	return p if free == c else _world(free)


## The farthest point of the route after i that a straight walk from i
## reaches (_clear): doubling the reach, then halving back. (What is in
## reach along a route mostly is one stretch, so this is near the best
## string pulling at a fraction of the checks on long routes.)
func _farthest(ids: Array[Vector2i], acc: PackedFloat32Array, i: int) -> int:
	var last := ids.size() - 1
	# Straight to the end, first (from the start, or once it is near).
	if (i == 0 or last - i <= END_TRY) and _clear(ids[i], ids[last], acc[last] - acc[i]):
		return last
	var lo := i + 1
	var hi := -1
	var reach := 2
	while lo < last:
		var j := mini(i + reach, last)
		if _clear(ids[i], ids[j], acc[j] - acc[i]):
			lo = j
			reach *= 2
		else:
			hi = j
			break
	if hi < 0:
		return lo
	while hi - lo > 1:
		var m := (lo + hi) / 2
		if _clear(ids[i], ids[m], acc[m] - acc[i]):
			lo = m
		else:
			hi = m
	return lo


## Straight line between two cells is walkable and quick: no blocked cell
## within a margin of the line (so it never cuts a corner into water or
## woods), and walking it (each bit weighted by its cell: slow swamp, quick
## road) takes no longer than the grid route's `cost` - so smoothing never
## cuts through a swamp, nor off a road the route keeps to.
func _clear(a: Vector2i, b: Vector2i, cost := INF) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 3
	var seg := Vector2(b - a).length() / n
	var limit := cost + SHORTCUT_SLACK
	var spent := seg * 0.5 * (_grid.get_point_weight_scale(a) + _grid.get_point_weight_scale(b))
	for i in range(1, n):
		var q := Vector2(a).lerp(Vector2(b), float(i) / n)
		for o: Vector2 in [Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
			var c := Vector2i((q + o).round())
			if not _grid.is_in_boundsv(c) or _grid.is_point_solid(c):
				return false
		spent += seg * _grid.get_point_weight_scale(Vector2i(q.round()))
		if spent > limit:
			return false
	return true


## Blocks the grid points inside poly (only those in r).
func _fill_poly(poly: PackedVector2Array, r: Rect2i) -> void:
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var c0 := _cell(lo).max(r.position)
	var c1 := _cell(hi).min(r.end - Vector2i.ONE)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			if Geometry2D.is_point_in_polygon(_world(Vector2i(x, y)), poly):
				_grid.set_point_solid(Vector2i(x, y))


## Grid points within `reach` of p on a field fence: `cost` times slower to
## cross than open ground.
func _mark_fence(p: Vector2, reach: float, r: Rect2i, cost := FENCE_COST) -> void:
	var n := ceili(reach / _step)
	var c := _cell(p)
	for dy in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var q := c + Vector2i(dx, dy)
			if r.has_point(q) and not _grid.is_point_solid(q) and _world(q).distance_to(p) <= reach:
				_grid.set_point_weight_scale(q, maxf(_grid.get_point_weight_scale(q), GROUND_COST * cost))


## Grid points within `reach` of p on a palisade: blocked - but for those
## on a wicket's way through (`ways`: pairs of points, Palisades.wicket_ways).
func _mark_wall(p: Vector2, reach: float, r: Rect2i, ways := PackedVector2Array()) -> void:
	var n := ceili(reach / _step)
	var c := _cell(p)
	var by_way := false
	for i in range(0, ways.size(), 2):
		if p.distance_to((ways[i] + ways[i + 1]) * 0.5) < Palisades.WICKET_WAY + reach + _step:
			by_way = true
	for dy in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var q := c + Vector2i(dx, dy)
			if r.has_point(q) and _world(q).distance_to(p) <= reach:
				if by_way and _on_way(_world(q), ways):
					continue
				_grid.set_point_solid(q)


## Point q lies on a wicket's way through (a grid point wide, whatever the
## step: so it joins up).
func _on_way(q: Vector2, ways: PackedVector2Array) -> bool:
	for i in range(0, ways.size(), 2):
		var on := Geometry2D.get_closest_point_to_segment(q, ways[i], ways[i + 1])
		if on.distance_to(q) <= _step * 0.75:
			return true
	return false


## The wickets in `area` shut (wickets_shut: a cart's grid).
func _shut_wickets(area: Rect2) -> void:
	if not wickets_shut or _village == null or _village.palisades == null:
		return
	var shut := _village.palisades.wickets_in(area.grow(_step * 3.0))
	for i in range(0, shut.size(), 2):
		for j in 9:
			_mark_wall(shut[i].lerp(shut[i + 1], j / 8.0), _step * 0.8, _grid.region)


func _mark_road(p: Vector2, half: float, r: Rect2i) -> void:
	var n := ceili(half / _step)
	var c := _cell(p)
	for dy in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var q := c + Vector2i(dx, dy)
			var at := _world(q)
			if r.has_point(q) and at.distance_to(p) <= half and not _gen.is_terrace_wall(at):
				_grid.set_point_solid(q, false)
				if not _gen.road_broken(at):
					_grid.set_point_weight_scale(q, 1.0)
