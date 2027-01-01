extends RefCounted
## The carpenter's workshop (BuildingGen "carpenter", its recipe; picked by the
## user, 2026-12-31): three trunks leaned together with another hanging from
## them on a rope, beside a low open shed under reed; the workbench out front.
## Upgraded to the weapon workshop ("carpenter/1") the tripod is a tall gantry
## with a wheel under it, the shed is higher, of clay and boards, with a red
## banner by it and stones for a trebuchet. Both keep to the same plot: what
## stands next door may be close.

const G := preload("res://scripts/core/village/building_gen.gd")
const GATHERERS := preload("res://scripts/core/village/gatherers_gen.gd")
const M := G.Mat

## The shed, across and front to back.
const X0 := -0.68
const X1 := -0.08
const Z0 := -0.46
const Z1 := 0.0
const ROPE := Color(1.0, 0.92, 0.7)
## The hoists' trunks are freshly peeled: darker ones are lost against the grass.
const PEELED := M.SAWN


static func build(b: G._B, siege := false) -> void:
	b.rng.seed = hash("carpenter") # (upgraded: the same posts and boards)
	var st: Resource = G.style("carpenter")
	var w: float = st.width
	var d: float = st.depth
	b.stage = 0
	b.tint = Color(0.85, 0.75, 0.62)
	G._patch(b, Vector3(0, 0.006, 0.03), w * 0.5 + 0.03, d * 0.5 + 0.02, 14, 2.6, M.SOIL)
	b.tint = Color.WHITE
	_shed(b, siege)
	if siege:
		_gantry(b)
	else:
		_tripod(b)
	b.stage = -1
	# The workbench out front: a thick top on four legs. (Well clear of the eave:
	# whoever works there is seen, and so is what lies on it.)
	var bench := Vector3(-0.2, 0.2, d * 0.5 - 0.03)
	b.begin_piece()
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.054, 0.054]:
			b.beam(Vector3(bench.x + x, 0, bench.z + z), Vector3(bench.x + x, bench.y, bench.z + z), 0.014, 4, M.TIMBER)
	b.box(bench, Vector3(0.6, 0.035, 0.15), M.PLANKS)
	b.end_piece()
	# How far the shed reaches (nobody stands at the bench inside it), and where
	# things lie: what they make on the bench, finished ones by the shed's corner
	# post (CraftSteps finds the places to stand at round them); what has no
	# store round the corner, not before the bench.
	b.meta["shop"] = Vector2(-X0 + 0.02, Z1 + 0.17)
	b.meta["bench"] = bench + Vector3(0, 0.04, 0)
	b.meta["ready"] = Vector3(X0 + 0.02, 0.03, Z1 + 0.06)
	b.meta["heap"] = Vector3(-w * 0.5 - 0.5, 0, -0.05)
	b.meta["stack"] = Vector3(w * 0.5 - 0.08, 0.13, 0.35)
	b.attached = true
	_boards(b, Vector3(w * 0.5 - 0.2, 0.01, 0.29), int(st.stacked_boards), int(st.leaning_boards))
	b.attached = false
	b.footprint = Vector2(w + 0.2, d + 0.15)


static func _shed(b: G._B, siege: bool) -> void:
	var h := 0.56 if siege else 0.36
	var wall: int = M.DAUB if siege else M.PLANKS
	var cx := (X0 + X1) * 0.5
	b.stage = 1
	for x: float in [X0, X1]:
		G._post(b, Vector3(x, 0, Z1 + 0.02), h + 0.14, 0.032, 0.01)
		b.beam(Vector3(x, 0, Z0), Vector3(x, h, Z0), 0.026, 4, M.TIMBER)
	b.beam(Vector3(X0 - 0.05, h + 0.13, Z1 + 0.02), Vector3(X1 + 0.05, h + 0.13, Z1 + 0.02), 0.024, 4, M.TIMBER, M.LOG_END)
	b.stage = 2
	G._sheet(b, Vector3(cx, 0, Z0), Vector3.RIGHT, Vector3.BACK, X1 - X0, h, wall)
	for x: float in [X0, X1]:
		G._sheet(b, Vector3(x, 0, (Z0 + Z1) * 0.5), Vector3.BACK, Vector3.RIGHT * signf(x - cx), Z1 - Z0, h, wall)
	if siege: # the front half closed: clay below, boards over the opening
		G._sheet(b, Vector3(X0 + 0.13, 0, Z1), Vector3.RIGHT, Vector3.BACK, 0.26, h + 0.1, M.DAUB)
		G._sheet(b, Vector3(cx + 0.13, h - 0.08, Z1), Vector3.RIGHT, Vector3.BACK, 0.34, 0.2, M.PLANKS)
	# Inside: the shadowed back wall with a saw and an adze hanging on it.
	b.stage = G.STAGE_DETAILS
	G._rect_on(b, Vector3(cx, 0, Z0 + 0.012), Vector3.RIGHT, Vector3.BACK, X1 - X0 - 0.04, h - 0.02, M.DARK)
	b.box(Vector3(cx - 0.1, h * 0.55, Z0 + 0.024), Vector3(0.2, 0.05, 0.01), M.METAL)
	b.beam(Vector3(cx + 0.16, h * 0.3, Z0 + 0.03), Vector3(cx + 0.18, h * 0.72, Z0 + 0.03), 0.01, 4, M.TIMBER)
	b.box(Vector3(cx + 0.18, h * 0.7, Z0 + 0.034), Vector3(0.06, 0.025, 0.02), M.METAL)
	b.stage = 3
	b.xf = Transform3D(Basis.IDENTITY, Vector3(cx, 0, 0))
	GATHERERS._roof(b, (X1 - X0) * 0.5 + 0.08, Z1 + 0.15, h + 0.27, Z0 - 0.1, h - 0.01, 0.08)
	b.xf = Transform3D.IDENTITY


## Three trunks leaned together, a fourth on the rope between them.
static func _tripod(b: G._B) -> void:
	var top := Vector3(0.38, 1.36, -0.12)
	b.stage = 1
	for f: Vector3 in [Vector3(0.06, 0, 0.16), Vector3(0.72, 0, 0.1), Vector3(0.4, 0, -0.52)]:
		b.beam(f, top + (top - f).normalized() * b.rng.randf_range(0.15, 0.24), 0.052, 5, PEELED, M.LOG_END)
	b.stage = G.STAGE_DETAILS
	b.tint = ROPE
	b.beam(top - Vector3(0, 0.05, 0), top + Vector3(0, 0.02, 0), 0.062, 6, M.CLOTH) # the lashing
	b.tint = Color.WHITE
	_hung(b, top, 0.6, 0.72)


## Two pairs of legs with a beam across, a trunk hung from it, a wheel being
## made below; stones and the banner.
static func _gantry(b: G._B) -> void:
	var y := 1.46
	var zc := -0.14
	b.stage = 1
	for x: float in [0.08, 0.66]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x, 0, zc + 0.34 * s), Vector3(x + b.rng.randf_range(-0.02, 0.02), y + 0.08, zc - 0.03 * s), 0.046, 5, PEELED, M.LOG_END)
		b.beam(Vector3(x, 0.52, zc - 0.24), Vector3(x, 0.52, zc + 0.24), 0.026, 4, PEELED)
	b.beam(Vector3(-0.06, y - 0.01, zc), Vector3(0.75, y + 0.01, zc), 0.046, 5, PEELED, M.LOG_END)
	b.stage = G.STAGE_DETAILS
	_hung(b, Vector3(0.37, y, zc), 0.78, 0.72)
	b.xf = Transform3D(Basis.from_euler(Vector3(-0.25, 0.25, 0)), Vector3(0.37, 0.0, -0.06))
	b.beam(Vector3(0, 0.22, -0.02), Vector3(0, 0.22, 0.02), 0.21, 12, M.TIMBER)
	b.beam(Vector3(0, 0.22, -0.026), Vector3(0, 0.22, 0.026), 0.175, 12, M.PLANKS)
	b.beam(Vector3(0, 0.22, -0.04), Vector3(0, 0.22, 0.04), 0.04, 6, M.METAL)
	b.xf = Transform3D.IDENTITY
	G._lumps(b, Vector3(0.56, 0, 0.5), 0.09, 0.1, 6, Vector3(0.08, 0.065, 0.07), M.STONE)
	G._banner(b, G._post(b, Vector3(X0 + 0.02, 0, Z0 - 0.05), 1.62, 0.028, 0.02))


## A trunk hanging level from `top` on a rope, at `y`, `l` long.
static func _hung(b: G._B, top: Vector3, y: float, l: float) -> void:
	b.tint = ROPE
	b.beam(top, Vector3(top.x, y + 0.14, top.z), 0.028, 4, M.CLOTH)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(top.x, y + 0.15, top.z), Vector3(top.x + s * l * 0.22, y, top.z), 0.013, 4, M.CLOTH)
	b.tint = Color.WHITE
	b.beam(Vector3(top.x - l * 0.5, y - 0.01, top.z + 0.02), Vector3(top.x + l * 0.5, y + 0.02, top.z - 0.02), 0.056, 7, M.LOGS_H, M.LOG_END)


## Sawn boards stacked on two bearers at `at`, a few leaning on the shed's side.
static func _boards(b: G._B, at: Vector3, stacked: int, leaning: int) -> void:
	for z: float in [-0.12, 0.12]:
		b.beam(at + Vector3(-0.16, 0.015, z), at + Vector3(0.16, 0.015, z), 0.015, 4, M.TIMBER)
	# (One piece: board by board they read as a checkerboard.)
	b.box(at + Vector3(0, 0.03, 0), Vector3(0.21, stacked * 0.019, 0.42), M.PLANKS)
	b.box(at + Vector3(-0.03, 0.03 + stacked * 0.019, 0.03), Vector3(0.12, 0.019, 0.4), M.PLANKS)
	for i in leaning:
		b.xf = Transform3D(Basis.from_euler(Vector3(0, 0, -0.2 + b.rng.randf_range(-0.04, 0.04))),
			Vector3(X0 - 0.1, 0.0, Z0 + 0.09 + i * 0.12 + b.rng.randf_range(-0.02, 0.02)))
		b.box(Vector3(0, 0.0, 0), Vector3(0.017, 0.46, 0.085), M.PLANKS)
	b.xf = Transform3D.IDENTITY
