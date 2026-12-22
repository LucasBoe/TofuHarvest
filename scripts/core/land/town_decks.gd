class_name TownDecks
extends RefCounted
## The lake town's wooden decks (LandGenerator.decks, deck_ways), drawn as
## one mesh in the building material: planks laid across each cell-wide deck
## with ragged ends, a rim beam, posts down into the lake, gangways over the
## gaps and up the banks, ladders and mooring posts on the open-water sides.
## Built in world units around (0, water level, 0): model y = height above
## the water, so the building shader darkens the posts' feet at the water.

const B := preload("res://scripts/core/village/building_gen.gd")
const LOOK := preload("res://scripts/core/village/town_look.gd")
## Plank width and the gap between planks (world units).
const PLANK := 0.36
const PLANK_WIDE := 0.62 # (look trial: decks B)
const PLANK_GAP := 0.0
## Posts round a deck's rim, about this far apart.
const POST_STEP := 1.5
const POST_R := 0.085
## Mooring posts and ladders per deck, on edges facing open water.
const MOORINGS := 2


## The mesh, null if the map has no decks.
static func build(gen: LandGenerator) -> MeshInstance3D:
	if gen.decks.is_empty():
		return null
	var wl := gen.settings.water_level
	var b := B._B.new()
	b.rng.seed = gen.settings.world_seed + 991
	for d in gen.decks:
		_deck(b, gen, d, wl)
	for w in gen.deck_ways:
		_way(b, gen, w, wl)
	var mi := MeshInstance3D.new()
	mi.name = "TownDecks"
	mi.mesh = b.commit(LOOK.material())
	mi.position = Vector3(0, wl, 0)
	return mi


static func _deck(b: B._B, gen: LandGenerator, d: Dictionary, wl: float) -> void:
	var poly: PackedVector2Array = d.poly
	var y: float = float(d.y) - wl
	var rng := b.rng
	# Planks across the deck, all one way per deck, each shifted a little
	# along itself: the ends stand ragged over the rim.
	var look: Dictionary = LOOK.PLANKS[LOOK.choice("planks")]
	rng.seed = gen.settings.world_seed + 991 + int(d.id) * 31
	var dir := Vector2.from_angle(rng.randf() * PI)
	var inner: Array[PackedVector2Array] = [poly]
	if look.ring > 0.0:
		inner = Geometry2D.offset_polygon(poly, 0.1 - float(look.ring))
		_ring(b, poly, look, y, rng)
	var across := dir.orthogonal()
	var lo := INF
	var hi := -INF
	for q in poly:
		lo = minf(lo, q.dot(across))
		hi = maxf(hi, q.dot(across))
	var mid := Vector2.ZERO
	for q in poly:
		mid += q
	mid /= poly.size()
	var t := lo
	var plank: float = look.w
	var low := 0.035 if look.ring > 0.0 else 0.0 # (its edge goes under the walk)
	while t < hi:
		var w := plank * rng.randf_range(0.8, 1.2)
		var band := PackedVector2Array()
		var far := 40.0
		var c0 := mid + across * (t - mid.dot(across))
		band.append(c0 - dir * far)
		band.append(c0 + dir * far)
		band.append(c0 + dir * far + across * (w - PLANK_GAP))
		band.append(c0 - dir * far + across * (w - PLANK_GAP))
		var shift := dir * rng.randf_range(-0.14, 0.14)
		var lift := rng.randf_range(-0.012, 0.012)
		for field in inner:
			for piece in Geometry2D.intersect_polygons(field, band):
				if piece.size() >= 3:
					_plank_top(b, piece, shift, y + lift - low, dir, across, rng, look.vary, 0.06, look.level)
		t += w
	if look.kerb:
		_kerb(b, poly, y, rng)
	# (what follows stays put whatever the boards)
	rng.seed = gen.settings.world_seed + 1991 + int(d.id) * 31
	# Rim beam round the deck, a little under the planks.
	var rim := _thin(poly, 0.9)
	for i in rim.size():
		var a2 := rim[i]
		var e2 := rim[(i + 1) % rim.size()]
		var ya := y - 0.07 + rng.randf_range(-0.015, 0.015)
		b.beam(Vector3(a2.x, ya, a2.y), Vector3(e2.x, ya, e2.y), 0.075, 5, B.Mat.TIMBER, B.Mat.LOG_END)
	# Posts round the rim, down to the lake floor; now and then one stands
	# up past the planks.
	var perim := 0.0
	for i in poly.size():
		perim += poly[i].distance_to(poly[(i + 1) % poly.size()])
	var n := maxi(6, roundi(perim / float(look.step)))
	for k in n:
		var p := _along(poly, perim * (k + rng.randf_range(-0.2, 0.2)) / n)
		var foot := gen.ground_at(p) - wl
		var top := y - 0.02
		if rng.randf() < 0.18:
			top += rng.randf_range(0.25, 0.6)
		var r := POST_R * float(look.post) * rng.randf_range(0.8, 1.2)
		b.tint = Color.WHITE if LOOK.choice("planks") == "A" else Color(0.72, 0.7, 0.68) # (no white cut ends)
		b.beam(Vector3(p.x, foot - 0.1, p.y), Vector3(p.x + rng.randf_range(-0.04, 0.04), top, p.y + rng.randf_range(-0.04, 0.04)),
			r, 5, B.Mat.TIMBER, B.Mat.LOG_END)
	b.tint = Color.WHITE
	rng.seed = gen.settings.world_seed + 2991 + int(d.id) * 31
	# Ladders and mooring posts where the deck faces open water.
	var spots := _open_water_spots(gen, d, poly, rng)
	var ladders := PackedVector2Array() # (kept open by the railing)
	for i in spots.size():
		var s: Array = spots[i]
		var p: Vector2 = s[0]
		var out: Vector2 = s[1]
		if i % 2 == 0:
			ladders.append(p)
			var top3 := Vector3(p.x, y, p.y) + Vector3(out.x, 0, out.y) * 0.05
			var bot := top3 + Vector3(out.x, 0, out.y) * 0.25 + Vector3(0, -y - 0.3, 0)
			b.begin_piece()
			B._ladder(b, top3 + Vector3(0, 0.25, 0), bot, 0.32)
			b.end_piece()
		var m := p + out * rng.randf_range(0.55, 0.9)
		var mf := gen.ground_at(m) - wl
		B._lashed_post(b, Vector3(m.x, mf - 0.1, m.y), y + rng.randf_range(0.35, 0.7) - mf + 0.1, 0.07, 0.05)
	d["ladders"] = ladders


## Into the deck at point i of its rim, from the neighbours a step away
## (a small kink does not turn the boards).
static func _inward(poly: PackedVector2Array, i: int) -> Vector2:
	var n := poly.size()
	var v := (poly[(i + 1) % n] - poly[(i + n - 1) % n]).normalized().orthogonal()
	return v if Geometry2D.is_point_in_polygon(poly[i] + v * 0.12, poly) else -v


## A walk round the rim: boards laid across it, fanning at the corners.
static func _ring(b: B._B, poly: PackedVector2Array, look: Dictionary, y: float, rng: RandomNumberGenerator) -> void:
	var rim := _thin(poly, 0.9)
	for i in rim.size():
		var a := rim[i]
		var e := rim[(i + 1) % rim.size()]
		var a2 := a + _inward(rim, i) * float(look.ring)
		var e2 := e + _inward(rim, (i + 1) % rim.size()) * float(look.ring)
		var n := maxi(1, roundi(a.distance_to(e) / float(look.w)))
		for k in n:
			var t0 := float(k) / n
			var t1 := float(k + 1) / n
			var piece := PackedVector2Array([a.lerp(e, t0), a.lerp(e, t1), a2.lerp(e2, t1), a2.lerp(e2, t0)])
			if Geometry2D.triangulate_polygon(piece).is_empty():
				continue
			var way := (piece[3] + piece[2] - piece[0] - piece[1]).normalized()
			_plank_top(b, piece, way * rng.randf_range(-0.12, 0.06), y + rng.randf_range(-0.012, 0.012),
				way, way.orthogonal(), rng, look.vary, 0.06, look.level)


## A pale board along the edge, thick enough to show from the side.
static func _kerb(b: B._B, poly: PackedVector2Array, y: float, rng: RandomNumberGenerator) -> void:
	var rim := _thin(poly, 0.9)
	for i in rim.size():
		var a := rim[i] - _inward(rim, i) * 0.12
		var e := rim[(i + 1) % rim.size()] - _inward(rim, (i + 1) % rim.size()) * 0.12
		var way := (e - a).normalized()
		var side := _inward(rim, i) * 0.22
		var side2 := _inward(rim, (i + 1) % rim.size()) * 0.22
		_plank_top(b, PackedVector2Array([a, e, e + side2, a + side]), Vector2.ZERO,
			y + 0.045 + rng.randf_range(-0.01, 0.01), way, way.orthogonal(), rng, 0.06, 0.2)


## One plank: its top face (BOARD, tinted to plank colour) and a thin edge
## all round, moved `shift` along itself.
static func _plank_top(b: B._B, piece: PackedVector2Array, shift: Vector2, y: float, dir: Vector2,
		across: Vector2, rng: RandomNumberGenerator, vary := 0.2, thick := 0.06,
		level := 1.0) -> void:
	var a0 := INF
	var a1 := -INF
	var c0 := INF
	var c1 := -INF
	for q in piece:
		a0 = minf(a0, q.dot(dir))
		a1 = maxf(a1, q.dot(dir))
		c0 = minf(c0, q.dot(across))
		c1 = maxf(c1, q.dot(across))
	var size := Vector2(c1 - c0, a1 - a0)
	var pts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var centre := Vector3.ZERO
	for q in piece:
		var p := q + shift
		pts.append(Vector3(p.x, y, p.y))
		uvs.append(Vector2(q.dot(across) - c0, q.dot(dir) - a0))
		centre += Vector3(p.x, y, p.y)
	centre /= piece.size()
	var k := rng.randf_range(1.0 - vary, 1.0) * level
	b.tint = Color(k, k, k)
	b.begin_piece()
	var tris := Geometry2D.triangulate_polygon(piece)
	for i in range(0, tris.size(), 3):
		b.tri(pts[tris[i]], pts[tris[i + 1]], pts[tris[i + 2]], uvs[tris[i]], uvs[tris[i + 1]], uvs[tris[i + 2]],
			Vector3.UP, size, B.Mat.BOARD)
	b.tint = Color(k * 0.7, k * 0.7, k * 0.7)
	for i in piece.size():
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[(i + 1) % pts.size()]
		var e := p1 - p0
		var l := e.length()
		if l < 0.02:
			continue
		var nn := Vector3(e.z, 0, -e.x) / l
		if nn.dot(p0 - centre) < 0.0:
			nn = -nn
		b.quad([p0 + Vector3(0, -thick, 0), p1 + Vector3(0, -thick, 0), p1, p0],
			[Vector2(0, 0), Vector2(l, 0), Vector2(l, thick), Vector2(0, thick)], nn, Vector2(l, thick), B.Mat.BOARD)
	b.end_piece()
	b.tint = Color.WHITE


## A gangway: two stringers and boards across, laid from a to b; a ramp up a
## bank stands on posts.
static func _way(b: B._B, gen: LandGenerator, w: Dictionary, wl: float) -> void:
	var a: Vector2 = w.a
	var e: Vector2 = w.b
	var ya: float = float(w.ya) - wl
	var yb: float = float(w.yb) - wl
	var half: float = w.half
	var l := a.distance_to(e)
	var dir := (e - a) / maxf(l, 1e-4)
	var side := dir.orthogonal()
	var rng := b.rng
	for s: float in [-0.8, 0.8]:
		var o := side * half * s
		b.beam(Vector3(a.x + o.x, ya - 0.08, a.y + o.y), Vector3(e.x + o.x, yb - 0.08, e.y + o.y), 0.06, 5, B.Mat.TIMBER, B.Mat.LOG_END)
	var n := maxi(2, roundi(l / 0.34))
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(e, t) + dir * rng.randf_range(-0.03, 0.03)
		var yy := lerpf(ya, yb, t) + rng.randf_range(-0.01, 0.01)
		var wd := half * 2.0 + rng.randf_range(-0.12, 0.18)
		var off := side * rng.randf_range(-0.08, 0.08)
		var k: float = rng.randf_range(0.8, 1.0) * float(LOOK.PLANKS[LOOK.choice("planks")].level)
		b.tint = Color(k, k, k)
		var p0 := p + off - side * wd * 0.5
		var p1 := p + off + side * wd * 0.5
		var depth := l / n - 0.05
		var c0 := Vector3(p0.x, yy, p0.y) - Vector3(dir.x, 0, dir.y) * depth * 0.5
		var c1 := Vector3(p1.x, yy, p1.y) - Vector3(dir.x, 0, dir.y) * depth * 0.5
		var dd := Vector3(dir.x, 0, dir.y) * depth
		b.begin_piece()
		b.quad([c0, c1, c1 + dd, c0 + dd], [Vector2(0, 0), Vector2(0, wd), Vector2(depth, wd), Vector2(depth, 0)],
			Vector3.UP, Vector2(depth, wd), B.Mat.BOARD)
		b.tint = Color(k * 0.7, k * 0.7, k * 0.7)
		b.quad([c0 + Vector3(0, -0.05, 0), c1 + Vector3(0, -0.05, 0), c1, c0],
			[Vector2(0, 0), Vector2(wd, 0), Vector2(wd, 0.05), Vector2(0, 0.05)], -Vector3(dir.x, 0, dir.y), Vector2(wd, 0.05), B.Mat.BOARD)
		b.end_piece()
	b.tint = Color.WHITE
	if not w.shore:
		return
	# Posts under the ramp where it stands clear of the bank.
	var m := maxi(1, roundi(l / 1.6))
	for i in range(1, m + 1):
		var t := float(i) / (m + 1)
		var yy := lerpf(ya, yb, t) - 0.1
		for s: float in [-1.0, 1.0]:
			var p := a.lerp(e, t) + side * half * 0.85 * s
			var foot := gen.ground_at(p) - wl
			if yy - foot > 0.15:
				b.beam(Vector3(p.x, foot - 0.1, p.y), Vector3(p.x, yy + 0.05, p.y), POST_R * 0.85, 5, B.Mat.TIMBER, B.Mat.LOG_END)


## Points on the deck's rim facing open water (no deck, no gangway near):
## [[point, outward], ...], up to MOORINGS * 2, spread round the deck.
static func _open_water_spots(gen: LandGenerator, d: Dictionary, poly: PackedVector2Array,
		rng: RandomNumberGenerator) -> Array:
	var out := []
	var n := poly.size()
	var start := rng.randi() % n
	var mid := LandGenerator.polygon_centroid(poly)
	for j in n:
		if out.size() >= MOORINGS * 2:
			break
		var i := (start + j * 7) % n
		var p := poly[i].lerp(poly[(i + 1) % n], 0.5)
		var o := (p - mid).normalized()
		var probe := p + o * 2.0
		if not gen.is_water(probe, 0.3) or gen.near_deck(probe, 1.0):
			continue
		var ok := true
		for s: Array in out:
			if (s[0] as Vector2).distance_to(p) < 3.0:
				ok = false
		for w in gen.deck_ways:
			if Geometry2D.get_closest_point_to_segment(p, w.a, w.b).distance_to(p) < 2.0:
				ok = false
		if ok:
			out.append([p, o])
	return out


## Every point of poly closer than `min_d` to the last kept one dropped.
static func _thin(poly: PackedVector2Array, min_d: float) -> PackedVector2Array:
	var out := PackedVector2Array([poly[0]])
	for i in range(1, poly.size()):
		if poly[i].distance_to(out[out.size() - 1]) >= min_d:
			out.append(poly[i])
	return out


## The point `s` along the closed polygon's perimeter.
static func _along(poly: PackedVector2Array, s: float) -> Vector2:
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var l := a.distance_to(e)
		if s <= l:
			return a.lerp(e, s / maxf(l, 1e-4))
		s -= l
	return poly[0]
