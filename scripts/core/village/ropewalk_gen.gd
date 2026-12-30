extends RefCounted
## The ropewalk (BuildingGen "ropewalk", its recipe; the user, 2026-12-30:
## "reed -> rope -> ships"): a small thatched shed at the left, open to the
## lane that runs out of it to the right; in its mouth the frame with three
## hooks that twist the strands, two low trestles that keep them off the
## ground, and at the lane's far end a stout post held by stones. Bundles of
## reed by the shed, coiled rope on a peg. The strands themselves, and the
## wheel that turns the hooks, are RopeWalks' (they move).

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## The shed's left end, its mouth, and the lane's end (model units, along X).
const LEFT := -1.12
const MOUTH := -0.42
const END := 1.16
## The shed's back and front, and the strands' middle line (Z).
const BACK := -0.46
const FRONT := 0.24
const LINE := -0.06
## The hooks' height, and the gap between them.
const HIGH := 0.27
const GAP := 0.1
const WALL := 0.5


static func build(b: G._B) -> void:
	var xc := (LEFT + MOUTH) * 0.5
	var zc := (BACK + FRONT) * 0.5
	# The lane: earth trodden bare, back and forth.
	# (Attached: laid onto the terrain, which would swallow it.)
	b.attached = true
	b.tint = Color(0.95, 0.9, 0.84)
	G._patch(b, Vector3((LEFT + END) * 0.5 + 0.06, 0.02, LINE + 0.14), (END - LEFT) * 0.5 + 0.1, 0.36, 18, 3.4, M.SOIL)
	b.tint = Color.WHITE
	b.attached = false
	# The shed: posts, wattle at the back and the left end, a thatched gable
	# with its ridge along the lane.
	for x: float in [LEFT, xc, MOUTH]:
		for z: float in [BACK, FRONT]:
			if x != xc or z == BACK:
				G._post(b, Vector3(x, -0.05, z), WALL + 0.05, 0.03, 0.012)
	for z: float in [BACK, FRONT]:
		b.beam(Vector3(LEFT - 0.07, WALL, z), Vector3(MOUTH + 0.07, WALL, z), 0.024, 5, M.TIMBER, M.LOG_END)
	G._sheet(b, Vector3(xc, 0, BACK), Vector3.RIGHT, Vector3.BACK, MOUTH - LEFT, WALL, M.WATTLE)
	G._sheet(b, Vector3(LEFT, 0, zc), Vector3.BACK, Vector3.RIGHT, FRONT - BACK, WALL, M.WATTLE)
	var pitch := deg_to_rad(40.0)
	var half := (MOUTH - LEFT) * 0.5 + 0.1
	b.xf = Transform3D(Basis.IDENTITY, Vector3(xc, 0, zc))
	G._gable(b, Vector3(0, WALL, 0), -half, half, FRONT - BACK, pitch, 0.1, M.THATCH, M.THATCH, 0.075)
	for x: float in [-half - 0.01, half + 0.01]:
		G._horns(b, Vector3(0, WALL, 0), x, FRONT - BACK, pitch, 0.2, 0.22, 0.022)
	b.xf = Transform3D.IDENTITY
	# The frame with the hooks, before the shed's mouth (clear of the eave: the
	# wheel behind it shows).
	var xh := MOUTH + 0.2
	b.begin_piece()
	for z: float in [LINE - 0.19, LINE + 0.19]:
		b.beam(Vector3(xh, 0, z), Vector3(xh, HIGH + 0.1, z), 0.024, 5, M.TIMBER, M.LOG_END)
	b.box(Vector3(xh, HIGH - 0.035, LINE), Vector3(0.035, 0.08, 0.4), M.BOARD)
	b.end_piece()
	for k in 3:
		var z := LINE + (k - 1) * GAP
		b.beam(Vector3(xh, HIGH, z), Vector3(xh + 0.06, HIGH, z), 0.014, 4, M.METAL)
	# The post at the far end: a crossbar with three pegs, braced from behind,
	# stones piled on its foot (the strands pull hard at it).
	b.begin_piece()
	b.beam(Vector3(END, -0.05, LINE), Vector3(END + 0.02, HIGH + 0.12, LINE), 0.04, 6, M.TIMBER, M.LOG_END)
	b.beam(Vector3(END, HIGH, LINE - 0.19), Vector3(END, HIGH, LINE + 0.19), 0.024, 5, M.TIMBER, M.LOG_END)
	b.beam(Vector3(END + 0.2, 0, LINE), Vector3(END + 0.02, HIGH - 0.02, LINE), 0.024, 5, M.TIMBER)
	b.end_piece()
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		b.box(Vector3(END + 0.06 + cos(a) * 0.1, 0, LINE + sin(a) * 0.11), Vector3(0.1, 0.07, 0.09) * b.rng.randf_range(0.8, 1.15), M.STONE)
	# Two trestles on the way.
	for t: float in [0.46, 0.74]:
		var x := lerpf(MOUTH, END, t)
		b.begin_piece()
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x + b.rng.randf_range(-0.02, 0.02), 0, LINE + 0.17 * s), Vector3(x, HIGH - 0.05, LINE + 0.13 * s), 0.024, 4, M.TIMBER)
		b.beam(Vector3(x, HIGH - 0.055, LINE - 0.19), Vector3(x, HIGH - 0.055, LINE + 0.19), 0.026, 5, M.TIMBER, M.LOG_END)
		b.end_piece()
	b.attached = true
	# Reed for the next rope: stacked behind the lane, a bundle or two leant on
	# the shed.
	b.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(MOUTH + 0.5, 0, BACK - 0.02))
	G._reed_pile(b, Vector3.ZERO, 0.5, 0.05, 3)
	b.xf = Transform3D.IDENTITY
	for k in 2:
		G._bundle(b, Vector3(LEFT + 0.12 + k * 0.1, 0, FRONT + 0.07), 0.038, b.rng.randf_range(0.3, 0.38))
	# A stump with the comb the reed is pulled through, a coil beside it.
	var c := Vector3(LEFT + 0.42, 0, FRONT + 0.16)
	b.prism(c, 0.065, 0.12, 7, M.LOGS_H)
	for k in 3:
		b.beam(c + Vector3(-0.03 + k * 0.03, 0.12, 0), c + Vector3(-0.03 + k * 0.03, 0.18, 0), 0.007, 4, M.METAL)
	G._rope_coil(b, c + Vector3(0.2, 0, 0.03), 0.075)
	G._rope_coil(b, c + Vector3(0.2, 0.026, 0.028), 0.066)
	b.attached = false
	b.footprint = Vector2((END + 0.24) * 2.0, 0.98)
	# For RopeWalks and Villagers: the hooks and the pegs, the lane the
	# ropemaker walks, the wheel, and who turns it (an apprentice).
	b.meta["hook"] = Vector3(xh + 0.06, HIGH, LINE)
	b.meta["peg"] = Vector3(END - 0.02, HIGH, LINE)
	b.meta["gap"] = GAP
	b.meta["lane"] = [Vector3(xh + 0.42, 0, LINE + 0.23), Vector3(END - 0.08, 0, LINE + 0.23)]
	b.meta["wheel"] = Vector3(xh - 0.06, HIGH + 0.02, LINE)
	b.meta["turner"] = Vector3(xh - 0.02, 0, LINE + 0.32)


## The wheel that turns the hooks ("rope_wheel", RopeWalks spins it about X):
## a rim of eight pieces, four spokes, a handle.
static func wheel(b: G._B) -> void:
	var r := 0.17
	b.begin_piece()
	for k in 8:
		var a := TAU * k / 8.0
		var e := TAU * (k + 1) / 8.0
		b.beam(Vector3(0, sin(a) * r, cos(a) * r), Vector3(0, sin(e) * r, cos(e) * r), 0.02, 4, M.TIMBER)
	for k in 2:
		var a := PI * 0.5 * k
		b.beam(Vector3(0, -sin(a) * r, -cos(a) * r), Vector3(0, sin(a) * r, cos(a) * r), 0.014, 4, M.TIMBER)
	b.beam(Vector3(0.02, r * 0.75, 0), Vector3(-0.1, r * 0.75, 0), 0.014, 4, M.TIMBER)
	b.end_piece()
	b.footprint = Vector2(0.1, r * 2.0)
