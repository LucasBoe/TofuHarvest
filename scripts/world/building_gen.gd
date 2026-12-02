class_name BuildingGen
extends RefCounted
## Procedural clan buildings. Each type differs in roof shape, footprint, wall
## treatment, outside clutter, silhouette and material quality, in a rough,
## hand-built material language: round logs, reed thatch, wattle weave, daub,
## turf, split shingles, hide.
##
## Meshes are built from flat surfaces. Each vertex carries:
##   COLOR.a  material id (Mat / 16), COLOR.rgb a tint,
##   UV       position on its surface in model units (y = 0 at a roof's eave),
##   UV2      the surface size - building.gdshader lays out logs, courses,
##            weave and ragged thatch edges from these, at world texel size.
## Keys: "kind/variant", e.g. "cottage/2" (WorldProps.model_mesh "gen://...").
## Models face +Z (entrance side), base at y = 0, centered on their core.
## Each mesh has meta "footprint" (Vector2, the core without clutter) for
## placement collision.

enum Mat { DAUB, PLANKS, LOGS_V, THATCH, SHINGLES, TURF, STONE, TIMBER, DARK, WINDOW, DOOR,
	WATTLE, HIDE, LOGS_H, LOG_END, FLAME }

const SHADER := preload("res://shaders/building.gdshader")

static var _cache: Dictionary = {}
static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		# Dark pixel outline (inverted hull, depth-tested).
		var outline := ShaderMaterial.new()
		outline.shader = preload("res://shaders/building_outline.gdshader")
		_material.next_pass = outline
	return _material


static func mesh(key: String) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var kind := key.split("/")[0]
	var b := _B.new()
	b.rng.seed = hash(key)
	match kind:
		"hall": _hall(b)
		"cottage": _cottage(b)
		"granary": _granary(b)
		"carpenter": _carpenter(b)
		"woodcutter": _woodcutter(b)
		"farmhouse": _farmhouse(b)
		"well": _well(b)
		"hay": _hay(b)
		"bench": _bench(b)
		_: _cottage(b)
	var m := b.commit(material())
	_cache[key] = m
	return m


# ---------------------------------------------------------------------------
# Recipes
# ---------------------------------------------------------------------------

## Lord's Hall: long log hall, steep shingle roof with a ridge beam and big
## crossed horns, a front deck with torches and banners, a bell post.
static func _hall(b: _B) -> void:
	var w := 2.0
	var d := 1.25
	var h := 0.86
	var y0 := 0.14
	var pitch := deg_to_rad(50)
	b.box(Vector3.ZERO, Vector3(w + 0.1, y0, d + 0.1), Mat.STONE)
	_walls(b, Vector3.ZERO, w, d, y0, h, Mat.LOGS_V)
	_gable_fill(b, Vector3.ZERO, w, d, y0, h, pitch, Mat.PLANKS)
	_corner_posts(b, w, d, h + 0.04, 0.06)
	var x1 := w * 0.5 + 0.24
	var ridge := _gable(b, Vector3(0, h, 0), -x1, x1, d, pitch, 0.22, Mat.SHINGLES, Mat.TIMBER, 0.08)
	b.beam(Vector3(-x1 - 0.06, ridge + 0.03, 0), Vector3(x1 + 0.06, ridge + 0.03, 0), 0.045, 6, Mat.TIMBER, Mat.LOG_END)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(0, h, 0), (x1 + 0.03) * e, d, pitch, 0.42, 0.5, 0.04)
	# Front deck, steps, wide glowing entrance, torches, banners.
	var fz := d * 0.5
	b.box(Vector3(0, 0, fz + 0.22), Vector3(1.3, y0, 0.44), Mat.PLANKS)
	b.box(Vector3(0, 0, fz + 0.52), Vector3(0.5, y0 * 0.5, 0.18), Mat.PLANKS)
	_rect_on(b, Vector3(0, y0, fz + 0.012), Vector3.RIGHT, Vector3.BACK, 0.5, 0.52, Mat.WINDOW)
	b.beam(Vector3(-0.3, y0, fz + 0.03), Vector3(-0.3, y0 + 0.6, fz + 0.03), 0.04, 4, Mat.TIMBER)
	b.beam(Vector3(0.3, y0, fz + 0.03), Vector3(0.3, y0 + 0.6, fz + 0.03), 0.04, 4, Mat.TIMBER)
	b.beam(Vector3(-0.36, y0 + 0.6, fz + 0.04), Vector3(0.36, y0 + 0.6, fz + 0.04), 0.04, 4, Mat.TIMBER)
	for x: float in [-0.6, 0.6]:
		_torch(b, Vector3(x, y0, fz + 0.38), 0.55)
		_rect_on(b, Vector3(x * 1.2, h - 0.36, fz + 0.02), Vector3.RIGHT, Vector3.BACK, 0.16, 0.34, Mat.HIDE)
	for x: float in [-0.75, 0.75]:
		_rect_on(b, Vector3(x * 0.72, y0 + 0.32, fz + 0.012), Vector3.RIGHT, Vector3.BACK, 0.14, 0.14, Mat.WINDOW)
	# Bell post at the back corner: the tallest thing in the village.
	var bx := -w * 0.5 - 0.22
	var bz := -d * 0.5 + 0.1
	for dz: float in [-0.13, 0.13]:
		b.beam(Vector3(bx, 0, bz + dz), Vector3(bx, 1.75, bz + dz), 0.035, 4, Mat.TIMBER)
	b.beam(Vector3(bx, 1.5, bz - 0.17), Vector3(bx, 1.5, bz + 0.17), 0.03, 4, Mat.TIMBER)
	b.frustum(Vector3(bx, 1.3, bz), 0.08, 0.04, 0.16, 8, Mat.DARK)
	_gable(b, Vector3(bx, 1.75, bz), -0.14, 0.14, 0.36, deg_to_rad(45), 0.06, Mat.SHINGLES, Mat.TIMBER, 0.04)
	b.footprint = Vector2(w + 0.1, d + 0.55)


## Cottage: tiny, square, steep A-frame of reed thatch almost to the ground,
## daub walls, crossed ridge sticks; gable front with a step.
static func _cottage(b: _B) -> void:
	var w := b.rng.randf_range(1.0, 1.15) # ridge length (turns into depth)
	var d := b.rng.randf_range(0.95, 1.05)
	var h := 0.42
	var y0 := 0.07
	var pitch := deg_to_rad(b.rng.randf_range(58, 63))
	# Built with the ridge along X, then turned so the gable faces +Z.
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5))
	b.box(Vector3.ZERO, Vector3(w + 0.06, y0, d + 0.06), Mat.STONE)
	_walls(b, Vector3.ZERO, w, d, y0, h, Mat.DAUB)
	_gable_fill(b, Vector3.ZERO, w, d, y0, h, pitch, Mat.DAUB)
	_corner_posts(b, w, d, h, 0.04)
	var x1 := w * 0.5 + 0.13
	_gable(b, Vector3(0, h, 0), -x1, x1, d, pitch, 0.18, Mat.THATCH, Mat.THATCH, 0.09)
	for e: float in [-1.0, 1.0]:
		_horns(b, Vector3(0, h, 0), (x1 + 0.02) * e, d, pitch, 0.25, 0.3, 0.025)
	var fx := w * 0.5 + 0.012
	_rect_on(b, Vector3(fx, y0, 0), Vector3.FORWARD, Vector3.RIGHT, 0.26, 0.5, Mat.DOOR)
	_rect_on(b, Vector3(fx, h + 0.22, 0), Vector3.FORWARD, Vector3.RIGHT, 0.12, 0.12, Mat.WINDOW)
	b.box(Vector3(w * 0.5 + 0.1, 0, 0), Vector3(0.16, 0.05, 0.34), Mat.PLANKS)
	if b.rng.randf() < 0.7:
		var cz := d * b.rng.randf_range(-0.2, 0.2)
		b.box(Vector3(-w * 0.2, 0, cz), Vector3(0.16, h + d * 0.5 * tan(pitch) * 0.85, 0.16), Mat.STONE)
	# Firewood along one side, a bucket by the door.
	var sz := d * 0.5 + 0.11
	_log_pile(b, Vector3(-0.05, 0, sz), Vector3.RIGHT, 0.5, 0.045, 3)
	b.frustum(Vector3(w * 0.5 + 0.16, 0, -0.28), 0.05, 0.065, 0.1, 7, Mat.PLANKS)
	b.footprint = Vector2(d + 0.06, w + 0.2)


## Granary: round wattle drum on stilts under a cone of thatch, ramp, baskets.
static func _granary(b: _B) -> void:
	var r := b.rng.randf_range(0.48, 0.53)
	var sh := 0.3
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var p := Vector3(cos(a), 0, sin(a)) * r * 0.78
		b.beam(p, p + Vector3(0, sh + 0.02, 0), 0.04, 4, Mat.TIMBER)
	b.prism(Vector3(0, sh, 0), r + 0.06, 0.05, 12, Mat.PLANKS)
	b.frustum(Vector3(0, sh + 0.05, 0), r, r * 1.04, 0.52, 12, Mat.WATTLE)
	b.frustum(Vector3(0, sh + 0.55, 0), r * 1.06, r * 1.06, 0.05, 12, Mat.TIMBER)
	b.frustum(Vector3(0, sh + 0.56, 0), r + 0.3, 0.0, 0.74, 12, Mat.THATCH)
	b.beam(Vector3(0, sh + 1.2, 0), Vector3(0, sh + 1.42, 0), 0.03, 4, Mat.TIMBER)
	_rect_on(b, Vector3(0, sh + 0.07, r + 0.02), Vector3.RIGHT, Vector3.BACK, 0.22, 0.3, Mat.DOOR)
	b.beam(Vector3(0, 0.02, r + 0.6), Vector3(0, sh + 0.02, r + 0.06), 0.09, 4, Mat.PLANKS)
	b.frustum(Vector3(r + 0.15, 0, r * 0.5), 0.08, 0.11, 0.16, 8, Mat.WATTLE)
	b.frustum(Vector3(r + 0.05, 0, r * 0.85), 0.06, 0.09, 0.13, 8, Mat.WATTLE)
	b.footprint = Vector2(r * 2.0 + 0.1, r * 2.0 + 0.1)


## Carpenter: wide open shed on posts, roof half shingles / half hide tarp,
## workbench, sawhorse and plank stack, a tall crane gantry with a hook.
static func _carpenter(b: _B) -> void:
	var w := 1.5
	var d := 0.95
	var h := 0.78
	var pitch := deg_to_rad(28)
	b.box(Vector3.ZERO, Vector3(w, 0.05, d), Mat.PLANKS)
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			b.beam(Vector3(x, 0, z), Vector3(x, h, z), 0.035, 4, Mat.TIMBER)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(-w * 0.5, h, d * 0.5 * s), Vector3(w * 0.5, h, d * 0.5 * s), 0.03, 4, Mat.TIMBER)
	# Low plank wall at the back (both sides visible).
	_rect_on(b, Vector3(0, 0.05, -d * 0.5 + 0.01), Vector3.RIGHT, Vector3.BACK, w, h * 0.55, Mat.PLANKS)
	_rect_on(b, Vector3(0, 0.05, -d * 0.5 - 0.01), Vector3.LEFT, Vector3.FORWARD, w, h * 0.55, Mat.PLANKS)
	_gable(b, Vector3(0, h, 0), -w * 0.5 - 0.12, 0.04, d, pitch, 0.12, Mat.SHINGLES, Mat.TIMBER, 0.05)
	_gable(b, Vector3(0, h - 0.015, 0), 0.04, w * 0.5 + 0.14, d, pitch, 0.16, Mat.HIDE, Mat.HIDE, 0.015)
	# Workbench and sawhorse.
	b.box(Vector3(-0.3, 0.24, -0.12), Vector3(0.62, 0.05, 0.24), Mat.PLANKS)
	for x: float in [-0.56, -0.04]:
		for z: float in [-0.21, -0.03]:
			b.beam(Vector3(x, 0.05, z), Vector3(x, 0.24, z), 0.02, 4, Mat.TIMBER)
	b.beam(Vector3(0.2, 0.2, d * 0.5 + 0.22), Vector3(0.62, 0.2, d * 0.5 + 0.22), 0.03, 4, Mat.TIMBER)
	for x: float in [0.26, 0.56]:
		b.beam(Vector3(x, 0, d * 0.5 + 0.13), Vector3(x, 0.2, d * 0.5 + 0.22), 0.016, 4, Mat.TIMBER)
		b.beam(Vector3(x, 0, d * 0.5 + 0.31), Vector3(x, 0.2, d * 0.5 + 0.22), 0.016, 4, Mat.TIMBER)
	# Plank stack.
	for i in 4:
		var y := 0.03 * i
		b.box(Vector3(w * 0.5 + 0.22, y, 0.0), Vector3(0.14, 0.03, 0.7) if i % 2 == 0 else Vector3(0.18, 0.03, 0.66), Mat.PLANKS)
	# Crane gantry with rope and hook.
	var gx := -w * 0.5 - 0.22
	for z: float in [-0.25, 0.25]:
		b.beam(Vector3(gx, 0, z), Vector3(gx, 1.45, z), 0.035, 4, Mat.TIMBER)
	b.beam(Vector3(gx, 1.45, -0.3), Vector3(gx, 1.45, 0.3), 0.035, 4, Mat.TIMBER)
	b.beam(Vector3(gx, 1.45, 0.0), Vector3(gx + 0.55, 1.45, 0.0), 0.035, 4, Mat.TIMBER)
	b.beam(Vector3(gx + 0.5, 1.45, 0.0), Vector3(gx + 0.5, 1.05, 0.0), 0.008, 4, Mat.DARK)
	b.box(Vector3(gx + 0.5, 0.98, 0.0), Vector3(0.07, 0.07, 0.07), Mat.TIMBER)
	_torch(b, Vector3(w * 0.5 + 0.06, 0, d * 0.5 + 0.06), 0.62)
	b.footprint = Vector2(w + 0.1, d + 0.1)


## Woodcutter: low lean-to of horizontal logs, open front, log pyramids,
## a chopping block with an axe.
static func _woodcutter(b: _B) -> void:
	var w := 1.25
	var d := 0.85
	var hb := 0.92
	var hf := 0.55
	var zb := -d * 0.5
	var zf := d * 0.5
	b.box(Vector3.ZERO, Vector3(w, 0.04, d), Mat.PLANKS)
	_rect_on(b, Vector3(0, 0.04, zb + 0.01), Vector3.RIGHT, Vector3.BACK, w, hb - 0.04, Mat.LOGS_H)
	_rect_on(b, Vector3(0, 0.04, zb - 0.01), Vector3.LEFT, Vector3.FORWARD, w, hb - 0.04, Mat.LOGS_H)
	# Left side wall (trapezoid), both faces.
	for s: float in [1.0, -1.0]:
		var x := -w * 0.5 + 0.01 * s
		b.poly([Vector3(x, 0.04, zb), Vector3(x, 0.04, zf), Vector3(x, hf, zf), Vector3(x, hb, zb)],
			[Vector2(0, 0), Vector2(d, 0), Vector2(d, hf), Vector2(0, hb)], Vector3(s, 0, 0), Vector2(d, hb), Mat.LOGS_H)
	for x: float in [-w * 0.5, w * 0.5]:
		b.beam(Vector3(x, 0, zf), Vector3(x, hf, zf), 0.04, 5, Mat.TIMBER, Mat.LOG_END)
	_lean(b, -w * 0.5 - 0.12, w * 0.5 + 0.12, zb - 0.1, hb + 0.06, zf + 0.2, hf - 0.05, Mat.SHINGLES, Mat.TIMBER)
	# Log pyramids on both sides, a pile inside, chopping block + axe.
	_log_pile(b, Vector3(w * 0.5 + 0.2, 0, 0.0), Vector3.BACK, 0.75, 0.06, 3)
	_log_pile(b, Vector3(-w * 0.5 - 0.18, 0, 0.15), Vector3.BACK, 0.55, 0.05, 2)
	_log_pile(b, Vector3(0.0, 0.04, zb + 0.15), Vector3.RIGHT, 0.9, 0.05, 3)
	var cb := Vector3(0.25, 0, zf + 0.3)
	b.prism(cb, 0.1, 0.14, 8, Mat.TIMBER)
	b.prism(cb + Vector3(0, 0.14, 0), 0.1, 0.005, 8, Mat.LOG_END)
	b.beam(cb + Vector3(0.0, 0.14, 0.0), cb + Vector3(0.12, 0.36, 0.06), 0.012, 4, Mat.TIMBER)
	b.box(cb + Vector3(0.0, 0.13, 0.0), Vector3(0.09, 0.05, 0.02), Mat.DARK)
	b.footprint = Vector2(w + 0.1, d + 0.2)


## Farmhouse: long and low, daub between timber posts, heavy turf roof,
## stone chimney, clay oven dome at one end, vegetable bed in front.
static func _farmhouse(b: _B) -> void:
	var w := b.rng.randf_range(1.8, 1.95)
	var d := 1.05
	var h := 0.58
	var y0 := 0.1
	var pitch := deg_to_rad(33)
	b.box(Vector3.ZERO, Vector3(w + 0.08, y0, d + 0.08), Mat.STONE)
	_walls(b, Vector3.ZERO, w, d, y0, h, Mat.DAUB)
	_gable_fill(b, Vector3.ZERO, w, d, y0, h, pitch, Mat.DAUB)
	_corner_posts(b, w, d, h, 0.045)
	for x: float in [-w / 6.0, w / 6.0]:
		for s: float in [-1.0, 1.0]:
			b.beam(Vector3(x, y0, (d * 0.5 + 0.01) * s), Vector3(x, h, (d * 0.5 + 0.01) * s), 0.03, 4, Mat.TIMBER)
	var x1 := w * 0.5 + 0.16
	var ridge := _gable(b, Vector3(0, h, 0), -x1, x1, d, pitch, 0.17, Mat.TURF, Mat.TURF, 0.12)
	b.box(Vector3(-w * 0.32, 0, -0.1), Vector3(0.2, ridge + 0.22, 0.2), Mat.STONE)
	var fz := d * 0.5 + 0.012
	_rect_on(b, Vector3(-w * 0.15, y0, fz), Vector3.RIGHT, Vector3.BACK, 0.26, 0.42, Mat.DOOR)
	_rect_on(b, Vector3(w * 0.2, y0 + 0.17, fz), Vector3.RIGHT, Vector3.BACK, 0.16, 0.14, Mat.WINDOW)
	_rect_on(b, Vector3(-w * 0.38, y0 + 0.17, fz), Vector3.RIGHT, Vector3.BACK, 0.14, 0.14, Mat.WINDOW)
	# Clay oven dome against the east gable.
	var ov := Vector3(w * 0.5 + 0.3, 0, 0.1)
	var rings := [[0.26, 0.0], [0.26, 0.1], [0.21, 0.22], [0.12, 0.3], [0.0, 0.34]]
	for i in rings.size() - 1:
		b.frustum(ov + Vector3(0, rings[i][1], 0), rings[i][0], rings[i + 1][0], rings[i + 1][1] - rings[i][1], 9, Mat.DAUB)
	_rect_on(b, ov + Vector3(0, 0.02, 0.255), Vector3.RIGHT, Vector3.BACK, 0.13, 0.12, Mat.DARK)
	# Vegetable bed: soil strip with rows of greens.
	var gz := d * 0.5 + 0.3
	b.tint = Color(0.55, 0.42, 0.32)
	b.box(Vector3(w * 0.12, 0, gz), Vector3(1.1, 0.035, 0.32), Mat.DAUB)
	b.tint = Color.WHITE
	for row in 2:
		for i in 6:
			var p := Vector3(w * 0.12 - 0.45 + i * 0.18 + b.rng.randf_range(-0.02, 0.02), 0.03, gz - 0.07 + row * 0.14)
			b.box(p, Vector3(0.07, b.rng.randf_range(0.04, 0.08), 0.07), Mat.TURF)
	b.footprint = Vector2(w + 0.1, d + 0.1)


## Well: stone ring with a shadoof (counterweighted sweep beam) and bucket.
static func _well(b: _B) -> void:
	var r := 0.3
	b.prism(Vector3.ZERO, r, 0.3, 9, Mat.STONE)
	b.prism(Vector3(0, 0.3, 0), r * 0.75, 0.005, 9, Mat.DARK)
	b.box(Vector3(0, 0, r + 0.12), Vector3(0.5, 0.03, 0.2), Mat.PLANKS)
	var px := -r - 0.18
	b.beam(Vector3(px, 0, 0), Vector3(px, 0.85, 0), 0.04, 5, Mat.TIMBER, Mat.LOG_END)
	var tip := Vector3(0.35, 1.15, 0.0)
	var tail := Vector3(-0.95, 0.42, 0.0)
	b.beam(tail, tip, 0.025, 4, Mat.TIMBER)
	b.box(tail + Vector3(0, -0.12, 0), Vector3(0.12, 0.12, 0.12), Mat.STONE)
	b.beam(tip, Vector3(0.12, 0.45, 0.0), 0.006, 4, Mat.DARK)
	b.frustum(Vector3(0.12, 0.36, 0.0), 0.05, 0.065, 0.09, 7, Mat.PLANKS)
	b.footprint = Vector2(r * 2.0 + 0.1, r * 2.0 + 0.1)


## A split-log bench on two stumps.
static func _bench(b: _B) -> void:
	for x: float in [-0.28, 0.28]:
		b.prism(Vector3(x, 0, 0), 0.07, 0.14, 6, Mat.LOGS_H)
	b.beam(Vector3(-0.42, 0.17, 0), Vector3(0.42, 0.17, 0), 0.05, 6, Mat.LOGS_H, Mat.LOG_END)
	b.footprint = Vector2(0.9, 0.2)


static func _hay(b: _B) -> void:
	var rings := [[0.32, 0.0], [0.34, 0.16], [0.26, 0.34], [0.0, 0.5]]
	for i in rings.size() - 1:
		b.frustum(Vector3(0, rings[i][1], 0), rings[i][0], rings[i + 1][0], rings[i + 1][1] - rings[i][1], 9, Mat.THATCH)
	b.footprint = Vector2(0.6, 0.6)


# ---------------------------------------------------------------------------
# Parts
# ---------------------------------------------------------------------------

## Four walls of a w x d body from y0 to h (long sides along X).
static func _walls(b: _B, at: Vector3, w: float, d: float, y0: float, h: float, mat: int) -> void:
	var hh := h - y0
	b.rect(at + Vector3(-w * 0.5, y0, d * 0.5), Vector3.RIGHT, Vector3.UP, w, hh, Vector3.BACK, mat)
	b.rect(at + Vector3(w * 0.5, y0, -d * 0.5), Vector3.LEFT, Vector3.UP, w, hh, Vector3.FORWARD, mat)
	b.rect(at + Vector3(w * 0.5, y0, d * 0.5), Vector3.FORWARD, Vector3.UP, d, hh, Vector3.RIGHT, mat)
	b.rect(at + Vector3(-w * 0.5, y0, -d * 0.5), Vector3.BACK, Vector3.UP, d, hh, Vector3.LEFT, mat)


## Gable triangles above the walls at both X ends.
static func _gable_fill(b: _B, at: Vector3, w: float, d: float, y0: float, h: float, pitch: float, mat: int) -> void:
	var rh := d * 0.5 * tan(pitch)
	var hh := h - y0
	for s: float in [1.0, -1.0]:
		var x := at.x + w * 0.5 * s
		b.poly([Vector3(x, h, at.z + d * 0.5), Vector3(x, h, at.z - d * 0.5), Vector3(x, h + rh, at.z)],
			[Vector2(0, hh), Vector2(d, hh), Vector2(d * 0.5, hh + rh)], Vector3(s, 0, 0), Vector2(d, hh + rh), mat)


static func _corner_posts(b: _B, w: float, d: float, h: float, r: float) -> void:
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-d * 0.5, d * 0.5]:
			b.beam(Vector3(x, 0, z), Vector3(x, h, z), r, 4, Mat.TIMBER)


## Gable roof over walls ending at `at.y`, ridge along X from x0 to x1.
## `under` is the material of the underside / edges (the roof material
## itself for thatch and turf, so their ragged eaves stay consistent).
## Returns the ridge height (model space).
static func _gable(b: _B, at: Vector3, x0: float, x1: float, d: float, pitch: float, over: float,
		mat: int, under: int, t := 0.07) -> float:
	var rh := d * 0.5 * tan(pitch)
	var oz := d * 0.5 + over
	var drop := over * tan(pitch)
	var slope := Vector2(oz, rh + drop).length()
	var l := x1 - x0
	var down := Vector3(0, -t, 0)
	for s: float in [1.0, -1.0]:
		var el := at + Vector3(x0, -drop, oz * s)
		var er := at + Vector3(x1, -drop, oz * s)
		var rr := at + Vector3(x1, rh, 0)
		var rl := at + Vector3(x0, rh, 0)
		var nrm := Vector3(0, oz, (rh + drop) * s).normalized()
		var uv := [Vector2(0, 0), Vector2(l, 0), Vector2(l, slope), Vector2(0, slope)]
		b.quad([el, er, rr, rl], uv, nrm, Vector2(l, slope), mat)
		b.quad([el + down, er + down, rr + down, rl + down], uv, -nrm, Vector2(l, slope), under)
		b.quad([el + down, er + down, er, el], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
			Vector3(0, 0, s), Vector2(l, t), under)
		for e: float in [x0, x1]:
			var a := at + Vector3(e, -drop, oz * s)
			var c := at + Vector3(e, rh, 0)
			b.quad([a + down, c + down, c, a], [Vector2(0, 0), Vector2(slope, 0), Vector2(slope, t), Vector2(0, t)],
				Vector3(signf(e), 0, 0), Vector2(slope, t), under)
	return at.y + rh


## Crossed sticks at a gable end: both roof slopes extended past the ridge.
static func _horns(b: _B, at: Vector3, x: float, d: float, pitch: float, k_down: float, k_up: float, r: float) -> void:
	var rh := d * 0.5 * tan(pitch)
	var ridge := at + Vector3(x, rh + r, 0)
	var l := Vector2(d * 0.5, rh).length()
	for s: float in [1.0, -1.0]:
		var dn := Vector3(0, -rh, d * 0.5 * s).normalized()
		b.beam(ridge + dn * l * k_down, ridge - dn * l * k_up, r, 4, Mat.TIMBER)


## Single roof slope along X, high edge at (z_hi, y_hi), low eave at (z_lo, y_lo).
static func _lean(b: _B, x0: float, x1: float, z_hi: float, y_hi: float, z_lo: float, y_lo: float,
		mat: int, under: int, t := 0.06) -> void:
	var slope := Vector2(z_lo - z_hi, y_hi - y_lo).length()
	var l := x1 - x0
	var lo_l := Vector3(x0, y_lo, z_lo)
	var lo_r := Vector3(x1, y_lo, z_lo)
	var hi_r := Vector3(x1, y_hi, z_hi)
	var hi_l := Vector3(x0, y_hi, z_hi)
	var nrm := Vector3(0, z_lo - z_hi, y_hi - y_lo).normalized()
	var uv := [Vector2(0, 0), Vector2(l, 0), Vector2(l, slope), Vector2(0, slope)]
	var down := Vector3(0, -t, 0)
	b.quad([lo_l, lo_r, hi_r, hi_l], uv, nrm, Vector2(l, slope), mat)
	b.quad([lo_l + down, lo_r + down, hi_r + down, hi_l + down], uv, -nrm, Vector2(l, slope), under)
	b.quad([lo_l + down, lo_r + down, lo_r, lo_l], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
		Vector3.BACK, Vector2(l, t), under)
	b.quad([hi_l + down, hi_r + down, hi_r, hi_l], [Vector2(0, 0), Vector2(l, 0), Vector2(l, t), Vector2(0, t)],
		Vector3.FORWARD, Vector2(l, t), under)


## Flat rectangle centered (horizontally) on `bottom`, on a face with normal nn.
static func _rect_on(b: _B, bottom: Vector3, along: Vector3, nn: Vector3, w: float, h: float, mat: int) -> void:
	b.rect(bottom - along * w * 0.5, along, Vector3.UP, w, h, nn, mat)


## Stacked logs lying along `axis` (pyramid of `rows`), centered on `at`.
static func _log_pile(b: _B, at: Vector3, axis: Vector3, length: float, r: float, rows: int) -> void:
	var side := axis.cross(Vector3.UP).normalized()
	for row in rows:
		var n := rows - row
		for i in n:
			var off := side * (float(i) - (n - 1) * 0.5) * r * 2.05 + Vector3(0, r + row * r * 1.75, 0)
			var jit := axis * b.rng.randf_range(-0.03, 0.03)
			b.beam(at + off + jit - axis * length * 0.5, at + off + jit + axis * length * 0.5, r, 6, Mat.LOGS_H, Mat.LOG_END)


static func _torch(b: _B, at: Vector3, h: float) -> void:
	b.beam(at, at + Vector3(0, h, 0), 0.02, 4, Mat.TIMBER)
	b.box(at + Vector3(0, h, 0), Vector3(0.05, 0.07, 0.05), Mat.FLAME)


# ---------------------------------------------------------------------------
# Builder
# ---------------------------------------------------------------------------

class _B:
	var rng := RandomNumberGenerator.new()
	var xf := Transform3D.IDENTITY
	var tint := Color.WHITE
	var footprint := Vector2.ONE
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()

	## One triangle facing `nn` (winding fixed to Godot's front face).
	func tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, nn: Vector3, size: Vector2, mat: int) -> void:
		a = xf * a
		b = xf * b
		c = xf * c
		nn = (xf.basis * nn).normalized()
		if (b - a).cross(c - a).dot(nn) > 0.0:
			var t := b
			b = c
			c = t
			var tu := ub
			ub = uc
			uc = tu
		var cc := Color(tint.r, tint.g, tint.b, (float(mat) + 0.5) / 16.0)
		for p: Array in [[a, ua], [b, ub], [c, uc]]:
			v.append(p[0])
			n.append(nn)
			uv.append(p[1])
			uv2.append(size)
			col.append(cc)

	func quad(p: Array, u: Array, nn: Vector3, size: Vector2, mat: int) -> void:
		tri(p[0], p[1], p[2], u[0], u[1], u[2], nn, size, mat)
		tri(p[0], p[2], p[3], u[0], u[2], u[3], nn, size, mat)

	func poly(p: Array, u: Array, nn: Vector3, size: Vector2, mat: int) -> void:
		for i in range(1, p.size() - 1):
			tri(p[0], p[i], p[i + 1], u[0], u[i], u[i + 1], nn, size, mat)

	## Rectangle from `o` along ax (w) and ay (h).
	func rect(o: Vector3, ax: Vector3, ay: Vector3, w: float, h: float, nn: Vector3, mat: int) -> void:
		quad([o, o + ax * w, o + ax * w + ay * h, o + ay * h],
			[Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)], nn, Vector2(w, h), mat)

	## Box standing on `c` (bottom center): 4 sides + top.
	func box(c: Vector3, s: Vector3, mat: int) -> void:
		var hx := s.x * 0.5
		var hz := s.z * 0.5
		rect(c + Vector3(-hx, 0, hz), Vector3.RIGHT, Vector3.UP, s.x, s.y, Vector3.BACK, mat)
		rect(c + Vector3(hx, 0, -hz), Vector3.LEFT, Vector3.UP, s.x, s.y, Vector3.FORWARD, mat)
		rect(c + Vector3(hx, 0, hz), Vector3.FORWARD, Vector3.UP, s.z, s.y, Vector3.RIGHT, mat)
		rect(c + Vector3(-hx, 0, -hz), Vector3.BACK, Vector3.UP, s.z, s.y, Vector3.LEFT, mat)
		rect(c + Vector3(-hx, s.y, hz), Vector3.RIGHT, Vector3.FORWARD, s.x, s.z, Vector3.UP, mat)

	## n-sided prism from a to e (posts, beams, logs) with end caps.
	func beam(a: Vector3, e: Vector3, r: float, sides: int, mat: int, cap_mat := -1) -> void:
		var dv := e - a
		var l := dv.length()
		if l < 1e-4:
			return
		var dir := dv / l
		var ref := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		var ux := dir.cross(ref).normalized()
		var uy := ux.cross(dir).normalized()
		var seg := TAU * r / sides
		var off := PI / sides
		var cm := mat if cap_mat < 0 else cap_mat
		for i in sides:
			var a0 := TAU * i / sides + off
			var a1 := TAU * (i + 1) / sides + off
			var o0 := (ux * cos(a0) + uy * sin(a0)) * r
			var o1 := (ux * cos(a1) + uy * sin(a1)) * r
			var am := (a0 + a1) * 0.5
			quad([a + o0, a + o1, e + o1, e + o0],
				[Vector2(seg * i, 0), Vector2(seg * (i + 1), 0), Vector2(seg * (i + 1), l), Vector2(seg * i, l)],
				ux * cos(am) + uy * sin(am), Vector2(seg * sides, l), mat)
			var c0 := Vector2(r, r) + Vector2(cos(a0), sin(a0)) * r
			var c1 := Vector2(r, r) + Vector2(cos(a1), sin(a1)) * r
			tri(a, a + o0, a + o1, Vector2(r, r), c0, c1, -dir, Vector2(r * 2, r * 2), cm)
			tri(e, e + o0, e + o1, Vector2(r, r), c0, c1, dir, Vector2(r * 2, r * 2), cm)

	## Upright prism (n sides) with a top cap.
	func prism(c: Vector3, r: float, h: float, sides: int, mat: int) -> void:
		frustum(c, r, r, h, sides, mat)
		var top := c + Vector3(0, h, 0)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			tri(top, top + Vector3(cos(a0), 0, sin(a0)) * r, top + Vector3(cos(a1), 0, sin(a1)) * r,
				Vector2(r, r), Vector2(r, r) + Vector2(cos(a0), sin(a0)) * r, Vector2(r, r) + Vector2(cos(a1), sin(a1)) * r,
				Vector3.UP, Vector2(r * 2, r * 2), mat)

	## Side of an upright frustum (r1 = 0: cone). UV y runs up from the base.
	func frustum(c: Vector3, r0: float, r1: float, h: float, sides: int, mat: int) -> void:
		var circ := TAU * maxf(r0, r1)
		var seg := circ / sides
		var sl := Vector2(h, r0 - r1).length()
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var am := (a0 + a1) * 0.5
			var nn := (Vector3(cos(am), 0, sin(am)) * h + Vector3(0, r0 - r1, 0)).normalized()
			var top := c + Vector3(0, h, 0)
			var u0 := seg * i
			quad([c + d0 * r0, c + d1 * r0, top + d1 * r1, top + d0 * r1],
				[Vector2(u0, 0), Vector2(u0 + seg, 0), Vector2(u0 + seg, sl), Vector2(u0, sl)], nn, Vector2(circ, sl), mat)

	## Normals averaged over coincident vertices (stored as tangents): the
	## outline hull is pushed out along these, so corners don't open up.
	func _smooth_normals() -> PackedFloat32Array:
		var sums := {}
		for i in v.size():
			var key := Vector3i((v[i] * 1000.0).round())
			sums[key] = sums.get(key, Vector3.ZERO) + n[i]
		var out := PackedFloat32Array()
		out.resize(v.size() * 4)
		for i in v.size():
			var s: Vector3 = sums[Vector3i((v[i] * 1000.0).round())]
			var m := s.normalized() if s.length_squared() > 1e-8 else n[i]
			out[i * 4] = m.x
			out[i * 4 + 1] = m.y
			out[i * 4 + 2] = m.z
			out[i * 4 + 3] = 1.0
		return out

	func commit(m: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TANGENT] = _smooth_normals()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, m)
		mesh.set_meta("footprint", footprint)
		return mesh
