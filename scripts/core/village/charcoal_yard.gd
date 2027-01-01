class_name CharcoalYard
extends Node3D
## What stands in one charburner's yard (the user, 2026-12-30: "stone rings
## where in between he builds wooden constructions, up to 3 slim ones where one
## is burning while the others are being harvested or built anew"): a stack in
## each ring at its own stage (CharcoalGen), the billets still on the pile, the
## glow in the cracks of those lit and their smoke, which comes and goes slowly.
## A child of Villagers, one per yard; its charburner works at it there
## (Villagers._burn_task), `update` runs every frame.
##
## A ring goes: empty -> `fed` (its wood lies on the pile) -> `logs` set one by
## one -> `clad` in turf -> lit (`left` s to burn, `ready` once out) -> `raked`
## in steps -> empty.

const Gen := preload("res://scripts/core/village/charcoal_gen.gd")
const G := preload("res://scripts/core/village/building_gen.gd")

## One keeps this far (m) off a ring's middle walking by.
const CLEAR := 0.78
## ... and this far off the foot of the hut's wall.
const HUT_CLEAR := 0.16
## Smoke: up to its full thickness and away again in so many seconds; what is
## left of it late in the burn; the last of it is out before the burn is over.
const RISE := 7.0
const FALL := 9.0
const LATE := 0.45
## How fast a stack sinks from stage to stage, or away with its yard (s).
const SINK := 1.6
const EMBERS := 5

class Ring:
	var at := Vector3.ZERO ## (world, on the ground)
	var fed := false
	var logs := 0
	var clad := 0
	var left := 0.0
	var ready := false
	var raked := 0
	var smoke := 0.0
	var glow := 0.0
	var stage := -1
	var node: MeshInstance3D
	var column: CPUParticles3D
	var embers: Array[MeshInstance3D] = []

	func empty() -> bool:
		return not fed and logs == 0 and left <= 0.0 and not ready

	func building() -> bool:
		return (fed or logs > 0) and left <= 0.0 and not ready

var building: PlacedBuilding
var rings: Array[Ring] = []
## Seconds of a working day till the next stack is due to be lit: two a day,
## as many as ever (Villagers.CLAMP_ROUND).
var due := 0.0
## Stacks lit since work began today.
var lit := 0
var made := 0
## Where the billets lie (world), where the hut stands.
var pile := Vector3.ZERO
var hut := Vector3.ZERO
var size := 1.0 ## (m per model unit)
var _pile_node: MeshInstance3D
var _t := 0.0
var _last := 2 ## The ring fed last.


func setup(b: PlacedBuilding, gen: LandGenerator) -> void:
	building = b
	var xf := b.node.global_transform
	size = xf.basis.get_scale().x
	var ground := func(p: Vector3) -> Vector3:
		var w := xf * p
		return Vector3(w.x, gen.surface_at(Vector2(w.x, w.z)) - 0.02, w.z)
	for q: Vector2 in Gen.RINGS:
		var r := Ring.new()
		r.at = ground.call(Vector3(q.x, 0, q.y))
		r.node = _model(xf.basis, r.at)
		r.column = ForgeFire.smoke_column(0.7, 18)
		r.column.preprocess = 0.0 # (else a whole column stands there at once)
		r.column.emitting = false
		add_child(r.column)
		r.column.global_position = r.at + Vector3(0, Gen.CLAD * size, 0)
		for i in EMBERS:
			r.embers.append(_ember(r.at, i, xf.basis.get_euler().y))
		rings.append(r)
	pile = ground.call(Gen.PILE)
	hut = ground.call(Vector3(Gen.HUT.x, 0, Gen.HUT.y))
	_pile_node = _model(xf.basis, pile)


func _model(turned: Basis, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	add_child(mi)
	mi.global_transform = Transform3D(turned, at)
	return mi


## One glowing crack in the turf.
func _ember(at: Vector3, i: int, yaw: float) -> MeshInstance3D:
	var a := TAU * i / EMBERS + 0.4 + yaw
	var up: float = [0.16, 0.36, 0.24, 0.46, 0.3][i]
	var out := lerpf(Gen.RING_R * 0.98, Gen.RING_R * 0.34, up / Gen.CLAD) * size
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.09, 0.14 if i % 2 else 0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = m
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	mi.global_position = at + Vector3(cos(a) * out, up * size, sin(a) * out)
	return mi


# ---------------------------------------------------------------------------
# What is to be done
# ---------------------------------------------------------------------------

## The ring being built up (null: none).
func in_making() -> Ring:
	for r in rings:
		if r.building():
			return r
	return null


## The next one with coal to rake out: one begun first.
func to_rake() -> Ring:
	var out: Ring = null
	for r in rings:
		if r.ready and (out == null or r.raked > out.raked):
			out = r
	return out


## One burning: the one with the longest to go.
func burning() -> Ring:
	var out: Ring = null
	for r in rings:
		if r.left > 0.0 and (out == null or r.left > out.left):
			out = r
	return out


## An empty ring for the next stack: round by round, not the one just raked.
func free_ring() -> Ring:
	for k in rings.size():
		var i := (_last + 1 + k) % rings.size()
		if rings[i].empty():
			return rings[i]
	return null


## Coal on its way in all of them, `each` a stack.
func to_come(each: int) -> int:
	return rings.filter(func(r: Ring) -> bool: return not r.empty()).size() * each


func feed() -> void:
	var r := free_ring()
	if r != null:
		r.fed = true
		_last = rings.find(r)


## Time to light the next, no more than `a_day` of them?
func may_light(a_day: int) -> bool:
	return due <= 1.0 and lit < a_day


func light(r: Ring, burn: float) -> void:
	r.left = burn


func emptied(r: Ring) -> void:
	r.fed = false
	r.logs = 0
	r.clad = 0
	r.ready = false
	r.raked = 0


# ---------------------------------------------------------------------------
# What is seen
# ---------------------------------------------------------------------------

## The stage ring `r` looks like (CharcoalGen); 0: nothing in it.
static func stage_of(r: Ring, burn: float) -> int:
	if r.ready:
		return Gen.stage_open(r.raked - 1) if r.raked > 0 else Gen.stage_burn(1.0)
	if r.left > 0.0:
		return Gen.stage_burn(1.0 - r.left / burn)
	return Gen.stage_cover(r.clad) if r.clad > 0 else Gen.stage_logs(r.logs)


func update(delta: float, burn: float, tint: Color) -> void:
	_t += delta
	for r in rings:
		if r.left > 0.0:
			r.left -= delta
			if r.left <= 0.0:
				r.left = 0.0
				r.ready = true
		var stage := stage_of(r, burn)
		if stage != r.stage:
			r.stage = stage
			r.node.mesh = G.mesh("charcoal_stack/%d" % stage) if stage > 0 else null
		_smoke(r, delta, burn, tint)
		_glow(r, delta, burn)
	var rest := 0
	var on := in_making()
	if on != null:
		rest = Gen.LOGS - on.logs
	var rows := ceili(float(rest) / Gen.LOGS * Gen.PILE_LOGS)
	_pile_node.visible = rows > 0
	if rows > 0:
		_pile_node.mesh = G.mesh("charcoal_pile/%d" % rows)


## It starts as a thread, thickens, thins as the wood turns to coal and dies
## away before it is out.
func _smoke(r: Ring, delta: float, burn: float, tint: Color) -> void:
	var want := 0.0
	if r.left > FALL:
		want = lerpf(1.0, LATE, smoothstep(0.35, 0.85, 1.0 - r.left / burn))
	r.smoke = move_toward(r.smoke, want, delta / (RISE if want > r.smoke else FALL))
	r.column.emitting = r.smoke > 0.02
	r.column.color = tint
	var m := (r.column.mesh as QuadMesh).material as ShaderMaterial
	m.set_shader_parameter("opacity", FireLook.HAZE_OPACITY * 1.7 * r.smoke)


func _glow(r: Ring, delta: float, burn: float) -> void:
	var want := 0.0
	if r.left > 0.0:
		want = 1.0 - smoothstep(0.7, 1.0, 1.0 - r.left / burn)
	r.glow = move_toward(r.glow, want, delta / 3.0)
	for i in r.embers.size():
		var e := r.embers[i]
		# (Each comes up and dies down by itself.)
		var k := r.glow * (0.55 + 0.45 * sin(_t * (1.3 + i * 0.37) + i * 2.1))
		e.visible = k > 0.16
		if e.visible:
			((e.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = Color(0.4, 0.12, 0.05).lerp(Color(1.0, 0.36, 0.06), k)


## The yard is gone (or coming down): the stacks sink away, the smoke drifts off.
func close() -> void:
	var t := create_tween().set_parallel()
	for r in rings:
		r.column.emitting = false
		for e in r.embers:
			e.visible = false
		t.tween_property(r.node, "scale:y", 0.02, SINK)
	t.tween_property(_pile_node, "scale:y", 0.02, SINK)
	t.chain().tween_callback(func() -> void:
		_pile_node.visible = false
		for r in rings:
			r.node.visible = false)
	t.chain().tween_interval(4.0)
	t.chain().tween_callback(queue_free)


# ---------------------------------------------------------------------------
# Where to work, how to get there
# ---------------------------------------------------------------------------

## The way from `a` to `b` round the rings, the pile and the hut: the points between
## them (none: straight on).
func way_round(a: Vector2, b: Vector2, skip := -1, deep := 0) -> PackedVector2Array:
	var out := PackedVector2Array()
	if deep > 3:
		return out
	var best := -1
	var near := INF
	for i in rings.size() + 2:
		var c := _middle(i)
		var keep := _keep(i)
		if i == skip or a.distance_to(c) < keep or b.distance_to(c) < keep:
			continue
		var q := Geometry2D.get_closest_point_to_segment(c, a, b)
		if q.distance_to(c) < keep and a.distance_to(q) < near:
			near = a.distance_to(q)
			best = i
	if best < 0:
		return out
	var c := _middle(best)
	var q := Geometry2D.get_closest_point_to_segment(c, a, b)
	var side := (q - c).normalized() if q.distance_to(c) > 0.02 else (b - a).orthogonal().normalized()
	var by := c + side * (_keep(best) + 0.12)
	var hut_i := rings.size() + 1
	if best != hut_i and by.distance_to(_middle(hut_i)) < _keep(hut_i): # (the other way round: no room between it and the hut)
		by = c - side * (_keep(best) + 0.12)
	out.append_array(way_round(a, by, best, deep + 1))
	out.append(by)
	out.append_array(way_round(by, b, best, deep + 1))
	return out


func _middle(i: int) -> Vector2:
	var p := rings[i].at if i < rings.size() else pile if i == rings.size() else hut
	return Vector2(p.x, p.z)


func _keep(i: int) -> float:
	return CLEAR if i < rings.size() else 0.42 if i == rings.size() else Gen.HUT_R * 1.1 * size + HUT_CLEAR


## How bad it is to stand at `p` working at ring `at` (null: the pile).
func crowded(p: Vector2, at: Ring) -> float:
	var bad := 0.0
	for i in rings.size() + 2:
		if (i < rings.size() and rings[i] == at) or (i == rings.size() and at == null):
			continue
		bad += maxf((_keep(i) + (0.08 if i < rings.size() else 0.03)) - _middle(i).distance_to(p), 0.0) * 4.0
	return bad


## How thick the stack is `up` (model units) over the ground, m from its middle.
func thick(up: float) -> float:
	return lerpf(Gen.RING_R * 0.98, Gen.RING_R * 0.3, clampf(up / Gen.CLAD, 0.0, 1.0)) * size
