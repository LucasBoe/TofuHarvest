extends RefCounted
## What stands on the pirates' island (pirate_island.gd), drawn into one
## builder (BuildingGen._B) in metres, each thing's base at y = 0 and its front
## toward +Z of the transform it is put at (put). The shipbuilders' yard is
## timber: ribbed hulls on slipways, sheerlegs, stacks. The pirates' own things
## are made from it - stakes, wreck wood, sailcloth. Rough, by hand: nothing
## quite straight, nothing twice the same.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Tints over the building material (vertex colours: 1 at most).
const TAR := Color(0.3, 0.28, 0.27)
const CHAR := Color(0.4, 0.36, 0.34)
const OLD := Color(0.8, 0.78, 0.76)
const FRESH := Color(1.0, 0.95, 0.88)
const SAIL := Color(0.23, 0.2, 0.2)
const RUST := Color(0.62, 0.2, 0.15)
const ROPE := Color(1.0, 0.92, 0.72)

var b := G._B.new()
var rng: RandomNumberGenerator


func _init(seed_: int) -> void:
	b.rng.seed = seed_
	rng = b.rng


## Everything drawn next stands at `at`, its front turned `yaw`.
func put(at: Vector3, yaw := 0.0) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), at)


func done() -> void:
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE


## Draws one of BuildingGen's own things (model units) `size` metres to the unit.
func model(size: float, draw: Callable) -> void:
	var keep := b.xf
	b.xf = keep * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	var i0 := b.uv.size()
	var d0 := b.duv.size()
	draw.call(b)
	for i in range(i0, b.uv.size()):
		b.uv[i] *= size
		b.uv2[i] *= size
	for i in range(d0, b.duv.size()):
		b.duv[i] *= size
		b.duv2[i] *= size
	b.xf = keep
	b.tint = Color.WHITE


func _r(a: float, e: float) -> float:
	return rng.randf_range(a, e)


# ---------------------------------------------------------------------------
# Hulls
# ---------------------------------------------------------------------------

## A point on a hull lying along X: `e` -1..1 stern to bow, `t` keel to rim.
static func hull_at(l: float, w: float, h: float, e: float, t: float, s: float) -> Vector3:
	var half := w * 0.5 * pow(maxf(1.0 - pow(absf(e), 2.4), 0.0), 0.75)
	var sheer := h * (1.0 + 0.42 * absf(e) * e * e)
	return Vector3(e * l * 0.5, sheer * t, s * half * (1.0 - pow(1.0 - t, 2.2)))


## A timber hull along X, its keel at y = 0. `strakes` boards up each side,
## those drawn for which `keep` (strake, segment, side) holds; `ribs` frames
## standing `proud` past the rim.
func hull(l: float, w: float, h: float, ribs: int, keep: Callable, proud := 1.06, skin := OLD, bone := FRESH) -> void:
	const STRAKES := 5
	const SEGS := 11
	b.tint = bone
	b.beam(Vector3(-l * 0.5, -0.03, 0), Vector3(l * 0.5, -0.03, 0), 0.12, 4, M.TIMBER)
	for s: float in [-1.0, 1.0]:
		var top := hull_at(l, w, h, s, 1.0, 1.0)
		var mid := hull_at(l, w, h, s, 0.5, 1.0) + Vector3(0.1 * s, 0, 0)
		b.beam(Vector3(l * 0.5 * s, -0.05, 0), mid, 0.11, 4, M.TIMBER)
		b.beam(mid, top + Vector3(0.42 * s, 0.55, 0), 0.1, 4, M.TIMBER, M.LOG_END)
	for i in ribs:
		var e := lerpf(-0.86, 0.86, float(i) / (ribs - 1)) + _r(-0.012, 0.012)
		for s: float in [-1.0, 1.0]:
			var end := proud * _r(0.93, 1.05)
			b.tint = bone * _r(0.86, 1.0)
			b.begin_piece()
			var prev := hull_at(l, w, h, e, 0.02, s)
			for k in range(1, 6):
				var p := hull_at(l, w, h, e, end * k / 5.0, s * 0.95)
				if end * k / 5.0 > 1.0:
					p = hull_at(l, w, h, e, 1.0, s * 0.95) + Vector3(0, h * (end * k / 5.0 - 1.0), 0)
				b.beam(prev, p, 0.065, 4, M.TIMBER, M.LOG_END)
				prev = p
			b.end_piece()
	for k in STRAKES:
		var t0 := float(k) / STRAKES
		var t1 := minf(float(k + 1) / STRAKES + 0.05, 1.0)
		for s: float in [-1.0, 1.0]:
			var tone := _r(0.82, 1.0)
			for j in SEGS:
				if not keep.call(k, j, s):
					continue
				var ea := -1.0 + 2.0 * j / SEGS
				var eb := -1.0 + 2.0 * (j + 1) / SEGS
				var lap := s * 0.03
				var q := [hull_at(l, w, h, ea, t0, s) + Vector3(0, 0, lap), hull_at(l, w, h, eb, t0, s) + Vector3(0, 0, lap),
					hull_at(l, w, h, eb, t1, s), hull_at(l, w, h, ea, t1, s)]
				var nn: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0])
				if nn.length_squared() < 1e-9:
					continue
				if nn.z * s < 0.0:
					nn = -nn
				nn = nn.normalized()
				var across := (q[0] as Vector3).distance_to(q[3])
				var u := [Vector2(0, q[0].x), Vector2(0, q[1].x), Vector2(across, q[2].x), Vector2(across, q[3].x)]
				b.tint = skin * tone
				b.quad(q, u, nn, Vector2(across, tone), M.BOARD)
				b.tint = skin * tone * 0.62
				b.quad(q, u, -nn, Vector2(across, tone), M.BOARD)
	b.tint = Color.WHITE


## Props under a hull standing on its slipway, and shores along its sides.
func cradle(l: float, w: float, h: float, tone := OLD) -> void:
	b.tint = tone
	for i in 4:
		var e := -0.6 + 0.4 * i
		for s: float in [-1.0, 1.0]:
			var on := hull_at(l, w, h, e, 0.62, s)
			b.beam(Vector3(on.x + _r(-0.2, 0.2), -0.75, on.z + s * _r(0.55, 0.9)), on, 0.065, 4, M.TIMBER, M.LOG_END)
	b.tint = Color.WHITE


## A slipway along X (down toward -X): two rails on sleepers. `ground`: height
## at a distance along it.
func slip(from: float, to: float, ground: Callable, broken := false) -> void:
	b.tint = OLD
	var x := from
	while x < to:
		if not (broken and rng.randf() < 0.22):
			var y: float = ground.call(x)
			b.xf = b.xf * Transform3D(Basis(Vector3.UP, _r(-0.06, 0.06)), Vector3.ZERO)
			b.beam(Vector3(x, y + 0.05, -_r(1.25, 1.6)), Vector3(x + _r(-0.08, 0.08), y + 0.05, _r(1.25, 1.6)), 0.11, 5, M.LOGS_H, M.LOG_END)
		x += _r(0.62, 0.82)
	for s: float in [-0.62, 0.62]:
		x = from
		while x < to - 0.2:
			var e := minf(x + 1.6, to)
			b.beam(Vector3(x, float(ground.call(x)) + 0.2, s), Vector3(e, float(ground.call(e)) + 0.2, s + _r(-0.04, 0.04)), 0.09, 4, M.TIMBER)
			x = e
	b.tint = Color.WHITE


# ---------------------------------------------------------------------------
# The pirates' hall: a big hull turned over on a wall of logs
# ---------------------------------------------------------------------------

## How far its door is out from its middle.
static func hall_front() -> float:
	return hull_at(10.4, 4.6 * 0.9, 1.9, -0.17, 1.0, 1.0).z


func hall(l := 10.4, w := 4.6) -> void:
	const WALL := 1.15
	var h := 1.9
	# Logs all round under the rim, open where the door is (front, a little left).
	var n := 74
	for i in n:
		var a := TAU * i / n
		var e := cos(a) * 0.93
		var p := hull_at(l, w * 0.9, h, e, 1.0, signf(sin(a)))
		if p.z > 0.2 and absf(p.x + 0.9) < 0.75:
			continue
		b.tint = OLD * _r(0.75, 1.0)
		b.beam(Vector3(p.x + _r(-0.04, 0.04), -0.3, p.z), Vector3(p.x, WALL + 0.25 + _r(-0.05, 0.1), p.z), 0.15, 5, M.LOGS_V, M.LOG_END)
	var keep := b.xf
	b.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, WALL + h, 0))
	hull(l, w, h, 7, func(_k: int, _j: int, _s: float) -> bool: return true, 1.02, Color(0.62, 0.58, 0.55), OLD)
	# Patched where the boards let the rain in: hides and reed, a pole over each.
	for q: Array in [[-0.45, 0.45, -1.0, M.HIDE], [0.28, 0.62, -1.0, M.THATCH], [0.62, 0.35, -1.0, M.HIDE], [-0.1, 0.32, 1.0, M.HIDE]]:
		var e: float = q[0]
		var s: float = q[2]
		var up := Vector3(0, -0.05, s * 0.06)
		var c := [hull_at(l, w, h, e - 0.09, q[1] + 0.3, s) + up, hull_at(l, w, h, e + 0.1, q[1] + 0.33, s) + up,
			hull_at(l, w, h, e + 0.09, q[1] - 0.12, s) + up, hull_at(l, w, h, e - 0.1, q[1] - 0.08, s) + up]
		b.tint = Color(0.72, 0.66, 0.6)
		G._sheet_quad(b, c, q[3])
	b.xf = keep
	# The door: a dark gap, sailcloth held up over it on two poles, shields.
	b.tint = Color.WHITE
	var zf := hull_at(l, w * 0.9, h, -0.17, 1.0, 1.0).z
	G._rect_on(b, Vector3(-0.9, 0, zf - 0.12), Vector3.RIGHT, Vector3.BACK, 1.45, WALL + 0.35, M.DARK)
	var a0 := Vector3(-2.0, 1.55, zf + 1.35)
	var a1 := Vector3(0.25, 1.45, zf + 1.5)
	for p: Vector3 in [a0, a1]:
		b.beam(Vector3(p.x, -0.2, p.z), p + Vector3(_r(-0.05, 0.05), 0.18, 0), 0.06, 4, M.TIMBER, M.LOG_END)
	b.tint = SAIL * 1.25
	G._sheet_quad(b, [a0, a1, Vector3(0.1, WALL + 0.95, zf - 0.1), Vector3(-1.9, WALL + 0.95, zf - 0.1)], M.CLOTH)
	for q: Array in [[0.9, RUST], [1.75, Color(0.85, 0.8, 0.7)], [2.6, RUST], [-2.75, Color(0.4, 0.36, 0.33)]]:
		var x: float = q[0]
		var z := hull_at(l, w * 0.9, h, x / (l * 0.5), 1.0, 1.0).z
		shield(Vector3(x, 0.78 + _r(-0.05, 0.05), z + 0.17), Vector3.BACK, 0.36, q[1])
	# Its old figurehead and stern post stick out at the ends as they were; a
	# pole with the band's rag at the bow end.
	b.tint = OLD
	b.beam(Vector3(l * 0.44, 0, 0.4), Vector3(l * 0.44 + 0.15, 5.4, 0.35), 0.075, 4, M.TIMBER, M.LOG_END)
	banner(Vector3(l * 0.44 + 0.14, 5.2, 0.35), 1.7, 1.0)
	b.tint = Color.WHITE


func shield(at: Vector3, out: Vector3, r: float, tint: Color) -> void:
	b.begin_piece()
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out).normalized()
	for i in 10:
		var d0 := side * cos(TAU * i / 10.0) + up * sin(TAU * i / 10.0)
		var d1 := side * cos(TAU * (i + 1) / 10.0) + up * sin(TAU * (i + 1) / 10.0)
		b.tint = tint * (1.0 if (i / 5) % 2 == 0 else 0.7)
		b.tri(at + out * 0.05, at + d0 * r, at + d1 * r, Vector2(r, r), Vector2(r, r) + Vector2(d0.x, d0.y) * r, Vector2(r, r) + Vector2(d1.x, d1.y) * r,
			out, Vector2(r * 2, r * 2), M.CLOTH)
	b.tint = Color.WHITE
	b.beam(at, at + out * 0.1, r * 0.24, 6, M.METAL)
	b.end_piece()


## A ragged dark rag flying from a pole's head at `at` toward +X, rust-red foot.
func banner(at: Vector3, l: float, h: float) -> void:
	var a0 := at
	var a1 := at - Vector3(0, h, 0)
	var n := 4
	for i in n:
		var t := float(i + 1) / n
		var sway := Vector3(0, -0.12 * t * t * l, sin(t * 4.2) * 0.16)
		var e0 := at + Vector3(l * t, -h * 0.12 * t, 0) + sway
		var e1 := at + Vector3(l * t * 0.94, -h * (1.0 - 0.32 * t), 0) + sway
		b.tint = (SAIL if i % 4 != 2 else RUST) * _r(0.9, 1.1)
		G._sheet_quad(b, [a1, e1, e0, a0], M.CLOTH)
		a0 = e0
		a1 = e1
	b.tint = Color.WHITE


# ---------------------------------------------------------------------------
# Tower, walls, cage
# ---------------------------------------------------------------------------

## The lookout: four splayed masts, a floor of ship's boards, a rail, a scrap of
## sail for a roof, a ladder up its left side. The floor is TOWER_Y up.
const TOWER_Y := 4.3
const TOWER_FIRE := Vector3(1.75, TOWER_Y + 1.15, 1.05)

func tower() -> void:
	var feet: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := Vector3(c.x * 1.55 + _r(-0.1, 0.1), -0.4, c.y * 1.5 + _r(-0.1, 0.1))
		var top := Vector3(c.x * 0.92, TOWER_Y + (1.9 if c.y < 0 else 1.45) + _r(-0.12, 0.12), c.y * 0.88)
		b.tint = OLD * _r(0.85, 1.0)
		b.beam(foot, top, 0.13, 5, M.TIMBER, M.LOG_END)
		feet.append(foot)
		feet.append(top)
	var at := func(i: int, y: float) -> Vector3:
		var f := feet[(i % 4) * 2]
		var t := feet[(i % 4) * 2 + 1]
		return f.lerp(t, (y - f.y) / (t.y - f.y))
	for i in 4:
		b.tint = OLD * _r(0.8, 1.0)
		b.beam(at.call(i, 0.5 + _r(0, 0.2)), at.call(i + 1, 2.3), 0.06, 4, M.TIMBER)
		b.beam(at.call(i, TOWER_Y - 0.1), at.call(i + 1, TOWER_Y - 0.1), 0.09, 4, M.TIMBER, M.LOG_END)
		b.beam(at.call(i, TOWER_Y + 0.75), at.call(i + 1, TOWER_Y + 0.7), 0.05, 4, M.TIMBER)
	var z := -1.35
	while z < 1.35:
		b.tint = OLD * _r(0.72, 1.0)
		b.box(Vector3(_r(-0.12, 0.12), TOWER_Y, z + 0.13), Vector3(2.9 + _r(-0.25, 0.3), 0.07, 0.25), M.PLANKS)
		z += 0.27
	# Boards nailed to the rail against arrows, on the water's sides.
	for x: float in [-0.75, -0.3, 0.5]:
		b.tint = Color(0.7, 0.62, 0.56) * _r(0.85, 1.1)
		b.box(Vector3(x, TOWER_Y + 0.12, 1.12), Vector3(0.36, 0.75 + _r(-0.1, 0.2), 0.05), M.PLANKS)
	b.tint = SAIL * 1.35
	G._sheet_quad(b, [feet[7] + Vector3(-0.35, -0.05, 0.4), feet[5] + Vector3(0.4, -0.1, 0.35), feet[3] + Vector3(0.35, 0.05, -0.25), feet[1] + Vector3(-0.3, 0.05, -0.25)], M.CLOTH)
	b.tint = OLD
	# A basket of fire on an arm out from the rail.
	b.beam(Vector3(0.9, TOWER_Y + 0.55, 0.85), TOWER_FIRE - Vector3(0, 0.3, 0), 0.05, 4, M.TIMBER)
	b.frustum(TOWER_FIRE - Vector3(0, 0.3, 0), 0.08, 0.19, 0.28, 6, M.METAL)
	_ladder(Vector3(-2.1, -0.2, 0.55), Vector3(-1.15, TOWER_Y + 0.25, 0.5))
	b.beam(feet[3], feet[3] + Vector3(0.05, 1.7, 0), 0.055, 4, M.TIMBER, M.LOG_END)
	banner(feet[3] + Vector3(0.05, 1.6, 0), 1.5, 0.85)


func _ladder(a: Vector3, e: Vector3) -> void:
	var side := Vector3(0, 0, 0.22)
	for s: float in [-1.0, 1.0]:
		b.beam(a + side * s, e + side * s, 0.045, 4, M.TIMBER)
	var n := int(a.distance_to(e) / 0.36)
	for i in range(1, n):
		var p := a.lerp(e, float(i) / n)
		b.beam(p - side * 1.15, p + side * 1.15, 0.035, 4, M.TIMBER)


## A run of wall along `line` (Vector3s on the ground, world), of the yard's own
## wood: hull boards, ribs, half a boat on end, shields. `out`: which side the
## enemy is on (+1: left of the line).
func wall(line: PackedVector3Array, out: float) -> void:
	done()
	for i in line.size() - 1:
		var a := line[i]
		var e := line[i + 1]
		var along := (e - a)
		along.y = 0.0
		var l := along.length()
		along /= l
		var n := along.cross(Vector3.UP) * out
		var x := 0.0
		while x < l:
			var at := a.lerp(e, x / l) + n * _r(-0.07, 0.07)
			x += _wreck(at, along, n, l - x)
	done()


func _stake(foot: Vector3, top: Vector3, r: float) -> void:
	var d := (top - foot).normalized()
	b.tint = OLD * _r(0.72, 1.05)
	b.begin_piece()
	b.beam(foot - d * 0.3, top, r, 5, M.LOGS_V)
	b.tint = Color(1.0, 0.92, 0.8) * _r(0.85, 1.0)
	b.beam(top - d * 0.02, top + d * r * 1.1, r * 0.72, 5, M.LOG_END)
	b.beam(top + d * r * 1.0, top + d * r * 2.1, r * 0.36, 4, M.LOG_END)
	b.end_piece()


## One piece of wreck wood in the wall; how far along it reaches.
func _wreck(at: Vector3, along: Vector3, n: Vector3, left: float) -> float:
	var roll := rng.randf()
	var yaw := atan2(-along.z, along.x)
	if roll < 0.16 and left > 1.5:
		# Half a boat stood on its end, its inside to us.
		b.xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5 + _r(-0.1, 0.1)), at + along * 0.62 + Vector3(0, 0.95, 0) - n * 0.2)
		var skin := Color(0.62, 0.56, 0.52) * _r(0.85, 1.1)
		if n.dot(Basis(Vector3.UP, yaw) * Vector3.BACK) > 0.0:
			b.xf = b.xf * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
		b.xf = b.xf * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
		hull(3.4, 1.25, 0.55, 4, func(_k: int, j: int, _s: float) -> bool: return j > 3, 1.0, skin, OLD)
		b.xf = Transform3D.IDENTITY
		return 1.3
	if roll < 0.34 and left > 1.3:
		# Hull boards laid along between two posts, a shield on them.
		var w := minf(_r(1.3, 1.9), left)
		for k in 2:
			_stake(at + along * (0.1 + (w - 0.2) * k), at + along * (0.1 + (w - 0.2) * k) + Vector3(0, _r(1.5, 2.0), 0), 0.12)
		var y := 0.0
		while y < 1.3:
			var bh := _r(0.24, 0.32)
			b.tint = Color(0.72, 0.65, 0.6) * _r(0.78, 1.15)
			b.xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _r(-0.05, 0.05)), at + along * w * 0.5 + n * 0.13 + Vector3(0, y, 0))
			b.box(Vector3.ZERO, Vector3(w + _r(-0.1, 0.35), bh, 0.07), M.PLANKS)
			y += bh - 0.02
		b.xf = Transform3D.IDENTITY
		if rng.randf() < 0.6:
			shield(at + along * w * 0.5 + n * 0.24 + Vector3(0, 0.85, 0), n, 0.36, RUST if rng.randf() < 0.6 else Color(0.8, 0.75, 0.66))
		return w
	if roll < 0.5:
		# A rib from a hull, curving outward.
		var p := at
		b.tint = OLD * _r(0.8, 1.05)
		b.begin_piece()
		for k in 5:
			var q := at + Vector3(0, 0.5 * (k + 1), 0) + n * (0.09 * k * k * 0.5)
			b.beam(p - (Vector3(0, 0.3, 0) if k == 0 else Vector3.ZERO), q, 0.1 - k * 0.008, 4, M.TIMBER, M.LOG_END)
			p = q
		b.end_piece()
		return 0.24
	if roll < 0.8:
		# Boards on end.
		var w := _r(0.24, 0.4)
		b.tint = Color(0.74, 0.67, 0.6) * _r(0.75, 1.15)
		b.xf = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _r(-0.09, 0.09)), at + along * w * 0.5 - Vector3(0, 0.2, 0))
		b.box(Vector3.ZERO, Vector3(w, _r(1.5, 2.3), 0.08), M.PLANKS)
		b.xf = Transform3D.IDENTITY
		return w * 0.95
	var r := _r(0.12, 0.17)
	_stake(at, at + Vector3(0, _r(1.6, 2.4), 0) + n * _r(0, 0.15), r)
	return r * 1.95


## Crossed spikes lying before a wall, 2 m of them along X.
func spikes() -> void:
	b.tint = OLD
	b.beam(Vector3(-1.05, 0.48, 0), Vector3(1.05, 0.5, _r(-0.1, 0.1)), 0.075, 4, M.TIMBER, M.LOG_END)
	for i in 6:
		var x := -0.9 + i * 0.36 + _r(-0.05, 0.05)
		var s := 1.0 if i % 2 == 0 else -1.0
		_stake(Vector3(x, 0.1, -0.5 * s), Vector3(x + _r(-0.1, 0.1), 0.95, 0.5 * s), 0.06)
	b.tint = Color.WHITE


## The cage: a floor raised off the mud, bars, a lid of poles.
func cage() -> void:
	const W := 2.5
	const D := 1.9
	const H := 1.55
	b.tint = OLD * 0.8
	b.box(Vector3(0, 0, 0), Vector3(W, 0.16, D), M.PLANKS)
	for i in 44:
		var u := float(i) / 44.0 * 2.0 * (W + D)
		var p := Vector2(-W * 0.5 + u, D * 0.5) if u < W else (Vector2(W * 0.5, D * 0.5 - (u - W)) if u < W + D
			else (Vector2(W * 0.5 - (u - W - D), -D * 0.5) if u < 2.0 * W + D else Vector2(-W * 0.5, -D * 0.5 + (u - 2.0 * W - D))))
		if i % 2 == 0:
			b.tint = OLD * _r(0.75, 1.0)
			b.beam(Vector3(p.x, 0, p.y), Vector3(p.x + _r(-0.04, 0.04), H + _r(0, 0.22), p.y), 0.05, 4, M.TIMBER, M.LOG_END)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.55, H - 0.08]:
			b.beam(Vector3(-W * 0.54, y, D * 0.5 * s), Vector3(W * 0.54, y + _r(-0.04, 0.04), D * 0.5 * s), 0.05, 4, M.TIMBER)
			b.beam(Vector3(W * 0.5 * s, y, -D * 0.56), Vector3(W * 0.5 * s, y, D * 0.56), 0.05, 4, M.TIMBER)
	for i in 6:
		var x := -W * 0.45 + i * W * 0.18
		b.beam(Vector3(x, H, -D * 0.58), Vector3(x + _r(-0.1, 0.1), H, D * 0.58), 0.05, 4, M.TIMBER, M.LOG_END)
	b.tint = Color.WHITE


# ---------------------------------------------------------------------------
# The yard
# ---------------------------------------------------------------------------

## The boat shed: long thatch on posts, open to the front; `down`: how much
## of its roof has come down (0 none .. 1).
func shed(l := 6.5, d := 3.4, down := 0.0, tone := OLD) -> void:
	const H := 1.9
	for i in 5:
		var x := lerpf(-l * 0.5, l * 0.5, i / 4.0)
		for s: float in [-1.0, 1.0]:
			b.tint = tone * _r(0.8, 1.0)
			var gone := x / l + 0.5 > 1.0 - down * 0.6
			b.beam(Vector3(x, -0.3, d * 0.5 * s), Vector3(x + _r(-0.05, 0.05), H * (_r(0.4, 1.0) if gone else 1.0), d * 0.5 * s), 0.1, 5, M.TIMBER, M.LOG_END)
	var x1 := lerpf(l * 0.5 + 0.35, -l * 0.02, down)
	var pitch := deg_to_rad(38.0)
	b.tint = Color(0.8, 0.78, 0.74) if tone != CHAR else CHAR
	var ry := G._gable(b, Vector3(0, H, 0), -l * 0.5 - 0.35, x1, d, pitch, 0.4, M.THATCH, M.THATCH, 0.16)
	b.tint = tone
	b.beam(Vector3(-l * 0.5 - 0.5, ry + 0.04, 0), Vector3(l * 0.5 * (1.0 if down < 0.1 else 0.72), ry + 0.02 - down * 0.3, 0), 0.09, 5, M.TIMBER, M.LOG_END)
	if down > 0.1:
		# Bare rafters, and the rest lying in the shed.
		for i in 5:
			var x := lerpf(x1 + 0.3, l * 0.46, i / 4.0)
			for s: float in [-1.0, 1.0]:
				if rng.randf() < 0.75:
					b.beam(Vector3(x, H - 0.1, d * 0.56 * s), Vector3(x + _r(-0.15, 0.15), ry - down * 0.25, 0), 0.055, 4, M.TIMBER)
		b.tint = Color(0.62, 0.6, 0.55) if tone != CHAR else CHAR
		G._sheet_quad(b, [Vector3(x1 + 0.2, 0.05, 1.7), Vector3(l * 0.5, 0.05, 1.5), Vector3(l * 0.46, 1.0, -0.6), Vector3(x1 + 0.1, 1.25, -0.5)], M.THATCH)
	# Bench along the back, tools still on it; aprons on their pegs.
	b.tint = tone
	b.box(Vector3(-l * 0.16, 0.7, -d * 0.36), Vector3(l * 0.5, 0.09, 0.55), M.PLANKS)
	for x: float in [-l * 0.38, l * 0.06]:
		b.beam(Vector3(x, 0, -d * 0.36), Vector3(x, 0.72, -d * 0.36), 0.08, 4, M.TIMBER)
	for i in 5:
		var x := -l * 0.42 + i * 0.72
		b.tint = [Color(0.66, 0.5, 0.36), Color(0.75, 0.66, 0.52), Color(0.55, 0.45, 0.36)][i % 3]
		G._sheet_quad(b, [Vector3(x - 0.17, 0.95, d * 0.5 + 0.14), Vector3(x + 0.17, 0.98, d * 0.5 + 0.14), Vector3(x + 0.09, 1.6, d * 0.5 + 0.06), Vector3(x - 0.09, 1.6, d * 0.5 + 0.06)], M.HIDE if i % 2 == 0 else M.CLOTH)
	b.tint = tone
	b.beam(Vector3(-l * 0.5, 1.62, d * 0.5), Vector3(l * 0.12, 1.62, d * 0.5), 0.05, 4, M.TIMBER)
	b.tint = Color.WHITE


## Sheerlegs over the slips: two masts, the boom, a winch behind. Three cut
## ropes hang from the boom, and nothing on them.
func crane(tone := OLD) -> void:
	var top := Vector3(0, 6.3, 1.2)
	b.tint = tone
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(1.35 * s, -0.3, -0.5), top + Vector3(0.14 * s, 0.35, 0.05), 0.13, 5, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.85, 2.35, 0.13), Vector3(0.88, 2.25, 0.13), 0.08, 4, M.TIMBER)
	var boom := Vector3(0.15, 4.6, 4.3)
	b.beam(Vector3(0, 2.4, 0.2), boom, 0.11, 5, M.TIMBER, M.LOG_END)
	b.tint = Color(0.5, 0.45, 0.4)
	b.beam(top, boom, 0.03, 3, M.TIMBER)
	b.beam(top, Vector3(0.1, 0.5, -3.4), 0.03, 3, M.TIMBER)
	b.beam(boom, boom - Vector3(0, 1.9, 0), 0.03, 3, M.TIMBER)
	b.beam(boom - Vector3(0, 1.9, 0), boom - Vector3(0.12, 2.15, 0), 0.06, 4, M.METAL)
	b.tint = ROPE * 0.85
	for t: float in [0.35, 0.55, 0.74]:
		var p := Vector3(0, 2.4, 0.2).lerp(boom, t)
		b.beam(p, p - Vector3(_r(-0.05, 0.05), _r(0.55, 0.95), 0), 0.035, 3, M.TIMBER)
	# The winch.
	b.tint = tone
	for x: float in [-0.6, 0.6]:
		b.beam(Vector3(x, -0.2, -2.6), Vector3(x, 0.95, -2.6), 0.1, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.8, 0.7, -2.6), Vector3(0.8, 0.7, -2.6), 0.17, 6, M.LOGS_H, M.LOG_END)
	for a: float in [0.4, 1.97]:
		b.beam(Vector3(0.72, 0.7, -2.6) - Vector3(0, sin(a), cos(a)) * 0.6, Vector3(0.72, 0.7, -2.6) + Vector3(0, sin(a), cos(a)) * 0.6, 0.045, 4, M.TIMBER)
	b.tint = Color.WHITE


## Trunks laid along X, `rows` high; `neat`: as the yard left them.
func stack(l := 3.6, rows := 3, tone := OLD, neat := true) -> void:
	for row in rows:
		var n := rows + 1 - row
		for i in n:
			if not neat and row > 0 and rng.randf() < 0.35:
				continue
			var z := (i - (n - 1) * 0.5) * 0.44 + _r(-0.03, 0.03)
			var turn := _r(-0.3, 0.3) if not neat and i == 0 else _r(-0.03, 0.03)
			b.tint = tone * _r(0.8, 1.05)
			b.beam(Vector3(-l * 0.5 + _r(-0.2, 0.2), 0.2 + row * 0.38, z - turn), Vector3(l * 0.5 + _r(-0.2, 0.2), 0.2 + row * 0.38, z + turn), 0.21, 6, M.LOGS_H, M.LOG_END)
	b.tint = Color.WHITE


## Sawn boards, piled criss-cross.
func boards(l := 3.0, tone := FRESH) -> void:
	for row in 4:
		for i in 4:
			if row == 3 and i > 1:
				continue
			b.tint = tone * _r(0.8, 1.0)
			var z := -0.5 + i * 0.32 + _r(-0.05, 0.05)
			b.box(Vector3(_r(-0.15, 0.15), 0.1 + row * 0.15, z), Vector3(l * _r(0.85, 1.0), 0.09, 0.28), M.PLANKS)
	b.tint = Color.WHITE


# ---------------------------------------------------------------------------
# Loot, camp, graves
# ---------------------------------------------------------------------------

## Taken off the lake's boats and thrown in a heap: crates, sacks, barrels, a
## reed bundle, all under half a sail.
func loot(n := 9) -> void:
	for i in n:
		var a := i * 2.4
		var p := Vector3(cos(a), 0, sin(a) * 0.7) * 0.42 * sqrt(i + 0.3)
		var kind := i % 3
		var keep := b.xf
		b.xf = keep * Transform3D(Basis(Vector3.UP, _r(0, 3.0)), p)
		if kind == 0:
			var s := _r(0.45, 0.68)
			b.tint = Color(0.92, 0.82, 0.68) * _r(0.8, 1.0)
			b.box(Vector3.ZERO, Vector3(s * 1.2, s, s), M.PLANKS)
			b.tint = Color.WHITE
			if i < 4:
				b.box(Vector3(0.05, s, 0), Vector3(s, s * 0.7, s * 0.8), M.PLANKS)
		elif kind == 1:
			model(1.8, func(q: G._B) -> void: G._sack(q, Vector3.ZERO, 0.15, 0.24))
			model(1.8, func(q: G._B) -> void: G._sack(q, Vector3(0.2, 0, 0.08), 0.13, 0.2))
		else:
			model(1.8, func(q: G._B) -> void: G._barrel(q, Vector3.ZERO, 0.14, 0.34))
		b.xf = keep
	b.tint = Color(0.72, 0.68, 0.6)
	G._sheet_quad(b, [Vector3(-1.5, 0.08, 0.55), Vector3(-0.1, 0.06, 0.95), Vector3(0.2, 1.02, -0.15), Vector3(-1.2, 0.95, -0.35)], M.CLOTH)
	b.tint = Color.WHITE


## Oars, spears and boathooks leaning on a rail.
func rack() -> void:
	b.tint = OLD
	for x: float in [-0.9, 0.9]:
		b.beam(Vector3(x, -0.1, 0), Vector3(x, 1.15, 0), 0.06, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-1.05, 1.0, 0), Vector3(1.05, 1.02, 0), 0.05, 4, M.TIMBER)
	for i in 7:
		var x := -0.8 + i * 0.27
		var top := Vector3(x + _r(-0.12, 0.12), _r(1.7, 2.1), -0.12)
		b.tint = OLD * _r(0.8, 1.1)
		b.beam(Vector3(x, 0, 0.42), top, 0.03, 4, M.TIMBER)
		if i % 3 == 0:
			b.box(top - Vector3(0, 0.1, 0), Vector3(0.17, 0.5, 0.04), M.PLANKS)
		else:
			b.beam(top, top + Vector3(0, 0.22, -0.02), 0.045, 4, M.METAL)
	b.tint = Color.WHITE


## A shelter out of a sail over a spar, bedrolls under it.
func shelter(tint := Color(0.5, 0.45, 0.4)) -> void:
	var y := 1.45
	b.tint = OLD
	for x: float in [-1.35, 1.35]:
		b.beam(Vector3(x, -0.2, 0.5), Vector3(x + _r(-0.08, 0.08), y + 0.15, 0.5), 0.06, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-1.6, y, 0.5), Vector3(1.6, y + 0.04, 0.5), 0.05, 4, M.TIMBER, M.LOG_END)
	b.tint = tint
	G._sheet_quad(b, [Vector3(-1.6, 0.03, -1.15), Vector3(-0.1, 0.05, -1.3), Vector3(-0.05, y - 0.1, 0.5), Vector3(-1.45, y + 0.03, 0.52)], M.CLOTH)
	b.tint = tint * 0.86
	G._sheet_quad(b, [Vector3(-0.1, 0.05, -1.3), Vector3(1.65, 0.03, -1.1), Vector3(1.45, y + 0.05, 0.52), Vector3(-0.05, y - 0.1, 0.5)], M.CLOTH)
	for x: float in [-0.65, 0.55]:
		model(1.8, func(q: G._B) -> void: G._bedroll(q, Vector3(x / 1.8, 0, 0.02), 0.1, x > 0))
	b.tint = Color.WHITE


## A stone ring, three seats of driftwood.
func hearth() -> void:
	for i in 9:
		var a := TAU * i / 9.0 + _r(-0.1, 0.1)
		b.tint = Color(0.8, 0.8, 0.8) * _r(0.7, 1.0)
		var keep := b.xf
		b.xf = keep * Transform3D(Basis(Vector3.UP, _r(0, 3)), Vector3(cos(a), -0.05, sin(a)) * 0.72)
		b.box(Vector3.ZERO, Vector3(0.32, 0.24, 0.26) * _r(0.8, 1.2), M.STONE)
		b.xf = keep
	for a: float in [0.5, 2.3, 4.1]:
		var c := Vector3(cos(a), 0, sin(a)) * 1.9
		var t := Vector3(-sin(a), 0, cos(a)) * 0.75
		b.tint = OLD * _r(0.8, 1.0)
		b.beam(c - t + Vector3(0, 0.2, 0), c + t + Vector3(0, 0.22, 0), 0.19, 6, M.LOGS_H, M.LOG_END)
	b.tint = Color.WHITE


## A low mound, an oar (or adze) stood at its head.
func grave(i: int) -> void:
	b.tint = Color(0.86, 0.78, 0.7)
	for k in 4:
		var z := -0.55 + k * 0.36
		b.frustum(Vector3(_r(-0.04, 0.04), -0.06, z), 0.42, 0.16, 0.24 + _r(-0.03, 0.03), 7, M.SOIL)
		b.prism(Vector3(0, 0.15, z), 0.16, 0.025, 7, M.SOIL)
	b.tint = OLD * _r(0.8, 1.0)
	var top := Vector3(_r(-0.12, 0.12), 1.25 if i % 2 == 0 else 0.75, -0.95)
	b.beam(Vector3(0, -0.2, -0.9), top, 0.035, 4, M.TIMBER)
	if i % 2 == 0:
		b.box(top - Vector3(0, 0.12, 0), Vector3(0.18, 0.5, 0.04), M.PLANKS)
	else:
		b.beam(top - Vector3(0.22, 0.02, 0), top + Vector3(0.18, 0.02, 0), 0.05, 4, M.METAL)
	b.tint = Color.WHITE


## A torch: a leaning pole, an iron basket. Its flame goes TORCH_Y up.
const TORCH_Y := 2.0

func torch() -> void:
	b.tint = OLD * 0.8
	b.beam(Vector3(0, -0.2, 0), Vector3(0, TORCH_Y - 0.25, 0), 0.05, 4, M.TIMBER)
	b.tint = Color.WHITE
	b.frustum(Vector3(0, TORCH_Y - 0.28, 0), 0.07, 0.17, 0.26, 6, M.METAL)


## A jetty along X from `x0` to `x1`, `w` wide, its boards `y` up (from y = 0:
## the water), on posts in the lake.
func jetty(x0: float, x1: float, w: float, y: float) -> void:
	var x := x0
	while x < x1:
		var pw := _r(0.24, 0.34)
		b.tint = Color(0.8, 0.74, 0.68) * _r(0.7, 1.0)
		if rng.randf() > 0.04:
			b.box(Vector3(x + pw * 0.5, y - 0.07, _r(-0.08, 0.08)), Vector3(pw - 0.03, 0.07, w + _r(-0.12, 0.2)), M.PLANKS)
		x += pw
	b.tint = OLD * 0.85
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(x0, y - 0.13, s * w * 0.42), Vector3(x1, y - 0.13, s * w * 0.42), 0.08, 4, M.TIMBER)
		x = x0 + 0.5
		while x < x1 + 0.1:
			var up := _r(0.35, 0.75) if rng.randf() < 0.55 else -0.02
			b.beam(Vector3(x, -1.6, s * (w * 0.5 + 0.06)), Vector3(x + _r(-0.06, 0.06), y + up, s * (w * 0.5 + 0.08)), 0.1, 5, M.TIMBER, M.LOG_END)
			x += _r(1.4, 1.9)
	b.tint = Color.WHITE


# ---------------------------------------------------------------------------
# Small things
# ---------------------------------------------------------------------------

## A small tarred boat pulled up the bank and turned over, its oars by it.
func skiff() -> void:
	var keep := b.xf
	b.xf = keep * Transform3D(Basis(Vector3.RIGHT, PI - 0.16), Vector3(0, 0.62, 0))
	hull(3.1, 1.15, 0.56, 5, func(_k: int, _j: int, _s: float) -> bool: return true, 0.98, TAR * 1.5, OLD)
	b.xf = keep
	b.tint = OLD
	for x: float in [-0.3, 0.1]:
		b.beam(Vector3(x - 1.1, 0.06, 0.85 + x * 0.3), Vector3(x + 1.0, 0.1, 0.95), 0.035, 4, M.TIMBER)
		b.box(Vector3(x + 1.1, 0.06, 0.95), Vector3(0.5, 0.05, 0.17), M.PLANKS)
	b.tint = Color.WHITE


## Fish split and hung to dry between two forked poles.
func fish() -> void:
	b.tint = OLD
	for x: float in [-1.0, 1.0]:
		b.beam(Vector3(x, -0.2, 0.1), Vector3(x + _r(-0.1, 0.1), 1.55, 0), 0.055, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-1.2, 1.42, 0), Vector3(1.2, 1.36, 0), 0.035, 4, M.TIMBER)
	for i in 7:
		if i == 4:
			continue
		var x := -0.85 + i * 0.28 + _r(-0.04, 0.04)
		var y := _r(0.5, 0.68)
		b.tint = Color(0.86, 0.76, 0.62) * _r(0.75, 1.0)
		G._sheet_quad(b, [Vector3(x - 0.03, 1.38 - y, 0.03), Vector3(x + 0.05, 1.38 - y, 0.0), Vector3(x + 0.1, 1.38, 0.02), Vector3(x - 0.09, 1.38, 0.0)], M.HIDE)
	b.tint = Color.WHITE


## By a landing beach: a pole with the band's rag, shields of men who came
## before nailed under it.
func mark() -> void:
	b.tint = OLD
	b.beam(Vector3(0, -0.3, 0), Vector3(0.12, 3.1, 0), 0.065, 4, M.TIMBER, M.LOG_END)
	banner(Vector3(0.12, 3.0, 0), 1.15, 0.8)
	shield(Vector3(0.05, 1.75, 0.07), Vector3.BACK, 0.3, Color(0.72, 0.7, 0.62))
	shield(Vector3(0.12, 1.16, 0.07), Vector3(0.2, 0, 1).normalized(), 0.27, RUST)
	b.tint = Color.WHITE


## A few goods set down to be loaded.
func cargo() -> void:
	b.tint = Color(0.9, 0.8, 0.66) * _r(0.75, 0.95)
	b.box(Vector3(-0.25, 0, 0), Vector3(0.6, 0.45, 0.5), M.PLANKS)
	b.tint = Color.WHITE
	model(1.8, func(q: G._B) -> void: G._barrel(q, Vector3(0.18, 0, 0.05), 0.13, 0.32))
	model(1.8, func(q: G._B) -> void: G._sack(q, Vector3(-0.02, 0, 0.22), 0.12, 0.18))


## A chopping block, an axe left in it, split wood round it.
func block() -> void:
	b.tint = OLD
	b.beam(Vector3(0, -0.1, 0), Vector3(0, 0.45, 0), 0.24, 7, M.LOGS_V, M.LOG_END)
	b.beam(Vector3(0.02, 0.5, 0), Vector3(0.5, 0.85, 0.1), 0.03, 4, M.TIMBER)
	b.box(Vector3(0.0, 0.42, 0), Vector3(0.2, 0.16, 0.05), M.METAL)
	for i in 9:
		var at := Vector3(_r(0.4, 1.2) * (1.0 if i % 3 else -1.0), 0.07, _r(-0.5, 0.6))
		var d := Vector3(_r(-1, 1), 0, _r(-1, 1)).normalized() * 0.22
		b.tint = FRESH * _r(0.75, 1.0)
		b.beam(at - d, at + d, 0.07, 4, M.TIMBER, M.LOG_END)
	b.tint = Color.WHITE


## What is left of trees cut for the walls.
func stumps() -> void:
	for q: Vector2 in [Vector2(0, 0), Vector2(1.7, 0.7), Vector2(-1.2, 1.5)]:
		b.tint = OLD * _r(0.85, 1.05)
		b.frustum(Vector3(q.x, -0.2, q.y), _r(0.3, 0.38), _r(0.2, 0.25), _r(0.45, 0.65), 7, M.LOGS_V)
	b.tint = Color.WHITE


## Three poles over a fire, a kettle hung from them.
func kettle() -> void:
	b.tint = OLD * 0.7
	for i in 3:
		var a := 0.5 + TAU * i / 3.0
		b.beam(Vector3(cos(a) * 0.85, -0.05, sin(a) * 0.85), Vector3(cos(a) * -0.08, 1.85, sin(a) * -0.08), 0.04, 4, M.TIMBER)
	b.beam(Vector3(0, 1.75, 0), Vector3(0, 1.1, 0), 0.015, 3, M.METAL)
	b.tint = Color(0.6, 0.6, 0.6)
	b.frustum(Vector3(0, 0.82, 0), 0.17, 0.24, 0.3, 7, M.METAL)
	b.tint = Color.WHITE


## A ship sunk in the shallows off the yard: ribs and a mast out of the water
## (y = 0).
func wreck() -> void:
	var keep := b.xf
	b.xf = keep * Transform3D(Basis(Vector3.RIGHT, 0.32) * Basis(Vector3.BACK, 0.1), Vector3(0, -0.85, 0))
	hull(7.4, 2.7, 1.6, 10, func(k: int, j: int, s: float) -> bool: return s > 0.0 and k > 2 and j < 6 and (j + k) % 4 != 0, 1.1, Color(0.62, 0.57, 0.52), OLD * 1.1)
	b.tint = OLD * 0.8
	b.beam(Vector3(0.6, 0, 0), Vector3(1.5, 4.0, -0.4), 0.1, 5, M.TIMBER, M.LOG_END)
	b.tint = Color.WHITE
	b.xf = keep


# ---------------------------------------------------------------------------
# The pirates' boats: what is put on a hull (BoatGen's war boat, its model
# units, bow toward +Z)
# ---------------------------------------------------------------------------

## Mast and dark sail, a fire basket at the bow (its fire at BASKET).
const BASKET := Vector3(0, 1.12, 2.2)

func rig() -> void:
	b.tint = OLD * 0.8
	b.beam(Vector3(0, 0.05, 0.25), Vector3(0.03, 3.3, 0.2), 0.05, 5, M.TIMBER, M.LOG_END)
	var y1 := 2.95
	b.beam(Vector3(-1.15, y1, 0.3), Vector3(1.18, y1 + 0.06, 0.28), 0.035, 4, M.TIMBER)
	var n := 6
	for i in n:
		var x0 := -1.05 + 2.1 * i / n
		var x1 := -1.05 + 2.1 * (i + 1) / n
		var bulge := func(x: float) -> float: return 0.3 + 0.34 * (1.0 - x * x * 0.7)
		var low := 1.15 + _r(-0.1, 0.12)
		b.tint = (RUST if i == 1 or i == 4 else SAIL) * _r(0.92, 1.1)
		G._sheet_quad(b, [Vector3(x0 * 0.94, low, bulge.call(x0) - 0.1), Vector3(x1 * 0.94, low + _r(-0.08, 0.08), bulge.call(x1) - 0.1), Vector3(x1, 2.1, bulge.call(x1)), Vector3(x0, 2.1, bulge.call(x0))], M.CLOTH)
		G._sheet_quad(b, [Vector3(x0, 2.1, bulge.call(x0)), Vector3(x1, 2.1, bulge.call(x1)), Vector3(x1, y1, 0.3), Vector3(x0, y1, 0.3)], M.CLOTH)
	b.tint = Color(0.5, 0.44, 0.36)
	for z: float in [-2.1, 2.1]:
		b.beam(Vector3(0.03, 3.2, 0.2), Vector3(0, 0.62, z), 0.014, 3, M.TIMBER)
	b.tint = OLD * 0.7
	b.beam(Vector3(0, 0.4, 1.95), BASKET - Vector3(0, 0.12, 0), 0.035, 4, M.TIMBER)
	b.tint = Color.WHITE
	b.frustum(BASKET - Vector3(0, 0.14, 0), 0.05, 0.12, 0.17, 6, M.METAL)
	b.tint = Color.WHITE
