extends RefCounted
## The ox cart's shapes (OxCarts), made of the buildings' kit (BuildingGen) in
## a lighter wood of its own and without their outline, so it reads at its few
## pixels: the cart, what lies on its bed and the cart broken down on the road.
## Local space: the ox stands at the origin, facing +x; the cart behind it.

const G := preload("res://scripts/core/village/building_gen.gd")
## The bed: middle of its floor, and its size (along, across).
const BED := Vector3(-1.72, 0.6, 0.0)
const BED_SIZE := Vector2(1.34, 0.78)
const AXLE := Vector3(-1.76, 0.47, 0.0)
const WHEEL_R := 0.47
## Where the units of a load lie on the bed (along, up, across), in order.
const SLOTS := [Vector3(-0.42, 0, -0.17), Vector3(-0.42, 0, 0.18), Vector3(0.02, 0, 0.17), Vector3(0.0, 0, -0.18),
	Vector3(0.43, 0, -0.16), Vector3(0.42, 0, 0.18), Vector3(0.2, 0.26, 0.02), Vector3(-0.24, 0.26, -0.02)]

static var _mat: ShaderMaterial
static var _line: ShaderMaterial
static var _cache := {}


## The buildings' material in fresh, pale wood; `line`: with their outline
## (the cart), without it (its load: the pieces would run together).
static func material(line := false) -> ShaderMaterial:
	if _mat == null:
		_mat = BuildingGen.plain_material().duplicate()
		_mat.next_pass = null
		_mat.set_shader_parameter("timber", Color(0.36, 0.25, 0.165))
		_mat.set_shader_parameter("planks", Color(0.66, 0.5, 0.34))
		_mat.set_shader_parameter("log_end", Color(0.74, 0.58, 0.4))
		_mat.set_shader_parameter("stone", Color(0.68, 0.68, 0.64))
		_mat.set_shader_parameter("foot_shade", 1.0)
		_mat.set_shader_parameter("wrap", 0.9)
		_line = _mat.duplicate()
		_line.next_pass = BuildingGen.plain_material().next_pass
	return _line if line else _mat


static func _made(key: String, draw: Callable, line := true) -> ArrayMesh:
	if not _cache.has(key):
		var b := G._B.new()
		b.rng.seed = hash(key)
		draw.call(b)
		var m := b.commit(material(line))
		var d := b.commit(material(), true) # (the shafts: no outline over the ox)
		if d != null:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d.surface_get_arrays(0), [], {},
				(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
				| (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
			m.surface_set_material(1, material())
		_cache[key] = m
	return _cache[key]


## The cart without its wheels (wheel() turn on the axle).
static func cart() -> ArrayMesh:
	return _made("cart", _cart)


## One wheel round the origin, its axle along z.
static func wheel() -> ArrayMesh:
	return _made("wheel", _wheel)


static func sledge() -> ArrayMesh:
	return _made("sledge", _sledge)


## `units` (a resource each, SLOTS.size() at most) on the bed, round its
## middle; null for none.
static func load_mesh(units: PackedStringArray) -> ArrayMesh:
	if units.is_empty():
		return null
	return _made("load:" + ",".join(units), func(b: G._B) -> void:
		for i in mini(units.size(), SLOTS.size()):
			_unit(b, units[i], SLOTS[i]), false)


## The cart after the ox fell: over on one wheel, the other off.
static func wreck() -> ArrayMesh:
	return _made("wreck", func(b: G._B) -> void:
		var tip := Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, -0.1, 0.25))
		b.xf = tip
		_cart(b)
		b.xf = tip * Transform3D(Basis.IDENTITY, AXLE + Vector3(0, 0, -0.5))
		_wheel(b)
		b.xf = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI * 0.5 - 0.06), Vector3(-2.7, 0.09, 0.9))
		_wheel(b)
		b.xf = Transform3D.IDENTITY)


static func _cart(b: G._B) -> void:
	var P := G.Mat.PLANKS
	var T := G.Mat.TIMBER
	_shafts(b, Vector3(-1.05, 0.58, 0.3))
	b.box(BED - Vector3(0, 0.05, 0), Vector3(BED_SIZE.x, 0.06, BED_SIZE.y), P)
	for s: float in [-1.0, 1.0]:
		var z := BED_SIZE.y * 0.5 * s
		b.tint = Color(0.92, 0.9, 0.86)
		b.box(BED + Vector3(0, 0.0, z), Vector3(BED_SIZE.x, 0.15, 0.05), P)
		b.tint = Color.WHITE
		b.box(BED + Vector3(0.02, 0.2, z), Vector3(BED_SIZE.x + 0.1, 0.1, 0.06), P)
		for x: float in [-0.58, 0.02, 0.6]:
			b.beam(BED + Vector3(x, -0.06, z * 1.06), BED + Vector3(x * 1.04, 0.38, z * 1.12), 0.035, 4, T)
	b.box(BED + Vector3(BED_SIZE.x * 0.5, 0, 0), Vector3(0.05, 0.27, BED_SIZE.y), P)
	b.box(BED + Vector3(-BED_SIZE.x * 0.5, 0, 0), Vector3(0.05, 0.14, BED_SIZE.y), P)
	b.beam(AXLE - Vector3(0, 0, 0.6), AXLE + Vector3(0, 0, 0.6), 0.055, 5, T)


## A disc of boards, a ledge across it (seen turning) and the hub.
static func _wheel(b: G._B) -> void:
	var z := Vector3(0, 0, 0.04)
	b.beam(-z, z, WHEEL_R, 12, G.Mat.TIMBER, G.Mat.PLANKS)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, -0.38, 0.05 * s), Vector3(0.1, 0.76, 0.03), G.Mat.TIMBER)
	b.beam(-z * 2.6, z * 2.6, 0.1, 6, G.Mat.DARK)


## The shafts from `from` (one side; the other mirrored) to the yoke on the
## ox's neck.
static func _shafts(b: G._B, from: Vector3) -> void:
	b.attached = true
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(from.x, from.y, from.z * s), Vector3(0.5, 0.66, 0.31 * s), 0.045, 4, G.Mat.TIMBER)
	b.beam(Vector3(0.42, 0.98, -0.36), Vector3(0.45, 1.0, 0.36), 0.055, 4, G.Mat.TIMBER)
	b.attached = false


static func _sledge(b: G._B) -> void:
	var P := G.Mat.PLANKS
	var T := G.Mat.TIMBER
	for s: float in [-1.0, 1.0]:
		var z := 0.36 * s
		b.beam(Vector3(-2.45, 0.09, z), Vector3(-1.05, 0.09, z), 0.085, 5, T)
		b.beam(Vector3(-1.09, 0.09, z), Vector3(-0.7, 0.46, z * 0.95), 0.08, 5, T)
		for x: float in [-2.3, -1.75, -1.2]:
			b.beam(Vector3(x, 0.1, z), Vector3(x, 0.34, z), 0.05, 4, T)
		for x: float in [-2.36, -1.12]:
			b.beam(Vector3(x, 0.3, z * 1.15), Vector3(x, 0.78, z * 1.3), 0.045, 4, T)
		b.beam(Vector3(-2.42, 0.62, z * 1.24), Vector3(-1.06, 0.64, z * 1.24), 0.04, 4, T)
	for i in 7:
		b.box(Vector3(-2.35 + i * 0.205, 0.32, b.rng.randf_range(-0.03, 0.03)), Vector3(0.18, 0.06, 0.92 + b.rng.randf_range(-0.06, 0.08)), P)
	_shafts(b, Vector3(-0.82, 0.36, 0.36))


## One unit of `res` standing on `at`.
static func _unit(b: G._B, res: String, at: Vector3) -> void:
	var r := b.rng
	var M := G.Mat
	var turn := r.randf_range(-0.25, 0.25)
	b.xf = Transform3D(Basis(Vector3.UP, turn), at)
	b.tint = Color.WHITE * r.randf_range(0.82, 1.0)
	b.tint.a = 1.0
	match res:
		"wood":
			b.xf = Transform3D(Basis(Vector3.UP, turn * 0.15), Vector3(at.x * 0.25, at.y + 0.09 + (0.0 if absf(at.x) < 0.3 else 0.1), at.z * 1.1 + at.x * 0.18))
			b.beam(Vector3(-0.62, 0, 0), Vector3(0.62, 0, 0), 0.095, 6, M.TIMBER, M.LOG_END)
		"reed":
			b.beam(Vector3(-0.36, 0.12, 0), Vector3(0.36, 0.13, 0), 0.13, 6, M.THATCH)
			b.beam(Vector3(-0.03, 0.125, 0), Vector3(0.03, 0.125, 0), 0.145, 6, M.TIMBER)
		"food":
			b.frustum(Vector3.ZERO, 0.19, 0.13, 0.2, 7, M.CLOTH)
			b.frustum(Vector3(0, 0.2, 0), 0.13, 0.03, 0.09, 7, M.CLOTH)
		"turf":
			b.box(Vector3.ZERO, Vector3(0.38, 0.09, 0.3), M.SOIL)
			b.box(Vector3(0.02, 0.09, 0), Vector3(0.38, 0.07, 0.3), M.TURF)
		"mud":
			b.prism(Vector3.ZERO, 0.18, 0.22, 8, M.PLANKS)
			b.prism(Vector3(0, 0.22, 0), 0.14, 0.03, 8, M.SOIL)
		"ore":
			b.tint = Color(0.8, 0.6, 0.48) * r.randf_range(0.85, 1.0)
			for i in 3:
				b.frustum(Vector3(r.randf_range(-0.12, 0.12), i * 0.05, r.randf_range(-0.08, 0.08)), 0.14, 0.05, 0.16, 5, M.STONE)
		"stone":
			b.box(Vector3.ZERO, Vector3(0.38, 0.25, 0.29), M.STONE)
		_: # tools and arms: in a crate
			b.box(Vector3.ZERO, Vector3(0.38, 0.24, 0.3), M.PLANKS)
			for x: float in [-0.14, 0.14]:
				b.box(Vector3(x, 0.0, 0), Vector3(0.05, 0.26, 0.33), M.TIMBER)
	b.tint = Color.WHITE
	b.xf = Transform3D.IDENTITY
