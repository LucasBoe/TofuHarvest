extends RefCounted
## The smithy (BuildingGen "forge", its recipe; picked by the user,
## 2027-01-01): a fat bottle of clay with the fire in its mouth, a steep
## roof of boards leaning on its shoulder, the anvil out in front. Upgraded to
## the weapon smithy ("forge/1") a second furnace stands at the yard's other
## end, apart from the first, the roof between them, axes under it and a red
## banner behind. Only what it costs: clay and wood. Both keep to the same plot.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## The furnaces' middles.
const FIRST := Vector3(-0.41, 0, -0.27)
const SECOND := Vector3(0.49, 0, -0.29)
## The anvil's foot (the smith and the heaps are placed round it).
const ANVIL := Vector3(0.15, 0, 0.27)


static func build(b: G._B, arms := false) -> void:
	b.rng.seed = hash("forge") # (upgraded: the same lumps and posts)
	var st: Resource = G.style("forge")
	var w: float = st.width
	var d: float = st.depth
	var xs := w * 0.5
	var zf := d * 0.5
	var r: float = st.furnace_radius
	b.stage = 0
	b.tint = st.yard_tint
	G._patch(b, Vector3(0, 0.012, 0), xs + 0.04, zf + 0.04, 22, 3.0, M.SOIL)
	b.tint = Color.WHITE
	b.stage = -1
	var top := _furnace(b, FIRST, r, float(st.furnace_height) * (1.3 if arms else 1.0), 0.04)
	var fire := _mouth(b, FIRST + Vector3(0.05, 0.1, r + 0.02), 0.22, 0.2)
	var grip := _bellows(b, Vector3(-0.66, 0.1, 0.1), FIRST + Vector3(-r * 0.5, 0.11, r * 0.8))
	if arms:
		var top2 := _furnace(b, SECOND, r * 0.9, float(st.furnace_height) * 1.12, -0.03)
		var fire2 := _mouth(b, SECOND + Vector3(0, 0.1, r * 0.9 + 0.02), 0.2, 0.19)
		_shelter(b, -0.2, 0.3, 0.68)
		_axes(b, Vector3(0.05, 0, 0.02), 0.34, 3)
		G._banner(b, G._post(b, Vector3(0.14, 0, -0.56), 1.75, 0.028, 0.02))
		b.meta["fires"] = [[fire2, top2]] # (ForgeFire burns there too)
	else:
		_shelter(b, -0.12, 0.66, 0.48)
	# Out in front: the anvil on its stump, the quench tub, tongs.
	b.prism(ANVIL, 0.085, 0.16, 7, M.LOGS_V)
	b.prism(ANVIL + Vector3(0, 0.16, 0), 0.08, 0.006, 7, M.LOG_END)
	b.box(ANVIL + Vector3(0, 0.165, 0), Vector3(0.1, 0.032, 0.066), M.METAL)
	b.box(ANVIL + Vector3(0, 0.197, 0), Vector3(0.18, 0.04, 0.082), M.METAL)
	b.beam(ANVIL + Vector3(0.085, 0.217, 0), ANVIL + Vector3(0.16, 0.224, 0), 0.017, 5, M.METAL)
	var tub := ANVIL + Vector3(0.31, 0, -0.05)
	G._barrel(b, tub, 0.11, 0.13)
	b.tint = Color(1.7, 1.8, 1.9) # (seen from above among the dark tools)
	b.prism(tub + Vector3(0, 0.124, 0), 0.095, 0.008, 8, M.WATER)
	b.tint = Color.WHITE
	b.attached = true
	# Charcoal heaped at the yard's front left, bog ore at its front right, a
	# dark bloom or two on it; finished work by the tub.
	var coal := Vector3(-xs + 0.2, 0, zf - 0.13)
	G._lumps(b, coal, 0.15, 0.1, int(st.charcoal_lumps), Vector3(0.04, 0.03, 0.034), M.DARK)
	var ore := Vector3(xs - 0.18, 0, zf - 0.15)
	b.tint = st.ore_tint
	G._lumps(b, ore, 0.14, 0.09, int(st.ore_lumps), Vector3(0.055, 0.04, 0.05), M.STONE)
	b.tint = Color(0.7, 0.66, 0.62)
	for i in 2:
		b.box(ore + Vector3(b.rng.randf_range(-0.05, 0.05), 0.07, b.rng.randf_range(-0.04, 0.04)), Vector3(0.06, 0.035, 0.05), M.METAL)
	b.tint = Color.WHITE
	b.box(tub + Vector3(-0.02, 0.0, 0.18), Vector3(0.08, 0.014, 0.045), M.METAL)
	b.attached = false
	b.footprint = Vector2(w + 0.1, d + 0.1)
	# Where the smith works (Villagers._forge_spots), the smoke's way out.
	b.meta["anvil"] = ANVIL + Vector3(0, 0.237, 0)
	b.meta["smith"] = ANVIL + Vector3(-0.19, 0, 0.03)
	b.meta["hearth"] = fire
	b.meta["chimney"] = top
	b.meta["yard"] = {"anvil": ANVIL + Vector3(0, 0.237, 0), "tub": tub + Vector3(0, 0.13, 0)}
	b.meta["bellows"] = grip
	b.meta["blower"] = Vector3(grip.x - 0.06, 0, grip.z + 0.05)
	b.meta["coal"] = coal
	b.meta["coaler"] = coal + Vector3(-0.27, 0, 0.03) # (not before the smith)
	b.meta["stoker"] = Vector3(fire.x - 0.05, 0, fire.z + 0.13)


## A bottle of clay at `at`, `h` tall, its neck off by `lean`, black at the
## top; returns where its smoke comes out.
static func _furnace(b: G._B, at: Vector3, r: float, h: float, lean: float) -> Vector3:
	var st: Resource = G.style("forge")
	var clay: Color = st.clay_tint
	var soot: Color = st.soot
	var k := r / 0.36
	# (Height, radius; the belly keeps its size, the neck takes what is left.)
	var rings: Array[Vector2] = [Vector2(0, r), Vector2(0.17 * k, r * 1.08), Vector2(0.38 * k, r), Vector2(0.56 * k, r * 0.76),
		Vector2(0.74 * k, r * 0.52), Vector2(h - 0.16, r * 0.38), Vector2(h - 0.05, r * 0.37), Vector2(h, r * 0.48)]
	var mid := func(y: float) -> Vector3: return at + Vector3(lean * y / h + sin(y * 9.0) * 0.008, y, 0)
	for i in rings.size() - 1:
		var p := rings[i]
		var q := rings[i + 1]
		b.tint = clay.lerp(Color(soot.r * 0.62, soot.g * 0.6, soot.b * 0.6), smoothstep(0.8, 1.0, (p.x + q.x) * 0.5 / h))
		b.frustum(mid.call(p.x), p.y, q.y, q.x - p.x, 11, M.DAUB)
	b.tint = Color.WHITE
	var top: Vector3 = mid.call(h)
	b.prism(top + Vector3(0, -0.006, 0), r * 0.33, 0.012, 8, M.DARK)
	return top + Vector3(0, 0.05, 0)


## A furnace's mouth in a sooty lip of clay, its sill's middle at `at`, to the
## front; returns the middle of its coals.
static func _mouth(b: G._B, at: Vector3, w: float, h: float) -> Vector3:
	var soot: Color = G.style("forge").soot
	b.tint = soot
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(at.x + (w * 0.5 + 0.025) * s, 0, at.z - 0.04), Vector3(0.05, at.y + h, 0.12), M.DAUB)
	b.box(at + Vector3(0, h, -0.04), Vector3(w + 0.1, 0.04, 0.1), M.DAUB)
	b.box(Vector3(at.x, 0, at.z - 0.02), Vector3(w, at.y, 0.14), M.DAUB)
	b.tint = Color.WHITE
	b.box(at + Vector3(0, 0, -0.05), Vector3(w, h, 0.06), M.DARK)
	b.box(at + Vector3(0, 0, 0.0), Vector3(w, h * 0.6, 0.05), M.FLAME)
	return at + Vector3(0, 0.05, 0.02)


## The bellows on a trestle, their middle at `at`, the nose's pipe to `to`, a
## lever on a post to work them; returns the lever's grip.
static func _bellows(b: G._B, at: Vector3, to: Vector3) -> Vector3:
	var l := 0.28
	for x: float in [-l * 0.3, l * 0.25]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(at.x + x, 0, at.z + 0.06 * s), at + Vector3(x, 0, 0), 0.011, 4, M.TIMBER)
	var tail := at + Vector3(-l * 0.5, 0, 0)
	var nose := at + Vector3(l * 0.5, 0.025, 0)
	var wide := 0.1
	var thin := 0.03
	var lid := 0.09
	b.begin_piece()
	for y: float in [0.0, lid]:
		b.poly([tail + Vector3(0, y, -wide), nose + Vector3(0, y * 0.35, -thin), nose + Vector3(0, y * 0.35, thin), tail + Vector3(0, y, wide)],
			[Vector2(0, 0), Vector2(l, 0.07), Vector2(l, 0.13), Vector2(0, 0.2)], Vector3.UP, Vector2(l, 0.2), M.PLANKS)
	b.tint = G.style("forge").leather_tint
	for s: float in [-1.0, 1.0]:
		b.quad([tail + Vector3(0, 0, wide * s), nose + Vector3(0, 0, thin * s), nose + Vector3(0, lid * 0.35, thin * s), tail + Vector3(0, lid, wide * s)],
			[Vector2(0, 0), Vector2(l, 0), Vector2(l, 0.03), Vector2(0, lid)], Vector3(0, 0, s), Vector2(l, lid), M.CLOTH)
	b.quad([tail + Vector3(0, 0, -wide), tail + Vector3(0, 0, wide), tail + Vector3(0, lid, wide), tail + Vector3(0, lid, -wide)],
		[Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, lid), Vector2(0, lid)], Vector3.LEFT, Vector2(0.2, lid), M.CLOTH)
	b.tint = Color.WHITE
	b.end_piece()
	b.beam(nose, to, 0.014, 5, M.METAL)
	var post := G._post(b, Vector3(at.x - 0.05, 0, at.z - 0.14), 0.42, 0.02, 0.01)
	var grip := Vector3(at.x - 0.16, 0.34, at.z + 0.15)
	var lift := at + Vector3(0.02, lid + 0.01, 0)
	b.beam(lift, post + (post - lift) * 0.05, 0.01, 4, M.TIMBER)
	b.beam(post + Vector3(0.06, -0.03, 0.02), grip, 0.014, 4, M.TIMBER)
	return grip


## A steep roof of boards from `x0` to `x1` on posts, high at the back, its
## eave at `y`; a wall of boards behind, dark inside.
static func _shelter(b: G._B, x0: float, x1: float, y: float) -> void:
	var z0 := -0.48
	var z1 := -0.02
	var back := y + 0.2
	for x: float in [x0 + 0.06, x1 - 0.06]:
		G._post(b, Vector3(x, 0, z1 - 0.06), y + 0.02, 0.028, 0.01)
	G._sheet(b, Vector3((x0 + x1) * 0.5, 0, z0), Vector3.RIGHT, Vector3.BACK, x1 - x0 - 0.1, back - 0.02, M.PLANKS)
	b.stage = G.STAGE_DETAILS
	G._rect_on(b, Vector3((x0 + x1) * 0.5, 0, z0 + 0.014), Vector3.RIGHT, Vector3.BACK, x1 - x0 - 0.12, back - 0.06, M.DARK)
	b.stage = 3
	_boards(b, x0, x1, z0 - 0.08, back + 0.05, z1 + 0.06, y - 0.05)
	b.stage = -1


## A slope of boards, from (`zh`, `yh`) at the back down to (`zl`, `yl`).
static func _boards(b: G._B, x0: float, x1: float, zh: float, yh: float, zl: float, yl: float) -> void:
	var l := x1 - x0
	var k := Vector2(zl - zh, yh - yl).length()
	var n := Vector3(0, zl - zh, yh - yl).normalized()
	var dn := Vector3(0, -0.05, 0)
	var p: Array[Vector3] = [Vector3(x0, yl, zl), Vector3(x1, yl + 0.015, zl), Vector3(x1, yh - 0.02, zh), Vector3(x0, yh, zh)]
	var uv: Array[Vector2] = [Vector2(0, 0), Vector2(l, 0), Vector2(l, k), Vector2(0, k)]
	b.begin_piece()
	b.quad(p, uv, n, Vector2(l, k), M.PLANKS)
	b.quad([p[0] + dn, p[1] + dn, p[2] + dn, p[3] + dn], uv, -n, Vector2(l, k), M.PLANKS)
	for e: Array in [[0, 1, Vector3.BACK], [2, 3, Vector3.FORWARD], [1, 2, Vector3.RIGHT], [3, 0, Vector3.LEFT]]:
		var q := p[e[0]]
		var r := p[e[1]]
		var s := q.distance_to(r)
		b.quad([q + dn, r + dn, r, q], [Vector2(0, 0), Vector2(s, 0), Vector2(s, 0.05), Vector2(0, 0.05)], e[2], Vector2(s, 0.05), M.PLANKS)
	b.end_piece()


## Axes leaning on a rail at `at`, `wide`, their heads up: big, to be made out.
static func _axes(b: G._B, at: Vector3, wide: float, n: int) -> void:
	b.beam(at + Vector3(-wide * 0.5, 0.2, 0), at + Vector3(wide * 0.5, 0.2, 0), 0.016, 4, M.TIMBER)
	for k in n:
		var x := lerpf(-wide * 0.34, wide * 0.34, k / float(n - 1))
		var head := at + Vector3(x, 0.42, 0.0)
		b.beam(at + Vector3(x, 0, 0.06), head, 0.016, 4, M.PLANKS)
		b.tint = Color(1.25, 1.3, 1.35)
		b.box(head + Vector3(0.02, -0.12, 0.022), Vector3(0.085, 0.11, 0.03), M.METAL)
		b.tint = Color.WHITE
