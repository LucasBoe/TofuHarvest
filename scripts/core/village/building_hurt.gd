extends RefCounted
## How a building beasts have damaged looks (BuildingDamage): its own recipe
## (BuildingGen) drawn again and broken up, in the same materials - so it
## costs no shader and no instance parameter.
##   damaged        a ragged hole or two in roof and wall with the bare sticks
##                  behind, a few posts snapped or leaning, boards and thatch
##                  on the ground
##   badly damaged  the corner struck sags, more and bigger holes, half the
##                  sticks on that side down, dark windows, a litter of wood
## All of it on the side the blow came from, but never hidden behind the
## building (three sides: SIDES). Made once for each look and kept.

const G := preload("res://scripts/core/village/building_gen.gd")
const SIDES := [Vector2(-0.85, 0.53), Vector2(0.0, 1.0), Vector2(0.85, 0.53)]
const ROOFS := [G.Mat.THATCH, G.Mat.SHINGLES, G.Mat.TURF, G.Mat.HIDE, G.Mat.CLOTH]
const WALLS := [G.Mat.DAUB, G.Mat.WATTLE, G.Mat.PLANKS, G.Mat.LOGS_V, G.Mat.LOGS_H]
const FLOORS := [G.Mat.PLANKS, G.Mat.BOARD]
## Per stage (damaged, badly): holes in the roof, in the walls, their size
## (model units, half width), sticks broken (share, of those on that side),
## pieces lying about.
const ROOF_HOLES := [1, 3]
const WALL_HOLES := [1, 2]
const HOLE := [Vector2(0.17, 0.24), Vector2(0.2, 0.34)]
const STICKS := [0.3, 0.6]
const LITTER := [4, 9]
## A hole's dark lies this far over the surface, its sticks above that (m.u.).
const LIFT := 0.012

static var _made := {}


## The meshes [building, parts by it on the ground] of the building whose
## whole mesh is `whole`, at `stage` (1 damaged, 2 badly), struck from `from`
## (its own direction, x/z). [] if it is none of BuildingGen's.
static func meshes(whole: Mesh, def_id: String, stage: int, from: Vector2) -> Array:
	var pit := Village.PITS.has(def_id) # (its walls fitted to the ground: they stay)
	if def_id == "quarry" and whole.has_meta("rim"): # (what stands round it breaks, too)
		return _quarry(whole.get_meta("rim"), stage, from)
	var key: String = def_id if pit else whole.get_meta("gen_key", "")
	if key == "":
		return []
	var side := 0
	for i in SIDES.size():
		if SIDES[i].dot(from) > SIDES[side].dot(from):
			side = i
	var id := "%s:%d:%d" % [key, stage, side]
	if not _made.has(id):
		var b: G._B = G._drawn(key)
		_break(b, stage, SIDES[side], hash(id), key.split("/")[0])
		_made[id] = [b.commit(G.material()), b.commit(G.material(), true)]
	var out: Array = _made[id]
	return [whole, out[1]] if pit else out


## The quarry's, fitted to its own ground: not kept (one per quarry).
static func _quarry(rim: PackedFloat32Array, stage: int, from: Vector2) -> Array:
	var side := 0
	for i in SIDES.size():
		if SIDES[i].dot(from) > SIDES[side].dot(from):
			side = i
	var b := G.pit_drawn(rim, "quarry")
	_break(b, stage, SIDES[side], hash("quarry:%d:%d" % [stage, side]), "quarry")
	return [b.commit(G.material()), b.commit(G.material(), true)]


static func _break(b: G._B, stage: int, side: Vector2, seed_: int, kind: String) -> void:
	b.rng.seed = seed_
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
	b.stage = -1
	var k := stage - 1
	var box := AABB(b.v[0], Vector3.ZERO) if not b.v.is_empty() else AABB()
	for p in b.v:
		box = box.expand(p)
	if stage == 2:
		_sag(b, box, side)
		b.col = _dark_windows(b.col)
	_snap(b, box, side, STICKS[k], stage)
	b.attached = false
	var roofs := _surfaces(b, ROOFS, 0.3, 1.0, side)
	if roofs.is_empty(): # (a bare platform: its floor)
		roofs = _surfaces(b, FLOORS, 0.9, 1.0, side)
	var walls := _surfaces(b, WALLS, -0.1, 0.3, side)
	_holes(b, roofs, ROOF_HOLES[k], HOLE[k], side)
	_holes(b, walls, WALL_HOLES[k], HOLE[k] * 0.8, side)
	b.attached = true
	_litter(b, box, side, LITTER[k], stage, 1.0 / Village._style_scale(kind))


## The struck corner gives: what is high there comes down and out a little.
static func _sag(b: G._B, box: AABB, side: Vector2) -> void:
	var mid := box.get_center()
	var at := Vector2(mid.x + signf(side.x if side.x != 0.0 else 0.5) * box.size.x * 0.5, mid.z + box.size.z * 0.5)
	var reach := maxf(box.size.x, box.size.z) * 0.95
	var out := (at - Vector2(mid.x, mid.z)).normalized()
	for part in 2:
		var vs := b.v if part == 0 else b.dv
		for i in vs.size():
			var p := vs[i]
			var w := 1.0 - smoothstep(0.0, reach, Vector2(p.x, p.z).distance_to(at))
			var high := smoothstep(0.1, 0.5, p.y / maxf(box.size.y, 0.01))
			p.y -= p.y * 0.5 * w * high
			p.x += out.x * 0.12 * w * high
			p.z += out.y * 0.12 * w * high
			vs[i] = p
		if part == 0:
			b.v = vs
		else:
			b.dv = vs


static func _dark_windows(cols: PackedColorArray) -> PackedColorArray:
	for i in cols.size():
		if int(cols[i].a * G.MAT_SLOTS) == G.Mat.WINDOW:
			cols[i].a = (G.Mat.DARK + 0.5) / G.MAT_SLOTS
	return cols


## Sticks (posts, rails, stakes, ridge horns) on that side: those standing on
## the ground lean or are snapped short, those up high have come down.
static func _snap(b: G._B, box: AABB, side: Vector2, share: float, stage: int) -> void:
	for part in 2:
		var vs := b.v if part == 0 else b.dv
		var ns := b.n if part == 0 else b.dn
		var pcs := b.pc if part == 0 else b.dpc
		var cs := b.col if part == 0 else b.dcol
		var of := {} # piece -> PackedInt32Array of its vertices
		for i in vs.size():
			if not of.has(pcs[i]):
				of[pcs[i]] = []
			(of[pcs[i]] as Array).append(i)
		for id: int in of:
			var idx: Array = of[id]
			var mat := int(cs[idx[0]].a * G.MAT_SLOTS)
			if mat not in [G.Mat.TIMBER, G.Mat.LOGS_V, G.Mat.LOGS_H, G.Mat.PLANKS, G.Mat.BOARD]:
				continue
			var bb := AABB(vs[idx[0]], Vector3.ZERO)
			for i: int in idx:
				bb = bb.expand(vs[i])
			var l := bb.size.length()
			# (Thin for its length: a stick, not a wall or a floor.)
			var dims := [bb.size.x, bb.size.y, bb.size.z]
			dims.sort()
			if l < 0.22 or idx.size() > 96 or dims[0] > 0.16 or (dims[1] > 0.2 and dims[0] > 0.1):
				continue
			var mid := bb.get_center() - box.get_center()
			if Vector2(mid.x / maxf(box.size.x, 0.01), mid.z / maxf(box.size.z, 0.01)).dot(side) < -0.12:
				continue
			if b.rng.randf() > share:
				continue
			var xf := Transform3D.IDENTITY
			var foot := bb.get_center()
			foot.y = bb.position.y
			if bb.size.y > 0.18 and bb.position.y < box.position.y + 0.15:
				if b.rng.randf() < 0.5 and stage == 2: # snapped
					xf = Transform3D(Basis.from_scale(Vector3(1.0, b.rng.randf_range(0.3, 0.55), 1.0)), Vector3.ZERO)
				var axis := Vector3(b.rng.randf_range(-1, 1), 0, b.rng.randf_range(-1, 1)).normalized()
				xf = Transform3D(Basis(axis, deg_to_rad(b.rng.randf_range(10.0, 24.0 if stage == 1 else 42.0))), Vector3.ZERO) * xf
				xf = Transform3D(Basis.IDENTITY, foot) * xf * Transform3D(Basis.IDENTITY, -foot)
			elif bb.position.y > box.position.y + 0.35 and dims[2] < 0.9 and (stage == 2 or b.rng.randf() < 0.5):
				# Down on the ground, lying flat.
				var c := bb.get_center()
				var to := _beside(b, box, side)
				var flat := Basis.IDENTITY
				if bb.size.y > maxf(bb.size.x, bb.size.z) * 0.5:
					flat = Basis(Vector3.RIGHT if bb.size.z > bb.size.x else Vector3.BACK, PI * 0.5 - atan2(bb.size.y, maxf(bb.size.x, bb.size.z)))
				flat = Basis(Vector3.UP, b.rng.randf() * TAU) * flat
				xf = Transform3D(Basis.IDENTITY, Vector3(to.x, 0.06, to.y)) * Transform3D(flat, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c)
				# (Scaled flat, so that nothing of it stands up.)
				for i: int in idx:
					vs[i] = xf * vs[i]
					vs[i].y = clampf(vs[i].y, 0.0, 0.1)
				continue
			else:
				continue
			for i: int in idx:
				vs[i] = xf * vs[i]
				ns[i] = (xf.basis * ns[i]).normalized()
		if part == 0:
			b.v = vs
			b.n = ns
		else:
			b.dv = vs
			b.dn = ns


## A spot on the ground by the building, on the struck side.
static func _beside(b: G._B, box: AABB, side: Vector2) -> Vector2:
	var c := box.get_center()
	var half := b.footprint * 0.5
	var a := side.angle() + b.rng.randf_range(-0.9, 0.9)
	var d := Vector2.from_angle(a)
	var r := minf(half.x / maxf(absf(d.x), 0.01), half.y / maxf(absf(d.y), 0.01))
	return Vector2(0.0 * c.x, 0.0) + d * (r + b.rng.randf_range(0.02, 0.4))


## The building's flat surfaces of `mats` whose normal's y lies in lo..hi,
## those turned to the struck side and the view first: each {tris (their
## first vertices), wide (with its neighbours' on a round one), size, n, score}.
static func _surfaces(b: G._B, mats: Array, lo: float, hi: float, side: Vector2) -> Array:
	var by := {}
	for i in range(0, b.v.size(), 3):
		var mat := int(b.col[i].a * G.MAT_SLOTS)
		if mat not in mats or b.n[i].y < lo or b.n[i].y > hi or b.uv2[i].x < 0.3 or b.uv2[i].y < 0.25:
			continue
		var key := [b.pc[i], b.uv2[i], (b.n[i] * 20.0).round()]
		if not by.has(key):
			by[key] = {"tris": [], "size": b.uv2[i], "n": b.n[i], "area": 0.0, "mat": mat,
				"pc": b.pc[i], "box": Rect2(b.uv[i], Vector2.ZERO)}
		(by[key].tris as Array).append(i)
		for j in 3:
			by[key].box = (by[key].box as Rect2).expand(b.uv[i + j])
		by[key].area += (b.v[i + 1] - b.v[i]).cross(b.v[i + 2] - b.v[i]).length() * 0.5
	var out: Array = []
	for s: Dictionary in by.values():
		if s.area < 0.08:
			continue
		var flat := Vector2(s.n.x, s.n.z)
		if flat.y < -0.2:
			continue # (turned away from the view)
		# (A round roof or wall: a hole goes on over the faces next to it.)
		s.wide = (s.tris as Array).duplicate()
		for o: Dictionary in by.values():
			if o != s and o.pc == s.pc and o.size == s.size and (o.n as Vector3).dot(s.n) > 0.3 \
					and (absf(o.box.end.x - s.box.position.x) < 0.01 or absf(s.box.end.x - o.box.position.x) < 0.01):
				(s.wide as Array).append_array(o.tris)
		s.score = flat.dot(side) + flat.y * 0.6 + minf(s.area, 1.5) * 0.5
		out.append(s)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.score > y.score)
	return out


## `n` holes, the best surfaces first, each its own.
static func _holes(b: G._B, list: Array, n: int, size: Vector2, side: Vector2) -> void:
	if list.is_empty():
		return
	var done: Array = []
	for i in n * 6:
		if done.size() >= n:
			return
		var s: Dictionary = list[(i / 2) % mini(list.size(), 3)]
		var r := minf(b.rng.randf_range(size.x, size.y), minf(s.size.x, s.size.y) * 0.45)
		# Somewhere in one of its triangles, a little in from the edges.
		var t: int = s.tris[b.rng.randi() % (s.tris as Array).size()]
		var f := Vector3(b.rng.randf_range(0.2, 1), b.rng.randf_range(0.2, 1), b.rng.randf_range(0.2, 1))
		f /= f.x + f.y + f.z
		var at := b.uv[t] * f.x + b.uv[t + 1] * f.y + b.uv[t + 2] * f.z
		at = at.clamp(Vector2(r, r) * 0.7, s.size - Vector2(r, r) * 0.7)
		if done.any(func(o: Array) -> bool: return o[0] == s and (o[1] as Vector2).distance_to(at) < r * 2.2):
			continue
		done.append([s, at])
		_hole(b, s, at, r)


## One hole in surface `s` at `at` (its own coordinates), `r` across: torn
## stuff round it, the dark inside, bare sticks across.
static func _hole(b: G._B, s: Dictionary, at: Vector2, r: float) -> void:
	var tri: int = s.tris[0]
	var own := b.col[tri]
	var tall := r * b.rng.randf_range(0.8, 1.05)
	b.begin_piece()
	_decal(b, s, _ragged(b, at, r * 1.3, tall * 1.28), LIFT * 0.5, s.mat, Color(own.r * 0.66, own.g * 0.62, own.b * 0.6))
	_decal(b, s, _ragged(b, at, r, tall), LIFT, G.Mat.TIMBER, Color(0.4, 0.37, 0.36))
	b.end_piece()
	# Sticks: up the slope (or wall), every other one broken off.
	var gap := 0.17
	var x := at.x - r * 0.75 + b.rng.randf_range(0.0, 0.06)
	var i := b.rng.randi() % 2
	while x < at.x + r * 0.8:
		var h := tall * sqrt(maxf(1.0 - pow((x - at.x) / r, 2.0), 0.05))
		var top := at.y + h
		var foot := at.y - h
		if i % 2 == 0:
			if b.rng.randf() < 0.5:
				top = at.y + h * b.rng.randf_range(-0.5, 0.2)
			else:
				foot = at.y - h * b.rng.randf_range(-0.5, 0.2)
		var w := 0.03
		var lean := b.rng.randf_range(-0.03, 0.03)
		_decal(b, s, PackedVector2Array([Vector2(x - w, foot), Vector2(x + w, foot), Vector2(x + w + lean, top), Vector2(x - w + lean, top)]),
			LIFT * 2.0, G.Mat.BOARD, Color(0.95, 0.9, 0.84), Vector2(w * 2.0, top - foot))
		x += gap * b.rng.randf_range(0.85, 1.2)
		i += 1


## A hole's outline: columns of uneven height, as thatch and boards tear.
static func _ragged(b: G._B, at: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var step := 0.06
	var n := maxi(3, roundi(rx * 2.0 / step))
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	for i in n:
		var x0 := -rx + 2.0 * rx * i / n
		var x1 := -rx + 2.0 * rx * (i + 1) / n
		var m := (x0 + x1) * 0.5 / rx
		var h := ry * sqrt(maxf(1.0 - m * m, 0.04))
		var t := h * b.rng.randf_range(0.72, 1.12)
		var f := -h * b.rng.randf_range(0.72, 1.12)
		up.append_array([at + Vector2(x0, t), at + Vector2(x1, t)])
		down.append_array([at + Vector2(x0, f), at + Vector2(x1, f)])
	down.reverse()
	up.append_array(down)
	return up


## Lays `poly` (in surface `s`'s own coordinates) onto it, cut off at its
## edges, `lift` over it, in material `mat` (`size`: a piece of its own that
## big, else the surface's pattern goes on over it).
static func _decal(b: G._B, s: Dictionary, poly: PackedVector2Array, lift: float, mat: int, tint: Color,
		size := Vector2.ZERO) -> void:
	var zero := Vector2.ZERO if size == Vector2.ZERO else poly[0]
	if size == Vector2.ZERO:
		size = s.size
	b.tint = tint
	b.begin_piece()
	for t: int in s.wide:
		var u := PackedVector2Array([b.uv[t], b.uv[t + 1], b.uv[t + 2]])
		var ax := u[1] - u[0]
		var ay := u[2] - u[0]
		var det := ax.cross(ay)
		if absf(det) < 1e-6:
			continue
		var p0 := b.v[t]
		var e1 := b.v[t + 1] - p0
		var e2 := b.v[t + 2] - p0
		var nn := b.n[t]
		var real := e1.cross(e2).normalized() # (as it lies now, sagged or not)
		nn = real if real.dot(nn) > 0.0 else -real
		for cut: PackedVector2Array in Geometry2D.intersect_polygons(poly, u):
			var ids := Geometry2D.triangulate_polygon(cut)
			for k in range(0, ids.size(), 3):
				var q: Array = []
				var w: Array = []
				for j in 3:
					var c := cut[ids[k + j]]
					var d := c - u[0]
					q.append(p0 + e1 * (d.cross(ay) / det) + e2 * (ax.cross(d) / det) + nn * lift)
					w.append(c - zero)
				b.tri(q[0], q[1], q[2], w[0], w[1], w[2], nn, size, mat)
	b.end_piece()
	b.tint = Color.WHITE


## Boards, broken posts and thatch on the ground before the struck side, all
## about as big by any building (`fit`: its model's own scale undone).
static func _litter(b: G._B, box: AABB, side: Vector2, n: int, stage: int, fit: float) -> void:
	for i in n:
		var at := _beside(b, box, side)
		var yaw := b.rng.randf() * TAU
		b.xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * fit), Vector3(at.x, 0.0, at.y))
		var shade := b.rng.randf_range(0.8, 1.1)
		b.tint = Color(shade, shade * 0.97, shade * 0.92)
		match i % 3:
			0:
				var l := b.rng.randf_range(0.36, 0.55 if stage == 1 else 0.8)
				b.box(Vector3(0, 0.01, 0), Vector3(l, 0.04, b.rng.randf_range(0.09, 0.13)), G.Mat.BOARD)
			1:
				var l := b.rng.randf_range(0.3, 0.5 if stage == 1 else 0.75)
				var r := b.rng.randf_range(0.03, 0.045)
				b.beam(Vector3(-l * 0.5, r, 0), Vector3(l * 0.5, r + b.rng.randf_range(0.0, 0.05), 0), r, 5, G.Mat.TIMBER, G.Mat.LOG_END)
			_:
				var r := b.rng.randf_range(0.11, 0.18)
				b.frustum(Vector3.ZERO, r, r * 0.35, r * 0.4, 6, G.Mat.THATCH)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
