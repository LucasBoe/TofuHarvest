class_name WorldPaths
extends RefCounted
## Walking paths on an A* grid (workers: the settlement area; the player:
## the whole playable map with forests blocked too).
## Blocked: water (rivers, ponds), building and deco footprints and the fire ring;
## optionally forest and everything outside the playable cells.
## Built roads are cheaper to walk, so workers prefer them. Found paths are
## smoothed (string pulling over the grid), so walkers go straight wherever
## nothing is in the way instead of zig-zagging along cells.

const STEP := 0.4
## true: no straight-line fallback; unreachable targets snap to the nearest
## reachable cell (the player must never end up in a river or a forest).
var strict := false
var _step := STEP
## Cost of open ground vs. roads (roads = 1.0, keeps the heuristic admissible).
const GROUND_COST := 1.6

var _grid := AStarGrid2D.new()
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO


## `bounds`: the area (map space) to cover. `overlay`: slow ground (lush
## forest, swamp) costs more; with `block_forest` dark forest is blocked
## (except clearings). `playable_only`: block the rim.
func build(gen: WorldGenerator, village: WorldVillage, bounds: Rect2, step := STEP,
		overlay: WorldOverlay = null, block_forest := false, playable_only := false) -> void:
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
	_grid.fill_weight_scale_region(_grid.region, GROUND_COST)
	var water := gen.settings.water_level + 0.12
	for y in _size.y:
		for x in _size.x:
			var p := _world(Vector2i(x, y))
			var solid := gen.surface_at(p) < water or gen.water_at(p) > -INF
			if not solid and playable_only:
				var id := gen.cell_at(p)
				solid = id < 0 or not gen.cells[id].playable
			if not solid and overlay and block_forest and overlay.sample_biome(p).r > 0.45 \
					and overlay.sample_biome2(p).r < 0.3:
				solid = true
				for cs: Array in village.clear_spots:
					if p.distance_to(cs[0]) < cs[1]:
						solid = false
			if solid:
				_grid.set_point_solid(Vector2i(x, y))
			elif overlay:
				# Lush forest and swamp: crossable but slow, so paths go
				# around them when that is quicker.
				var f := overlay.walk_factor(p)
				if f < 0.98:
					_grid.set_point_weight_scale(Vector2i(x, y), GROUND_COST / f)
	for b in village.buildings:
		var grown := Geometry2D.offset_polygon(b.footprint, 0.2)
		if not grown.is_empty():
			_fill_poly(grown[0])
	for fp in village.deco_footprints:
		_fill_poly(fp)
	# Roads: cheaper (and never blocked).
	var half := gen.settings.road_width * 0.5
	for e: int in gen.roads:
		var line: PackedVector2Array = gen.road_edge_line[e]
		for k in line.size() - 1:
			var a := line[k]
			var bb := line[k + 1]
			var n := maxi(1, ceili(a.distance_to(bb) / (_step * 0.5)))
			for i in n + 1:
				_mark_road(a.lerp(bb, float(i) / n), half)


## Keep a position on walkable ground, snapping only when its grid cell is blocked.
func walkable_position(p: Vector2) -> Vector2:
	var cell := _cell(p)
	var free := _free_near(cell)
	return _world(free) if free.x >= 0 and free != cell else p


## Waypoints from a to b (excluding a, ending exactly at b). Falls back to a
## straight line when no path exists.
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ia := _free_near(_cell(a))
	var ib := _free_near(_cell(b), 30 if strict else 8)
	if ia.x < 0 or ib.x < 0:
		return PackedVector2Array() if strict else PackedVector2Array([b])
	var ids := _grid.get_id_path(ia, ib, true)
	if ids.size() < 2:
		return PackedVector2Array() if strict else PackedVector2Array([b])
	var out := PackedVector2Array()
	if strict:
		out.append(_world(ids[0])) # start via the cell center: never clip a corner
	var i := 0
	while i < ids.size() - 1:
		var j := ids.size() - 1
		while j > i + 1 and not _clear(ids[i], ids[j]):
			j -= 1
		out.append(_world(ids[j]))
		i = j
	# End exactly on the clicked spot - unless that is blocked (strict), or
	# only part of the way was reachable: then stop at the reachable cell.
	if ids[ids.size() - 1] == ib and not (strict and _grid.is_point_solid(_cell(b))):
		out[out.size() - 1] = b
	return out


func _cell(p: Vector2) -> Vector2i:
	var c := ((p - _origin) / _step).floor()
	return Vector2i(clampi(int(c.x), 0, _size.x - 1), clampi(int(c.y), 0, _size.y - 1))


func _world(c: Vector2i) -> Vector2:
	return _origin + (Vector2(c) + Vector2(0.5, 0.5)) * _step


## Nearest walkable cell (doors sit right next to blocked footprints).
func _free_near(c: Vector2i, max_r := 8) -> Vector2i:
	if not _grid.is_point_solid(c):
		return c
	for r in range(1, max_r):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := c + Vector2i(dx, dy)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					return q
	return Vector2i(-1, -1)


## Straight line between two cells is walkable: no blocked cell within a
## margin of the line (so it never cuts a corner into water or woods), and no
## slower ground than at its ends (so smoothing never cuts through a swamp).
func _clear(a: Vector2i, b: Vector2i) -> bool:
	var limit := maxf(_grid.get_point_weight_scale(a), _grid.get_point_weight_scale(b)) + 0.05
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 3
	for i in range(1, n):
		var q := Vector2(a).lerp(Vector2(b), float(i) / n)
		for o: Vector2 in [Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
			var c := Vector2i((q + o).round())
			if not _grid.is_in_boundsv(c) or _grid.is_point_solid(c) or _grid.get_point_weight_scale(c) > limit:
				return false
	return true


func _fill_poly(poly: PackedVector2Array) -> void:
	var lo := poly[0]
	var hi := poly[0]
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var c0 := _cell(lo)
	var c1 := _cell(hi)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			if Geometry2D.is_point_in_polygon(_world(Vector2i(x, y)), poly):
				_grid.set_point_solid(Vector2i(x, y))


func _mark_road(p: Vector2, half: float) -> void:
	var r := ceili(half / _step)
	var c := _cell(p)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := c + Vector2i(dx, dy)
			if _grid.is_in_boundsv(q) and _world(q).distance_to(p) <= half:
				_grid.set_point_solid(q, false)
				_grid.set_point_weight_scale(q, 1.0)
