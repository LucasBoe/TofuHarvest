extends RefCounted
## What gives the Quarry, the Watchtower and the Refuge their look
## (three_places.gd): meshes in the buildings' kit (BuildingGen), in model
## units, base at y = 0, front toward +Z. Rough, by hand: nothing quite
## straight, nothing twice the same (`seed`).

const G := preload("res://scripts/core/village/building_gen.gd")
const THINGS := preload("res://scripts/levels/splintered_bog/neskons_things.gd")
const M := G.Mat
## Fresh stone against the weathered slate of the cliffs.
const FRESH := [Color(1.12, 1.2, 1.3), Color(1.0, 1.08, 1.18), Color(1.22, 1.27, 1.33), Color(0.9, 0.98, 1.1)]
## The stone of the tower's old yard wall, and its moss.
const OLD := [Color(0.88, 0.94, 1.02), Color(1.0, 1.04, 1.08), Color(0.78, 0.84, 0.94), Color(0.92, 0.94, 0.94)]
const MOSS := Color(0.62, 0.72, 0.42)
## How high one course of it is.
const COURSE := 0.19


static func make(kind: String, seed_: int) -> ArrayMesh:
	var b := G._B.new()
	b.rng.seed = seed_
	match kind:
		"crane": _crane(b)
		"scaffold": _scaffold(b)
		"blocks": _blocks(b)
		"sledge": _sledge(b)
		"tunnel": _tunnel(b)
		"tent": _tent(b)
		"tent_down": _tent_down(b)
		"tent_down_a": _down_askew(b)
		"tent_down_b": _down_frame(b)
		"tent_down_c": _down_flat(b)
		"tent_down_d": _down_caved(b)
		"tent_down_bd": _down_frame_caved(b)
		"lean_to": _lean_to(b)
		"bundle": _bundle(b)
		"cart": _cart(b)
		"cookfire": _cookfire(b)
		"stump": _stump(b)
		_: return THINGS.make(kind, seed_)
	return b.commit(G.material())


static func _stone(b: G._B, at: Vector3, yaw: float, size: Vector3, shades: Array) -> void:
	b.tint = shades[b.rng.randi() % shades.size()]
	b.xf = Transform3D(Basis.from_euler(Vector3(b.rng.randf_range(-0.02, 0.02), yaw, b.rng.randf_range(-0.02, 0.02))), at)
	b.box(Vector3.ZERO, size, M.STONE)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE


# ---------------------------------------------------------------------------
# The Quarry
# ---------------------------------------------------------------------------

## The cut in the rock wall: benches of fresh stone going up it in steps,
## highest in the middle, some blocks already out. `foot`: points along the
## wall's foot (world, left to right as the camera sees it), `out`: away from
## the wall at each. In metres (shaders/quarry_cut.gdshader).
static func cut(foot: PackedVector3Array, out: PackedVector3Array, rise: float, seed_: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := foot.size()
	const BENCHES := 4
	var h := rise / BENCHES
	for k in BENCHES:
		var i := [0, 0, 1, 2][k] as int
		var last := n - 1 - ([0, 1, 1, 3][k] as int)
		while i < last:
			var j := mini(i + r.randi_range(2, 4), last)
			if last - j == 1:
				j = last
			var mid := (i + j) * 0.5
			var s := absf(mid - (n - 1) * 0.5) / (n * 0.5)
			var deep := (0.5 + 2.2 * (1.0 - s * s)) * (1.0 - 0.28 * k) + r.randf_range(-0.22, 0.18)
			var tall := h * (0.45 if k > 0 and r.randf() < 0.22 else 1.0) # (half of it is out already)
			_cut_block(st, r, foot[i], foot[j], (out[i] + out[j]).normalized(), maxf(deep, 0.35), h * k - (0.3 if k == 0 else 0.0), h * k + tall)
			i = j
	return st.commit()


static func _cut_block(st: SurfaceTool, r: RandomNumberGenerator, a: Vector3, b: Vector3, out: Vector3, deep: float, y0: float, y1: float) -> void:
	var up := Vector3.UP
	var gap := (b - a).normalized() * 0.035
	var back := -out * 1.2
	var y := (a.y + b.y) * 0.5
	var l0 := Vector3(a.x, y, a.z) + gap
	var r0 := Vector3(b.x, y, b.z) - gap
	var f0 := l0 + out * (deep + r.randf_range(-0.05, 0.05))
	var f1 := r0 + out * (deep + r.randf_range(-0.05, 0.05))
	var tone := r.randf_range(0.82, 1.08)
	var face := Color(tone, tone, tone, 1.0)
	var top := Color(tone * 1.22, tone * 1.2, tone * 1.14, 0.0)
	var wide := f0.distance_to(f1)
	_face(st, [f0 + up * y0, f1 + up * y0, f1 + up * y1, f0 + up * y1], wide, y1 - y0, out, face)
	_face(st, [f1 + up * y0, r0 + back + up * y0, r0 + back + up * y1, f1 + up * y1], deep + 1.2, y1 - y0, gap.normalized(), face * Color(0.9, 0.9, 0.9))
	_face(st, [l0 + back + up * y0, f0 + up * y0, f0 + up * y1, l0 + back + up * y1], deep + 1.2, y1 - y0, -gap.normalized(), face * Color(0.9, 0.9, 0.9))
	_face(st, [f0 + up * y1, f1 + up * y1, r0 + back + up * y1, l0 + back + up * y1], wide, deep, up, top)


static func _face(st: SurfaceTool, q: Array, w: float, h: float, normal: Vector3, shade: Color) -> void:
	var uv := [Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2(0, 0)]
	var turned := ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).dot(normal) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]):
		st.set_normal(normal)
		st.set_color(shade)
		st.set_uv(uv[i])
		st.add_vertex(q[i])


## Shear legs over the yard, a block hanging on the rope, a winch at the foot.
static func _crane(b: G._B) -> void:
	var top := Vector3(0.0, 2.15, 0.5)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(0.42 * s, 0, -0.2), top + Vector3(0.05 * s, 0.12, 0.03), 0.045, 5, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.27, 0.78, 0.04), Vector3(0.28, 0.74, 0.04), 0.03, 4, M.TIMBER)
	b.beam(top, Vector3(0.1, 1.5, -1.0), 0.012, 3, M.DARK) # (the stay, to the rock)
	b.beam(top, Vector3(0.02, 0.98, 0.52), 0.012, 3, M.DARK)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(0.02, 0.98, 0.52), Vector3(0.02 + 0.17 * s, 0.78, 0.52), 0.01, 3, M.DARK)
	_stone(b, Vector3(0.02, 0.52, 0.52), 0.35, Vector3(0.44, 0.27, 0.3), FRESH)
	# The winch: a drum between two posts, its bars.
	for x: float in [0.62, 1.0]:
		b.beam(Vector3(x, 0, 0.1), Vector3(x, 0.42, 0.1), 0.03, 4, M.TIMBER)
	b.beam(Vector3(0.56, 0.33, 0.1), Vector3(1.08, 0.33, 0.1), 0.055, 6, M.LOGS_H, M.LOG_END)
	b.beam(Vector3(1.05, 0.12, 0.02), Vector3(1.05, 0.54, 0.18), 0.015, 4, M.TIMBER)
	b.beam(Vector3(0.8, 0.36, 0.1), top, 0.01, 3, M.DARK)


## Poles against the wall, two decks of boards, a ladder up to each.
static func _scaffold(b: G._B) -> void:
	var r := b.rng
	for x: float in [-0.72, 0.02, 0.74]:
		for z: float in [0.0, 0.42]:
			b.beam(Vector3(x, 0, z), Vector3(x + r.randf_range(-0.05, 0.05), 2.25 + r.randf_range(-0.12, 0.2), z - 0.04), 0.028, 4, M.TIMBER, M.LOG_END)
	for j in 2:
		var y := 0.95 + j * 0.85
		for z: float in [0.0, 0.42]:
			b.beam(Vector3(-0.84, y, z), Vector3(0.86, y + r.randf_range(-0.03, 0.03), z), 0.02, 4, M.TIMBER)
		for k in 3:
			b.xf = Transform3D(Basis(Vector3.UP, r.randf_range(-0.03, 0.03)), Vector3(r.randf_range(-0.06, 0.06) + (0.2 if j == 1 else 0.0), y + 0.02, 0.06 + k * 0.15))
			b.box(Vector3.ZERO, Vector3(1.66 - j * 0.4 + r.randf_range(-0.1, 0.1), 0.026, 0.14), M.PLANKS)
		b.xf = Transform3D.IDENTITY
	b.beam(Vector3(-0.7, 0.05, 0.44), Vector3(0.02, 0.93, 0.44), 0.016, 4, M.TIMBER)
	_ladder(b, Vector3(0.5, 0, 0.78), Vector3(0.46, 1.15, 0.46))
	_ladder(b, Vector3(-0.45, 0.98, 0.5), Vector3(-0.42, 2.05, 0.34))
	_stone(b, Vector3(-0.3, 0.98, 0.18), 0.2, Vector3(0.26, 0.17, 0.2), FRESH)


static func _ladder(b: G._B, foot: Vector3, top: Vector3) -> void:
	var side := Vector3(0.1, 0, 0)
	for s: float in [-1.0, 1.0]:
		b.beam(foot + side * s, top + side * s * 0.85, 0.014, 4, M.TIMBER)
	var rungs := int(foot.distance_to(top) / 0.13)
	for k in range(1, rungs):
		var p := foot.lerp(top, float(k) / rungs)
		b.beam(p - side * 1.15, p + side * 1.15, 0.01, 4, M.TIMBER)


## Cut blocks, stacked to be fetched.
static func _blocks(b: G._B) -> void:
	var r := b.rng
	var long := r.randi_range(2, 4)
	for y in 3:
		for i in long - y:
			_stone(b, Vector3((i - (long - y - 1) * 0.5) * 0.33 + r.randf_range(-0.02, 0.02), y * 0.19, r.randf_range(-0.03, 0.03)),
				r.randf_range(-0.12, 0.12), Vector3(0.31, 0.19, 0.24), FRESH)
	for i in 4: # (the chips)
		_stone(b, Vector3(r.randf_range(-0.8, 0.8), -0.02, r.randf_range(0.22, 0.55)), r.randf() * TAU, Vector3(0.12, 0.07, 0.09) * r.randf_range(0.6, 1.2), FRESH)


static func _sledge(b: G._B) -> void:
	for x: float in [-0.17, 0.17]:
		b.beam(Vector3(x, 0.05, -0.5), Vector3(x, 0.05, 0.42), 0.035, 5, M.TIMBER, M.LOG_END)
		b.beam(Vector3(x, 0.05, 0.42), Vector3(x, 0.17, 0.62), 0.03, 5, M.TIMBER)
	for z: float in [-0.36, -0.05, 0.28]:
		b.box(Vector3(0, 0.085, z), Vector3(0.46, 0.035, 0.11), M.PLANKS)
	_stone(b, Vector3(0.02, 0.12, -0.12), 0.1, Vector3(0.32, 0.2, 0.42), FRESH)
	b.beam(Vector3(0, 0.15, 0.6), Vector3(0.12, 0.01, 1.05), 0.009, 3, M.DARK)


## A tunnel mouth in the rock beside the cut (the Quarry's people sleep in
## the tunnels while they have no beds: quarry_steps.gd): a dark opening, low
## and rounded, propped with two posts and a lintel, rubble before it. Front
## toward +Z, against the wall.
static func _tunnel(b: G._B) -> void:
	var r := b.rng
	var w := 0.4
	var h := 0.62
	var p: Array = [Vector3(-w, 0.0, 0.0), Vector3(w, 0.0, 0.0)]
	for k in 9: # (the round top, right to left)
		var a := PI * k / 8.0
		p.append(Vector3(cos(a) * w * (1.0 + r.randf_range(-0.04, 0.04)), h + sin(a) * w * 0.7 + r.randf_range(-0.02, 0.02), 0.0))
	var u: Array = p.map(func(v: Vector3) -> Vector2: return Vector2(v.x + w, v.y))
	b.poly(p, u, Vector3.BACK, Vector2(w * 2.0, h + w), M.DARK)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(s * (w - 0.02), -0.02, 0.05), Vector3(s * (w - 0.05) + r.randf_range(-0.02, 0.02), h + 0.12, 0.05), 0.035, 5, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-w - 0.08, h + 0.12, 0.07), Vector3(w + 0.08, h + 0.15, 0.07), 0.04, 5, M.LOGS_H, M.LOG_END)
	for i in 5:
		_stone(b, Vector3(r.randf_range(-0.6, 0.6), -0.03, r.randf_range(0.12, 0.45)), r.randf() * TAU,
			Vector3(0.14, 0.08, 0.11) * r.randf_range(0.6, 1.3), FRESH)


# ---------------------------------------------------------------------------
# The Watchtower
# ---------------------------------------------------------------------------

## A stump of the old yard wall round the tower: three to five courses.
static func _stump(b: G._B) -> void:
	var r := b.rng
	for i in 7:
		var high := clampi(roundi(4.2 - absf(i - 2.4) * 0.9 + r.randf_range(-0.6, 0.6)), 1, 5)
		for y in high:
			_stone(b, Vector3((i - 3) * 0.34 + (0.17 if y % 2 else 0.0) + r.randf_range(-0.02, 0.02), y * COURSE - 0.06, r.randf_range(-0.03, 0.03)),
				r.randf_range(-0.05, 0.05), Vector3(0.335, COURSE * 0.98, 0.34), OLD if r.randf() > 0.2 else [MOSS])


# ---------------------------------------------------------------------------
# The Refuge
# ---------------------------------------------------------------------------

## A tent of hides and patched cloth over a ridge pole, its front open.
static func _tent(b: G._B) -> void:
	var r := b.rng
	var w := r.randf_range(0.42, 0.52)
	var h := r.randf_range(0.66, 0.8)
	var l := r.randf_range(0.55, 0.68)
	var shades := [Color(0.86, 0.8, 0.68), Color(0.7, 0.68, 0.6), Color(0.78, 0.66, 0.52), Color(0.66, 0.7, 0.68)]
	for z: float in [-l, l]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(w * s * 1.05, 0, z), Vector3(-0.07 * s, h + 0.1, z), 0.017, 4, M.TIMBER)
	b.beam(Vector3(0, h, -l - 0.1), Vector3(0.02, h - 0.02, l + 0.14), 0.02, 4, M.TIMBER)
	for s: float in [-1.0, 1.0]:
		b.tint = shades[r.randi() % shades.size()]
		var sag := 0.05
		var cover: int = M.HIDE if r.randf() < 0.14 else M.CLOTH
		G._sheet_quad(b, [Vector3(w * s, 0.02, l * 0.98), Vector3(w * s * 1.06, 0.03, 0), Vector3(0.02 * s, h - sag, 0), Vector3(0.015 * s, h + 0.01, l)], cover)
		G._sheet_quad(b, [Vector3(w * s * 1.06, 0.03, 0), Vector3(w * s, 0.02, -l * 0.98), Vector3(0.015 * s, h + 0.01, -l), Vector3(0.02 * s, h - sag, 0)], cover)
		if r.randf() < 0.7: # (a patch)
			b.tint = shades[r.randi() % shades.size()] * 1.15
			var z := r.randf_range(-l * 0.5, l * 0.4)
			G._sheet_quad(b, [Vector3(w * s * 0.72 + 0.02 * s, h * 0.3, z + 0.15), Vector3(w * s * 0.72 + 0.02 * s, h * 0.3, z - 0.15),
				Vector3(w * s * 0.4 + 0.02 * s, h * 0.6, z - 0.14), Vector3(w * s * 0.4 + 0.02 * s, h * 0.6, z + 0.15)], M.CLOTH)
	b.tint = Color.WHITE
	G._sheet_quad(b, [Vector3(-w, 0.02, -l * 0.95), Vector3(w, 0.02, -l * 0.95), Vector3(0.01, h, -l * 0.95), Vector3(-0.01, h, -l * 0.95)], M.DARK)
	b.tint = Color(0.8, 0.74, 0.6) # (the bedding)
	b.box(Vector3(0.02, 0, 0.15), Vector3(0.36, 0.06, 0.9), M.CLOTH)
	b.tint = Color.WHITE


## A tent the beasts broke (hill_tents.gd) - ripped, still a tent (the user,
## 2026-12-21: "make it ripped tent"): the back frame up, the front one
## snapped and down, the ridge leaning to it; the cloth torn open in big
## rents, dark inside; a side's lower half hanging loose; tatters down from
## the ridge; the bedding and bundles thrown out.
static func _tent_down(b: G._B) -> void:
	var r := b.rng
	var w := r.randf_range(0.44, 0.52)
	var h := r.randf_range(0.66, 0.76)
	var l := r.randf_range(0.55, 0.66)
	var shades := [Color(0.86, 0.8, 0.68), Color(0.7, 0.68, 0.6), Color(0.78, 0.66, 0.52), Color(0.66, 0.7, 0.68)]
	var lean := r.randf_range(0.1, 0.18) # (the ridge's front end, off to the side)
	var ra := Vector3(0.0, h, -l - 0.1)
	var rb := Vector3(lean, h * 0.42, l + 0.12)
	var ridge := func(z: float) -> Vector3: return ra.lerp(rb, clampf((z - ra.z) / (rb.z - ra.z), 0.0, 1.0))
	# The back frame still up; the front one: one pole leaning in, one snapped.
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(w * s * 1.05, 0, -l), Vector3(-0.07 * s, h + 0.1, -l), 0.017, 4, M.TIMBER)
	b.beam(Vector3(w * 1.1, 0, l), rb + Vector3(0.03, 0.02, -0.02), 0.017, 4, M.TIMBER)
	var stub := Vector3(-w * 0.78, h * 0.3, l + 0.03)
	b.beam(Vector3(-w * 1.05, 0, l), stub, 0.017, 4, M.TIMBER)
	b.beam(stub + Vector3(0.02, -0.01, 0.0), stub + Vector3(0.09, 0.06, -0.03), 0.011, 3, M.TIMBER) # (splinters)
	b.beam(Vector3(-w * 1.35, 0.02, l + 0.35), Vector3(-w * 0.55, 0.03, l + 0.6), 0.016, 4, M.TIMBER) # (its top)
	b.beam(ra + Vector3(0, 0, -0.04), rb + Vector3(0.02, -0.02, 0.06), 0.02, 4, M.TIMBER)
	# The cloth, side by side in three strips along the ridge: some whole, some
	# torn away (dark inside), one half hanging loose.
	var zs := [-l, -l / 3.0 + r.randf_range(-0.05, 0.05), l / 3.0 + r.randf_range(-0.05, 0.05), l]
	# (Both sides torn wide: whichever faces the eye shows it open.)
	var plan := {-1.0: ["rent", "whole", "rent"], 1.0: ["half", "rent", "rent"]}
	for s: float in [-1.0, 1.0]:
		var cover: int = M.HIDE if r.randf() < 0.14 else M.CLOTH
		var tint: Color = shades[r.randi() % shades.size()]
		for i in 3:
			var z0: float = zs[i]
			var z1: float = zs[i + 1]
			var g0 := Vector3(w * s * (1.0 + 0.06 * i), 0.02, z0)
			var g1 := Vector3(w * s * (1.0 + 0.06 * (i + 1)), 0.03, z1)
			var t0: Vector3 = ridge.call(z0) + Vector3(0.02 * s, -0.02, 0)
			var t1: Vector3 = ridge.call(z1) + Vector3(0.02 * s, -0.02, 0)
			match plan[s][i]:
				"whole":
					b.tint = tint
					G._sheet_quad(b, [g1, g0, t0, t1], cover)
				"rent":
					# The hole: dark in the cloth's place, a little inside it.
					b.tint = Color.WHITE
					var inward := Vector3(-0.05 * s, 0, 0)
					G._sheet_quad(b, [g1 + inward, g0 + inward, t0 + inward, t1 + inward], M.DARK)
					# Ragged edges left on the frame: a strip under the ridge.
					b.tint = tint
					var m0 := t0.lerp(g0, r.randf_range(0.1, 0.2))
					var m1 := t1.lerp(g1, r.randf_range(0.06, 0.14))
					G._sheet_quad(b, [m1, m0, t0, t1], cover)
					# And tatters hanging from it, long, swung out a little.
					for k in 3:
						var at := m0.lerp(m1, 0.18 + 0.32 * k)
						var down := minf(r.randf_range(0.3, 0.5), at.y - 0.04)
						var out := Vector3(0.07 * s, 0, r.randf_range(-0.03, 0.03))
						G._sheet_quad(b, [at + Vector3(0, -down, -0.05) + out, at + Vector3(0, -down * 0.8, 0.05) + out,
							at + Vector3(0, 0, 0.06), at + Vector3(0, 0, -0.06)], cover)
				"half":
					# The top half still on; the bottom torn off at a slant and
					# hanging out from it, dark where it came away.
					b.tint = tint
					var m0 := t0.lerp(g0, 0.45)
					var m1 := t1.lerp(g1, 0.62)
					G._sheet_quad(b, [m1, m0, t0, t1], cover)
					b.tint = Color.WHITE
					var inward := Vector3(-0.05 * s, 0, 0)
					G._sheet_quad(b, [g1 + inward, g0 + inward, m0 + inward, m1 + inward], M.DARK)
					b.tint = tint * 1.08
					var out := Vector3(0.38 * s, 0, 0)
					G._sheet_quad(b, [m1 + out + Vector3(0, -m1.y + 0.04, 0.06), m0 + out * 0.8 + Vector3(0, -m0.y + 0.05, -0.04), m0, m1], cover)
	# The back's dark opening, as it was.
	b.tint = Color.WHITE
	G._sheet_quad(b, [Vector3(-w, 0.02, -l * 0.95), Vector3(w, 0.02, -l * 0.95), Vector3(0.01, h, -l * 0.95), Vector3(-0.01, h, -l * 0.95)], M.DARK)
	# Tatters down from the leaning ridge's front, where it came down.
	for k in 5:
		b.tint = shades[r.randi() % shades.size()]
		var at: Vector3 = ridge.call(l * (0.05 + 0.24 * k))
		var down := r.randf_range(maxf(at.y * 0.5, 0.1), maxf(at.y - 0.04, 0.12))
		var sway := Vector3(r.randf_range(-0.1, 0.1), 0, r.randf_range(0.02, 0.08))
		G._sheet_quad(b, [at + Vector3(-0.04, -down, 0) + sway, at + Vector3(0.05, -down * 0.85, 0) + sway, at + Vector3(0.05, 0, 0), at + Vector3(-0.04, 0, 0)], M.CLOTH)
	# Thrown out: the bedding askew in front, bundles, a pot on its side.
	b.tint = Color(0.78, 0.72, 0.58)
	b.xf = Transform3D(Basis(Vector3.UP, r.randf_range(0.5, 0.9)), Vector3(0.1, 0.0, l + 0.5))
	b.box(Vector3.ZERO, Vector3(0.36, 0.05, 0.8), M.CLOTH)
	b.xf = Transform3D.IDENTITY
	for i in 2:
		b.tint = [Color(0.86, 0.78, 0.62), Color(0.62, 0.68, 0.72)][i]
		var at: Vector3 = [Vector3(w + 0.45, 0.0, l + 0.15), Vector3(-w - 0.4, 0.0, -l * 0.2)][i]
		b.frustum(at, 0.12 + r.randf() * 0.03, 0.07, 0.13, 7, M.CLOTH)
	b.tint = Color.WHITE
	b.xf = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(w + 0.6, 0.09, -l * 0.3))
	b.frustum(Vector3.ZERO, 0.08, 0.1, 0.16, 8, M.DARK)
	b.xf = Transform3D.IDENTITY


# Simple broken tents to choose from (the user, 2026-12-21: "try different
# approach, more simple"): each one plain shape that reads at once.

## A: the whole tent knocked over hard to one side, one big dark hole.
static func _down_askew(b: G._B) -> void:
	var w := 0.47
	b.xf = Transform3D(Basis(Vector3.BACK, -0.62), Vector3(w * 1.05, 0, 0)) * Transform3D(Basis.IDENTITY, Vector3(-w * 1.05, 0, 0))
	_tent(b)
	b.tint = Color.WHITE
	# (a big hole torn in each side, a hair out from the cloth)
	for s: float in [-1.0, 1.0]:
		G._sheet_quad(b, [Vector3(w * s * 0.92, 0.1, 0.42), Vector3(w * s * 0.96, 0.08, -0.4), Vector3(0.06 * s, 0.6, -0.36), Vector3(0.06 * s, 0.62, 0.38)], M.DARK)
	b.xf = Transform3D.IDENTITY


## B: the bare frame standing, the cloth down in a heap beside it.
static func _down_frame(b: G._B) -> void:
	var w := 0.47
	var h := 0.74
	var l := 0.6
	for z: float in [-l, l]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(w * s * 1.05, 0, z), Vector3(-0.07 * s, h + 0.1, z), 0.036, 4, M.TIMBER)
	b.beam(Vector3(0, h, -l - 0.1), Vector3(0.02, h - 0.02, l + 0.14), 0.04, 4, M.TIMBER)
	b.tint = Color(0.95, 0.88, 0.74)
	var c := Vector3(w + 0.62, 0, 0.1)
	G._sheet_quad(b, [c + Vector3(-0.42, 0.02, 0.45), c + Vector3(0.4, 0.02, 0.5), c + Vector3(0.12, 0.26, 0.02), c + Vector3(-0.1, 0.24, 0.0)], M.CLOTH)
	G._sheet_quad(b, [c + Vector3(0.4, 0.02, 0.5), c + Vector3(0.45, 0.02, -0.45), c + Vector3(0.1, 0.25, -0.02), c + Vector3(0.12, 0.26, 0.02)], M.CLOTH)
	G._sheet_quad(b, [c + Vector3(0.45, 0.02, -0.45), c + Vector3(-0.4, 0.02, -0.5), c + Vector3(-0.1, 0.24, 0.0), c + Vector3(0.1, 0.25, -0.02)], M.CLOTH)
	G._sheet_quad(b, [c + Vector3(-0.4, 0.02, -0.5), c + Vector3(-0.42, 0.02, 0.45), c + Vector3(-0.1, 0.24, 0.0), c + Vector3(-0.1, 0.24, 0.0)], M.CLOTH)
	b.tint = Color.WHITE


## C: flat - one plain sheet on the ground over the fallen ridge pole.
static func _down_flat(b: G._B) -> void:
	var w := 0.7
	var l := 0.72
	b.beam(Vector3(-0.05, 0.03, -l - 0.25), Vector3(0.08, 0.03, l + 0.2), 0.02, 4, M.TIMBER)
	b.tint = Color(0.8, 0.74, 0.62)
	for s: float in [-1.0, 1.0]:
		G._sheet_quad(b, [Vector3(w * s, 0.02, l), Vector3(w * s, 0.02, -l), Vector3(0.0, 0.09, -l), Vector3(0.03, 0.09, l)], M.CLOTH)
	b.tint = Color.WHITE


## D: the tent's shape, one side caved in, the cloth gone dark.
static func _down_caved(b: G._B) -> void:
	var w := 0.47
	var h := 0.72
	var l := 0.6
	var dim := Color(0.48, 0.44, 0.38)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(w * s * 1.05, 0, -l), Vector3(-0.07 * s, h + 0.1, -l), 0.017, 4, M.TIMBER)
		b.beam(Vector3(w * s * 1.05, 0, l), Vector3(-0.07 * s, h + 0.1, l), 0.017, 4, M.TIMBER)
	var sag := Vector3(-0.16, h * 0.38, 0.0) # (the ridge broke here and went down)
	b.beam(Vector3(0, h, -l - 0.1), sag, 0.02, 4, M.TIMBER)
	b.beam(sag, Vector3(0.02, h - 0.02, l + 0.14), 0.02, 4, M.TIMBER)
	b.tint = dim
	# The whole side, over the sagging ridge.
	G._sheet_quad(b, [Vector3(w, 0.02, l), Vector3(w * 1.06, 0.03, 0), sag + Vector3(0.04, 0, 0), Vector3(0.015, h + 0.01, l)], M.CLOTH)
	G._sheet_quad(b, [Vector3(w * 1.06, 0.03, 0), Vector3(w, 0.02, -l), Vector3(0.015, h + 0.01, -l), sag + Vector3(0.04, 0, 0)], M.CLOTH)
	# The caved side: pushed in to the middle and down.
	var cave := Vector3(-w * 0.35, 0.12, 0.0)
	G._sheet_quad(b, [Vector3(-w, 0.02, l), Vector3(-0.015, h + 0.01, l), sag + Vector3(-0.04, 0, 0), cave], M.CLOTH)
	G._sheet_quad(b, [cave, sag + Vector3(-0.04, 0, 0), Vector3(-0.015, h + 0.01, -l), Vector3(-w, 0.02, -l)], M.CLOTH)
	b.tint = Color.WHITE


## The one broken tents become (the user, 2026-12-21: "B + D"): the bare
## frame of thick poles still up, its ridge broken and sagging; one side's
## cloth still on it, caved in and dark; the rest slumped in a heap at the
## foot of the bare side.
static func _down_frame_caved(b: G._B) -> void:
	var w := 0.47
	var h := 0.72
	var l := 0.6
	var dim := Color(0.48, 0.44, 0.38)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(w * s * 1.05, 0, -l), Vector3(-0.07 * s, h + 0.1, -l), 0.034, 4, M.TIMBER)
		b.beam(Vector3(w * s * 1.05, 0, l), Vector3(-0.07 * s, h + 0.1, l), 0.034, 4, M.TIMBER)
	var sag := Vector3(-0.16, h * 0.38, 0.0) # (the ridge broke here and went down)
	b.beam(Vector3(0, h, -l - 0.1), sag, 0.036, 4, M.TIMBER)
	b.beam(sag, Vector3(0.02, h - 0.02, l + 0.14), 0.036, 4, M.TIMBER)
	b.tint = dim
	G._sheet_quad(b, [Vector3(w, 0.02, l), Vector3(w * 1.06, 0.03, 0), sag + Vector3(0.04, 0, 0), Vector3(0.015, h + 0.01, l)], M.CLOTH)
	G._sheet_quad(b, [Vector3(w * 1.06, 0.03, 0), Vector3(w, 0.02, -l), Vector3(0.015, h + 0.01, -l), sag + Vector3(0.04, 0, 0)], M.CLOTH)
	var cave := Vector3(-w * 0.35, 0.12, 0.0)
	G._sheet_quad(b, [Vector3(-w, 0.02, l), Vector3(-0.015, h + 0.01, l), sag + Vector3(-0.04, 0, 0), cave], M.CLOTH)
	G._sheet_quad(b, [cave, sag + Vector3(-0.04, 0, 0), Vector3(-0.015, h + 0.01, -l), Vector3(-w, 0.02, -l)], M.CLOTH)
	# What slid off: a heap at the caved side's foot.
	b.tint = Color(0.62, 0.57, 0.49)
	var c := Vector3(-w - 0.4, 0, 0.1)
	var top := c + Vector3(0.0, 0.26, 0.0)
	var rim := [Vector3(-0.36, 0.02, 0.46), Vector3(0.3, 0.02, 0.5), Vector3(0.36, 0.02, -0.44), Vector3(-0.32, 0.02, -0.5)]
	for i in 4:
		var e0: Vector3 = c + rim[i]
		var e1: Vector3 = c + rim[(i + 1) % 4]
		G._sheet_quad(b, [e0, e1, top, top], M.CLOTH)
	b.tint = Color.WHITE


## A sloping roof of reed on two posts, somebody's whole household under it.
static func _lean_to(b: G._B) -> void:
	var r := b.rng
	for x: float in [-0.62, 0.62]:
		b.beam(Vector3(x, 0, 0.35), Vector3(x + r.randf_range(-0.05, 0.05), 0.74, 0.35), 0.022, 4, M.TIMBER)
	b.beam(Vector3(-0.72, 0.72, 0.35), Vector3(0.74, 0.7, 0.35), 0.02, 4, M.TIMBER)
	b.tint = Color(0.8, 0.76, 0.68)
	G._sheet_quad(b, [Vector3(-0.78, 0.0, -0.5), Vector3(0.74, 0.0, -0.52), Vector3(0.78, 0.76, 0.45), Vector3(-0.76, 0.79, 0.45)], M.THATCH)
	b.tint = Color(0.75, 0.7, 0.62)
	b.box(Vector3(-0.2, 0, 0.12), Vector3(0.82, 0.06, 0.36), M.CLOTH)
	b.tint = Color.WHITE
	b.frustum(Vector3(0.5, 0, 0.1), 0.1, 0.13, 0.18, 8, M.WATTLE)


## Bundles, a chest: what could be carried away.
static func _bundle(b: G._B) -> void:
	var r := b.rng
	b.box(Vector3(0, 0, 0), Vector3(0.36, 0.2, 0.24), M.PLANKS)
	b.box(Vector3(0, 0.2, 0), Vector3(0.38, 0.05, 0.26), M.TIMBER)
	for i in 3:
		b.tint = [Color(0.86, 0.78, 0.62), Color(0.62, 0.68, 0.72), Color(0.78, 0.6, 0.48)][i]
		var at: Vector3 = [Vector3(0.04, 0.25, 0.0), Vector3(0.33, 0.0, 0.08), Vector3(-0.3, 0.0, 0.14)][i]
		b.frustum(at, 0.12 + r.randf() * 0.03, 0.07, 0.14, 7, M.CLOTH)
		b.frustum(at + Vector3(0, 0.14, 0), 0.07, 0.0, 0.06, 7, M.CLOTH)
	b.tint = Color.WHITE


## A handcart tipped on its shafts, half unloaded.
static func _cart(b: G._B) -> void:
	for x: float in [-0.33, 0.33]:
		b.beam(Vector3(x, 0.0, 0.95), Vector3(x * 0.95, 0.34, -0.4), 0.024, 4, M.TIMBER)
		b.xf = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x * 1.3, 0.25, -0.05))
		b.prism(Vector3(0, -0.02, 0), 0.25, 0.045, 10, M.TIMBER)
		b.prism(Vector3(0, -0.035, 0), 0.07, 0.075, 8, M.DARK)
		b.xf = Transform3D.IDENTITY
	b.xf = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0.3, 0.0))
	b.box(Vector3.ZERO, Vector3(0.6, 0.03, 0.85), M.PLANKS)
	for x: float in [-0.3, 0.3]:
		b.box(Vector3(x, 0.03, 0), Vector3(0.03, 0.15, 0.85), M.PLANKS)
	b.tint = Color(0.82, 0.74, 0.6)
	b.frustum(Vector3(-0.1, 0.03, -0.2), 0.16, 0.1, 0.2, 7, M.CLOTH)
	b.tint = Color(0.6, 0.66, 0.7)
	b.frustum(Vector3(0.13, 0.03, 0.05), 0.14, 0.08, 0.17, 7, M.CLOTH)
	b.tint = Color.WHITE
	b.xf = Transform3D.IDENTITY


## A small cooking fire, a pot over it (the flames are three_places.gd's).
static func _cookfire(b: G._B) -> void:
	var r := b.rng
	for i in 8:
		var a := TAU * i / 8.0
		_stone(b, Vector3(cos(a), 0, sin(a)) * 0.24, r.randf() * TAU, Vector3(0.11, 0.08, 0.09) * r.randf_range(0.8, 1.2), OLD)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(0.34 * s, 0, 0), Vector3(0.32 * s, 0.5, 0), 0.015, 4, M.TIMBER)
	b.beam(Vector3(-0.38, 0.48, 0), Vector3(0.38, 0.47, 0), 0.013, 4, M.TIMBER)
	b.beam(Vector3(0, 0.47, 0), Vector3(0, 0.36, 0), 0.006, 3, M.DARK)
	b.frustum(Vector3(0, 0.2, 0), 0.08, 0.12, 0.15, 8, M.METAL)
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		b.beam(Vector3(cos(a), 0.02, sin(a)) * 0.2, Vector3(0, 0.07, 0), 0.02, 4, M.DARK)
