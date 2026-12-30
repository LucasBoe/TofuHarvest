class_name TownHouses
extends RefCounted
## Aremol's townhouses: the lake town's decks (LandGenerator.decks) packed
## with tall timber houses, as the reed folk build on the water. Each deck
## holds THREE townhouses round its rim - a main house, gable end to the
## water, with a side building or two along the rim to the next one - and
## what is left in the middle fills with a cluster of small houses, one yard
## left open. No house keeps clear of another: each is cut back to the
## walls already standing (Geometry2D.clip_polygons), so they share walls.
## Gangway ends do not stop them. Along a deck's porch edges
## (LandGenerator.DECK_EDGE_PORCH) the front row stands PORCH back from the
## edge, a walk left free.
##
## plan() lays the footprints, build() makes them one mesh in the building
## material (world units, around (0, water level, 0) like TownDecks): plank
## walls up to the roof, a timber band at each storey, windows and a door,
## steep two-slope roofs of shingles or thatch over any footprint (each slope
## one plane, so the walls' tops follow it: gable ends come by themselves),
## a stone chimney now and then.

const B := preload("res://scripts/core/village/building_gen.gd")
const LOOK := preload("res://scripts/core/village/town_look.gd")
## Townhouses per deck (homes).
const PER_DECK := 3
## Free walk kept along porch edges (world units).
const PORCH := 1.0
## Main house and side building depth into the deck.
const MAIN_DEPTH := Vector2(5.5, 7.0)
const SIDE_DEPTH := Vector2(3.8, 5.0)
## How close to the deck's middle the ring may reach (and round a hall).
const CORE_KEEP := 0.8
const HALL_KEEP := 3.4
## Filler grid in the middle (house width, depth).
const FILL := Vector2(2.5, 2.1)
## Storey height and roof rise per unit out from the ridge.
const STOREY := 0.8
const PITCH := 0.9
const OVERHANG := 0.26
## Timber frame: a post about every `bay` along a wall, a band at each
## storey, braces up the gable, share of bays with a diagonal; half-width
## of posts (POST).
const FRAMES := { # look trials: B sparse, M middling, C dense with braces
	"B": {"bay": 2.1, "bands": false, "gable": false, "brace": 0.0},
	"M": {"bay": 1.25, "bands": true, "gable": true, "brace": 0.12},
	"C": {"bay": 0.95, "bands": true, "gable": true, "brace": 0.42},
}
const POST := 0.13
## Frame and rope tints (over the town material's colours).
const FRAME_TINT := Color(1.0, 0.96, 0.9)
const ROPE_TINT := Color(1.0, 0.96, 0.84)
const MIN_AREA := 0.8
## A main house smaller than this counts as a slim one (_drop_lone).
const SLIM_AREA := 8.0
## Open deck kept before a rim building (fishers hut, boatyard), inward.
const LANDING := 1.6

const SHINGLE := Color(1.0, 0.97, 0.94)
const THATCH_TINT := Color(1.0, 1.0, 0.98)


## Footprints on the decks `ids` (deck cell ids): [{poly (CCW, world),
## ridge (unit, world XZ), storeys, kind ("main", "side", "fill"), y (deck
## top), thatch}], and the landings' steps ({kind "steps", at, out, y,
## down}). `solids`: footprints already standing (a hall), kept HALL_KEEP
## clear. `rim`: deck id -> a rim building's spot (rim_spot, plus "w" its
## width): it takes one townhouse's place, an open landing on the deck in
## front of it with steps down, the side buildings either side up to it.
static func plan(gen: LandGenerator, ids: PackedInt32Array, solids: Array, seed_: int,
		rim := {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for d in gen.decks:
		if not ids.has(int(d.id)):
			continue
		_plan_deck(d, solids, rng, out, rim.get(int(d.id), {}))
	return out


static func _plan_deck(d: Dictionary, solids: Array, rng: RandomNumberGenerator, out: Array[Dictionary],
		spot: Dictionary) -> void:
	var poly: PackedVector2Array = d.poly
	var mid := LandGenerator.polygon_centroid(poly)
	var occ: Array[PackedVector2Array] = []
	var mine: Array[Dictionary] = []
	var hall := false
	for sp: PackedVector2Array in solids:
		if Geometry2D.is_point_in_polygon(LandGenerator.polygon_centroid(sp), poly):
			hall = true
			var g := Geometry2D.offset_polygon(sp, 0.6)
			occ.append(g[0] if not g.is_empty() else sp)
	var porch: Array[PackedVector2Array] = []
	for e: Array in d.edges:
		if int(e[2]) == LandGenerator.DECK_EDGE_PORCH:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var inn := (b - a).normalized().orthogonal()
			if inn.dot(mid - a) < 0.0:
				inn = -inn
			var r := LandGenerator.DECK_GAP + PORCH + 0.15
			porch.append(PackedVector2Array([a - inn, b - inn, b + inn * r, a + inn * r]))
	var perim := 0.0
	for i in poly.size():
		perim += poly[i].distance_to(poly[(i + 1) % poly.size()])
	var s0 := rng.randf() * perim
	if not spot.is_empty():
		# The rim building in the middle of the first run, an open landing
		# on the deck before it (kept free of the filler too).
		s0 = float(spot.s) - perim / PER_DECK * 0.5
		var w: float = spot.w
		var at: Vector2 = spot.at
		var o: Vector2 = spot.out
		var t := o.orthogonal()
		porch.append(PackedVector2Array([at - t * w * 0.5 + o, at + t * w * 0.5 + o,
			at + t * w * 0.5 - o * LANDING, at - t * w * 0.5 - o * LANDING]))
		if not spot.has("hut"): # (up on the deck: no steps down)
			out.append({"kind": "steps", "at": at - o * 0.1, "out": o, "y": float(d.y), "down": float(spot.down)})
		if spot.has("shape"):
			porch.append(spot.shape) # (no townhouse into it)
	# The rim in PER_DECK runs: a main in each, sides either side of it.
	var pieces := [] # [lo, hi, kind]
	for k in PER_DECK:
		var f0 := perim * k / PER_DECK
		var f1 := perim * (k + 1) / PER_DECK
		var mw := minf(4.2, (f1 - f0) * rng.randf_range(0.38, 0.5))
		var mc := (f0 + f1) * 0.5 + rng.randf_range(-0.15, 0.15) * (f1 - f0 - mw)
		if k == 0 and not spot.is_empty():
			mw = float(spot.w)
			mc = (f0 + f1) * 0.5
		else:
			pieces.append([mc - mw * 0.5, mc + mw * 0.5, "main"])
		for side: Array in [[f0 + 0.1, mc - mw * 0.5 - 0.08], [mc + mw * 0.5 + 0.08, f1 - 0.1]]:
			var lo: float = side[0]
			var hi: float = side[1]
			if hi - lo < 0.9:
				continue
			if hi - lo > 4.4:
				var m2 := (lo + hi) * 0.5
				pieces.append([lo, m2 - 0.06, "side"])
				pieces.append([m2 + 0.06, hi, "side"])
			else:
				pieces.append([lo, hi, "side"])
	pieces.sort_custom(func(x: Array, y: Array) -> bool: return x[2] == "main" and y[2] != "main")
	for pc: Array in pieces:
		var lo: float = pc[0]
		var hi: float = pc[1]
		var kind: String = pc[2]
		var m := maxi(2, int((hi - lo) / 0.5))
		var outer := PackedVector2Array()
		for i in m + 1:
			var p := _along(poly, s0 + lo + (hi - lo) * i / m)
			p += (p - mid).normalized() * 0.15
			var pk := _porch_in(d, p, mid)
			outer.append(p + pk)
		var ch := (outer[outer.size() - 1] - outer[0]).normalized()
		var nn := ch.orthogonal()
		var cm := outer[0].lerp(outer[outer.size() - 1], 0.5)
		if nn.dot(mid - cm) < 0.0:
			nn = -nn
		var reach := nn.dot(mid - cm)
		var dr := MAIN_DEPTH if kind == "main" else SIDE_DEPTH
		var dep := maxf(0.9, minf(rng.randf_range(dr.x, dr.y), reach - (HALL_KEEP if hall else CORE_KEEP)))
		var fp := PackedVector2Array(outer)
		for i in range(outer.size() - 1, -1, -1):
			var p := outer[i]
			fp.append(p + nn * (dep - nn.dot(p - cm)))
		var shape := _fit(fp, poly, occ + porch)
		if shape.is_empty():
			continue
		occ.append(shape)
		var storeys := (3 if rng.randf() < 0.25 else 2) if kind == "main" else rng.randi_range(1, 2)
		mine.append({"poly": shape, "ridge": nn if kind == "main" else ch, "storeys": storeys, "kind": kind,
			"y": float(d.y), "thatch": rng.randf() < (0.25 if kind == "main" else 0.45)})
	if not hall:
		_fill_middle(d, poly, mid, occ, porch, rng, mine)
	_drop_lone(mine)
	out.append_array(mine)


static func _fill_middle(d: Dictionary, poly: PackedVector2Array, mid: Vector2, occ: Array[PackedVector2Array],
		porch: Array[PackedVector2Array], rng: RandomNumberGenerator, mine: Array[Dictionary]) -> void:
	# The middle: a grid of small houses, each cut to what is left; one
	# square stays a yard.
	var ax := _main_axis(poly)
	var av := ax.orthogonal()
	var lo_u := INF
	var hi_u := -INF
	var lo_v := INF
	var hi_v := -INF
	for q in poly:
		lo_u = minf(lo_u, (q - mid).dot(ax))
		hi_u = maxf(hi_u, (q - mid).dot(ax))
		lo_v = minf(lo_v, (q - mid).dot(av))
		hi_v = maxf(hi_v, (q - mid).dot(av))
	var cells_: Array = []
	var row := 0
	var vv := lo_v
	while vv < hi_v:
		var uu := lo_u - (FILL.x * 0.5 if row % 2 == 1 else 0.0)
		while uu < hi_u:
			cells_.append(Vector2(uu, vv))
			uu += FILL.x + rng.randf_range(-0.3, 0.3)
		vv += FILL.y
		row += 1
	var fills: Array = []
	for cu: Vector2 in cells_:
		var w := FILL.x + rng.randf_range(-0.2, 0.3)
		var dp := FILL.y + rng.randf_range(-0.1, 0.2)
		var c0 := mid + ax * cu.x + av * cu.y
		var q := PackedVector2Array([c0, c0 + ax * w, c0 + ax * w + av * dp, c0 + av * dp])
		var shape := _fit(q, poly, occ + porch)
		if shape.is_empty() or absf(LandGenerator.polygon_area(shape)) < 0.3 * w * dp:
			continue
		fills.append([shape, ax if rng.randf() < 0.5 else av])
	if fills.size() > 1:
		fills.remove_at(rng.randi() % fills.size()) # (the yard)
	for f: Array in fills:
		var shape: PackedVector2Array = f[0]
		# Cut again: neighbours in the grid overlap a little.
		var cut := _fit(shape, poly, occ)
		if cut.is_empty():
			continue
		occ.append(cut)
		mine.append({"poly": cut, "ridge": f[1], "storeys": 2, "kind": "fill",
			"y": float(d.y), "thatch": rng.randf() < 0.3})


## Where a rim building (out on the water, back to the deck) goes on deck d:
## the rim point facing open water widest for `width` and clear `reach` out,
## facing `toward` (the camera) if it can, with water another `beyond` out
## past that (boats lying off a pier). {at (on the rim), out (unit), s
## (along the plank outline from its first point)}, or {} if none.
static func rim_spot(gen: LandGenerator, d: Dictionary, width: float, reach: float,
		toward := Vector2.DOWN, beyond := 0.0) -> Dictionary:
	var poly: PackedVector2Array = d.poly
	var mid := LandGenerator.polygon_centroid(poly)
	var n := poly.size()
	var best := -INF
	var res := {}
	var run := 0.0
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var l := a.distance_to(e)
		var t := (e - a) / maxf(l, 1e-4)
		var o := t.orthogonal()
		if o.dot((a + e) * 0.5 - mid) < 0.0:
			o = -o
		var k := 0.0
		while k <= l:
			var at := a + t * k
			var ok := true
			for u: float in [-0.5, 0.0, 0.5]:
				for r: float in [0.6, reach * 0.5, reach + 0.6]:
					var q := at + t * width * u + o * r
					if not gen.is_water(q, 0.2) or gen.near_deck(q, 0.5):
						ok = false
				if beyond > 0.0 and (not gen.is_water(at + t * width * u + o * (reach + beyond), 0.1)
						or gen.near_deck(at + t * width * u + o * (reach + beyond), 0.5)):
					ok = false
			for w in gen.deck_ways:
				if Geometry2D.get_closest_point_to_segment(at, w.a, w.b).distance_to(at) < width * 0.5 + 0.8:
					ok = false
			if ok:
				var sc := o.dot(toward) + mid.distance_to(at) * 0.05
				if sc > best:
					best = sc
					res = {"at": at, "out": o, "s": run + k}
			k += 0.25
		run += l
	return res


## The landing on the deck before a rim building (its spot: rim_spot, "w").
static func landing(spot: Dictionary) -> PackedVector2Array:
	var at: Vector2 = spot.at
	var o: Vector2 = spot.out
	var t := o.orthogonal() * float(spot.w) * 0.5
	return PackedVector2Array([at - t, at + t, at + t - o * LANDING, at - t - o * LANDING])


## The fishers' things by their huts (`piers`: Village.town_piers; a spot's
## "hut": [its middle, width, length]) on the deck either side: a net on its
## rack, baskets of fish, barrels - none where there is no room - and the
## stilts under the part out over the water. As clutter().
static func fishing(gen: LandGenerator, piers: Array[Dictionary], houses: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in piers.size():
		var s: Dictionary = piers[k].spot
		var y := float(piers[k].y)
		var o: Vector2 = s.out
		var t := o.orthogonal() * (1.0 if k % 2 == 0 else -1.0)
		var c: Vector2 = s.hut[0]
		var hw: float = s.hut[1]
		var hl: float = s.hut[2]
		for z: float in [0.2, 0.34, 0.48]:
			for x: float in [-0.46, 0.0, 0.46]:
				var q := c + o * hl * z + t * hw * x
				if not gen.on_deck(q):
					out.append({"kind": "prop", "at": q, "y": y, "heap": 7, "yaw": 0.0})
		var along := atan2(o.y, o.x)
		# [side, off the hut's wall, in from the rim, heap, yaw]
		# (Goods waiting at the pier too: crates, sacks.)
		for e: Array in [[1.0, 0.4, 1.2, 6, along], [-1.0, 0.45, 0.6, 4, along], [-1.0, 0.5, 1.5, 1, along + 0.4],
				[1.0, 0.5, 2.6, 4, along + 0.2], [-1.0, 0.5, 2.5, 0, along + 0.3], [1.0, 0.45, 3.5, 5, along]]:
			var side := t * float(e[0])
			var p := (s.at as Vector2) + side * (hw * 0.5 + float(e[1])) - o * float(e[2])
			var reach := 0.85 if int(e[3]) == 6 else 0.4
			for i in 10:
				if gen.on_deck(p) and gen.on_deck(p + o * reach) and gen.on_deck(p + side * 0.2) and not under(houses, p) \
						and not under(houses, p + o * reach) and not under(houses, p - o * reach):
					out.append({"kind": "prop", "at": p, "y": y, "heap": int(e[3]), "yaw": float(e[4])})
					break
				p -= o * 0.25
	return out


## Clutter on every deck - crates, barrels, rope coils, reed bundles,
## baskets of fish, sacks - in little heaps against the house walls and
## along the rim, clear of gangway ends; on decks without houses (`ids` are
## those with) only along the rim, the middle left for the clan to build.
## [{kind "prop", at, y, heap (0..5), yaw}].
static func clutter(gen: LandGenerator, ids: PackedInt32Array, houses: Array[Dictionary], solids: Array,
		seed_: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 77
	var blocks: Array[PackedVector2Array] = []
	for h in houses:
		if h.has("poly"):
			var g := Geometry2D.offset_polygon(h.poly, 0.12)
			blocks.append(g[0] if not g.is_empty() else h.poly)
	for sp: PackedVector2Array in solids:
		var g := Geometry2D.offset_polygon(sp, 0.4)
		blocks.append(g[0] if not g.is_empty() else sp)
	for d in gen.decks:
		var poly: PackedVector2Array = d.poly
		var town := ids.has(int(d.id))
		var inner := Geometry2D.offset_polygon(poly, -0.3)
		if inner.is_empty():
			continue
		var lo := poly[0]
		var hi := poly[0]
		for q in poly:
			lo = lo.min(q)
			hi = hi.max(q)
		var cand: Array = [] # [point, score]
		var y := lo.y
		while y < hi.y:
			var x := lo.x
			while x < hi.x:
				var p := Vector2(x, y) + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
				x += 0.5
				if not Geometry2D.is_point_in_polygon(p, inner[0]):
					continue
				var rim := INF
				for i in poly.size():
					rim = minf(rim, Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]).distance_to(p))
				if not town and rim > 1.1:
					continue
				var ok := true
				var wall := INF
				for bl in blocks:
					if Geometry2D.is_point_in_polygon(p, bl):
						ok = false
						break
					for i in bl.size():
						wall = minf(wall, Geometry2D.get_closest_point_to_segment(p, bl[i], bl[(i + 1) % bl.size()]).distance_to(p))
				if not ok:
					continue
				for w in gen.deck_ways:
					for e: Vector2 in [w.a, w.b]:
						if e.distance_to(p) < 1.3:
							ok = false
				if ok:
					cand.append([p, minf(wall, rim) + rng.randf() * 0.4])
			y += 0.5
		cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
		var want := rng.randi_range(6, 10) if town else rng.randi_range(4, 6)
		var picked: Array[Vector2] = []
		for c: Array in cand:
			if picked.size() >= want:
				break
			var p: Vector2 = c[0]
			var free := true
			for q in picked:
				if q.distance_to(p) < 1.6:
					free = false
			if free:
				picked.append(p)
				out.append({"kind": "prop", "at": p, "y": float(d.y), "heap": rng.randi_range(0, 5), "yaw": rng.randf() * TAU})
	return out


## Slim houses (side buildings, fillers, a main squeezed under SLIM_AREA by
## a hall) that would stand nearly alone go: each needs two neighbours it
## touches, or one if that is a full main house - again until none goes (a
## removed one may leave another alone).
static func _drop_lone(mine: Array[Dictionary]) -> void:
	var changed := true
	while changed:
		changed = false
		for i in range(mine.size() - 1, -1, -1):
			var h := mine[i]
			if _full(h):
				continue
			var grown := Geometry2D.offset_polygon(h.poly, 0.15)
			if grown.is_empty():
				continue
			var touch := 0
			var by_main := false
			for j in mine.size():
				if j == i:
					continue
				if not Geometry2D.intersect_polygons(grown[0], mine[j].poly).is_empty():
					touch += 1
					by_main = by_main or _full(mine[j])
			if touch >= 2 or (by_main and touch >= 1):
				continue
			mine.remove_at(i)
			changed = true


static func _full(h: Dictionary) -> bool:
	return h.kind == "main" and absf(LandGenerator.polygon_area(h.poly)) >= SLIM_AREA


## shape inside `within`, cut back by every one of `cuts`: its biggest
## piece, empty if under MIN_AREA.
static func _fit(shape: PackedVector2Array, within: PackedVector2Array, cuts: Array) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(within, 0.1)
	var parts: Array = Geometry2D.intersect_polygons(shape, grown[0] if not grown.is_empty() else within)
	for cut: PackedVector2Array in cuts:
		var next: Array = []
		for pt: PackedVector2Array in parts:
			for r in Geometry2D.clip_polygons(pt, cut):
				if not Geometry2D.is_polygon_clockwise(r):
					next.append(r)
		parts = next
	var best := PackedVector2Array()
	var area := MIN_AREA
	for pt: PackedVector2Array in parts:
		if Geometry2D.is_polygon_clockwise(pt):
			continue
		var a := absf(LandGenerator.polygon_area(pt))
		if a > area:
			area = a
			best = pt
	return _straight(best)


## The outline with the points that hardly bend it left out (the rim's and
## the cuts' many short runs): whole walls, room for doors and windows.
static func _straight(poly: PackedVector2Array) -> PackedVector2Array:
	var out := poly.duplicate()
	while out.size() > 4:
		var least := 0.16
		var drop := -1
		for i in out.size():
			var a := out[(i - 1 + out.size()) % out.size()]
			var e := out[(i + 1) % out.size()]
			var off := Geometry2D.get_closest_point_to_segment(out[i], a, e).distance_to(out[i])
			if off < least:
				least = off
				drop = i
		if drop < 0:
			break
		out.remove_at(drop)
	return out


## How far p moves in when the deck edge nearest it is a porch edge.
static func _porch_in(d: Dictionary, p: Vector2, mid: Vector2) -> Vector2:
	var best := INF
	var push := Vector2.ZERO
	for e: Array in d.edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var dd := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
		if dd < best:
			best = dd
			push = Vector2.ZERO
			if int(e[2]) == LandGenerator.DECK_EDGE_PORCH:
				var inn := (b - a).normalized().orthogonal()
				if inn.dot(mid - a) < 0.0:
					inn = -inn
				push = inn * (PORCH + 0.15)
	return push if best < 1.6 else Vector2.ZERO


static func _main_axis(poly: PackedVector2Array) -> Vector2:
	var m := LandGenerator.polygon_centroid(poly)
	var sxx := 0.0
	var syy := 0.0
	var sxy := 0.0
	for q in poly:
		var o := q - m
		sxx += o.x * o.x
		syy += o.y * o.y
		sxy += o.x * o.y
	return Vector2.from_angle(0.5 * atan2(2.0 * sxy, sxx - syy))


static func _along(poly: PackedVector2Array, s: float) -> Vector2:
	var n := poly.size()
	var perim := 0.0
	for i in n:
		perim += poly[i].distance_to(poly[(i + 1) % n])
	s = fposmod(s, perim)
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var l := a.distance_to(e)
		if s <= l:
			return a.lerp(e, s / maxf(l, 1e-4))
		s -= l
	return poly[0]


# ---------------------------------------------------------------------------
# Mesh
# ---------------------------------------------------------------------------

## The windows and doors of the last build: [{at (the pane's middle, world),
## al (along the wall), n (out of it), w, h, door}] - lit at night by TownLife, not by the
## buildings' glow (their panes are dark).
static var _windows: Array[Dictionary] = []
static var _wl := 0.0


## All houses as one mesh, null if none. Its mesh's meta "windows": _windows.
static func build(gen: LandGenerator, houses: Array[Dictionary], seed_: int) -> MeshInstance3D:
	if houses.is_empty():
		return null
	var wl := gen.settings.water_level
	_windows = []
	_wl = wl
	var b := B._B.new()
	b.rng.seed = seed_
	for h in houses:
		if h.kind == "steps":
			_steps(b, h, wl)
		elif h.kind == "rail":
			_rail(b, h, wl)
		elif h.kind == "prop":
			_heap(b, h, wl)
		else:
			_house(b, h, float(h.y) - wl)
	var mi := MeshInstance3D.new()
	mi.name = "TownHouses"
	mi.mesh = b.commit(LOOK.material())
	mi.mesh.set_meta("windows", _windows.duplicate())
	mi.position = Vector3(0, wl, 0)
	return mi


static func _house(b: B._B, h: Dictionary, y0: float) -> void:
	var poly: PackedVector2Array = h.poly
	var ridge: Vector2 = h.ridge
	var nrm := ridge.orthogonal()
	var rng := b.rng
	var mid := LandGenerator.polygon_centroid(poly)
	var hw := 0.0
	for q in poly:
		hw = maxf(hw, absf((q - mid).dot(nrm)))
	var eave := y0 + int(h.storeys) * STOREY + rng.randf_range(0.0, 0.14)
	var pitch := PITCH * rng.randf_range(0.9, 1.1)
	var roof_y := func(q: Vector2) -> float: return eave + pitch * (hw - absf((q - mid).dot(nrm)))
	# Where the clay begins: at the ground, or over a stone storey (`stone`:
	# CraftTown's).
	var foot := y0
	var upper := h
	if h.get("stone", false):
		foot = y0 + STOREY
		upper = h.duplicate()
		upper.storeys = int(h.storeys) - 1
	b.begin_piece()
	# The frame on its own dice (look trials: the rest stays as it was).
	var frng := RandomNumberGenerator.new()
	frng.seed = hash(Vector2i((mid * 100.0).round()))
	var pick: String = LOOK.choice("frames")
	if pick == "A": # mixed from house to house
		pick = ["B", "M", "C"][frng.randi() % 3]
	var style: Dictionary = FRAMES[pick]
	# Cream daub from the deck to the roof, each edge split where it crosses
	# the ridge line; the timber frame stands on it.
	var k := rng.randf_range(0.9, 1.08)
	var n := poly.size()
	var walls: Array = [] # [a, e, length, out, gable]
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var l := a.distance_to(e)
		if l < 0.03:
			continue
		var out := (e - a).orthogonal() / l
		if out.dot((a + e) * 0.5 - mid) < 0.0:
			out = -out
		var nn := Vector3(out.x, 0, out.y)
		var da := (a - mid).dot(nrm)
		var de := (e - mid).dot(nrm)
		var pts: Array[Vector2] = [a]
		if da * de < 0.0:
			pts.append(a.lerp(e, da / (da - de)))
		pts.append(e)
		b.tint = Color(k, k, k * 0.98)
		var run := 0.0
		for j in pts.size() - 1:
			var p0 := pts[j]
			var p1 := pts[j + 1]
			var lj := p0.distance_to(p1)
			var t0: float = roof_y.call(p0)
			var t1: float = roof_y.call(p1)
			b.poly([Vector3(p0.x, foot, p0.y), Vector3(p1.x, foot, p1.y), Vector3(p1.x, t1, p1.y), Vector3(p0.x, t0, p0.y)],
				[Vector2(run, 0), Vector2(run + lj, 0), Vector2(run + lj, t1 - foot), Vector2(run, t0 - foot)],
				nn, Vector2(l, maxf(t0, t1) - foot), B.Mat.DAUB)
			if foot > y0: # (its ground storey of stone, down into a slope)
				b.tint = Color(k, k, k)
				b.quad([Vector3(p0.x, y0 - 0.6, p0.y), Vector3(p1.x, y0 - 0.6, p1.y), Vector3(p1.x, foot, p1.y), Vector3(p0.x, foot, p0.y)],
					[Vector2(run, 0), Vector2(run + lj, 0), Vector2(run + lj, foot - y0 + 0.6), Vector2(run, foot - y0 + 0.6)],
					nn, Vector2(l, foot - y0 + 0.6), B.Mat.STONE)
			# The shade the eaves throw on it.
			b.tint = Color(0.42, 0.4, 0.4)
			var f := nn * 0.012
			var sh := 0.34
			b.poly([Vector3(p0.x, maxf(y0, t0 - sh), p0.y) + f, Vector3(p1.x, maxf(y0, t1 - sh), p1.y) + f, Vector3(p1.x, t1, p1.y) + f, Vector3(p0.x, t0, p0.y) + f],
				[Vector2(run, 1), Vector2(run + lj, 1), Vector2(run + lj, 1.0 + sh), Vector2(run, 1.0 + sh)], nn, Vector2(l, 2.0), B.Mat.DAUB)
			b.tint = Color(k, k, k * 0.98)
			run += lj
		if l > 0.5:
			walls.append([a, e, l, out])
			b.tint = FRAME_TINT
			_frame(b, a, e, l, nn, pts, foot, upper, roof_y, style)
	# Corner posts.
	b.tint = FRAME_TINT
	for i in n:
		var q := poly[i]
		if poly[i].distance_to(poly[(i + 1) % n]) > 0.5 or poly[i].distance_to(poly[i - 1]) > 0.5:
			b.beam(Vector3(q.x, foot, q.y), Vector3(q.x, roof_y.call(q) - 0.05, q.y), POST * 1.2, 4, B.Mat.TIMBER)
	_openings(b, walls, h, y0, roof_y, frng, style)
	b.tint = Color.WHITE
	b.end_piece()
	_roof(b, h, poly, mid, ridge, nrm, roof_y, rng)


static func _bays(l: float, style: Dictionary) -> int:
	return maxi(1, roundi(l / float(style.bay)))


## The timber frame on the wall a - e (`pts`: with the ridge's foot between
## them where it crosses): sill, a band at each storey, posts between the
## bays, in a gable two braces up to the ridge.
static func _frame(b: B._B, a: Vector2, e: Vector2, l: float, nn: Vector3, pts: Array[Vector2], y0: float,
		h: Dictionary, roof_y: Callable, style: Dictionary) -> void:
	var f := nn * 0.03
	b.beam(Vector3(a.x, y0 + 0.05, a.y) + f, Vector3(e.x, y0 + 0.05, e.y) + f, POST * 0.7, 4, B.Mat.TIMBER)
	var low := minf(roof_y.call(a), roof_y.call(e))
	var band := y0
	for st in int(h.storeys):
		var yy := y0 + (st + 1) * STOREY
		if yy < low + 0.02 and (bool(style.bands) or st == int(h.storeys) - 1):
			band = yy
			b.beam(Vector3(a.x, yy, a.y) + f, Vector3(e.x, yy, e.y) + f, POST * 0.85, 4, B.Mat.TIMBER)
	var nb := _bays(l, style)
	for i in range(1, nb):
		var q := a.lerp(e, float(i) / nb)
		b.beam(Vector3(q.x, y0, q.y) + f * 0.6, Vector3(q.x, roof_y.call(q) - 0.04, q.y) + f * 0.6, POST * 0.9, 4, B.Mat.TIMBER)
	if pts.size() < 3 or not bool(style.gable):
		return
	var pk := pts[1]
	var top: float = roof_y.call(pk)
	if top - band < 0.7:
		return
	for end: Vector2 in [a, e]:
		var foot := pk.lerp(end, 0.12)
		var head := pk.lerp(end, 0.6)
		var hy: float = minf(roof_y.call(head) - 0.08, band + 0.9)
		if hy > band + 0.3:
			b.beam(Vector3(foot.x, band, foot.y) + f * 1.3, Vector3(head.x, hy, head.y) + f * 1.3, POST * 0.75, 4, B.Mat.TIMBER)


## Openings, one to a bay of the frame: a passage through the ground storey
## (the longest wall and the one across from it: walkers pass under the
## houses), a door, framed windows; some upper bays get a diagonal brace.
static func _openings(b: B._B, walls: Array, h: Dictionary, y0: float, roof_y: Callable,
		rng: RandomNumberGenerator, style: Dictionary) -> void:
	if walls.is_empty():
		return
	walls.sort_custom(func(x: Array, y: Array) -> bool: return float(x[2]) > float(y[2]))
	var taken := {} # [wall, bay] of a ground opening
	var pass_b := -1
	var low := 1.0
	for i in range(1, walls.size()):
		var d := (walls[i][3] as Vector2).dot(walls[0][3])
		if d < low and float(walls[i][2]) > 0.9:
			low = d
			pass_b = i
	for wi: int in [0, pass_b]:
		if wi < 0 or (wi == pass_b and low > -0.5):
			continue
		var w: Array = walls[wi]
		var nb := _bays(w[2], style)
		var bay := nb / 2
		_framed(b, w, (bay + 0.5) / nb, y0, minf(0.66, float(w[2]) / nb - 0.2), 0.64, B.Mat.DARK, false)
		taken[Vector2i(wi, bay)] = true
	for wi in walls.size():
		var nb := _bays(walls[wi][2], style)
		var bay := rng.randi() % nb
		if taken.has(Vector2i(wi, bay)):
			bay = (bay + 1) % nb
		if taken.has(Vector2i(wi, bay)) or float(walls[wi][2]) / nb < 0.7:
			continue
		_framed(b, walls[wi], (bay + 0.5) / nb, y0, 0.42, 0.62, B.Mat.DOOR, false)
		taken[Vector2i(wi, bay)] = true
		if wi > 0:
			break
	for wi in walls.size():
		var w: Array = walls[wi]
		var l: float = w[2]
		var nb := _bays(l, style)
		for bay in nb:
			var t := (bay + 0.5) / nb
			var p: Vector2 = (w[0] as Vector2).lerp(w[1], t)
			for st in int(h.storeys):
				if st == 0 and taken.has(Vector2i(wi, bay)):
					continue
				var wy := y0 + st * STOREY + (0.28 if st == 0 else 0.2)
				if wy + 0.34 > float(roof_y.call(p)) - 0.06:
					continue
				var roll := rng.randf()
				if roll < 0.5:
					_framed(b, w, t, wy, 0.26, 0.3, B.Mat.WINDOW, true)
				elif roll > 1.0 - float(style.brace) and l / nb > 0.6:
					# A brace across the bay.
					var nn := Vector3(w[3].x, 0, w[3].y) * 0.035
					var s := 1.0 if rng.randf() < 0.5 else -1.0
					var q0: Vector2 = (w[0] as Vector2).lerp(w[1], t - 0.4 * s / nb)
					var q1: Vector2 = (w[0] as Vector2).lerp(w[1], t + 0.4 * s / nb)
					var yb := y0 + st * STOREY + 0.08
					var yt := minf(yb + STOREY - 0.12, float(roof_y.call(q1)) - 0.05)
					b.beam(Vector3(q0.x, yb, q0.y) + nn, Vector3(q1.x, yt, q1.y) + nn, POST * 0.65, 4, B.Mat.TIMBER)


## A framed opening on wall w ([a, e, length, out]) at `t` along it, its foot
## at height y: the pane (or door, or dark passage) and a timber frame.
static func _framed(b: B._B, w: Array, t: float, y: float, width: float, height: float, mat: int, sill: bool,
		own := false) -> void:
	var a: Vector2 = w[0]
	var e: Vector2 = w[1]
	var o: Vector2 = w[3]
	var p := a.lerp(e, t)
	var al := Vector3(e.x - a.x, 0, e.y - a.y).normalized()
	var nn := Vector3(o.x, 0, o.y)
	var base := Vector3(p.x, y, p.y)
	# (A window's pane dark: TownLife lights it, some and not all, at night -
	# but the player's `own` (TownHouseGen), which glow with the village's.)
	B._rect_on(b, base + nn * 0.025, al, nn, width, height, B.Mat.DARK if mat == B.Mat.WINDOW and not own else mat)
	if not own and (mat == B.Mat.WINDOW or mat == B.Mat.DOOR):
		_windows.append({"at": base + nn * 0.03 + Vector3(0, _wl + height * 0.5, 0), "al": al, "n": nn, "w": width, "h": height,
			"door": mat == B.Mat.DOOR})
	var f := nn * 0.04
	var hw := al * (width * 0.5 + 0.025)
	var r := 0.026 if mat == B.Mat.WINDOW else 0.04
	var was := b.tint
	b.tint = FRAME_TINT
	if sill: # shutters, folded back
		for sg: float in [-1.0, 1.0]:
			B._rect_on(b, base + nn * 0.03 + al * sg * (width * 0.5 + 0.1), al, nn, 0.11, height, B.Mat.BOARD)
	b.beam(base + f - hw, base + f - hw + Vector3(0, height + 0.03, 0), r, 4, B.Mat.TIMBER)
	b.beam(base + f + hw, base + f + hw + Vector3(0, height + 0.03, 0), r, 4, B.Mat.TIMBER)
	b.beam(base + f - hw * 1.15 + Vector3(0, height + 0.03, 0), base + f + hw * 1.15 + Vector3(0, height + 0.03, 0), r * 1.2, 4, B.Mat.TIMBER)
	if sill:
		b.beam(base + f - hw * 1.2 - Vector3(0, 0.01, 0), base + f + hw * 1.2 - Vector3(0, 0.01, 0), r * 1.1, 4, B.Mat.TIMBER)
	b.tint = was


## One heap of clutter (h.heap picks which), world units.
static func _heap(b: B._B, h: Dictionary, wl: float) -> void:
	var at: Vector2 = h.at
	var c := Vector3(at.x, float(h.y) - wl, at.y)
	var u := Vector3(cos(h.yaw), 0, sin(h.yaw))
	var v := Vector3(-u.z, 0, u.x)
	var rng := b.rng
	match int(h.heap):
		0: # crates, one on top now and then
			for i in rng.randi_range(1, 3):
				var s := rng.randf_range(0.32, 0.46)
				var p := c + u * (i * 0.48 - 0.4) + v * rng.randf_range(-0.1, 0.1)
				var k := rng.randf_range(0.95, 1.25)
				b.tint = Color(k, k * 0.96, k * 0.9)
				b.box(p, Vector3(s, s * 0.85, s), B.Mat.PLANKS)
				if rng.randf() < 0.35:
					b.box(p + Vector3(0, s * 0.85, 0), Vector3(s * 0.8, s * 0.7, s * 0.8), B.Mat.PLANKS)
			b.tint = Color.WHITE
		1: # barrels
			for i in rng.randi_range(1, 3):
				B._barrel(b, c + u * (i * 0.32 - 0.3) + v * rng.randf_range(-0.12, 0.12), 0.14, 0.34)
		2: # rope coils and a barrel
			B._rope_coil(b, c, 0.2)
			B._rope_coil(b, c + Vector3(0, 0.03, 0), 0.16)
			if rng.randf() < 0.6:
				B._barrel(b, c + u * 0.45, 0.13, 0.3)
		3: # reed bundles leaning together
			for i in rng.randi_range(2, 4):
				B._bundle(b, c + u * (i * 0.16 - 0.2) + v * rng.randf_range(-0.08, 0.08), 0.07, rng.randf_range(0.6, 0.85))
		4: # baskets of fish, a sack
			for i in rng.randi_range(1, 3):
				B._basket(b, c + u * (i * 0.3 - 0.3), 0.13, 0.16, Color(0.75, 0.78, 0.8))
			B._sack(b, c + v * 0.3, 0.12, 0.3)
		7: # a stilt down into the lake
			b.beam(c + Vector3(0, -2.0, 0), c, 0.08, 5, B.Mat.TIMBER)
		6: # a net drying on its rack, floats along its top
			var a := c - u * 0.75
			var e := c + u * 0.75
			for q: Vector3 in [a, e]:
				b.beam(q, q + Vector3(0, 1.15, 0), 0.05, 4, B.Mat.TIMBER)
			b.beam(a + Vector3(0, 1.08, 0) - u * 0.12, e + Vector3(0, 1.08, 0) + u * 0.12, 0.045, 4, B.Mat.TIMBER)
			B._sheet_quad(b, [a + Vector3(0, 0.2, 0) + v * 0.12, e + Vector3(0, 0.3, 0) + v * 0.16,
				e + Vector3(0, 1.08, 0) + v * 0.05, a + Vector3(0, 1.08, 0) + v * 0.05], B.Mat.NET)
			b.tint = Color(1.0, 0.8, 0.6)
			for i in 4:
				b.box(a.lerp(e, 0.14 + i * 0.24) + Vector3(0, 1.0, 0) + v * 0.07, Vector3(0.1, 0.08, 0.06), B.Mat.CLOTH)
			b.tint = Color.WHITE
		_: # sacks and a crate
			for i in rng.randi_range(2, 3):
				B._sack(b, c + u * (i * 0.26 - 0.3) + v * rng.randf_range(-0.08, 0.08), 0.12, 0.3)
			b.box(c + v * -0.38, Vector3(0.38, 0.32, 0.38), B.Mat.PLANKS)


## Steps from the deck's rim down to a rim building's floor (`down` below
## the deck), out along `out`.
static func _steps(b: B._B, h: Dictionary, wl: float) -> void:
	var at: Vector2 = h.at
	var o: Vector2 = h.out
	var t := o.orthogonal()
	var top := float(h.y) - wl
	var drop: float = h.down
	var run := maxf(0.5, drop * 1.1)
	var w := 0.8
	var a := Vector3(at.x, top, at.y)
	var e := Vector3(at.x + o.x * run, top - drop, at.y + o.y * run)
	var side := Vector3(t.x, 0, t.y) * w * 0.5
	for sg: float in [-1.0, 1.0]:
		b.beam(a + side * sg + Vector3(0, -0.05, 0), e + side * sg + Vector3(0, -0.05, 0), 0.04, 4, B.Mat.TIMBER)
	var n := maxi(2, roundi(drop / 0.18))
	var fwd := Vector3(o.x, 0, o.y)
	for i in n:
		var q := a.lerp(e, (i + 0.5) / n)
		var k := b.rng.randf_range(0.8, 1.0)
		b.tint = Color(k, k, k)
		var hf := fwd * run / n * 0.5
		b.quad([q - side - hf, q + side - hf, q + side + hf, q - side + hf],
			[Vector2(0, 0), Vector2(w, 0), Vector2(w, run / n), Vector2(0, run / n)], Vector3.UP, Vector2(w, run / n), B.Mat.BOARD)
	b.tint = Color.WHITE


## Two planes over the footprint (grown by OVERHANG), split at the ridge.
static func _roof(b: B._B, h: Dictionary, poly: PackedVector2Array, mid: Vector2, ridge: Vector2, nrm: Vector2,
		roof_y: Callable, rng: RandomNumberGenerator) -> void:
	var grown := Geometry2D.offset_polygon(poly, OVERHANG)
	var rp := grown[0] if not grown.is_empty() else poly
	var mat := B.Mat.THATCH if h.thatch else B.Mat.SHINGLES
	var k := rng.randf_range(0.85, 1.1)
	var base: Color = THATCH_TINT if h.thatch else SHINGLE
	b.tint = Color(base.r * k, base.g * k, base.b * k)
	var far := 60.0
	var t := 0.14
	b.begin_piece()
	for sgn: float in [1.0, -1.0]:
		var half := PackedVector2Array([mid - ridge * far, mid + ridge * far, mid + ridge * far + nrm * far * sgn,
			mid - ridge * far + nrm * far * sgn])
		for part in Geometry2D.intersect_polygons(rp, half):
			if part.size() < 3 or Geometry2D.is_polygon_clockwise(part):
				continue
			var tris := Geometry2D.triangulate_polygon(part)
			if tris.is_empty():
				continue
			var nn := Vector3(nrm.x * sgn * PITCH, 1.0, nrm.y * sgn * PITCH).normalized()
			var lo_u := INF
			var hi_u := -INF
			var hi_v := 0.0
			for q in part:
				lo_u = minf(lo_u, (q - mid).dot(ridge))
				hi_u = maxf(hi_u, (q - mid).dot(ridge))
				hi_v = maxf(hi_v, absf((q - mid).dot(nrm)))
			var slope := Vector2(1.0, PITCH).length()
			var size := Vector2(hi_u - lo_u, hi_v * slope)
			var uv := func(q: Vector2) -> Vector2:
				return Vector2((q - mid).dot(ridge) - lo_u, (hi_v - absf((q - mid).dot(nrm))) * slope)
			for i in range(0, tris.size(), 3):
				var qa := part[tris[i]]
				var qb := part[tris[i + 1]]
				var qc := part[tris[i + 2]]
				b.tri(Vector3(qa.x, roof_y.call(qa), qa.y), Vector3(qb.x, roof_y.call(qb), qb.y), Vector3(qc.x, roof_y.call(qc), qc.y),
					uv.call(qa), uv.call(qb), uv.call(qc), nn, size, mat)
			# Edges: a thin rim all round the slope.
			for i in part.size():
				var p0 := part[i]
				var p1 := part[(i + 1) % part.size()]
				var l := p0.distance_to(p1)
				if l < 0.02:
					continue
				var on_ridge := absf((p0 - mid).dot(nrm)) < 0.01 and absf((p1 - mid).dot(nrm)) < 0.01
				if on_ridge:
					if sgn > 0.0:
						_ridge_caps(b, p0, p1, nrm, roof_y, mat, rng)
					continue
				var o2 := (p1 - p0).orthogonal() / l
				if o2.dot(p0 - mid) < 0.0:
					o2 = -o2
				var y0v: float = roof_y.call(p0)
				var y1v: float = roof_y.call(p1)
				var lit := b.tint
				# (the dark underside of the eave; plain timber: the
				# joints of planks showed as specks between the loose ends)
				b.tint = Color(1.0, 0.95, 0.9)
				b.quad([Vector3(p0.x, y0v - t, p0.y), Vector3(p1.x, y1v - t, p1.y), Vector3(p1.x, y1v, p1.y), Vector3(p0.x, y0v, p0.y)],
					[Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)], Vector3(o2.x, 0, o2.y), Vector2(l, t), B.Mat.TIMBER)
				b.tint = lit
				_ragged(b, p0, p1, o2, nn, roof_y, mat, rng)
	b.end_piece()
	b.tint = Color.WHITE
	# A chimney now and then, up through the ridge: a pale cap, open on top.
	if rng.randf() < 0.55:
		var lo := INF
		var hi := -INF
		for q in poly:
			lo = minf(lo, (q - mid).dot(ridge))
			hi = maxf(hi, (q - mid).dot(ridge))
		var along := lerpf(lo, hi, rng.randf_range(0.25, 0.75))
		var c := mid + ridge * along + nrm * rng.randf_range(-0.35, 0.35)
		if Geometry2D.is_point_in_polygon(c, poly):
			var top: float = roof_y.call(mid) + rng.randf_range(0.25, 0.5)
			var foot: float = roof_y.call(c) - 0.3
			b.box(Vector3(c.x, foot, c.y), Vector3(0.36, top - foot, 0.36), B.Mat.STONE)
			b.tint = Color(0.8, 0.9, 1.0)
			b.box(Vector3(c.x, top, c.y), Vector3(0.5, 0.12, 0.5), B.Mat.BOARD)
			b.tint = Color(0.06, 0.06, 0.07) # (a board: no outline over the cap)
			b.rect(Vector3(c.x - 0.12, top + 0.135, c.y + 0.12), Vector3.RIGHT, Vector3.FORWARD, 0.24, 0.24, Vector3.UP, B.Mat.BOARD)
			b.tint = Color.WHITE


## The roof's edge p0 - p1 (outward `o`): the last shingles or reed ends,
## each its own length past the edge, a little proud of the slope - light
## catches them.
static func _ragged(b: B._B, p0: Vector2, p1: Vector2, o: Vector2, nn: Vector3, roof_y: Callable, mat: int,
		rng: RandomNumberGenerator) -> void:
	var l := p0.distance_to(p1)
	var step := 0.36 if mat == B.Mat.SHINGLES else 0.27
	var n := maxi(1, roundi(l / step))
	var d := (p1 - p0) / n
	var was := b.tint
	for i in n:
		var len_ := rng.randf_range(0.0, 0.285)
		var k := lerpf(0.94, rng.randf_range(0.75, 1.1), LOOK.ROOF_CONTRAST)
		b.tint = Color(was.r * k, was.g * k, was.b * k)
		var q0 := p0 + d * (i + 0.04)
		var q1 := p0 + d * (i + 0.96)
		var pts: Array = []
		for q: Vector2 in [q0 - o * 0.05, q1 - o * 0.05, q1 + o * len_, q0 + o * len_]:
			pts.append(Vector3(q.x, float(roof_y.call(q)) + 0.022, q.y))
		b.quad(pts, [Vector2(0.1, 0.27), Vector2(0.1 + step * 0.5, 0.27), Vector2(0.1 + step * 0.5, 0.1), Vector2(0.1, 0.1)],
			nn, Vector2(step, 0.3), mat)
	b.tint = was


## Caps over the ridge from p0 to p1, one lapping the next.
static func _ridge_caps(b: B._B, p0: Vector2, p1: Vector2, nrm: Vector2, roof_y: Callable, mat: int,
		rng: RandomNumberGenerator) -> void:
	var l := p0.distance_to(p1)
	var n := maxi(1, roundi(l / 0.34))
	var was := b.tint
	for i in n:
		var a := p0.lerp(p1, float(i) / n)
		var e := p0.lerp(p1, (i + 0.94) / n)
		var k := lerpf(0.96, rng.randf_range(0.8, 1.1), LOOK.ROOF_CONTRAST)
		b.tint = Color(was.r * k, was.g * k, was.b * k)
		var lift := rng.randf_range(0.03, 0.06)
		for s: float in [1.0, -1.0]:
			var w := nrm * s * rng.randf_range(0.08, 0.16)
			var at := func(q: Vector2) -> Vector3: return Vector3(q.x, float(roof_y.call(q)) + lift, q.y)
			b.quad([at.call(a + w), at.call(e + w), at.call(e), at.call(a)],
				[Vector2(0.1, 0.1), Vector2(0.28, 0.1), Vector2(0.28, 0.27), Vector2(0.1, 0.27)],
				Vector3(nrm.x * s * PITCH, 1.0, nrm.y * s * PITCH).normalized(), Vector2(0.34, 0.3), mat)
	b.tint = was


## Whether p lies under one of the houses (plan).
static func under(houses: Array[Dictionary], p: Vector2) -> bool:
	for h in houses:
		if h.has("poly") and Geometry2D.is_point_in_polygon(p, h.poly):
			return true
	return false


## Rope railings along the decks' edges on the water: posts RAIL_STEP
## apart, [{kind "rail", a, b (ends), y}] between two that both stand free.
## Open at ladders, gangways, landings and steps, where a house or another
## building (`standing`, footprints) comes to the edge, and where a deck
## lies close across.
const RAIL_STEP := 0.75
static func railings(gen: LandGenerator, houses: Array[Dictionary], standing: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in gen.decks:
		var inner := Geometry2D.offset_polygon(d.poly, -0.1)
		if inner.is_empty():
			continue
		var poly: PackedVector2Array = inner[0]
		var mid := LandGenerator.polygon_centroid(poly)
		var perim := 0.0
		for i in poly.size():
			perim += poly[i].distance_to(poly[(i + 1) % poly.size()])
		var n := maxi(4, roundi(perim / RAIL_STEP))
		for i in n:
			var ok := true
			for t: float in [0.0, 0.33, 0.66, 1.0]:
				var p := _along(poly, perim * (i + t) / n)
				if not _rail_free(gen, d, houses, standing, p, mid):
					ok = false
					break
			if ok and LOOK.choice("decks") == "C" and (i / 5) % 3 != 0:
				ok = false # (rope only in places)
			if ok:
				out.append({"kind": "rail", "a": _along(poly, perim * i / n), "b": _along(poly, perim * (i + 1.0) / n),
					"y": float(d.y)})
	return out


static func _rail_free(gen: LandGenerator, d: Dictionary, houses: Array[Dictionary], standing: Array,
		p: Vector2, mid: Vector2) -> bool:
	var o := (p - mid).normalized()
	for w in gen.deck_ways:
		if Geometry2D.get_closest_point_to_segment(p, w.a, w.b).distance_to(p) < float(w.half) + 0.1:
			return false
	for q: Vector2 in d.get("ladders", PackedVector2Array()):
		if q.distance_to(p) < 0.4:
			return false
	for h in houses:
		if h.kind == "steps":
			if (h.at as Vector2).distance_to(p) < 1.1:
				return false
		elif h.has("poly") and Geometry2D.is_point_in_polygon(p - o * 0.1, h.poly):
			return false
	for fp: PackedVector2Array in standing:
		if Geometry2D.is_point_in_polygon(p, fp) or Geometry2D.is_point_in_polygon(p + o * 0.7, fp):
			return false
	return gen.is_water(p + o * 0.8, 0.0)


static func _rail(b: B._B, h: Dictionary, wl: float) -> void:
	var y := float(h.y) - wl
	var a: Vector2 = h.a
	var e: Vector2 = h.b
	var top := 0.6
	b.tint = FRAME_TINT
	var kind: String = LOOK.PLANKS[LOOK.choice("planks")].rail
	if kind != "bars":
		if kind == "none":
			return
		b.tint = Color(0.8, 0.77, 0.74)
		b.beam(Vector3(a.x, y - 0.3, a.y), Vector3(a.x, y + top, a.y), 0.1, 5, B.Mat.TIMBER, B.Mat.LOG_END)
		if kind == "bar":
			b.beam(Vector3(a.x, y + 0.45, a.y), Vector3(e.x, y + 0.45, e.y), 0.065, 4, B.Mat.TIMBER)
		b.tint = Color.WHITE
		return
	for q: Vector2 in [a, e]:
		b.beam(Vector3(q.x, y - 0.3, q.y), Vector3(q.x, y + top, q.y), 0.1, 5, B.Mat.TIMBER, B.Mat.LOG_END)
	if LOOK.choice("decks") == "B": # a wooden rail, two bars
		for yy: float in [0.52, 0.28]:
			b.tint = Color(0.4, 0.38, 0.36)
			b.beam(Vector3(a.x, y + yy - 0.08, a.y), Vector3(e.x, y + yy - 0.08, e.y), 0.04, 4, B.Mat.TIMBER)
			b.tint = Color.WHITE
			b.beam(Vector3(a.x, y + yy, a.y), Vector3(e.x, y + yy, e.y), 0.065, 4, B.Mat.BOARD)
		return
	for yy: float in [0.48, 0.24]:
		var sag := b.rng.randf_range(0.05, 0.1)
		var last := Vector3(a.x, y + yy, a.y)
		for i in range(1, 5):
			var t := i / 4.0
			var q := a.lerp(e, t)
			var p := Vector3(q.x, y + yy - sag * 4.0 * t * (1.0 - t), q.y)
			var under_ := Vector3(0, -0.08, 0)
			b.tint = Color(0.35, 0.33, 0.3)
			b.beam(last + under_, p + under_, 0.05, 4, B.Mat.TIMBER)
			b.tint = ROPE_TINT
			b.beam(last, p, 0.05, 4, B.Mat.BOARD)
			last = p
	b.tint = Color.WHITE
