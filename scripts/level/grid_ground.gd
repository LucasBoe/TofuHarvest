class_name GridGround
extends LevelGround
## A hand-built level's ground, described with shapes: a flat floor (height
## 0) inside `bounds`, raised platforms the player rides up onto (discs and
## boxes: a dais, steps) and solids he rides around (circles and boxes:
## pillars, walls, tree trunks). Warm spots (fires) heal him faster.
##
## Props add their own shapes: nodes in group &"ground_shape" with
## add_to_ground(ground) (Level calls them). bake() once after the last one.
## Paths: A* (AStarGrid2D) over CELL-sized cells, every solid grown by the
## rider's RADIUS, then pulled straight wherever nothing is in the way.

## Path grid cell (world units).
const CELL := 0.25
## How far the rider keeps from solids (half his figure's width).
const RADIUS := 0.5
## How far a click into a solid looks for the nearest free cell (cells).
const SNAP_RINGS := 24

## Where the floor is: outside it nothing is walkable.
var bounds := Rect2(-20, -20, 40, 40)
## Camera pan radius (Level sets it).
var pan_extent := 20.0

## {kind: &"circle" / &"box", c: Vector2, r: float, half: Vector2, angle: float}
var _solids: Array[Dictionary] = []
## Same shapes, plus h: float (their top).
var _raised: Array[Dictionary] = []
## [Vector3(x, z, radius)]
var _warm: Array[Vector3] = []
var _astar := AStarGrid2D.new()
var _origin := Vector2i.ZERO
var _max_h := 0.0


func add_solid_circle(c: Vector2, r: float) -> void:
	_solids.append({kind = &"circle", c = c, r = r})


## A solid box: `half` its half size, turned `angle` (radians, as a node's
## rotation.y: positive turns +x toward -z).
func add_solid_box(c: Vector2, half: Vector2, angle := 0.0) -> void:
	_solids.append({kind = &"box", c = c, half = half, angle = angle})


func add_raised_disc(c: Vector2, r: float, h: float) -> void:
	_raised.append({kind = &"circle", c = c, r = r, h = h})
	_max_h = maxf(_max_h, h)


func add_raised_box(c: Vector2, half: Vector2, h: float, angle := 0.0) -> void:
	_raised.append({kind = &"box", c = c, half = half, angle = angle, h = h})
	_max_h = maxf(_max_h, h)


func add_warm_spot(c: Vector2, r: float) -> void:
	_warm.append(Vector3(c.x, c.y, r))


## Builds the path grid from the shapes (call after the last add_*).
func bake() -> void:
	_origin = Vector2i(floori(bounds.position.x / CELL), floori(bounds.position.y / CELL))
	var size := Vector2i(ceili(bounds.size.x / CELL), ceili(bounds.size.y / CELL))
	_astar.region = Rect2i(_origin, size)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	# Only the cells under each solid's bounding box get tested.
	for s in _solids:
		var reach := _reach(s) + RADIUS
		var lo := _cell_of(s.c - Vector2.ONE * reach)
		var hi := _cell_of(s.c + Vector2.ONE * reach)
		for y in range(maxi(lo.y, _origin.y), mini(hi.y + 1, _origin.y + size.y)):
			for x in range(maxi(lo.x, _origin.x), mini(hi.x + 1, _origin.x + size.x)):
				if _inside(s, _center_of(Vector2i(x, y)), RADIUS):
					_astar.set_point_solid(Vector2i(x, y))


func height_at(p: Vector2) -> float:
	var h := 0.0
	for s in _raised:
		if s.h > h and _inside(s, p, 0.0):
			h = s.h
	return h


func height_range() -> Vector2:
	return Vector2(0.0, _max_h)


func walk_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a: Variant = _free_cell(_cell_of(from))
	var b: Variant = _free_cell(_cell_of(to))
	if a == null or b == null:
		return PackedVector2Array()
	var goal := to if _cell_of(to) == b else _center_of(b)
	if line_clear(from, goal):
		return PackedVector2Array([goal])
	var cells := _astar.get_id_path(a, b, true)
	if cells.is_empty():
		return PackedVector2Array()
	var pts := PackedVector2Array()
	for c in cells:
		pts.append(_center_of(c))
	pts[pts.size() - 1] = goal if cells[cells.size() - 1] == b else pts[pts.size() - 1]
	# Pull it straight: from each corner, on to the farthest point in sight.
	var out := PackedVector2Array()
	var at := from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not line_clear(at, pts[j]):
			j -= 1
		out.append(pts[j])
		at = pts[j]
		i = j + 1
	return out


func is_warm(p: Vector2) -> bool:
	for w in _warm:
		if p.distance_to(Vector2(w.x, w.y)) < w.z:
			return true
	return false


func extent() -> float:
	return pan_extent


## Whether the rider could go straight from a to b (no solid cell between).
func line_clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / (CELL * 0.5))
	for k in range(1, n + 1):
		var c := _cell_of(a.lerp(b, float(k) / n))
		if not _astar.is_in_boundsv(c) or _astar.is_point_solid(c):
			return false
	return true


func is_walkable(p: Vector2) -> bool:
	var c := _cell_of(p)
	return _astar.is_in_boundsv(c) and not _astar.is_point_solid(c)


## The nearest free cell to `c` (itself if free), or null.
func _free_cell(c: Vector2i) -> Variant:
	if _astar.is_in_boundsv(c) and not _astar.is_point_solid(c):
		return c
	for r in range(1, SNAP_RINGS):
		var best: Variant = null
		var best_d := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := c + Vector2i(x, y)
				if _astar.is_in_boundsv(q) and not _astar.is_point_solid(q):
					var d := Vector2(x, y).length_squared()
					if d < best_d:
						best_d = d
						best = q
		if best != null:
			return best
	return null


func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _center_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


## How far a shape reaches from its center at most.
func _reach(s: Dictionary) -> float:
	return s.r if s.kind == &"circle" else (s.half as Vector2).length()


## Whether p lies within `grow` of shape s.
func _inside(s: Dictionary, p: Vector2, grow: float) -> bool:
	if s.kind == &"circle":
		return p.distance_to(s.c) < s.r + grow
	# Into the box's own frame (rotation.y turns +x toward -z, i.e. map y).
	var q: Vector2 = (p - s.c).rotated(s.angle)
	var half: Vector2 = s.half
	return absf(q.x) < half.x + grow and absf(q.y) < half.y + grow
