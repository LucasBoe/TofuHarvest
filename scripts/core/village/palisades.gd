class_name Palisades
extends Node3D
## Palisades round whole cells. The lord orders one for a cell in the
## building ring (Zones), and a wall of sharpened stakes goes up round it. Cells side by side make one enclosure: the wall runs round the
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
## camera, round the fire's own cell). A gate that would open onto an old
## wall's stones or a building moves to where one gets through (_through).
## And a small gate (a wicket) on every side of a walled cell that has no
## gate, so that nobody walks all the way round (_wickets).
##
## Besides the lord's (Zones), Land walls the neighbouring
## town's cells from the start (Village.hamlet_walled, Jon's village).
##
## Building: a settlement's wall is planned here (Stake.plan) and put up by
## its carpenter, who walks the line with the wood the helpers brought
## (WallWorks, a site of its Construction: set_stake, mend_stake). Nobody's
## wall (a neighbouring town's) goes up by itself from the gate both ways
## round, one by one, at PACE. The plants on its line go as it reaches them
## (stakes_started). A wall laid anew (a cell added or dropped, a road, a
## building) keeps the stakes still on its line; the rest stay up till the
## new line stands (_leaving), then sink back into the ground.
##
## Rough, hand-cut: no two stakes alike in height, thickness, lean or shade,
## the odd point broken off; battens lashed on the inside; a gate is two
## taller posts under a lintel, a wicket two lower, thinner ones under a
## lighter one, a little crooked.
##
## Stakes up blocks walkers (WalkPaths, through Village.palisades): in and
## out by the gates. (The flying monsters don't heed it; beasts on foot find
## the gates shut, and some butt the stakes down: butt.) A wicket is a gate
## to them all, but one person wide: the people's walk grids get a way
## through it whatever their step (wicket_ways), the carts' keep it shut.

## A cell's wall may be of stone instead (the user, 2026-12-27: "give the mason
## the stone walls"; is_stone, Stake.stone): the same line, gates and wickets,
## a dry stone wall piece by piece where the stakes would be, laid by the mason
## and paid in stone. It stands far more (STONE_HEALTH). Ordered round a cell
## with a palisade, that one stays up till the stone stands.
## It is a ring of its own (the user, 2026-12-29: "they should NOT merge with
## them but separate from the other cells"): cells with stone side by side make
## one, all round them, toward the palisaded cells by them too. The palisade
## keeps its ring and leaves out what the stone stands on (_mask): inside it a
## stone ring stands free, at its edge the stakes end against the stone.
## It is twice as high as it first was (the user, 2026-12-30:
## "make them 2x as high"), but the player's own is cut down to half that where
## it runs along the front of its cells, so that one sees in (_cut_front): the
## pieces sink, their caps stay on top; as the camera turns, the front moves.

## Stakes started going up here (map positions): Land clears the plants.
signal stakes_started(points: PackedVector2Array)
## The fortified cells changed.
signal changed
## The wall was laid anew: stakes to set (Stake.plan) may have come or gone.
## `reused`: so many standing ones come free for it (their wood goes again).
signal laid(reused: int, reused_stone: int)

## Where the wall runs: this far out past the cells' border (m), but this
## far off a built road's middle where one runs by it (INSET: so the road
## stays outside); its corners rounded to ROUND, the hollows where cells
## meet to HOLLOW; and this far round a building's footprint.
const BORDER_OUT := 0.3
const INSET := 0.95
const ROUND := 1.4
const HOLLOW := 1.0
const ROOM := 0.45
## ... round the lord's own buildings inside, so that one can walk past them
## (ROOM and this), and so much more before their doors.
const LANE := 0.75
const DOOR_ROOM := 0.7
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
## A small gate (a wicket) on each side of a walled cell without a gate:
## one person wide, lower and lighter than a road gate (the user,
## 2026-12-22: "the palisades def. need small gates at all sides to npcs do
## not have to walk around all the time"). Its posts' width apart, height,
## radius and lean; its lintel's height and radius.
const WICKET_W := 1.2
const WICKET_H := 1.72
const WICKET_R := 0.1
const WICKET_LEAN := 0.03
const WICKET_LINTEL_H := 1.6
const WICKET_LINTEL_R := 0.06
## A side shorter than this (m) gets none, nor one where a gate is this near
## along the wall (m); a side is the wall's run between one walled cell and
## one neighbour, looked at in WICKET_LOOK steps (points of the line), runs
## shorter than WICKET_BLIP left out.
const WICKET_SIDE := 3.0
const WICKET_APART := 4.0
const WICKET_LOOK := 4
const WICKET_BLIP := 1.0
## The way through a wicket the people's walk grids keep open: this far out
## on either side of the wall's line (m).
const WICKET_WAY := 1.0
## A gate's way is to be open ground this far out on either side (m); a
## road ending within END_REACH of the wall gets a gate there.
const GATE_OUT := 1.8
const END_REACH := 2.5
## Gates at least this far apart along the wall (m): a way out nearer
## another shares it.
const GATE_APART := 5.0
## Where a gate may go, looked at in steps of GATE_STEP (m), as far as
## GATE_ROUND round the enclosure: nothing solid in its way, the yard behind
## it, the open land before it (_gate_ground).
const GATE_STEP := 0.4
const GATE_ROUND := 4.0
## People keep this far off what lies about there, off buildings and off the
## stakes (m): WalkPaths' own room and 0.3 more, so that a gap still open
## here is one its grid lets them through, however that lies.
const GATE_ROOM := 0.3
const GATE_HOUSE := 0.5
const GATE_BESIDE := 0.6
## A footpath's gate on blocked ground goes this far along the wall at most (m).
const GATE_MOVE := 8.0
## Stakes of an older line this near one just set go (m).
const REPLACED := 1.0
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

## Beasts butting at it (butt): what one stake stands, and how far from the
## blow the nearest one left is still hit (the hole widens from there).
## (The user, 2026-12-21: half as much again as 12.)
const STAKE_HEALTH := 18.0
const BUTT_REACH := 1.5
## What a piece of a stone wall stands: five of a ram's blows (a stake: one).
const STONE_HEALTH := 90.0
## A piece of it: how high (m, range), how much wider or thinner (range) and
## how far turned out of the line (radians) - never quite flush with the next.
const STONE_H := Vector2(2.0, 2.28)
const STONE_WIDE := Vector2(0.92, 1.08)
const STONE_TURN := 0.09
## Each piece a shade lighter or darker (range).
const STONE_SHADE := Vector2(0.56, 0.78)
## Cut down at the front (_cut_front): to this share of its height. It is the
## front where its outer side looks this much toward the camera (cosine; CUT_KEEP
## less for a piece already down, so that it doesn't waver). A piece's side is
## that of the wall CUT_EVEN pieces to either hand; a stretch shorter than
## CUT_RUN pieces goes with its neighbours, and from high to low it steps down
## over CUT_STEPS to either hand. Sinking or rising takes CUT_TIME (s, real).
const CUT := 0.5
const CUT_FRONT := 0.32
const CUT_KEEP := 0.06
const CUT_EVEN := 8
const CUT_RUN := 12
const CUT_STEPS := 3
const CUT_TIME := 0.35
## Looked at anew once the view has turned this far (radians), else this often (s).
const CUT_TURN := 0.03
const CUT_EVERY := 1.0

## A stone wall's gates (the user, 2026-12-27: "stonewalls need gates"): stone
## piers, a stone arch from one to the other and wooden doors standing open
## into the yard, two in a road's gate, one in a small one. Per size (road,
## small): the piers' height, their width (share of the mesh's), where the arch
## springs, its crown, its top, how deep it is, the doors' height and width.
const ARCH_ROAD := {"w": GATE_W, "pier": 2.42, "wide": 1.4, "spring": 1.4, "crown": 1.86, "top": 2.2, "deep": 0.4, "door": Vector2(0.62, 1.42)}
const ARCH_SMALL := {"w": WICKET_W, "pier": 2.0, "wide": 0.95, "spring": 1.32, "crown": 1.56, "top": 1.8, "deep": 0.32, "door": Vector2(0.72, 1.34)}
## How far the doors stand open (radians, range).
const DOOR_OPEN := Vector2(1.25, 1.6)
## They are so much higher in a wall at its full height (cut down: as above).
const GATE_TALL := 1.3

enum Kind { POINT, BROKEN, POST, BEAM, STONES, STONES_2, PIER, ARCH, ARCH_S, DOOR }

static var _wood: ShaderMaterial


class Stake:
	var p: Vector2
	## How far up (0..1).
	var h := 0.0
	## The clock time it starts going up (INF: up already, or sinking).
	var at := INF
	## Sinking (no longer on the wall).
	var down := false
	## On the line, still to be set by the carpenter of settlement `town`
	## (-1: nobody's wall, it goes up by itself); `gone`: the wall was laid
	## anew without it.
	var plan := false
	var town := -1
	var gone := false
	## Its enclosure (_comp_of), as last laid.
	var comp := -1
	## A gate post; a wicket's (small).
	var gate := false
	var small := false
	## A piece of a stone wall (a gate post: a pier).
	var stone := false
	## The stakes end here, against a stone wall: the next in the loop stands
	## beyond it.
	var cut := false
	## Into the enclosure (the battens' side).
	var inward := Vector2.ZERO
	## A stone wall's piece: the cell it is there for, the way the wall about it
	## looks out, how far it is cut down (0..1) and is to be.
	var cell := -1
	var out := Vector2.ZERO
	var low := 0.0
	var low_to := 0.0
	var kind := Kind.POINT
	var slot := -1
	## Battered (0..1: butt) and the way it gives.
	var hurt := 0.0
	var give := Vector2.ZERO
	## Indices into _beams of the battens / lintel resting on it.
	var beams: Array[int] = []


var _gen: LandGenerator
var _village: Village
## Fortified cells: id -> the settlement that ordered it (Settlement.id; -1:
## it stood from the start - then owner_of says whose it is now).
var _cells: Dictionary = {}
## Those whose wall is of stone (id -> true).
var _stone: Dictionary = {}
## Callable(cell: int, p: Vector2) -> int: whose wall runs by there (-1:
## nobody's who could build). Set by WallWorks.
var owner_of: Callable
## Stakes of an older line, up till the new one of their enclosure stands:
## runs of neighbours (Array[Stake] each).
var _leaving: Array = []
## Stakes still to set, by enclosure (Stake.comp -> count); the cells whose
## wall stands all round (stands_round); cell -> its enclosure.
var _to_set := {}
var _closed := {}
var _comp := {}
## Some stake was struck since WallWorks last looked.
var struck := false
## The wall: loops of stakes, each in order round it (gate posts included).
var _loops: Array = []
## Stakes sinking.
var _falling: Array[Stake] = []
## Stakes rising or sinking now.
var _moving: Array[Stake] = []
## Battens and lintels: [Stake a, Stake b, height, radius, slot].
var _beams: Array = []
## The stone gates: [Stake a, Stake b, slot of its arch, slot of its first door].
var _arches: Array = []
var _layers: Array[MultiMeshInstance3D] = []
var _clock := 0.0
## Stakes started since plants were last cleared; walk-grid area to tell.
var _started := PackedVector2Array()
var _dirty := Rect2()
var _has_dirty := false
var _tell_in := 0.0
## Stakes up by 1 m cells (prepare_lookup): Vector2i -> PackedVector2Array.
var _hash := {}
## Stakes that block by 1 m cells (Vector2i -> Array[Stake]) and the shut
## gates [a, b, ...], for stake_near / bars; made anew once out of date.
var _standing := {}
var _shut := PackedVector2Array()
var _standing_ok := false
## Whether the land is open (no water, thick forest, rock wall) at a step of
## _gate_ground: worked out once.
var _open_at := {}
## While lines are laid (_wall_lines, _lay): it is a stone wall's turn; the
## stone walls' lines walked and their lookup grid ([points, grid] each); and
## which points of the palisade's line now laid one of those stands on.
var _laying_stone := false
var _stone_lines: Array = []
var _off := PackedByteArray()
## Pieces of stone sinking or rising to their Stake.low_to; the view (toward the
## camera) they were last looked at from, and when next.
var _cutting: Array[Stake] = []
var _cut_view := Vector2.ZERO
var _cut_in := 0.0
## This near a stone wall's line (m) the palisade has no stakes.
const BY_STONE := 0.2


## Towns with one gate and no small ones (CraftTown): cell -> where on the line.
var town_gate := {}


## The ground the wall round cell `id` alone would go round.
func region_of(id: int) -> PackedVector2Array:
	var was := _cells
	_cells = {id: -1}
	var out := PackedVector2Array()
	for w: Array in _wall_lines():
		if w[1] and (w[0] as PackedVector2Array).size() > out.size():
			out = w[0]
	_cells = was
	return out


## The gate of a town alone in `region`; INF: none such.
func _town_gate(region: PackedVector2Array) -> Vector2:
	var at := Vector2.INF
	for id: int in _cells if not town_gate.is_empty() else {}:
		if Geometry2D.is_point_in_polygon(_gen.cells[id].centroid, region):
			if not town_gate.has(id):
				return Vector2.INF
			at = town_gate[id]
	return at


func setup(gen: LandGenerator, village: Village) -> void:
	_gen = gen
	_village = village
	if _layers.is_empty():
		for k in Kind.size():
			_layers.append(_layer(Kind.keys()[k], _mesh(k)))
	_cells.clear()
	town_gate.clear()
	_stone.clear()
	_loops.clear()
	_leaving.clear()
	_to_set.clear()
	_closed.clear()
	_comp.clear()
	struck = false
	_open_at.clear()
	_standing_ok = false
	_falling.clear()
	_moving.clear()
	_beams.clear()
	_started = PackedVector2Array()
	_has_dirty = false
	_rebuild_instances()


func has_cell(id: int) -> bool:
	return _cells.has(id)


## The wall round cell `id` is (to be) of stone.
func is_stone(id: int) -> bool:
	return _stone.has(id)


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


func add_cell(id: int, town := -1, stone := false) -> void:
	add_cells([id], town, stone)


## The wall stands all round cell `id`, not only ordered: gates and stakes
## up (an older line counts till the new one stands; a breach beaten in it
## does not).
func stands_round(id: int) -> bool:
	return _closed.has(id)


## The wall by `id` is still being put up.
func being_built(id: int) -> bool:
	return _cells.has(id) and int(_to_set.get(_comp.get(id, -1), 0)) > 0


## Several cells fortified at once (one wall laid): e.g. a hamlet's, walled
## from the start (Land, then finish_now). `town`: whose carpenter builds it
## (`stone`: whose mason; a palisade there gives way to it).
func add_cells(ids: Array, town := -1, stone := false) -> void:
	var added := false
	for id: int in ids:
		if not _cells.has(id):
			_cells[id] = town
			added = true
		if stone and not _stone.has(id):
			_stone[id] = true
			_cells[id] = town
			added = true
	if added:
		relayout()
		changed.emit()


func remove_cell(id: int) -> void:
	if town_gate.has(id):
		return
	if not _cells.erase(id):
		return
	_stone.erase(id)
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
			if s.down:
				continue # (broken: butt)
			if s.h < 1.0:
				rising.append(s.p)
			s.h = 1.0
			s.at = INF
			s.plan = false
			box = box.expand(s.p) if any else Rect2(s.p, Vector2.ZERO)
			any = true
	for run: Array in _leaving:
		_falling.append_array(run)
	_leaving.clear()
	_to_set.clear()
	for id: int in _cells:
		_closed[id] = true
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
	laid.emit(0, 0)


## The wall lines it would run along with cell `id` added (`add`) or taken
## out: polylines, a closed one's first point again at its end (the ring's
## preview). Of the wall it is about only: the stone's (`stone`) or the stakes.
func preview_lines(id: int, add: bool, stone := false) -> Array[PackedVector2Array]:
	var was := _cells.duplicate()
	var was_stone := _stone.duplicate()
	if add:
		_cells[id] = -1
		if stone:
			_stone[id] = true
	else:
		_cells.erase(id)
		_stone.erase(id)
	var out: Array[PackedVector2Array] = []
	var near := _box(_gen.cells[id].outline).grow(INSET + 1.0)
	for w: Array in _wall_lines():
		if w[4] != stone or not near.intersects(_box(w[0])): # (not another wall elsewhere)
			continue
		var pts := _walk(w[0])
		_mask(pts, stone)
		var m := pts.size()
		var from := maxi(_off.find(1), 0)
		var line := PackedVector2Array()
		for k in range(0, m + 10, 10):
			var i := (from + mini(k, m)) % m
			if _off.is_empty() or _off[i] == 0:
				line.append(pts[i])
			elif not line.is_empty():
				out.append(line)
				line = PackedVector2Array()
		if line.size() > 1:
			out.append(line)
	_off = PackedByteArray()
	_cells = was
	_stone = was_stone
	return out


## What ordering cell `id` (`add`, of `stone`; else pulling its wall down)
## would take, [of wood, of stone] each: x the stakes to set beyond those
## planned already, y the standing ones that come free for it.
func preview_work(id: int, add: bool, stone := false) -> Array[Vector2i]:
	var out: Array[Vector2i] = [Vector2i.ZERO, Vector2i.ZERO]
	if _gen == null:
		return out
	var was := _cells.duplicate()
	var was_stone := _stone.duplicate()
	if add:
		_cells[id] = -1
		if stone:
			_stone[id] = true
	else:
		_cells.erase(id)
		_stone.erase(id)
	var old := _old_stakes()
	var claimed := {}
	var planned := {}
	for s in old:
		if s.plan:
			planned[s] = true
	for w: Array in _wall_lines():
		for s: Stake in _lay(w, old, claimed)[1]:
			if not planned.has(s):
				out[int(s.stone)].x += 1
	_cells = was
	_stone = was_stone
	for loop: Array in _loops:
		for s: Stake in loop:
			if not s.plan and not s.down and not claimed.has(s):
				out[int(s.stone)].y += 1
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
	for loop: Array in _lines():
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
	for loop: Array in _lines():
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


## Whether the straight way from `a` to `b` passes the wall's line where it
## stands - by a gate too: for beasts, whom a gate is shut to (miregrub.gd).
func crosses(a: Vector2, b: Vector2) -> bool:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(SPACING * 2.0)
	var lines := _lines()
	for k in lines.size():
		var loop: Array = lines[k]
		var n := loop.size()
		for i in (n if k < _loops.size() else n - 1): # (a run left over: open)
			var s: Stake = loop[i]
			var t: Stake = loop[(i + 1) % n]
			if s.h < BLOCK or t.h < BLOCK or s.cut:
				continue
			if not box.intersects(Rect2(s.p, Vector2.ZERO).expand(t.p).grow(0.01)):
				continue
			if Geometry2D.segment_intersects_segment(a, b, s.p, t.p) != null:
				return true
	return false


# ---------------------------------------------------------------------------
# Beasts at it (the gates are shut to them)
# ---------------------------------------------------------------------------

## The gates standing in `area`: pairs of posts' points.
func gates_in(area: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for loop: Array in _lines():
		var n := loop.size()
		for i in n:
			var s: Stake = loop[i]
			var t: Stake = loop[(i + 1) % n]
			if s.gate and t.gate and s.h >= BLOCK and t.h >= BLOCK and s.p.distance_to(t.p) < GATE_W * 1.5 \
					and (area.has_point(s.p) or area.has_point(t.p)):
				out.append(s.p)
				out.append(t.p)
	return out


## The wickets standing in `area`: pairs of posts' points (in gates_in too).
func wickets_in(area: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for loop: Array in _lines():
		var n := loop.size()
		for i in n:
			var s: Stake = loop[i]
			var t: Stake = loop[(i + 1) % n]
			if s.small and t.small and s.gate and t.gate and s.h >= BLOCK and t.h >= BLOCK \
					and s.p.distance_to(t.p) < GATE_W and (area.has_point(s.p) or area.has_point(t.p)):
				out.append(s.p)
				out.append(t.p)
	return out


## The ways through the wickets in `area`, standing or not: pairs of points
## WICKET_WAY out on either side, across the wall's line at their middle.
func wicket_ways(area: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for loop: Array in _lines():
		var n := loop.size()
		for i in n:
			var s: Stake = loop[i]
			var t: Stake = loop[(i + 1) % n]
			# (A town's only gate too: on a bend its posts stand closer.)
			if s.gate and t.gate and (s.small and t.small and s.p.distance_to(t.p) < GATE_W or _is_town_gate(s.p, t.p)):
				var mid := (s.p + t.p) * 0.5
				if not area.has_point(mid):
					continue
				var d := (t.p - s.p).normalized()
				var across := Vector2(-d.y, d.x) * WICKET_WAY
				out.append(mid - across)
				out.append(mid + across)
	return out


func _is_town_gate(a: Vector2, b: Vector2) -> bool:
	if a.distance_to(b) > GATE_W * 1.5:
		return false
	for id: int in town_gate:
		if ((a + b) * 0.5).distance_to(town_gate[id]) < 1.2:
			return true
	return false


func _look_up() -> void:
	if _standing_ok:
		return
	_standing_ok = true
	_standing.clear()
	for loop: Array in _lines():
		for s: Stake in loop:
			if s.h >= BLOCK and not s.down:
				var c := Vector2i(s.p.floor())
				if not _standing.has(c):
					_standing[c] = []
				(_standing[c] as Array).append(s)
	_shut = gates_in(Rect2(-1e5, -1e5, 2e5, 2e5))


## The nearest stake standing within `reach` of p (no gate post), else null.
func stake_near(p: Vector2, reach: float) -> Stake:
	_look_up()
	var best: Stake = null
	var best_d := reach
	var lo := Vector2i((p - Vector2.ONE * reach).floor())
	var hi := Vector2i((p + Vector2.ONE * reach).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			for s: Stake in _standing.get(Vector2i(x, y), []):
				var d := s.p.distance_to(p)
				if not s.gate and d < best_d:
					best = s
					best_d = d
	return best


## Whether the wall (or a shut gate) stands between a and b.
func bars(a: Vector2, b: Vector2) -> bool:
	_look_up()
	if _standing.is_empty():
		return false
	for i in range(0, _shut.size(), 2):
		if Geometry2D.segment_intersects_segment(a, b, _shut[i], _shut[i + 1]) != null:
			return true
	var n := maxi(1, ceili(a.distance_to(b) / 0.25))
	for i in n + 1:
		if stake_near(a.lerp(b, float(i) / n), 0.35) != null:
			return true
	return false


## A battering ram is at the wall (Rams): where, and the clock time of its
## last blow. Nobody mends stakes near it meanwhile.
const RAM_HOLDS := 8.0
var rammed := Vector2.INF
var rammed_at := -INF


## The wall takes a ram's blow at `at` along `dir`: for JAR s the stakes that
## still stand within JAR_FAR of it lean away and shiver back. Only a picture.
const JAR := 0.9
const JAR_FAR := 2.6
var _jar_at := Vector2.INF
var _jar_dir := Vector2.ZERO
var _jar_t := INF


func jar(at: Vector2, dir: Vector2) -> void:
	if _jar_at.is_finite():
		_jar_t = INF
		_shiver() # (the last one's at rest)
	_jar_at = at
	_jar_dir = dir.normalized()
	_jar_t = 0.0


func _shiver() -> void:
	var over := _jar_t >= JAR
	for row: Array in _standing.values():
		for s: Stake in row:
			if s.p.distance_squared_to(_jar_at) < JAR_FAR * JAR_FAR:
				_place(s)
	if over:
		_jar_at = Vector2.INF


func under_ram(p := Vector2.INF) -> bool:
	return _clock - rammed_at < RAM_HOLDS and (not p.is_finite() or p.distance_to(rammed) < 6.0)


## A beast's blow of `amount` at p, coming from `from`: the nearest stake
## leans, and gives way at last. Whether there was one to hit.
func butt(p: Vector2, amount: float, from: Vector2) -> bool:
	var s := stake_near(p, BUTT_REACH)
	if s == null:
		return false
	if town_gate.has(_cell_by(s.p)):
		return true # (a neutral town's: nothing brings it down)
	s.give = (s.p - from).normalized()
	s.hurt += amount / (STONE_HEALTH if s.stone else STAKE_HEALTH) + 1e-6 # (so many butts of a share add up to all)
	struck = true
	if s.hurt < 1.0:
		_place(s)
		return true
	# Broken: it keeps its place in the loop, down (a breach, not a gate:
	# crosses), till the wall is laid anew.
	s.down = true
	s.at = INF
	if not _moving.has(s):
		_moving.append(s)
	_standing_ok = false
	_rebuild_instances()
	return true


# ---------------------------------------------------------------------------
# The carpenter at it (WallWorks, Villagers)
# ---------------------------------------------------------------------------

## The carpenter sets planned stake `s`: it goes up now, and what stood
## there of an older line comes out.
func set_stake(s: Stake) -> void:
	if not s.plan or s.gone:
		return
	s.plan = false
	s.at = _clock
	if not _moving.has(s):
		_moving.append(s)
	var out: Array[Stake] = []
	for run: Array in _leaving:
		for o: Stake in run:
			if o.p.distance_squared_to(s.p) < REPLACED * REPLACED:
				out.append(o)
	var left := int(_to_set.get(s.comp, 0)) - 1
	_to_set[s.comp] = left
	if left <= 0:
		# The wall stands all round: the rest of the older one goes.
		_to_set.erase(s.comp)
		for id: int in _cells:
			if _comp.get(id, -1) == s.comp:
				_closed[id] = true
		for run: Array in _leaving:
			for o: Stake in run:
				if o.comp == s.comp:
					out.append(o)
	_take_out(out)


## A stake beaten down is put back, a battered one set right.
func mend_stake(s: Stake) -> void:
	if s.hurt <= 0.0 or s.gone:
		return
	s.hurt = 0.0
	if not s.down:
		_place(s)
		return
	s.down = false
	s.at = _clock
	if not _moving.has(s):
		_moving.append(s)
	_standing_ok = false
	_rebuild_instances()


## These stakes of an older line sink now.
func _take_out(out: Array[Stake]) -> void:
	if out.is_empty():
		return
	var gone := {}
	for s in out:
		if gone.has(s):
			continue
		gone[s] = true
		s.down = true
		s.at = INF
		_falling.append(s)
		if not _moving.has(s):
			_moving.append(s)
	var runs: Array = []
	for run: Array in _leaving:
		runs.append_array(_runs(run, func(s: Stake) -> bool: return not gone.has(s)))
	_leaving = runs
	_standing_ok = false
	_rebuild_instances()


## The runs of neighbours in `line` that `yes` says yes to.
static func _runs(line: Array, yes: Callable) -> Array:
	var out: Array = []
	var run: Array = []
	for s: Stake in line:
		if yes.call(s):
			run.append(s)
			if s.cut:
				out.append(run)
				run = []
		elif not run.is_empty():
			out.append(run)
			run = []
	if not run.is_empty():
		out.append(run)
	return out


## Every line of stakes: the wall's loops, then what is left of older ones.
func _lines() -> Array:
	return _loops if _leaving.is_empty() else _loops + _leaving


# ---------------------------------------------------------------------------
# The wall's line
# ---------------------------------------------------------------------------

## Lays the wall anew round the fortified cells: stakes still on its line
## stay, new ones are to be set by the carpenter (nobody's wall: go up from
## the gate on their own). The rest stay till the new line stands - but where
## a building or site goes, and where nothing is fortified any more.
func relayout() -> void:
	if _gen == null:
		return
	if _cells.is_empty() and _loops.is_empty() and _leaving.is_empty():
		return
	var old := _old_stakes()
	for loop: Array in _loops:
		for s: Stake in loop:
			if s.down:
				s.gone = true # (broken: a new one takes its place)
				if s.h > 0.0:
					_falling.append(s) # (still going over)
	_find_comps()
	var claimed := {}
	var loops: Array = []
	for w: Array in _wall_lines():
		var got := _lay(w, old, claimed)
		if not (got[0] as Array).is_empty():
			loops.append(got[0])
			_start(got, w)
	_to_set.clear()
	for loop: Array in loops:
		for s: Stake in loop:
			if s.plan:
				_to_set[s.comp] = int(_to_set.get(s.comp, 0)) + 1
	for id: int in _closed.keys():
		if not _cells.has(id):
			_closed.erase(id)
	for id: int in _cells:
		if not _to_set.has(_comp[id]):
			_closed[id] = true
	# What is off the line now.
	var shapes := _building_shapes()
	var reused := [0, 0] # (stakes, pieces of stone)
	var runs: Array = []
	var out: Array[Stake] = []
	for k in _loops.size() + _leaving.size():
		var line: Array = _loops[k] if k < _loops.size() else _leaving[k - _loops.size()]
		var stay := {}
		for s: Stake in line:
			if claimed.has(s) or s.down:
				continue
			if s.plan:
				s.gone = true # (never set)
				s.plan = false
				continue
			if k < _loops.size():
				reused[int(s.stone)] += 1
			s.comp = _comp_at(s.p)
			if _to_set.has(s.comp) and not shapes.any(func(g: PackedVector2Array) -> bool:
					return Geometry2D.is_point_in_polygon(s.p, g)):
				stay[s] = true
			else:
				out.append(s)
		runs.append_array(_runs(line, func(s: Stake) -> bool: return stay.has(s)))
	for s in out:
		s.down = true
		s.at = INF
		_falling.append(s)
		if not _moving.has(s):
			_moving.append(s)
	_loops = loops
	_leaving = runs
	for i in range(_moving.size() - 1, -1, -1):
		if _moving[i].gone and not _falling.has(_moving[i]):
			_moving.remove_at(i)
	_standing_ok = false
	_rebuild_instances()
	laid.emit(reused[0], reused[1])


## The stakes a wall laid anew may keep: all not broken, those still to set
## and those of an older line too.
func _old_stakes() -> Array[Stake]:
	var old: Array[Stake] = []
	for loop: Array in _lines():
		for s: Stake in loop:
			if not s.down:
				old.append(s)
	return old


## A loop laid: each stake's side and enclosure; the new ones (`fresh`, in
## order from the gate) are for the carpenter of whose wall it is, or go up
## by themselves.
func _start(got: Array, w: Array) -> void:
	var loop: Array = got[0]
	var fresh: Array = got[1]
	var region: PackedVector2Array = w[0]
	var outer: bool = w[1]
	var n := loop.size()
	for s: Stake in loop:
		s.cut = (got[2] as Dictionary).has(s)
	for i in n:
		var s: Stake = loop[i]
		var on: Stake = s if s.cut else loop[(i + 1) % n]
		var back: Stake = loop[(i - 1 + n) % n]
		var d := (on.p - (s if back.cut else back).p).normalized()
		var side := Vector2(-d.y, d.x)
		var inside := Geometry2D.is_point_in_polygon(s.p + side * 0.3, region) == outer
		s.inward = side if inside else -side
		s.cell = _cell_of(s)
		s.comp = _comp.get(s.cell, -1)
	if w[4]:
		_look_out(loop)
	for r in fresh.size():
		var s: Stake = fresh[r]
		s.town = town_of(s)
		s.plan = s.town >= 0
		s.at = INF if s.plan else _clock + float(r) * SPACING / (2.0 * PACE)
		if not s.plan and not _moving.has(s):
			_moving.append(s)


## Whose the wall at `p` is: its cell's settlement (_cells), else owner_of's.
func town_of(s: Stake) -> int:
	var p := s.p
	var id := _cell_of(s)
	if id < 0:
		return -1
	var t: int = _cells[id]
	return t if t >= 0 else (int(owner_of.call(id, p)) if owner_of.is_valid() else -1)


## The cell stake `s` is there for: one with a wall of its kind (the stakes
## that end against a stone wall may stand on that one's ground).
func _cell_of(s: Stake) -> int:
	var id := _cell_by(s.p, s.stone)
	if s.stone or not _stone.has(id):
		return id
	var best := id
	var best_d := INF
	for nb in _gen.cells[id].neighbors:
		var d := _gen.cells[nb].centroid.distance_to(s.p)
		if _cells.has(nb) and not _stone.has(nb) and d < best_d:
			best = nb
			best_d = d
	return best


## The fortified cell the wall at `p` belongs to (-1: none by it); a `stone`
## one: of those with a stone wall.
func _cell_by(p: Vector2, stone := false) -> int:
	var c := _gen.cell_at(p)
	var of := _stone if stone else _cells
	if of.has(c):
		return c
	var best := -1
	var best_d := INF
	for nb in (_gen.cells[c].neighbors if c >= 0 else PackedInt32Array()):
		if of.has(nb) and _gen.cells[nb].centroid.distance_to(p) < best_d:
			best = nb
			best_d = _gen.cells[nb].centroid.distance_to(p)
	return best


func _comp_at(p: Vector2, stone := false) -> int:
	return _comp.get(_cell_by(p, stone), -1)


## Which fortified cells make one enclosure (side by side, both of stone or
## neither): _comp, by the lowest cell of each.
func _find_comps() -> void:
	_comp.clear()
	var ids := _cells.keys()
	ids.sort()
	for first: int in ids:
		if _comp.has(first):
			continue
		var todo := [first]
		_comp[first] = first
		while not todo.is_empty():
			var id: int = todo.pop_back()
			for nb in _gen.cells[id].neighbors:
				if _cells.has(nb) and not _comp.has(nb) and _stone.has(nb) == _stone.has(id):
					_comp[nb] = first
					todo.append(nb)


## The ground of every building and site, with a little room round it.
func _building_shapes() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if _village == null:
		return out
	var feet: Array = _village.site_shapes().duplicate()
	for b in _village.buildings:
		feet.append(b.footprint)
	for fp: PackedVector2Array in feet:
		if fp.size() >= 3:
			out.append_array(Geometry2D.offset_polygon(fp, 0.3))
	return out


## What the wall runs round: [region, outer, road ends, inner roads] each -
## the polygon whose edge it follows, the enclosure inside it (`outer`) or
## outside it (round a cell left out); for its gates, where roads inside the
## wall end at it and those roads (road graph edge -> true).
## And [4]: a stone wall, round the cells with one alone (else the palisade,
## round them all).
## The line: BORDER_OUT past the fortified cells' border, the hollows where
## cells meet rounded (HOLLOW); INSET off every built road but those inside
## (between two fortified cells); the corners rounded (ROUND).
func _wall_lines() -> Array:
	var out := _lines_round()
	for w: Array in out:
		w.append(false)
	_stone_lines.clear()
	if _stone.is_empty():
		return out
	var all := _stone_only()
	for w: Array in _lines_round():
		w.append(true)
		out.append(w)
		var pts := _walk(w[0])
		_stone_lines.append([pts, _look_grid(pts)])
	_cells = all
	return out


## _cells: only those with a stone wall from now, till they are set back to
## what this returns.
func _stone_only() -> Dictionary:
	var all := _cells
	_cells = {}
	for id: int in all:
		if _stone.has(id):
			_cells[id] = all[id]
	return all


func _lines_round() -> Array:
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
	var box := _box(region).grow(ROOM + LANE + 1.0)
	var feet: Array = []
	for b in _village.buildings:
		if _cells.has(b.cell_id):
			feet.append([_with_door(b), true, LANE])
		else:
			feet.append([b.footprint, false])
	for b in _village.hamlet_buildings:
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
		var grown := Geometry2D.offset_polygon(fp, ROOM + (LANE if f.size() > 2 else 0.0), Geometry2D.JOIN_ROUND)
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


## A building's ground and the step before its door: a wall close before it
## would leave the door outside, and whoever lives there.
static func _with_door(b: PlacedBuilding) -> PackedVector2Array:
	if b.footprint.size() < 3 or not is_instance_valid(b.node):
		return b.footprint
	var mid := Vector2(b.node.position.x, b.node.position.z)
	var out := (Villagers._door(b) - mid).normalized() * DOOR_ROOM
	var pts := b.footprint.duplicate()
	for p in b.footprint:
		pts.append(p + out)
	var hull := Geometry2D.convex_hull(pts)
	hull.resize(hull.size() - 1) # (closed: the first point again)
	return hull


static func _box(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


# ---------------------------------------------------------------------------
# Stakes along a line
# ---------------------------------------------------------------------------

## The points of a line (_walk) by 0.5 m cells, every STRIDE-th (_nearest).
static func _look_grid(pts: PackedVector2Array) -> Dictionary:
	var grid := {}
	for i in range(0, pts.size(), STRIDE):
		var k := Vector2i((pts[i] / 0.5).floor())
		if not grid.has(k):
			grid[k] = PackedInt32Array()
		grid[k].append(i) # (not through `as`: that appends to a copy)
	return grid


## _off for the line `pts`: where a stone wall stands there instead of the
## stakes; a stretch left between, not by any palisaded cell, goes with it.
func _mask(pts: PackedVector2Array, stone: bool) -> void:
	_off = PackedByteArray()
	if stone or _stone_lines.is_empty():
		return
	var m := pts.size()
	_off.resize(m)
	for i in m:
		for l: Array in _stone_lines:
			if _nearest(pts[i], l[0], l[1]).y < BY_STONE:
				_off[i] = 1
				break
	var from := _off.find(1)
	if from < 0:
		_off = PackedByteArray()
		return
	var run := PackedInt32Array()
	var ours := false
	for k in m + 1:
		var i := (from + k) % m
		if _off[i] == 0:
			run.append(i)
			ours = ours or not _stone.has(_cell_by(pts[i]))
			continue
		if not ours:
			for j in run:
				_off[j] = 1
		run = PackedInt32Array()
		ours = false


## No gate at point i of the line: a stone wall stands there, or within a
## gate's half width of it.
func _barred(i: int) -> bool:
	var m := _off.size()
	if m == 0:
		return false
	var w := int(GATE_W * 0.5 / DS)
	return _off[posmod(i, m)] == 1 or _off[posmod(i - w, m)] == 1 or _off[posmod(i + w, m)] == 1


## One line of _wall_lines laid (_lay_line): a stone one as if only the cells
## with a stone wall were fortified.
func _lay(w: Array, old: Array[Stake], claimed: Dictionary) -> Array:
	var all := _cells
	_laying_stone = w[4]
	if _laying_stone:
		_stone_only()
	var got := _lay_line(w[0], w[1], w[2], w[3], old, claimed)
	_cells = all
	_laying_stone = false
	_off = PackedByteArray()
	return got


## One loop of the wall round `region` (the enclosure inside it if
## `outer`, else outside it): the old stakes on its line kept
## (claimed), gates where roads inside it (`inner`) cross it or end at it
## (`ends`), new stakes between: [the loop in order round the line, the
## stakes not up yet in order from the first gate both ways round, those that
## end against a stone wall (Stake.cut)]. Changes
## none of the old ones (preview_work).
func _lay_line(region: PackedVector2Array, outer: bool, ends: PackedVector2Array, inner: Dictionary,
		old: Array[Stake], claimed: Dictionary) -> Array:
	var pts := _walk(region)
	var m := pts.size()
	if m * DS < SPACING * 8.0:
		return [[], [], {}]
	_mask(pts, _laying_stone)
	if not _off.is_empty() and not _off.has(0):
		return [[], [], {}] # (stone all along)
	var cut := {}
	var total := m * DS
	var grid := _look_grid(pts)
	var gates := _gates(pts, region, outer, grid, ends, inner, old)
	var wickets := _wickets(pts, region, outer, gates)
	var items: Array = [] # [t, Stake, gate side: 0 none, 1 first post, 2 second]
	# Gate posts (a wicket's too): an old one by it stays.
	for small in [false, true]:
		var w: float = WICKET_W if small else GATE_W
		for g: float in (wickets if small else gates):
			for side in 2:
				var t := fposmod(g + (w * 0.5 if side == 1 else -w * 0.5), total)
				var p := pts[int(t / DS) % m]
				var s := _old_near(p, old, claimed, true)
				if s == null:
					s = _new_stake(p, true)
				s.small = small
				items.append([t, s, side + 1])
	# Old stakes on the line, but in a gate or the water.
	for s in old:
		if claimed.has(s) or s.gate or s.stone != _laying_stone:
			continue
		var hit := _nearest(s.p, pts, grid)
		if hit.y > KEEP or (not _off.is_empty() and _off[int(hit.x)] == 1) or _in_gate(hit.x * DS, gates, total) or _in_gate(hit.x * DS, wickets, total, WICKET_W) or _wet(s.p):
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
		var last := s # (the last one set)
		for j in count:
			var t := t0 + gap * (j + 1) / (count + 1)
			var p0 := pts[int(fposmod(t, total) / DS) % m]
			t += (_rand(p0, 21.0) - 0.5) * 2.0 * JITTER * SPACING
			var k := int(fposmod(t, total) / DS) % m
			var p := pts[k]
			if not _off.is_empty() and _off[k] == 1:
				cut[last] = true
				continue
			if _wet(p):
				continue
			var ns := _new_stake(p, false)
			last = ns
			loop.append(ns)
			fresh.append([fposmod(t, total), ns])
	# Going up: from the first gate both ways round, in order.
	var from: float = gates[0] if not gates.is_empty() else 0.0
	fresh.sort_custom(func(a: Array, b: Array) -> bool:
		return _arc(a[0], from, total) < _arc(b[0], from, total))
	return [loop, fresh.map(func(f: Array) -> Stake: return f[1]), cut]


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
		ends: PackedVector2Array, inner: Dictionary, old: Array[Stake] = []) -> Array:
	var total := pts.size() * DS
	var out: Array = []
	var own := _town_gate(region) if outer else Vector2.INF
	if own.is_finite():
		var at := 0
		for i in pts.size():
			if pts[i].distance_squared_to(own) < pts[at].distance_squared_to(own):
				at = i
		return [at * DS]
	var box := _box(region).grow(1.0)
	for e: int in inner:
		var road: PackedVector2Array = _gen.road_edge_line[e]
		if road.size() < 2 or not box.intersects(_box(road)):
			continue
		for k in road.size() - 1:
			_cross_gate(road[k], road[k + 1], region, pts, grid, out)
	# A road ending where the wall runs by (none crossing near it).
	var found: Array = out.duplicate()
	for p in ends:
		var best := -1
		var best_d := END_REACH * END_REACH
		for i in range(0, pts.size(), STRIDE):
			var d := pts[i].distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0 and not _barred(best):
			var t := best * DS
			if not found.any(func(g: float) -> bool: return _arc(g, t, total) < GATE_APART):
				found.append(t)
	# A footpath out (none near: it shares that gate).
	if _village:
		var ways := _village.gate_ways
		for k in range(0, ways.size() - 1, 2):
			if box.intersects(Rect2(ways[k], Vector2.ZERO).expand(ways[k + 1])):
				_cross_gate(ways[k], ways[k + 1], region, pts, grid, found)
	# Where an old wall's stones or a building shut such a way: as near by as
	# one gets through. (Not a wall that stood from the start: as laid out.)
	var ground := {}
	for t: float in found.slice(out.size()):
		if int(_cells.get(_cell_by(pts[int(t / DS) % pts.size()]), -1)) < 0:
			out.append(t)
			continue
		if ground.is_empty():
			ground = _gate_ground(region)
		var i := _clear_by(pts, int(t / DS), ground, region, outer)
		if i == int(t / DS):
			out.append(t)
		elif i >= 0 and not _barred(i) and not out.any(func(g: float) -> bool: return _arc(g, i * DS, total) < GATE_APART):
			out.append(i * DS)
	if out.is_empty():
		# Toward the home fire, else the camera; where the ground is open on
		# both sides (no water, no thick forest), if there is such a place.
		var to := Vector2(0.0, 1.0e4)
		if _village and Geometry2D.is_point_in_polygon(_village.fire_pos, region) != outer:
			to = _village.fire_pos
		var best := -1
		var best_d := INF
		var m := pts.size()
		# Where one really gets through (an old gate that still does: that);
		# else wherever the land itself is open.
		if ground.is_empty():
			ground = _gate_ground(region)
		var was := _old_gates(old, pts, grid)
		for i in was:
			if not _barred(i) and _through(pts, i, ground, region, outer) and pts[i].distance_squared_to(to) < best_d:
				best = i
				best_d = pts[i].distance_squared_to(to)
		if best < 0:
			for i in range(0, m, 5):
				var d := pts[i].distance_squared_to(to)
				if d < best_d and not _barred(i) and _open(pts[i]) and _through(pts, i, ground, region, outer):
					best = i
					best_d = d
		if best >= 0:
			return [best * DS]
		for pass_ in 2:
			for i in range(0, m, 10):
				var d := pts[i].distance_squared_to(to)
				if d >= best_d or _barred(i):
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
		if best < 0 and not _off.is_empty():
			return out # (too little of it left by the stone)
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
		if (_off.is_empty() or _off[int(hit.x)] == 0) and not out.any(func(g: float) -> bool: return _arc(g, t, total) < GATE_APART):
			out.append(t)


## The wickets on a line (positions along it, m): one on each side of a
## walled cell - the wall's run between it and one neighbour - that has no
## gate of `gates` on it, near its middle, moved along it to where one gets
## through (_through: no water, rock wall, building or old stones in the
## way, open land before it); none on a side shorter than WICKET_SIDE, none
## where nobody gets through, none within WICKET_APART of another gate.
func _wickets(pts: PackedVector2Array, region: PackedVector2Array, outer: bool, gates: Array) -> Array:
	var out: Array = []
	var m := pts.size()
	if _gen == null or _cells.is_empty() or m < WICKET_LOOK * 4 or (outer and _town_gate(region).is_finite()):
		return out
	var total := m * DS
	# Each looked-at point's side: the walled cell and the one across (null:
	# none, or walled on both sides or neither).
	var keys: Array = []
	for i in range(0, m, WICKET_LOOK):
		var along := (pts[(i + 4) % m] - pts[(i - 4 + m) % m]).normalized()
		var n := Vector2(-along.y, along.x) * 1.5
		var a := _gen.cell_at(pts[i] + n)
		var b := _gen.cell_at(pts[i] - n)
		var wa := _cells.has(a)
		if wa == _cells.has(b) or (not _off.is_empty() and _off[i] == 1):
			keys.append(null)
		else:
			keys.append(Vector2i(a, b) if wa else Vector2i(b, a))
	# Runs of one side ([key, first look, looks]), short blips dropped into
	# their neighbours, from a change of side on (the loop closes).
	var k := keys.size()
	var start := 0
	while start < k and keys[start] == keys[(start - 1 + k) % k]:
		start += 1
	if start >= k:
		start = 0
	var runs: Array = []
	for j in k:
		var key: Variant = keys[(start + j) % k]
		if not runs.is_empty() and runs[-1][0] == key:
			runs[-1][2] += 1
		else:
			runs.append([key, (start + j) % k, 1])
	var blip := int(WICKET_BLIP / (DS * WICKET_LOOK))
	var merged: Array = []
	for r: Array in runs:
		if not merged.is_empty() and (r[2] <= blip or merged[-1][0] == r[0]):
			merged[-1][2] += r[2]
			continue
		merged.append(r.duplicate())
	if merged.size() > 1 and merged[0][0] == merged[-1][0]:
		merged[-1][2] += merged[0][2]
		merged.remove_at(0)
	var ground := {}
	var taken: Array = gates.duplicate()
	for r: Array in merged:
		var length: float = r[2] * WICKET_LOOK * DS
		if r[0] == null or length < WICKET_SIDE:
			continue
		var t0: float = r[1] * WICKET_LOOK * DS
		if gates.any(func(g: float) -> bool: return fposmod(g - t0, total) <= length):
			continue # (a gate on this side already)
		if ground.is_empty():
			ground = _gate_ground(region)
		var room := WICKET_W * 0.5 + 0.4
		var half := length * 0.5
		var step := GATE_STEP
		var found := -1.0
		var off := 0.0
		while off <= half - room:
			for sgn: float in ([1.0] if off == 0.0 else [1.0, -1.0]):
				var t := fposmod(t0 + half + off * sgn, total)
				var i := int(t / DS) % m
				if not _barred(i) and _open(pts[i]) and not _wet(pts[(i + int(room / DS)) % m]) and not _wet(pts[(i - int(room / DS) + m) % m]) \
						and not taken.any(func(g: float) -> bool: return _arc(g, t, total) < WICKET_APART) \
						and _way_clear(pts, i) and _through(pts, i, ground, region, outer):
					found = t
					break
			if found >= 0.0:
				break
			off += step
		if found >= 0.0:
			out.append(found)
			taken.append(found)
	return out


## The straight way through a wicket at point i of the line, out to
## GATE_OUT on either side and a little to its sides: no water, rock wall
## (a terrace's step) or thick forest in it - _through looks only further out.
func _way_clear(pts: PackedVector2Array, i: int) -> bool:
	var m := pts.size()
	var along := (pts[(i + 4) % m] - pts[(i - 4 + m) % m]).normalized()
	var side := Vector2(-along.y, along.x)
	for a: float in [-0.3, 0.0, 0.3]:
		var d := -GATE_OUT
		while d <= GATE_OUT:
			var q := pts[i] + side * d + along * a
			if not _open(q) or _gen.is_terrace_wall(q):
				return false
			d += 0.15
	return true


## The gates of `old` stakes on this line: where (indices into pts).
func _old_gates(old: Array[Stake], pts: PackedVector2Array, grid: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in old.size() - 1:
		var a := old[i]
		var b := old[i + 1]
		if a.gate and b.gate and absf(a.p.distance_to(b.p) - GATE_W) < 0.3:
			var ia := _nearest(a.p, pts, grid)
			var ib := _nearest(b.p, pts, grid)
			if ia.y < KEEP and ib.y < KEEP:
				var mid := _nearest((a.p + b.p) * 0.5, pts, grid)
				if mid.y < 0.5:
					out.append(int(mid.x))
	return out


## The ground round an enclosure as one walks it, in GATE_STEP steps: {at:
## the corner, size, part: which stretch of open ground each point is in (0:
## solid), yard: the biggest one inside, land: those reaching the edge of
## what was looked at}. Solid: water, rock walls, buildings and sites, what
## lies about (Village.deco_footprints: an old wall's stones), dark forest,
## and the wall's own line.
func _gate_ground(region: PackedVector2Array) -> Dictionary:
	var box := _box(region).grow(GATE_ROUND)
	var from := Vector2i((box.position / GATE_STEP).floor())
	var size := Vector2i((box.end / GATE_STEP).ceil()) - from
	var at := Vector2(from) * GATE_STEP
	var half := Vector2(0.5, 0.5) * GATE_STEP
	var part := PackedInt32Array()
	part.resize(size.x * size.y)
	part.fill(-1)
	var shapes: Array[PackedVector2Array] = []
	if _village:
		for fp: PackedVector2Array in _village.site_shapes():
			if fp.size() >= 3:
				shapes.append_array(Geometry2D.offset_polygon(fp, GATE_HOUSE))
		for b in _village.buildings + _village.hamlet_buildings:
			shapes.append_array(Geometry2D.offset_polygon(b.footprint, GATE_HOUSE))
		for fp in _village.deco_footprints:
			shapes.append_array(Geometry2D.offset_polygon(fp, GATE_ROOM))
	for poly in shapes:
		if poly.size() < 3 or not box.intersects(_box(poly)):
			continue
		var r := _box(poly)
		var lo := Vector2i(((r.position - at) / GATE_STEP).floor()).max(Vector2i.ZERO)
		var hi := Vector2i(((r.end - at) / GATE_STEP).ceil()).min(size)
		for y in range(lo.y, hi.y):
			for x in range(lo.x, hi.x):
				if Geometry2D.is_point_in_polygon(at + Vector2(x, y) * GATE_STEP + half, poly):
					part[y * size.x + x] = 0
	# Which lie inside (row by row: between every other crossing of the line).
	var inside := PackedByteArray()
	inside.resize(part.size())
	for y in size.y:
		var z := at.y + y * GATE_STEP + half.y
		var cuts := PackedFloat32Array()
		var a := region[region.size() - 1]
		for b in region:
			if (a.y > z) != (b.y > z):
				cuts.append(a.x + (b.x - a.x) * (z - a.y) / (b.y - a.y))
			a = b
		cuts.sort()
		for k in range(0, cuts.size() - 1, 2):
			for x in range(maxi(ceili((cuts[k] - at.x) / GATE_STEP - 0.5), 0),
					mini(floori((cuts[k + 1] - at.x) / GATE_STEP - 0.5), size.x - 1) + 1):
				inside[y * size.x + x] = 1
	# (The stakes' own room, all along the line.)
	var p0 := region[region.size() - 1]
	for p1 in region:
		var steps := maxi(1, ceili(p0.distance_to(p1) / (GATE_STEP * 0.5)))
		for j in steps:
			var q := (p0.lerp(p1, float(j) / steps) - at) / GATE_STEP - Vector2(0.5, 0.5)
			for c: Vector2i in [Vector2i(q.floor()), Vector2i(ceili(q.x), floori(q.y)), Vector2i(floori(q.x), ceili(q.y)), Vector2i(q.ceil())]:
				if c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and q.distance_to(Vector2(c)) * GATE_STEP < GATE_BESIDE:
					part[c.y * size.x + c.x] = 0
		p0 = p1
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			if part[i] != 0:
				var c := from + Vector2i(x, y)
				var open: Variant = _open_at.get(c)
				if open == null:
					var p := Vector2(c) * GATE_STEP + half
					open = _open(p) and not _gen.is_terrace_wall(p)
					_open_at[c] = open
				if not open:
					part[i] = 0
	# The stretches of open ground, the wall's line between in and out.
	var yard := 0
	var yard_n := 0
	var land := {}
	var k := 0
	var todo := PackedInt32Array()
	todo.resize(part.size())
	for start in part.size():
		if part[start] != -1:
			continue
		k += 1
		part[start] = k
		todo[0] = start
		var top := 1
		var n := 0
		var side := inside[start]
		while top > 0:
			top -= 1
			var i := todo[top]
			n += 1
			var x := i % size.x
			if x == 0 or x == size.x - 1 or i < size.x or i >= part.size() - size.x:
				land[k] = true
			if x > 0 and part[i - 1] == -1 and inside[i - 1] == side:
				part[i - 1] = k
				todo[top] = i - 1
				top += 1
			if x < size.x - 1 and part[i + 1] == -1 and inside[i + 1] == side:
				part[i + 1] = k
				todo[top] = i + 1
				top += 1
			if i >= size.x and part[i - size.x] == -1 and inside[i - size.x] == side:
				part[i - size.x] = k
				todo[top] = i - size.x
				top += 1
			if i < part.size() - size.x and part[i + size.x] == -1 and inside[i + size.x] == side:
				part[i + size.x] = k
				todo[top] = i + size.x
				top += 1
		if side == 1 and n > yard_n:
			yard = k
			yard_n = n
	return {"at": at, "size": size, "part": part, "yard": yard, "land": land}


## The point of the line nearest to its point i, GATE_MOVE m along it at most,
## where a gate lets one through (-1: none).
func _clear_by(pts: PackedVector2Array, i: int, ground: Dictionary, region: PackedVector2Array, outer: bool) -> int:
	var m := pts.size()
	if _through(pts, posmod(i, m), ground, region, outer, true):
		return i
	for k in int(GATE_MOVE / DS / 2.0):
		for j: int in ([i] if k == 0 else [i + k * 2, i - k * 2]):
			if _through(pts, posmod(j, m), ground, region, outer):
				return posmod(j, m)
	return -1


## Whether one gets from the yard out to the open land through a gate at
## point i of the line (`outer`: the yard is inside the region; else round a
## cell left out, the other way about). `just`: if only just.
func _through(pts: PackedVector2Array, i: int, ground: Dictionary, region: PackedVector2Array, outer: bool,
		just := false) -> bool:
	var m := pts.size()
	var along := (pts[(i + 4) % m] - pts[(i - 4 + m) % m]).normalized()
	var side := Vector2(-along.y, along.x)
	if Geometry2D.is_point_in_polygon(pts[i] + side * 0.3, region) == false:
		side = -side # (into the region)
	var size: Vector2i = ground.size
	var part: PackedInt32Array = ground.part
	for s: float in [1.0, -1.0]:
		for d: float in ([0.9, 1.2] if just else [0.9, 1.3, GATE_OUT]):
			var free := 0
			for a: float in [-0.5, 0.0, 0.5]:
				var c := Vector2i(((pts[i] + side * s * d + along * a - (ground.at as Vector2)) / GATE_STEP).floor())
				if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
					free += 1
					continue
				var k := part[c.y * size.x + c.x]
				if k != 0 and (not outer or (k == int(ground.yard) if s > 0.0 else (ground.land as Dictionary).has(k))):
					free += 1
			if free < (1 if just else 2):
				return false
	return true


## Ground a gate may open onto: dry, not thick forest.
func _open(p: Vector2) -> bool:
	if _gen.is_water(p, 0.09):
		return false
	return not (_gen.biome_at(p).r > 0.45 and _gen.biome2_at(p).r < 0.3)


static func _arc(a: float, b: float, total: float) -> float:
	var d := absf(a - b)
	return minf(d, total - d)


static func _in_gate(t: float, gates: Array, total: float, w := GATE_W) -> bool:
	for g: float in gates:
		if _arc(t, g, total) < w * 0.5 + SPACING * 0.5:
			return true
	return false


func _wet(p: Vector2) -> bool:
	return _gen.is_water(p, 0.09)


func _old_near(p: Vector2, old: Array[Stake], claimed: Dictionary, gate: bool) -> Stake:
	for s in old:
		if s.gate == gate and not claimed.has(s) and s.p.distance_to(p) < KEEP and s.stone == _laying_stone:
			claimed[s] = true
			return s
	return null


func _new_stake(p: Vector2, gate: bool) -> Stake:
	var s := Stake.new()
	s.p = p
	s.gate = gate
	s.stone = _laying_stone
	if s.stone:
		s.kind = Kind.PIER if gate else (Kind.STONES if _rand(p, 5.0) < 0.5 else Kind.STONES_2)
	else:
		s.kind = Kind.POST if gate else (Kind.BROKEN if _rand(p, 5.0) < BROKEN else Kind.POINT)
	return s


# ---------------------------------------------------------------------------
# Going up / coming down
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	_cut_front(delta / maxf(Engine.time_scale, 0.01))
	if _jar_at.is_finite():
		_jar_t += delta
		_shiver()
	if not _moving.is_empty():
		var beams := {}
		var arches := false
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
			arches = arches or (s.gate and s.stone)
			if s.down and s.h <= 0.0:
				_falling.erase(s)
				gone = true
			if s.h >= 1.0 or s.h <= 0.0:
				s.at = INF
				_moving.remove_at(i)
		for b: int in beams:
			_place_beam(b)
		if arches:
			for k in _arches.size():
				_place_arch(k)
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


## Which way the stone wall `loop` looks out at each piece: evened out over its
## neighbours, as far as they stand side by side.
func _look_out(loop: Array) -> void:
	var n := loop.size()
	for i in n:
		var s: Stake = loop[i]
		var sum := -s.inward
		for way: int in [1, -1]:
			var last := s
			for k in range(1, mini(CUT_EVEN, n - 1) + 1):
				var t: Stake = loop[posmod(i + way * k, n)]
				if t.p.distance_to(last.p) > GATE_W * 1.5:
					break
				sum -= t.inward
				last = t
		s.out = sum.normalized()


## The player's stone walls are cut down along the front of their cells, as the
## camera looks now; the rest, and other folk's, stand at their full height.
func _cut_front(delta: float) -> void:
	if _stone.is_empty() and _cutting.is_empty():
		return
	_cut_in -= delta
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var view := Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized()
		if _cut_in <= 0.0 or absf(view.angle_to(_cut_view)) > CUT_TURN:
			_cut_in = CUT_EVERY
			_cut_view = view
			for loop: Array in _lines():
				if not loop.is_empty() and (loop[0] as Stake).stone:
					_find_front(loop, view)
	if _cutting.is_empty():
		return
	for i in range(_cutting.size() - 1, -1, -1):
		var s := _cutting[i]
		s.low = move_toward(s.low, s.low_to, delta / CUT_TIME)
		if s.h > 0.0:
			_place(s)
		if s.low == s.low_to:
			_cutting.remove_at(i)
	for k in _arches.size():
		_place_arch(k)


func _find_front(loop: Array, view: Vector2) -> void:
	var n := loop.size()
	var front := PackedByteArray()
	front.resize(n)
	for i in n:
		var s: Stake = loop[i]
		if s.cell >= 0 and (_village == null or not _village.foreign(s.cell)):
			front[i] = int(s.out.dot(view) > CUT_FRONT - (CUT_KEEP if s.low_to > 0.5 else 0.0))
	# Short stretches go with their neighbours: high ones first.
	for v in 2:
		var from := front.find(1 - v)
		if from < 0:
			continue
		var run := 0
		for k in range(1, n + 1):
			var i := (from + k) % n
			if front[i] == v:
				run += 1
				continue
			if run < CUT_RUN:
				for j in run:
					front[posmod(i - 1 - j, n)] = 1 - v
			run = 0
	for i in n:
		var s: Stake = loop[i]
		var to := 0.0
		if s.gate:
			# (Both piers alike, for the arch on them.)
			var a: Stake = loop[(i + 1) % n]
			var b: Stake = loop[posmod(i - 1, n)]
			var with := (i + 1) % n if a.gate and (not b.gate or a.p.distance_to(s.p) < b.p.distance_to(s.p)) else posmod(i - 1, n)
			to = float(maxi(front[i], front[with]))
		else:
			for k in range(-CUT_STEPS, CUT_STEPS + 1):
				to += front[posmod(i + k, n)]
			to /= CUT_STEPS * 2 + 1
		if to == s.low_to and s.low == to:
			continue
		s.low_to = to
		if s.h <= 0.0:
			s.low = to # (not up yet: it goes up as high as it is to be)
			continue
		if not _cutting.has(s):
			_cutting.append(s)


## Walk grids are to hear of this area (stakes up or down there).
func _tell(r: Rect2) -> void:
	_standing_ok = false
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
	var counts := []
	counts.resize(Kind.size())
	counts.fill(0)
	var all: Array[Stake] = []
	for loop: Array in _lines():
		for s: Stake in loop:
			all.append(s)
	all.append_array(_falling)
	if not _cutting.is_empty(): # (none that is off the wall by now)
		var here := {}
		for s in all:
			here[s] = true
		_cutting = _cutting.filter(func(s: Stake) -> bool: return here.has(s))
	_cut_in = 0.0
	for s in all:
		s.slot = counts[s.kind]
		counts[s.kind] += 1
		s.beams.clear()
	# Battens on the inside, a few stakes long, where the stakes stand
	# close; a lintel over each gate.
	_beams.clear()
	_arches.clear()
	for loop: Array in _lines():
		var n := loop.size()
		var i := 0
		while i < n:
			var s: Stake = loop[i]
			if s.gate:
				var t: Stake = loop[(i + 1) % n]
				if t.gate and s.p.distance_to(t.p) < GATE_W * 1.5:
					if s.stone and t.stone:
						_arches.append([s, t])
					elif s.small and t.small:
						_add_beam(s, t, WICKET_LINTEL_H, WICKET_LINTEL_R)
					else:
						_add_beam(s, t, LINTEL_H, LINTEL_R)
				i += 1
				continue
			if s.stone:
				i += 1 # (no battens on it)
				continue
			var span := BATTEN_SPAN.x + int(_rand(s.p, 31.0) * (BATTEN_SPAN.y - BATTEN_SPAN.x + 1))
			var j := i
			while j - i < span and j + 1 < n + i:
				var a: Stake = loop[j % n]
				var b: Stake = loop[(j + 1) % n]
				if b.gate or b.stone or a.down or b.down or a.p.distance_to(b.p) > SPACING * 2.0:
					break
				j += 1
			if j - i >= 3:
				var e: Stake = loop[j % n]
				for hgt: float in BATTENS:
					_add_beam(s, e, hgt + (_rand(s.p, hgt * 7.0) - 0.5) * 0.12, BATTEN_R)
			i = maxi(j, i + 1)
	counts[Kind.BEAM] = _beams.size()
	for g: Array in _arches: # [first post, second, its arch's slot, its first door's]
		var arch := Kind.ARCH_S if (g[0] as Stake).small else Kind.ARCH
		g.append(counts[arch])
		g.append(counts[Kind.DOOR])
		counts[arch] += 1
		counts[Kind.DOOR] += 1 if (g[0] as Stake).small else 2
	for k in _layers.size():
		_layers[k].multimesh.instance_count = counts[k]
	for s in all:
		_place(s)
		_layers[s.kind].multimesh.set_instance_color(s.slot, _stone_shade(s.p) if s.stone else _shade(s.p, 1.0))
	for b in _beams.size():
		_place_beam(b)
		_layers[Kind.BEAM].multimesh.set_instance_color(b, _shade((_beams[b][0] as Stake).p, 3.0))
	for k in _arches.size():
		_place_arch(k)


## A stone gate's arch, from pier to pier, and its doors, hung on the piers and
## open into the yard; up with the later of the piers.
func _place_arch(k: int) -> void:
	var a: Stake = _arches[k][0]
	var b: Stake = _arches[k][1]
	var small := a.small
	var spec := ARCH_SMALL if small else ARCH_ROAD
	var mm := _layers[Kind.ARCH_S if small else Kind.ARCH].multimesh
	var doors := _layers[Kind.DOOR].multimesh
	var slot: int = _arches[k][2]
	var first: int = _arches[k][3]
	if slot >= mm.instance_count:
		return
	var up := smoothstep(0.0, 1.0, minf(a.h, b.h))
	var pa := _ground(a.p)
	var pb := _ground(b.p)
	var way := Vector3(pb.x - pa.x, 0.0, pb.z - pa.z)
	var long := way.length()
	way /= maxf(long, 0.01)
	var yard := Vector3(a.inward.x + b.inward.x, 0.0, a.inward.y + b.inward.y)
	yard = (yard - way * yard.dot(way)).normalized()
	var tall := lerpf(GATE_TALL, 1.0, (a.low + b.low) * 0.5)
	var low := Vector3(0, (up - 1.0) * (float(spec.top) * tall + STAKE_DEEP), 0)
	var gone := Transform3D(Basis.from_scale(Vector3.ZERO), pa)
	mm.set_instance_transform(slot, gone if up <= 0.0 else
		Transform3D(Basis(way * (long / float(spec.w)), Vector3.UP * tall, way.cross(Vector3.UP)), (pa + pb) * 0.5 + low))
	mm.set_instance_color(slot, _stone_shade(a.p))
	var size: Vector2 = spec.door
	for i in (1 if small else 2):
		var by := a if i == 0 else b
		var along := way if i == 0 else -way
		var open := lerpf(DOOR_OPEN.x, DOOR_OPEN.y, _rand(by.p, 21.0))
		var to := along * cos(open) + yard * sin(open)
		var hinge := (pa if i == 0 else pb) + along * (0.17 * float(spec.wide) + 0.03) + yard * 0.1 + low
		doors.set_instance_transform(first + i, gone if up <= 0.0 else
			Transform3D(Basis(to * size.x, Vector3.UP * size.y * tall, to.cross(Vector3.UP)), hinge))
		doors.set_instance_color(first + i, _shade(by.p, 5.0))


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
	if s.stone:
		_place_stone(s, at, hgt)
		return
	var thick := ((WICKET_R if s.small else GATE_R) if s.gate else lerpf(STAKE_R.x, STAKE_R.y, _rand(s.p, 2.0))) / MESH_R
	var lean := (WICKET_LEAN if s.small else 0.0) if s.gate else LEAN
	var bs := Basis(Vector3.UP, _rand(s.p, 4.0) * TAU) \
		* Basis(Vector3.RIGHT, (_rand(s.p, 6.0) - 0.5) * 2.0 * lean)
	if s.hurt > 0.0:
		# Battered: leaning away from the blows; broken, it goes right over.
		var over := s.hurt * 0.35 if not s.down else lerpf(1.5, 0.35, s.h)
		bs = Basis(Vector3(s.give.y, 0.0, -s.give.x).normalized(), over) * bs
	if _jar_t < JAR and not s.down:
		var far := s.p.distance_to(_jar_at) / JAR_FAR
		if far < 1.0:
			var give := (1.0 - far) * exp(-5.0 * _jar_t) * cos(_jar_t * 26.0) * 0.3
			bs = Basis(Vector3(_jar_dir.y, 0.0, -_jar_dir.x), give) * bs
	if not (s.down and s.hurt >= 1.0):
		at.y -= (1.0 - smoothstep(0.0, 1.0, s.h)) * (hgt + STAKE_DEEP)
	mm.set_instance_transform(s.slot, Transform3D(bs * Basis.from_scale(Vector3(thick, hgt / MESH_H, thick)), at))


## A piece of a stone wall (or a gate's pier): along the line, hardly giving
## way to a blow; broken, it goes over and sinks.
func _place_stone(s: Stake, at: Vector3, hgt: float) -> void:
	var wide := lerpf(STONE_WIDE.x, STONE_WIDE.y, _rand(s.p, 2.0)) \
		* (float((ARCH_SMALL if s.small else ARCH_ROAD).wide) if s.gate else 1.0)
	var turn := (_rand(s.p, 4.0) - 0.5) * 2.0 * STONE_TURN + (PI if _rand(s.p, 8.0) < 0.5 else 0.0)
	var bs := Basis(Vector3.UP, atan2(s.inward.x, s.inward.y) + turn)
	var over := s.hurt * 0.12 if not s.down else (lerpf(1.3, 0.12, s.h) if s.hurt >= 1.0 else 0.0)
	if _jar_t < JAR and not s.down:
		var far := s.p.distance_to(_jar_at) / JAR_FAR
		if far < 1.0:
			over += (1.0 - far) * exp(-7.0 * _jar_t) * cos(_jar_t * 40.0) * 0.05
	var way := s.give if s.hurt > 0.0 else _jar_dir
	if over != 0.0 and way.length_squared() > 0.0:
		bs = Basis(Vector3(way.y, 0.0, -way.x).normalized(), over) * bs
	# Cut down: so far of it in the ground (a pier, under its arch: lower).
	var sunk := 0.0 if s.gate else hgt * (1.0 - CUT) * s.low
	at.y -= (1.0 - smoothstep(0.0, 1.0, s.h)) * (hgt - sunk + STAKE_DEEP)
	_layers[s.kind].multimesh.set_instance_transform(s.slot,
		Transform3D(bs * Basis.from_scale(Vector3(wide, hgt / (MESH_H if s.gate else MESH_H * 2.0), wide)), at - bs.y * sunk))


func _height(s: Stake) -> float:
	if s.gate and s.stone:
		return float((ARCH_SMALL if s.small else ARCH_ROAD).pier) * lerpf(GATE_TALL, 1.0, s.low)
	if s.gate:
		return WICKET_H + (_rand(s.p, 1.0) - 0.5) * 0.06 if s.small else GATE_H
	if s.stone:
		return lerpf(STONE_H.x, STONE_H.y, _rand(s.p, 1.0))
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


## ... of a piece of stone wall: greyer or lighter, piece by piece.
static func _stone_shade(p: Vector2) -> Color:
	var v := lerpf(STONE_SHADE.x, STONE_SHADE.y, _rand(p, 12.0))
	return Color(v * 0.92, v * 0.98, v, 1.0)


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
		Kind.STONES, Kind.STONES_2:
			_stones(b, kind == Kind.STONES_2)
		Kind.PIER:
			var y := -STAKE_DEEP
			for k in 5:
				var h := (MESH_H + STAKE_DEEP) / 5.0
				var w := (0.36 if k % 2 == 0 else 0.32) + (0.06 if k == 4 else 0.0)
				b.box(Vector3(0, y, 0), Vector3(w, h + 0.004, w), BuildingGen.Mat.ASHLAR)
				y += h
		Kind.ARCH, Kind.ARCH_S:
			_arch(b, ARCH_SMALL if kind == Kind.ARCH_S else ARCH_ROAD)
		Kind.DOOR:
			# 1 x 1 from the hinge along +X: boards, two bars across, a brace.
			for k in 4:
				b.box(Vector3(0.125 + 0.25 * k, 0.03, 0), Vector3(0.24, 0.94 + 0.025 * (k % 2), 0.05), BuildingGen.Mat.PLANKS)
			for y: float in [0.2, 0.74]:
				b.box(Vector3(0.48, y, 0), Vector3(0.94, 0.075, 0.1), BuildingGen.Mat.METAL)
	return b.commit(_material())


## A gate's arch, true to size, its middle over the origin, along X: blocks from
## the arch's curve up to its top, a course of flat stones over them.
static func _arch(b: BuildingGen._B, spec: Dictionary) -> void:
	var half: float = float(spec.w) * 0.5 - 0.17 * float(spec.wide)
	var n := 6
	var step := half * 2.0 / n
	for k in n:
		var x := -half + step * (k + 0.5)
		var under := lerpf(spec.spring, spec.crown, sqrt(maxf(1.0 - pow(x / half, 2.0), 0.0)))
		b.box(Vector3(x, under, 0), Vector3(step + 0.004, float(spec.top) - under, float(spec.deep) - 0.03 * (k % 2)), BuildingGen.Mat.ASHLAR)
	var cap := half * 2.0 / 3.0
	for k in 3:
		b.box(Vector3(cap * (k - 1), float(spec.top) - 0.01, 0), Vector3(cap - 0.015, 0.1, float(spec.deep) + 0.1), BuildingGen.Mat.ASHLAR)


## A piece of dry stone wall, 2 MESH_H high, a bit longer than SPACING so that it
## runs into the next: courses of rough stones, wider at the foot, capped with one
## set on edge. `other`: laid the other way. (Its upper half alone is a wall too,
## the one that shows where it is cut down.)
static func _stones(b: BuildingGen._B, other: bool) -> void:
	var y := -STAKE_DEEP
	var rows := [0.36, 0.34, 0.32, 0.28, 0.4, 0.3, 0.27, 0.24]
	var deeps := [0.52, 0.5, 0.475, 0.445, 0.42, 0.375, 0.33, 0.285]
	for k in rows.size():
		var h: float = rows[k]
		var side := (0.02 if (k % 2 == 0) != other else -0.02)
		b.box(Vector3(side * 0.6, y, side), Vector3(0.27 + 0.02 * ((k + int(other)) % 2), h + 0.004, deeps[k]), BuildingGen.Mat.ASHLAR)
		y += h
	b.box(Vector3(0.01 if other else -0.01, y, 0), Vector3(0.17 if other else 0.21, MESH_H * 2.0 - y + (0.05 if other else 0.0), 0.33), BuildingGen.Mat.ASHLAR)


## The road wood's material (world units, no outline, light wrapped round)
## in WOOD.
static func _material() -> ShaderMaterial:
	if _wood == null:
		_wood = RoadBoards._material().duplicate() as ShaderMaterial
		_wood.set_shader_parameter("timber", WOOD)
	return _wood
