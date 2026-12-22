class_name GridGround
extends LevelGround
## A hand-built level's ground, described with shapes: a flat floor (height
## `base_height`) inside `bounds`, raised platforms the player rides up onto (discs and
## boxes: a dais, steps, a terrace, a bridge's deck) and solids he rides
## around (circles and boxes: pillars, walls, rails). Warm spots (fires)
## heal him faster.
##
## Levels may stack. A raised shape is a solid block from its top down to
## its `bottom` - by default all the way down, nothing walkable beneath it;
## a bridge's deck has its bottom just under the deck, and the player rides
## on beneath it. A solid stands from `lo` to `hi` - by default at every
## height; a bridge's rails stand on the deck and stop only those up there.
## Where surfaces lie one above another, the ground is the highest within a
## step of `ref_node`'s height (the player; without one simply the highest).
##
## Props add their own shapes: nodes in group &"ground_shape" with
## add_to_ground(ground) (Level calls them). bake() once after the last one.
## Paths: A* over CELL-sized cells and the surfaces in each (neighbours a
## step apart at most), every solid grown by the rider's RADIUS, then pulled
## straight wherever the rider could ride straight on.

## Path grid cell (world units).
const CELL := 0.25
## How far the rider keeps from solids (half his figure's width).
const RADIUS := 0.5
## How far a click into a solid looks for the nearest free cell (cells).
const SNAP_RINGS := 24
## The most the ground rises or falls from one spot to the next as he rides.
const STEP := 0.65
## The room he needs above a surface to ride there.
const HEADROOM := 2.2
## Shapes are looked up in square buckets this big (world units).
const BUCKET := 4.0

## Where the floor is: outside it nothing is walkable.
var bounds := Rect2(-20, -20, 40, 40)
var base_height := 0.0
## Camera pan radius (Level sets it).
var pan_extent := 20.0
## Whose height picks among stacked surfaces (the player).
var ref_node: Node3D

## {kind: &"circle" / &"box", c: Vector2, r: float, half: Vector2, angle: float, lo, hi}
var _solids: Array[Dictionary] = []
## Same shapes, plus h: float (their top) and bottom.
var _raised: Array[Dictionary] = []
## [Vector3(x, z, radius)]
var _warm: Array[Vector3] = []
var _raised_buckets := {}    # Vector2i -> Array[int]
var _astar := AStar2D.new()
var _origin := Vector2i.ZERO
var _size := Vector2i.ZERO
var _cell_ids: Array = []    # per cell: PackedInt32Array of path points
var _point_h := PackedFloat32Array()
var _min_h := INF
var _max_h := -INF
var _last_hit := Vector3(INF, 0.0, INF)


func add_solid_circle(c: Vector2, r: float, lo := -INF, hi := INF) -> void:
	_solids.append({kind = &"circle", c = c, r = r, lo = lo, hi = hi})


## A closed, possibly concave footprint, such as an irregular pond.
func add_solid_polygon(points: PackedVector2Array, lo := -INF, hi := INF) -> void:
	if points.size() < 3:
		return
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	_solids.append({kind = &"polygon", c = box.get_center(), half = box.size * 0.5, points = points, lo = lo, hi = hi})


## A solid box: `half` its half size, turned `angle` (radians, as a node's
## rotation.y: positive turns +x toward -z), standing from lo to hi.
func add_solid_box(c: Vector2, half: Vector2, angle := 0.0, lo := -INF, hi := INF) -> void:
	_solids.append({kind = &"box", c = c, half = half, angle = angle, lo = lo, hi = hi})


func add_raised_disc(c: Vector2, r: float, h: float, bottom := -INF) -> void:
	_add_raised({kind = &"circle", c = c, r = r, h = h, bottom = bottom})


func add_raised_box(c: Vector2, half: Vector2, h: float, angle := 0.0, bottom := -INF) -> void:
	_add_raised({kind = &"box", c = c, half = half, angle = angle, h = h, bottom = bottom})


func _add_raised(s: Dictionary) -> void:
	var i := _raised.size()
	_raised.append(s)
	_max_h = maxf(_max_h, s.h)
	_min_h = minf(_min_h, s.h)
	var lo := _bucket_of(s.c - Vector2.ONE * _reach(s))
	var hi := _bucket_of(s.c + Vector2.ONE * _reach(s))
	for by in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			var key := Vector2i(bx, by)
			if not _raised_buckets.has(key):
				_raised_buckets[key] = []
			_raised_buckets[key].append(i)


func add_warm_spot(c: Vector2, r: float) -> void:
	_warm.append(Vector3(c.x, c.y, r))


# --- Surfaces -----------------------------------------------------------------

## The surfaces at p: [[top, bottom], ...] - the floor (0) first.
func _surfaces_at(p: Vector2) -> Array:
	var out := [[base_height, -INF]]
	for i: int in _raised_buckets.get(_bucket_of(p), []):
		var s: Dictionary = _raised[i]
		if _inside(s, p, 0.0):
			out.append([s.h, s.bottom])
	return out


## The heights one can stand at among `surf` ([[top, bottom], ...]),
## lowest first: not inside another's block, and not just under a higher
## one within a step (from there the rider is always up on that one).
static func _open(surf: Array) -> PackedFloat32Array:
	var hs: Array[float] = []
	for s in surf:
		var h: float = s[0]
		var ok := true
		for o in surf:
			if o[0] > h + STEP and o[1] < h + HEADROOM:
				ok = false
				break
		if ok:
			hs.append(h)
	hs.sort()
	var out := PackedFloat32Array()
	for i in hs.size():
		var h := hs[i]
		if i + 1 < hs.size() and hs[i + 1] <= h + STEP:
			continue
		out.append(h)
	return out


func _ref_height() -> float:
	if ref_node and is_instance_valid(ref_node) and ref_node.is_inside_tree():
		return ref_node.global_position.y - 0.05
	return INF


## Of the heights `hs` (lowest first), the one a rider at `ref` stands on:
## the highest within a step above him, else the lowest.
static func _pick(hs: PackedFloat32Array, ref: float) -> float:
	var best := -INF
	for h in hs:
		if h <= ref + STEP and h > best:
			best = h
	return best if best > -INF else (hs[0] if hs.size() > 0 else 0.0)


func height_at(p: Vector2) -> float:
	return _pick(_open(_surfaces_at(p)), _ref_height())


## The floor at p that someone standing at height `ref` is on - for
## figures other than the player (height_at goes by the player's height).
func height_near(p: Vector2, ref: float) -> float:
	return _pick(_open(_surfaces_at(p)), ref)


func height_range() -> Vector2:
	return Vector2(minf(base_height, _min_h), maxf(base_height, _max_h))


## Where a ray (world space) first meets a surface from above, or null.
func raycast(origin: Vector3, dir: Vector3) -> Variant:
	if dir.y > -1e-4:
		return null
	var heights := height_range()
	var t := maxf((heights.y + 0.5 - origin.y) / dir.y, 0.0)
	var t_end := (heights.x - 0.5 - origin.y) / dir.y
	var dt := 0.06 / maxf(Vector2(dir.x, dir.z).length(), absf(dir.y))
	var prev_y := origin.y + dir.y * t
	while t <= t_end:
		t += dt
		var p := origin + dir * t
		var hs := _open(_surfaces_at(Vector2(p.x, p.z)))
		for i in range(hs.size() - 1, -1, -1):
			if hs[i] <= prev_y + 1e-4 and hs[i] >= p.y - 1e-4:
				_last_hit = Vector3(p.x, hs[i], p.z)
				return _last_hit
		prev_y = p.y
	return null


# --- Paths --------------------------------------------------------------------

## Builds the path graph from the shapes (call after the last add_*).
func bake() -> void:
	_origin = Vector2i(floori(bounds.position.x / CELL), floori(bounds.position.y / CELL))
	_size = Vector2i(ceili(bounds.size.x / CELL), ceili(bounds.size.y / CELL))
	var n := _size.x * _size.y
	# Each cell's surfaces, from the raised shapes over it.
	var surf: Array = []
	surf.resize(n)
	for s in _raised:
		for i in _cells_of(s, 0.0):
			if surf[i] == null:
				surf[i] = [[base_height, -INF]]
			surf[i].append([s.h, s.bottom])
	# Solids: at every height (the cell is shut), or from lo to hi.
	var shut := PackedByteArray()
	shut.resize(n)
	var ranged: Array = []
	ranged.resize(n)
	for s in _solids:
		var every: bool = s.lo == -INF and s.hi == INF
		for i in _cells_of(s, RADIUS):
			if every:
				shut[i] = 1
			else:
				if ranged[i] == null:
					ranged[i] = []
				ranged[i].append(Vector2(s.lo, s.hi))
	# A path point for each surface a rider fits on, in each open cell.
	_astar.clear()
	_point_h = PackedFloat32Array()
	_cell_ids = []
	_cell_ids.resize(n)
	var floor_only := [[base_height, -INF]]
	var id := 0
	for i in n:
		var ids := PackedInt32Array()
		if shut[i] == 0:
			var p := _center_of(Vector2i(i % _size.x, i / _size.x) + _origin)
			for h in _open(surf[i] if surf[i] != null else floor_only):
				var blocked := false
				if ranged[i] != null:
					for r: Vector2 in ranged[i]:
						if r.x < h + HEADROOM and r.y > h + 0.3:
							blocked = true
							break
				if blocked:
					continue
				_astar.add_point(id, p)
				_point_h.append(h)
				ids.append(id)
				id += 1
		_cell_ids[i] = ids
	# Neighbours a step apart at most; diagonals only past two open sides.
	for y in _size.y:
		for x in _size.x:
			var here: PackedInt32Array = _cell_ids[y * _size.x + x]
			for a in here:
				var h := _point_h[a]
				var right := _near(x + 1, y, h)
				var down := _near(x, y + 1, h)
				if right >= 0:
					_astar.connect_points(a, right)
				if down >= 0:
					_astar.connect_points(a, down)
				if right >= 0 and down >= 0:
					var d := _near(x + 1, y + 1, h)
					if d >= 0:
						_astar.connect_points(a, d)
				var left := _near(x - 1, y, h)
				if left >= 0 and down >= 0:
					var d := _near(x - 1, y + 1, h)
					if d >= 0:
						_astar.connect_points(a, d)


## The path point in cell (x, y) a step from height h, or -1.
func _near(x: int, y: int, h: float) -> int:
	if x < 0 or y < 0 or x >= _size.x or y >= _size.y:
		return -1
	for b in _cell_ids[y * _size.x + x]:
		if absf(_point_h[b] - h) <= STEP + 0.001:
			return b
	return -1


func walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var h0 := height_at(from)
	# A click on the ground: its surface; else the one he'd reach from here.
	var h1 := _last_hit.y if Vector2(_last_hit.x, _last_hit.z).distance_to(to) < 0.05 else height_at(to)
	return _walk_path(from, h0, to, h1)


## As walk_path, from and to on the floors their heights give: for figures
## other than the player (walk_path goes by the player's floor).
func walk_path_between(from: Vector3, to: Vector3) -> PackedVector2Array:
	var f := Vector2(from.x, from.z)
	var t := Vector2(to.x, to.z)
	return _walk_path(f, height_near(f, from.y), t, height_near(t, to.y))


func _walk_path(from: Vector2, h0: float, to: Vector2, h1: float) -> PackedVector2Array:
	var a := _point_near(from, h0)
	var b := _point_near(to, h1)
	if a < 0 or b < 0:
		return PackedVector2Array()
	var goal := Vector3(to.x, _point_h[b], to.y) if _cell_of(to) == _cell_of(_astar.get_point_position(b)) \
		else _pos3(b)
	var start := Vector3(from.x, h0, from.y)
	if _segment_clear(start, goal):
		return PackedVector2Array([Vector2(goal.x, goal.z)])
	var ids := _astar.get_id_path(a, b, true)
	if ids.is_empty():
		return PackedVector2Array()
	var pts: Array[Vector3] = []
	for i in ids:
		pts.append(_pos3(i))
	if ids[ids.size() - 1] == b:
		pts[pts.size() - 1] = goal
	# Pull it straight: from each corner, on to the farthest point in reach.
	var out := PackedVector2Array()
	var at := start
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not _segment_clear(at, pts[j]):
			j -= 1
		out.append(Vector2(pts[j].x, pts[j].z))
		at = pts[j]
		i = j + 1
	return out


func _pos3(id: int) -> Vector3:
	var p := _astar.get_point_position(id)
	return Vector3(p.x, _point_h[id], p.y)


## The path point nearest p on (a step from) height h; failing that, the
## nearest at any height. -1: none in reach.
func _point_near(p: Vector2, h: float) -> int:
	var c := _cell_of(p) - _origin
	var any := -1
	var any_d := INF
	for r in SNAP_RINGS:
		var best := -1
		var best_d := INF
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) != r or x < 0 or y < 0 or x >= _size.x or y >= _size.y:
					continue
				for id in _cell_ids[y * _size.x + x]:
					var d := Vector2(x - c.x, y - c.y).length_squared()
					if absf(_point_h[id] - h) <= STEP + 0.001:
						if d < best_d:
							best_d = d
							best = id
					elif d < any_d:
						any_d = d
						any = id
		if best >= 0:
			return best
	return any


## Whether the rider could ride straight from a to b (heights: the surfaces
## he is on) - picking his ground as he goes, never a step up or down too
## far, nowhere shut.
func _segment_clear(a: Vector3, b: Vector3) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var n := maxi(1, ceili(flat.length() / (CELL * 0.5)))
	var cur := a.y
	for k in range(1, n + 1):
		var q := Vector2(a.x, a.z) + flat * (float(k) / n)
		var c := _cell_of(q) - _origin
		if c.x < 0 or c.y < 0 or c.x >= _size.x or c.y >= _size.y:
			return false
		var next := -INF
		for id in _cell_ids[c.y * _size.x + c.x]:
			var h := _point_h[id]
			if h <= cur + STEP + 0.001 and h > next:
				next = h
		if next == -INF or next < cur - STEP - 0.001:
			return false
		cur = next
	return absf(cur - b.y) <= STEP


func is_warm(p: Vector2) -> bool:
	for w in _warm:
		if p.distance_to(Vector2(w.x, w.y)) < w.z:
			return true
	return false


func extent() -> float:
	return pan_extent


## Whether the rider could go straight from a to b on the ground he'd be on.
func line_clear(a: Vector2, b: Vector2) -> bool:
	return _segment_clear(Vector3(a.x, height_at(a), a.y), Vector3(b.x, height_at(b), b.y))


func is_walkable(p: Vector2) -> bool:
	var c := _cell_of(p) - _origin
	if c.x < 0 or c.y < 0 or c.x >= _size.x or c.y >= _size.y:
		return false
	var h := height_at(p)
	for id in _cell_ids[c.y * _size.x + c.x]:
		if absf(_point_h[id] - h) <= 0.01:
			return true
	return false


# --- Cells and shapes ---------------------------------------------------------

## The cells (indices, inside the bounds) whose centers lie within `grow`
## of shape s.
func _cells_of(s: Dictionary, grow: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var reach := _reach(s) + grow
	var lo := _cell_of(s.c - Vector2.ONE * reach) - _origin
	var hi := _cell_of(s.c + Vector2.ONE * reach) - _origin
	for y in range(maxi(lo.y, 0), mini(hi.y + 1, _size.y)):
		for x in range(maxi(lo.x, 0), mini(hi.x + 1, _size.x)):
			if _inside(s, _center_of(Vector2i(x, y) + _origin), grow):
				out.append(y * _size.x + x)
	return out


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _center_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _bucket_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / BUCKET), floori(p.y / BUCKET))


## How far a shape reaches from its center at most.
func _reach(s: Dictionary) -> float:
	return s.r if s.kind == &"circle" else (s.half as Vector2).length()


## Whether p lies within `grow` of shape s.
func _inside(s: Dictionary, p: Vector2, grow: float) -> bool:
	if s.kind == &"circle":
		return p.distance_to(s.c) < s.r + grow
	if s.kind == &"polygon":
		var points: PackedVector2Array = s.points
		if Geometry2D.is_point_in_polygon(p, points):
			return true
		for i in points.size():
			var nearest := Geometry2D.get_closest_point_to_segment(p, points[i], points[(i + 1) % points.size()])
			if p.distance_squared_to(nearest) < grow * grow:
				return true
		return false
	# Into the box's own frame (rotation.y turns +x toward -z, i.e. map y).
	var q: Vector2 = (p - s.c).rotated(s.angle)
	var half: Vector2 = s.half
	return absf(q.x) < half.x + grow and absf(q.y) < half.y + grow
