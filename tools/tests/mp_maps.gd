extends Node
## Dev: the maps of games with others, looked at closely, many in one program
## (tools/mplab.py --scene res://scenes/levels/sandbox.tscn --players 1
##  --script tools/tests/mp_maps.gd -- --maps-seeds=0-19 ...), or once in each
## player of a real game (tools/mplab.py --players 3 --script ... -- --maps-real).
##   --maps-seeds=1,2,10-19   which
##   --maps-players=2,3,4     so many settlements each
##   --maps-slots=0 | all     seen as this player (the map must not depend on it)
##   --maps-dump=<dir>        every part of each map in a file (compared by
##                            tools/tests/mp_maps_compare.py)
##   --maps-dump-all          (else only as the first player sees it)
##   --maps-pegs              the building pegs round every home too (slow)
##   --maps-fair=<file>       what each start has, a JSON line each
##   --maps-ways              with it: only the ways between the homes (quick)
##   --maps-grow              with it: orders buildings for 40 people, each on
##                            the nearest peg; =wise: the farms first, with all
##                            their fields, and the rest off the meadow
##   --maps-no-parts          no hashes (quicker)
##   --maps-nestclear=5.5,3.5   with these nest_clear, nest_quiet in the
##                            settings (as in Chapter I's scene)
##   --maps-again=n           every map n times over
##   --maps-only=sites | cells   quick, for many seeds: just where the cells'
##                            middles are strewn, or the land without plants
##                            and meshes (generate and Village.plan); with
##                            --maps-dump a file each (sites: one for all);
##                            for --maps-secs=240 at the most
##                            Is there a folder "nudge" in the dump folder, the
##                            first maps are made again into it with the last
##                            digit of one cell's middle in ten changed, as
##                            another computer's sums might; a folder "angle":
##                            only the angles' last digit (atan2, which each
##                            system reckons its own way)
## Prints "MAP {json}" for each: fingerprint, times, a hash of every part.

var args := Level.user_args()
var map: Land
var level: Chapter1
var _on := false


## A real game's start (--maps-real): when it began, how often the map was
## made for it and how long that took, the longest time without a picture.
var _began := 0
var _made := []
var _last := 0
var _gap := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if args.has("maps-real"):
		Net.starting.connect(func() -> void:
			_began = Time.get_ticks_msec()
			_last = _began)
		Net.go.connect(func() -> void: print("LOAD go %d ms, differ %s" % [Time.get_ticks_msec() - _began, Net.maps_differ]))
		get_tree().node_added.connect(func(n: Node) -> void:
			if n is Land:
				(n as Land).generated.connect(func(st: Dictionary) -> void:
					_made.append(roundi(float(st.gen_ms) + float(st.mesh_ms)))))


func _process(_d: float) -> void:
	if _on:
		return
	if _began > 0:
		_gap = maxi(_gap, Time.get_ticks_msec() - _last)
		_last = Time.get_ticks_msec()
	var l := get_tree().current_scene as Chapter1
	if l == null or l.map == null or l.spots == null:
		return
	if args.has("maps-real"):
		if not Net.running:
			return
		_on = true
		level = l
		map = l.map
		print("LOAD {\"slot\":%d,\"players\":%d,\"seed\":%d,\"ready_ms\":%d,\"frozen_ms\":%d,\"maps_made\":%s,\"mb\":%d}" % [Net.my_slot,
			Net.starts, map.settings.world_seed, _last - _began, _gap, _made, roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
		_say(map.settings.world_seed, Net.starts, Net.my_slot, 0, 0)
		if args.has("maps-quit"):
			await get_tree().create_timer(4.0).timeout
			get_tree().quit()
		return
	_on = true
	level = l
	map = l.map
	_all()


static func _numbers(t: String) -> Array[int]:
	var out: Array[int] = []
	for p in t.split(",", false):
		var ab := p.split("-")
		for i in range(int(ab[0]), int(ab[ab.size() - 1]) + 1):
			out.append(i)
	return out


func _all() -> void:
	get_tree().paused = true
	if args.has("maps-only"):
		_quick()
		return
	if args.has("maps-finger"):
		_finger()
		return
	for sd in _numbers(args.get("maps-seeds", "0-4")):
		for n in _numbers(args.get("maps-players", "2")):
			for again in int(args.get("maps-again", "1")):
				for k in (range(n) if args.get("maps-slots", "0") == "all" else _numbers(args.get("maps-slots", "0"))):
					if k >= n:
						continue
					var s := map.settings
					s.world_seed = sd
					s.player_starts = n
					s.player_slot = k
					s.map_radius = MultiplayerLevel.RADIUS[n]
					if args.has("maps-nestclear"):
						s.nest_clear = float(args["maps-nestclear"].get_slice(",", 0))
						s.nest_quiet = float(args["maps-nestclear"].get_slice(",", 1))
					var t := Time.get_ticks_msec()
					map.regenerate()
					t = Time.get_ticks_msec() - t
					await get_tree().process_frame
					if not args.has("maps-no-parts"):
						_say(sd, n, k, t, again)
					if args.has("maps-fair") and map.village().starts.size() == n:
						_fair(sd, n, k)
					await get_tree().process_frame
	print("MAPS done")
	get_tree().quit()


## As the game's, but a tenth of the cells' middles off by their last digit.
class Nudged extends LandGenerator:
	func _place_sites(rng: RandomNumberGenerator) -> void:
		super(rng)
		var dice := RandomNumberGenerator.new()
		dice.seed = settings.world_seed + 99
		for i in sites.size():
			if dice.randf() < 0.1:
				sites[i] = Vector2(sites[i].x * (1.0 + 1.2e-7), sites[i].y)


class NudgedAngle extends LandGenerator:
	func boundary_radius(angle: float) -> float:
		return super(angle * (1.0 + 1.2e-7))


## Only the first steps, on a generator of their own.
func _quick() -> void:
	_quick_maps(LandGenerator.new(), args["maps-dump"])
	if DirAccess.dir_exists_absolute(args["maps-dump"] + "/nudge"):
		_quick_maps(Nudged.new(), args["maps-dump"] + "/nudge")
	if DirAccess.dir_exists_absolute(args["maps-dump"] + "/angle"):
		_quick_maps(NudgedAngle.new(), args["maps-dump"] + "/angle")
	print("MAPS done")
	get_tree().quit()


func _quick_maps(g: LandGenerator, dir: String) -> void:
	var until := Time.get_ticks_msec() + int(float(args.get("maps-secs", "240")) * 1000.0)
	var sites: bool = args["maps-only"] == "sites"
	var f: FileAccess = FileAccess.open("%s/sites.txt" % dir, FileAccess.WRITE) if sites else null
	var s := LandSettings.new()
	var v := Village.new()
	for sd in _numbers(args.get("maps-seeds", "0-4")):
		if Time.get_ticks_msec() > until:
			break
		for n in _numbers(args.get("maps-players", "2")):
			s.world_seed = sd
			s.player_starts = n
			s.map_radius = MultiplayerLevel.RADIUS[n]
			var t := Time.get_ticks_usec()
			if sites:
				# (As LandGenerator.generate: the rivers' throws come first.)
				g.settings = s
				var rng := RandomNumberGenerator.new()
				rng.seed = sd
				for i in 1 + s.river_count:
					rng.randf()
				g._place_sites(rng)
				# In tenths: the last digits do not matter, another strewing does.
				var far := PackedInt32Array()
				for p in g.sites:
					far.append(roundi(p.x * 10.0))
				f.store_line("%d %d %d %d %d" % [sd, n, g.sites.size(), hash(far), hash(g.sites)])
				continue
			g.generate(s)
			v.plan(g)
			var parts := _cell_parts(g, v)
			_dump("%s/%d_%d_0.bin" % [dir, sd, n], parts, hash([parts["terrain"], parts["homes"]]))
			print("MAP cells %d %d %d ms" % [sd, n, (Time.get_ticks_usec() - t) / 1000])
	v.free()
	if f:
		f.close()


# --- the map in parts -----------------------------------------------------

## The game's own (MultiplayerLevel.fingerprint), of the map at hand.
func _fingerprint() -> int:
	var l := MultiplayerLevel.new()
	l.map = map
	var out := l.fingerprint()
	l.free()
	return out


## --maps-finger=1000_3,...: does the game notice when the same road has
## another number on another computer (roads are told by number, Neighbours)?
## Each <seed>_<players> is made twice, once with last digits off (Nudged).
func _finger() -> void:
	var bad := 0
	for it: String in str(args["maps-finger"]).split(","):
		var s := map.settings
		s.world_seed = int(it.get_slice("_", 0))
		s.player_starts = int(it.get_slice("_", 1))
		s.map_radius = MultiplayerLevel.RADIUS[s.player_starts]
		var prints := []
		var roads := []
		for g: LandGenerator in [LandGenerator.new(), LandGenerator.new(), Nudged.new()]:
			map.generator = g
			map.regenerate()
			prints.append(_fingerprint())
			roads.append(hash([g.road_edge_a, g.road_edge_b]))
			await get_tree().process_frame
		var ok: bool = prints[0] == prints[1] and (roads[0] == roads[2] or prints[0] != prints[2])
		bad += int(not ok)
		print("FINGER %s: made again %s, roads numbered otherwise %s, noticed %s: %s" % [it, "alike" if prints[0] == prints[1] else "DIFFERS",
			roads[0] != roads[2], prints[0] != prints[2], "ok" if ok else "FAILED"])
	print("FINGER %s" % ("all ok" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit()


## What the generator and the village's plan make.
func _cell_parts(g: LandGenerator, v: Village) -> Dictionary:
	var out := {}
	var terrain := PackedInt32Array()
	var play := PackedInt32Array()
	var nbs := PackedInt32Array()
	var mid := PackedVector2Array()
	var sizes := PackedInt32Array()
	var border := PackedVector2Array()
	var land := PackedFloat32Array()
	var closed := PackedInt32Array()
	for c in g.cells:
		terrain.append(c.terrain)
		play.append(int(c.playable) + 2 * int(c.rim) + 4 * int(c.has_river))
		nbs.append(c.neighbors.size())
		nbs.append_array(c.neighbors)
		mid.append(c.centroid)
		sizes.append(c.outline.size())
		border.append_array(c.outline)
		land.append(c.land_share)
		land.append(c.height)
		closed.append(int(v.cells.has(c.id)))
	out["terrain"] = terrain
	out["playable"] = play
	out["neighbours"] = nbs
	out["centres"] = mid
	out["border_sizes"] = sizes
	out["borders"] = border
	out["land"] = land
	out["village_cells"] = closed
	var rs := PackedInt32Array()
	var rp := PackedVector2Array()
	var rw := PackedFloat32Array()
	for i in g.river_paths.size():
		rs.append(g.river_paths[i].size())
		rp.append_array(g.river_paths[i])
		rw.append_array(g.river_surface[i])
	out["river_sizes"] = rs
	out["rivers"] = rp
	out["river_heights"] = rw
	out["heights"] = g.terrain_heights
	out["road_nodes"] = g.road_nodes
	var edges := PackedInt32Array()
	edges.append_array(g.road_edge_a)
	edges.append_array(g.road_edge_b)
	out["road_edges"] = edges
	var built := PackedInt32Array(g.roads.keys())
	built.append(g.bridge_decks.size())
	out["roads_built"] = built
	var homes := PackedInt32Array()
	for st in v.starts:
		homes.append(int(st.cell))
	out["homes"] = homes
	return out


func _parts() -> Dictionary:
	var g := map.generator
	var v := map.village()
	var out := _cell_parts(g, v)
	out["trees"] = map.vegetation().tree_spots()
	# (Without a window a MultiMesh keeps no places, so find_props finds nothing:
	# the plants are strewn once more.)
	var veg := map.vegetation()
	veg._rows.clear()
	veg._rows.resize(veg._side)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(veg._scatter_row, veg._side))
	var shrooms := PackedVector2Array()
	var props := PackedInt32Array()
	for row: Dictionary in veg._rows:
		var n := 0
		for path: String in row:
			n += row[path].size()
			if path == Vegetation.MUSHROOM:
				for xf: Transform3D in row[path]:
					shrooms.append(Vector2(xf.origin.x, xf.origin.z))
		props.append(n)
	veg._rows.clear()
	out["mushrooms"] = shrooms
	out["props_by_row"] = props
	var nests := PackedVector2Array()
	for n in map.nests().list():
		nests.append(n.pos)
	out["nests"] = nests
	var at := PackedVector2Array()
	for st in v.starts:
		at.append(st.fire)
		for b: PlacedBuilding in st.buildings:
			at.append(Vector2(b.node.position.x, b.node.position.z))
			at.append(Vector2(b.node.rotation.y, b.node.position.y))
			at.append_array(b.footprint)
	out["halls"] = at
	var walk := map.player_paths
	var solid := PackedInt32Array()
	var cost := PackedFloat32Array()
	for y in walk._size.y:
		for x in walk._size.x:
			var id := Vector2i(x, y)
			var no := walk._grid.is_point_solid(id)
			solid.append(int(no))
			cost.append(0.0 if no else walk._grid.get_point_weight_scale(id))
	out["walk_size"] = PackedInt32Array([walk._size.x, walk._size.y])
	out["walkable"] = solid
	out["walk_cost"] = cost
	if args.has("maps-pegs"):
		var many := PackedInt32Array()
		var pegs := PackedVector3Array()
		for id in _cells_near(v.starts.map(func(st: Dictionary) -> Vector2: return st.center), 3.0):
			for type: int in [Buildings.CellType.SETTLEMENT, Buildings.CellType.WOODLAND, Buildings.CellType.SHORE]:
				var p: PackedVector3Array = v._slots(g.cells[id], type)
				many.append(p.size())
				pegs.append_array(p)
		out["peg_counts"] = many
		out["pegs"] = pegs
	return out


func _cells_near(to: Array, reach: float) -> Array[int]:
	var out: Array[int] = []
	for c in map.generator.cells:
		if c.playable and to.any(func(p: Vector2) -> bool:
				return p.distance_to(c.centroid) <= reach * map.settings.cell_size):
			out.append(c.id)
	return out


func _say(sd: int, n: int, k: int, ms: int, again: int) -> void:
	var parts := _parts()
	var hashes := {}
	for p: String in parts:
		hashes[p] = hash(parts[p])
	print("MAP ", JSON.stringify({"seed": sd, "players": n, "slot": k, "again": again, "ms": ms,
		"cpu": Engine.get_architecture_name(), "print": _fingerprint(), "gen_ms": map.stats.get("gen_ms", 0), "mesh_ms": map.stats.get("mesh_ms", 0),
		"mb": roundi(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"cells": map.generator.cells.size(), "starts": map.village().starts.size(), "parts": hashes}))
	if not args.has("maps-dump") or again > 0 or (k > 0 and not (args.has("maps-dump-all") or args.has("maps-real"))):
		return
	_dump("%s/%d_%d_%d.bin" % [args["maps-dump"], sd, n, k], parts, _fingerprint())


func _dump(path: String, parts: Dictionary, finger: int) -> void:
	var head := []
	for p: String in parts:
		var a: Variant = parts[p]
		var kind: String = {TYPE_PACKED_INT32_ARRAY: "i", TYPE_PACKED_FLOAT32_ARRAY: "f",
			TYPE_PACKED_VECTOR2_ARRAY: "f2", TYPE_PACKED_VECTOR3_ARRAY: "f3"}[typeof(a)]
		head.append([p, kind, a.size()])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line(JSON.stringify({"print": finger, "parts": head}))
	for p: String in parts:
		f.store_buffer(parts[p].to_byte_array())
	f.close()


# --- what a start has -----------------------------------------------------

const KINDS := ["hut", "farm", "gatherers", "fishers", "woodcamp", "reedcamp", "digpit", "storage",
	"food_storage", "training_camp", "carpenter"]
## For 40 people: beds for 32 more than the hall's 8, food for all (the bot's
## measure: a maker per five, a farm two), and the rest once or twice.
const FORTY := ["carpenter", "woodcamp", "gatherers", "reedcamp", "digpit", "hut", "storage", "farm", "hut", "food_storage",
	"fishers", "hut", "training_camp", "farm", "hut", "woodcamp", "reedcamp", "gatherers", "hut", "fishers", "storage",
	"hut", "gatherers"]


func _fair(sd: int, n: int, k: int) -> void:
	var g := map.generator
	var v := map.village()
	var cs := map.settings.cell_size
	var home: Vector2 = v.starts[k].center
	var z := level.zones
	var sp := level.spots
	var t0 := Time.get_ticks_msec()
	var out := {"seed": sd, "players": n, "slot": k, "home": [home.x, home.y], "cell": v.hearth_cell}
	# The others: how far, and whether one can walk there and how long it takes.
	var others := []
	for j in n:
		if j == k:
			continue
		var there: Vector2 = v.starts[j].spawn
		var way := map.player_paths.path(v.spawn_pos, there)
		var len := 0.0
		var from := v.spawn_pos
		for p in way:
			len += from.distance_to(p)
			from = p
		var o := {"slot": j, "cells": home.distance_to(v.starts[j].center) / cs,
			"walk": len / cs, "ends_off": from.distance_to(there)}
		if o.ends_off > 2.0: # what bars the way
			o["if_no_forest"] = _joined(v.spawn_pos, there, false, true)
			o["if_no_river"] = _joined(v.spawn_pos, there, true, false)
		others.append(o)
	out["others"] = others
	if args.has("maps-ways"):
		# (Then a road to each, as the road tool lays it: does that help, and
		# how long does everything stand still for it, here as on every machine?)
		for o: Dictionary in others:
			if k > int(o.slot):
				continue
			var there: Vector2 = v.starts[o.slot].spawn
			var edges := g.road_path(g.nearest_road_node(v.spawn_pos, cs * 2.0), g.nearest_road_node(there, cs * 2.0))
			o["road"] = edges.size()
			if edges.is_empty():
				continue
			var t := Time.get_ticks_usec()
			map.build_road(edges)
			o["road_ms"] = (Time.get_ticks_usec() - t) / 1000
			var way := map.player_paths.path(v.spawn_pos, there)
			o["then_off"] = way[-1].distance_to(there) if not way.is_empty() else 999.0
			map.remove_road(edges)
		_write(out)
		return
	var nests := []
	for ne in map.nests().list():
		nests.append(snappedf(ne.pos.distance_to(home) / cs, 0.01))
	nests.sort()
	out["nests"] = nests
	# Hall, fire, people.
	var bad := []
	if v.starts[k].buildings.is_empty():
		bad.append("no hall")
	for b: PlacedBuilding in v.starts[k].buildings:
		var lo := INF
		var hi := -INF
		for p in b.footprint:
			if g.is_water(p, 0.05):
				bad.append("hall in water")
			if g.cell_at(p) != v.hearth_cell:
				bad.append("hall over its cell's edge")
			lo = minf(lo, g.surface_at(p))
			hi = maxf(hi, g.surface_at(p))
		out["hall_slope"] = hi - lo
	if g.is_water(v.fire_pos, 0.05):
		bad.append("fire in water")
	if g.is_water(v.spawn_pos, 0.05) or map.player_paths._grid.is_point_solid(map.player_paths._cell(v.spawn_pos)):
		bad.append("lord on blocked ground")
	var stuck := 0
	for w: Villagers.Worker in map.villagers()._workers:
		var p := Vector2(w.sprite.position.x, w.sprite.position.z)
		if g.is_water(p, 0.05) or map.player_paths.path(v.spawn_pos, p).is_empty() and p.distance_to(v.spawn_pos) > 2.0:
			stuck += 1
	out["people"] = map.villagers().population()
	out["stuck"] = stuck
	# The first workshop: the peg nearest the fire that takes one.
	sp.invalidate()
	var near := _cells_near([home], 4.2)
	near.sort_custom(func(a: int, b: int) -> bool:
		return g.cells[a].centroid.distance_squared_to(home) < g.cells[b].centroid.distance_squared_to(home))
	var shops := []
	for id in near:
		if z.ground_reason(id, "carpenter") != "":
			continue
		for s in sp.free_spots(id):
			var d := Vector2(s.x, s.y).distance_to(v.fire_pos)
			if d <= cs * BuildRange.CELLS and _takes(id, s, "carpenter"):
				shops.append([d, id, s])
	shops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	out["shop_pegs"] = shops.size()
	# What the land is within the first workshop's reach of the fire, whole
	# cells, and what would go up there (as many of a kind as the ring says,
	# whether or not another kind takes the place).
	out["cells"] = []
	for id in _cells_near([home], 6.5):
		var c := g.cells[id]
		var tags: Array = z._terrain_tags(c)
		out.cells.append([id, snappedf(c.centroid.x, 0.01), snappedf(c.centroid.y, 0.01), c.terrain, tags,
			int(v.foreign(id)), int(id == v.hearth_cell), int(c.has_river)])
	out["bad"] = bad
	if shops.is_empty():
		out["bad"].append("no place for a workshop")
		_write(out)
		return
	# The other homes' middles: whose range overlaps.
	z.plan(shops[0][1], "carpenter", shops[0][2])
	level.construction.finish_now(shops[0][1])
	sp._range_at = BuildRange.all_anchors(z, "")
	sp._range_frame = Engine.get_process_frames()
	var shop: Vector2 = Vector2(shops[0][2].x, shops[0][2].y)
	out["shop"] = [shop.x, shop.y, shops[0][0] / cs]
	var fits := {}
	for b: String in KINDS:
		fits[b] = 0
	var pegs := 0
	var to_nest := [] # (each peg's way to the nearest nest, world units)
	for id in _cells_near([shop], BuildRange.CELLS + 0.8):
		if v.foreign(id):
			continue
		var some := false
		var best := {}
		for s in sp.free_spots(id):
			if not sp._offered(id, s):
				continue
			some = true
			pegs += 1
			to_nest.append(snappedf(_to_nest(Vector2(s.x, s.y)), 0.1))
			for o: Dictionary in z.options_at(id, s):
				if o.ok and fits.has(o.id):
					best[o.id] = int(best.get(o.id, 0)) + 1
		for b: String in best:
			var cap := Buildings.slots(Buildings.PLACEABLE[b].type)
			fits[b] += mini(best[b], cap)
	out["pegs"] = pegs
	out["pegs_to_nest"] = to_nest
	out["shop_to_nest"] = snappedf(_to_nest(shop), 0.1)
	out["fits"] = fits
	if args.has("maps-grow"):
		_grow(out, near)
	out["ms"] = Time.get_ticks_msec() - t0
	_write(out)


func _to_nest(p: Vector2) -> float:
	var d := 999.0
	for ne in map.nests().list():
		d = minf(d, ne.pos.distance_to(p))
	return d


## Could one walk from a to b if only the water (`river`) or only the dark
## forest (`forest`) were in the way?
func _joined(a: Vector2, b: Vector2, forest: bool, river: bool) -> bool:
	var g := map.generator
	var w := map.player_paths
	var grid := AStarGrid2D.new()
	grid.region = w._grid.region
	grid.diagonal_mode = w._grid.diagonal_mode
	grid.update()
	for y in w._size.y:
		for x in w._size.x:
			var c := Vector2i(x, y)
			if not w._grid.is_point_solid(c):
				continue
			var p := w._world(c)
			var id := g.cell_at(p)
			var wet := g.is_water(p, 0.09)
			if id < 0 or not g.cells[id].playable or (wet and river) or (not wet and forest):
				grid.set_point_solid(c)
	return not grid.get_id_path(w._free_near(w._cell(a)), w._free_near(w._cell(b))).is_empty()


func _takes(id: int, s: Vector3, b: String) -> bool:
	for o: Dictionary in level.zones.options_at(id, s):
		if o.id == b:
			return o.ok
	return false


## The buildings for 40 people ordered one after the other (each on the
## nearest peg that takes it, all within the first workshop's range) and put
## up at once.
func _grow(out: Dictionary, near: Array[int]) -> void:
	var no := {}
	var done := 0
	var wise: bool = args["maps-grow"] == "wise"
	var list: Array = FORTY.slice(1)
	if wise:
		list = ["farm", "farm"] + list.filter(func(b: String) -> bool: return b != "farm")
	var fields := []
	for b: String in list:
		if _order(b, near, wise and b != "farm") or (wise and b != "farm" and _order(b, near)):
			done += 1
			if wise and b == "farm":
				fields.append(_plough(map.village().buildings.back()))
			continue
		no[b] = int(no.get(b, 0)) + 1
	out["grow_fields"] = fields
	out["grow_done"] = done
	out["grow_no"] = no
	out["grow_of"] = FORTY.size() - 1


## All the fields `farm` finds room for, ripe at once: how many slots of them.
func _plough(farm: PlacedBuilding) -> int:
	var v := map.village()
	for i in Village.FARM_SLOTS:
		var id := v.raise_field(farm)
		if id < 0:
			break
		v.plough(id, 1.0)
		level.spots.invalidate_cell(id)
	return v.farm_slots(farm)


func _order(b: String, near: Array[int], off_meadow := false) -> bool:
	var v := map.village()
	for id in near:
		if off_meadow and level.zones._terrain_tags(map.generator.cells[id]).has("meadow"):
			continue
		if v.foreign(id) or (not Buildings.is_storage(b) and level.zones.ground_reason(id, b) != ""):
			continue
		for s in level.spots.free_spots(id):
			if not level.spots._offered(id, s) or not _takes(id, s, b):
				continue
			var was := level.construction.sites().size()
			level.zones.plan(id, b, s)
			if level.construction.sites().size() > was:
				level.construction.finish_now(id)
				return true
	return false


func _write(out: Dictionary) -> void:
	var path: String = args["maps-fair"]
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify(out))
	f.close()
