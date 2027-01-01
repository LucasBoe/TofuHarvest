extends RefCounted
## The gatherers' hut (BuildingGen "gatherers", its recipe; picked by the user,
## 2026-12-31): a drying loft. A low log crib carries an open floor, where the
## harvest hangs on two poles under a reed roof, high in front and falling to
## the back. Wood and reed only, what it costs.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

const WIDE := 1.0
const DEEP := 0.86
## The loft's floor, and the front beam's height above ground.
const FLOOR := 0.44
const FRONT := 1.22
## Leaf, straw and berry: the bundles by turns.
const TINTS := [Color(0.8, 1.0, 0.5), Color(1.0, 0.95, 0.75), Color(1.0, 0.5, 0.32)]
const STUFF := [M.TURF, M.THATCH, M.CLOTH]


static func build(b: G._B) -> void:
	var zf := DEEP * 0.5
	# The build order is set by hand: crib, then floor and posts on it, roof, harvest.
	b.stage = 0
	G._walls(b, Vector3.ZERO, WIDE, DEEP, 0.0, FLOOR, M.LOGS_H)
	for x: float in [-WIDE * 0.5, WIDE * 0.5]: # the side logs' ends stick out at the corners
		for y: float in [0.1, 0.26, 0.4]:
			b.beam(Vector3(x, y, -zf - 0.08), Vector3(x, y, zf + 0.08), 0.035, 5, M.TIMBER, M.LOG_END)
	b.stage = 1
	b.box(Vector3(0, FLOOR, 0.04), Vector3(WIDE + 0.16, 0.04, DEEP + 0.2), M.PLANKS)
	b.stage = 2
	for x: float in [-WIDE * 0.5, WIDE * 0.5]:
		G._post(b, Vector3(x, FLOOR, zf), FRONT - FLOOR, 0.032, 0.008)
		G._post(b, Vector3(x, FLOOR, -zf), 0.36, 0.032, 0.008)
	b.stage = 3
	_roof(b, WIDE * 0.5 + 0.14, zf + 0.14, FRONT + 0.06, -zf - 0.2, FLOOR + 0.26, 0.09)
	b.stage = G.STAGE_DETAILS
	for row in 2:
		var y := FRONT - 0.12 - row * 0.3
		var z := zf + 0.09 - row * 0.05 # (out of the roof's shadow)
		b.beam(Vector3(-WIDE * 0.5, y, z), Vector3(WIDE * 0.5, y, z), 0.016, 4, M.TIMBER)
		for i in 5:
			var k := (i + row) % 3
			b.tint = TINTS[k]
			var l := b.rng.randf_range(0.12, 0.25) # (uneven, or they read as a checkerboard)
			var x := lerpf(-0.4, 0.4, i / 4.0) + (row - 0.5) * 0.08 + b.rng.randf_range(-0.02, 0.02)
			b.box(Vector3(x, y - 0.01 - l, z), Vector3(0.095, l, 0.06), STUFF[k])
	b.tint = Color.WHITE
	G._rect_on(b, Vector3(-0.18, 0.0, zf + 0.012), Vector3.RIGHT, Vector3.BACK, 0.24, 0.38, M.DOOR)
	G._ladder(b, Vector3(0.3, 0, zf + 0.34), Vector3(0.3, FLOOR + 0.1, zf + 0.12), 0.18)
	b.stage = -1
	b.footprint = Vector2(1.36, 1.86)


## A slab of reed, reaching `x` to each side, high in front (zf, yf) and falling to
## the back (zb, yb). (BuildingGen._lean only falls to the front.)
static func _roof(b: G._B, x: float, zf: float, yf: float, zb: float, yb: float, t: float) -> void:
	b.begin_piece()
	var dn := Vector3(0, -t, 0)
	var p := [Vector3(x, yb, zb), Vector3(-x, yb, zb), Vector3(-x, yf, zf), Vector3(x, yf, zf)]
	var l := x * 2.0
	var h := Vector2(zf - zb, yf - yb).length()
	var n := Vector3(0, zf - zb, yb - yf).normalized()
	var uv := [Vector2(0, 0), Vector2(l, 0), Vector2(l, h), Vector2(0, h)]
	b.quad(p, uv, n, Vector2(l, h), M.THATCH)
	b.quad([p[0] + dn, p[1] + dn, p[2] + dn, p[3] + dn], uv, -n, Vector2(l, h), M.THATCH)
	for e: Array in [[0, 1, Vector3.FORWARD], [2, 3, Vector3.BACK], [1, 2, Vector3.LEFT], [3, 0, Vector3.RIGHT]]:
		var q: Vector3 = p[e[0]]
		var r: Vector3 = p[e[1]]
		var k := q.distance_to(r)
		b.quad([q + dn, r + dn, r, q], [Vector2(0, 0), Vector2(k, 0), Vector2(k, t), Vector2(0, t)], e[2], Vector2(k, t), M.THATCH)
	b.end_piece()
