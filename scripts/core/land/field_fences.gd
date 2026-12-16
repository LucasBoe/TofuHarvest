class_name FieldFences
extends Node3D
## The fences round the farms' fields (Village.fences) as they go up,
## stretch by stretch beside the farmer walking the field's edge: a
## stretch's rails reach along from its first post as far as the farmer
## got, its last post rises out of the ground as they reach it; the posts
## beside a gate stand a little taller. Stretches dropped when a fence is
## laid anew come down the same way back.
## Rough, hand-cut wood, no two alike: posts of uneven height and thickness,
## leaning; rails sagging or sloping, now and then one missing; each stretch
## its own shade. Drawn in the road wood's material (RoadBoards), in world
## units: a MultiMesh for the posts and one per kind of rails (RAIL_KINDS).

## A post: how high over the ground (m), how deep it goes in, its radius;
## by a gate, this much taller. Each post this much higher / thicker or
## lower / thinner (ranges), leaning up to LEAN (radians).
const POST_H := 0.74
const POST_DEEP := 0.15
const POST_R := 0.075
const GATE_POST := 1.3
const POST_TALL := Vector2(0.82, 1.12)
const POST_THICK := Vector2(0.8, 1.3)
const LEAN := 0.11
## The rails: their heights over the ground (m), radius, and the length the
## rail mesh is made at (a stretch's rails are stretched to it). Each
## stretch's rails sit up to RAIL_LIFT (share) higher or lower and one end up
## to RAIL_TILT (m) up or down.
const RAILS := [0.3, 0.58]
const RAIL_R := 0.055
const RAIL_LEN := Village.FENCE_STRETCH
const RAIL_LIFT := 0.08
const RAIL_TILT := 0.07
## Kinds of rails and how often each comes (weights): two rails, the top one
## sagging; two with the lower one sloping down; just the top one (the
## other broken off).
const RAIL_KINDS := {"pair": 0.5, "sloped": 0.38, "single": 0.12}
## Each stretch's wood a shade lighter or darker (range, on WOOD).
const SHADE := Vector2(0.72, 1.12)
## Of a stretch going up: its first post rises over the first POST_IN of
## it, its last over the last POST_IN.
const POST_IN := 0.12
## How fast a stretch shown catches up with how far it is up (share per
## second): the farmer walking it is slower, so it keeps up with them;
## coming down, it takes this.
const CATCH_UP := 2.5
## The wood: weathered, darker and greyer than the road's boards, to stand
## out from the pale field ground.
const WOOD := Color(0.22, 0.17, 0.13)

static var _wood: ShaderMaterial

## A stretch starts going up (its post): Land clears the bushes in its way.
signal stretch_started(p: Village.FencePiece)

var _village: Village
var _gen: LandGenerator
var _posts: MultiMeshInstance3D
## The rails, a layer per kind (RAIL_KINDS order).
var _rails: Array[MultiMeshInstance3D] = []
## How far up each stretch shows (FencePiece -> 0..1), those of the fences
## and those coming down.
var _shown: Dictionary = {}
## The stretches shown, each one's rails (FencePiece -> Vector2i(kind,
## instance)) and posts (FencePiece -> Vector2i of post indices), and the
## posts: where, the stretches at each, whether by a gate.
var _list: Array = []
var _rail_at: Dictionary = {}
var _ends: Dictionary = {}
var _post_pos := PackedVector2Array()
var _post_of: Array = []
var _post_gate := PackedByteArray()


func setup(gen: LandGenerator, village: Village) -> void:
	_gen = gen
	if _village != village:
		_village = village
		village.fence_laid.connect(_on_laid)
	if _posts == null:
		_posts = _layer("Posts", _post_mesh())
		for kind: String in RAIL_KINDS:
			_rails.append(_layer("Rails_" + kind, _rail_mesh(kind)))
	_shown.clear()
	_relist()


func _layer(n: String, mesh: Mesh) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mmi.multimesh = mm
	add_child(mmi)
	return mmi


func _on_laid(_farm: PlacedBuilding) -> void:
	_relist()


## Collects the stretches anew (a fence laid anew; one done coming down) and
## places every instance.
func _relist() -> void:
	var now: Array = []
	if _village:
		for loops: Array in _village.fences.values():
			for loop: Array in loops:
				now.append_array(loop)
	for p: Village.FencePiece in now:
		if not _shown.has(p):
			_shown[p] = p.done # (0: going up; a fence standing from the start: up)
	_list = now
	for p: Village.FencePiece in _shown.keys():
		if p.gone:
			if float(_shown[p]) > 0.0:
				_list.append(p)
			else:
				_shown.erase(p)
	# Posts: one per point where stretches meet (5 cm apart is the same).
	_ends.clear()
	_rail_at.clear()
	_post_pos = PackedVector2Array()
	_post_of = []
	_post_gate = PackedByteArray()
	var at := {}
	var counts: Array[int] = []
	counts.resize(_rails.size())
	counts.fill(0)
	for p: Village.FencePiece in _list:
		var kind := _rail_kind(p)
		_rail_at[p] = Vector2i(kind, counts[kind])
		counts[kind] += 1
		var e := Vector2i.ZERO
		for k in 2:
			var q := p.a if k == 0 else p.b
			var key := Vector2i(roundi(q.x * 20.0), roundi(q.y * 20.0))
			if not at.has(key):
				at[key] = _post_pos.size()
				_post_pos.append(q)
				_post_of.append([])
				_post_gate.append(0)
			var i: int = at[key]
			(_post_of[i] as Array).append(p)
			if p.gate and not p.gone:
				_post_gate[i] = 1
			e[k] = i
		_ends[p] = e
	for kind in _rails.size():
		_rails[kind].multimesh.instance_count = counts[kind]
	_posts.multimesh.instance_count = _post_pos.size()
	for p: Village.FencePiece in _list:
		_set_rails(p)
	for i in _post_pos.size():
		_posts.multimesh.set_instance_transform(i, _post_xf(i))
		_posts.multimesh.set_instance_color(i, _shade(_post_pos[i], 5.0))


func _process(delta: float) -> void:
	if _list.is_empty():
		return
	var posts := {}
	var down := false
	for p: Village.FencePiece in _list:
		var goal := 0.0 if p.left_out() or p.gone else p.done
		var s: float = _shown[p]
		if s == goal:
			continue
		if s <= 0.0:
			stretch_started.emit(p)
		s = move_toward(s, goal, CATCH_UP * delta)
		_shown[p] = s
		_set_rails(p)
		var e: Vector2i = _ends[p]
		posts[e.x] = true
		posts[e.y] = true
		if p.gone and s <= 0.0:
			down = true
	for k: int in posts:
		_posts.multimesh.set_instance_transform(k, _post_xf(k))
	if down:
		_relist()


func _set_rails(p: Village.FencePiece) -> void:
	var at: Vector2i = _rail_at[p]
	var mm := _rails[at.x].multimesh
	mm.set_instance_transform(at.y, _rail_xf(p))
	mm.set_instance_color(at.y, _shade((p.a + p.b) * 0.5, 1.0))


## Which kind of rails a stretch has (RAIL_KINDS, by its place).
func _rail_kind(p: Village.FencePiece) -> int:
	var r := _rand((p.a + p.b) * 0.5, 3.0)
	var k := 0
	for kind: String in RAIL_KINDS:
		r -= float(RAIL_KINDS[kind])
		if r < 0.0:
			return k
		k += 1
	return 0


## A stretch's rails, reaching from the post it was put up from as far as
## it is up; a little higher or lower, one end tipped up or down.
func _rail_xf(p: Village.FencePiece) -> Transform3D:
	var r := clampf(float(_shown[p]), 0.0, 1.0)
	if r <= 0.0:
		return Transform3D(Basis.from_scale(Vector3.ZERO), _ground(p.a))
	var from := _ground(p.b if p.from_b else p.a)
	var to := _ground(p.a if p.from_b else p.b)
	var mid := (p.a + p.b) * 0.5
	to.y += (_rand(mid, 7.0) - 0.5) * 2.0 * RAIL_TILT
	var d := to - from
	var side := Vector3(d.z, 0.0, -d.x).normalized()
	var up := Vector3.UP * (1.0 + (_rand(mid, 9.0) - 0.5) * 2.0 * RAIL_LIFT)
	return Transform3D(Basis(d * (r / RAIL_LEN), up, side), from)


## Post k, risen as far as the farthest up of the stretches at it (a
## stretch's first post at its start, its last at its end); each its own
## height, thickness and lean.
func _post_xf(k: int) -> Transform3D:
	var h := 0.0
	for p: Village.FencePiece in _post_of[k]:
		var s := float(_shown[p])
		var first := (_ends[p] as Vector2i)[1 if p.from_b else 0] == k
		h = maxf(h, smoothstep(0.0, POST_IN, s) if first else smoothstep(1.0 - POST_IN, 1.0, s))
	var at := _ground(_post_pos[k])
	if h <= 0.0:
		return Transform3D(Basis.from_scale(Vector3.ZERO), at)
	var q := _post_pos[k]
	var tall := lerpf(POST_TALL.x, POST_TALL.y, _rand(q, 1.0)) * (GATE_POST if _post_gate[k] else 1.0)
	var thick := lerpf(POST_THICK.x, POST_THICK.y, _rand(q, 2.0))
	var bs := Basis(Vector3.UP, _rand(q, 4.0) * TAU) * Basis(Vector3.RIGHT, (_rand(q, 6.0) - 0.5) * 2.0 * LEAN)
	at.y -= (1.0 - h) * (POST_H * tall + 0.05)
	return Transform3D(bs * Basis.from_scale(Vector3(thick, tall, thick)), at)


## The shade of the wood at p (an instance color on WOOD).
static func _shade(p: Vector2, salt: float) -> Color:
	var v := lerpf(SHADE.x, SHADE.y, _rand(p, 11.0 + salt))
	return Color(v, v * lerpf(0.94, 1.0, _rand(p, 13.0 + salt)), v * lerpf(0.88, 1.0, _rand(p, 17.0 + salt)), 1.0)


## A steady random 0..1 for the place p (and `salt`, for another).
static func _rand(p: Vector2, salt: float) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233 + salt * 37.719) * 43758.5453, 1.0)


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, _gen.surface_at(p), p.y)


## A post: a split stake, its top cut aslant.
static func _post_mesh() -> Mesh:
	var b := BuildingGen._B.new()
	b.beam(Vector3(0, -POST_DEEP, 0), Vector3(0, POST_H - 0.03, 0), POST_R, 5, BuildingGen.Mat.TIMBER)
	b.beam(Vector3(0, POST_H - 0.03, 0), Vector3(0.01, POST_H + 0.02, 0), POST_R * 0.75, 5, BuildingGen.Mat.TIMBER)
	return b.commit(_material())


## A stretch's rails, RAIL_LEN along +X (a little past each post): "pair"
## two, the top one sagging in the middle; "sloped" the lower one running
## down toward the far end; "single" just the top one.
static func _rail_mesh(kind: String) -> Mesh:
	var b := BuildingGen._B.new()
	var lo: float = RAILS[0]
	var hi: float = RAILS[1]
	var a := Vector3(-0.05, hi, 0)
	var m := Vector3(RAIL_LEN * 0.5, hi - 0.035, 0.01)
	var e := Vector3(RAIL_LEN + 0.07, hi + 0.01, 0)
	if kind == "pair":
		b.beam(a, m, RAIL_R, 4, BuildingGen.Mat.TIMBER)
		b.beam(m, e, RAIL_R, 4, BuildingGen.Mat.TIMBER)
	else:
		b.beam(a, e + Vector3(0, 0.02, 0), RAIL_R, 4, BuildingGen.Mat.TIMBER)
	if kind == "pair":
		b.beam(Vector3(-0.08, lo, 0), Vector3(RAIL_LEN + 0.03, lo + 0.02, 0), RAIL_R, 4, BuildingGen.Mat.TIMBER)
	elif kind == "sloped":
		b.beam(Vector3(-0.04, lo + 0.04, 0), Vector3(RAIL_LEN + 0.06, lo - 0.1, 0), RAIL_R, 4, BuildingGen.Mat.TIMBER)
	return b.commit(_material())


## The road wood's material (world units, no outline, light wrapped round)
## in WOOD.
static func _material() -> ShaderMaterial:
	if _wood == null:
		_wood = RoadBoards._material().duplicate() as ShaderMaterial
		_wood.set_shader_parameter("timber", WOOD)
	return _wood
