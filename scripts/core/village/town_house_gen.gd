extends RefCounted
## The town house a hut is built up to (BuildingGen "town_house", its recipe;
## the user, 2026-12-27: "a proper town-house", "a little close to the current
## hut visually"): a big hut raised onto a ground floor of fieldstone - the
## hut's thick reed down to the stone, its crossed sticks, but its gables of
## clay in a timber frame ("they can become clay / mud as well"), as Aremol's
## walls, and a stone chimney. The door is in front (+Z), as a hut's.
##
## Its number is size * LOOKS + look. Looks 0-1 stand on the ground, 2-3 (a
## swamp's, as the huts on stilts) on a raised stone foundation. Size 0 stands on
## a hut's own ground, the bigger ones have a side wing where there is room
## for it (Village.house_plan).

const G := preload("res://scripts/core/village/building_gen.gd")
const T := preload("res://scripts/core/village/town_houses.gd")
const M := G.Mat

const LOOKS := 4
## Ground each size takes (world units, x and z).
const SIZES := [Vector2(2.25, 2.4), Vector2(3.0, 2.9), Vector2(3.6, 3.3)]
## World units to a model unit in the village (Village.SCALE at its cell size):
## Aremol's houses are drawn in world units, a village's buildings are not.
const UNIT := 1.1 * 9.8 / 6.0
## The stone floor's height (from the ground, or a swamp's foundation FOOT up); how
## far it stands out from the walls over it.
const STONE := 0.86
const FOOT := 0.42
const PROUD := 0.07


## How thick the reed is, how steep it lies (degrees).
const REED := 0.2
const PITCH := 62.0


static func build(b: G._B, number: int) -> void:
	var size: Vector2 = SIZES[clampi(number / LOOKS, 0, SIZES.size() - 1)]
	var look := number % LOOKS
	var raised := look >= 2
	var w := G._B.new() # (in world units, brought into b's at the end)
	w.rng.seed = hash("town_house/%d" % number)
	var wing := number >= LOOKS
	var side := 1.0 if look % 2 == 0 else -1.0
	var y0 := FOOT if raised else 0.0
	var hz := size.y * 0.5
	var wide: float = size.x * (0.66 if wing else 1.0) - PROUD * 2.0
	var mx: float = -side * (size.x - wide - PROUD * 2.0) * 0.5
	var main := Rect2(mx - wide * 0.5, -hz + PROUD, wide, size.y - PROUD * 2.0)
	var blocks: Array[Rect2] = [main]
	if wing:
		# Set back from the front, under a ridge across the main one's.
		var ww := size.x - PROUD * 2.0 - wide
		var x0 := main.end.x if side > 0.0 else main.position.x - ww
		blocks.append(Rect2(x0, main.position.y + 0.25, ww, main.size.y * 0.68))
	for i in blocks.size():
		var r := blocks[i]
		if raised:
			var f := r.grow(PROUD + 0.12)
			w.box(Vector3(f.get_center().x, -0.15, f.get_center().y), Vector3(f.size.x, y0 + 0.15, f.size.y), M.STONE)
		_ground_floor(w, r, y0, i == 0)
		_tent(w, r, y0 + STONE, i == 1)
	var mc := main.get_center()
	_chimney(w, Vector2(mc.x - side * wide * 0.2, mc.y - main.size.y * 0.2), y0 + STONE + 0.6, y0 + STONE + wide * 0.9 + 0.35)
	# The way up to the door.
	var front := main.end.y
	if raised:
		for k in 2:
			var h := y0 * (2 - k) / 3.0
			w.box(Vector3(mx, -0.1, front + PROUD + 0.12 + 0.13 + k * 0.24), Vector3(0.85, h + 0.1, 0.26), M.STONE)
	else:
		w.box(Vector3(mx, -0.05, front + PROUD + 0.14), Vector3(0.8, 0.13, 0.3), M.STONE)
	_into(w, b)
	b.footprint = size / UNIT


## Turns what is drawn along X (G._gable, G._horns) to stand on `r`, its ridge
## front to back, or `across`.
static func _turned(r: Rect2, y: float, across: bool) -> Transform3D:
	var c := r.get_center()
	return Transform3D(Basis.IDENTITY if across else Basis(Vector3.UP, -PI * 0.5), Vector3(c.x, y, c.y))


## A hut (BuildingGen._hut) as wide as `r`, its floor at `y`, ridge front to
## back or `across`: the reed down to the floor, both gables clay in a timber
## frame, two windows over each other in front.
static func _tent(w: G._B, r: Rect2, y: float, across: bool) -> void:
	var l := r.size.x if across else r.size.y
	var d := (r.size.y if across else r.size.x) - 0.1
	var p := deg_to_rad(PITCH)
	var over := 0.2
	var up := 0.08 + over * tan(p)
	w.xf = _turned(r, y, across)
	var x := l * 0.5 + 0.1
	var ridge := G._gable(w, Vector3(0, up, 0), -x, x, d, p, over, M.THATCH, M.THATCH, REED)
	for e: float in [-1.0, 1.0]:
		G._horns(w, Vector3(0, up, 0), (x + 0.03) * e, d, p, 0.2, 0.26, 0.055)
	var zo := d * 0.5 + over * 0.5
	var yt := ridge - REED / cos(p) - 0.03
	for s: float in [1.0, -1.0]:
		var gx := (l * 0.5 - 0.04) * s
		w.poly([Vector3(gx, 0, zo), Vector3(gx, 0, -zo), Vector3(gx, 0.03, -zo), Vector3(gx, yt, 0), Vector3(gx, 0.03, zo)],
			[Vector2(0, 0), Vector2(zo * 2.0, 0), Vector2(zo * 2.0, 0.03), Vector2(zo, yt), Vector2(0, 0.03)],
			Vector3(s, 0, 0), Vector2(zo * 2.0, yt), M.DAUB)
		# The frame: along the stone, up under the reed, across at mid height.
		w.tint = T.FRAME_TINT
		var fx := gx + 0.02 * s
		var up2 := yt * 0.46
		var half := zo * (1.0 - up2 / yt)
		w.beam(Vector3(fx, 0.05, -zo), Vector3(fx, 0.05, zo), 0.06, 4, M.TIMBER)
		w.beam(Vector3(fx, up2, -half), Vector3(fx, up2, half), 0.045, 4, M.TIMBER)
		for z: float in [-1.0, 1.0]:
			w.beam(Vector3(fx, 0.03, zo * z), Vector3(fx, yt, 0), 0.05, 4, M.TIMBER)
		w.tint = Color.WHITE
	w.xf = Transform3D.IDENTITY
	if across:
		return
	var wall := [Vector2(r.position.x, r.end.y - 0.03), Vector2(r.end.x, r.end.y - 0.03), r.size.x, Vector2(0, 1)]
	T._framed(w, wall, 0.5, y + yt * 0.23 - 0.15, 0.28, 0.3, M.WINDOW, true, true)
	T._framed(w, wall, 0.5, y + yt * 0.46 + 0.12, 0.24, 0.26, M.WINDOW, true, true)


static func _chimney(w: G._B, at: Vector2, foot: float, top: float) -> void:
	w.stage = G.STAGE_DETAILS # (it crowns the finished roof)
	w.box(Vector3(at.x, foot, at.y), Vector3(0.36, top - foot, 0.36), M.STONE)
	w.box(Vector3(at.x, top, at.y), Vector3(0.48, 0.1, 0.48), M.STONE)
	w.tint = Color(0.06, 0.06, 0.07)
	w.rect(Vector3(at.x - 0.12, top + 0.115, at.y + 0.12), Vector3.RIGHT, Vector3.FORWARD, 0.24, 0.24, Vector3.UP, M.BOARD)
	w.tint = Color.WHITE
	w.stage = -1


## The fieldstone ground floor under one block, from y0 up: a dark beam
## round its top where the timber begins, windows, and in the main block
## (`door`) the door in front.
static func _ground_floor(w: G._B, r: Rect2, y0: float, door: bool) -> void:
	var q := r.grow(PROUD)
	var c := q.get_center()
	var down := 0.12 if y0 == 0.0 else 0.0 # (into the ground)
	# (Four walls round a floor of boards, not a block: they are seen into
	# while the house goes up.)
	var t := 0.24
	w.box(Vector3(c.x, y0, c.y), Vector3(q.size.x - t, 0.05, q.size.y - t), M.PLANKS)
	for z: float in [q.position.y + t * 0.5, q.end.y - t * 0.5]:
		w.box(Vector3(c.x, y0 - down, z), Vector3(q.size.x, STONE + down, t), M.STONE)
	for x: float in [q.position.x + t * 0.5, q.end.x - t * 0.5]:
		w.box(Vector3(x, y0 - down, c.y), Vector3(t, STONE + down, q.size.y - t * 2.0), M.STONE)
	var walls := [[Vector2(q.position.x, q.end.y), q.end, q.size.x, Vector2(0, 1)],
		[q.end, Vector2(q.end.x, q.position.y), q.size.y, Vector2(1, 0)],
		[q.position, Vector2(q.position.x, q.end.y), q.size.y, Vector2(-1, 0)]]
	for wall: Array in walls:
		var front: bool = wall[3].y > 0.5
		if front and door:
			T._framed(w, wall, 0.5, y0, 0.48, 0.68, M.DOOR, false, true)
			if float(wall[2]) > 1.9:
				T._framed(w, wall, 0.2, y0 + 0.34, 0.24, 0.26, M.WINDOW, true, true)
		elif w.rng.randf() < 0.75:
			T._framed(w, wall, w.rng.randf_range(0.35, 0.65), y0 + 0.34, 0.24, 0.26, M.WINDOW, true, true)


## What `w` drew, in b's units: its texture coordinates too (the shader
## measures them by the model's scale).
static func _into(w: G._B, b: G._B) -> void:
	for i in w.v.size():
		b.v.append(w.v[i] / UNIT)
		b.uv.append(w.uv[i] / UNIT)
		b.uv2.append(w.uv2[i] / UNIT)
	b.n = w.n
	b.col = w.col
	b.st = w.st
	b.pc = w.pc
	b.piece = w.piece
