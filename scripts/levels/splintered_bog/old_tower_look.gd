extends RefCounted
## How the Watchtower's old tower looks: its stone (shaders/old_tower.gdshader)
## and, in the buildings' kit, its wood, roofs and iron. All in metres round
## the tower's own foot, y up, +Z to the camera, +X to the right.

const G := preload("res://scripts/core/village/building_gen.gd")
const SHADER := preload("res://shaders/old_tower.gdshader")
const M := G.Mat
const UNIT := 9.8 / 6.0 * 1.1 # (the kit's model units)
const K := 1.0 / UNIT
enum { WALL, DRESSED, HOLLOW, FLAGS }
## How dark the side away from the light is laid on.
const TURNED := 0.30

var rng := RandomNumberGenerator.new()
## What the game needs of it: where men stand [x, z], the height of their
## deck, the fire's place and size.
var stands: Array[Vector2] = [Vector2(-1.35, 1.6), Vector2(1.35, 1.6), Vector2(-0.1, 1.6)]
var deck := 8.0
var fire := Vector3(0, 9, 0)
var fire_size := 1.0
## Its door (before the steps, then in it) and the side hall's chimney top.
var door := [Vector3(0.1, 0, 4.15), Vector3(0.1, 0.12, 2.95)]
var chimney := Vector3(3.7, 4.3, -1.5)
var params := {}
var b := G._B.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()


## The whole tower as one node; `wood`: the buildings' material.
static func make(wood: Material) -> Array:
	var l := new()
	l.rng.seed = 7
	l.b.rng.seed = 7
	l._build()
	l._lived()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for k: String in l.params:
		m.set_shader_parameter(k, l.params[k])
	var node := MeshInstance3D.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = l._v
	a[Mesh.ARRAY_NORMAL] = l._n
	a[Mesh.ARRAY_TEX_UV] = l._uv
	a[Mesh.ARRAY_TEX_UV2] = l._uv2
	a[Mesh.ARRAY_COLOR] = l._c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	node.mesh = mesh
	node.material_override = m
	var part := MeshInstance3D.new()
	part.name = "Wood"
	part.mesh = l.b.commit(wood)
	if part.mesh:
		part.material_override = wood
		part.scale = Vector3.ONE * UNIT
		node.add_child(part)
	return [node, l]


# ---------------------------------------------------------------------------
# Stone
# ---------------------------------------------------------------------------

static func dir(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## Lighter to the right and the front, darker to the left.
static func turned(n: Vector3) -> float:
	return 0.60 - TURNED * clampf(0.40 - n.x * 0.85 - n.z * 0.10, 0.0, 1.0)


## One face, corners in order round it; normals, shades and hang per corner.
func face(p: Array, uv: Array, n: Array, kind: int, shade: Array, hang: Array, seed_ := -1.0) -> void:
	if seed_ < 0.0:
		seed_ = rng.randf()
	var across := Vector3.ZERO # (a corner may fall on another)
	for i in range(1, p.size() - 1):
		across += (p[i] - p[0] as Vector3).cross(p[i + 1] - p[0])
	var flip := across.dot(n[0]) > 0.0
	for i in range(1, p.size() - 1):
		for k: int in ([0, i + 1, i] if flip else [0, i, i + 1]):
			_v.append(p[k])
			_n.append(n[k])
			_uv.append(uv[k])
			_uv2.append(Vector2(hang[k], p[k].y))
			_c.append(Color(seed_, clampf(shade[k], 0.0, 1.0), 0.0, (kind + 0.5) / 8.0))


## A cut block: the middle of its foot, its size, turned by yaw (0: its broad
## side to the camera).
func block(at: Vector3, size: Vector3, yaw := 0.0, kind := DRESSED, level := 1.0, tilt := Vector2.ZERO) -> void:
	var bs := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(tilt.x, 0, tilt.y))
	var seed_ := rng.randf()
	var h := size * 0.5
	for it: Array in [[Vector3.BACK, Vector3.RIGHT, h.z, h.x], [Vector3.FORWARD, Vector3.LEFT, h.z, h.x],
			[Vector3.RIGHT, Vector3.FORWARD, h.x, h.z], [Vector3.LEFT, Vector3.BACK, h.x, h.z]]:
		var n: Vector3 = it[0]
		var u: Vector3 = it[1]
		var w: float = it[3]
		var o: Vector3 = n * float(it[2])
		var out := (bs * n).normalized()
		var s := turned(out) * level
		face([at + bs * (o - u * w), at + bs * (o + u * w), at + bs * (o + u * w + Vector3.UP * size.y), at + bs * (o - u * w + Vector3.UP * size.y)],
			[Vector2(0, 0), Vector2(w * 2, 0), Vector2(w * 2, size.y), Vector2(0, size.y)], [out, out, out, out], kind,
			[s, s, s, s], [9.0, 9.0, 9.0, 9.0], seed_)
	var p := []
	for k: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		p.append(at + bs * Vector3(k.x * h.x, size.y, k.y * h.z))
	var up := bs * Vector3.UP
	var g := 0.43 * level
	face(p, p.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.z)), [up, up, up, up], FLAGS if kind != HOLLOW else HOLLOW,
		[g, g, g, g], [9.0, 9.0, 9.0, 9.0], seed_)


## Stones that came down, at its foot.
func rubble(a0: float, a1: float, n: int, r := Vector2(2.2, 3.4)) -> void:
	for i in n:
		var a := rng.randf_range(a0, a1)
		var s := rng.randf_range(0.35, 0.75)
		block(dir(a) * rng.randf_range(r.x, r.y) + Vector3(0, -0.12, 0), Vector3(s * 1.4, s * 0.75, s), rng.randf() * TAU, DRESSED, 0.9,
			Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25)))


# ---------------------------------------------------------------------------
# Wood and iron (the buildings' kit, given metres)
# ---------------------------------------------------------------------------

func beam(a: Vector3, e: Vector3, r: float, mat := M.TIMBER, sides := 4) -> void:
	b.beam(a * K, e * K, r * K, sides, mat)


func plank_box(at: Vector3, size: Vector3, yaw := 0.0, mat := M.PLANKS) -> void:
	b.xf = Transform3D(Basis(Vector3.UP, yaw), at * K)
	b.box(Vector3.ZERO, size * K, mat)
	b.xf = Transform3D.IDENTITY


func quad(p: Array, mat: int) -> void:
	G._sheet_quad(b, p.map(func(q: Vector3) -> Vector3: return q * K), mat)


# ---------------------------------------------------------------------------
# The tower
# ---------------------------------------------------------------------------

## A tall square tower of pale rubble, a dark timber gallery under a slate
## roof, a balcony over the door (_lived has the rest).
func _build() -> void:
	params = {"stone": Color(0.60, 0.58, 0.53), "stone_dark": Color(0.42, 0.41, 0.39), "plain": 0.78, "joint": 0.74, "course": Vector2(13, 5), "mossy": 0.2}
	var half := func(y: float) -> float: return lerpf(1.82, 1.55, clampf(y / 7.6, 0.0, 1.0))
	for k in 4:
		var o := Basis(Vector3.UP, PI * 0.5 * k) * Vector3.BACK
		var u := Basis(Vector3.UP, PI * 0.5 * k) * Vector3.RIGHT
		for seg: Array in [[-0.6, 6.7, 1.0], [6.7, 7.6, 0.66]]:
			var lo: float = seg[0]
			var hi: float = seg[1]
			var h0: float = half.call(lo)
			var h1: float = half.call(hi)
			var s := (0.52 if k == 0 else (0.29 if k == 3 else 0.40)) * float(seg[2])
			face([o * h0 - u * h0 + Vector3.UP * lo, o * h0 + u * h0 + Vector3.UP * lo, o * h1 + u * h1 + Vector3.UP * hi, o * h1 - u * h1 + Vector3.UP * hi],
				[Vector2(k * 7.0 - h0, lo), Vector2(k * 7.0 + h0, lo), Vector2(k * 7.0 + h1, hi), Vector2(k * 7.0 - h1, hi)],
				[o, o, o, o], WALL, [s, s, s, s], [7.8 - lo, 7.8 - lo, 7.8 - hi, 7.8 - hi], 0.3 + k * 0.1)
	var on := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, 0, z) + Vector3.UP * y
	# Windows, the balcony.
	for x: float in [-0.75, 0.05, 0.85]:
		plank_box(on.call(x, 5.75, 1.56), Vector3(0.30, 0.62, 0.3), 0.0, M.WINDOW)
		block(on.call(x, 6.37, 1.52), Vector3(0.46, 0.14, 0.34), 0.0, DRESSED, 1.15)
	for y: float in [2.4, 5.0]:
		block(Vector3(-1.62, 0, 0.1) + Vector3.UP * y, Vector3(0.3, 0.62, 0.3), 0.0, HOLLOW)
	plank_box(on.call(0.1, 3.3, 1.62), Vector3(0.7, 1.3, 0.3), 0.0, M.WINDOW)
	plank_box(on.call(0.1, 3.15, 2.05), Vector3(2.1, 0.14, 0.95))
	for x: float in [-0.9, 0.1, 1.1]:
		beam(on.call(x, 3.2, 2.48), on.call(x, 3.85, 2.48), 0.05)
		beam(on.call(x, 2.5, 1.65), on.call(x, 3.15, 2.4), 0.06)
	beam(on.call(-0.95, 3.82, 2.48), on.call(1.15, 3.82, 2.48), 0.055)
	beam(on.call(-0.95, 3.52, 2.48), on.call(1.15, 3.52, 2.48), 0.04)
	for x: float in [-0.85, 1.05]:
		beam(on.call(x, 3.2, 2.30), on.call(x, 4.65, 2.30), 0.06)
	b.tint = G.SLATE
	quad([on.call(-1.15, 4.62, 2.62), on.call(1.35, 4.62, 2.62), on.call(1.15, 5.35, 1.55), on.call(-0.95, 5.35, 1.55)], M.SHINGLES)
	b.tint = Color.WHITE
	# The timber gallery: joists, boarded parapet, posts and rails.
	const W := 2.12
	plank_box(Vector3(0, 7.5, 0), Vector3(W * 2, 0.16, W * 2))
	for k in 4:
		var q := Basis(Vector3.UP, PI * 0.5 * k)
		for i in 5:
			var x := lerpf(-W + 0.2, W - 0.2, i / 4.0)
			beam(q * Vector3(x, 0, 1.4) + Vector3.UP * 6.95, q * Vector3(x, 0, W) + Vector3.UP * 7.5, 0.07)
			beam(q * Vector3(x, 0, 1.3) + Vector3.UP * 7.46, q * Vector3(x, 0, W + 0.14) + Vector3.UP * 7.46, 0.08)
		var low := 0.95
		b.tint = Color(0.80, 0.74, 0.72)
		b.xf = Transform3D(q, Vector3.ZERO)
		b.box(Vector3(0, 7.62, W) * K, Vector3(W * 2, low, 0.10) * K, M.PLANKS)
		b.xf = Transform3D.IDENTITY
		b.tint = Color.WHITE
		beam(q * Vector3(-W - 0.08, 0, W + 0.04) + Vector3.UP * (7.62 + low), q * Vector3(W + 0.08, 0, W + 0.04) + Vector3.UP * (7.62 + low), 0.075)
		for i in ([0, 4] if k != 0 and k != 3 else [0, 2, 4]):
			beam(q * Vector3(lerpf(-W, W, i / 4.0), 0, W) + Vector3.UP * 7.6, q * Vector3(lerpf(-W, W, i / 4.0), 0, W) + Vector3.UP * 10.5, 0.075)
		beam(q * Vector3(-W, 0, W) + Vector3.UP * 10.4, q * Vector3(W, 0, W) + Vector3.UP * 10.4, 0.08)
	# The slate roof, hipped, its ridge across the view.
	b.tint = G.SLATE
	const E := 2.62
	var c := [Vector3(-E, 10.25, E), Vector3(E, 10.25, E), Vector3(E, 10.25, -E), Vector3(-E, 10.25, -E)].map(func(p: Vector3) -> Vector3: return p)
	var m := [Vector3(-1.55, 11.35, 1.35), Vector3(1.55, 11.35, 1.35), Vector3(1.55, 11.35, -1.35), Vector3(-1.55, 11.35, -1.35)].map(func(p: Vector3) -> Vector3: return p)
	var r0 := Vector3(-0.9, 12.6, 0)
	var r1 := Vector3(0.9, 12.6, 0)
	for k in 4:
		quad([c[k], c[(k + 1) % 4], m[(k + 1) % 4], m[k]], M.SHINGLES)
	quad([m[0], m[1], r1, r0], M.SHINGLES)
	quad([m[2], m[3], r0, r1], M.SHINGLES)
	b.tint = Color.WHITE
	for s: Array in [[m[1], m[2], r1], [m[3], m[0], r0]]:
		quad([s[0], s[1], s[2], s[2]], M.PLANKS)
	beam(r0 - Vector3(0.2, 0, 0), r1 + Vector3(0.2, 0, 0), 0.09)
	# The fire basket, out on an arm at the near corner.
	var arm := Vector3(W, 0, W)
	var tip := Vector3(W + 0.75, 0, W + 0.35)
	beam(arm + Vector3.UP * 8.6, tip + Vector3.UP * 8.75, 0.07, M.METAL)
	beam(arm + Vector3.UP * 7.8, tip + Vector3.UP * 8.7, 0.05, M.METAL)
	b.frustum((tip + Vector3.UP * 8.7) * K, 0.2 * K, 0.42 * K, 0.4 * K, 8, M.METAL)
	b.prism((tip + Vector3.UP * 9.0) * K, 0.36 * K, 0.05 * K, 8, M.DARK)
	fire = tip + Vector3.UP * 9.0
	fire_size = 0.8
	deck = 7.68
	rubble(2.2, 3.2, 4, Vector2(2.7, 3.6))


## Lived in: a battered foot, a porch with a real door, a lean-to hall on the
## right with a chimney, an open shed on the left, and what people leave about.
func _lived() -> void:
	for k in 4:
		var o := Basis(Vector3.UP, PI * 0.5 * k) * Vector3.BACK
		var u := Basis(Vector3.UP, PI * 0.5 * k) * Vector3.RIGHT
		var s := 0.53 if k == 0 else (0.30 if k == 3 else 0.41)
		face([o * 2.5 - u * 2.5 + Vector3.DOWN * 0.6, o * 2.5 + u * 2.5 + Vector3.DOWN * 0.6, o * 1.76 + u * 1.76 + Vector3.UP * 2.5, o * 1.76 - u * 1.76 + Vector3.UP * 2.5],
			[Vector2(k * 7.0 - 2.5, -0.6), Vector2(k * 7.0 + 2.5, -0.6), Vector2(k * 7.0 + 1.8, 2.5), Vector2(k * 7.0 - 1.8, 2.5)],
			[o, o, o, o], WALL, [s, s, s, s], [9.0, 9.0, 9.0, 9.0], 0.3 + k * 0.1)
	# The porch and its door.
	block(Vector3(0.1, -0.4, 2.2), Vector3(2.0, 2.55, 1.5), 0.0, WALL, 1.05)
	plank_box(Vector3(0.1, 0.12, 2.94), Vector3(1.05, 1.72, 0.14), 0.0, M.DOOR)
	for sx: float in [-0.5, 0.7]:
		block(Vector3(sx, 0.0, 2.92), Vector3(0.2, 1.9, 0.2), 0.0, DRESSED, 1.15)
	block(Vector3(0.1, 1.88, 2.94), Vector3(1.6, 0.22, 0.26), 0.0, DRESSED, 1.15)
	block(Vector3(0.1, -0.3, 3.2), Vector3(1.6, 0.42, 0.7), 0.0, DRESSED, 1.0)
	block(Vector3(0.1, -0.3, 3.6), Vector3(1.9, 0.30, 0.6), 0.0, DRESSED, 1.0)
	b.tint = G.SLATE
	quad([Vector3(-1.1, 2.05, 3.2), Vector3(-1.1, 2.05, 1.5), Vector3(0.1, 2.85, 1.5), Vector3(0.1, 2.85, 3.2)], M.SHINGLES)
	quad([Vector3(1.3, 2.05, 1.5), Vector3(1.3, 2.05, 3.2), Vector3(0.1, 2.85, 3.2), Vector3(0.1, 2.85, 1.5)], M.SHINGLES)
	b.tint = Color.WHITE
	quad([Vector3(-0.95, 2.1, 3.02), Vector3(1.15, 2.1, 3.02), Vector3(0.1, 2.8, 3.02), Vector3(0.1, 2.8, 3.02)], M.PLANKS)
	beam(Vector3(0.95, 1.75, 2.95), Vector3(0.95, 1.75, 3.35), 0.04, M.METAL)
	plank_box(Vector3(0.95, 1.42, 3.28), Vector3(0.2, 0.28, 0.2), 0.0, M.WINDOW)
	# The hall on the right.
	block(Vector3(3.15, -0.5, -0.35), Vector3(2.9, 2.75, 3.3), 0.0, WALL, 1.0)
	b.tint = G.SLATE
	quad([Vector3(4.95, 2.05, 1.65), Vector3(4.95, 2.05, -2.3), Vector3(1.6, 3.75, -2.3), Vector3(1.6, 3.75, 1.65)], M.SHINGLES)
	b.tint = Color.WHITE
	quad([Vector3(1.75, 2.2, 1.34), Vector3(4.6, 2.2, 1.34), Vector3(1.75, 3.62, 1.34), Vector3(1.75, 3.62, 1.34)], M.PLANKS)
	beam(Vector3(1.6, 3.72, 1.62), Vector3(4.98, 2.0, 1.62), 0.07)
	for wx: float in [2.7, 3.8]:
		plank_box(Vector3(wx, 0.95, 1.25), Vector3(0.45, 0.6, 0.2), 0.0, M.WINDOW)
		block(Vector3(wx, 1.55, 1.24), Vector3(0.7, 0.14, 0.2), 0.0, DRESSED, 1.15)
	plank_box(Vector3(4.56, 0.95, -0.2), Vector3(0.2, 0.6, 0.45), 0.0, M.WINDOW)
	block(Vector3(3.7, 1.8, -1.5), Vector3(0.6, 2.3, 0.6), 0.0, WALL, 1.0)
	block(Vector3(3.7, 4.1, -1.5), Vector3(0.76, 0.16, 0.76), 0.0, DRESSED, 1.1)
	# The open shed on the left: firewood, barrels.
	b.tint = Color(0.9, 0.86, 0.84)
	quad([Vector3(-4.1, 1.75, -1.9), Vector3(-4.1, 1.75, 1.6), Vector3(-1.6, 2.95, 1.6), Vector3(-1.6, 2.95, -1.9)], M.PLANKS)
	b.tint = Color.WHITE
	for z: float in [-1.7, 1.4]:
		beam(Vector3(-3.95, -0.3, z), Vector3(-3.95, 1.8, z), 0.08)
	beam(Vector3(-4.0, 1.72, -1.9), Vector3(-4.0, 1.72, 1.6), 0.07)
	G._log_pile(b, Vector3(-3.0, 0.0, -0.4) * K, Vector3.BACK, 1.6 * K, 0.13 * K, 4)
	G._barrel(b, Vector3(-2.9, 0.0, 1.0) * K, 0.3 * K, 0.75 * K)
	G._barrel(b, Vector3(1.75, 0.0, 2.75) * K, 0.3 * K, 0.75 * K)
	G._sack(b, Vector3(2.35, 0.0, 2.1) * K, 0.3 * K, 0.5 * K)
	G._sack(b, Vector3(2.8, 0.0, 1.9) * K, 0.26 * K, 0.42 * K)
	G._basket(b, Vector3(-1.3, 0.0, 2.95) * K, 0.26 * K, 0.35 * K, Color(0.75, 0.5, 0.3))
	# Washing on the gallery's rail, and blankets.
	for w: Array in [[-1.5, 0.75, 0.85, Color(0.86, 0.82, 0.74)], [0.75, 0.6, 0.7, Color(0.62, 0.30, 0.24)], [1.45, 0.45, 0.6, Color(0.80, 0.78, 0.70)]]:
		b.tint = w[3]
		quad([Vector3(w[0], 8.62 - w[2], 2.26), Vector3(w[0] + w[1], 8.60 - w[2], 2.26), Vector3(w[0] + w[1], 8.66, 2.22), Vector3(w[0], 8.66, 2.22)], M.CLOTH)
	b.tint = Color.WHITE
