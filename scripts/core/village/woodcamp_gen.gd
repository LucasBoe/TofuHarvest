extends RefCounted
## The woodcamp: a low, sagging roof of rough boards held between two heaps of
## logs. The same with a saw (Villagers.saw_camp): that gets a place of its own
## beside it (items "saw_rack" and "saw_trestle", SawPlace; the user, 2026-12-31: "detouch the
## saw") - a trestle on trodden sawdust, and a pole the sawn boards lean on,
## as many as lie there.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Calm tones for sawn wood (SAWN by itself is very pale): planks look the same
## everywhere.
const LIGHT := preload("res://scripts/core/village/sawmill_gen.gd").PALE
const MID := preload("res://scripts/core/village/sawmill_gen.gd").BROWN

## The saw place, two items laid down together (Village.lay_saw) round one
## middle: the trestle (its top) in front, behind it the pole. What each takes
## up, and both with the room to work there.
const TRESTLE := Vector3(0, 0.25, 0.54)
const POLE_Z := -0.36
const RACK_GROUND := Rect2(-0.85, -0.74, 1.7, 0.72)
const TRESTLE_GROUND := Rect2(-0.42, 0.34, 0.84, 0.4)
const ROOM := Rect2(-0.9, -0.78, 1.8, 1.8)
## Before the boards: where they are set down and taken from.
const SPOT := Vector3(0, 0, 0.1)
## How many boards lean there: a front row with gaps, then one in the gaps
## behind the pole.
const ROW := 5
const BOARDS := ROW * 2


static func build(b: G._B) -> void:
	# (Drawn by its own numbers: the same with and without the saw.)
	b.rng.seed = 11
	b.tint = Color(0.85, 0.75, 0.62)
	G._patch(b, Vector3(0.0, 0.006, 0.06), 0.88, 0.58, 14, 1.7, M.SOIL)
	b.tint = Color.WHITE
	_heap(b, -0.52, -1.0)
	_heap(b, 0.52, 1.0)
	G._rect_on(b, Vector3(0, 0, -0.36), Vector3.RIGHT, Vector3.BACK, 0.8, 0.7, M.DARK)
	for k in 5: # the back wall, trunks stood on end
		b.beam(Vector3(-0.3 + k * 0.15, 0, -0.42), Vector3(-0.31 + k * 0.155, b.rng.randf_range(0.7, 0.84), -0.44), 0.065, 6, M.TIMBER, M.LOG_END)
	_log(b, Vector3(-0.12, 0.07, -0.25), Vector3(-0.05, 0.07, 0.12), 0.07)
	b.rng.seed = 23
	_crook(b, Vector3(-0.8, 0, 0.3), Vector3(-0.74, 0.74, 0.24), 0.035)
	_crook(b, Vector3(0.84, 0, 0.26), Vector3(0.76, 0.7, 0.22), 0.035)
	b.beam(Vector3(-0.92, 0.71, 0.23), Vector3(0.02, 0.66, 0.24), 0.034, 5, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.04, 0.66, 0.24), Vector3(0.94, 0.68, 0.21), 0.03, 5, M.TIMBER, M.LOG_END)
	_rough_roof(b)
	b.footprint = Vector2(1.9, 1.3)


## Two crosses of poles for the trunk, on trodden sawdust.
static func trestle(b: G._B) -> void:
	b.rng.seed = 23
	# (Dust thrown to both sides, no neat round.)
	b.tint = Color(0.42, 0.38, 0.36)
	G._patch(b, Vector3(-0.1, 0.022, 0.44), 0.5, 0.34, 11, 1.5, M.SAWN)
	G._patch(b, Vector3(0.3, 0.026, 0.62), 0.34, 0.24, 9, 1.5, M.SAWN)
	# (Peeled poles: in their bark they are lost on the ground.)
	b.tint = LIGHT
	for x: float in [-0.2, 0.2]:
		var at := Vector3(TRESTLE.x + x, 0, TRESTLE.z)
		var h := TRESTLE.y + 0.07
		b.beam(at + Vector3(0, 0, -0.15), at + Vector3(0, h, 0.075), 0.034, 4, M.SAWN)
		b.beam(at + Vector3(0, 0, 0.15), at + Vector3(0, h, -0.075), 0.034, 4, M.SAWN)
	b.beam(Vector3(-0.3, 0.13, TRESTLE.z), Vector3(0.3, 0.13, TRESTLE.z), 0.026, 4, M.SAWN)
	b.tint = Color.WHITE
	b.footprint = TRESTLE_GROUND.size


## The pole on its crooked forks, no board on it yet.
static func rack(b: G._B) -> void:
	b.rng.seed = 23
	_crook(b, Vector3(-0.7, 0, POLE_Z - 0.02), Vector3(-0.67, 0.84, POLE_Z), 0.04)
	_crook(b, Vector3(0.7, 0, POLE_Z + 0.02), Vector3(0.66, 0.78, POLE_Z), 0.04)
	b.beam(Vector3(-0.82, 0.78, POLE_Z), Vector3(0.82, 0.72, POLE_Z + 0.03), 0.045, 5, M.TIMBER, M.LOG_END)
	b.footprint = RACK_GROUND.size


## `n` boards leaning on the pole.
static func boards(b: G._B, n: int) -> void:
	const TALL := [1.12, 0.96, 1.2, 1.02, 1.1]
	const SKEW := [0.05, -0.04, 0.03, 0.08, -0.05]
	for i in mini(n, BOARDS):
		var k := i % ROW
		var back := i >= ROW
		var x := -0.5 + k * 0.245 + (0.12 if back else 0.0)
		var foot := Vector3(x, 0, POLE_Z + (-0.36 if back else 0.34))
		var top := Vector3(x + float(SKEW[(k + (2 if back else 0)) % ROW]), float(TALL[(k + (3 if back else 0)) % ROW]), POLE_Z + (0.07 if back else -0.05))
		var way := (top - foot).normalized()
		var side := way.cross(Vector3.BACK).normalized()
		b.tint = LIGHT if (k + (1 if back else 0)) % 2 == 0 else MID
		b.xf = Transform3D(Basis(side, way, side.cross(way)), foot)
		b.box(Vector3.ZERO, Vector3(0.15, foot.distance_to(top), 0.04), M.SAWN)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
	b.footprint = Vector2(1.5, 1.0)


## The long saw, leaned on the trestle while no one saws.
static func saw(b: G._B) -> void:
	var foot := Vector3(0.36, 0.02, TRESTLE.z + 0.26)
	var top := Vector3(0.22, 0.62, TRESTLE.z + 0.02)
	var way := (top - foot).normalized()
	var side := way.cross(Vector3.BACK).normalized()
	b.xf = Transform3D(Basis(side, way, side.cross(way)), foot)
	b.box(Vector3.ZERO, Vector3(0.1, foot.distance_to(top), 0.02), M.METAL)
	b.xf = Transform3D.IDENTITY
	b.tint = LIGHT
	b.beam(top - side * 0.12, top + side * 0.12, 0.032, 5, M.SAWN)
	b.tint = Color.WHITE
	b.footprint = Vector2(0.3, 0.3)


static func _log(b: G._B, a: Vector3, e: Vector3, r: float) -> void:
	b.beam(a, e, r, 7, M.LOGS_H, M.LOGS_H)
	var way := (e - a).normalized()
	b.tint = Color(0.72, 0.68, 0.68)
	b.beam(e - way * 0.01, e + way * 0.006, r * 0.98, 7, M.LOG_END, M.LOG_END)
	b.beam(a + way * 0.01, a - way * 0.006, r * 0.98, 7, M.LOG_END, M.LOG_END)
	b.tint = Color.WHITE


## A heap of logs of all sizes, slumped a little to the outside.
static func _heap(b: G._B, cx: float, out: float) -> void:
	b.begin_piece()
	for l: Array in [[-0.13, 0.15, 0.155], [0.2, 0.18, 0.185], [0.0, 0.43, 0.15], [0.24, 0.48, 0.11]]:
		var x: float = cx + l[0] * out
		var yaw := b.rng.randf_range(-0.045, 0.045)
		var tilt := b.rng.randf_range(-0.03, 0.03)
		_log(b, Vector3(x - yaw, l[1] - tilt, b.rng.randf_range(-0.5, -0.4)), Vector3(x + yaw, l[1] + tilt, b.rng.randf_range(0.26, 0.42)), l[2])
	b.end_piece()


## A crooked post, bent once on its way, with a fork at the top.
static func _crook(b: G._B, p: Vector3, top: Vector3, r: float) -> void:
	var mid := p.lerp(top, 0.55) + Vector3(b.rng.randf_range(-0.06, 0.06), 0, b.rng.randf_range(-0.05, 0.05))
	b.begin_piece()
	b.beam(p, mid, r * 1.15, 5, M.TIMBER)
	b.beam(mid - (top - mid).normalized() * 0.02, top, r, 5, M.TIMBER, M.LOG_END)
	b.beam(mid.lerp(top, 0.6), top + Vector3(0.1 * (1.0 if b.rng.randf() < 0.5 else -1.0), 0.07, 0.03), r * 0.7, 4, M.TIMBER, M.LOG_END)
	b.end_piece()


## The roof: single rough boards from the back down to the front. It sags in
## the middle, and no two boards end alike. Each overlaps the next, every other
## one lying on top of its neighbours (level with them they flicker).
static func _rough_roof(b: G._B) -> void:
	const X0 := -0.94
	const X1 := 0.94
	var x := X0
	var k := 0
	b.begin_piece()
	while x < X1 - 0.05:
		var w := b.rng.randf_range(0.17, 0.27)
		var t := (x + w * 0.5 - X0) / (X1 - X0)
		var dip := -0.07 * sin(PI * t) - 0.05 * (t - 0.5) + (0.022 if k % 2 == 0 else 0.0)
		var a := Vector3(x + w * 0.5 + b.rng.randf_range(-0.03, 0.03), 0.98 + dip * 1.2, -0.56 + b.rng.randf_range(-0.09, 0.06))
		var e := Vector3(x + w * 0.5 + b.rng.randf_range(-0.03, 0.03), 0.75 + dip, 0.26 + b.rng.randf_range(-0.07, 0.14))
		var way := (e - a).normalized()
		var side := Vector3(1, b.rng.randf_range(-0.05, 0.05), 0).normalized()
		var up := way.cross(side).normalized()
		var g := b.rng.randf_range(0.82, 1.0)
		b.tint = Color(g, g, g)
		b.xf = Transform3D(Basis(side, up, side.cross(up)), (a + e) * 0.5)
		b.box(Vector3.ZERO, Vector3(w + 0.05, 0.035, a.distance_to(e)), M.PLANKS)
		x += w
		k += 1
	b.xf = Transform3D.IDENTITY
	b.end_piece()
	b.tint = Color.WHITE
