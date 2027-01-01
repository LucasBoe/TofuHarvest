extends RefCounted
## The boatyard (BuildingGen "boatyard", its recipe; the user, 2026-12-31: the
## straight one was "too unorganic", an U, not an E): one crooked walk of boards
## bends round a single basin, open to the water. The shed on its left arm is
## roofed with an old boat, keel up. In the basin finished boats lie on the
## shed's side; on the other the next hull stands on trestles, worked on from
## the open arm beside it. Behind, an uneven bank of trodden earth.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Between the berth and the stocks: open water, as wide as a big hull reaches over.
const GAP := 0.05
## The back of the walk, across; how round the basin's inner corners are.
const BACK := 0.15
const ROUND := 0.24
## The way kept free along the open arm's water side (the boatwright's).
const WAY := 0.15


static func build(b: G._B) -> void:
	var st: Resource = G.style("boatyard")
	var top: float = st.deck_height
	var aw: float = st.shed_width
	var rw: float = st.arm_width
	var bay: float = st.build_bay
	var ew: float = st.berth_width
	var w := aw + ew + GAP + bay + rw
	var d := float(st.bank_depth) + BACK + float(st.berth_length) + float(st.gangway_length)
	var x0 := -w * 0.5
	var x1 := w * 0.5
	var zb := -d * 0.5
	var zf := d * 0.5
	var zl := zb + float(st.bank_depth) # the bank's edge: water from here
	var zg := zf - float(st.gangway_length) # the basin's mouth
	var zi := zl - 0.04 + BACK # its inner end
	# Across: the shed arm, the berth, the stocks, the open arm.
	var bx0 := x0 + aw
	var ex1 := bx0 + ew
	var sx0 := ex1 + GAP
	var sx1 := sx0 + bay
	# Drawn with the bank at -z, then turned round: the bank (and the door)
	# at +z on the shore, the basin out over the water at -z.
	var base := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	b.xf = base
	b.stage = 0
	_mound(b, x0, x1, zb, zl, -0.012, true)
	_mound(b, x0, x1, zb, zl, 0.003, false)
	# --- The walk: its water side runs down one arm, round and out the other ---
	b.stage = 1
	var edge: Array[Vector2] = [Vector2(bx0 - 0.03, zg), Vector2(bx0 - 0.015, zg - 0.4), Vector2(bx0, zi + 0.7), Vector2(bx0, zi + ROUND)]
	var wide: Array[float] = [aw * 0.62, aw * 0.88, aw * 1.06, aw]
	for i in range(1, 5):
		var a := PI * 0.5 * i / 4.0
		edge.append(Vector2(bx0 + ROUND * (1.0 - cos(a)), zi + ROUND * (1.0 - sin(a))))
		wide.append(lerpf(aw, BACK, i / 4.0))
	edge.append(Vector2((bx0 + sx1) * 0.5, zi - 0.02))
	wide.append(BACK * 1.25)
	for i in range(0, 5):
		var a := PI * 0.5 * i / 4.0
		edge.append(Vector2(sx1 - ROUND * (1.0 - sin(a)), zi + ROUND * (1.0 - cos(a))))
		wide.append(lerpf(BACK, rw, i / 4.0))
	edge.append_array([Vector2(sx1, zi + 0.7), Vector2(sx1 + 0.02, zi + 1.05), Vector2(sx1 + 0.19, zg - 0.08)] as Array[Vector2])
	wide.append_array([rw * 1.05, rw * 0.92, rw * 0.6] as Array[float])
	_walk(b, edge, wide, top)
	# The gangway off the shed arm's end, a step lower, bent away.
	var tip := Vector2(bx0 - 0.15, zf + 0.04)
	_walk(b, [Vector2(bx0 - 0.05, zg - 0.03), Vector2(bx0 - 0.08, zg + 0.05), tip] as Array[Vector2], [0.17, 0.16, 0.14] as Array[float], top - 0.025)
	for p: Vector2 in [tip + Vector2(0.01, -0.02), tip + Vector2(-0.15, -0.05), Vector2(bx0 - 0.02, zg - 0.02),
			Vector2(sx1 + 0.17, zg - 0.09), Vector2(sx1 + 0.4, zg - 0.18), Vector2(bx0, (zi + zg) * 0.5)]:
		G._lashed_post(b, Vector3(p.x, -G.YARD_SINK, p.y), top + 0.1 + G.YARD_SINK + b.rng.randf_range(-0.04, 0.09), 0.024, 0.045)
	_shed(b, Vector3(x0 + aw * 0.5 - 0.01, top, 0), aw, zl + 0.01, minf(zg - 0.17, zl + 0.01 + float(st.shed_length)), float(st.post_height))
	b.stage = G.STAGE_DETAILS
	G._rope_coil(b, Vector3(bx0 - 0.13, top, zg - 0.13), 0.055)
	# --- The open arm: reed and tools along its outer side ---
	var ox := sx1 + WAY + (rw - WAY) * 0.5
	G._reed_pile(b, Vector3(ox + 0.01, top, zi + 0.36), 0.44, 0.042, 2)
	G._reed_pile(b, Vector3(ox + 0.03, top, zi + 0.8), 0.3, 0.04, 2)
	for i in 2:
		G._bundle(b, Vector3(x1 - 0.07 - i * 0.08, top, zl + 0.14), 0.032, 0.38 - i * 0.06)
	G._basket(b, Vector3(ox + 0.06, top, zi + 1.04), 0.045, 0.05, Color(0.85, 0.75, 0.5))
	var tx := sx1 + 0.26
	b.beam(Vector3(tx - 0.03, top + 0.012, zg - 0.3), Vector3(tx + 0.04, top + 0.012, zg - 0.2), 0.008, 4, M.TIMBER)
	b.beam(Vector3(tx - 0.07, top + 0.03, zg - 0.29), Vector3(tx, top + 0.03, zg - 0.34), 0.028, 6, M.LOGS_H, M.LOG_END)
	# --- The stocks: trestles standing in the water ---
	b.stage = 1
	var cx := (sx0 + sx1) * 0.5
	var hl: float = st.hull_length
	var hw := float(st.hull_beam) * 0.5 + 0.035
	var ky := top + 0.02 # the hull's bottom: over the walk (a big boat is wider than the stocks)
	for f: float in [-0.34, 0.0, 0.34]:
		var z := zi + 0.12 + hl * (0.5 + f)
		var skew := b.rng.randf_range(-0.025, 0.025)
		for s: float in [-1.0, 1.0]:
			G._post(b, Vector3(cx + hw * s, -G.YARD_SINK, z + skew * s), ky + G.YARD_SINK + b.rng.randf_range(-0.01, 0.02), 0.018, 0.02)
		b.beam(Vector3(cx - hw - 0.03, ky - 0.012, z - skew), Vector3(cx + hw + 0.03, ky - 0.012, z + skew), 0.012, 4, M.TIMBER)
	b.stage = G.STAGE_DETAILS
	_bank(b, x0, x1, zb)
	_reeds(b, int(st.reeds), Vector2(w * 0.5 + 0.1, (zf - zl) * 0.5 + 0.03), (zl + zf) * 0.5, zl, bx0, sx1)
	b.stage = -1
	b.xf = Transform3D.IDENTITY
	_metas(b, base, {"top": top, "ky": ky, "cx": cx, "bx0": bx0, "ex1": ex1, "sx1": sx1, "zi": zi, "zg": zg, "zl": zl, "zb": zb, "zf": zf, "ew": ew})
	b.footprint = Vector2(w + 0.16, d + 0.06)


## What the game reads off the model, turned round as it is placed.
static func _metas(b: G._B, base: Transform3D, at: Dictionary) -> void:
	# The stocks: where the hull's stern lies and the basin's mouth (CraftSteps
	# shows it growing there), and the boatwright's places on the open arm
	# beside it; by its stern to push it out.
	b.meta["stocks"] = {"inner": base * Vector3(at.cx, at.ky, at.zi + 0.02), "mouth": base * Vector3(at.cx, at.ky, at.zg)}
	var px: float = at.sx1 + WAY * 0.45
	var py: float = at.top
	var on := {"bank": base * Vector3(at.sx1 - 0.05, 0.0, at.zl - 0.1),
		"via": [base * Vector3(at.sx1 - 0.04, py, at.zi - 0.05), base * Vector3(px, py, at.zi + 0.2)]}
	var craft := {}
	for spot: Array in [["keel", 0.35], ["ribs", 0.62], ["wall", 0.88], ["seal", 0.6], ["mate", 1.12]]:
		var z: float = at.zi + float(spot[1])
		craft[spot[0]] = {"at": base * Vector3(px, py, z), "face": base * Vector3(at.cx, py, z)}.merged(on)
	craft["push"] = {"at": base * Vector3(px - 0.03, py, at.zi + 0.3), "face": base * Vector3(px - 0.03, py, at.zg)}.merged(on)
	b.meta["craft"] = craft
	# For Village's shore search: the bank's middle (+z) and depth, and the far
	# end of the walk out over the water (-z).
	b.meta["shore"] = Vector3(-((at.zb + at.zl) * 0.5), at.zl - at.zb, -at.zf)
	# The berth for finished boats (Boats): its middle line x, its inner end z,
	# its mouth z, its width; the walk beside it at the yard's floor + "deck".
	b.meta["berth"] = Vector4(-(at.bx0 + at.ex1) * 0.5, -at.zi, -at.zg, at.ew)
	b.meta["deck"] = at.top
	# The basin (YardSlip digs it where the yard stands on a bank): x from and
	# to, inner end z, mouth z.
	b.meta["basin"] = Vector4(-at.sx1, -at.bx0, -at.zi, -at.zg)


## A walk of short boards laid across, along its water side `edge` (x, z),
## `wide` away from the basin there, `y` high: uneven ends, all one
## piece (single boards would each get an outline), on leaning posts.
static func _walk(b: G._B, edge: Array[Vector2], wide: Array[float], y: float) -> void:
	var course: Array = [] # [point, width, which way is out]
	for i in edge.size():
		var dir := (edge[mini(i + 1, edge.size() - 1)] - edge[maxi(i - 1, 0)]).normalized()
		course.append([edge[i], wide[i], Vector2(dir.y, -dir.x)])
	var posts: Array[Vector3] = []
	var along := 0.0
	var count := 0
	var dn := Vector3(0, -0.04, 0)
	b.begin_piece()
	for s in course.size() - 1:
		var n := maxi(1, roundi((edge[s].distance_to(edge[s + 1])) / 0.075))
		for i in n:
			var c0 := _on(course, s, float(i) / n)
			var c1 := _on(course, s, float(i + 1) / n)
			var inn := b.rng.randf_range(-0.012, 0.018)
			var out := b.rng.randf_range(-0.015, 0.035)
			var h := y + b.rng.randf_range(-0.005, 0.005)
			var q := [_up(c0[0] - c0[2] * inn, h), _up(c0[0] + c0[2] * (c0[1] + out), h),
				_up(c1[0] + c1[2] * (c1[1] + out), h), _up(c1[0] - c1[2] * inn, h)]
			var k := (c0[0] as Vector2).lerp(c0[0] + c0[2] * c0[1], 0.5).distance_to((c1[0] as Vector2).lerp(c1[0] + c1[2] * c1[1], 0.5))
			var across: float = c0[1]
			b.quad(q, [Vector2(along, 0), Vector2(along, across), Vector2(along + k, across), Vector2(along + k, 0)],
				Vector3.UP, Vector2(6, across), M.PLANKS)
			var sides := [[0, 3, _up(-c0[2], 0.0)], [1, 2, _up(c0[2], 0.0)]]
			if s == 0 and i == 0:
				sides.append([0, 1, ((q[0] as Vector3) - q[3]).normalized()])
			if s == course.size() - 2 and i == n - 1:
				sides.append([3, 2, ((q[3] as Vector3) - q[0]).normalized()])
			for e: Array in sides:
				var u: Vector3 = q[e[0]]
				var v: Vector3 = q[e[1]]
				var m := u.distance_to(v)
				b.quad([u + dn, v + dn, v, u], [Vector2(along, 0), Vector2(along + m, 0), Vector2(along + m, 0.04), Vector2(along, 0.04)],
					e[2], Vector2(6, 0.04), M.PLANKS)
			along += k
			count += 1
			if count % 5 == 2:
				posts.append(_up(c0[0] + c0[2] * 0.02, h))
				posts.append(_up(c0[0] + c0[2] * (c0[1] - 0.02), h))
	b.end_piece()
	for p in posts:
		var over := b.rng.randf_range(0.03, 0.09) if b.rng.randf() < 0.2 else 0.0
		G._post(b, Vector3(p.x, -G.YARD_SINK, p.z), p.y - 0.03 + G.YARD_SINK + over, 0.022, 0.03)


static func _on(course: Array, s: int, t: float) -> Array:
	var a: Array = course[s]
	var e: Array = course[s + 1]
	return [(a[0] as Vector2).lerp(e[0], t), lerpf(a[1], e[1], t), (a[2] as Vector2).lerp(e[2], t).normalized()]


static func _up(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## The bank: an uneven patch of trodden earth, or (`sides`) the slopes it
## stands on: Village seats the yard at the bank's height, they reach down
## where the ground falls away toward the water.
static func _mound(b: G._B, x0: float, x1: float, zb: float, zl: float, y: float, sides: bool) -> void:
	var raw: Array[Vector2] = [Vector2(x0 - 0.12, zl - 0.1), Vector2(x0 - 0.01, zb), Vector2(x0 + 0.45, zb - 0.08),
		Vector2(0.1, zb), Vector2(x1 - 0.4, zb - 0.07), Vector2(x1 + 0.02, zb + 0.02), Vector2(x1 + 0.1, zl - 0.08),
		Vector2(x1 - 0.02, zl + 0.13), Vector2(x1 - 0.3, zl + 0.06), Vector2(0.2, zl + 0.08), Vector2(-0.3, zl + 0.05),
		Vector2(x0 + 0.25, zl + 0.12), Vector2(x0 - 0.05, zl + 0.1)]
	var ring := PackedVector2Array()
	var n := raw.size()
	for i in n:
		for k in 4:
			ring.append(raw[i].cubic_interpolate(raw[(i + 1) % n], raw[(i - 1 + n) % n], raw[(i + 2) % n], k / 4.0))
	b.begin_piece()
	if not sides:
		b.tint = Color(0.95, 0.9, 0.84)
		var o := Vector2(3, 3)
		var tri := Geometry2D.triangulate_polygon(ring)
		for i in range(0, tri.size(), 3):
			var t := [ring[tri[i]], ring[tri[i + 1]], ring[tri[i + 2]]]
			b.tri(_up(t[0], y), _up(t[1], y), _up(t[2], y), t[0] + o, t[1] + o, t[2] + o, Vector3.UP, Vector2(6, 6), M.SOIL)
	else:
		b.tint = Color(0.72, 0.68, 0.64) # wet
		for i in ring.size():
			var p := ring[i]
			var q := ring[(i + 1) % ring.size()]
			var out := (q - p).orthogonal().normalized()
			if Geometry2D.is_point_in_polygon((p + q) * 0.5 + out * 0.01, ring):
				out = -out
			var l := p.distance_to(q)
			var foot := _up(out * 0.26, -G.YARD_SINK)
			b.quad([_up(p, y) + foot, _up(q, y) + foot, _up(q, y), _up(p, y)], [Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.6), Vector2(0, 0.6)],
				_up(out, 0.45).normalized(), Vector2(l, 0.6), M.SOIL)
	b.tint = Color.WHITE
	b.end_piece()


## The shed on the arm round `at` (its middle x, the walk's height), from
## s0 to s1 along z: posts, screens of wattle, the bench, the boat for a roof.
static func _shed(b: G._B, at: Vector3, aw: float, s0: float, s1: float, ph: float) -> void:
	var top := at.y
	var lx := at.x
	var sl := s1 - s0
	var sm := (s0 + s1) * 0.5
	var pxo := lx - aw * 0.5 + 0.05 # outer posts
	var pxi := lx + aw * 0.5 - 0.04 # water side
	b.stage = 2
	for i in 4:
		var z := lerpf(s0 + 0.04, s1 - 0.04, i / 3.0)
		for x: float in [pxo, pxi]:
			G._lashed_post(b, Vector3(x, top, z), ph, 0.022, 0.025)
	b.tint = Color(0.92, 0.84, 0.66)
	G._sheet(b, Vector3(lx, top, s0 + 0.02), Vector3.RIGHT, Vector3.BACK, aw - 0.08, ph * 0.9, M.WATTLE)
	G._sheet(b, Vector3(pxo + 0.008, top, sm - sl * 0.15), Vector3.BACK, Vector3.RIGHT, sl * 0.6, ph * 0.42, M.WATTLE)
	b.tint = Color.WHITE
	b.stage = 3
	_hull_roof(b, Vector3(lx - 0.035, top + ph - 0.03, sm + 0.05), sl + 0.42, aw * 0.5 + 0.1, 0.24)
	b.stage = G.STAGE_DETAILS
	# Under it: a workbench with a board and a knife, a stool, baskets, a lantern.
	var wz := sm + sl * 0.12
	var wx := pxo + 0.1
	b.begin_piece()
	for z: float in [wz - 0.13, wz + 0.13]:
		for x: float in [wx - 0.045, wx + 0.045]:
			b.beam(Vector3(x, top, z), Vector3(x, top + 0.15, z), 0.009, 4, M.TIMBER)
	b.box(Vector3(wx, top + 0.15, wz), Vector3(0.13, 0.025, 0.34), M.PLANKS)
	b.end_piece()
	b.box(Vector3(wx + 0.01, top + 0.175, wz + 0.05), Vector3(0.06, 0.01, 0.13), M.BOARD)
	b.box(Vector3(wx - 0.02, top + 0.175, wz - 0.08), Vector3(0.012, 0.01, 0.07), M.METAL)
	b.prism(Vector3(pxi - 0.07, top, s0 + 0.12), 0.035, 0.1, 6, M.LOGS_H)
	G._basket(b, Vector3(pxi - 0.06, top, s1 - 0.08), 0.05, 0.06, Color(0.72, 0.6, 0.42))
	G._basket(b, Vector3(pxi - 0.1, top, wz - 0.22), 0.04, 0.05, Color(0.8, 0.86, 0.9))
	G._lantern(b, Vector3(pxi - 0.02, top + ph - 0.22, sm - sl * 0.08))
	for i in 3:
		G._bundle(b, Vector3(lx - 0.07 + i * 0.08, top, s0 + 0.06), 0.03, b.rng.randf_range(0.24, 0.29))


## On the bank: a log bench, a coil of rope, a rack of reed bundles.
static func _bank(b: G._B, x0: float, x1: float, zb: float) -> void:
	var bz := zb + 0.12
	b.begin_piece()
	for x: float in [x0 + 0.12, x0 + 0.34]:
		b.prism(Vector3(x, 0, bz + (x - x0) * 0.15), 0.03, 0.07, 6, M.LOGS_H)
	b.beam(Vector3(x0 + 0.06, 0.09, bz), Vector3(x0 + 0.4, 0.09, bz + 0.055), 0.028, 6, M.LOGS_H, M.LOG_END)
	b.end_piece()
	G._rope_coil(b, Vector3(x0 + 0.54, 0, bz + 0.02), 0.06)
	var was := b.xf
	b.xf = was * Transform3D(Basis(Vector3.UP, -0.16), Vector3(x1 - 0.36, 0, zb + 0.14))
	for x: float in [-0.2, 0.2]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x, 0, 0.09 * s), Vector3(x, 0.27, -0.03 * s), 0.012, 4, M.TIMBER)
	for i in 4:
		var y := 0.2 + (0.04 if i == 3 else 0.0)
		var z := -0.06 + (i % 3) * 0.055 + (0.03 if i == 3 else 0.0)
		var j := b.rng.randf_range(-0.04, 0.04)
		G._lying_bundle(b, Vector3(-0.27 + j, y, z), Vector3(0.27 + j, y, z), 0.03)
	b.xf = was


## Reeds round the outside, up out of the water; none in the basin's mouth
## (from `m0` to `m1`) nor on the bank.
static func _reeds(b: G._B, count: int, r: Vector2, zc: float, zl: float, m0: float, m1: float) -> void:
	for i in count:
		var a := b.rng.randf() * TAU
		var k := pow(pow(absf(cos(a)), 3.6) + pow(absf(sin(a)), 3.6), -1.0 / 3.6) * b.rng.randf_range(0.94, 1.08)
		var p := Vector3(cos(a) * r.x * k, -0.25, zc + sin(a) * r.y * k)
		if p.z < zl - 0.02 or p.z > zc and p.x > m0 - 0.35 and p.x < m1 + 0.05:
			continue
		G._reed_tuft(b, p, b.rng.randf_range(0.18, 0.34) + 0.25)


## A shell over rows along z: `sect`(t along 0..1, u across -1..1) -> its point.
static func _skin(b: G._B, at: Vector3, l: float, sect: Callable, mat: int) -> void:
	b.begin_piece()
	var rows := 12
	var cols := 8
	var g: Array = []
	for i in rows + 1:
		var t := float(i) / rows
		var line: Array[Vector3] = []
		for k in cols + 1:
			var c: Vector3 = sect.call(t, lerpf(-1.0, 1.0, float(k) / cols))
			line.append(at + Vector3(c.x, c.y, (t - 0.5) * l + c.z))
		g.append(line)
	for i in rows:
		for k in cols:
			var q := [g[i][k], g[i][k + 1], g[i + 1][k + 1], g[i + 1][k]]
			var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]) + (q[2] - q[1]).cross(q[3] - q[2])
			if n.length() < 1e-7:
				continue
			n = n.normalized()
			if n.y < 0.0:
				n = -n
			var u := float(k) / cols
			var v0 := float(i) / rows * l
			var v1 := float(i + 1) / rows * l
			b.quad(q, [Vector2(v0, u), Vector2(v0, u + 0.125), Vector2(v1, u + 0.125), Vector2(v1, u)], n, Vector2(2, 2), mat)
			# (Its inside a little lower: in the same place it shows through while the yard is being built.)
			var inn := q.map(func(p: Vector3) -> Vector3: return p - Vector3(0, 0.025, 0))
			b.quad(inn, [Vector2.ZERO, Vector2(0.1, 0), Vector2(0.1, 0.1), Vector2(0, 0.1)], -n, Vector2(2, 2), M.TIMBER)
	b.end_piece()


## An old boat, keel up, over `at` (the middle of its rail's height): `l`
## long, `hw` to each side, `rise` high; two holes patched with reed.
static func _hull_roof(b: G._B, at: Vector3, l: float, hw: float, rise: float) -> void:
	var s := func(t: float, u: float) -> Vector3:
		var full := pow(sin(PI * clampf(t * 0.94 + 0.03, 0.0, 1.0)), 0.62)
		var a := u * PI * 0.5
		return Vector3(sin(a) * hw * full, cos(a) * rise * (0.45 + 0.55 * full) - 0.05 - 0.08 * pow(absf(t * 2.0 - 1.0), 3.0), 0)
	_skin(b, at, l, s, M.PLANKS)
	var was := Vector3.INF # the keel, out past both ends
	for k in 9:
		var t := lerpf(-0.04, 1.04, k / 8.0)
		var c: Vector3 = s.call(clampf(t, 0.0, 1.0), 0.0)
		var p := at + Vector3(0, c.y + 0.012, (t - 0.5) * l)
		if was != Vector3.INF:
			b.beam(was, p, 0.024, 4, M.TIMBER, M.LOG_END)
		was = p
	for side: float in [-1.0, 1.0]: # the rail along each side
		was = Vector3.INF
		for k in 11:
			var c: Vector3 = s.call(k / 10.0, side)
			var p := at + Vector3(c.x, c.y, (k / 10.0 - 0.5) * l)
			if was != Vector3.INF:
				b.beam(was, p, 0.017, 4, M.TIMBER)
			was = p
	b.tint = Color(0.95, 0.88, 0.72) # a patch of reed over a hole
	for f: Array in [[0.42, 0.45], [0.66, -0.4]]:
		var c: Vector3 = s.call(f[0], f[1])
		b.box(at + Vector3(c.x, c.y - 0.03, (f[0] - 0.5) * l), Vector3(0.12, 0.05, 0.17), M.THATCH)
	b.tint = Color.WHITE
