extends RefCounted
## The Last Watch's old stones, as meshes (last_watch.gd lays them out): the
## great stone with the hole and its light (a mesh of its own), standing
## stones, broken walls, fallen blocks. Map space: x, z metres, heights over
## the ground as the land gives it. Nothing quite straight or round, nothing
## twice the same.

enum Face { CUT, ROUGH, TURF, FLAT, PALE }

## The runes of the sign in the ground (last_watch_signs.gd), 5 x 7 texels each.
const GLYPHS := [
	"#...# #...# ##..# #.#.# #..## #...# #...#", "..#.. .###. #.#.# ..#.. ..#.. ..#.. ..#..",
	"#.... ##... #.#.. #..#. #.#.. ##... #....", "..#.. .#.#. #...# .#.#. ..#.. .#.#. #...#",
	"#.... #...# #..#. ###.. #.... #.... #....", "..#.. ..#.# ..##. ..#.. .##.. #.#.. ..#..",
	"#...# .#.#. ..#.. ..#.. ..#.. .#.#. #...#", "#..#. #.##. ##.#. #..#. #..#. #..#. #..#.",
	"..#.. .#.#. #...# #.#.# #...# .#.#. ..#..", "##... #.#.. #..#. #...# #..#. #.#.. ##...",
	"..#.. ..##. ..#.# ..##. ..#.. ..##. ..#.#", "#...# ##.## #.#.# #...# #...# #...# #...#",
]

var rng := RandomNumberGenerator.new()
## How overgrown with ivy what is made next is (0..1).
var ivy := 0.0
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _gv := PackedVector3Array()
var _guv := PackedVector2Array()


func stones() -> ArrayMesh:
	return _commit(_v, _n, _uv, _uv2, _c)


## The great stone's two broad faces again, a hair before them, for its light
## (UV: metres over its face, from the middle of its foot).
func lit() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _gv
	a[Mesh.ARRAY_TEX_UV] = _guv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _commit(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		c: PackedColorArray) -> ArrayMesh:
	if v.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---------------------------------------------------------------------------
# Shapes
# ---------------------------------------------------------------------------

## One face, its corners in order round it (p[0], p[1] along its foot).
## `top`: the height its moss hangs from, `foot`: the ground's.
func face(p: Array[Vector3], uv: Array[Vector2], out: Vector3, kind: int, seed_: float, top: float, foot: float,
		shade := 0.5) -> void:
	var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	var flip := n.dot(out) > 0.0
	if not flip:
		n = -n
	var col := Color(seed_, shade, ivy, (kind + 0.5) / 8.0)
	for i in range(1, p.size() - 1):
		for k: int in ([0, i + 1, i] if flip else [0, i, i + 1]):
			_v.append(p[k])
			_n.append(n)
			_uv.append(uv[k])
			_uv2.append(Vector2(top - p[k].y, p[k].y - foot))
			_c.append(col)


## A cut block or a stretch of wall: `l` long along `dir`, `t` thick, from
## `y0` to `y1`. `u0`: where along the wall it starts (its stones run on).
func block(mid: Vector2, dir: Vector2, l: float, t: float, y0: float, y1: float, foot: float, u0 := 0.0,
		top := Face.TURF, kind := Face.CUT, shade := 0.5, base := INF) -> void:
	if base == INF:
		base = y0
	var d := dir * l * 0.5
	var s := dir.orthogonal() * t * 0.5
	var q: Array[Vector2] = [mid - d + s, mid + d + s, mid + d - s, mid - d - s]
	var seed_ := rng.randf()
	var u := u0
	for i in 4:
		var a := q[i]
		var b := q[(i + 1) % 4]
		var w := a.distance_to(b)
		var m := (a + b) * 0.5 - mid
		# (The far side's stones run the same way: they go on in the next block.)
		var way := -1.0 if i == 2 else 1.0
		if i == 2:
			u = u0 + l
		face([Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)],
			[Vector2(u, y0 - base), Vector2(u + w * way, y0 - base), Vector2(u + w * way, y1 - base), Vector2(u, y1 - base)],
			Vector3(m.x, 0, m.y), kind, seed_, y1, foot, shade)
		u = u0 if i == 1 else u0 + 3.7
	face([Vector3(q[0].x, y1, q[0].y), Vector3(q[1].x, y1, q[1].y), Vector3(q[2].x, y1, q[2].y), Vector3(q[3].x, y1, q[3].y)],
		[q[0], q[1], q[2], q[3]], Vector3.UP, top, seed_, y1, foot, shade)


## A rough stone standing up: `w` wide along `dir`, `t` thick, `h` high,
## leaning by `lean`, its head broken off at a slant. Returns its broad faces'
## frames for runes: [middle of the foot, along, up, out] for each side.
func stone(at: Vector2, dir: Vector2, w: float, t: float, y: float, h: float, lean := Vector2.ZERO, sides := 6,
		taper := 0.72, kind := Face.ROUGH) -> Array:
	var seed_ := rng.randf()
	var rings: Array = []
	var s := dir.orthogonal()
	var levels := [-0.35, 0.0, h * 0.55, h * 0.93]
	var widths := [1.04, 1.0, lerpf(1.0, taper, 0.45), taper]
	var base: Array[Vector2] = []
	for i in sides:
		# A slab's outline: two broad faces, its ends cut to a point or two.
		var a := TAU * (i + 0.5) / sides
		var e := Vector2(clampf(cos(a) * 1.25, -1.0, 1.0), clampf(sin(a) * 1.45, -1.0, 1.0))
		base.append(Vector2(e.x * w * 0.5 * rng.randf_range(0.92, 1.05), e.y * t * 0.5 * rng.randf_range(0.94, 1.04)))
	var slant := rng.randf_range(-0.16, 0.16) * w
	for k in 4:
		var ring: Array[Vector3] = []
		var off: Vector2 = lean * maxf(levels[k], 0.0)
		for e in base:
			var p: Vector2 = at + off + dir * e.x * float(widths[k]) + s * e.y * float(widths[k])
			ring.append(Vector3(p.x, y + float(levels[k]) + (e.x / w * 2.0 * slant if k == 3 else 0.0), p.y))
		rings.append(ring)
	var top := y + h
	for k in 3:
		var u := 0.0
		for i in sides:
			var j := (i + 1) % sides
			var a: Vector3 = rings[k][i]
			var b: Vector3 = rings[k][j]
			var c: Vector3 = rings[k + 1][j]
			var d: Vector3 = rings[k + 1][i]
			var l := a.distance_to(b)
			var m := (a + b) * 0.5 - Vector3(at.x, 0, at.y)
			m.y = 0.0
			face([a, b, c, d], [Vector2(u, a.y - y), Vector2(u + l, b.y - y), Vector2(u + l, c.y - y), Vector2(u, d.y - y)],
				m, kind, seed_, top, y, 0.5)
			u += l
	var head := Vector3.ZERO
	for p: Vector3 in rings[3]:
		head += p / sides
	head += Vector3(rng.randf_range(-0.1, 0.1) * w, h * 0.07, rng.randf_range(-0.1, 0.1) * w)
	for i in sides:
		var a: Vector3 = rings[3][i]
		var b: Vector3 = rings[3][(i + 1) % sides]
		face([a, b, head], [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(head.x, head.z)], Vector3.UP, Face.FLAT, seed_, top, y, 0.62)
	var out: Array = []
	for side: float in [1.0, -1.0]:
		var o := s * side
		var up := Vector3(lean.x, 1.0, lean.y).normalized()
		out.append([Vector3(at.x, y, at.y) + Vector3(o.x, 0, o.y) * t * 0.5, Vector3(dir.x, 0, dir.y), up, Vector3(o.x, 0, o.y), t * (1.0 - taper) * 0.25])
	return out


## A cut block lying where it fell, tilted.
func fallen(at: Vector2, y: float, size: Vector3) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, rng.randf_range(-0.25, 0.25))
	box(Transform3D(b, Vector3(at.x, y + size.y * 0.28, at.y)), size, y)


## A block any way round (an arch's, a lintel): its middle at `xf`.
func box(xf: Transform3D, size: Vector3, foot: float, kind := Face.ROUGH) -> void:
	var b := xf.basis
	var c := xf.origin
	var seed_ := rng.randf()
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var w := Vector3.ZERO
			w[(ax + 2) % 3] = 1.0
			var p: Array[Vector3] = []
			var q: Array[Vector2] = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				p.append(c + b * ((n + u * k.x + w * k.y) * size * 0.5))
				q.append(Vector2(k.x * size[(ax + 1) % 3], k.y * size[(ax + 2) % 3]) * 0.5)
			var out := b * n
			if out.y > -0.6:
				face(p, q, out, Face.FLAT if out.y > 0.6 else kind, seed_, c.y + size.y, foot, 0.5)


## The great stone's outline (half its width, its height) and its hole's (round
## about its middle): split and broken, all corners.
const RIM := [Vector2(-0.92, -0.10), Vector2(-0.98, 0.07), Vector2(-0.80, 0.16), Vector2(-0.88, 0.38), Vector2(-0.70, 0.52), Vector2(-0.94, 0.66),
	Vector2(-0.90, 0.80), Vector2(-0.58, 0.87), Vector2(-0.50, 0.955), Vector2(-0.10, 0.93), Vector2(0.22, 1.0), Vector2(0.56, 0.93), Vector2(0.66, 0.84),
	Vector2(0.92, 0.78), Vector2(0.84, 0.60), Vector2(0.96, 0.42), Vector2(0.78, 0.30), Vector2(0.86, 0.12), Vector2(1.02, 0.05), Vector2(0.96, -0.10)]
const EYE := [Vector2(1.0, 0.22), Vector2(0.58, 0.78), Vector2(-0.10, 1.0), Vector2(-0.80, 0.62), Vector2(-0.92, -0.22), Vector2(-0.50, -0.90),
	Vector2(0.30, -1.0), Vector2(0.90, -0.50)]


## The tall stone with the hole: `w` wide along `dir`, `t` thick at the foot,
## `h` high. `hole`: [how high its middle, half its width, half its height].
func holed(at: Vector2, dir: Vector2, w: float, t: float, y: float, h: float, hole: Vector3) -> void:
	var seed_ := rng.randf()
	var s := dir.orthogonal()
	var mid := Vector2(0.0, hole.x)
	var around := PackedVector2Array(RIM.map(func(q: Vector2) -> Vector2: return Vector2(q.x * w * 0.5, q.y * h)))
	var gap := PackedVector2Array(EYE.map(func(q: Vector2) -> Vector2: return mid + Vector2(q.x * hole.y, q.y * hole.z)))
	# Both cut by the same rays from the hole's middle, one through each corner.
	var rays: Array[float] = []
	for q in around + gap:
		rays.append((q - mid).angle())
	rays.sort()
	var rim: Array[Vector2] = []
	var eye: Array[Vector2] = []
	for a in rays:
		rim.append(_along(mid, a, around))
		eye.append(_along(mid, a, gap))
	var put := func(q: Vector2, side: float) -> Vector3:
		var thick := t * 0.5 * lerpf(1.0, 0.42, clampf(q.y / h, 0.0, 1.0))
		var p := at + dir * q.x + s * side * thick
		return Vector3(p.x, y + q.y, p.y)
	var out := Vector3(s.x, 0.0, s.y)
	var top := y + h
	var n := rim.size()
	for i in n:
		var j := (i + 1) % n
		if rim[i].distance_to(rim[j]) < 0.01 and eye[i].distance_to(eye[j]) < 0.01:
			continue
		for side: float in [-1.0, 1.0]:
			# (Its edge broken back all round.)
			var ri := rim[i].move_toward(eye[i], 0.34)
			var rj := rim[j].move_toward(eye[j], 0.34)
			face([put.call(rim[i], side * 0.62), put.call(rim[j], side * 0.62), put.call(rj, side), put.call(ri, side)],
				[rim[i], rim[j], rj, ri], out * side, Face.PALE, seed_, top, y, 0.5)
			face([put.call(ri, side), put.call(rj, side), put.call(eye[j], side), put.call(eye[i], side)],
				[ri, rj, eye[j], eye[i]], out * side, Face.PALE, seed_, top, y, 0.5)
			var q: Array[Vector2] = [ri, rj, eye[j], eye[i]]
			for k: int in ([0, 1, 2, 0, 2, 3] if side < 0.0 else [0, 2, 1, 0, 3, 2]):
				_gv.append(put.call(q[k], side) + out * side * 0.03)
				_guv.append(q[k])
		var a := (rim[i] + rim[j]) * 0.5 - mid
		face([put.call(rim[i], 0.62), put.call(rim[j], 0.62), put.call(rim[j], -0.62), put.call(rim[i], -0.62)],
			[Vector2(0, rim[i].y), Vector2(0, rim[j].y), Vector2(t, rim[j].y), Vector2(t, rim[i].y)],
			Vector3(dir.x * a.x, a.y, dir.y * a.x), Face.PALE, seed_, top, y, 0.62)
		var b := mid - (eye[i] + eye[j]) * 0.5
		face([put.call(eye[i], 1.0), put.call(eye[j], 1.0), put.call(eye[j], -1.0), put.call(eye[i], -1.0)],
			[Vector2(0, eye[i].y), Vector2(0, eye[j].y), Vector2(t, eye[j].y), Vector2(t, eye[i].y)],
			Vector3(dir.x * b.x, b.y, dir.y * b.x), Face.PALE, seed_, top, y, 0.2)


static func _along(from: Vector2, angle: float, ring: PackedVector2Array) -> Vector2:
	var to := from + Vector2.from_angle(angle) * 50.0
	var best := from
	for i in ring.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(from, to, ring[i], ring[(i + 1) % ring.size()])
		if hit != null and from.distance_to(hit) > from.distance_to(best):
			best = hit
	return best


## What lights up on it, a texel each (R: the lines, G: their light on the
## stone beside them): once round the hole, and two lines side by side from
## there down its middle.
static func marks(w: float, h: float, hole: Vector3) -> ImageTexture:
	const T := CameraController.TEXEL
	var half := ceili(w * 0.6 / T)
	var tall := ceili(h / T)
	var img := Image.create(half * 2, tall, false, Image.FORMAT_RG8)
	var lines: Array = []
	var ring: Array[Vector2] = []
	for q: Vector2 in EYE:
		var e := Vector2(q.x * hole.y, q.y * hole.z)
		ring.append(Vector2(0.0, hole.x) + e + e.normalized() * 0.42)
	for i in ring.size():
		lines.append([ring[i], ring[(i + 1) % ring.size()]])
	var head := hole.x - hole.z - 0.95
	lines.append([Vector2(-0.31, head), Vector2(-0.27, head * 0.5)])
	lines.append([Vector2(-0.27, head * 0.5), Vector2(-0.33, 0.75)])
	lines.append([Vector2(0.27, head - 0.12), Vector2(0.31, head * 0.45)])
	lines.append([Vector2(0.31, head * 0.45), Vector2(0.28, 1.0)])
	const FAR := 7
	for l: Array in lines:
		var n := ceili((l[0] as Vector2).distance_to(l[1]) / (T * 0.5))
		for i in n + 1:
			var c := Vector2i(((l[0] as Vector2).lerp(l[1], float(i) / n) / T).floor()) + Vector2i(half, 0)
			for y in range(-FAR, FAR + 2):
				for x in range(-FAR, FAR + 2):
					var p := c + Vector2i(x, y)
					if p.x < 0 or p.y < 0 or p.x >= half * 2 or p.y >= tall:
						continue
					var was := img.get_pixelv(p)
					var on := x >= 0 and x < 2 and y >= 0 and y < 2
					var near := maxf(0.0, 1.0 - Vector2(x - 0.5, y - 0.5).length() / FAR)
					img.set_pixelv(p, Color(1.0 if on else was.r, maxf(was.g, near * near), 0.0))
	return ImageTexture.create_from_image(img)


## A broken wall from a to b, `t` thick: `tops` its height at even steps along
## it, torn in courses; `holes` through it: [middle (m from a), half width,
## sill, head] with round heads.
func wall(a: Vector2, b: Vector2, t: float, tops: Array, holes: Array, ground: Callable, course := 0.99) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / l
	var fine := 1 if holes.is_empty() else 3
	var n := maxi(1, roundi(l / 0.46)) * fine
	var foot := INF
	for i in n + 1:
		foot = minf(foot, float(ground.call(a.lerp(b, float(i) / n))))
	var base := foot - 0.4
	var step := 0.0
	for i in n:
		var x := l * (i + 0.5) / n
		var at := a + d * x
		var u := x / l * (tops.size() - 1)
		var k := mini(int(u), tops.size() - 2)
		if i % (2 * fine) == 0:
			step = rng.randf_range(-0.3, 0.3)
		var v := (floorf(float(i) / fine) + 0.5) * fine / n * (tops.size() - 1)
		k = mini(int(v), tops.size() - 2)
		var h := snappedf(lerpf(tops[k], tops[k + 1], v - k) + step, course * 0.5)
		if h < 0.3:
			continue
		var wide := l / n + 0.01
		var lo := base
		for o: Array in holes:
			var off := absf(x - float(o[0])) / float(o[1])
			if off >= 1.0:
				continue
			var head := float(o[3]) - float(o[1]) * (1.0 - sqrt(1.0 - off * off))
			if foot + float(o[2]) > lo + 0.1 and float(o[2]) > 0.0:
				block(at, d, wide, t, lo, foot + minf(float(o[2]), h), foot, x - wide * 0.5, Face.ROUGH, Face.CUT, 0.45, base)
			lo = foot + head
		if foot + h > lo + 0.2:
			block(at, d, wide, t, lo, foot + h, foot, x - wide * 0.5, Face.TURF, Face.CUT, 0.45, base)
			if lo > base: # (the underside of the arch)
				var e := d * wide * 0.5
				var s := d.orthogonal() * t * 0.5
				var q: Array[Vector2] = [at - e - s, at + e - s, at + e + s, at - e + s]
				face([Vector3(q[0].x, lo, q[0].y), Vector3(q[1].x, lo, q[1].y), Vector3(q[2].x, lo, q[2].y), Vector3(q[3].x, lo, q[3].y)],
					[q[0], q[1], q[2], q[3]], Vector3.DOWN, Face.FLAT, 0.5, lo, foot, 0.0)


## A clump of leaves, `r` wide and `h` high.
func clump(at: Vector3, r: float, h: float) -> void:
	var was := ivy
	ivy = 1.0
	var n := 7
	var rings: Array = []
	for k in 3:
		var ring: Array[Vector3] = []
		for i in n:
			var a := TAU * (i + 0.5 * k) / n
			var q: float = r * [0.8, 1.0, 0.62][k] * rng.randf_range(0.82, 1.14)
			ring.append(at + Vector3(cos(a) * q, h * [-0.1, 0.4, 0.82][k], sin(a) * q))
		rings.append(ring)
	var head := at + Vector3(0, h, 0)
	for k in 2:
		for i in n:
			var j := (i + 1) % n
			var m: Vector3 = (rings[k][i] + rings[k][j]) * 0.5 - at
			m.y = 0.0
			face([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]],
				[Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)], m + Vector3.UP * 0.4, Face.TURF, 0.5, at.y + h, at.y - 1.0, 0.5)
	for i in n:
		face([rings[2][i], rings[2][(i + 1) % n], head], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE], Vector3.UP, Face.TURF, 0.5, at.y + h, at.y - 1.0, 0.8)
	ivy = was
