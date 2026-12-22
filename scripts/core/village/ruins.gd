class_name Ruins
extends RefCounted
## A burned building's remains (Village.ruined): a patch of ash where it
## stood, its corner posts burned down to stumps or charred stakes, beams
## fallen across the ash or propped up on it, charred plank ends, the odd
## ember still glowing. One mesh per ruin, built in its own place and turn
## (local space: x across, z deep, y up from the ground) from the
## building's footprint (size).

## Charred wood, ash and the wood's burned ends (the buildings' material,
## recoloured; light wrapped further round, so the charred sides keep some
## form instead of going black).
const CHAR := Color(0.1, 0.085, 0.072)
const ASH := Color(0.3, 0.29, 0.27)
const CHAR_END := Color(0.2, 0.15, 0.11)
const WRAP := 1.4
## The ash: this share of the footprint, this thick (sunk a little).
const ASH_SHARE := 0.9
const ASH_T := 0.05
## Corner posts (square, POST_R half-thick): burned down to a stump
## (STUMP_H), or still standing up to POST_H (STANDING share), leaning a
## little (POST_LEAN radians).
const POST_R := 0.07
const STUMP_H := Vector2(0.12, 0.4)
const POST_H := Vector2(0.8, 1.6)
const STANDING := 0.5
const POST_LEAN := 0.18
## Beams fallen in: how many, this thick, this long (share of the longer
## side); PROPPED of them lie with one end up on the rubble (PROP_H).
const BEAMS := Vector2i(3, 6)
const BEAM_R := 0.06
const BEAM_LEN := Vector2(0.5, 1.0)
const PROPPED := 0.4
const PROP_H := Vector2(0.25, 0.6)
## Charred plank ends scattered on the ash.
const PLANKS := Vector2i(3, 6)
## Embers: how many, how big.
const EMBERS := Vector2i(4, 8)
const EMBER := 0.05

static var _mat: ShaderMaterial


## The ruins' material: the buildings', recoloured (CHAR, ASH), without
## the outline pass.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = BuildingGen.plain_material().duplicate() as ShaderMaterial
		_mat.next_pass = null
		_mat.set_shader_parameter("timber", CHAR)
		_mat.set_shader_parameter("soil", ASH)
		_mat.set_shader_parameter("log_end", CHAR_END)
		_mat.set_shader_parameter("wrap", WRAP)
	return _mat


## The ruin of a building `size` (x across, y deep) big.
static func mesh(size: Vector2, rng: RandomNumberGenerator) -> ArrayMesh:
	var b := BuildingGen._B.new()
	b.rng.seed = rng.randi()
	var r := b.rng
	var hx := size.x * 0.5 * ASH_SHARE
	var hz := size.y * 0.5 * ASH_SHARE
	var T := BuildingGen.Mat.TIMBER
	var END := BuildingGen.Mat.LOG_END
	# The ash where it stood (its edge a little ragged: a second, smaller
	# patch turned against it).
	b.box(Vector3(0, -0.02, 0), Vector3(hx * 2.0, ASH_T, hz * 2.0), BuildingGen.Mat.SOIL)
	b.xf = Transform3D(Basis(Vector3.UP, r.randf_range(-0.3, 0.3)), Vector3(r.randf_range(-0.2, 0.2), 0, r.randf_range(-0.2, 0.2)))
	b.box(Vector3(0, -0.02, 0), Vector3(hx * 1.7, ASH_T + 0.012, hz * 1.7), BuildingGen.Mat.SOIL)
	b.xf = Transform3D.IDENTITY
	var top := ASH_T - 0.02
	# The corner posts: stumps, a few still standing, leaning.
	var corners: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var foot := Vector3((hx - POST_R) * sx, -0.05, (hz - POST_R) * sz)
			var tall := r.randf() < STANDING
			var h := r.randf_range(POST_H.x, POST_H.y) if tall else r.randf_range(STUMP_H.x, STUMP_H.y)
			var lean := Vector3(r.randf_range(-1.0, 1.0), 0, r.randf_range(-1.0, 1.0)).normalized() * sin(POST_LEAN * r.randf())
			var head := foot + (Vector3.UP + lean).normalized() * h
			b.beam(foot, head, POST_R, 4, T, END)
			corners.append(head)
	# Beams fallen in: across the ash, some with one end up on the rubble.
	var span := maxf(hx, hz) * 2.0
	for i in r.randi_range(BEAMS.x, BEAMS.y):
		var l := span * r.randf_range(BEAM_LEN.x, BEAM_LEN.y)
		var c := Vector3(r.randf_range(-hx, hx) * 0.6, 0, r.randf_range(-hz, hz) * 0.6)
		var d := Vector3.FORWARD.rotated(Vector3.UP, r.randf() * TAU)
		var a := c - d * l * 0.5
		var e := c + d * l * 0.5
		a.y = top + BEAM_R
		e.y = top + BEAM_R + (r.randf_range(PROP_H.x, PROP_H.y) if r.randf() < PROPPED else 0.0)
		b.beam(a, e, BEAM_R, 4, T, END)
	# A beam still hanging from a standing post down to the ash.
	for head in corners:
		if head.y > POST_H.x * 0.8:
			var low := Vector3(r.randf_range(-hx, hx) * 0.5, top + BEAM_R, r.randf_range(-hz, hz) * 0.5)
			b.beam(head - Vector3(0, 0.05, 0), low, BEAM_R, 4, T, END)
			break
	# Charred plank ends.
	for i in r.randi_range(PLANKS.x, PLANKS.y):
		var c := Vector3(r.randf_range(-hx, hx) * 0.85, top, r.randf_range(-hz, hz) * 0.85)
		b.xf = Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.15, 0.15)), c)
		b.box(Vector3.ZERO, Vector3(r.randf_range(0.1, 0.16), 0.03, r.randf_range(0.25, 0.5)), T)
	b.xf = Transform3D.IDENTITY
	# Embers in the ash.
	for i in r.randi_range(EMBERS.x, EMBERS.y):
		var c := Vector3(r.randf_range(-hx, hx) * 0.8, top, r.randf_range(-hz, hz) * 0.8)
		b.box(c, Vector3(EMBER, EMBER * 0.6, EMBER), BuildingGen.Mat.FLAME)
	return b.commit(material())
