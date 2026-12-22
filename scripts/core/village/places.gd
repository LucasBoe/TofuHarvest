class_name Places
extends RefCounted
## The other places of a map the player can come to run (LandSettings.places;
## Chapter II: the Refuge, the Quarry). Planned and built
## with the map, closed to building until they join (Land.join_place); then
## their buildings and cells are a Settlement's.
##   {title, at: Vector2 (cells from the map's middle),
##    cells: [[building, ...], ...]   what stands in each cell, the fire's first,
##    hamlet: true                    instead of `at`: the walled town already
##                                    there (Village.hamlet_ids); `cells`:
##                                    what stands in it (none: Village.HAMLET),
##    side: Vector2                   the cells after the first rather lie this
##                                    way from it (map, length below 1),
##    crafts: ["carpenter", ...], people: 4, stock: {good: amount},
##    crowded: true                   people beyond its beds come too, and
##                                    sleep out of doors (Villagers.sleep_spots)}
## Village.places keeps each with what became of it: ids, center, buildings,
## fire, spawn, deco (its solid ground), joined.

## How far from `at` (cells) its first cell may lie.
const REACH := 2.0
## The quarry turns with the rock wall behind it, to the camera.
const WALL_YAW := deg_to_rad(30.0)
## Room for a fire put into a town that stands (share of the cell size).
const FIRE_ROOM := [0.17, 0.14, 0.11]


static func plan(v: Village, taken: Dictionary) -> void:
	v.places.clear()
	v.closed_ids.clear()
	v.shared = false
	var cs := v.gen.settings.cell_size
	for def: Dictionary in v.gen.settings.places:
		var pl := def.duplicate(true)
		pl.merge({"joined": false, "buildings": [] as Array[PlacedBuilding], "deco": [], "fire": Vector2.INF,
			"spawn": Vector2.INF, "ids": PackedInt32Array(), "center": Vector2.ZERO}, true)
		if bool(def.get("hamlet", false)):
			if v.hamlet_ids.is_empty():
				continue
			pl.ids = v.hamlet_ids.duplicate()
			pl.center = v.hamlet_center
			v.places.append(pl)
			continue
		var at: Vector2 = def.at * cs
		var first := -1
		for c in v.gen.cells:
			if _open(v, c, taken) and c.land_share >= 0.999 and c.centroid.distance_to(at) < cs * REACH \
					and (first < 0 or c.centroid.distance_to(at) < v.gen.cells[first].centroid.distance_to(at)):
				first = c.id
		if first < 0:
			push_warning("Places: no room for %s" % def.title)
			continue
		var level := _level(v, first)
		var side: Vector2 = def.get("side", Vector2.ZERO)
		var ids: Array[int] = []
		for list: Array in def.cells:
			var wood := list.has("woodcamp")
			var rock := list.has("quarry")
			var id := first
			if not ids.is_empty():
				id = v._pick_adjacent(ids, taken, func(c: Cell) -> float:
					if not _open(v, c, taken) or _level(v, c.id) != level:
						return -1.0
					if rock and rock_wall(v, c) > 0.0: # (the stone comes out of it)
						return 2.0 + rock_wall(v, c)
					var woods := c.terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST]
					var way: float = (c.centroid - v.gen.cells[first].centroid).normalized().dot(side) + 1.0
					return ((2.0 if woods else 0.2) if wood else (0.5 if woods else 1.0)) * way)
			if id < 0:
				push_warning("Places: no cell for %s at %s" % [list, def.title])
				continue
			var c := v.gen.cells[id]
			c.cell_type = Buildings.CellType.WOODLAND if wood else Buildings.CellType.SETTLEMENT
			for b: String in list:
				c.buildings.append(b)
			c.terrain = Cell.Terrain.FOREST if wood else Cell.Terrain.MEADOW
			if not wood:
				v.cells[id] = true # (no trees in it)
			taken[id] = true
			ids.append(id)
			v.closed_ids[id] = true
		pl.ids = PackedInt32Array(ids)
		pl.center = v.gen.cells[first].centroid
		v.places.append(pl)


## Their trampled ground, as the hamlet's.
static func tread(v: Village) -> void:
	for pl in v.places:
		if bool(pl.get("hamlet", false)):
			continue
		for id: int in pl.ids:
			var p := v.gen.cells[id].centroid
			v.gen.trodden_yards.append(Vector3(p.x, p.y, v.gen.settings.cell_size * (0.42 if id == pl.ids[0] else 0.25)))
			if id != pl.ids[0]:
				v.gen.trodden.append(pl.center)
				v.gen.trodden.append(p)


static func build(v: Village, placed: Array, sc: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = v.gen.settings.world_seed + 4646
	for pl in v.places:
		if bool(pl.get("hamlet", false)):
			pl.buildings = v.hamlet_buildings
			continue
		_fire(v, pl, pl.center, sc, rng, placed)
		rng.seed = v.gen.settings.world_seed + hash(pl.title)
		for id: int in pl.ids:
			if v.gen.cells[id].buildings == (["quarry"] as Array[String]):
				_by_the_wall(v, v.gen.cells[id], placed, sc)
			v._build_cell(id, rng, placed, sc, pl.buildings)
		for b: PlacedBuilding in pl.buildings:
			var grown := Geometry2D.offset_polygon(b.footprint, 0.3)
			if not grown.is_empty():
				v.deco_footprints.append(grown[0])
				pl.deco.append(grown[0])


## Place `pl` joins the player's as settlement `town`: its buildings are
## real ones now, its cells open to build in. A town without a fire gets one.
static func join(v: Village, pl: Dictionary, town: int) -> void:
	pl.joined = true
	v.shared = true
	for poly: PackedVector2Array in pl.deco:
		v.deco_footprints.erase(poly)
	var mine: Array[PlacedBuilding] = []
	mine.assign(pl.buildings)
	for b in mine:
		b.town = town
		v.buildings.append(b)
	if bool(pl.get("hamlet", false)):
		for id in v.hamlet_fields:
			v.field_ids.append(id)
		v.hamlet_ids = PackedInt32Array()
		v.hamlet_buildings = []
		var rng := RandomNumberGenerator.new()
		rng.seed = v.gen.settings.world_seed + 4747
		_fire(v, pl, _fire_spot(v, pl), v.gen.settings.cell_size / 6.0 * Village.SCALE, rng, v._placed_shapes())
	pl.buildings = mine
	for id: int in pl.ids:
		v.closed_ids.erase(id)
		if not v.settlement_cells.has(id) and v.gen.cells[id].cell_type == Buildings.CellType.SETTLEMENT:
			v.settlement_cells.append(id)
		v.forget_slots(v.gen.cells[id])


## The fire's ground and benches at `p` (Village._fire_place, which notes the
## home fire's spot: put back).
static func _fire(v: Village, pl: Dictionary, p: Vector2, sc: float, rng: RandomNumberGenerator, placed: Array) -> void:
	var home := [v.fire_pos, v.spawn_pos]
	v._fire_place(p, Vector2(0, 1), sc, rng, placed)
	pl.fire = v.fire_pos
	pl.spawn = v.spawn_pos
	v.fire_pos = home[0]
	v.spawn_pos = home[1]


## Open ground for a fire in a town that stands: the nearest to its middle.
static func _fire_spot(v: Village, pl: Dictionary) -> Vector2:
	var cs := v.gen.settings.cell_size
	var solid: Array = v._placed_shapes() + v.deco_footprints
	for room: float in FIRE_ROOM:
		for ring in range(1, 14):
			for k in 16:
				var p: Vector2 = pl.center + Vector2.from_angle(TAU * k / 16.0 + PI * 0.5) * cs * 0.07 * ring
				var shape := Village._circle(p, cs * room)
				if pl.ids.has(v.gen.cell_at(p)) and v._dry(shape) and v._free_poly(shape, solid):
					return p
	return pl.center


## What stands in the walled town's cells on this map (`usual`: Jon's).
static func hamlet_cells(s: LandSettings, usual: Array) -> Array:
	for def: Dictionary in s.places:
		if bool(def.get("hamlet", false)) and def.has("cells"):
			return def.cells
	return usual


## How many metres of rock wall rise behind cell `c`, seen from the camera.
static func rock_wall(v: Village, c: Cell) -> float:
	var out := 0.0
	for s: Array in wall_foot(v, c):
		out += (s[0] as Vector2).distance_to(s[1])
	return out


## The foot of that wall: stretches [from, to] of the cell's border.
static func wall_foot(v: Village, c: Cell) -> Array:
	var out := []
	var n := c.outline.size()
	for k in n:
		var nb: int = c.outline_labels[k]
		if nb < 0 or v.gen.cell_lift.is_empty() or v.gen.cell_lift[nb] < v.gen.cell_lift[c.id] + 1.0:
			continue
		var a := c.outline[k]
		var b := c.outline[(k + 1) % n]
		var up := (b - a).orthogonal().normalized()
		if up.dot((a + b) * 0.5 - c.centroid) < 0.0:
			up = -up
		if up.dot(-LandGenerator.HIGHLAND_CLIFFS.TO_CAMERA) > 0.45:
			out.append([a, b])
	return out


## The quarry as near the rock wall as it fits: its building slot goes there.
static func _by_the_wall(v: Village, c: Cell, placed: Array, sc: float) -> void:
	var foot := wall_foot(v, c)
	if foot.is_empty():
		return
	var area := v.build_area(c)
	var size := sc * Village._style_scale("quarry")
	var best := Vector3.INF
	var best_d := INF
	for x in range(-16, 17):
		for z in range(-16, 17):
			var p := c.centroid + Vector2(x, z) * 0.4
			var d := 0.0
			for s: Array in foot: # (the middle of it rather than an end)
				d += p.distance_to(((s[0] as Vector2) + s[1]) * 0.5) / foot.size()
			if d < best_d and v._fits(c, area, "gen://quarry", p, size, WALL_YAW, 0.35, placed):
				best = Vector3(p.x, p.y, WALL_YAW)
				best_d = d
	if best.is_finite():
		v._slot_cache[c.id * 16 + c.cell_type] = PackedVector3Array([best])


static func _open(v: Village, c: Cell, taken: Dictionary) -> bool:
	return c.playable and not c.rim and not c.has_river and not c.rock and c.land_share >= 0.95 \
		and not taken.has(c.id) and v.suitable(c) and v.build_area(c).size() >= 3 \
		and not LandGenerator.HIGHLAND_CLIFFS.on_ramp(v.gen, c.id) # (a fire never on a way up)


static func _level(v: Village, id: int) -> int:
	if v.gen.settings.map_type != LandSettings.MapType.ROCKY_HIGHLANDS:
		return 0
	return LandGenerator.HIGHLAND_CLIFFS.level_at(v.gen, v.gen.cells[id].centroid)
