class_name MercCamp
extends RefCounted
## A mercenary camp in one cell, laid on the made map (the user, 2026-12-30;
## MercenaryCamps): the captain's striped pavilion at the back, his men's tents
## to both sides of it, a fire in the middle, before it the ground they train
## on - straw men for sword, spear and axe, a butt for the bow. A real
## palisade round it all (Palisades: town_gate; the user, 2026-12-30), its one gate
## toward the camera and the road, their banners inside it.

const B := preload("res://scripts/core/village/building_gen.gd")
const M := B.Mat
const LOOK := TownHouses.LOOK
## Its size (m, to the palisade) where the cell has the room, and at least.
const SIZE := 4.6
const LEAST := 3.7
const COATS := [Color(0.62, 0.24, 0.18), Color(0.78, 0.66, 0.44)] # (the company's colours)
const CANVAS := [Color(0.8, 0.73, 0.58), Color(0.68, 0.62, 0.5), Color(0.74, 0.62, 0.46)]
## Where each arm is trained: [its master, what he strikes at, his pupil],
## in the camp's own frame (x right, y toward the way in; SIZE wide).
const YARD := {
	"shield": [Vector2(-1.75, 1.0), Vector2(-2.7, 1.05), Vector2(-2.55, 1.95)],
	"spear": [Vector2(-0.95, 2.35), Vector2(-1.95, 2.75), Vector2(-1.35, 3.2)],
	"axe": [Vector2(2.3, 2.45), Vector2(1.45, 2.8), Vector2(0.65, 2.75)],
	"bow": [Vector2(1.0, 0.95), Vector2(3.35, 0.75), Vector2(1.1, 1.75)],
}


## {cell, center, mid, gate, out, region, inner, fire, yard (arm -> [..] on the
## map), rest (places round the fire), node}.
static func lay(v: Village, walls: Palisades, id: int, view_yaw: float) -> Dictionary:
	var gen := v.gen
	var c := gen.cells[id]
	var mid := c.centroid
	var region := walls.region_of(id)
	var to_cam := Vector2(sin(view_yaw), cos(view_yaw))
	var gate := CraftTown._gate(v, region, mid, to_cam)
	var out := CraftTown._outward(region, gate)
	walls.town_gate[id] = gate
	var r := INF
	for i in region.size():
		r = minf(r, mid.distance_to(Geometry2D.get_closest_point_to_segment(mid, region[i], region[(i + 1) % region.size()])))
	r = clampf(r - 0.3, LEAST, SIZE)
	var side := Vector2(to_cam.y, -to_cam.x)
	var k := r / SIZE
	var on := func(p: Vector2) -> Vector2: return mid + (side * p.x + to_cam * p.y) * k
	var wl := gen.settings.water_level
	var b := B._B.new()
	b.rng.seed = hash(Vector3i(gen.settings.world_seed, id, 733))
	# A piece's own frame: at `p`, its front (+z) toward `face`.
	var put := func(p: Vector2, face: Vector2) -> void:
		var d := face - p
		b.xf = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(p.x, gen.surface_at(p) - wl, p.y))
	var solid := func(p: Vector2, half: float) -> void:
		v.deco_footprints.append(v._circle(p, half))
	var pav: Vector2 = on.call(Vector2(0.0, -2.75))
	put.call(pav, mid)
	_pavilion(b, 1.3 * k, 2.7)
	solid.call(pav, 1.3 * k)
	for t: Array in [[Vector2(-2.45, -2.3), 1.0], [Vector2(2.45, -2.3), 1.05], [Vector2(-3.4, -0.45), 0.95], [Vector2(3.4, -0.75), 0.9]]:
		var p: Vector2 = on.call(t[0])
		put.call(p, mid)
		_tent(b, 0.72 * k * float(t[1]), 1.45 * float(t[1]), 0.85 * k)
		solid.call(p, 0.75 * k)
	var fire: Vector2 = mid
	put.call(fire, mid + to_cam)
	_hearth(b)
	solid.call(fire, 0.42)
	for x: float in [-1.0, 1.0]:
		var p: Vector2 = on.call(Vector2(1.3 * x, -1.25))
		put.call(p, mid)
		_rack(b, x > 0.0)
	var yard := {}
	for arm: String in YARD:
		var spots: Array = (YARD[arm] as Array).map(func(p: Vector2) -> Vector2: return on.call(p))
		yard[arm] = spots
		put.call(spots[1], spots[0])
		if arm == "bow":
			_butt(b)
		else:
			_straw_man(b, arm == "shield")
		solid.call(spots[1], 0.16)
	for t: Array in [[Vector2(-0.95, -1.55), 0.24], [Vector2(3.35, 1.95), 0.26], [Vector2(3.1, 2.3), 0.2]]:
		put.call(on.call(t[0]), mid)
		b.tint = Color.WHITE
		B._barrel(b, Vector3.ZERO, t[1], float(t[1]) * 2.1)
	# The company's banners, inside the palisade to both sides of its gate.
	for q: float in [-1.0, 1.0]:
		var by := gate + out.orthogonal() * 1.5 * q
		var wall := by # (where the palisade really runs there)
		var near := INF
		for i in region.size():
			var at := Geometry2D.get_closest_point_to_segment(by, region[i], region[(i + 1) % region.size()])
			if at.distance_to(by) < near:
				near = at.distance_to(by)
				wall = at
		var p := wall - CraftTown._outward(region, wall) * 0.5
		put.call(p, p + to_cam)
		_banner(b, q if side.dot(out.orthogonal()) > 0.0 else -q)
	b.xf = Transform3D.IDENTITY
	b.tint = Color.WHITE
	var node := MeshInstance3D.new()
	node.name = "MercCamp%d" % id
	node.mesh = b.commit(LOOK.material())
	node.position = Vector3(0, wl, 0)
	v.add_child(node)
	var rest: Array[Vector2] = []
	for i in YARD.size():
		rest.append(on.call(Vector2.from_angle(PI * (0.08 + 0.28 * i)) * 1.15))
	return {"cell": id, "center": mid, "mid": mid, "gate": gate, "out": out, "region": region, "inner": v._circle(mid, r - 0.3),
		"radius": r, "fire": fire, "yard": yard, "rest": rest, "way": CraftTown.lane(v, region, gate, out), "node": node}


## A round tent under a high pointed roof, striped in the company's colours,
## its door toward +z, a pennant on top.
static func _pavilion(b: B._B, r: float, h: float) -> void:
	const N := 12
	var wall := h * 0.42
	var peak := Vector3(0.05, h, 0)
	for i in N:
		var a0 := TAU * (i - 0.5) / N + PI * 0.5
		var a1 := TAU * (i + 0.5) / N + PI * 0.5
		var p0 := Vector3(cos(a0), 0, sin(a0)) * r
		var p1 := Vector3(cos(a1), 0, sin(a1)) * r
		var up := Vector3(0, wall, 0)
		b.tint = COATS[i % 2] * b.rng.randf_range(0.92, 1.06)
		if i == 0: # (the door: dark, the cloth thrown back to both sides)
			b.tint = Color.WHITE
			B._sheet_quad(b, [p1 * 0.95, p0 * 0.95, p0 * 0.95 + up, p1 * 0.95 + up], M.DARK)
			b.tint = COATS[0]
			for q: Array in [[p0, p1], [p1, p0]]:
				var e: Vector3 = (q[0] as Vector3).lerp(q[1], 0.3)
				B._sheet_quad(b, [q[0], e * 1.03, (q[0] as Vector3).lerp(q[1], 0.45) + up, q[0] + up], M.CLOTH)
		else:
			B._sheet_quad(b, [p1, p0, p0 + up, p1 + up], M.CLOTH)
		b.tint = COATS[i % 2] * b.rng.randf_range(0.95, 1.1)
		var e0 := p0 * 1.14 + up * 0.94
		var e1 := p1 * 1.14 + up * 0.94
		var nn := (e1 - e0).cross(peak - e0).normalized()
		if nn.y < 0.0:
			nn = -nn
		b.tri(e0, e1, peak, Vector2.ZERO, Vector2(e0.distance_to(e1), 0), Vector2(e0.distance_to(e1) * 0.5, e0.distance_to(peak)), nn,
			Vector2(e0.distance_to(e1), e0.distance_to(peak)), M.CLOTH)
		B._sheet_quad(b, [e1 - Vector3(0, 0.15, 0), e0 - Vector3(0, 0.15, 0), e0, e1], M.CLOTH) # (its hem)
	b.tint = Color.WHITE
	b.beam(peak - Vector3(0, 0.1, 0), peak + Vector3(0, 0.6, 0), 0.03, 4, M.TIMBER)
	b.tint = COATS[0]
	B._sheet_quad(b, [peak + Vector3(0, 0.3, 0), peak + Vector3(0.55, 0.4, 0.05), peak + Vector3(0.55, 0.48, 0.05), peak + Vector3(0, 0.58, 0)], M.CLOTH)
	b.tint = Color.WHITE


## A man's tent over a ridge pole, open to +z, his bed in it.
static func _tent(b: B._B, w: float, h: float, l: float) -> void:
	var r := b.rng
	b.tint = Color.WHITE
	for z: float in [-l, l]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(w * s * 1.05, 0, z), Vector3(-0.12 * s, h + 0.18, z), 0.035, 4, M.TIMBER)
	b.beam(Vector3(0, h, -l - 0.15), Vector3(0.03, h, l + 0.2), 0.035, 4, M.TIMBER)
	for s: float in [-1.0, 1.0]:
		b.tint = CANVAS[r.randi() % CANVAS.size()] * r.randf_range(0.92, 1.05)
		var low := Vector3(w * s * 1.05, 0.03, 0)
		var sag := Vector3(0.03 * s, h - 0.08, 0)
		B._sheet_quad(b, [Vector3(w * s, 0.03, l), low, sag, Vector3(0.02 * s, h + 0.02, l)], M.CLOTH)
		B._sheet_quad(b, [low, Vector3(w * s, 0.03, -l), Vector3(0.02 * s, h + 0.02, -l), sag], M.CLOTH)
	b.tint = Color.WHITE
	B._sheet_quad(b, [Vector3(-w, 0.03, -l * 0.95), Vector3(w, 0.03, -l * 0.95), Vector3(0.02, h, -l * 0.95), Vector3(-0.02, h, -l * 0.95)], M.DARK)
	b.tint = Color(0.6, 0.42, 0.34)
	b.box(Vector3(0, 0, 0.1), Vector3(w * 0.8, 0.12, l * 1.4), M.CLOTH)
	b.tint = Color.WHITE


## Stones round the fire (the flames: WatchFire), a pot over it.
static func _hearth(b: B._B) -> void:
	for i in 9:
		var a := TAU * i / 9.0
		b.tint = Color(0.8, 0.82, 0.86) * b.rng.randf_range(0.8, 1.1)
		b.box(Vector3(cos(a), 0, sin(a)) * 0.42, Vector3(0.2, 0.15, 0.17) * b.rng.randf_range(0.8, 1.2), M.STONE)
	b.tint = Color.WHITE
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		b.beam(Vector3(cos(a) * 0.34, 0.03, sin(a) * 0.34), Vector3(0, 0.14, 0), 0.04, 4, M.DARK)


## Weapons leaning on a rail: spears and axes, or bows and shields.
static func _rack(b: B._B, bows: bool) -> void:
	b.tint = Color(0.75, 0.62, 0.5)
	for x: float in [-0.5, 0.5]:
		b.beam(Vector3(x, -0.1, 0), Vector3(x, 0.8, 0), 0.04, 4, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.6, 0.72, 0), Vector3(0.6, 0.73, 0), 0.03, 4, M.TIMBER)
	for i in 4:
		var x := -0.4 + i * 0.26
		b.tint = Color(0.8, 0.66, 0.5)
		if bows and i % 2 == 0: # (a round shield)
			b.tint = COATS[(i / 2) % 2]
			b.beam(Vector3(x, 0.36, 0.16), Vector3(x, 0.38, 0.22), 0.25, 9, M.BOARD, M.BOARD)
			b.tint = Color.WHITE
			b.beam(Vector3(x, 0.38, 0.22), Vector3(x, 0.39, 0.27), 0.07, 6, M.METAL)
			continue
		var top := Vector3(x + b.rng.randf_range(-0.05, 0.05), 1.25 if bows else 1.5, -0.08)
		b.beam(Vector3(x, 0, 0.2), top, 0.022, 4, M.TIMBER)
		b.tint = Color.WHITE
		if not bows and i % 2 == 0:
			b.beam(top, top + Vector3(0, 0.2, -0.03), 0.04, 4, M.METAL)
		elif not bows:
			b.box(top - Vector3(-0.1, 0.2, 0), Vector3(0.22, 0.2, 0.04), M.METAL)


## A straw man on a post; `shielded`: an old shield on it.
static func _straw_man(b: B._B, shielded: bool) -> void:
	b.tint = Color.WHITE
	b.beam(Vector3(0, -0.15, 0), Vector3(0, 1.0, 0), 0.045, 5, M.TIMBER, M.LOG_END)
	b.frustum(Vector3(0, 0.36, 0), 0.14, 0.18, 0.46, 8, M.THATCH)
	b.beam(Vector3(-0.38, 0.7, 0), Vector3(0.38, 0.72, 0), 0.035, 4, M.TIMBER)
	B._sack(b, Vector3(0, 0.88, 0), 0.12, 0.28)
	if shielded:
		b.tint = COATS[1]
		b.beam(Vector3(0.08, 0.6, 0.17), Vector3(0.08, 0.6, 0.23), 0.24, 9, M.BOARD, M.BOARD)
	b.tint = Color.WHITE


## The archers' butt: a round of straw on three legs, a red middle.
static func _butt(b: B._B) -> void:
	b.tint = Color.WHITE
	for x: float in [-0.35, 0.35]:
		b.beam(Vector3(x, 0, 0.16), Vector3(x * 0.4, 1.15, -0.05), 0.035, 4, M.TIMBER)
	b.beam(Vector3(0, 0, -0.5), Vector3(0, 1.1, -0.06), 0.035, 4, M.TIMBER)
	b.beam(Vector3(0, 0.66, -0.02), Vector3(0, 0.7, 0.14), 0.42, 11, M.THATCH, M.THATCH)
	b.tint = Color(0.9, 0.86, 0.76)
	b.beam(Vector3(0, 0.695, 0.13), Vector3(0, 0.7, 0.155), 0.26, 10, M.CLOTH, M.CLOTH)
	b.tint = COATS[0]
	b.beam(Vector3(0, 0.7, 0.15), Vector3(0, 0.705, 0.175), 0.11, 8, M.CLOTH, M.CLOTH)
	b.tint = Color.WHITE


## A long banner of the company down a tall pole.
static func _banner(b: B._B, s: float) -> void:
	b.tint = Color(0.7, 0.58, 0.46)
	b.beam(Vector3(0, -0.2, 0), Vector3(0, 3.0, 0), 0.05, 5, M.TIMBER, M.LOG_END)
	b.beam(Vector3(-0.05 * s, 2.85, 0), Vector3(0.55 * s, 2.87, 0), 0.03, 4, M.TIMBER)
	for i in 3:
		var y := 2.84 - i * 0.48
		b.tint = COATS[i % 2]
		B._sheet_quad(b, [Vector3(0.06 * s, y - 0.48, 0.03 * (i + 1)), Vector3(0.5 * s, y - 0.48 + 0.02, 0.04 * (i + 1)),
			Vector3(0.5 * s, y, 0.04 * i), Vector3(0.06 * s, y, 0.03 * i)], M.CLOTH)
	b.tint = Color.WHITE
