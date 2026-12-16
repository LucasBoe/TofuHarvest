class_name Palisades
extends Node3D
## Palisades round whole cells (a prototype). The lord orders one for a cell
## in the building ring (Zones), and a wall of sharpened stakes goes up
## round it. Cells side by side make one enclosure: the wall runs round the
## outer edge of the fortified cells only, and their shared borders stay
## open. A ring of them round a cell left out walls that cell out too.
##
## The line: a little out past the cells' border (BORDER_OUT), so the whole
## cell is inside; but where a built road runs along the border, INSET in
## from it, so the road stays outside (roads between two fortified cells
## are inside, the wall keeps to the border by them). Corners and hollows
## rounded. It bulges out round a building or site of the fortified cells
## in its way (ROOM), and goes round one of a neighbour's. It breaks off at
## water (a river is its own wall). A gate where a road inside crosses it
## or ends at it, a road from outside runs up to it and stops, or a
## footpath out of a town crosses it (Village.gate_ways) - one gate
## anyway where none does, on open ground toward the home fire (or the
## camera, round the fire's own cell).
##
## Besides the lord's (Zones, Sandbox only), Land walls the neighbouring
## town's cells from the start (Village.hamlet_walled, Jon's village).
##
## Building: the stakes go up from the gate both ways round, one by one, at
## PACE (no builders yet: a stand-in for the carpenters walking it). The
## plants on its line go as it reaches them (stakes_started). A wall laid
## anew (a cell added or dropped, a road, a building) keeps the stakes still
## on its line; the rest sink back into the ground.
##
## Rough, hand-cut: no two stakes alike in height, thickness, lean or shade,
## the odd point broken off; battens lashed on the inside; a gate is two
## taller posts under a lintel.
##
## Stakes up blocks walkers (WalkPaths, through Village.palisades): in and
## out by the gates. (Monsters don't heed it yet.)

## Stakes started going up here (map positions): Land clears the plants.
signal stakes_started(points: PackedVector2Array)
## The fortified cells changed.
signal changed

## Where the wall runs: this far out past the cells' border (m), but this
## far off a built road's middle where one runs by it (INSET: so the road
## stays outside); its corners rounded to ROUND, the hollows where cells
## meet to HOLLOW; and this far round a building's footprint.
const BORDER_OUT := 0.3
const INSET := 0.95
const ROUND := 1.4
const HOLLOW := 1.0
const ROOM := 0.45
## A stake every SPACING (m), each up to JITTER (of it) off; one standing
## this close to a wall laid anew stays.
const SPACING := 0.21
const JITTER := 0.22
const KEEP := 0.2
## A stake: how high over the ground (m, range), its radius (range), how
## deep it goes in, its lean (radians); this share of them have their point
## broken off.
const STAKE_H := Vector2(1.12, 1.5)
const STAKE_R := Vector2(0.085, 0.115)
const STAKE_DEEP := 0.12
const LEAN := 0.065
const BROKEN := 0.13
## A gate: its width between the posts, the posts' height and radius, the
## lintel's height and radius.
const GATE_W := 1.8
const GATE_H := 1.9
const GATE_R := 0.13
const LINTEL_H := 1.72
const LINTEL_R := 0.075
## A gate's way is to be open ground this far out on either side (m); a
## road ending within END_REACH of the wall gets a gate there.
const GATE_OUT := 1.8
const END_REACH := 2.5
## Gates at least this far apart along the wall (m): a way out nearer
## another shares it.
const GATE_APART := 5.0
## Battens on the inside: their heights (m), radius, and how many stakes
## each spans (range).
const BATTENS := [0.36, 1.0]
const BATTEN_R := 0.042
const BATTEN_SPAN := Vector2i(5, 9)
## Building: metres of wall a second (each way from the gate); seconds a
## stake takes to rise or sink.
const PACE := 1.5
const RISE := 0.55
## A stake blocks walkers once this far up (share).
const BLOCK := 0.5
## Walk grids are told of stakes gone up / down at most this often (s).
const TELL_EVERY := 0.4
## Plants this close to a stake going up are cleared: trees, bushes and
## rocks; tall grass.
const CLEAR_PROPS := 0.8
const CLEAR_GRASS := 0.3
## The wood: a weathered brown, a touch lighter than the field fences' and
## kept calm (picked from trial renders: the darker, wider-ranged first look
## was too contrasty on the pale ground).
const WOOD := Color(0.27, 0.21, 0.165)
## Each stake's wood a shade lighter or darker (range, on WOOD).
const SHADE := Vector2(0.9, 1.06)
## The wall line is walked at this step (m) to place stakes and find them;
## every STRIDE-th point is looked up first.
const DS := 0.05
const STRIDE := 4
## The meshes are made at these sizes (stakes scaled to theirs).
const MESH_H := 1.3
const MESH_R := 0.1

enum Kind { POINT, BROKEN, POST, BEAM }

static var _wood: ShaderMaterial


class Stake:
	var p: Vector2
	## How far up (0..1).
	var h := 0.0
	## The clock time it starts going up (INF: up already, or sinking).
	var at := INF
	## Sinking (no longer on the wall).
	var down := false
	## A gate post.
	var gate := false
	## Into the enclosure (the battens' side).
	var inward := Vector2.ZERO
	var kind := Kind.POINT
	var slot := -1
	## Indices into _beams of the battens / lintel resting on it.
	var beams: Array[int] = []


var _gen: LandGenerator
var _village: Village
## Fortified cells: id -> true.
var _cells: Dictionary = {}
## The wall: loops of stakes, each in order round it (gate posts included).
var _loops: Array = []
## Stakes sinking.
var _falling: Array[Stake] = []
## Stakes rising or sinking now.
var _moving: Array[Stake] = []
## Battens and lintels: [Stake a, Stake b, height, radius, slot].
var _beams: Array = []
var _layers: Array[MultiMeshInstance3D] = []
var _clock := 0.0
## Stakes started since plants were last cleared; walk-grid area to tell.
var _started := PackedVector2Array()
var _dirty := Rect2()
var _has_dirty := false
var _tell_in := 0.0
## Stakes up by 1 m cells (prepare_lookup): Vector2i -> PackedVector2Array.
var _hash := {}


func setup(gen: LandGenerator, village: Village) -> void:
	_gen = gen
	_village = village
	if _layers.is_empty():
		for k in [Kind.POINT, Kind.BROKEN, Kind.POST, Kind.BEAM]:
			_layers.append(_layer(Kind.keys()[k], _mesh(k)))
	_cells.clear()
	_loops.clear()
	_falling.clear()
	_moving.clear()
	_beams.clear()
	_started = PackedVector2Array()
	_has_dirty = false
	_rebuild_instances()


func has_cell(id: int) -> bool:
	return _cells.has(id)


func cells() -> Array:
	return _cells.keys()


## The wall runs by cell `id` (it or a neighbour is fortified): a building
## or site there may stand in its way.
func touches(id: int) -> bool:
	if _cells.is_empty() or id < 0:
		return false
	if _cells.has(id):
		return true
	for nb in _gen.cells[id].neighbors:
		if _cells.has(nb):
			return true
	return false


func add_cell(id: int) -> void:
	add_cells([id])


## Several cells fortified at once (one wall laid): e.g. a hamlet's, walled
## from the start (Land, then finish_now).
func add_cells(ids: Array) -> void:
	var added := false
	for id: int in ids:
		if not _cells.has(id):
			_cells[id] = true
			added = true
	if added:
		relayout()
		changed.emit()


func remove_cell(id: int) -> void:
	if not _cells.erase(id):
		return
	relayout()
	changed.emit()


## Every stake up at once (a wall standing from the start; dev renders):
## the plants on its line cleared, walkers told.
func finish_now() -> void:
	var rising := PackedVector2Array()
	var box := Rect2()
	var any := false
	for loop: Array in _loops:
		for s: Stake in loop:
			if s.h < 1.0:
				rising.append(s.p)
			s.h = 1.0
			s.at = INF
			box = box.expand(s.p) if any else Rect2(s.p, Vector2.ZERO)
			any = true
	for s in _falling:
		s.h = 0.0
		box = box.expand(s.p) if any else Rect2(s.p, Vector2.ZERO)
		any = true
	_falling.clear()
	_moving.clear()
	_rebuild_instances()
	if not rising.is_empty():
		stakes_started.emit(rising)
	if any:
		_tell(box.grow(1.0))


## The wall lines it would run along with cell `id` added (`add`) or taken
## out: closed polylines (the ring's preview).
func preview_lines(id: int, add: bool) -> Array[PackedVector2Array]:
	var was := _cells.duplicate()
	if add:
		_cells[id] = true
	else:
		_cells.erase(id)
	var out: Array[PackedVector2Array] = []
	var near := _box(_gen.cells[id].outline).grow(INSET + 1.0)
	for w: Array in _wall_lines():
		if near.intersects(_box(w[0])): # (not another wall elsewhere)
			out.append(w[0])
	_cells = was
	return out


## Dev: the loops, their stakes, gates and gaps.
func debug_print() -> void:
	for loop: Array in _loops:
		var gates := 0
		var gaps := 0
		var n := loop.size()
		for i in n:
			var a: Stake = loop[i]
			var b: Stake = loop[(i + 1) % n]
			if a.gate and b.gate:
				gates += 1
			elif a.p.distance_to(b.p) > SPACING * 2.6:
				gaps += 1
				print("  gap %s -> %s (%.1f m)" % [a.p, b.p, a.p.distance_to(b.p)])
		print("PALISADE loop: %d stakes, %d gates, %d gaps" % [n, gates, gaps])


## Looks up the stakes up (near_wall) from now; the box they stand in
## (empty: none).
func prepare_lookup() -> Rect2:
	_hash.clear()
	var box := Rect2()
	var first := true
	for loop: Array in _loops:
		for s: Stake in loop:
			if s.h <= 0.0:
				continue
			var c := Vector2i(s.p.floor())
			if not _hash.has(c):
				_hash[c] = PackedVector2Array()
			_hash[c].append(s.p) # (not through `as`: that appends to a copy)
			box = Rect2(s.p, Vector2.ZERO) if first else box.expand(s.p)
			first = false
	return box.grow(1.0) if not first else Rect2()


## A stake up (as of prepare_lookup) stands within `reach` of p.
func near_wall(p: Vector2, reach: float) -> bool:
	var c := Vector2i(p.floor())
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var pts: Variant = _hash.get(c + Vector2i(dx, dy))
			if pts == null:
				continue
			for q: Vector2 in pts:
				if q.distance_squared_to(p) < reach * reach:
					return true
	return false


## Segments (pairs of points) of wall standing in `area` that walkers can't
## pass: between neighbouring stakes up (not across a gate or a gap); a
## stake on its own, as a pair of itself.
func blocking_in(area: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var far := SPACING * 2.6
	for loop: Array in _loops:
		var n := loop.size()
		for i in n:
			var s: Stake = loop[i]
			if s.h < BLOCK or not area.has_point(s.p):
				continue
			var t: Stake = loop[(i + 1) % n]
			if t.h >= BLOCK and s.p.distance_to(t.p) < far:
				out.append(s.p)
				out.append(t.p)
			else:
				out.append(s.p)
				out.append(s.p)
	return out


# ---------------------------------------------------------------------------
# The wall's line
# ---------------------------------------------------------------------------

## Lays the wall anew round the fortified cells: stakes still on its line
## stay, new ones are put in order to go up from the gate, the rest sink.
func relayout() -> void:
	if _gen == null:
		return
	if _cells.is_empty() and _loops.is_empty():
		return
	var old: Array[Stake] = []
	for loop: Array in _loops:
		for s: Stake in loop:
			old.append(s)
	var claimed := {}
	var loops: Array = []
	for w: Array in _wall_lines():
		var loop := _lay(w[0], w[1], w[2], w[3], old, claimed)
		if not loop.is_empty():
			loops.append(loop)
	for s in old:
		if not claimed.has(s):
			s.down = true
			s.at = INF
			_falling.append(s)
			if not _moving.has(s):
				_moving.append(s)
	_loops = loops
	_rebuild_instances()


## What the wall runs round: [region, outer, road ends, inner roads] each -
## the polygon whose edge it follows, the enclosure inside it (`outer`) or
## outside it (round a cell left out); for its gates, where roads inside the
## wall end at it and those roads (road graph edge -> true).
## The line: BORDER_OUT past the fortified cells' border, the hollows where
## cells meet rounded (HOLLOW); INSET off every built road but those inside
## (between two fortified cells); the corners rounded (ROUND).
func _wall_lines() -> Array:
	var out: Array = []
	if _cells.is_empty():
		return out
	var cell_cw := Geometry2D.is_polygon_clockwise(_gen.cells[_cells.keys()[0]].outline)
	var raws := _border_loops()
	var inner := _inner_roads()
	var roads := _road_bands(inner)
	var ends := _road_ends(inner, raws)
	for raw in raws:
		var outer := Geometry2D.is_polygon_clockwise(raw) == cell_cw
		var regions: Array[PackedVector2Array] = []
		if outer:
			regions = _offset(_offset(_offset([raw], BORDER_OUT), HOLLOW), -HOLLOW)
			regions = _cut(regions, roads, false)
			regions = _offset(_offset(regions, -ROUND), ROUND)
		else:
			# Round a cell left out: the same, from its side (it shrinks
			# where the enclosure grows).
			var hole := raw.duplicate()
			hole.reverse()
			regions = _offset(_offset(_offset([hole], -BORDER_OUT), -HOLLOW), HOLLOW)
			regions = _cut(regions, roads, true)
			regions = _offset(_offset(regions, ROUND), -ROUND)
		for region in regions:
			region = _round_buildings(region, outer)
			if region.size() >= 3:
				out.append([region, outer, ends, inner])
	return out


## Each polygon grown by `d` (shrunk if negative), round; outer shapes only.
static func _offset(polys: Array[PackedVector2Array], d: float) -> Array[PackedVector2Array]:
	if is_zero_approx(d):
		return polys
	var out: Array[PackedVector2Array] = []
	for poly in polys:
		for r in Geometry2D.offset_polygon(poly, d, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(r):
				out.append(r)
	return out


## The regions with the road bands cut out (`add`: taken in); outer shapes
## only.
static func _cut(regions: Array[PackedVector2Array], bands: Array[PackedVector2Array], add: bool) -> Array[PackedVector2Array]:
	for band in bands:
		var bb := _box(band)
		var next: Array[PackedVector2Array] = []
		for region in regions:
			if not bb.intersects(_box(region)) or Geometry2D.intersect_polygons(region, band).is_empty():
				next.append(region)
				continue
			var res := Geometry2D.merge_polygons(region, band) if add else Geometry2D.clip_polygons(region, band)
			for r in res:
				if not Geometry2D.is_polygon_clockwise(r):
					next.append(r)
		regions = next
	return regions


## The built roads inside the wall: on the border between two fortified
## cells (road graph edge -> true).
func _inner_roads() -> Dictionary:
	var shared := {}
	for id: int in _cells:
		var c := _gen.cells[id]
		var labels := c.outline_labels
		var n := labels.size()
		for k in n:
			var nb := labels[k]
			if nb < 0 or not _cells.has(nb) or labels[(k - 1 + n) % n] == nb:
				continue # (not the start of a border with a fortified cell)
			var j := k
			var steps := 0
			while labels[j] == nb and steps <= n:
				j = (j + 1) % n
				steps += 1
			shared[_pair(c.outline[k], c.outline[j])] = true
	var out := {}
	for e: int in _gen.roads:
		if shared.has(_pair(_gen.road_nodes[_gen.road_edge_a[e]], _gen.road_nodes[_gen.road_edge_b[e]])):
			out[e] = true
	return out


## The bands the wall keeps out of: INSET either side of each built road
## by the fortified cells but those inside the wall.
func _road_bands(inner: Dictionary) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if _gen.roads.is_empty():
		return out
	var box := Rect2()
	var first := true
	for id: int in _cells:
		var b := _box(_gen.cells[id].outline)
		box = b if first else box.merge(b)
		first = false
	box = box.grow(INSET + BORDER_OUT + 1.0)
	for e: int in _gen.roads:
		var line: PackedVector2Array = _gen.road_edge_line[e]
		if inner.has(e) or line.size() < 2 or not box.intersects(_box(line)):
			continue
		for r in Geometry2D.offset_polyline(line, INSET, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			if not Geometry2D.is_polygon_clockwise(r):
				out.append(r)
	return out


## Where roads meet the wall: the ends of those inside it on the fortified
## cells' outer border, and the dead ends of those coming up to it from
## outside within END_REACH of that border (e.g. the old road to a hamlet).
func _road_ends(inner: Dictionary, raws: Array[PackedVector2Array]) -> PackedVector2Array:
	var on := {}
	for raw in raws:
		for q in raw:
			on[_key(q)] = true
	var degree := {} # (road node -> built roads at it)
	for e: int in _gen.roads:
		for node: int in [_gen.road_edge_a[e], _gen.road_edge_b[e]]:
			degree[node] = int(degree.get(node, 0)) + 1
	var out := PackedVector2Array()
	for e: int in _gen.roads:
		for node: int in [_gen.road_edge_a[e], _gen.road_edge_b[e]]:
			var p := _gen.road_nodes[node]
			if out.has(p):
				continue
			if inner.has(e) and on.has(_key(p)):
				out.append(p)
			elif not inner.has(e) and degree[node] == 1 and _near_border(p, raws, END_REACH):
				out.append(p)
	return out


## Whether `p` is within `reach` of the border loops.
static func _near_border(p: Vector2, raws: Array[PackedVector2Array], reach: float) -> bool:
	for raw in raws:
		var n := raw.size()
		for k in n:
			var q := Geometry2D.get_closest_point_to_segment(p, raw[k], raw[(k + 1) % n])
			if q.distance_to(p) < reach:
				return true
	return false


## A border between two points, the same whichever way round.
static func _pair(a: Vector2, b: Vector2) -> Vector4i:
	var ka := _key(a)
	var kb := _key(b)
	if kb < ka:
		var t := ka
		ka = kb
		kb = t
	return Vector4i(ka.x, ka.y, kb.x, kb.y)


## The fortified cells' outer border: closed loops of the outline segments
## that face a cell not fortified (or the map's edge).
func _border_loops() -> Array[PackedVector2Array]:
	var next := {}
	for id: int in _cells:
		var c := _gen.cells[id]
		var n := c.outline.size()
		for k in n:
			var nb := c.outline_labels[k]
			if nb >= 0 and _cells.has(nb):
				continue
			var key := _key(c.outline[k])
			if not next.has(key):
				next[key] = []
			(next[key] as Array).append(c.outline[(k + 1) % n])
	var out: Array[PackedVector2Array] = []
	var points := {}
	for id: int in _cells:
		for q in _gen.cells[id].outline:
			points[_key(q)] = q
	while not next.is_empty():
		var start: Vector2i = next.keys()[0]
		var loop := PackedVector2Array()
		var key := start
		var guard := 0
		while next.has(key) and guard < 100000:
			guard += 1
			loop.append(points.get(key, Vector2(key) / 50.0))
			var outs: Array = next[key]
			var to: Vector2 = outs.pop_back()
			if outs.is_empty():
				next.erase(key)
			key = _key(to)
			if key == start:
				break
		if loop.size() >= 3:
			out.append(loop)
	return out


static func _key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 50.0), roundi(p.y * 50.0))


## The region with the buildings and sites in the wall's way taken in
## (those of the fortified cells) or left out (a neighbour's): the wall
## goes round them, ROOM off. `outer`: the enclosure is inside the region.
func _round_buildings(region: PackedVector2Array, outer: bool) -> PackedVector2Array:
	if _village == null:
		return region
	var box := _box(region).grow(ROOM + 1.0)
	var feet: Array = []
	for b in _village.buildings + _village.hamlet_buildings:
		feet.append([b.footprint, _cells.has(b.cell_id)])
	for fp in _village.site_shapes():
		if not fp.is_empty():
			feet.append([fp, _cells.has(_gen.cell_at(fp[0]))])
	for f: Array in feet:
		var fp: PackedVector2Array = f[0]
		if fp.size() < 3 or not box.intersects(_box(fp)):
			continue
		if Geometry2D.is_polygon_clockwise(fp):
			fp = fp.duplicate()
			fp.reverse()
		var grown := Geometry2D.offset_polygon(fp, ROOM, Geometry2D.JOIN_ROUND)
		if grown.is_empty():
			continue
		var g: PackedVector2Array = grown[0]
		if Geometry2D.intersect_polygons(region, g).is_empty():
			continue
		var take_in: bool = f[1] == outer
		var res := Geometry2D.merge_polygons(region, g) if take_in else Geometry2D.clip_polygons(region, g)
		var best := PackedVector2Array()
		var best_a := 0.0
		for r in res:
			if Geometry2D.is_polygon_clockwise(r):
				continue
			var a := absf(LandGenerator.polygon_area(r))
			if a > best_a:
				best_a = a
				best = r
		if best.size() >= 3:
			region = best
	return region


static func _box(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


# ---------------------------------------------------------------------------
# Stakes along a line
# ---------------------------------------------------------------------------

## One loop of the wall round `region` (the enclosure inside it if
## `outer`, else outside it): the old stakes on its line kept
## (claimed), gates where roads inside it (`inner`) cross it or end at it
## (`ends`), new stakes between, set to go up from the first gate both ways
## round. In order round the line.
func _lay(region: PackedVector2Array, outer: bool, ends: PackedVector2Array, inner: Dictionary,
		old: Array[Stake], claimed: Dictionary) -> Array:
	var pts := _walk(region)
	var m := pts.size()
	if m * DS < SPACING * 8.0:
		return []
	var total := m * DS
	var grid := {}
	for i in range(0, m, STRIDE):
		var k := Vector2i((pts[i] / 0.5).floor())
		if not grid.has(k):
			grid[k] = PackedInt32Array()
		grid[k].append(i) # (not through `as`: that appends to a copy)
	var gates := _gates(pts, region, outer, grid, ends, inner)
	var items: Array = [] # [t, Stake, gate side: 0 none, 1 first post, 2 second]
	# Gate posts: an old one by it stays.
	for g: float in gates:
		for side in 2:
			var t := fposmod(g + (GATE_W * 0.5 if side == 1 else -GATE_W * 0.5), total)
			var p := pts[int(t / DS) % m]
			var s := _old_near(p, old, claimed, true)
			if s == null:
				s = _new_stake(p, true)
			items.append([t, s, side + 1])
	# Old stakes on the line, but in a gate or the water.
	for s in old:
		if claimed.has(s) or s.gate:
			continue
		var hit := _nearest(s.p, pts, grid)
		if hit.y > KEEP or _in_gate(hit.x * DS, gates, total) or _wet(s.p):
			continue
		claimed[s] = true
		items.append([hit.x * DS, s, 0])
	items.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# New stakes between, at even steps (a little off), not in the water.
	var loop: Array = []
	var fresh: Array = [] # [t, Stake]
	var n := items.size()
	for i in n:
		var it: Array = items[i]
		var s: Stake = it[1]
		loop.append(s)
		if s.h <= 0.0 and s.at == INF and not s.down:
			fresh.append([it[0], s])
		if int(it[2]) == 1:
			continue # (the gate's opening)
		var t0: float = it[0]
		var t1: float = (items[(i + 1) % n] as Array)[0]
		if i + 1 >= n:
			t1 += total
		var gap := t1 - t0
		var count := roundi(gap / SPACING) - 1
		for j in count:
			var t := t0 + gap * (j + 1) / (count + 1)
			var p0 := pts[int(fposmod(t, total) / DS) % m]
			t += (_rand(p0, 21.0) - 0.5) * 2.0 * JITTER * SPACING
			var p := pts[int(fposmod(t, total) / DS) % m]
			if _wet(p):
				continue
			var ns := _new_stake(p, false)
			loop.append(ns)
			fresh.append([fposmod(t, total), ns])
	# Into the enclosure, for each stake (battens go on that side).
	var cnt := loop.size()
	for i in cnt:
		var s: Stake = loop[i]
		var d := ((loop[(i + 1) % cnt] as Stake).p - (loop[(i - 1 + cnt) % cnt] as Stake).p).normalized()
		var side := Vector2(-d.y, d.x)
		var inside := Geometry2D.is_point_in_polygon(s.p + side * 0.3, region) == outer
		s.inward = side if inside else -side
	# Going up: from the first gate both ways round, in order.
	var from: float = gates[0] if not gates.is_empty() else 0.0
	fresh.sort_custom(func(a: Array, b: Array) -> bool:
		return _arc(a[0], from, total) < _arc(b[0], from, total))
	for r in fresh.size():
		var s: Stake = fresh[r][1]
		s.at = _clock + float(r) * SPACING / (2.0 * PACE)
		if not _moving.has(s):
			_moving.append(s)
	return loop


## The line walked at DS steps (closed: the last point's next is the first).
static func _walk(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := line.size()
	var left := 0.0
	for k in n:
		var a := line[k]
		var b := line[(k + 1) % n]
		var l := a.distance_to(b)
		var t := left
		while t < l:
			out.append(a.lerp(b, t / l))
			t += DS
		left = t - l
	return out


## Where on the walked line (index) p is nearest, and how far off: Vector2(i,
## distance); distance INF if not within a cell of the lookup grid (every
## STRIDE-th point of the line, 0.5 m cells), then refined.
static func _nearest(p: Vector2, pts: PackedVector2Array, grid: Dictionary) -> Vector2:
	var c := Vector2i((p / 0.5).floor())
	var best := -1
	var best_d := INF
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ids: Variant = grid.get(c + Vector2i(dx, dy))
			if ids == null:
				continue
			for i: int in ids:
				var d := pts[i].distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = i
	if best < 0:
		return Vector2(0, INF)
	var m := pts.size()
	var mid := best
	for o in range(-STRIDE, STRIDE + 1):
		var i := (mid + o + m) % m
		var d := pts[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return Vector2(best, sqrt(best_d))


## The gates on a line (positions along it, m): where a road inside the
## wall (`inner`) or a footpath out (Village.gate_ways) crosses it, or a
## road ends by it (`ends`); else one, toward the home fire (or the camera,
## round the fire's cell).
func _gates(pts: PackedVector2Array, region: PackedVector2Array, outer: bool, grid: Dictionary,
		ends: PackedVector2Array, inner: Dictionary) -> Array:
	var total := pts.size() * DS
	var out: Array = []
	var box := _box(region).grow(1.0)
	for e: int in inner:
		var road: PackedVector2Array = _gen.road_edge_line[e]
		if road.size() < 2 or not box.intersects(_box(road)):
			continue
		for k in road.size() - 1:
			_cross_gate(road[k], road[k + 1], region, pts, grid, out)
	# A road ending where the wall runs by (none crossing near it).
	for p in ends:
		var best := -1
		var best_d := END_REACH * END_REACH
		for i in range(0, pts.size(), STRIDE):
			var d := pts[i].distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			var t := best * DS
			if not out.any(func(g: float) -> bool: return _arc(g, t, total) < GATE_APART):
				out.append(t)
	# A footpath out (none near: it shares that gate).
	if _village:
		var ways := _village.gate_ways
		for k in range(0, ways.size() - 1, 2):
			if box.intersects(Rect2(ways[k], Vector2.ZERO).expand(ways[k + 1])):
				_cross_gate(ways[k], ways[k + 1], region, pts, grid, out)
	if out.is_empty():
		# Toward the home fire, else the camera; where the ground is open on
		# both sides (no water, no thick forest), if there is such a place.
		var to := Vector2(0.0, 1.0e4)
		if _village and Geometry2D.is_point_in_polygon(_village.fire_pos, region) != outer:
			to = _village.fire_pos
		var best := -1
		var best_d := INF
		var m := pts.size()
		for pass_ in 2:
			for i in range(0, m, 10):
				var d := pts[i].distance_squared_to(to)
				if d >= best_d:
					continue
				if pass_ == 0:
					var along := (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized()
					var side := Vector2(-along.y, along.x)
					if not _open(pts[i] + side * GATE_OUT) or not _open(pts[i] - side * GATE_OUT):
						continue
				best_d = d
				best = i
			if best >= 0:
				break
		out.append(maxi(best, 0) * DS)
	return out


## A gate where the way from `a` to `b` crosses the line round `region`
## (none if it doesn't, or one is near already): into `out`.
func _cross_gate(a: Vector2, b: Vector2, region: PackedVector2Array, pts: PackedVector2Array,
		grid: Dictionary, out: Array) -> void:
	var ia := Geometry2D.is_point_in_polygon(a, region)
	if ia == Geometry2D.is_point_in_polygon(b, region):
		return
	for i in 10: # (the crossing, by halves)
		var mid := (a + b) * 0.5
		if Geometry2D.is_point_in_polygon(mid, region) == ia:
			a = mid
		else:
			b = mid
	var hit := _nearest((a + b) * 0.5, pts, grid)
	if hit.y < 0.5:
		var t := hit.x * DS
		var total := pts.size() * DS
		if not out.any(func(g: float) -> bool: return _arc(g, t, total) < GATE_APART):
			out.append(t)


## Ground a gate may open onto: dry, not thick forest.
func _open(p: Vector2) -> bool:
	if _gen.is_water(p, 0.09):
		return false
	return not (_gen.biome_at(p).r > 0.45 and _gen.biome2_at(p).r < 0.3)


static func _arc(a: float, b: float, total: float) -> float:
	var d := absf(a - b)
	return minf(d, total - d)


static func _in_gate(t: float, gates: Array, total: float) -> bool:
	for g: float in gates:
		if _arc(t, g, total) < GATE_W * 0.5 + SPACING * 0.5:
			return true
	return false


func _wet(p: Vector2) -> bool:
	return _gen.is_water(p, 0.09)


func _old_near(p: Vector2, old: Array[Stake], claimed: Dictionary, gate: bool) -> Stake:
	for s in old:
		if s.gate == gate and not claimed.has(s) and s.p.distance_to(p) < KEEP:
			claimed[s] = true
			return s
	return null


func _new_stake(p: Vector2, gate: bool) -> Stake:
	var s := Stake.new()
	s.p = p
	s.gate = gate
	s.kind = Kind.POST if gate else (Kind.BROKEN if _rand(p, 5.0) < BROKEN else Kind.POINT)
	return s


# ---------------------------------------------------------------------------
# Going up / coming down
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	if not _moving.is_empty():
		var beams := {}
		var gone := false
		for i in range(_moving.size() - 1, -1, -1):
			var s: Stake = _moving[i]
			var was := s.h
			if s.down:
				s.h = maxf(s.h - delta / RISE, 0.0)
			elif _clock >= s.at:
				if was <= 0.0:
					_started.append(s.p)
				s.h = minf(s.h + delta / RISE, 1.0)
			else:
				continue
			if (was >= BLOCK) != (s.h >= BLOCK):
				_tell(Rect2(s.p, Vector2.ZERO))
			_place(s)
			for b in s.beams:
				beams[b] = true
			if s.down and s.h <= 0.0:
				_falling.erase(s)
				gone = true
			if s.h >= 1.0 or s.h <= 0.0:
				s.at = INF
				_moving.remove_at(i)
		for b: int in beams:
			_place_beam(b)
		if gone and _moving.all(func(s: Stake) -> bool: return not s.down):
			_rebuild_instances() # (the sunk ones out)
	if _started.size() >= 8 or (not _started.is_empty() and _moving.is_empty()):
		stakes_started.emit(_started)
		_started = PackedVector2Array()
	_tell_in -= delta
	if _has_dirty and _tell_in <= 0.0:
		_tell_in = TELL_EVERY
		_has_dirty = false
		if _village:
			_village.fence_moved.emit(_dirty.grow(1.0))


## Walk grids are to hear of this area (stakes up or down there).
func _tell(r: Rect2) -> void:
	_dirty = _dirty.merge(r) if _has_dirty else r
	_has_dirty = true


# ---------------------------------------------------------------------------
# Drawn
# ---------------------------------------------------------------------------

func _layer(n: String, mesh: Mesh) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mmi.multimesh = mm
	add_child(mmi)
	return mmi


## Every stake and beam put into its layer anew.
func _rebuild_instances() -> void:
	if _layers.is_empty():
		return
	var counts := [0, 0, 0, 0]
	var all: Array[Stake] = []
	for loop: Array in _loops:
		for s: Stake in loop:
			all.append(s)
	all.append_array(_falling)
	for s in all:
		s.slot = counts[s.kind]
		counts[s.kind] += 1
		s.beams.clear()
	# Battens on the inside, a few stakes long, where the stakes stand
	# close; a lintel over each gate.
	_beams.clear()
	for loop: Array in _loops:
		var n := loop.size()
		var i := 0
		while i < n:
			var s: Stake = loop[i]
			if s.gate:
				var t: Stake = loop[(i + 1) % n]
				if t.gate and s.p.distance_to(t.p) < GATE_W * 1.5:
					_add_beam(s, t, LINTEL_H, LINTEL_R)
				i += 1
				continue
			var span := BATTEN_SPAN.x + int(_rand(s.p, 31.0) * (BATTEN_SPAN.y - BATTEN_SPAN.x + 1))
			var j := i
			while j - i < span and j + 1 < n + i:
				var a: Stake = loop[j % n]
				var b: Stake = loop[(j + 1) % n]
				if b.gate or a.p.distance_to(b.p) > SPACING * 2.0:
					break
				j += 1
			if j - i >= 3:
				var e: Stake = loop[j % n]
				for hgt: float in BATTENS:
					_add_beam(s, e, hgt + (_rand(s.p, hgt * 7.0) - 0.5) * 0.12, BATTEN_R)
			i = maxi(j, i + 1)
	counts[Kind.BEAM] = _beams.size()
	for k in _layers.size():
		_layers[k].multimesh.instance_count = counts[k]
	for s in all:
		_place(s)
		_layers[s.kind].multimesh.set_instance_color(s.slot, _shade(s.p, 1.0))
	for b in _beams.size():
		_place_beam(b)
		_layers[Kind.BEAM].multimesh.set_instance_color(b, _shade((_beams[b][0] as Stake).p, 3.0))


func _add_beam(a: Stake, b: Stake, hgt: float, r: float) -> void:
	var k := _beams.size()
	_beams.append([a, b, hgt, r])
	a.beams.append(k)
	b.beams.append(k)


## A stake: risen as far as it is up; its own height, thickness, lean.
func _place(s: Stake) -> void:
	var mm := _layers[s.kind].multimesh
	if s.slot < 0 or s.slot >= mm.instance_count:
		return
	var at := _ground(s.p)
	if s.h <= 0.0:
		mm.set_instance_transform(s.slot, Transform3D(Basis.from_scale(Vector3.ZERO), at))
		return
	var hgt := _height(s)
	var thick := (GATE_R if s.gate else lerpf(STAKE_R.x, STAKE_R.y, _rand(s.p, 2.0))) / MESH_R
	var lean := 0.0 if s.gate else LEAN
	var bs := Basis(Vector3.UP, _rand(s.p, 4.0) * TAU) \
		* Basis(Vector3.RIGHT, (_rand(s.p, 6.0) - 0.5) * 2.0 * lean)
	at.y -= (1.0 - smoothstep(0.0, 1.0, s.h)) * (hgt + STAKE_DEEP)
	mm.set_instance_transform(s.slot, Transform3D(bs * Basis.from_scale(Vector3(thick, hgt / MESH_H, thick)), at))


func _height(s: Stake) -> float:
	if s.gate:
		return GATE_H
	return lerpf(STAKE_H.x, STAKE_H.y, _rand(s.p, 1.0))


## A batten or lintel: from its first stake to its last, on the inside (a
## lintel: over the gate), going up with the later of them.
func _place_beam(k: int) -> void:
	var mm := _layers[Kind.BEAM].multimesh
	if k >= mm.instance_count:
		return
	var it: Array = _beams[k]
	var a: Stake = it[0]
	var b: Stake = it[1]
	var hgt: float = it[2]
	var r: float = it[3]
	var up := minf(a.h, b.h)
	if up <= 0.0:
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), _ground(a.p)))
		return
	var lintel := a.gate and b.gate
	var off := Vector2.ZERO if lintel else (a.inward + b.inward).normalized() * (MESH_R + r)
	var ext := (b.p - a.p).normalized() * (0.16 if lintel else 0.04)
	var pa := _ground(a.p + off - ext)
	var pb := _ground(b.p + off + ext)
	var sink := (1.0 - smoothstep(0.0, 1.0, up)) * (hgt + 0.3)
	pa.y += hgt - sink
	pb.y += hgt - sink + (_rand(a.p, 41.0) - 0.5) * 0.08
	var d := pb - pa
	var side := Vector3(d.z, 0.0, -d.x).normalized()
	var sc := r / BATTEN_R
	mm.set_instance_transform(k, Transform3D(Basis(d, Vector3.UP * sc, side * sc), pa))


## The shade of the wood at p (an instance color on WOOD).
static func _shade(p: Vector2, salt: float) -> Color:
	var v := lerpf(SHADE.x, SHADE.y, _rand(p, 11.0 + salt))
	return Color(v, v * lerpf(0.97, 1.0, _rand(p, 13.0 + salt)), v * lerpf(0.94, 1.0, _rand(p, 17.0 + salt)), 1.0)


## A steady random 0..1 for the place p (and `salt`, for another).
static func _rand(p: Vector2, salt: float) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233 + salt * 37.719) * 43758.5453, 1.0)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, _gen.surface_at(p), p.y)


## The meshes: a stake MESH_H high, MESH_R thick, its top cut to a point
## (POINT) or broken off aslant (BROKEN); a gate post with a flat, chamfered
## top (POST); a batten 1 m long along +X, BATTEN_R thick (BEAM).
static func _mesh(kind: int) -> Mesh:
	var b := BuildingGen._B.new()
	var mt := BuildingGen.Mat.TIMBER
	match kind:
		Kind.POINT:
			var top := MESH_H - 0.17
			b.beam(Vector3(0, -STAKE_DEEP, 0), Vector3(0, top, 0), MESH_R, 5, mt)
			b.frustum(Vector3(0, top, 0), MESH_R, 0.008, 0.17, 5, mt)
		Kind.BROKEN:
			var top := MESH_H - 0.2
			b.beam(Vector3(0, -STAKE_DEEP, 0), Vector3(0, top, 0), MESH_R, 5, mt)
			b.frustum(Vector3(0, top, 0), MESH_R, MESH_R * 0.45, 0.06, 5, mt)
			b.beam(Vector3(0.02, top + 0.04, 0), Vector3(0.035, top + 0.1, 0.01), MESH_R * 0.35, 4, mt)
		Kind.POST:
			b.beam(Vector3(0, -STAKE_DEEP, 0), Vector3(0, MESH_H - 0.05, 0), MESH_R, 6, mt)
			b.frustum(Vector3(0, MESH_H - 0.05, 0), MESH_R, MESH_R * 0.7, 0.05, 6, mt)
		Kind.BEAM:
			b.beam(Vector3(0, 0, 0), Vector3(1, 0, 0), BATTEN_R, 4, mt)
	return b.commit(_material())


## The road wood's material (world units, no outline, light wrapped round)
## in WOOD.
static func _material() -> ShaderMaterial:
	if _wood == null:
		_wood = RoadBoards._material().duplicate() as ShaderMaterial
		_wood.set_shader_parameter("timber", WOOD)
	return _wood
