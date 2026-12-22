extends RefCounted
## What was left behind in Neskon's village (neskons_village.gd): meshes in
## the buildings' kit (BuildingGen), in model units, base at y = 0, front
## toward +Z - as BuildingGen.item's, which the village uses too. Rough, by
## hand: nothing quite straight, nothing twice the same (`seed`).

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat
## The old fishing hut: how much larger than the fishers hut; its shed (across,
## along), the deck's height, the jetty beside it (middle, width, end), where
## the torn net hangs and the post out there that a crow sits on.
const HUT_SIZE := 1.25
const SHED := Vector2(0.86, 1.55)
const DECK := 0.17
const JETTY := Vector3(0.66, 0.34, 3.0)
const NET_AT := Vector3(0.84, 0.72, 1.3)
const JETTY_POST := Vector3(0.5, 0.46, 2.95)
const WET := -1.3 # (how far down the posts go: the lake's bed)


static func make(kind: String, seed_: int) -> ArrayMesh:
	var b := G._B.new()
	b.rng.seed = seed_
	match kind:
		"hearth": _hearth(b)
		"table": _table(b)
		"bench_over": _bench_over(b)
		"line": _line(b)
		"cloth": _cloth(b)
		"doorway": _doorway(b)
		"door": _door(b)
		"fish": _fish(b)
		"boat": _boat(b)
		"toy": _toy(b)
		"loom": _loom(b)
		"fishing_hut": _fishing_hut(b)
		"torn_net": _torn_net(b)
		"net_heap": _net_heap(b)
		"fish_trap": _fish_trap(b)
		"old_boat": _old_boat(b)
		_: return G.item(kind)
	return b.commit(G.material())


## The cold fire: a ring of stones, grey ash, charred ends burned through in
## the middle, the pot still hanging over it from three poles.
static func _hearth(b: G._B) -> void:
	var r := b.rng
	b.tint = Color(0.62, 0.6, 0.58)
	b.prism(Vector3(0, -0.01, 0), 0.34, 0.03, 11, M.STONE)
	b.tint = Color.WHITE
	for i in 10:
		var a := TAU * i / 10.0 + r.randf_range(-0.1, 0.1)
		b.xf = Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(cos(a), 0, sin(a)) * r.randf_range(0.36, 0.41))
		b.box(Vector3.ZERO, Vector3(0.13, 0.09, 0.11) * r.randf_range(0.75, 1.2), M.STONE)
	b.xf = Transform3D.IDENTITY
	for i in 5:
		var a := TAU * i / 5.0 + r.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		b.beam(d * 0.3 + Vector3(0, 0.045, 0), d * 0.1 + Vector3(0, 0.03, 0), 0.026, 4, M.DARK)
	var top := Vector3(0.02, 0.92, 0)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		b.beam(Vector3(cos(a), 0, sin(a)) * 0.5, top - Vector3(cos(a), 0, sin(a)) * 0.05, 0.02, 4, M.TIMBER)
	b.beam(top, Vector3(0.02, 0.45, 0), 0.008, 3, M.DARK)
	b.frustum(Vector3(0.02, 0.24, 0), 0.1, 0.15, 0.17, 8, M.METAL)
	b.prism(Vector3(0.02, 0.395, 0), 0.13, 0.004, 8, M.DARK)


## The long table, bowls still on it, one tipped, a loaf cut open.
static func _table(b: G._B) -> void:
	var r := b.rng
	for x: float in [-0.62, 0.6]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x, 0, 0.17 * s), Vector3(x + 0.03, 0.3, -0.12 * s), 0.018, 4, M.TIMBER)
	for k in 3:
		var z := (k - 1) * 0.135
		b.xf = Transform3D(Basis(Vector3.UP, r.randf_range(-0.02, 0.02)), Vector3(r.randf_range(-0.05, 0.05), 0.3 + r.randf_range(-0.006, 0.006), z))
		b.box(Vector3.ZERO, Vector3(1.62 + r.randf_range(-0.12, 0.08), 0.03, 0.128), M.PLANKS)
	b.xf = Transform3D.IDENTITY
	for i in 6:
		var p := Vector3(-0.62 + (i / 2) * 0.55 + r.randf_range(-0.06, 0.06), 0.335, 0.11 if i % 2 == 0 else -0.1)
		b.tint = Color(1.0, 0.9, 0.74)
		if i == 3:
			b.xf = Transform3D(Basis(Vector3.RIGHT, 1.2), p + Vector3(0, 0.03, 0))
			p = Vector3.ZERO
		b.frustum(p, 0.03, 0.052, 0.035, 7, M.PLANKS)
		b.prism(p + Vector3(0, 0.026, 0), 0.044, 0.003, 7, M.DARK)
		b.xf = Transform3D.IDENTITY
	b.tint = Color(0.95, 0.78, 0.5)
	b.box(Vector3(0.28, 0.335, 0.0), Vector3(0.13, 0.05, 0.07), M.CLOTH)
	b.tint = Color.WHITE


static func _bench_over(b: G._B) -> void:
	b.xf = Transform3D(Basis(Vector3.RIGHT, 1.45), Vector3(0, 0.07, 0))
	G._bench(b)
	b.xf = Transform3D.IDENTITY


## Two poles and the line between them, sagging (the washing hangs on it on
## its own: "cloth", it moves in the wind).
static func _line(b: G._B) -> void:
	b.beam(Vector3(-0.85, 0, 0), Vector3(-0.8, 0.68, 0.02), 0.02, 4, M.TIMBER)
	b.beam(Vector3(0.85, 0, 0), Vector3(0.88, 0.66, 0), 0.02, 4, M.TIMBER)
	var prev := Vector3(-0.8, 0.65, 0.02)
	for i in range(1, 7):
		var t := i / 6.0
		var p := Vector3(lerpf(-0.8, 0.88, t), 0.65 - sin(t * PI) * 0.07, 0)
		b.beam(prev, p, 0.006, 3, M.DARK)
		prev = p


## A piece of washing, hung by its upper edge at the origin.
static func _cloth(b: G._B) -> void:
	var r := b.rng
	var w := r.randf_range(0.24, 0.36)
	var h := r.randf_range(0.3, 0.46)
	b.tint = [Color(1, 0.98, 0.92), Color(0.78, 0.84, 0.9), Color(0.92, 0.88, 0.7), Color(1, 0.95, 0.85)][r.randi() % 4]
	G._sheet_quad(b, [Vector3(-w * 0.46, -h, 0.03), Vector3(w * 0.5, -h * r.randf_range(0.9, 1.05), 0.03), Vector3(w * 0.5, 0, 0), Vector3(-w * 0.5, 0, 0)], M.CLOTH)
	b.tint = Color.WHITE


## A hut's door standing open: the dark inside, and the leaf (hinged at the
## origin, so it can swing).
static func _doorway(b: G._B) -> void:
	G._rect_on(b, Vector3(0, 0.01, 0.0), Vector3.RIGHT, Vector3.BACK, 0.235, 0.425, M.DARK)


static func _door(b: G._B) -> void:
	for k in 3:
		b.box(Vector3(0.04 + k * 0.078, 0.01, 0), Vector3(0.074, 0.42 - b.rng.randf() * 0.015, 0.018), M.PLANKS)
	for y: float in [0.09, 0.32]:
		b.box(Vector3(0.118, y, 0.012), Vector3(0.225, 0.03, 0.012), M.TIMBER)


## The fish rack: the catch hung out to dry and never taken in, some gone.
static func _fish(b: G._B) -> void:
	for x: float in [-0.4, 0.4]:
		b.beam(Vector3(x, 0, 0.05), Vector3(x, 0.5, 0), 0.018, 4, M.TIMBER)
		b.beam(Vector3(x, 0, -0.07), Vector3(x, 0.5, 0), 0.016, 4, M.TIMBER)
	b.beam(Vector3(-0.46, 0.48, 0), Vector3(0.46, 0.46, 0), 0.015, 4, M.TIMBER)
	b.tint = Color(0.62, 0.56, 0.48)
	for i in 8:
		if b.rng.randf() < 0.35:
			continue
		b.box(Vector3(-0.34 + i * 0.095, 0.29 + b.rng.randf_range(-0.02, 0.02), 0), Vector3(0.035, 0.16, 0.016), M.CLOTH)
	b.tint = Color.WHITE


## A reed boat drawn up on two logs, open to the sky, its paddle in it (keel
## up, it looked like somebody lying there).
static func _boat(b: G._B) -> void:
	for z: float in [-0.4, 0.42]:
		b.beam(Vector3(-0.3, 0.05, z), Vector3(0.3, 0.05, z + 0.04), 0.05, 6, M.LOGS_H, M.LOG_END)
	G._reed_hull(b, Vector3(0, 0.1, 0), 1.7, 0.42, 0.2)
	b.beam(Vector3(0.12, 0.22, -0.5), Vector3(-0.2, 0.36, 0.45), 0.014, 4, M.TIMBER)


## A child's reed boat, a rag for its sail.
static func _toy(b: G._B) -> void:
	b.beam(Vector3(-0.1, 0.03, 0), Vector3(0.1, 0.03, 0), 0.026, 5, M.THATCH)
	b.beam(Vector3(0.1, 0.03, 0), Vector3(0.15, 0.08, 0), 0.016, 4, M.THATCH)
	b.beam(Vector3(0, 0.03, 0), Vector3(0, 0.17, 0), 0.007, 3, M.TIMBER)
	b.tint = Color(0.8, 0.4, 0.34)
	G._sheet_quad(b, [Vector3(0.01, 0.06, 0), Vector3(0.09, 0.07, 0.02), Vector3(0.07, 0.15, 0.01), Vector3(0.01, 0.16, 0)], M.CLOTH)
	b.tint = Color.WHITE


## A loom by a door, the cloth on it half woven.
static func _loom(b: G._B) -> void:
	for x: float in [-0.26, 0.26]:
		b.beam(Vector3(x, 0, 0.1), Vector3(x, 0.66, -0.05), 0.02, 4, M.TIMBER)
	b.beam(Vector3(-0.32, 0.64, -0.045), Vector3(0.32, 0.64, -0.045), 0.02, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.27, 0.12, 0.08), Vector3(0.27, 0.12, 0.08), 0.014, 4, M.TIMBER)
	b.tint = Color(0.62, 0.7, 0.74)
	G._sheet_quad(b, [Vector3(-0.2, 0.34, 0.03), Vector3(0.2, 0.36, 0.03), Vector3(0.2, 0.62, -0.03), Vector3(-0.2, 0.62, -0.03)], M.CLOTH)
	b.tint = Color(0.95, 0.9, 0.8)
	for i in 7:
		b.beam(Vector3(-0.18 + i * 0.06, 0.12, 0.08), Vector3(-0.18 + i * 0.06, 0.36, 0.03), 0.004, 3, M.CLOTH)
	b.tint = Color.WHITE


## The old fishing hut, laid out as the fishers hut (BuildingGen._fishers) it
## once was: z = 0 the bank, +Z out over the water. The shed's thatch has
## fallen in over two of its bays and hangs down at the water end, boards are
## gone from its deck and wall; the jetty beside it is broken off, its end
## still standing out there on its own.
static func _fishing_hut(b: G._B) -> void:
	var r := b.rng
	var z0 := -SHED.y * 0.55
	var z1 := z0 + SHED.y
	var hw := SHED.x * 0.5
	_old_boards(b, 0.0, SHED.x, z0, z1, DECK, 0.12)
	for i in 4:
		var z := lerpf(z0 + 0.05, z1 - 0.05, i / 3.0)
		for x: float in [-hw + 0.05, hw - 0.05]:
			b.beam(Vector3(x + r.randf_range(-0.03, 0.03), WET, z), Vector3(x, DECK - 0.02, z), 0.03, 5, M.TIMBER)
	# Posts: the one by the water on the jetty's side has given way.
	const H := 0.62
	var sag := PackedFloat32Array([0.0, 0.0, 0.04, 0.17])
	for i in 4:
		var z := lerpf(z0 + 0.08, z1 - 0.08, i / 3.0)
		b.beam(Vector3(-hw + 0.06, DECK, z), Vector3(-hw + 0.06 + r.randf_range(-0.03, 0.03), DECK + H, z), 0.032, 5, M.TIMBER, M.LOG_END)
		b.beam(Vector3(hw - 0.06, DECK, z), Vector3(hw - 0.06 + sag[i] * 0.9, DECK + H - sag[i], z + sag[i] * 0.5), 0.032, 5, M.TIMBER, M.LOG_END)
	# The land end's plank wall, two boards gone, one hanging; a side half boarded.
	for i in 7:
		if i == 2:
			continue
		var x := -hw + 0.07 + i * 0.12
		b.xf = Transform3D(Basis(Vector3.BACK, 0.3 if i == 5 else r.randf_range(-0.03, 0.03)), Vector3(x, DECK, z0 + 0.06))
		b.box(Vector3.ZERO, Vector3(0.112, H + 0.16 - absf(i - 3) * 0.05 - r.randf() * 0.07, 0.02), M.PLANKS)
	b.xf = Transform3D.IDENTITY
	for i in 3:
		b.beam(Vector3(-hw + 0.04, DECK + 0.1 + i * 0.14, z0 + 0.06), Vector3(-hw + 0.04, DECK + 0.08 + i * 0.14, [0.5, 0.1, 0.32][i]), 0.02, 4, M.PLANKS)
	# The vault, bay by bay: thatch, or only its bent poles where it fell in.
	const RISE := 0.36
	var span := SHED.x + 0.16
	var bays := 5
	var long := (SHED.y + 0.24) / bays
	for i in bays + 1:
		var z := z0 - 0.12 + i * long
		_rib(b, z, span, DECK + H - 0.02, RISE, _droop(float(i) / bays))
	for i in bays:
		if i == 2:
			continue
		var low := _droop((i + 0.5) / bays)
		b.tint = Color(0.86, 0.88, 0.8) * r.randf_range(0.88, 1.0)
		b.tint.a = 1.0
		b.xf = Transform3D(Basis(Vector3.BACK, -low * 0.9) * Basis(Vector3.UP, PI * 0.5 + r.randf_range(-0.04, 0.04)),
			Vector3(low * 0.3, DECK + H - low * 0.5 + r.randf_range(-0.01, 0.015), z0 - 0.12 + (i + 0.5) * long))
		if i == 3:
			_half_vault(b, long, span, RISE)
		else:
			G._arch(b, Vector3.ZERO, -long * 0.53, long * 0.53, span, RISE, 0.04, 7, M.THATCH, M.THATCH, 0.09)
	b.xf = Transform3D.IDENTITY
	# What fell in, on the deck under the hole.
	for i in 4:
		var c := Vector3(r.randf_range(-0.22, 0.2), DECK + 0.03, z0 + long * 2.3 + r.randf_range(-0.14, 0.16))
		var d := Vector3(r.randf_range(-0.2, 0.2), 0.02, r.randf_range(-0.2, 0.2))
		b.beam(c - d, c + d, 0.04, 5, M.THATCH, M.THATCH)
	b.tint = Color.WHITE
	_old_jetty(b, z0 + SHED.y * 0.4)


## How far the roof has sunk, from the land end (0) to the water's (1).
static func _droop(t: float) -> float:
	return 0.2 * smoothstep(0.45, 1.0, t)


## A bent pole of the vault across the shed at `z`.
static func _rib(b: G._B, z: float, span: float, y: float, rise: float, low: float) -> void:
	var prev := Vector3.ZERO
	for i in 8:
		var a := PI * i / 7.0
		var p := Vector3(cos(a) * span * 0.5, sin(a) * (rise - 0.05), 0)
		p = Basis(Vector3.BACK, -low * 0.9) * p + Vector3(low * 0.3, y - low * 0.5, z)
		if i > 0:
			b.beam(prev, p, 0.016, 4, M.TIMBER)
		prev = p


## One side of a bay's thatch left, the other fallen in, its torn edge ragged
## (along X, as BuildingGen._arch).
static func _half_vault(b: G._B, long: float, span: float, rise: float) -> void:
	b.begin_piece()
	var up := 0.0
	for i in 4:
		var q: Array[Vector3] = []
		var w := long * 0.53
		for k in 2:
			var a := PI * (i + k) / 7.0
			var c := Vector3(0, sin(a) * rise, cos(a) * (span * 0.5 + 0.04))
			var torn := w - (b.rng.randf_range(0.02, 0.12) if i == 3 and k == 1 else 0.0)
			q.append_array([c + Vector3(-torn, 0, 0), c + Vector3(torn, 0, 0)])
		var v := up + q[0].distance_to(q[2])
		var uv := [Vector2(0, up), Vector2(w * 2.0, up), Vector2(w * 2.0, v), Vector2(0, v)]
		var nn := (q[1] - q[0]).cross(q[2] - q[0]).normalized()
		nn = nn if nn.y >= 0.0 else -nn
		var down := Vector3(0, -0.09, 0)
		b.quad([q[0], q[1], q[3], q[2]], uv, nn, Vector2(w * 2.0, 1.6), M.THATCH)
		b.quad([q[0] + down, q[1] + down, q[3] + down, q[2] + down], uv, -nn, Vector2(w * 2.0, 1.6), M.THATCH)
		up = v
	b.end_piece()


## A deck's boards laid across it, one by one: grey, none quite straight,
## some gone (`gone`: share).
static func _old_boards(b: G._B, x: float, w: float, z0: float, z1: float, y: float, gone: float) -> void:
	var r := b.rng
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(x + s * (w * 0.5 - 0.05), y - 0.05, z0), Vector3(x + s * (w * 0.5 - 0.05), y - 0.05, z1), 0.022, 4, M.TIMBER)
	var z := z0 + 0.08
	while z < z1:
		if r.randf() >= gone:
			var g := r.randf_range(0.8, 1.0)
			b.tint = Color(g, g, g)
			b.xf = Transform3D(Basis(Vector3.UP, r.randf_range(-0.07, 0.07)) * Basis(Vector3.BACK, r.randf_range(-0.03, 0.03)),
				Vector3(x + r.randf_range(-0.025, 0.025), y - 0.03, z))
			b.box(Vector3.ZERO, Vector3(w + r.randf_range(-0.04, 0.05), 0.026, 0.15), M.PLANKS)
		z += 0.165
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE


static func _old_jetty(b: G._B, z0: float) -> void:
	var x := JETTY.x
	var hw := JETTY.y * 0.5
	_old_boards(b, x, JETTY.y, z0, 1.5, DECK - 0.02, 0.16)
	# Where it broke: a length tipped down into the water.
	b.xf = Transform3D(Basis(Vector3.RIGHT, 0.42) * Basis(Vector3.BACK, -0.16), Vector3(x + 0.03, DECK - 0.06, 1.52))
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(s * (hw - 0.05), 0, 0), Vector3(s * (hw - 0.05), 0, 0.7 + 0.1 * s), 0.022, 4, M.TIMBER)
	for i in [0, 1, 3]:
		b.box(Vector3(b.rng.randf_range(-0.03, 0.03), 0.02, 0.08 + i * 0.165), Vector3(JETTY.y, 0.026, 0.15), M.PLANKS)
	b.xf = Transform3D.IDENTITY
	_old_boards(b, x, JETTY.y, 2.5, JETTY.z, DECK - 0.07, 0.2)
	# Its posts, standing on where the boards are gone.
	var n := 8
	for i in n:
		var z := lerpf(z0 + 0.05, JETTY.z - 0.05, i / float(n - 1))
		for s: float in [-1.0, 1.0]:
			if i == 5 and s > 0.0:
				continue
			var lean := b.rng.randf_range(-0.02, 0.02) + (0.16 * s if i == 4 or i == 5 else 0.0)
			var top := DECK + (0.28 if i == n - 1 else (b.rng.randf_range(0.0, 0.16) if i >= 4 else -0.02))
			b.beam(Vector3(x + s * (hw - 0.01) - lean, WET, z), Vector3(x + s * (hw - 0.01) + lean, top, z + lean * 0.4), 0.028, 5, M.TIMBER, M.LOG_END)
	# The poles the torn net hangs between (NET_AT: its upper edge's middle).
	for s: float in [-1.0, 1.0]:
		b.beam(NET_AT + Vector3(0, DECK - 0.82, s * 0.36), NET_AT + Vector3(0.02, 0.04 + 0.03 * s, s * 0.36), 0.02, 4, M.TIMBER)


## A net hung by its upper edge at the origin, torn down the middle.
static func _torn_net(b: G._B) -> void:
	G._sheet_quad(b, [Vector3(0.03, -0.46, -0.3), Vector3(0.02, -0.3, -0.08), Vector3(0, -0.03, 0.02), Vector3(0, 0, -0.35)], M.NET)
	G._sheet_quad(b, [Vector3(0.02, -0.2, 0.16), Vector3(0.03, -0.5, 0.33), Vector3(0, 0.0, 0.35), Vector3(0, -0.03, 0.02)], M.NET)
	for i in 5:
		b.tint = Color(0.9, 0.78, 0.6)
		b.beam(Vector3(0, -0.015, -0.28 + i * 0.14), Vector3(0, -0.015, -0.24 + i * 0.14), 0.018, 5, M.TIMBER)
	b.tint = Color.WHITE


## A net left in a low heap, its floats on it.
static func _net_heap(b: G._B) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		var o := Vector3(cos(a), 0, sin(a)) * 0.2
		var q := Vector3(cos(a + 1.25), 0, sin(a + 1.25)) * 0.22
		var top := Vector3(0.02, 0.1, 0)
		G._sheet_quad(b, [o + Vector3(0, 0.015, 0), q + Vector3(0, 0.015, 0), top + q * 0.2, top + o * 0.2], M.NET)
	b.tint = Color(0.9, 0.78, 0.6)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		b.beam(Vector3(cos(a), 0.2, sin(a)) * 0.2, Vector3(cos(a) * 0.2 + 0.04, 0.04, sin(a) * 0.2), 0.018, 5, M.TIMBER)
	b.tint = Color.WHITE


## A wicker fish trap on its side, its mouth dark.
static func _fish_trap(b: G._B) -> void:
	b.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.1, -0.2))
	b.frustum(Vector3.ZERO, 0.1, 0.05, 0.36, 8, M.WATTLE)
	b.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.1, -0.198))
	b.prism(Vector3.ZERO, 0.075, 0.005, 8, M.DARK)
	b.xf = Transform3D.IDENTITY


## The old reed boat (bow toward -Z, up on the bank), as the village's others
## but gone grey, a band sprung, dark water standing in it, reeds coming up
## beside it.
static func _old_boat(b: G._B) -> void:
	b.tint = Color(0.8, 0.82, 0.78)
	G._reed_hull(b, Vector3.ZERO, 2.1, 0.6, 0.24)
	b.tint = Color.WHITE
	b.box(Vector3(0, 0.1, 0.12), Vector3(0.34, 0.012, 1.1), M.DARK)
	b.beam(Vector3(0.1, 0.16, -0.5), Vector3(-0.34, 0.3, 0.35), 0.016, 4, M.TIMBER)
	for i in 5: # (reeds come loose from its side)
		var z := -0.15 + i * 0.07
		b.beam(Vector3(0.26, 0.2, z), Vector3(0.4 + b.rng.randf() * 0.08, 0.06 + b.rng.randf() * 0.08, z + 0.16), 0.016, 4, M.THATCH)
	for p: Vector3 in [Vector3(0.42, -0.05, -0.7), Vector3(-0.42, -0.05, -0.4), Vector3(-0.4, -0.05, -0.75)]:
		G._reed_tuft(b, p, 0.36)
