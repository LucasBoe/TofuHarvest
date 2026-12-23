extends RefCounted
## Aremol's walks for its townsfolk (HamletFolk; no class_name, preloaded):
## a grid of points over the town's decks and gangways every STEP m (where
## the lord's walk grid lets one stand), their ways between neighbours.
## Under a townhouse's roof a point costs UNDER_COST, hidden behind one from
## the camera (a house within HIDE_REACH m on the camera side) HIDDEN_COST:
## the folk keep to the open walks the eye sees - the camera-facing deck
## edges, the gangways, the piers, the square - and only go under or behind
## the houses where there is no other way. `seen`: the points in sight.
## (The roofs hid two thirds of the town's people, 2026-12-23.)

const STEP := 0.6
const UNDER_COST := 30.0
const HIDDEN_COST := 3.0
## (A figure's head still shows over the eaves a step behind a house.)
const HIDE_REACH := 3.0

var seen := PackedVector2Array()
var _astar := AStar2D.new()
var _origin := Vector2.ZERO
var _w := 0
var _h := 0
## Per grid cell: 0 open and in sight, 1 behind a house, 2 under a roof.
var _shade := PackedByteArray()


## Over `area` of `gen`'s decks; `houses` the townhouses (Village.town_houses),
## `to_cam` the camera's side on the ground (ZERO: none - nothing hidden).
func build(gen: LandGenerator, houses: Array[Dictionary], paths: WalkPaths, to_cam: Vector2, area: Rect2) -> void:
	_origin = area.position
	_w = int(ceil(area.size.x / STEP)) + 1
	_h = int(ceil(area.size.y / STEP)) + 1
	var roof := PackedByteArray()
	roof.resize(_w * _h)
	for h in houses:
		if not h.has("poly"):
			continue
		var poly: PackedVector2Array = h.poly
		var box := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			box = box.expand(q)
		var a := _cell(box.position)
		var b := _cell(box.end)
		for y in range(maxi(a.y, 0), mini(b.y + 1, _h)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, _w)):
				if Geometry2D.is_point_in_polygon(_at(x, y), poly):
					roof[y * _w + x] = 1
	_shade.resize(_w * _h)
	var reach := int(ceil(HIDE_REACH / (STEP * 0.5)))
	for y in _h:
		for x in _w:
			var p := _at(x, y)
			if not gen.near_deck(p, 0.0) or paths.walkable_position(p).distance_to(p) > 0.05:
				continue
			var i := y * _w + x
			var cost := 1.0
			if roof[i] == 1:
				_shade[i] = 2
				cost = UNDER_COST
			else:
				for k in range(1, reach + 1) if to_cam != Vector2.ZERO else []:
					var c := _cell(p + to_cam * (k * STEP * 0.5))
					if c.x >= 0 and c.y >= 0 and c.x < _w and c.y < _h and roof[c.y * _w + c.x] == 1:
						_shade[i] = 1
						cost = HIDDEN_COST
						break
				if _shade[i] == 0:
					seen.append(p)
			_astar.add_point(i, p, cost)
	for y in _h:
		for x in _w:
			var i := y * _w + x
			if not _astar.has_point(i):
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var n := Vector2i(x, y) + o
				if n.x < 0 or n.x >= _w or n.y >= _h:
					continue
				var j := n.y * _w + n.x
				if _astar.has_point(j) and gen.near_deck((_at(x, y) + _at(n.x, n.y)) * 0.5, 0.0):
					_astar.connect_points(i, j)


## A way from a to b over the town's walks (empty if either lies off them).
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _astar.get_point_count() == 0:
		return PackedVector2Array()
	var ia := _astar.get_closest_point(a)
	var ib := _astar.get_closest_point(b)
	if _astar.get_point_position(ia).distance_to(a) > 1.5 or _astar.get_point_position(ib).distance_to(b) > 1.5:
		return PackedVector2Array()
	var way := _astar.get_point_path(ia, ib)
	if way.is_empty():
		return way
	way.append(b)
	return way


## p is out in the open, seen from the camera.
func in_sight(p: Vector2) -> bool:
	var c := _cell(p)
	if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
		return true
	return _shade[c.y * _w + c.x] == 0


## Of `seen`, a spread: none nearer than `gap` to another, at most `most`.
func spread(gap: float, most: int, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pool := Array(seen)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var out := PackedVector2Array()
	for p: Vector2 in pool:
		var free := true
		for q in out:
			if q.distance_to(p) < gap:
				free = false
				break
		if free:
			out.append(p)
			if out.size() >= most:
				break
	return out


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(roundi((p.x - _origin.x) / STEP), roundi((p.y - _origin.y) / STEP))


func _at(x: int, y: int) -> Vector2:
	return _origin + Vector2(x, y) * STEP
