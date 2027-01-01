extends RefCounted
## What stands round the mason's pit (BuildingGen "quarry", its wood and reed;
## the user, 2027-01-01: "if we can use the swing crane properly that's the
## best version"): a swing crane behind it - a mast, and on it a long boom with
## a crate of stones on its tail -, beside the mast the bench the blocks are
## squared on, a reed roof and squared blocks in front. Boom and bench of a quarry
## that stands are QuarryCrane's: it lifts the blocks. Here, before, it hangs
## over the pit.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Which way from the pit's middle the mast stands, how far behind its edge.
const BEHIND := Vector3(0.15, 0, -0.989)
const OFF := 0.18
const MAST := 1.02
## The boom from the mast to its tip, and to the crate on its tail.
const BOOM := 1.4
const TAIL := 0.52
## Where a block lies to be lifted (the pit's floor: y is its depth), where the
## bench stands, how high its top is.
const PICK := Vector3(0.34, 0, -0.06)
const BENCH := Vector3(1.1, 0, -1.1)
const TOP := 0.18
## At rest the boom stands this far round from over the pit to over the bench (so
## that one sees it from the side), its hook this high.
const REST := 0.5
const HANG := 0.75


## `edge`: way from the middle (Vector3) -> how far the pit's edge is there.
## `boom`: with the boom and the bench (nobody else shows them).
static func build(b: G._B, st: Resource, edge: Callable, depth: float, boom: bool) -> void:
	var w: float = st.width
	var foot := BEHIND * clampf(float(edge.call(BEHIND)) + OFF, 1.08, 1.36)
	var head := foot + Vector3(0, MAST, 0)
	var side := Vector3(-BEHIND.z, 0, BEHIND.x)
	b.beam(foot + Vector3(0, -0.15, 0), head + Vector3(0, 0.1, 0), 0.065, 6, M.LOGS_V, M.LOG_END)
	for to: Vector3 in [side * 0.34, side * -0.34, BEHIND * 0.2 + side * 0.06]:
		b.beam(foot + to + Vector3(0, -0.12, 0), foot + Vector3(0, 0.62, 0), 0.038, 5, M.LOGS_V, M.LOG_END)
	# The rope to haul on, down the mast.
	var rope := foot - side * 0.12 + BEHIND * 0.12
	b.beam(head, rope + Vector3(0, 0.06, 0), 0.009, 3, M.DARK)
	if boom:
		b.xf = over(head, REST)
		var tip := b.xf * Vector3(BOOM, 0, 0)
		b.stage = 3 # (once the mast is up)
		draw_boom(b)
		b.xf = Transform3D.IDENTITY
		b.stage = 4
		b.beam(tip, Vector3(tip.x, HANG, tip.z), 0.009, 3, M.DARK)
		b.stage = -1
		draw_bench(b, BENCH)
	# The roof, over the mason's tools.
	var sw: float = st.shelter_width
	var sh: float = st.shelter_height
	var sd := 0.34
	var c := Vector3(-w * 0.5 + sw * 0.5 - 0.02, 0, w * 0.5 - sd * 0.5 - 0.02)
	for x: float in [-sw * 0.5, sw * 0.5]:
		for z: float in [-sd * 0.5, sd * 0.5]:
			b.beam(c + Vector3(x, -0.1, z), c + Vector3(x, sh, z), 0.03, 5, M.LOGS_V)
	G._gable(b, c + Vector3(0, sh, 0), -sw * 0.5 - 0.08, sw * 0.5 + 0.08, sd, deg_to_rad(36.0), 0.08, M.THATCH, M.THATCH, 0.08)
	b.box(c, Vector3(0.2, 0.12, 0.14), M.ROCK)
	# Squared blocks stacked in the front corner.
	var bx := w * 0.5 - 0.3
	var bz := w * 0.5 - 0.1
	var k := 0
	for row in 3:
		for i in 3 - row:
			if k >= int(st.stacked_blocks):
				break
			k += 1
			b.xf = Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.07, 0.07)),
				Vector3(bx + (i - (2 - row) * 0.5) * (G.BLOCK.x + 0.012), 0.02 + row * G.BLOCK.y, bz + b.rng.randf_range(-0.012, 0.012)))
			b.box(Vector3.ZERO, G.BLOCK, M.ROCK)
	b.xf = Transform3D.IDENTITY
	b.meta["crane"] = {"head": head, "pick": PICK + Vector3(0, -depth, 0), "bench": BENCH + Vector3(0, TOP, 0)}
	b.meta["yard"] = {"crane": rope + Vector3(0, 0.4, 0), "banker": BENCH + Vector3(0, TOP, 0)}


## The boom (+x: to its tip) from the mast's `head`, `k` of the way round from
## over the block in the pit to over the bench, raised as far as it takes to
## reach no farther than that.
static func over(head: Vector3, k: float) -> Transform3D:
	var a := Vector2(PICK.x - head.x, PICK.z - head.z)
	var z := Vector2(BENCH.x - head.x, BENCH.z - head.z)
	var yaw := lerp_angle(atan2(-a.y, a.x), atan2(-z.y, z.x), k)
	var reach := lerpf(a.length(), z.length(), k)
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, acos(clampf(reach / BOOM, 0.2, 0.995))), head)


## The boom alone, the mast's head at the origin.
static func draw_boom(b: G._B) -> void:
	b.beam(Vector3(-TAIL, 0, 0), Vector3(BOOM + 0.04, 0, 0), 0.05, 6, M.LOGS_V, M.LOG_END)
	b.beam(Vector3(0, 0.1, 0), Vector3(BOOM, 0.05, 0), 0.012, 3, M.DARK)
	b.box(Vector3(-TAIL, -0.22, 0), Vector3(0.26, 0.24, 0.26), M.LOGS_H)
	b.box(Vector3(-TAIL, 0.02, 0), Vector3(0.2, 0.06, 0.2), M.ROCK)
	b.footprint = Vector2(0.2, 0.2)


## The bench, its foot on the ground at `at`.
static func draw_bench(b: G._B, at := Vector3.ZERO) -> void:
	b.box(at + Vector3(0, -0.1, 0), Vector3(0.36, 0.15, 0.26), M.ROCK)
	b.box(at + Vector3(0, 0.05, 0), Vector3(0.26, TOP - 0.05, 0.2), M.LOGS_H)
	b.footprint = Vector2(0.4, 0.3)


## A length of rope down from the origin, one unit long; the hook at its end.
static func rope(b: G._B) -> void:
	b.beam(Vector3.ZERO, Vector3(0, -1, 0), 0.009, 4, M.DARK)
	b.footprint = Vector2(0.1, 0.1)


static func hook(b: G._B) -> void:
	b.box(Vector3(0, -0.03, 0), Vector3(0.06, 0.07, 0.06), M.DARK)
	b.footprint = Vector2(0.1, 0.1)
