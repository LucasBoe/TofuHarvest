extends RefCounted
## The stone tower (BuildingGen "stone_tower", its recipe; the user's hill
## quest, 2026-12-21): a small watch tower of dressed stone (Mat.ASHLAR), thin
## and tall, a door at its foot toward the camera and
## room for two archers on top (StoneTowers makes that top climbable: where,
## in the mesh's metas "deck", "stands" and "door", model units).

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat


## Which of the three looks it has (0 hoarded, 1 round, 2 timber top).
const LOOK := 0


static func build(b: G._B, variant := LOOK) -> void:
	match variant:
		1: _round(b)
		2: _timber_top(b)
		_: _hoarded(b)


## A square shaft of fieldstone (the material draws the courses), a plinth
## at its foot and a band below the top; slits on its faces.
static func _shaft(b: G._B, w0: float, w1: float, h: float) -> void:
	b.box(Vector3(0, -0.05, 0), Vector3(w0 + 0.08, 0.17, w0 + 0.08), M.ASHLAR)
	b.box(Vector3(0, 0, 0), Vector3(w0, h * 0.5, w0), M.ASHLAR)
	b.box(Vector3(0, h * 0.5, 0), Vector3(w1, h * 0.5, w1), M.ASHLAR)
	b.box(Vector3(0, h * 0.5 - 0.02, 0), Vector3(w0 + 0.02, 0.06, w0 + 0.02), M.ASHLAR)
	_door(b, w0)
	for y: float in [h * 0.62, h * 0.86]:
		b.box(Vector3(0.0, y, w1 * 0.5 + 0.004), Vector3(0.045, 0.18, 0.02), M.DARK)
		b.box(Vector3(w1 * 0.5 + 0.004, y + 0.06, 0.0), Vector3(0.02, 0.18, 0.045), M.DARK)


static func _door(b: G._B, w: float) -> void:
	var z := w * 0.5
	b.box(Vector3(0, 0, z + 0.004), Vector3(0.2, 0.34, 0.02), M.DOOR)
	b.box(Vector3(0, 0.34, z + 0.012), Vector3(0.28, 0.06, 0.04), M.ASHLAR)
	for sx: float in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.12, 0, z + 0.012), Vector3(0.05, 0.34, 0.04), M.ASHLAR)
	b.box(Vector3(0, 0, z + 0.07), Vector3(0.3, 0.05, 0.12), M.ASHLAR)
	b.meta["door"] = Vector3(0, 0, z + 0.2)


## Where they stand on top (x, z) and how high.
static func _stands(b: G._B, deck: float, half: float) -> void:
	b.meta["deck"] = deck
	b.meta["stands"] = PackedVector2Array([Vector2(-half, half * 0.35), Vector2(half, half * 0.35)])


## A: square, a timber hoarding round its top, open.
static func _hoarded(b: G._B) -> void:
	var h := 2.35
	_shaft(b, 0.62, 0.54, h)
	b.footprint = Vector2(0.75, 0.75)
	var d := 0.98
	# Brackets, then the deck of boards out over them.
	for k in 4:
		var q := Basis(Vector3.UP, PI * 0.5 * k)
		for x: float in [-0.18, 0.18]:
			b.beam(q * Vector3(x, h - 0.2, 0.25), q * Vector3(x, h, d * 0.5), 0.022, 4, M.TIMBER)
	b.box(Vector3(0, h, 0), Vector3(d, 0.045, d), M.PLANKS)
	# A boarded parapet round it, posts at the corners; open to the sky (the
	# user, 2026-12-21: look A without its roof).
	for k in 4:
		var q := Basis(Vector3.UP, PI * 0.5 * k)
		b.xf = Transform3D(q, Vector3.ZERO)
		b.box(Vector3(0, h + 0.045, d * 0.5 - 0.015), Vector3(d, 0.2, 0.03), M.PLANKS)
		b.xf = Transform3D.IDENTITY
		b.beam(q * Vector3(-d * 0.5 + 0.02, h, d * 0.5 - 0.02), q * Vector3(-d * 0.5 + 0.02, h + 0.3, d * 0.5 - 0.02), 0.02, 4, M.TIMBER)
		b.beam(q * Vector3(-d * 0.5, h + 0.25, d * 0.5 - 0.005), q * Vector3(d * 0.5, h + 0.25, d * 0.5 - 0.005), 0.016, 4, M.TIMBER)
	_stands(b, h + 0.045, 0.3)


## B: round, a ring of corbels and battlements, open to the sky.
static func _round(b: G._B) -> void:
	var h := 2.4
	b.frustum(Vector3(0, -0.05, 0), 0.41, 0.4, 0.17, 10, M.ASHLAR)
	b.frustum(Vector3.ZERO, 0.36, 0.31, h, 10, M.ASHLAR)
	b.frustum(Vector3(0, h - 0.2, 0), 0.31, 0.56, 0.22, 10, M.ASHLAR)
	b.prism(Vector3(0, h + 0.02, 0), 0.56, 0.04, 10, M.ASHLAR)
	for i in 10:
		if i % 2 == 0:
			var a := TAU * (i + 0.5) / 10.0
			b.xf = Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 0.51, h + 0.06, sin(a) * 0.51))
			b.box(Vector3.ZERO, Vector3(0.26, 0.2, 0.09), M.ASHLAR)
			b.xf = Transform3D.IDENTITY
	b.footprint = Vector2(0.85, 0.85)
	_door(b, 0.68)
	for y: float in [1.1, 1.8]:
		b.box(Vector3(0, y, 0.335), Vector3(0.045, 0.2, 0.02), M.DARK)
	b.beam(Vector3(0.12, h + 0.06, -0.36), Vector3(0.12, h + 0.8, -0.36), 0.014, 4, M.TIMBER)
	b.tint = Color(0.62, 0.3, 0.24)
	b.box(Vector3(0.24, h + 0.6, -0.36), Vector3(0.22, 0.16, 0.008), M.CLOTH)
	b.tint = Color.WHITE
	_stands(b, h + 0.06, 0.31)


## C: a stone foot, a timber frame up from it, a lookout of boards on top
## under a thatch cap.
static func _timber_top(b: G._B) -> void:
	var s := 1.15
	_shaft(b, 0.72, 0.66, s)
	var h := 2.4
	var w := 0.6
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-w * 0.5, w * 0.5]:
			b.beam(Vector3(x, s, z), Vector3(x * 0.92, h, z * 0.92), 0.03, 4, M.TIMBER)
	for y: float in [s + 0.05, h - 0.05]:
		for k in 4:
			var q := Basis(Vector3.UP, PI * 0.5 * k)
			b.beam(q * Vector3(-w * 0.5, y, w * 0.47), q * Vector3(w * 0.5, y, w * 0.47), 0.02, 4, M.TIMBER)
	for k in 4: # (crossed braces)
		var q := Basis(Vector3.UP, PI * 0.5 * k)
		b.beam(q * Vector3(-w * 0.46, s + 0.06, w * 0.46), q * Vector3(w * 0.44, h - 0.06, w * 0.44), 0.015, 4, M.TIMBER)
		b.beam(q * Vector3(w * 0.46, s + 0.06, w * 0.46), q * Vector3(-w * 0.44, h - 0.06, w * 0.44), 0.015, 4, M.TIMBER)
	var d := 0.9
	b.box(Vector3(0, h, 0), Vector3(d, 0.045, d), M.PLANKS)
	for k in 4:
		var q := Basis(Vector3.UP, PI * 0.5 * k)
		b.xf = Transform3D(q, Vector3.ZERO)
		b.box(Vector3(0, h + 0.045, d * 0.5 - 0.015), Vector3(d, 0.22, 0.03), M.WATTLE)
		b.xf = Transform3D.IDENTITY
		b.beam(q * Vector3(-d * 0.5 + 0.02, h, d * 0.5 - 0.02), q * Vector3(-d * 0.5 + 0.02, h + 0.6, d * 0.5 - 0.02), 0.018, 4, M.TIMBER)
	G._hip(b, Vector3(0, h + 0.6, 0), d, d, 0.9, 0.08, M.THATCH, M.TIMBER)
	b.footprint = Vector2(0.8, 0.8)
	_stands(b, h + 0.045, 0.2)
